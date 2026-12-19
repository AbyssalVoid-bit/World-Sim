extends RefCounted
## Long-run historical soak test core.
## Runs deterministic multi-seed worlds for 400+ simulated years, samples the
## resulting history every year, and checks concrete realism invariants.
## Used by soak_test.gd (standalone), soak_worker.gd (parallel worker), and
## run_tests.gd (normal suite).

const PROFILES: Array[Dictionary] = [
	{
		"id": "small_harsh", "name": "Small harsh frontiers",
		"seed": 4242, "years": 400,
		"settings": {"size": "small", "mode": "steward", "civ_count": 4, "land_fraction": 0.36, "volatility": 1.4}
	},
	{
		"id": "small_gentle", "name": "Small gentle basin",
		"seed": 777, "years": 400,
		"settings": {"size": "small", "mode": "steward", "civ_count": 4, "land_fraction": 0.42, "volatility": 0.6}
	},
	{
		"id": "large_harsh", "name": "Large volatile continents",
		"seed": 2027, "years": 400,
		"settings": {"size": "large", "mode": "steward", "civ_count": 4, "land_fraction": 0.34, "volatility": 1.15}
	},
]

const WarChecks = preload("res://tests/war_checks.gd")
const SAVE_KEY: String = "1"
const SAVE_CHECKPOINT_YEAR: int = 240
const SAVE_CONTINUE_YEARS: int = 20


static func profiles() -> Array:
	return PROFILES.duplicate(true)


static func _finite(v: float) -> bool:
	return is_finite(v)


static func _bytes_sha256(data: PackedByteArray) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish().hex_encode()


static func _canonical(v: Variant) -> Variant:
	# Saves normalise some integer fields (settings and history counters) to floats
	# when they load, matching the existing test-suite canonical hash convention.
	match typeof(v):
		TYPE_DICTIONARY:
			var src: Dictionary = v
			var keys: Array = src.keys()
			keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
			var out: Dictionary = {}
			for k: Variant in keys:
				out[str(k)] = _canonical(src[k])
			return out
		TYPE_ARRAY:
			var arr: Array = []
			for item: Variant in (v as Array):
				arr.append(_canonical(item))
			return arr
		TYPE_INT:
			return float(v)
		_:
			return v


static func _canonical_digest_world(world: WorldState) -> String:
	return _bytes_sha256(var_to_bytes(_canonical(world.to_dict())))


static func _canonical_digest_variant(v: Variant) -> String:
	return _bytes_sha256(var_to_bytes(_canonical(v)))


static func _exact_digest(world: WorldState) -> String:
	return _bytes_sha256(var_to_bytes(world.to_dict()))


static func _variant_digest(v: Variant) -> String:
	return _bytes_sha256(var_to_bytes(v))


static func _add_check(checks: Array, check_name: String, ok: bool, detail: String = "") -> void:
	checks.append({"name": check_name, "ok": ok, "detail": detail})


static func _join_limited(items: Array, limit: int = 5) -> String:
	var out: Array[String] = []
	for i: int in range(mini(items.size(), limit)):
		out.append(str(items[i]))
	if items.size() > limit:
		out.append("... (+%d more)" % (items.size() - limit))
	return "; ".join(out)


# ------------------------------ NUMERIC SANITY -----------------------------


static func _numeric_problems(world: WorldState) -> Array[String]:
	var problems: Array[String] = []
	for rid: String in GameData.resources:
		var base: float = float(GameData.resources[rid].get("base_price", 1.0))
		var price: float = float(world.prices.get(rid, base))
		if not _finite(price) or price <= 0.0:
			problems.append("price %s=%s" % [rid, str(price)])
		var supply: float = float(world.market_supply.get(rid, 0.0))
		var demand: float = float(world.market_demand.get(rid, 0.0))
		if not _finite(supply) or supply < -0.001 or not _finite(demand) or demand < -0.001:
			problems.append("market %s supply/demand bad" % rid)
	for s: SettlementState in world.settlements:
		if not _finite(s.population) or s.population < -0.001:
			problems.append("pop %s=%s" % [s.name, str(s.population)])
		for cohort: String in ["children", "adults", "elders"]:
			var cv: float = float(s.cohorts.get(cohort, 0.0))
			if not _finite(cv) or cv < -0.001:
				problems.append("cohort %s %s=%s" % [s.name, cohort, str(cv)])
		for rid: String in s.inventory:
			var v: float = float(s.inventory[rid])
			if not _finite(v) or v < -0.001:
				problems.append("stock %s %s=%s" % [s.name, rid, str(v)])
		if not _finite(s.satisfaction) or s.satisfaction < -0.001 or s.satisfaction > 1.001:
			problems.append("satisfaction %s=%s" % [s.name, str(s.satisfaction)])
		if not _finite(s.last_food_ratio) or s.last_food_ratio < -0.001 or s.last_food_ratio > 1.001:
			problems.append("food ratio %s=%s" % [s.name, str(s.last_food_ratio)])
		if not _finite(s.last_clothing_ratio) or s.last_clothing_ratio < -0.001 or s.last_clothing_ratio > 1.001:
			problems.append("clothing ratio %s=%s" % [s.name, str(s.last_clothing_ratio)])
		if not _finite(s.wealth) or s.wealth < -0.001:
			problems.append("wealth %s=%s" % [s.name, str(s.wealth)])
		if not _finite(s.infrastructure) or s.infrastructure < -0.001:
			problems.append("infrastructure %s bad" % s.name)
		if not _finite(s.housing_cap) or s.housing_cap < 0.0:
			problems.append("housing %s bad" % s.name)
		var share_sum: float = 0.0
		for cid: String in GameData.CLASS_IDS:
			var share: float = float(s.classes.get(cid, 0.0))
			if not _finite(share) or share < -0.001:
				problems.append("class share %s %s bad" % [s.name, cid])
			share_sum += maxf(0.0, share)
			var csat: float = float(s.class_satisfaction.get(cid, 0.5))
			if not _finite(csat) or csat < -0.001 or csat > 1.001:
				problems.append("class satisfaction %s %s bad" % [s.name, cid])
		if s.population > 1.0 and absf(share_sum - 1.0) > 0.08:
			problems.append("class shares %s sum=%.2f" % [s.name, share_sum])
		for need_key: String in s.needs:
			var nv: float = float(s.needs[need_key])
			if not _finite(nv) or nv < -0.001 or nv > 1.001:
				problems.append("need %s %s=%s" % [s.name, str(need_key), str(nv)])
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		if not _finite(c.treasury) or c.treasury < -0.001:
			problems.append("treasury %s=%s" % [c.name, str(c.treasury)])
		for key: String in ["stability", "legitimacy", "unrest", "war_exhaustion", "food_security", "avg_satisfaction", "military", "prestige", "tax_rate"]:
			var val: float = float(c.get(key))
			if not _finite(val) or val < -0.001:
				problems.append("civ %s %s=%s" % [c.name, key, str(val)])
		for key2: String in ["stability", "legitimacy", "unrest", "war_exhaustion", "food_security", "avg_satisfaction"]:
			var val2: float = float(c.get(key2))
			if _finite(val2) and val2 > 1.001:
				problems.append("civ %s %s out of range %s" % [c.name, key2, str(val2)])
		for cid: String in GameData.CLASS_IDS:
			var cshare: float = float(c.classes.get(cid, 0.0))
			if not _finite(cshare) or cshare < -0.001:
				problems.append("civ class share %s %s bad" % [c.name, cid])
			var csat: float = float(c.class_satisfaction.get(cid, 0.5))
			if not _finite(csat) or csat < -0.001 or csat > 1.001:
				problems.append("civ class satisfaction %s %s bad" % [c.name, cid])
		for other_id: String in c.relations:
			if not _finite(float(c.relations[other_id])):
				problems.append("relation %s->%s bad" % [c.name, other_id])
		for mod_key: String in c.modifiers:
			if not _finite(float(c.modifiers[mod_key])):
				problems.append("modifier %s %s bad" % [c.name, mod_key])
		var progress_limit: float = 2000.0
		if c.active_great_work != "" and GameData.great_works.has(c.active_great_work):
			progress_limit = float(GameData.great_works[c.active_great_work].get("effort", 2000.0))
		if not _finite(c.great_work_progress) or c.great_work_progress < -0.001 or c.great_work_progress > progress_limit + 0.01:
			problems.append("great work progress %s=%s" % [c.name, str(c.great_work_progress)])
		for wid: String in c.great_works:
			if bool(c.great_works[wid]) and not GameData.great_works.has(wid):
				problems.append("unknown great work %s on %s" % [wid, c.name])
		if c.active_great_work != "" and not GameData.great_works.has(c.active_great_work):
			problems.append("unknown active great work %s on %s" % [c.active_great_work, c.name])
	for r: RegionState in world.regions:
		for key3: String in ["soil_health", "forest", "pollution", "fertility", "base_fertility", "water", "temperature"]:
			var rv: float = float(r.get(key3))
			if not _finite(rv):
				problems.append("region %d %s bad" % [r.id, key3])
	if not world.world_history.is_empty():
		var snap: Dictionary = world.world_history[world.world_history.size() - 1]
		for k: String in ["population", "settlements", "civs", "techs", "stability", "satisfaction", "food_index", "economy", "prices", "grain_price", "forest", "pollution", "trade", "wars", "treasury"]:
			var sv: float = float(snap.get(k, 0.0))
			if not _finite(sv) or sv < -0.001:
				problems.append("history snapshot %s bad" % k)
	return problems


# ------------------------------- CHRONICLE ---------------------------------


static func _chronicle_problems(world: WorldState) -> Array[String]:
	var problems: Array[String] = []
	var ids: Dictionary = {}
	var id_to_event: Dictionary = {}
	var prev_id: int = 0
	for e0: Dictionary in world.events:
		var eid0: int = int(e0.get("id", 0))
		if eid0 <= 0:
			problems.append("event without positive id")
		elif ids.has(eid0):
			problems.append("duplicate event id %d" % eid0)
		if eid0 <= prev_id:
			problems.append("event ids not strictly increasing at %d" % eid0)
		prev_id = eid0
		ids[eid0] = true
		id_to_event[eid0] = e0
		if problems.size() > 24:
			return problems
	for e: Dictionary in world.events:
		var eid: int = int(e.get("id", 0))
		for key: String in ["year", "month", "type", "title", "text", "location", "immediate", "causes", "importance", "civ_ids", "cause_ids", "followed_by"]:
			if not e.has(key):
				problems.append("event %d missing %s" % [eid, key])
		if int(e.get("year", 0)) < 1:
			problems.append("event %d bad year" % eid)
		var month: int = int(e.get("month", -1))
		if month < 0 or month > 11:
			problems.append("event %d bad month" % eid)
		if str(e.get("type", "")) == "":
			problems.append("event %d empty type" % eid)
		for key2: String in ["title", "text", "location", "immediate"]:
			if str(e.get(key2, "")).strip_edges() == "":
				problems.append("event %d empty %s" % [eid, key2])
		var causes: Array = e.get("causes", [])
		if causes.is_empty():
			problems.append("event %d no recorded cause" % eid)
		else:
			for cause: Variant in causes:
				if str(cause).strip_edges() == "":
					problems.append("event %d blank cause" % eid)
		var imp: int = int(e.get("importance", 0))
		if imp < 1 or imp > 3:
			problems.append("event %d importance %d" % [eid, imp])
		for cid_v: Variant in e.get("civ_ids", []):
			if world.civ(int(cid_v)) == null:
				problems.append("event %d unknown civ %d" % [eid, int(cid_v)])
		var cause_arr: Array = e.get("cause_ids", [])
		var followed_arr: Array = e.get("followed_by", [])
		for cid_e: Variant in cause_arr:
			var ceid: int = int(cid_e)
			if ceid <= 0 or ceid >= eid:
				problems.append("event %d cause_id %d not earlier" % [eid, ceid])
			elif not ids.has(ceid):
				problems.append("event %d cause_id %d missing" % [eid, ceid])
			else:
				var parent: Dictionary = id_to_event[ceid]
				if not (parent.get("followed_by", []) as Array).has(eid):
					problems.append("event %d cause %d lacks followed_by backlink" % [eid, ceid])
		for fid_v: Variant in followed_arr:
			var fid: int = int(fid_v)
			if fid <= eid:
				problems.append("event %d followed_by %d not later" % [eid, fid])
			elif not ids.has(fid):
				problems.append("event %d followed_by %d missing" % [eid, fid])
			else:
				var child: Dictionary = id_to_event[fid]
				if not (child.get("cause_ids", []) as Array).has(eid):
					problems.append("event %d followed_by %d lacks cause backlink" % [eid, fid])
		if problems.size() > 24:
			break
	return problems


static func _chronicle_causal_stats(world: WorldState) -> Dictionary:
	var ids: Dictionary = {}
	var id_to_event: Dictionary = {}
	for e: Dictionary in world.events:
		ids[int(e.get("id", 0))] = true
		id_to_event[int(e.get("id", 0))] = e
	var with_cause_ids: int = 0
	var with_followed: int = 0
	var chain2: int = 0
	var chain3: int = 0
	for e2: Dictionary in world.events:
		var causes: Array = e2.get("cause_ids", [])
		if not causes.is_empty():
			with_cause_ids += 1
			var max_depth: int = 1
			for cid_v: Variant in causes:
				var p: Dictionary = id_to_event.get(int(cid_v), {})
				if not p.is_empty() and not (p.get("cause_ids", []) as Array).is_empty():
					max_depth = maxi(max_depth, 2)
					for pid_v: Variant in p.get("cause_ids", []):
						var gp: Dictionary = id_to_event.get(int(pid_v), {})
						if not gp.is_empty() and not (gp.get("cause_ids", []) as Array).is_empty():
							max_depth = 3
			if max_depth >= 2:
				chain2 += 1
			if max_depth >= 3:
				chain3 += 1
		if not (e2.get("followed_by", []) as Array).is_empty():
			with_followed += 1
	return {"with_cause_ids": with_cause_ids, "with_followed": with_followed, "chain2": chain2, "chain3": chain3}


static func _compaction_check() -> Dictionary:
	var world: WorldState = WorldGen.generate(31, {"size": "small", "mode": "steward", "civ_count": 2})
	var problems: Array[String] = []
	var marker_id: int = world.record_event("misc", "Old marker", "Marker entry that compaction should retire.", 1, {"location": "Archive test", "immediate": "No change.", "causes": ["Synthetic marker for the compaction check."]})
	var last_id: int = marker_id
	var fillers: int = 0
	while world.events.size() < Chronicle.MAX_EVENTS:
		var filler_opts: Dictionary = {"location": "Archive test", "immediate": "No change.", "causes": ["Routine archive filler for the compaction check."]}
		if fillers % 97 == 0:
			filler_opts["cause_ids"] = [last_id]
		last_id = world.record_event("misc", "Archive filler %d" % fillers, "Routine archive entry for the compaction check.", 1, filler_opts)
		fillers += 1
	var before_count: int = world.events.size()
	var max_id_before: int = int(world.events[world.events.size() - 1].get("id", 0))
	var s0: SettlementState = world.settlements[0]
	var r0: RegionState = world.region(s0.region_id)
	var war: WarState = WarState.new()
	war.id = 1
	war.attacker = 0
	war.defender = 1
	war.active = false
	war.start_event_id = marker_id
	war.cause_ids = [marker_id]
	world.wars.append(war)
	var c0: CivilizationState = world.alive_civs()[0]
	c0.mastery_event_id = marker_id
	c0.great_work_start_event = marker_id
	c0.last_great_work_event = marker_id
	s0.last_food_crisis_event = marker_id
	r0.anomaly_event = marker_id
	var new_id: int = world.record_event("misc", "After compaction", "Fresh entry recorded on the same month as compaction.", 2, {"cause_ids": [marker_id], "location": "Archive test", "immediate": "No change.", "causes": ["Fresh entry after archive compaction."]})
	var after_count: int = world.events.size()
	if after_count >= before_count:
		problems.append("archive did not shrink (%d -> %d)" % [before_count, after_count])
	if after_count > Chronicle.MAX_EVENTS:
		problems.append("archive exceeds bound (%d)" % after_count)
	if new_id <= max_id_before:
		problems.append("new id %d did not advance past %d" % [new_id, max_id_before])
	if s0.last_food_crisis_event != 0:
		problems.append("stale settlement event pointer %d" % s0.last_food_crisis_event)
	if r0.anomaly_event != 0:
		problems.append("stale region event pointer %d" % r0.anomaly_event)
	if war.start_event_id != 0 or not war.cause_ids.is_empty():
		problems.append("stale war event pointers")
	if c0.mastery_event_id != 0 or c0.great_work_start_event != 0 or c0.last_great_work_event != 0:
		problems.append("stale civilization event pointers")
	var new_event: Dictionary = Chronicle.event_by_id(world, new_id)
	if new_event.is_empty():
		problems.append("new event cannot be found")
	elif not (new_event.get("cause_ids", []) as Array).is_empty():
		problems.append("dropped marker id survived as cause")
	var child_id: int = world.record_event("misc", "Follow-up", "Follow-up entry that cites the fresh entry.", 2, {"cause_ids": [new_id], "location": "Archive test", "immediate": "No change.", "causes": ["Follow-up to the fresh archive entry."]})
	var parent: Dictionary = Chronicle.event_by_id(world, new_id)
	if not (parent.get("followed_by", []) as Array).has(child_id):
		problems.append("valid parent lost followed_by link")
	var child: Dictionary = Chronicle.event_by_id(world, child_id)
	if not (child.get("cause_ids", []) as Array).has(new_id):
		problems.append("valid child lost cause link")
	var link_problems: Array[String] = _chronicle_problems(world)
	if not link_problems.is_empty():
		problems.append_array(link_problems.slice(0, 5))
	return {"ok": problems.is_empty(), "detail": "before=%d after=%d new_id=%d%s" % [before_count, after_count, new_id, "" if problems.is_empty() else " problems=" + _join_limited(problems, 4)]}


# ------------------------------ PROFILE RUN --------------------------------


static func _save_probe_begin(world: WorldState, profile_index: int) -> Dictionary:
	var ctx: Dictionary = {"ran": true, "roundtrip_ok": false, "continuation_ok": false, "finished": false, "detail": "", "check_year": 0}
	var dir_key: String = "user://test_soak_saves_p%d" % profile_index
	SaveManager.configure_for_tests(dir_key)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_key))
	if SaveManager.SLOT_KEYS.has(SAVE_KEY):
		SaveManager.delete_slot(SAVE_KEY)
	var saved: Dictionary = SaveManager.save_game(world, SAVE_KEY, "Soak midpoint")
	if not bool(saved.get("ok", false)):
		ctx["detail"] = "save failed: %s" % str(saved.get("message", "?"))
		return ctx
	var mid_canon: String = _canonical_digest_world(world)
	var mid_exact: String = _exact_digest(world)
	var loaded: Dictionary = SaveManager.load_slot(SAVE_KEY)
	if not bool(loaded.get("ok", false)):
		ctx["detail"] = "load failed: %s" % str(loaded.get("message", "?"))
		return ctx
	var loaded_world: WorldState = loaded.get("world")
	if loaded_world == null:
		ctx["detail"] = "load returned no world"
		return ctx
	var loaded_canon: String = _canonical_digest_world(loaded_world)
	var loaded_exact: String = _exact_digest(loaded_world)
	var canon_ok: bool = loaded_canon == mid_canon
	var raw_ok: bool = loaded_exact == mid_exact
	ctx["roundtrip_ok"] = canon_ok
	ctx["roundtrip_detail"] = "canonical=%s raw_binary=%s" % [str(canon_ok), str(raw_ok)]
	SaveManager.delete_slot(SAVE_KEY)
	# Continue the loaded copy 20 years and remember its final state.
	Simulation.simulate_years(loaded_world, SAVE_CONTINUE_YEARS)
	ctx["check_year"] = world.year + SAVE_CONTINUE_YEARS
	ctx["expected_state"] = _canonical_digest_world(loaded_world)
	ctx["expected_history"] = _canonical_digest_variant(loaded_world.world_history)
	ctx["expected_events"] = loaded_world.events.size()
	ctx["expected_last_event"] = int(loaded_world.events[loaded_world.events.size() - 1].get("id", 0)) if not loaded_world.events.is_empty() else 0
	ctx["expected_settlements"] = loaded_world.settlements.size()
	return ctx


static func _save_probe_finish(ctx: Dictionary, world: WorldState) -> void:
	if not bool(ctx.get("ran", false)):
		return
	if not ctx.has("expected_state"):
		return
	var main_state: String = _canonical_digest_world(world)
	var main_history: String = _canonical_digest_variant(world.world_history)
	var main_last: int = int(world.events[world.events.size() - 1].get("id", 0)) if not world.events.is_empty() else 0
	var state_ok: bool = main_state == str(ctx.get("expected_state", ""))
	var history_ok: bool = main_history == str(ctx.get("expected_history", ""))
	var events_ok: bool = world.events.size() == int(ctx.get("expected_events", -1))
	var last_ok: bool = main_last == int(ctx.get("expected_last_event", -2))
	var settle_ok: bool = world.settlements.size() == int(ctx.get("expected_settlements", -1))
	ctx["continuation_ok"] = state_ok and history_ok and events_ok and last_ok and settle_ok
	ctx["finished"] = true
	ctx["continuation_detail"] = "after %dy: state=%s history=%s events=%s last_id=%s settlements=%s" % [
		SAVE_CONTINUE_YEARS, str(state_ok), str(history_ok), str(events_ok), str(last_ok), str(settle_ok)
	]


static func _work_id_from_title(title: String, completed: bool) -> String:
	for wid: String in GameData.great_works:
		var wname: String = str(GameData.great_works[wid].get("name", ""))
		if wname == "":
			continue
		if completed:
			if title.ends_with(" completes the %s" % wname) or title.ends_with(" completes the first %s in the world" % wname):
				return wid
		elif title.ends_with(" begins the %s" % wname):
			return wid
	return ""


static func _build_work_metrics(world: WorldState, work_events: Array, years: int) -> Dictionary:
	var starts: int = 0
	var completions: int = 0
	var first_start: int = -1
	var first_completion: int = -1
	var last_start: int = -1
	var last_completion: int = -1
	var late_years: Array[int] = []
	for ev_item: Variant in work_events:
		var ev: Dictionary = ev_item
		var ev_year: int = int(ev.get("year", 0))
		var ev_kind: String = str(ev.get("event", ""))
		if ev_kind == "start":
			starts += 1
			if first_start < 0:
				first_start = ev_year
			last_start = maxi(last_start, ev_year)
		elif ev_kind == "complete":
			completions += 1
			if first_completion < 0:
				first_completion = ev_year
			last_completion = maxi(last_completion, ev_year)
			if ev_year > years - 25:
				late_years.append(ev_year)
	var completed_end: int = 0
	var active_end: int = 0
	var foreclosed_end: int = 0
	var realms_with_works: int = 0
	var state_bad: Array[String] = []
	var prestige_max: float = 0.0
	var prestige_min: float = 999999.0
	var distinct_prestige: Dictionary = {}
	var traditions: Dictionary = {}
	var realm_rows: Array = []
	for cw: CivilizationState in world.alive_civs():
		var wc: int = ProgressSim.completed_count(cw)
		completed_end += wc
		if wc > 0:
			realms_with_works += 1
		prestige_max = maxf(prestige_max, cw.prestige)
		prestige_min = minf(prestige_min, cw.prestige)
		distinct_prestige[int(round(cw.prestige))] = true
		var ctradition: String = ProgressSim.reconcile_tradition(cw)
		if ctradition != "":
			traditions[ctradition] = int(traditions.get(ctradition, 0)) + 1
		var foreclosed_here: int = ProgressSim.foreclosed_work_count(cw)
		foreclosed_end += foreclosed_here
		if cw.active_great_work != "":
			active_end += 1
			if not GameData.great_works.has(cw.active_great_work):
				state_bad.append("%s active unknown %s" % [cw.name, cw.active_great_work])
			elif bool(cw.great_works.get(cw.active_great_work, false)):
				state_bad.append("%s rebuilding completed %s" % [cw.name, cw.active_great_work])
			else:
				var eff: float = float(GameData.great_works[cw.active_great_work].get("effort", 500.0))
				if cw.great_work_progress < 0.0 or cw.great_work_progress > eff + 0.01:
					state_bad.append("%s progress %.1f/%.1f" % [cw.name, cw.great_work_progress, eff])
				var active_branch: String = ProgressSim.work_branch(cw.active_great_work)
				if active_branch != "" and (ctradition == "" or active_branch != ctradition):
					state_bad.append("%s is building rival work %s" % [cw.name, cw.active_great_work])
		if not ProgressSim.is_mastered(cw) and (wc > 0 or cw.active_great_work != ""):
			state_bad.append("%s has works without mastery" % cw.name)
		if ProgressSim.is_mastered(cw) and cw.mastery_event_id <= 0:
			state_bad.append("%s mastered without mastery event" % cw.name)
		var active_effort: float = 0.0
		if cw.active_great_work != "":
			active_effort = float(GameData.great_works.get(cw.active_great_work, {}).get("effort", 0.0))
		realm_rows.append({
			"name": cw.name, "tradition": ctradition, "completed": wc,
			"active": cw.active_great_work, "active_progress": cw.great_work_progress,
			"active_effort": active_effort, "prestige": cw.prestige,
			"foreclosed": foreclosed_here,
		})
	# Check rival completions from the event timeline, not the final work map, so
	# legacy saves with historical rival works stay legal.
	for ev_item2: Variant in work_events:
		var ev2: Dictionary = ev_item2
		if str(ev2.get("event", "")) != "complete":
			continue
		var ev_civ: CivilizationState = world.civ(int(ev2.get("civ_id", -1)))
		if ev_civ == null or not ev_civ.alive:
			continue
		var ev_wid: String = str(ev2.get("work_id", ""))
		if not GameData.great_works.has(ev_wid):
			state_bad.append("%s completed unknown work %s" % [ev_civ.name, ev_wid])
			continue
		var ev_branch: String = ProgressSim.work_branch(ev_wid)
		if ev_branch == "":
			continue
		var ev_tradition: String = ProgressSim.reconcile_tradition(ev_civ)
		if ev_tradition == "" or ev_branch != ev_tradition:
			state_bad.append("%s completed rival work %s in Y%d" % [ev_civ.name, ev_wid, int(ev2.get("year", 0))])
	if prestige_min > 900000.0:
		prestige_min = 0.0
	return {
		"work_starts": starts, "work_completions": completions,
		"first_work_start_year": first_start, "first_work_completion_year": first_completion,
		"last_work_start_year": last_start, "last_work_completion_year": last_completion,
		"late_work_complete_years": late_years,
		"works_completed_end": completed_end, "works_active_end": active_end,
		"works_foreclosed_end": foreclosed_end, "realms_with_works": realms_with_works,
		"work_realms_end": realm_rows, "work_state_bad": state_bad,
		"traditions_end": traditions, "distinct_traditions_end": traditions.size(),
		"prestige_end_min": prestige_min, "prestige_end_max": prestige_max,
		"prestige_spread": prestige_max - prestige_min, "distinct_prestige_end": distinct_prestige.size(),
	}


static func run_profile(profile_index: int) -> Dictionary:
	var t0: int = Time.get_ticks_msec()
	var prof: Dictionary = PROFILES[profile_index]
	GameData.load_all(true)
	var world: WorldState = WorldGen.generate(int(prof["seed"]), prof["settings"])
	var years: int = int(prof["years"])
	var checks: Array = []
	var metrics: Dictionary = {}
	var numeric_fail_years: int = 0
	var numeric_fail_count: int = 0
	var numeric_samples: Array[String] = []

	# Initial population bookkeeping before the first simulated year.
	var prev_pop: Dictionary = {}
	var seen_sids: Dictionary = {}
	var peak_pop: Dictionary = {}
	var initial_max_pop: float = 0.0
	for s: SettlementState in world.settlements:
		prev_pop[s.id] = s.population
		seen_sids[s.id] = true
		peak_pop[s.id] = s.population
		initial_max_pop = maxf(initial_max_pop, s.population)
	var prev_total_pop: float = 0.0
	for s0: SettlementState in world.settlements:
		prev_total_pop += s0.population
	var last_event_id: int = int(world.events[world.events.size() - 1].get("id", 0)) if not world.events.is_empty() else 0
	var event_count_initial: int = world.events.size()

	# Sampling accumulators.
	var blocks: int = int(ceil(float(years) / 50.0))
	var events_per_block: Array = []
	for _b: int in range(blocks):
		events_per_block.append(0)
	var event_type_counts: Dictionary = {}
	var treaties_signed_events: int = 0
	var war_declared_events: int = 0
	var war_cause_penalty_events: int = 0
	var war_cause_examples: Array[String] = []
	var war_peace_events: int = 0
	var abandoned_events: int = 0
	var hunger_events: int = 0
	var wars_declared_second_half_events: int = 0
	var treaties_signed_second_half_events: int = 0
	var wars_declared_last_century_events: int = 0
	var treaties_signed_last_century_events: int = 0
	var work_events: Array[Dictionary] = []
	var max_events_seen: int = world.events.size()
	var event_count_at_100: int = 0

	var ever_city_sids: Dictionary = {}
	var max_founded_pop: float = 0.0
	var max_yoy_growth: float = 1.0
	var max_yoy_decline: float = 1.0
	var max_total_growth: float = 1.0
	var worst_growth_detail: String = ""
	var declined_sids: Dictionary = {}
	var disappeared_count: int = 0
	var max_pop_ever: float = 0.0
	var final_total_pop: float = 0.0
	var min_alive: int = 999
	var final_alive: int = 0
	var cities_at_end: int = 0
	var towns_at_end: int = 0

	var price_stats: Dictionary = {}
	for rid: String in GameData.resources:
		price_stats[rid] = {"min": 99.0, "max": 0.0, "low_streak": 0, "max_low_streak": 0, "high_streak": 0, "max_high_streak": 0, "low_years": 0, "high_years": 0, "final_sum": 0.0, "final_n": 0, "out_of_band": 0}
	var price_min_global: float = 99.0
	var price_max_global: float = 0.0
	var price_worst_low: String = ""
	var price_worst_high: String = ""
	var price_oob_count: int = 0

	var food_cov_sum: float = 0.0
	var food_cov_min: float = 1.0
	var food_cov_final: float = 1.0
	var min_settlement_food: float = 1.0
	var low_food_streak: Dictionary = {}
	var max_low_food_streak: int = 0
	var realm_food_security_min: float = 1.0
	var realm_low_security_streak: Dictionary = {}
	var max_realm_low_security_streak: int = 0
	var realm_no_route_years: int = 0
	var realm_no_route_streak: Dictionary = {}
	var max_realm_no_route_streak: int = 0
	var realm_route_warmup_years: int = 0
	var settlement_years_total: int = 0
	var settlement_route_years: int = 0
	var local_market_years: int = 0
	var no_partner_years: int = 0
	var no_partner_streak: Dictionary = {}
	var max_no_partner_streak: int = 0
	var no_partner_worst_detail: String = ""
	var no_partner_final: int = 0
	var realm_no_route_worst_detail: String = ""
	var unrouted_hungry_years: int = 0
	var unrouted_hungry_streak: Dictionary = {}
	var max_unrouted_hungry_streak: int = 0
	var isolated_unfed_years: int = 0
	var food_producer_cache: Dictionary = {}

	var tech_total: int = GameData.technologies.size()
	var tech_max_at_100: int = -1
	var tech_total_at_100: int = -1
	var any_full_at_100: bool = false
	var first_full_tree_year: int = -1
	var tech_max_end: int = 0
	var tech_total_end: int = 0

	var active_war_years: int = 0
	var max_active_war_streak: int = 0
	var war_streak: int = 0
	var peace_streak: int = 0
	var max_peace_streak: int = 0
	var max_active_wars: int = 0
	var max_active_treaties: int = 0
	var wars_declared_end: int = 0
	var wars_concluded_end: int = 0
	var active_wars_end: int = 0
	var active_treaties_end: int = 0

	var save_ctx: Dictionary = {}

	for y: int in range(1, years + 1):
		Simulation.simulate_years(world, 1)
		# 1. Numeric hygiene every year.
		var year_problems: Array[String] = _numeric_problems(world)
		if not year_problems.is_empty():
			numeric_fail_years += 1
			numeric_fail_count += year_problems.size()
			for p: String in year_problems:
				if numeric_samples.size() < 12:
					numeric_samples.append("Y%d %s" % [y, p])
		# 2. Prices.
		for rid: String in GameData.resources:
			var base: float = float(GameData.resources[rid].get("base_price", 1.0))
			var ratio: float = float(world.prices.get(rid, base)) / maxf(base, 0.001)
			var st: Dictionary = price_stats[rid]
			st["min"] = minf(float(st["min"]), ratio)
			st["max"] = maxf(float(st["max"]), ratio)
			if ratio < price_min_global:
				price_min_global = ratio
				price_worst_low = rid + "@" + str(y)
			if ratio > price_max_global:
				price_max_global = ratio
				price_worst_high = rid + "@" + str(y)
			if ratio < 0.35 or ratio > 4.15 or not _finite(ratio):
				st["out_of_band"] = int(st["out_of_band"]) + 1
				price_oob_count += 1
			if ratio <= 0.44:
				st["low_streak"] = int(st["low_streak"]) + 1
				st["max_low_streak"] = maxi(int(st["max_low_streak"]), int(st["low_streak"]))
				st["low_years"] = int(st["low_years"]) + 1
			else:
				st["low_streak"] = 0
			if ratio >= 3.7:
				st["high_streak"] = int(st["high_streak"]) + 1
				st["max_high_streak"] = maxi(int(st["max_high_streak"]), int(st["high_streak"]))
				st["high_years"] = int(st["high_years"]) + 1
			else:
				st["high_streak"] = 0
			if y > years - 10:
				st["final_sum"] = float(st["final_sum"]) + ratio
				st["final_n"] = int(st["final_n"]) + 1
		# 3. New chronicle events (incremental; safe across compaction).
		var fresh: Array[Dictionary] = []
		for idx: int in range(world.events.size() - 1, -1, -1):
			var e: Dictionary = world.events[idx]
			var eid: int = int(e.get("id", 0))
			if eid <= last_event_id:
				break
			fresh.append(e)
		if not fresh.is_empty():
			var block_idx: int = mini(blocks - 1, (y - 1) / 50)
			events_per_block[block_idx] = int(events_per_block[block_idx]) + fresh.size()
			for fe: Dictionary in fresh:
				var etype: String = str(fe.get("type", ""))
				var tl: String = str(fe.get("title", "")).to_lower()
				event_type_counts[etype] = int(event_type_counts.get(etype, 0)) + 1
				if etype == "diplomacy":
					if tl.contains("pact signed") or tl.contains("swear non-aggression") or tl.contains("forge an alliance") or tl.contains("unite as one realm"):
						treaties_signed_events += 1
						if y > years / 2:
							treaties_signed_second_half_events += 1
						if y > years - 100:
							treaties_signed_last_century_events += 1
				elif etype == "war":
					if tl.contains("declares war"):
						war_declared_events += 1
						var bad_fragments: Array[String] = WarChecks.penalty_cause_fragments(fe.get("causes", []))
						if not bad_fragments.is_empty():
							war_cause_penalty_events += 1
							if war_cause_examples.size() < 3:
								war_cause_examples.append("Y%d %s: %s" % [y, str(fe.get("title", "")), ", ".join(bad_fragments)])
						if y > years / 2:
							wars_declared_second_half_events += 1
						if y > years - 100:
							wars_declared_last_century_events += 1
					elif tl.begins_with("peace agreed"):
						war_peace_events += 1
				elif etype == "settlement" and (tl.contains("abandoned") or tl.contains("last hearths") or tl.contains("go dark")):
					abandoned_events += 1
				elif etype == "economy" and tl.contains("hunger stalks"):
					hunger_events += 1
				elif etype == "work":
					var work_started: bool = tl.contains(" begins the ")
					var work_finished: bool = tl.contains(" completes the ")
					if work_started or work_finished:
						var wcids: Array = fe.get("civ_ids", [])
						work_events.append({
							"year": y,
							"event": "start" if work_started else "complete",
							"civ_id": int(wcids[0]) if not wcids.is_empty() else -1,
							"work_id": _work_id_from_title(str(fe.get("title", "")), work_finished),
						})
			last_event_id = int(world.events[world.events.size() - 1].get("id", last_event_id))
		max_events_seen = maxi(max_events_seen, world.events.size())
		# 4. Trade connectivity sets for this year.
		var routed_sids: Dictionary = {}
		var routed_civs: Dictionary = {}
		for rt: TradeRouteState in world.trade_routes:
			if not rt.active:
				continue
			routed_sids[rt.a_settlement] = true
			routed_sids[rt.b_settlement] = true
			var sa: SettlementState = world.settlement(rt.a_settlement)
			var sb: SettlementState = world.settlement(rt.b_settlement)
			if sa != null:
				routed_civs[sa.civ_id] = true
			if sb != null:
				routed_civs[sb.civ_id] = true
		# 5. Population, tiers, growth, decline, abandonment.
		var alive: Array[CivilizationState] = world.alive_civs()
		var alive_ids: Dictionary = {}
		for c0: CivilizationState in alive:
			alive_ids[c0.id] = true
		min_alive = mini(min_alive, alive.size())
		final_alive = alive.size()
		var current_pop: Dictionary = {}
		var total_pop: float = 0.0
		var max_settle_pop: float = 0.0
		var alive_towns: int = 0
		var alive_cities: int = 0
		var alive_settlements: Array[SettlementState] = []
		for s: SettlementState in world.settlements:
			if s.population < 1.0 or not alive_ids.has(s.civ_id):
				continue
			alive_settlements.append(s)
			current_pop[s.id] = s.population
			total_pop += s.population
			max_settle_pop = maxf(max_settle_pop, s.population)
			if not seen_sids.has(s.id):
				seen_sids[s.id] = true
				if y > 1:
					max_founded_pop = maxf(max_founded_pop, s.population)
				peak_pop[s.id] = s.population
			if float(peak_pop.get(s.id, 0.0)) < s.population:
				peak_pop[s.id] = s.population
			if float(peak_pop[s.id]) >= 80.0 and s.population < float(peak_pop[s.id]) * 0.85:
				declined_sids[s.id] = true
			if s.tier == "City" or s.tier == "Metropolis":
				ever_city_sids[s.id] = true
			if s.tier == "Town":
				alive_towns += 1
			elif s.tier == "City" or s.tier == "Metropolis":
				alive_cities += 1
		towns_at_end = alive_towns
		cities_at_end = alive_cities
		# Detect settlements that disappeared from the map since last year.
		for sid_prev: int in prev_pop:
			if not current_pop.has(sid_prev):
				# Ignore settlements owned by a now-dead realm only if still present;
				# a true disappearance is an abandonment.
				var still_here: bool = false
				for s_chk: SettlementState in world.settlements:
					if s_chk.id == sid_prev:
						still_here = true
						break
				if not still_here:
					disappeared_count += 1
		for s2: SettlementState in alive_settlements:
			if prev_pop.has(s2.id):
				var pp: float = float(prev_pop[s2.id])
				if pp > 30.0:
					var ratio2: float = s2.population / pp
					if ratio2 > max_yoy_growth:
						max_yoy_growth = ratio2
						worst_growth_detail = "%s@Y%d %.2fx" % [s2.name, y, ratio2]
					if ratio2 < max_yoy_decline:
						max_yoy_decline = ratio2
		if prev_total_pop > 100.0:
			max_total_growth = maxf(max_total_growth, total_pop / prev_total_pop)
		prev_pop = current_pop
		prev_total_pop = total_pop
		max_pop_ever = maxf(max_pop_ever, max_settle_pop)
		final_total_pop = total_pop
		# 6. Food security, market connectivity, and prices-in-use.
		var food_sum: float = 0.0
		var pop_sum: float = 0.0
		var civ_settle_counts: Dictionary = {}
		for s_cnt: SettlementState in alive_settlements:
			civ_settle_counts[s_cnt.civ_id] = int(civ_settle_counts.get(s_cnt.civ_id, 0)) + 1
		for s3: SettlementState in alive_settlements:
			food_sum += s3.last_food_ratio * s3.population
			pop_sum += s3.population
			min_settlement_food = minf(min_settlement_food, s3.last_food_ratio)
			if s3.population >= 50.0:
				if s3.last_food_ratio < 0.6:
					low_food_streak[s3.id] = int(low_food_streak.get(s3.id, 0)) + 1
					max_low_food_streak = maxi(max_low_food_streak, int(low_food_streak[s3.id]))
				else:
					low_food_streak[s3.id] = 0
			settlement_years_total += 1
			var has_route: bool = routed_sids.has(s3.id)
			if has_route:
				settlement_route_years += 1
			else:
				if s3.population >= 50.0 and s3.last_food_ratio < 0.85:
					unrouted_hungry_years += 1
					unrouted_hungry_streak[s3.id] = int(unrouted_hungry_streak.get(s3.id, 0)) + 1
					max_unrouted_hungry_streak = maxi(max_unrouted_hungry_streak, int(unrouted_hungry_streak[s3.id]))
				else:
					unrouted_hungry_streak[s3.id] = 0
				if s3.population >= 50.0 and s3.last_food_ratio < 0.8:
					if not food_producer_cache.has(s3.id):
						var has_prod: bool = false
						for bid: String in s3.buildings:
							if int(s3.buildings[bid]) > 0:
								var rec: Dictionary = GameData.buildings.get(bid, {}).get("recipe", {})
								if not rec.is_empty() and GameData.is_food(str(rec.get("output", ""))):
									has_prod = true
									break
						food_producer_cache[s3.id] = has_prod
					if not bool(food_producer_cache[s3.id]):
						isolated_unfed_years += 1
			# A settlement has market access when it has at least one currently
			# trade-eligible partner (set by EconomySim._run_trade). A realm with a
			# single settlement is its own local market chain until it expands.
			var partner_list: Variant = world._trade_partners.get(s3.id, [])
			var has_partner: bool = typeof(partner_list) == TYPE_ARRAY and not (partner_list as Array).is_empty()
			var local_market: bool = int(civ_settle_counts.get(s3.civ_id, 0)) <= 1
			if local_market and not has_partner:
				local_market_years += 1
			var has_market_access: bool = has_partner or local_market
			if y > 3:
				if has_market_access:
					no_partner_streak[s3.id] = 0
				else:
					no_partner_years += 1
					no_partner_streak[s3.id] = int(no_partner_streak.get(s3.id, 0)) + 1
					if int(no_partner_streak[s3.id]) > max_no_partner_streak:
						max_no_partner_streak = int(no_partner_streak[s3.id])
						var c_np: CivilizationState = world.civ(s3.civ_id)
						no_partner_worst_detail = "%s/%s Y%d-Y%d" % [s3.name, c_np.name if c_np != null else "?", y - max_no_partner_streak + 1, y]
			if y == years and not has_market_access:
				no_partner_final += 1
		var cov: float = food_sum / maxf(pop_sum, 1.0)
		food_cov_sum += cov
		food_cov_min = minf(food_cov_min, cov)
		food_cov_final = cov
		for c2: CivilizationState in alive:
			var fs: float = clampf(c2.food_security, 0.0, 1.0)
			realm_food_security_min = minf(realm_food_security_min, fs)
			if fs < 0.6:
				realm_low_security_streak[c2.id] = int(realm_low_security_streak.get(c2.id, 0)) + 1
				max_realm_low_security_streak = maxi(max_realm_low_security_streak, int(realm_low_security_streak[c2.id]))
			else:
				realm_low_security_streak[c2.id] = 0
			# A realm with only one settlement cannot have an inter-settlement route yet.
			if y >= 5 and int(civ_settle_counts.get(c2.id, 0)) >= 2:
				realm_route_warmup_years += 1
				if not routed_civs.has(c2.id):
					realm_no_route_years += 1
					realm_no_route_streak[c2.id] = int(realm_no_route_streak.get(c2.id, 0)) + 1
					if int(realm_no_route_streak[c2.id]) > max_realm_no_route_streak:
						max_realm_no_route_streak = int(realm_no_route_streak[c2.id])
						realm_no_route_worst_detail = "%s Y%d-Y%d" % [c2.name, y - max_realm_no_route_streak + 1, y]
				else:
					realm_no_route_streak[c2.id] = 0
		# 7. Technology checkpoints.
		var max_techs_now: int = 0
		var total_techs_now: int = 0
		var any_full_now: bool = false
		for c3: CivilizationState in alive:
			var tc: int = c3.techs.size()
			max_techs_now = maxi(max_techs_now, tc)
			total_techs_now += tc
			if tc >= tech_total:
				any_full_now = true
				if first_full_tree_year < 0:
					first_full_tree_year = y
		if y == 100:
			tech_max_at_100 = max_techs_now
			tech_total_at_100 = total_techs_now
			any_full_at_100 = any_full_now
			event_count_at_100 = world.events.size()
		tech_max_end = max_techs_now
		tech_total_end = total_techs_now
		# 8. Diplomacy and war.
		wars_declared_end = world.wars.size()
		wars_concluded_end = 0
		active_wars_end = 0
		for w: WarState in world.wars:
			if w.active:
				active_wars_end += 1
			else:
				wars_concluded_end += 1
		max_active_wars = maxi(max_active_wars, active_wars_end)
		if active_wars_end > 0:
			active_war_years += 1
			war_streak += 1
			max_active_war_streak = maxi(max_active_war_streak, war_streak)
			peace_streak = 0
		else:
			peace_streak += 1
			max_peace_streak = maxi(max_peace_streak, peace_streak)
			war_streak = 0
		var active_kind_set: Dictionary = {}
		for c4: CivilizationState in alive:
			for other_key: String in c4.treaties:
				var td: Dictionary = c4.treaties[other_key]
				for kind: String in ["trade", "non_aggression", "alliance"]:
					if bool(td.get(kind, false)):
						var a_id: int = mini(c4.id, int(other_key))
						var b_id: int = maxi(c4.id, int(other_key))
						active_kind_set["%d:%d:%s" % [a_id, b_id, kind]] = true
		active_treaties_end = active_kind_set.size()
		max_active_treaties = maxi(max_active_treaties, active_treaties_end)
		# 9. Mid-campaign save/determinism probe at the fixed checkpoint.
		if profile_index == 0 and y == SAVE_CHECKPOINT_YEAR:
			save_ctx = _save_probe_begin(world, profile_index)
		if profile_index == 0 and not save_ctx.is_empty() and save_ctx.has("expected_state") \
				and not bool(save_ctx.get("finished", false)) \
				and world.year >= int(save_ctx["check_year"]):
			_save_probe_finish(save_ctx, world)

	# If the continuation check year somehow lies beyond the horizon, compare at the end.
	if profile_index == 0 and not save_ctx.is_empty() and save_ctx.has("expected_state") and not bool(save_ctx.get("finished", false)):
		_save_probe_finish(save_ctx, world)

	var elapsed_ms: int = Time.get_ticks_msec() - t0

	# ------------------------------ FINAL CHECKS ------------------------------
	var event_problems: Array[String] = _chronicle_problems(world)
	var causal: Dictionary = _chronicle_causal_stats(world)
	var min_block_added: int = 999999
	for bcount: Variant in events_per_block:
		min_block_added = mini(min_block_added, int(bcount))
	if events_per_block.is_empty():
		min_block_added = 0
	var final_digest: String = _exact_digest(world)
	var final_json_digest: String = JSON.stringify(world.to_dict()).sha256_text()
	var work_m: Dictionary = _build_work_metrics(world, work_events, years)
	var work_start_events: int = int(work_m["work_starts"])
	var work_complete_events: int = int(work_m["work_completions"])
	var first_work_start_year: int = int(work_m["first_work_start_year"])
	var first_work_complete_year: int = int(work_m["first_work_completion_year"])
	var last_work_complete_year: int = int(work_m["last_work_completion_year"])
	var late_work_complete_years: Array = work_m["late_work_complete_years"]
	var works_completed_end: int = int(work_m["works_completed_end"])
	var works_active_end: int = int(work_m["works_active_end"])
	var works_foreclosed_end: int = int(work_m["works_foreclosed_end"])
	var realms_with_works: int = int(work_m["realms_with_works"])
	var work_state_bad: Array = work_m["work_state_bad"]
	var prestige_end_max: float = float(work_m["prestige_end_max"])
	var prestige_end_min: float = float(work_m["prestige_end_min"])
	var prestige_spread: float = float(work_m["prestige_spread"])
	var distinct_prestige_end_count: int = int(work_m["distinct_prestige_end"])
	var traditions_end: Dictionary = work_m["traditions_end"]
	var distinct_traditions_end: int = int(work_m["distinct_traditions_end"])
	var work_realms_end: Array = work_m["work_realms_end"]
	var pair_war_counts: Dictionary = {}
	var max_pair_wars: int = 0
	var max_pair_wars_pair: String = ""
	for w_count: WarState in world.wars:
		var pk: String = "%d:%d" % [mini(w_count.attacker, w_count.defender), maxi(w_count.attacker, w_count.defender)]
		pair_war_counts[pk] = int(pair_war_counts.get(pk, 0)) + 1
		if int(pair_war_counts[pk]) > max_pair_wars:
			max_pair_wars = int(pair_war_counts[pk])
			var ca: CivilizationState = world.civ(mini(w_count.attacker, w_count.defender))
			var cb: CivilizationState = world.civ(maxi(w_count.attacker, w_count.defender))
			max_pair_wars_pair = "%s–%s" % [ca.name if ca != null else "?", cb.name if cb != null else "?"]

	# 1. Numeric sanity.
	_add_check(checks, "numeric sanity (stocks, treasury, population, satisfied needs)", numeric_fail_count == 0,
		"clean over %d years" % years if numeric_fail_count == 0 else "%d bad values in %d years: %s" % [numeric_fail_count, numeric_fail_years, _join_limited(numeric_samples, 4)])

	# 2. Price bands.
	var price_bad: Array[String] = []
	var max_extreme_streak: int = 0
	var extreme_share_max: float = 0.0
	var final_mean_bad: Array[String] = []
	for rid2: String in GameData.resources:
		var st2: Dictionary = price_stats[rid2]
		max_extreme_streak = maxi(max_extreme_streak, maxi(int(st2["max_low_streak"]), int(st2["max_high_streak"])))
		var share: float = float(int(st2["low_years"]) + int(st2["high_years"])) / maxf(float(years), 1.0)
		extreme_share_max = maxf(extreme_share_max, share)
		var final_mean: float = float(st2["final_sum"]) / maxf(float(st2["final_n"]), 1.0)
		if int(st2["out_of_band"]) > 0:
			price_bad.append("%s out-of-band %d years" % [rid2, int(st2["out_of_band"])])
		if int(st2["max_low_streak"]) > 15 or int(st2["max_high_streak"]) > 15:
			price_bad.append("%s pinned %d years" % [rid2, maxi(int(st2["max_low_streak"]), int(st2["max_high_streak"]))])
		if share > 0.2:
			price_bad.append("%s at extremes %.0f%% of years" % [rid2, share * 100.0])
		if final_mean < 0.5 or final_mean > 2.5:
			final_mean_bad.append("%s final mean %.2fx" % [rid2, final_mean])
	_add_check(checks, "prices stay in sane bands around base values", price_bad.is_empty() and price_oob_count == 0 and final_mean_bad.is_empty(),
		"ratio %.2fx..%.2fx (low %s, high %s), max extreme streak %dy, max extreme share %.0f%%%s" % [
			price_min_global, price_max_global, price_worst_low, price_worst_high, max_extreme_streak, extreme_share_max * 100.0,
			"" if price_bad.is_empty() and price_oob_count == 0 and final_mean_bad.is_empty() else "; " + _join_limited(price_bad + final_mean_bad, 5)])

	# 3. Population viability.
	_add_check(checks, "population survives in every sample and at the end", final_total_pop > 0.0 and final_alive >= 1 and min_alive >= 1,
		"min alive=%d, final alive=%d, final pop=%d, max settlement pop=%d" % [min_alive, final_alive, int(final_total_pop), int(max_pop_ever)])

	# 4. Cities and founding bands.
	var city_bad: Array[String] = []
	if ever_city_sids.size() < 1:
		city_bad.append("no settlement ever reached City")
	if max_founded_pop > 160.0:
		city_bad.append("founded settlement began with %.0f people" % max_founded_pop)
	if initial_max_pop > 300.0:
		city_bad.append("initial capital pop %.0f" % initial_max_pop)
	_add_check(checks, "settlements grow from founding bands into cities", city_bad.is_empty(),
		"cities=%d towns_at_end=%d max_founded_pop=%.0f initial_max_pop=%.0f%s" % [ever_city_sids.size(), towns_at_end, max_founded_pop, initial_max_pop,
			"" if city_bad.is_empty() else "; " + _join_limited(city_bad)])

	# 5. Plausible growth and decline.
	var decline_total: int = declined_sids.size() + abandoned_events
	var growth_bad: Array[String] = []
	if max_yoy_growth > 1.8:
		growth_bad.append("settlement boom %s" % worst_growth_detail)
	if max_total_growth > 1.6:
		growth_bad.append("total population jumped %.2fx in one year" % max_total_growth)
	var migration_events_count: int = int(event_type_counts.get("migration", 0))
	if migration_events_count < 1:
		growth_bad.append("no migration events")
	_add_check(checks, "population growth stays gradual (no teleport booms)", growth_bad.is_empty(),
		"max settlement yoy %.2fx (%s), max total yoy %.2fx, max decline %.2fx, declined/abandoned=%d, migration events=%d" % [max_yoy_growth, worst_growth_detail, max_total_growth, max_yoy_decline, decline_total, migration_events_count])

	# 6. Technology progression.
	var tech_bad: Array[String] = []
	if tech_max_at_100 < 8:
		tech_bad.append("only %d techs by Y100" % tech_max_at_100)
	if tech_max_at_100 >= tech_total:
		tech_bad.append("finished full tree by Y100")
	if first_full_tree_year > 0 and first_full_tree_year <= 100:
		tech_bad.append("first full tree at Y%d" % first_full_tree_year)
	if tech_max_end < 15:
		tech_bad.append("only %d techs at end" % tech_max_end)
	_add_check(checks, "technology advances without finishing in the first century", tech_bad.is_empty(),
		"Y100 max=%d/%d (sum=%d), first full tree Y%d, end max=%d (sum=%d)%s" % [tech_max_at_100, tech_total, tech_total_at_100, first_full_tree_year, tech_max_end, tech_total_end,
			"" if tech_bad.is_empty() else "; " + _join_limited(tech_bad)])

	# 6b. Late-game Great Works after mastery.
	var work_bad: Array[String] = []
	if work_start_events < 1 or work_complete_events < 1:
		work_bad.append("no completed Great Work (%d started, %d completed)" % [work_start_events, work_complete_events])
	if first_work_start_year <= 0 or first_work_complete_year <= 0:
		work_bad.append("works never started or finished")
	if first_full_tree_year > 0 and first_work_start_year > 0 and first_work_start_year < first_full_tree_year:
		work_bad.append("work began Y%d before first mastery Y%d" % [first_work_start_year, first_full_tree_year])
	if works_completed_end < 1 or realms_with_works < 1:
		work_bad.append("no works held at end (%d across %d realms)" % [works_completed_end, realms_with_works])
	if works_foreclosed_end < 1:
		work_bad.append("no branch works foreclosed by tradition")
	if distinct_traditions_end < 2:
		work_bad.append("only %d tradition(s) chosen by living realms" % distinct_traditions_end)
	if works_active_end < 1:
		work_bad.append("all Great Work paths finished before Y%d" % years)
	var late_work_complete_events: int = late_work_complete_years.size()
	if late_work_complete_events < 1 or last_work_complete_year <= years - 25:
		work_bad.append("no work completion after Y%d (last finish Y%d)" % [years - 25, last_work_complete_year])
	if distinct_prestige_end_count < 2 or prestige_spread < 2.0:
		work_bad.append("prestige converged (spread %.1f, %d distinct values)" % [prestige_spread, distinct_prestige_end_count])
	if world.era_index != TechnologySim.AGE_NAMES.size() - 1:
		work_bad.append("final era is %s, not Age of Great Works" % world.era_name)
	if not work_state_bad.is_empty():
		work_bad.append("state: " + _join_limited(work_state_bad, 3))
	_add_check(checks, "Great Works give meaning to mastery after the tech tree finishes", work_bad.is_empty(),
		"starts=%d completions=%d (first start Y%d, first finish Y%d, last finish Y%d, late>Y%d=%d, first full tree Y%d), completed at end=%d across %d realms, active=%d, foreclosed=%d (no upkeep/decay rule, so abandonment does not apply), traditions=%d (%s), prestige min=%d max=%d spread=%.1f distinct=%d, era=%s%s" % [
			work_start_events, work_complete_events, first_work_start_year, first_work_complete_year, last_work_complete_year, years - 25, late_work_complete_events, first_full_tree_year,
			works_completed_end, realms_with_works, works_active_end, works_foreclosed_end,
			distinct_traditions_end, str(traditions_end.keys()), int(round(prestige_end_min)), int(round(prestige_end_max)), prestige_spread, distinct_prestige_end_count, world.era_name,
			"" if work_bad.is_empty() else "; " + _join_limited(work_bad)])

	# 7. Diplomacy and war.
	var diplo_bad: Array[String] = []
	if wars_declared_end < 1 or wars_concluded_end < 1:
		diplo_bad.append("wars %d declared/%d concluded" % [wars_declared_end, wars_concluded_end])
	if wars_declared_end > int(years / 8) + 1:
		diplo_bad.append("too many wars: %d declared in %d years" % [wars_declared_end, years])
	if max_pair_wars > 14:
		diplo_bad.append("%s fought %d wars" % [max_pair_wars_pair, max_pair_wars])
	if active_war_years < 1:
		diplo_bad.append("no active war in any sampled year")
	if float(active_war_years) / float(years) > 0.85:
		diplo_bad.append("at war in %.0f%% of years" % (100.0 * float(active_war_years) / float(years)))
	if max_active_war_streak > 40:
		diplo_bad.append("continuous war streak %dy" % max_active_war_streak)
	if treaties_signed_events < 1 or max_active_treaties < 1:
		diplo_bad.append("treaties signed=%d max active=%d" % [treaties_signed_events, max_active_treaties])
	if max_peace_streak > 200:
		diplo_bad.append("peace streak %dy" % max_peace_streak)
	if wars_declared_second_half_events < 1:
		diplo_bad.append("no war declared in the second half")
	if treaties_signed_second_half_events < 1:
		diplo_bad.append("no treaty signed in the second half")
	if wars_declared_last_century_events < 1:
		diplo_bad.append("no war declared in the last century")
	if treaties_signed_last_century_events < 1:
		diplo_bad.append("no treaty signed in the last century")
	_add_check(checks, "wars are declared and concluded, with neither permanent war nor permanent peace", diplo_bad.is_empty(),
		"wars %d declared/%d concluded, active war years=%d (max streak=%dy, max concurrent=%d, max pair=%d %s), peace streak max=%dy, treaties signed=%d max_in_force=%d, 2nd-half wars=%d treaties=%d, last-century wars=%d treaties=%d%s" % [
			wars_declared_end, wars_concluded_end, active_war_years, max_active_war_streak, max_active_wars, max_pair_wars, max_pair_wars_pair, max_peace_streak, treaties_signed_events, max_active_treaties, wars_declared_second_half_events, treaties_signed_second_half_events, wars_declared_last_century_events, treaties_signed_last_century_events,
			"" if diplo_bad.is_empty() else "; " + _join_limited(diplo_bad)])
	# Scan every saved war record as well as the declaration events for penalty text.
	var war_record_checked: int = 0
	var war_record_penalty: int = 0
	for wr: WarState in world.wars:
		war_record_checked += 1
		var bad_record: Array[String] = WarChecks.penalty_cause_fragments(wr.cause)
		if not bad_record.is_empty():
			war_record_penalty += 1
			if war_cause_examples.size() < 3:
				war_cause_examples.append("war record %d: %s" % [wr.id, ", ".join(bad_record)])
	var war_cause_bad: Array[String] = []
	if war_cause_penalty_events > 0:
		war_cause_bad.append("%d declarations cite penalties" % war_cause_penalty_events)
	if war_record_penalty > 0:
		war_cause_bad.append("%d war records cite penalties" % war_record_penalty)
	if war_declared_events < 1 or war_record_checked < 1:
		war_cause_bad.append("no declarations scanned (events=%d records=%d)" % [war_declared_events, war_record_checked])
	_add_check(checks, "war declarations cite only motives for war, never weariness penalties", war_cause_bad.is_empty(),
		"declarations scanned=%d, war records scanned=%d, penalty causes=%d%s" % [
			war_declared_events, war_record_checked, war_cause_penalty_events + war_record_penalty,
			"" if war_cause_bad.is_empty() else "; " + _join_limited(war_cause_bad + war_cause_examples, 4)])

	# 8. Food and market chain.
	var market_bad: Array[String] = []
	var avg_food_cov: float = food_cov_sum / float(maxi(1, years))
	if avg_food_cov < 0.88:
		market_bad.append("average food coverage %.2f" % avg_food_cov)
	if max_low_food_streak > 3:
		market_bad.append("settlement food<0.6 for %dy" % max_low_food_streak)
	if realm_food_security_min < 0.5:
		market_bad.append("realm food security dipped to %.2f" % realm_food_security_min)
	if max_realm_low_security_streak > 3:
		market_bad.append("realm food<0.6 for %dy" % max_realm_low_security_streak)
	var realm_route_miss_share: float = float(realm_no_route_years) / maxf(float(realm_route_warmup_years), 1.0)
	if realm_route_miss_share > 0.1:
		market_bad.append("active trade missing for %.0f%% of realm-years" % (realm_route_miss_share * 100.0))
	var settlement_route_share: float = float(settlement_route_years) / maxf(float(settlement_years_total), 1.0)
	if max_realm_no_route_streak > 5:
		market_bad.append("multi-settlement realm had no active trade route for %dy (%s)" % [max_realm_no_route_streak, realm_no_route_worst_detail])
	if max_no_partner_streak > 2:
		market_bad.append("settlement had no market access for %dy (%s)" % [max_no_partner_streak, no_partner_worst_detail])
	if no_partner_final > 0:
		market_bad.append("%d settlements had no market partner at the end" % no_partner_final)
	if unrouted_hungry_years > 0 and max_unrouted_hungry_streak > 2:
		market_bad.append("unrouted hungry settlement for %dy" % max_unrouted_hungry_streak)
	if isolated_unfed_years > 0:
		market_bad.append("%d isolated unfed settlement-years" % isolated_unfed_years)
	_add_check(checks, "every settlement stays fed and connected to a working market chain", market_bad.is_empty(),
		"avg food=%.3f min=%.2f final=%.2f min settlement=%.2f, low-food streak=%dy, realm low-security streak=%dy, multi-settlement realm route-miss=%.1f%% (max gap %dy), active route coverage=%.0f%%, single-settlement local-market years=%d, no-market-access settlement-years=%d (max %dy, final %d), unrouted hungry=%d (max %dy), isolated unfed=%d%s" % [
			avg_food_cov, food_cov_min, food_cov_final, min_settlement_food, max_low_food_streak, max_realm_low_security_streak,
			realm_route_miss_share * 100.0, max_realm_no_route_streak, settlement_route_share * 100.0,
			local_market_years, no_partner_years, max_no_partner_streak, no_partner_final, unrouted_hungry_years, max_unrouted_hungry_streak, isolated_unfed_years,
			"" if market_bad.is_empty() else "; " + _join_limited(market_bad)])

	# 8b. Living planet: weather, ecology, wildlife and cause-driven natural events.
	var planet_bad: Array[String] = []
	var p_wild: float = float(world.planet.get("wildlife_index", 0.0))
	var p_veg: float = float(world.planet.get("vegetation_index", 0.0))
	var p_ero: float = float(world.planet.get("erosion_index", 0.0))
	var p_water: float = float(world.planet.get("water_index", 0.0))
	if p_wild < 0.05 or p_wild > 1.0:
		planet_bad.append("wildlife index %.2f" % p_wild)
	if p_veg < 0.05 or p_veg > 1.0:
		planet_bad.append("vegetation index %.2f" % p_veg)
	if p_ero < 0.0 or p_ero > 1.0:
		planet_bad.append("erosion index %.2f" % p_ero)
	if p_water < 0.15 or p_water > 1.0:
		planet_bad.append("water index %.2f" % p_water)
	var planet_event_total: int = int(world.planet.get("blights", 0)) + int(world.planet.get("wildlife_plagues", 0)) + int(world.planet.get("severe_weather", 0)) + int(world.planet.get("discoveries", 0)) + int(world.planet.get("migrations", 0)) + int(world.planet.get("degraded_regions", 0)) + int(world.planet.get("recovered_regions", 0))
	if planet_event_total < 1:
		planet_bad.append("no planet events recorded")
	var planet_region_bad: int = 0
	for rp: RegionState in world.regions:
		if not rp.land:
			continue
		if rp.weather == "" or rp.vegetation < 0.0 or rp.vegetation > 1.0 or rp.erosion < 0.0 or rp.erosion > 1.0 or rp.water_table < 0.0 or rp.water_table > 1.0 or rp.wildlife_health < 0.0 or rp.wildlife_health > 1.0:
			planet_region_bad += 1
	if planet_region_bad > 0:
		planet_bad.append("%d districts with invalid planet fields" % planet_region_bad)
	_add_check(checks, "planet ecology, weather and wildlife stay alive with cause-driven events", planet_bad.is_empty(),
		"wildlife %.2f, vegetation %.2f, erosion %.2f, water %.2f, snow %.2f; events: blights=%d plagues=%d severe=%d discoveries=%d migrations=%d degraded=%d recovered=%d forage=%.0f%s" % [
			p_wild, p_veg, p_ero, p_water, float(world.planet.get("snow_index", 0.0)), int(world.planet.get("blights", 0)), int(world.planet.get("wildlife_plagues", 0)),
			int(world.planet.get("severe_weather", 0)), int(world.planet.get("discoveries", 0)), int(world.planet.get("migrations", 0)), int(world.planet.get("degraded_regions", 0)),
			int(world.planet.get("recovered_regions", 0)), float(world.planet.get("forage_relief", 0.0)),
			"" if planet_bad.is_empty() else "; " + _join_limited(planet_bad, 4)])

	# 9. Chronicle growth and causal integrity.
	var chron_bad: Array[String] = []
	if not event_problems.is_empty():
		chron_bad.append("link errors: " + _join_limited(event_problems, 4))
	if world.events.size() < 1200:
		chron_bad.append("only %d events at end" % world.events.size())
	if min_block_added < 30:
		chron_bad.append("a 50y block added only %d events" % min_block_added)
	if int(causal["with_cause_ids"]) < 20:
		chron_bad.append("only %d events cite causes" % int(causal["with_cause_ids"]))
	if int(causal["with_followed"]) < 10:
		chron_bad.append("only %d events have consequences" % int(causal["with_followed"]))
	if int(causal["chain2"]) < 1:
		chron_bad.append("no multi-step causal chain")
	if max_events_seen > Chronicle.MAX_EVENTS:
		chron_bad.append("archive exceeded %d (%d)" % [Chronicle.MAX_EVENTS, max_events_seen])
	if event_count_at_100 > 0 and world.events.size() <= event_count_at_100 and max_events_seen < Chronicle.MAX_EVENTS:
		chron_bad.append("archive did not grow after Y100")
	_add_check(checks, "chronicle grows with genuine causal links", chron_bad.is_empty(),
		"events=%d (initial %d, at Y100 %d, max seen %d, min 50y block=%d), cause-linked=%d, followed=%d, chains 2-step=%d 3-step=%d, types=%s%s" % [
			world.events.size(), event_count_initial, event_count_at_100, max_events_seen, min_block_added,
			int(causal["with_cause_ids"]), int(causal["with_followed"]), int(causal["chain2"]), int(causal["chain3"]), str(event_type_counts),
			"" if chron_bad.is_empty() else "; " + _join_limited(chron_bad)])

	# 10. Mid-campaign save/determinism (profile 0).
	if profile_index == 0:
		if save_ctx.is_empty():
			_add_check(checks, "mid-campaign save round-trips exactly and continuation matches", false, "save probe did not run")
		else:
			var rt_ok: bool = bool(save_ctx.get("roundtrip_ok", false))
			var cont_ok: bool = bool(save_ctx.get("continuation_ok", false))
			_add_check(checks, "mid-campaign save round-trips exactly and continuation matches", rt_ok and cont_ok,
				"roundtrip %s (%s); continuation %s (%s)" % [str(rt_ok), str(save_ctx.get("roundtrip_detail", save_ctx.get("detail", ""))), str(cont_ok), str(save_ctx.get("continuation_detail", "not reached"))])
		var comp: Dictionary = _compaction_check()
		_add_check(checks, "chronicle compaction keeps references valid", bool(comp.get("ok", false)), str(comp.get("detail", "")))

	metrics = {
		"id": str(prof["id"]), "name": str(prof["name"]), "seed": int(prof["seed"]), "years": years,
		"settings": prof["settings"].duplicate(true),
		"elapsed_ms": elapsed_ms,
		"final_pop": int(final_total_pop), "max_settlement_pop": int(max_pop_ever),
		"cities_at_end": cities_at_end, "towns_at_end": towns_at_end, "ever_cities": ever_city_sids.size(),
		"settlements_at_end": world.settlements.size(),
		"declined_or_abandoned": decline_total, "declined_settlements": declined_sids.size(),
		"disappeared_settlements": disappeared_count, "abandoned_events": abandoned_events,
		"max_yoy_growth": max_yoy_growth, "max_yoy_decline": max_yoy_decline, "max_total_growth": max_total_growth,
		"wars_declared": wars_declared_end, "wars_concluded": wars_concluded_end, "active_wars_end": active_wars_end,
		"active_war_years": active_war_years, "max_active_war_streak": max_active_war_streak, "max_peace_streak": max_peace_streak,
		"treaties_signed_events": treaties_signed_events, "max_active_treaties": max_active_treaties,
		"wars_declared_second_half_events": wars_declared_second_half_events,
		"treaties_signed_second_half_events": treaties_signed_second_half_events,
		"wars_declared_last_century_events": wars_declared_last_century_events,
		"treaties_signed_last_century_events": treaties_signed_last_century_events,
		"war_declared_events": war_declared_events, "war_peace_events": war_peace_events,
		"war_penalty_causes": war_cause_penalty_events + war_record_penalty,
		"hunger_events": hunger_events,
		"min_alive": min_alive, "final_alive": final_alive,
		"tech_max_at_100": tech_max_at_100, "tech_total_at_100": tech_total_at_100, "tech_any_full_at_100": any_full_at_100,
		"first_full_tree_year": first_full_tree_year, "tech_max_end": tech_max_end, "tech_total_end": tech_total_end, "tech_total": tech_total,
		"work_events": work_events,
		"final_era": world.era_name, "final_era_index": world.era_index,
		"works_completed_end": works_completed_end, "works_active_end": works_active_end, "works_foreclosed_end": works_foreclosed_end,
		"realms_with_works": realms_with_works,
		"traditions_end": traditions_end, "distinct_traditions_end": distinct_traditions_end, "work_realms_end": work_realms_end,
		"prestige_end_min": prestige_end_min, "prestige_end_max": prestige_end_max, "prestige_spread": prestige_spread,
		"distinct_prestige_end": distinct_prestige_end_count,
		"max_pair_wars": max_pair_wars, "max_pair_wars_pair": max_pair_wars_pair,
		"price_min": price_min_global, "price_max": price_max_global, "price_worst_low": price_worst_low, "price_worst_high": price_worst_high,
		"max_price_extreme_streak": max_extreme_streak, "max_price_extreme_share": extreme_share_max,
		"avg_food_coverage": avg_food_cov, "min_food_coverage": food_cov_min, "final_food_coverage": food_cov_final,
		"min_settlement_food": min_settlement_food, "max_low_food_streak": max_low_food_streak,
		"realm_food_security_min": realm_food_security_min, "max_realm_low_security_streak": max_realm_low_security_streak,
		"realm_route_miss_share": realm_route_miss_share, "max_realm_no_route_streak": max_realm_no_route_streak,
		"settlement_route_share": settlement_route_share,
		"local_market_years": local_market_years,
		"no_partner_years": no_partner_years, "max_no_partner_streak": max_no_partner_streak,
		"no_partner_worst_detail": no_partner_worst_detail, "realm_no_route_worst_detail": realm_no_route_worst_detail,
		"no_partner_final": no_partner_final,
		"unrouted_hungry_years": unrouted_hungry_years, "isolated_unfed_years": isolated_unfed_years,
		"events": world.events.size(), "events_initial": event_count_initial, "events_at_100": event_count_at_100, "max_events_seen": max_events_seen,
		"min_50y_block_events": min_block_added,
		"events_with_causes": int(causal["with_cause_ids"]), "events_with_followed": int(causal["with_followed"]),
		"causal_chains_2": int(causal["chain2"]), "causal_chains_3": int(causal["chain3"]),
		"event_type_counts": event_type_counts,
		"treasury_end_max": _max_treasury(world),
		"planet": world.planet.duplicate(true),
		"digest": final_digest, "json_digest": final_json_digest,
	}
	if profile_index == 0:
		metrics["save_roundtrip_ok"] = bool(save_ctx.get("roundtrip_ok", false))
		metrics["save_continuation_ok"] = bool(save_ctx.get("continuation_ok", false))
	var report: Dictionary = {"id": str(prof["id"]), "name": str(prof["name"]), "seed": int(prof["seed"]), "years": years, "elapsed_ms": elapsed_ms, "checks": checks, "metrics": metrics}
	report["ok"] = _all_ok(checks)
	return report


static func _all_ok(checks: Array) -> bool:
	for c: Variant in checks:
		if not bool((c as Dictionary).get("ok", false)):
			return false
	return true


static func _max_treasury(world: WorldState) -> float:
	var m: float = 0.0
	for c: CivilizationState in world.civs:
		m = maxf(m, c.treasury)
	return m


# ---------------------------- PARALLEL RUNNER ------------------------------


static func run_all_parallel(timeout_sec: float = 600.0) -> Dictionary:
	var t0: int = Time.get_ticks_msec()
	var results_dir: String = ProjectSettings.globalize_path("user://test_soak_results")
	DirAccess.make_dir_recursive_absolute(results_dir)
	var exe: String = OS.get_executable_path()
	var project_dir: String = ProjectSettings.globalize_path("res://")
	var files: Array[String] = []
	var pids: Array[int] = []
	for i: int in range(PROFILES.size()):
		var out_path: String = results_dir.path_join("profile_%d.json" % i)
		if FileAccess.file_exists(out_path):
			DirAccess.remove_absolute(out_path)
		files.append(out_path)
		var args: PackedStringArray = ["--headless", "--path", project_dir, "--script", "res://tests/soak_worker.gd", "--", "--profile=%d" % i, "--out=%s" % out_path]
		var pid: int = OS.create_process(exe, args)
		pids.append(pid)
	var deadline: int = Time.get_ticks_msec() + int(timeout_sec * 1000.0)
	var finished: bool = false
	while Time.get_ticks_msec() < deadline:
		var alive_count: int = 0
		for pid: int in pids:
			if pid > 0 and OS.is_process_running(pid):
				alive_count += 1
		if alive_count == 0:
			finished = true
			break
		OS.delay_msec(150)
	if not finished:
		for pid2: int in pids:
			if pid2 > 0 and OS.is_process_running(pid2):
				OS.kill(pid2)
	var reports: Array = []
	var all_checks: Array = []
	var failed_checks: Array = []
	var worker_failures: Array[String] = []
	for i2: int in range(PROFILES.size()):
		var path: String = files[i2]
		if not FileAccess.file_exists(path):
			worker_failures.append("worker %d (%s) produced no report%s" % [i2, str(PROFILES[i2]["id"]), "" if finished else " before timeout"])
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) != TYPE_DICTIONARY:
			worker_failures.append("worker %d report is not valid JSON" % i2)
			continue
		var rep: Dictionary = parsed
		reports.append(rep)
		for c: Variant in rep.get("checks", []):
			var cd: Dictionary = c
			var entry: Dictionary = {"profile": str(rep.get("id", "?")), "name": str(cd.get("name", "")), "ok": bool(cd.get("ok", false)), "detail": str(cd.get("detail", ""))}
			all_checks.append(entry)
			if not bool(entry["ok"]):
				failed_checks.append(entry)
	# Global cross-seed checks.
	var global_checks: Array = []
	var digests: Dictionary = {}
	var declines: int = 0
	var decline_details: Array[String] = []
	var sizes: Dictionary = {}
	for rep2: Variant in reports:
		var rd: Dictionary = rep2
		var m: Dictionary = rd.get("metrics", {})
		digests[str(m.get("digest", ""))] = true
		var dtotal: int = int(m.get("declined_or_abandoned", 0))
		declines += dtotal
		decline_details.append("%s=%d" % [str(rd.get("id", "?")), dtotal])
		sizes[str((rd.get("metrics", {}) as Dictionary).get("settings", {}).get("size", "?"))] = true
	global_checks.append({"profile": "all", "name": "distinct seeds produce distinct histories", "ok": reports.size() == PROFILES.size() and digests.size() == PROFILES.size(), "detail": "%d reports, %d distinct digests" % [reports.size(), digests.size()]})
	global_checks.append({"profile": "all", "name": "some settlements decline or are abandoned across the soak", "ok": declines >= 1, "detail": "declined/abandoned: %s" % ", ".join(decline_details)})
	global_checks.append({"profile": "all", "name": "soak covers both small and large worlds", "ok": sizes.has("small") and sizes.has("large"), "detail": "sizes covered: %s" % str(sizes.keys())})
	for gc: Variant in global_checks:
		var gcd: Dictionary = gc
		all_checks.append(gcd)
		if not bool(gcd["ok"]):
			failed_checks.append(gcd)
	for wf: String in worker_failures:
		var wcheck: Dictionary = {"profile": "all", "name": "soak worker completed", "ok": false, "detail": wf}
		all_checks.append(wcheck)
		failed_checks.append(wcheck)
	return {
		"reports": reports, "checks": all_checks, "global_checks": global_checks,
		"failed": failed_checks, "worker_failures": worker_failures,
		"elapsed_ms": Time.get_ticks_msec() - t0, "finished": finished
	}


static func format_summary(summary: Dictionary) -> String:
	var lines: Array[String] = []
	for rep: Variant in summary.get("reports", []):
		var r: Dictionary = rep
		var m: Dictionary = r.get("metrics", {})
		var work_complete_count: int = 0
		for we: Variant in m.get("work_events", []):
			if typeof(we) == TYPE_DICTIONARY and str((we as Dictionary).get("event", "")) == "complete":
				work_complete_count += 1
		lines.append("  [%s] seed=%d years=%d time=%.1fs pop=%d cities=%d techY100=%d/%d wars=%d/%d(maxpair=%d) works=%d/%d treaties=%d events=%d" % [
			str(r.get("id", "?")), int(r.get("seed", 0)), int(r.get("years", 0)), float(r.get("elapsed_ms", 0)) / 1000.0,
			int(m.get("final_pop", 0)), int(m.get("ever_cities", 0)), int(m.get("tech_max_at_100", 0)), int(m.get("tech_total", 0)),
			int(m.get("wars_declared", 0)), int(m.get("wars_concluded", 0)), int(m.get("max_pair_wars", 0)),
			work_complete_count, int(m.get("works_completed_end", 0)), int(m.get("treaties_signed_events", 0)), int(m.get("events", 0))])
	lines.append("  checks: %d total, %d failed, wall=%.1fs" % [summary.get("checks", []).size(), summary.get("failed", []).size(), float(summary.get("elapsed_ms", 0)) / 1000.0])
	return "\n".join(lines)
