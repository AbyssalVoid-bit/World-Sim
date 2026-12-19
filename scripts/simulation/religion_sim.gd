class_name ReligionSim
extends RefCounted
const Prof = preload("res://scripts/simulation/sim_profiler.gd")
## Living religious simulation: emergence, founders, deities, doctrines, texts,
## temples/holy sites, clergy, festivals, pilgrimage, conversion, tolerance,
## state religions, theocracies, secularisation, reforms, syncretism and schisms.

const NAME_HEADS: Array[String] = ["Order", "Way", "Covenant", "Path", "Circle", "Communion", "Dawn", "Flame", "River", "Star"]
const NAME_PREFIX: Dictionary = {
	"Order": ["of the Radiant", "of the Quiet", "of the Golden", "of the Eternal"],
	"Way": ["of the River", "of the Open Hand", "of the Morning", "of the Deep Root"],
	"Covenant": ["of the Hearth", "of the Silver Tide", "of the High Wind", "of the First Fire"],
	"Path": ["of Seven Stars", "of the Turning Leaf", "of the Long Road", "of Still Water"],
	"Circle": ["of the Sun", "of the Grove", "of the Tides", "of the Ancestors"],
	"Communion": ["of the Blessed", "of the Harvest", "of the Moon", "of the Mountain"],
	"Dawn": ["of the East Wind", "of the New Seed", "of the Clear Sky", "of the Morning Bell"],
	"Flame": ["of the Undying Hearth", "of the Forge", "of the Long Night", "of the Bright Peak"],
	"River": ["of Ten Bridges", "of the Silver Ford", "of the Lifegiving", "of the Low Valley"],
	"Star": ["of the Wandering", "of the Northern Crown", "of the Silent Sky", "of the Guiding Light"]
}
const DEITIES: Array[String] = [
	"the Radiant Sun", "the River Mother", "the Sky Father", "the Weaving Sisters",
	"the Quiet Moon", "the Ancient Grove", "the Storm Lord", "the Grain Spirit",
	"the First Ancestor", "the Unmoved Mountain", "the Sea Serpent", "the Hearth Flame"
]
const PROPHET_TITLES: Array[String] = ["prophet", "seer", "reformer", "holy wanderer", "oracle", "shepherd", "sage"]
const CLERGY_TITLES: Array[String] = ["Sun Priest", "River Keeper", "Star Reader", "Grove Warden", "Hearth Elder", "Tide Caller", "Mountain Prior", "Flame Speaker"]
const DOCTRINE_POOL: Array[String] = [
	"The first fire must never be allowed to die.",
	"Give water before you ask a stranger's name.",
	"The dead remember the promises of the living.",
	"To take from the land, return a gift to the land.",
	"Every oath spoken over bread is binding.",
	"Seven nights of fasting precede the harvest feast.",
	"Kings and councils rule only by the consent of the faithful.",
	"The written word carries the soul beyond death.",
	"Peace among neighbours is the highest offering.",
	"The stars mark the days of festival and mourning.",
	"Work is prayer when done with care.",
	"The poor and the stranger sit nearest the altar."
]
const RITUAL_POOL: Array[String] = [
	"Morning offering at the hearth", "Blessing of the first grain", "Water procession to the river",
	"Naming of newborn children", "Vigil for the dead", "Shared bread at the new moon", "Procession around the fields"
]
const FESTIVAL_POOL: Array[String] = [
	"Feast of Lanterns", "Harvest Thanksgiving", "Night of Ancestors", "Festival of the River",
	"Sunrise Vigil", "Feast of First Fruits", "Winter Fire Festival", "Moon of Quiet Prayer"
]
const SACRED_TEXT_POOL: Array[String] = [
	"The Book of the Hearth", "The River Chapters", "The Book of Names", "The Star-Ledger",
	"The Sayings of the First Keeper", "The Covenant Scroll", "The Book of Seasons", "The Grove Songs"
]
const SCHISM_CAUSES: Array[String] = [
	"Dispute over the authority of the clergy",
	"A new reading of the sacred text",
	"The role of foreign converts in the community",
	"Disagreement over rituals and holy days",
	"Rival claims to lead the faithful"
]
const SYMBOL_POOL: Array = [
	{"name": "Radiant Disc", "glyph": "☼", "meaning": "light, harvest and watchfulness"},
	{"name": "River Spiral", "glyph": "≈", "meaning": "life, memory and return"},
	{"name": "Silver Moon", "glyph": "☾", "meaning": "rest, tides and hidden knowledge"},
	{"name": "Seven-Pointed Star", "glyph": "✦", "meaning": "guidance, destiny and covenant"},
	{"name": "Grove Leaf", "glyph": "❧", "meaning": "growth, healing and renewal"},
	{"name": "Hearth Flame", "glyph": "▲", "meaning": "home, courage and kinship"},
	{"name": "Mountain Crown", "glyph": "◈", "meaning": "endurance, law and oath"},
	{"name": "Turning Circle", "glyph": "◎", "meaning": "wholeness, community and the turning year"}
]
const CEREMONY_POOL: Array = [
	"Name-giving at the first dawn", "Coming-of-age blessing", "Marriage vow over sacred water",
	"House blessing at the new hearth", "Harvest offering at the first sheaf", "Vigil for the dead",
	"Welcome rite for strangers", "Oath swearing before the congregation"
]
const RELIGIOUS_TRADITION_POOL: Array = [
	"Rest from heavy work every seventh day", "A shared meal after the high festival", "Charity given before the harvest",
	"Ancestors are named aloud at family meals", "Pilgrims shelter every traveller for a night",
	"Debts are forgiven at the turning of the year", "A candle or lamp is kept burning at the shrine",
	"Sacred songs are taught to every child"
]
const ORAL_TRADITION_POOL: Array = [
	"Song of the First Dawn", "Tales of the River Mother", "The Grandmother's Sayings",
	"Lay of the Fire Keepers", "Chant of the Turning Stars", "Stories of the Quiet Mountain"
]
const INSTITUTION_POOL: Array = [
	"Houses of Mercy", "Temple Council", "Order of Keepers", "Pilgrim Hostels",
	"School of Scribes", "Charity Granary", "Missionary Circle", "Court of Sacred Law"
]


static func _str_array(src: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(src) == TYPE_ARRAY:
		for v: Variant in src:
			out.append(str(v))
	return out


static func religion_by_id(world: WorldState, rid: int) -> Dictionary:
	if world == null:
		return {}
	for r: Dictionary in world.religions:
		if int(r.get("id", -1)) == rid:
			return r
	return {}


static func religion_name(world: WorldState, rid: int) -> String:
	var r: Dictionary = religion_by_id(world, rid)
	if r.is_empty():
		return "No faith"
	return str(r.get("name", "Unknown faith"))


static func denomination_name(world: WorldState, rid: int, denom_id: int) -> String:
	var r: Dictionary = religion_by_id(world, rid)
	if r.is_empty():
		return ""
	for d: Variant in r.get("denominations", []):
		if typeof(d) == TYPE_DICTIONARY and int((d as Dictionary).get("id", -1)) == denom_id:
			return str((d as Dictionary).get("name", ""))
	return ""


static func _unique_name(world: WorldState, rng: RandomNumberGenerator) -> String:
	var used: Dictionary = {}
	for r: Dictionary in world.religions:
		used[str(r.get("name", ""))] = true
	for _attempt: int in range(40):
		var head: String = NAME_HEADS[rng.randi_range(0, NAME_HEADS.size() - 1)]
		var tails: Array = NAME_PREFIX.get(head, ["of the Light"]) as Array
		var tail: String = str(tails[rng.randi_range(0, tails.size() - 1)])
		var candidate: String = "%s %s" % [head, tail]
		if not used.has(candidate):
			return candidate
	return "Renewed Covenant %d" % (world.next_religion_id)


static func _core_doctrines(rng: RandomNumberGenerator) -> Array[String]:
	var pool: Array = DOCTRINE_POOL.duplicate()
	var out: Array[String] = []
	for _i: int in range(3):
		var idx: int = rng.randi_range(0, pool.size() - 1)
		out.append(str(pool[idx]))
		pool.remove_at(idx)
	return out


static func found_religion(world: WorldState, civ: CivilizationState, opts: Dictionary = {}, silent: bool = true) -> Dictionary:
	var rng: RandomNumberGenerator = world.rng("religion")
	var rid: int = world.next_religion_id
	world.next_religion_id += 1
	var rname: String = str(opts.get("name", "")).strip_edges()
	if rname == "":
		rname = _unique_name(world, rng)
	var deity: String = str(opts.get("deity", DEITIES[rng.randi_range(0, DEITIES.size() - 1)]))
	var prophet_name: String = str(opts.get("prophet", ""))
	if prophet_name == "":
		if civ.ruler != null:
			prophet_name = civ.ruler.name
		else:
			prophet_name = NameGen.person_name(civ.culture_id, rng) + ", " + PROPHET_TITLES[rng.randi_range(0, PROPHET_TITLES.size() - 1)]
	var doctrines: Array[String] = []
	if typeof(opts.get("doctrines")) == TYPE_ARRAY and not (opts["doctrines"] as Array).is_empty():
		doctrines = _str_array(opts["doctrines"])
	else:
		doctrines = _core_doctrines(rng)
	var ritual_pool: Array = RITUAL_POOL.duplicate()
	var rituals: Array[String] = []
	for _i: int in range(2):
		var ri: int = rng.randi_range(0, ritual_pool.size() - 1)
		rituals.append(str(ritual_pool[ri]))
		ritual_pool.remove_at(ri)
	var holy_sites: Array[int] = []
	if civ.capital_id >= 0:
		holy_sites.append(civ.capital_id)
	var core_summary: String = doctrines[0] if not doctrines.is_empty() else "The first way"
	var rel: Dictionary = {
		"id": rid,
		"name": rname,
		"deity": deity,
		"prophet": prophet_name,
		"founder_name": prophet_name,
		"founder_civ_id": civ.id,
		"founded_year": world.year,
		"parent_religion_id": int(opts.get("parent_religion_id", -1)),
		"doctrines": doctrines,
		"text": str(opts.get("text", SACRED_TEXT_POOL[rng.randi_range(0, SACRED_TEXT_POOL.size() - 1)])),
		"rituals": rituals,
		"festivals": [str(FESTIVAL_POOL[rng.randi_range(0, FESTIVAL_POOL.size() - 1)])],
		"holy_sites": holy_sites,
		"clergy_title": str(CLERGY_TITLES[rng.randi_range(0, CLERGY_TITLES.size() - 1)]),
		"influence": 20.0,
		"zeal": clampf(rng.randf_range(0.40, 0.68) + float(civ.personality.get("piety", 0.5)) * 0.18, 0.2, 0.95),
		"tolerance": clampf(0.52 - float(civ.personality.get("piety", 0.5)) * 0.16 + rng.randf_range(-0.08, 0.12), 0.15, 0.9),
		"adherents": 0.0,
		"denominations": [{
			"id": 0, "name": rname, "parent": -1, "summary": core_summary,
			"founded_year": world.year, "civ_ids": [civ.id], "doctrine": core_summary
		}],
		"last_schism_year": -999, "last_festival_year": -999, "last_reform_year": -999,
		"last_pilgrimage_year": -999, "last_emergence_year": -999,
		"history": ["Year %d — Founded by %s among the %s." % [world.year, prophet_name, civ.culture_name]],
		"color": _faith_color(rid)
	}
	var meta_rng: RandomNumberGenerator = IdentitySim.local_rng(world, "found_religion:%d" % rid)
	ensure_religion_fields(world, rel, meta_rng, civ, prophet_name)
	world.religions.append(rel)
	civ.religion_id = rid
	civ.religion_mix = {str(rid): 1.0}
	civ.denomination_id = 0
	if bool(opts.get("state", true)):
		civ.state_religion_id = rid
	for s: SettlementState in world.settlements:
		if s.civ_id == civ.id:
			s.faith_mix = {str(rid): 1.0}
	if not silent:
		_announce_founded(world, rel, civ)
	return rel


static func _faith_color(rid: int) -> String:
	var palette: Array[String] = ["#E8C170", "#7FB7D9", "#D98C8C", "#9AC28F", "#C7A0E0", "#E0A66E", "#7CD1C4", "#D6C77A", "#B6A4E8", "#E39AB8"]
	return palette[posmod(rid, palette.size())]


static func _announce_founded(world: WorldState, rel: Dictionary, civ: CivilizationState) -> void:
	world.record_event("religion", "%s is founded in %s" % [str(rel.get("name", "A new faith")), civ.name],
		"%s proclaims a new faith: %s. Its people worship %s, follow the teaching of %s, and keep the %s." % [str(rel.get("prophet", "A prophet")), str(rel.get("name", "")), str(rel.get("deity", "")), str(rel.get("doctrines", [""])[0]), str(rel.get("text", "holy book"))],
		3, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": ["A prophet's teaching answered the hopes and fears of the %s people." % civ.culture_name],
			"immediate": "%s becomes the realm's faith; its holy site is %s." % [str(rel.get("name", "")), world.settlement(civ.capital_id).name if world.settlement(civ.capital_id) != null else "the capital"],
			"icon": "faith"})


static func initialize_world(world: WorldState) -> void:
	if world == null:
		return
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		if civ.religion_id < 0 or religion_by_id(world, civ.religion_id).is_empty():
			found_religion(world, civ, {}, true)
		else:
			_ensure_civ_faith_fields(civ)
	for s: SettlementState in world.settlements:
		if s.faith_mix.is_empty():
			var sc: CivilizationState = world.civ(s.civ_id)
			if sc != null:
				s.faith_mix = sc.religion_mix.duplicate(true)
	for rel: Dictionary in world.religions:
		ensure_religion_fields(world, rel, null)
	world.capture_rng_states()


static func ensure_world(world: WorldState) -> void:
	if world == null:
		return
	if world.religions.is_empty():
		initialize_world(world)
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		if civ.religion_id < 0 or religion_by_id(world, civ.religion_id).is_empty():
			found_religion(world, civ, {}, true)
		else:
			_ensure_civ_faith_fields(civ)
	for s: SettlementState in world.settlements:
		if s.faith_mix.is_empty():
			var c: CivilizationState = world.civ(s.civ_id)
			if c != null:
				s.faith_mix = c.religion_mix.duplicate(true)
	for rel: Dictionary in world.religions:
		ensure_religion_fields(world, rel, null)


static func _ensure_civ_faith_fields(civ: CivilizationState) -> void:
	if civ.religion_mix.is_empty():
		civ.religion_mix = {str(civ.religion_id): 1.0} if civ.religion_id >= 0 else {}
	if civ.state_religion_id < 0 and not civ.religion_mix.is_empty():
		civ.state_religion_id = majority_id(civ)
	if civ.denomination_id < 0:
		civ.denomination_id = 0
	civ.religious_tolerance = clampf(civ.religious_tolerance if civ.religious_tolerance > 0.0 else 0.5, 0.05, 0.98)
	civ.secularism = clampf(civ.secularism, 0.0, 0.95)
	civ.clergy_power = clampf(civ.clergy_power if civ.clergy_power > 0.0 else 0.25, 0.0, 0.95)


static func majority_id(civ: CivilizationState) -> int:
	var best_id: int = civ.religion_id
	var best: float = -1.0
	if not civ.religion_mix.is_empty():
		for k: Variant in civ.religion_mix:
			var share: float = float(civ.religion_mix[k])
			if share > best:
				best = share
				best_id = int(str(k))
	else:
		return civ.religion_id
	return best_id


static func majority_share(civ: CivilizationState) -> float:
	if civ == null or civ.religion_mix.is_empty():
		return 1.0
	var best: float = 0.0
	for k: Variant in civ.religion_mix:
		best = maxf(best, float(civ.religion_mix[k]))
	return clampf(best, 0.0, 1.0)


static func normalize_mix(mix: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var total: float = 0.0
	for k: Variant in mix:
		var v: float = maxf(0.0, float(mix[k]))
		if v > 0.0005:
			out[str(int(str(k)))] = v
			total += v
	if total <= 0.0:
		return out
	for k2: Variant in out:
		out[k2] = snappedf(float(out[k2]) / total, 0.0001)
	return out


static func _align_settlement_faith(world: WorldState, civ: CivilizationState, new_rid: int, share: float) -> void:
	# Apply a realm-level faith change to every settlement without wiping local
	# diversity: each settlement keeps half of its own local balance and takes half
	# of the realm's other-faith balance, then gives the new faith its target share.
	share = clampf(share, 0.0, 1.0)
	var realm_other: Dictionary = {}
	var realm_total: float = 0.0
	for rk: Variant in civ.religion_mix:
		var rkid: int = int(str(rk))
		if rkid == new_rid:
			continue
		var rv: float = maxf(0.0, float(civ.religion_mix[rk]))
		if rv > 0.0005:
			realm_other[str(rkid)] = rv
			realm_total += rv
	for s: SettlementState in world.settlements:
		if s.civ_id != civ.id:
			continue
		var local: Dictionary = s.faith_mix if s.faith_mix is Dictionary else {}
		var local_other: Dictionary = {}
		var local_total: float = 0.0
		for lk: Variant in local:
			var lkid: int = int(str(lk))
			if lkid == new_rid:
				continue
			var lv: float = maxf(0.0, float(local[lk]))
			if lv > 0.0005:
				local_other[str(lkid)] = lv
				local_total += lv
		var out: Dictionary = {}
		if local_total > 0.0001:
			for lk2: Variant in local_other:
				out[lk2] = float(local_other[lk2]) / local_total * 0.5
		if realm_total > 0.0001:
			for rk2: Variant in realm_other:
				out[rk2] = float(out.get(rk2, 0.0)) + float(realm_other[rk2]) / realm_total * 0.5
		var other_sum: float = 0.0
		for ok: Variant in out:
			other_sum += float(out[ok])
		if other_sum > 0.0001 and share < 0.9995:
			for ok2: Variant in out:
				out[ok2] = float(out[ok2]) / other_sum * (1.0 - share)
		else:
			out.clear()
		if share > 0.0005:
			out[str(new_rid)] = share
		s.faith_mix = normalize_mix(out) if not out.is_empty() else {str(new_rid): 1.0}


static func _sync_civ_majority(world: WorldState, civ: CivilizationState, silent: bool = true) -> void:
	var old_id: int = civ.religion_id
	civ.religion_mix = normalize_mix(civ.religion_mix)
	var maj: int = majority_id(civ)
	civ.religion_id = maj
	if civ.denomination_id < 0:
		civ.denomination_id = 0
	if old_id != maj and maj >= 0 and not silent:
		var old_name: String = religion_name(world, old_id)
		var new_rel: Dictionary = religion_by_id(world, maj)
		var share: int = int(round(majority_share(civ) * 100.0))
		world.record_event("religion", "%s turns to %s" % [civ.name, str(new_rel.get("name", "a new faith"))],
			"%s now follows %s: %d%% of its people belong to the faith, while %s remains among them as a minority." % [civ.name, str(new_rel.get("name", "")), share, old_name],
			2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
				"causes": ["Sustained contact, trade, migration and preaching slowly changed the realm's faith."],
				"immediate": "The new majority faith shapes laws, festivals and diplomacy.", "icon": "faith"})
		civ.add_history({"year": world.year, "religion": float(maj), "faith_share": share / 100.0})


static func _civil_majority(world: WorldState, civ: CivilizationState) -> int:
	if civ == null:
		return -1
	return majority_id(civ)


static func contact_factor(world: WorldState, a: CivilizationState, b: CivilizationState, route_pairs: Variant = null, war_pairs: Variant = null) -> float:
	var f: float = 0.0
	var pair_key: int = mini(a.id, b.id) * 1000 + maxi(a.id, b.id)
	if world.border_contact(a.id, b.id):
		f += 0.015
	if route_pairs != null:
		if (route_pairs as Dictionary).has(pair_key):
			f += 0.055
	else:
		for rt: TradeRouteState in world.trade_routes:
			if rt.active and ((rt.a_civ == a.id and rt.b_civ == b.id) or (rt.a_civ == b.id and rt.b_civ == a.id)):
				f += 0.055
				break
	if a.treaty_with(b.id, "alliance"):
		f += 0.040
	if a.treaty_with(b.id, "non_aggression"):
		f += 0.010
	var at_war_now: bool = world.at_war(a.id, b.id) if war_pairs == null else (war_pairs as Dictionary).has(pair_key)
	if at_war_now:
		f += 0.030
	if a.culture_id == b.culture_id:
		f += 0.025
	return clampf(f, 0.0, 0.16)


static func spread_step(world: WorldState) -> void:
	var alive: Array[CivilizationState] = world.alive_civs()
	if alive.size() < 2:
		return
	var route_pairs: Dictionary = {}
	for rt: TradeRouteState in world.trade_routes:
		if rt.active:
			route_pairs[mini(rt.a_civ, rt.b_civ) * 1000 + maxi(rt.a_civ, rt.b_civ)] = true
	var war_pairs: Dictionary = {}
	for w: WarState in world.wars:
		if w.active:
			war_pairs[mini(w.attacker, w.defender) * 1000 + maxi(w.attacker, w.defender)] = true
	for i: int in range(alive.size()):
		for j: int in range(i + 1, alive.size()):
			var a: CivilizationState = alive[i]
			var b: CivilizationState = alive[j]
			var cf: float = contact_factor(world, a, b, route_pairs, war_pairs)
			if cf <= 0.004:
				continue
			_convert_from_to(world, b, a, cf * 0.10)
			_convert_from_to(world, a, b, cf * 0.10)


static func _convert_from_to(world: WorldState, receiver: CivilizationState, sender: CivilizationState, amount: float) -> void:
	var sid: int = majority_id(sender)
	if sid < 0 or sid == majority_id(receiver):
		return
	if receiver.secularism > 0.72:
		amount *= 0.4
	# Intolerant states resist outside faith; open and trade-minded ones accept it.
	amount *= clampf(0.5 + receiver.religious_tolerance * 0.8, 0.35, 1.25)
	_shift_share(world, receiver, sid, amount)
	_sync_civ_majority(world, receiver, true)


static func _shift_share(world: WorldState, civ: CivilizationState, to_rid: int, amount: float) -> void:
	if amount <= 0.0 or to_rid < 0:
		return
	var mix: Dictionary = civ.religion_mix.duplicate(true)
	var have: float = float(mix.get(str(to_rid), 0.0))
	var remaining: float = amount
	var donors: Array = []
	for k: Variant in mix:
		if str(k) != str(to_rid):
			donors.append([str(k), float(mix[k])])
	donors.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) > float(y[1]))
	for d: Array in donors:
		if remaining <= 0.0:
			break
		var take: float = minf(remaining, float(d[1]) * 0.55)
		mix[d[0]] = float(mix[d[0]]) - take
		remaining -= take
	mix[str(to_rid)] = have + (amount - remaining)
	civ.religion_mix = normalize_mix(mix)


static func convert_civ(world: WorldState, civ: CivilizationState, rid: int, share: float = 0.8, silent: bool = false) -> Dictionary:
	if religion_by_id(world, rid).is_empty():
		return {"ok": false, "message": "That faith does not exist."}
	shift_faith_mix(civ, rid, clampf(share, 0.05, 0.95))
	_sync_civ_majority(world, civ, silent)
	for s: SettlementState in world.settlements:
		if s.civ_id == civ.id and s.id == civ.capital_id:
			_blend_settlement_faith(s, civ.religion_mix)
	return {"ok": true, "message": "%s now has a %d%% share of %s." % [civ.name, int(round(share * 100.0)), religion_name(world, rid)]}


static func shift_faith_mix(civ: CivilizationState, to_rid: int, amount: float) -> void:
	_shift_share(null, civ, to_rid, amount)


static func _blend_settlement_faith(s: SettlementState, civ_mix: Dictionary) -> void:
	if s.faith_mix.is_empty():
		s.faith_mix = civ_mix.duplicate(true)
		return
	var merged: Dictionary = {}
	for k: Variant in civ_mix:
		merged[str(k)] = float(civ_mix[k]) * 0.35 + float(s.faith_mix.get(str(k), 0.0)) * 0.65
	for k2: Variant in s.faith_mix:
		if not merged.has(str(k2)):
			merged[str(k2)] = float(s.faith_mix[k2]) * 0.65
	s.faith_mix = normalize_mix(merged)


static func faith_breakdown(world: WorldState, mix: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: Variant in mix:
		var share: float = float(mix[k])
		if share < 0.005:
			continue
		var rid: int = int(str(k))
		var r: Dictionary = religion_by_id(world, rid)
		out.append({"id": rid, "name": str(r.get("name", "Folk belief")), "share": share})
	if out.size() > 1:
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["share"]) > float(b["share"]))
	return out



static func tension(civ: CivilizationState) -> float:
	if civ == null:
		return 0.0
	return clampf((1.0 - majority_share(civ)) * (1.0 - civ.religious_tolerance) * 1.6 + civ.clergy_power * 0.12 * (1.0 - civ.religious_tolerance), 0.0, 1.0)


static func summary(world: WorldState, civ: CivilizationState) -> String:
	if civ == null or civ.religion_id < 0:
		return "No organised faith"
	var rel: Dictionary = religion_by_id(world, civ.religion_id)
	var maj: int = int(round(majority_share(civ) * 100.0))
	var text: String = "%s (%d%%)" % [str(rel.get("name", "Folk belief")), maj]
	if civ.religious_tolerance < 0.35:
		text += " · intolerant"
	elif civ.secularism > 0.55:
		text += " · secularising"
	return text


static func annual_step(world: WorldState) -> void:
	var rng: RandomNumberGenerator = world.rng("religion")
	var alive_civs: Array[CivilizationState] = world.alive_civs()
	# 1. Local faith drifts toward the realm's mix, and realm majorities update.
	for civ: CivilizationState in alive_civs:
		_ensure_civ_faith_fields(civ)
		_sync_civ_majority(world, civ, true)
		_update_civ_religiosity(world, civ, rng)
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var sc: CivilizationState = world.civ(s.civ_id)
		if sc != null and sc.alive:
			var sfm: Dictionary = s.faith_mix
			for k: Variant in sc.religion_mix:
				var ks: String = str(k)
				sfm[ks] = float(sfm.get(ks, 0.0)) * 0.7 + float(sc.religion_mix[k]) * 0.3
			s.faith_mix = normalize_mix(sfm)
	# 2. Adherent counts and influence for each religion.
	# Settlement populations do not change here, so sum them once per realm.
	var civ_pop: Dictionary = {}
	for civ2: CivilizationState in alive_civs:
		var cp_total: float = 0.0
		for sid: int in civ2.settlement_ids:
			var cs: SettlementState = world.settlement(sid)
			if cs != null and cs.civ_id == civ2.id:
				cp_total += cs.population
		civ_pop[civ2.id] = cp_total
	for rel: Dictionary in world.religions:
		var rid: int = int(rel.get("id", -1))
		var rid_key: String = str(rid)
		var adherents: float = 0.0
		var followers: Array[CivilizationState] = []
		for civ2: CivilizationState in alive_civs:
			var share: float = float(civ2.religion_mix.get(rid_key, 0.0))
			if share > 0.01:
				var cp: float = float(civ_pop.get(civ2.id, 0.0))
				adherents += cp * share
				if share >= 0.2:
					followers.append(civ2)
		rel["adherents"] = adherents
		var inf: float = float(rel.get("influence", 10.0))
		var target_inf: float = clampf(sqrt(maxf(0.0, adherents)) * 0.55 + float(rel.get("zeal", 0.5)) * 12.0, 0.0, 100.0)
		rel["influence"] = clampf(inf + (target_inf - inf) * 0.08, 0.0, 100.0)
		# Shrines and temples become holy sites over time.
		var sites_v: Variant = rel.get("holy_sites", [])
		var sites: Array = sites_v if typeof(sites_v) == TYPE_ARRAY else []
		for c3: CivilizationState in followers:
			if c3.capital_id >= 0 and not sites.has(c3.capital_id) and sites.size() < 6:
				sites.append(c3.capital_id)
		rel["holy_sites"] = sites
		rel["followers"] = followers.size()
	# 3. Festivals, pilgrimages, reforms, schisms, and emergence.
	var festivals_this_year: int = 0
	for rel2: Dictionary in world.religions:
		if festivals_this_year >= 2:
			break
		if _maybe_festival(world, rel2, rng, alive_civs):
			festivals_this_year += 1
	for rel3: Dictionary in world.religions:
		_maybe_pilgrimage(world, rel3, rng, alive_civs)
	for civ3: CivilizationState in alive_civs:
		_maybe_religious_conflict(world, civ3, rng)
	for rel4: Dictionary in world.religions:
		_maybe_schism(world, rel4, rng, alive_civs)
	for rel5: Dictionary in world.religions:
		_maybe_reform(world, rel5, rng, alive_civs)
	_maybe_emergence(world, rng)
	_maybe_syncretism(world, rng)
	_apply_religious_laws(world)


static func _update_civ_religiosity(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> void:
	var edu: float = 0.0
	var pop: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			edu += float(s.services.get("education", 0.3)) * s.population
			pop += s.population
	edu = edu / maxf(1.0, pop)
	var is_theo: bool = civ.government == "theocracy"
	var sec_target: float = 0.10 + edu * 0.45 + (0.16 if civ.has_tech("enlightenment") else 0.0) + (0.12 if civ.has_tech("scientific_method") else 0.0)
	sec_target += 0.10 if civ.government in ["republic", "democratic_republic", "merchant_republic", "federation"] else 0.0
	sec_target -= 0.22 if is_theo else 0.0
	sec_target -= float(civ.personality.get("piety", 0.5)) * 0.16
	if civ.food_security < 0.7 or civ.unrest > 0.5:
		sec_target -= 0.06
	# Extreme erosion, water loss and bare land turn the realm toward clergy.
	var hardship: float = PlanetSim.civ_environmental_hardship(world, civ)
	var env_strain: float = clampf((hardship - 0.80) / 0.15, 0.0, 1.0)
	sec_target -= 0.10 * env_strain
	civ.secularism = clampf(civ.secularism + (clampf(sec_target, 0.0, 0.9) - civ.secularism) * 0.05, 0.0, 0.95)
	var clergy_target: float = 0.15 + float(civ.personality.get("piety", 0.5)) * 0.28
	if is_theo:
		clergy_target = 0.72
	elif civ.government == "monarchy" or civ.government == "centralized_empire":
		clergy_target += 0.08
	clergy_target -= civ.secularism * 0.30
	clergy_target += 0.10 * env_strain
	civ.clergy_power = clampf(civ.clergy_power + (clampf(clergy_target, 0.02, 0.92) - civ.clergy_power) * 0.06, 0.0, 0.95)
	var tol_target: float = 0.45 + float((civ.culture_identity as Dictionary).get("openness", 0.5)) * 0.22
	if civ.has_law("religious_toleration"):
		tol_target += 0.25
	if is_theo:
		tol_target -= 0.14
	if civ.has_tech("enlightenment"):
		tol_target += 0.10
	tol_target += (civ.stability - 0.5) * 0.15
	civ.religious_tolerance = clampf(civ.religious_tolerance + (clampf(tol_target, 0.08, 0.95) - civ.religious_tolerance) * 0.07, 0.05, 0.98)
	var maj_rel: Dictionary = religion_by_id(world, civ.religion_id)
	if not maj_rel.is_empty():
		maj_rel["tolerance"] = clampf(float(maj_rel.get("tolerance", 0.5)) + (tol_target - 0.5 - float(maj_rel.get("tolerance", 0.5))) * 0.02, 0.1, 0.95)
		if is_theo and civ.state_religion_id != civ.religion_id and civ.religion_id >= 0:
			civ.state_religion_id = civ.religion_id


static func _followers_of(world: WorldState, rid: int, alive_civs: Array[CivilizationState] = []) -> Array[CivilizationState]:
	var out: Array[CivilizationState] = []
	var civs: Array[CivilizationState] = alive_civs if not alive_civs.is_empty() else world.alive_civs()
	var rid_key: String = str(rid)
	for civ: CivilizationState in civs:
		if float(civ.religion_mix.get(rid_key, 0.0)) >= 0.25:
			out.append(civ)
	return out


static func _maybe_festival(world: WorldState, rel: Dictionary, rng: RandomNumberGenerator, alive_civs: Array[CivilizationState] = []) -> bool:
	var rid: int = int(rel.get("id", -1))
	if world.year - int(rel.get("last_festival_year", -999)) < 7:
		return false
	var followers: Array[CivilizationState] = _followers_of(world, rid, alive_civs)
	if followers.is_empty():
		return false
	var host: CivilizationState = followers[rng.randi_range(0, followers.size() - 1)]
	if host.secularism > 0.7 and rng.randf() < 0.65:
		return false
	rel["last_festival_year"] = world.year
	var festivals_v: Variant = rel.get("festivals", [])
	var festivals: Array = festivals_v if typeof(festivals_v) == TYPE_ARRAY else []
	var fname: String = str(festivals[rng.randi_range(0, maxi(0, festivals.size() - 1))]) if not festivals.is_empty() else "Harvest Feast"
	var site: SettlementState = world.settlement(host.capital_id)
	if site == null:
		return false
	site.satisfaction = clampf(site.satisfaction + 0.035, 0.0, 1.0)
	site.wealth += site.population * 0.05
	host.legitimacy = clampf(host.legitimacy + 0.012, 0.0, 1.0)
	host.prestige += 0.5
	world.record_event("religion", "%s celebrates the %s" % [host.name, fname],
		"Lanterns, songs and shared bread fill %s for the %s, a holy festival of %s. Pilgrims and neighbours bring trade and good feeling." % [site.name, fname, str(rel.get("name", "the faith"))],
		1, {"civ_ids": [host.id], "settlement_id": site.id, "region_id": site.region_id, "location": site.name,
			"causes": ["The %s has been kept for generations, and this year the harvest and the mood allow a full celebration." % fname],
			"immediate": "Satisfaction and legitimacy rise slightly; markets and inns prosper.", "icon": "faith"})
	return true


static func _maybe_pilgrimage(world: WorldState, rel: Dictionary, rng: RandomNumberGenerator, alive_civs: Array[CivilizationState] = []) -> void:
	if world.year - int(rel.get("last_pilgrimage_year", -999)) < 9:
		return
	var sites_v: Variant = rel.get("holy_sites", [])
	var sites: Array = sites_v if typeof(sites_v) == TYPE_ARRAY else []
	if sites.is_empty():
		return
	var influence: float = float(rel.get("influence", 0.0))
	var followers: Array[CivilizationState] = []
	var followers_known: bool = false
	if influence < 42.0:
		followers = _followers_of(world, int(rel.get("id", -1)), alive_civs)
		followers_known = true
		if followers.size() < 2:
			return
	if rng.randf() > 0.45:
		return
	var site: SettlementState = null
	for sv: Variant in sites:
		site = world.settlement(int(sv))
		if site != null:
			break
	if site == null:
		return
	var site_civ: CivilizationState = world.civ(site.civ_id)
	if site_civ == null:
		if not followers_known:
			followers = _followers_of(world, int(rel.get("id", -1)), alive_civs)
			followers_known = true
		if followers.size() < 2:
			return
	rel["last_pilgrimage_year"] = world.year
	var visitors: float = site.population * 0.04 + 20.0
	site.wealth += visitors * 0.6
	site.satisfaction = clampf(site.satisfaction + 0.02, 0.0, 1.0)
	if site_civ != null:
		site_civ.prestige += 1.5
		site_civ.treasury += visitors * 0.12
		site_civ.add_history({"year": world.year, "pilgrims": visitors, "prestige": site_civ.prestige})
	world.record_event("religion", "Pilgrims travel to %s" % site.name,
		"Faithful of %s come from many realms to %s, filling its inns and temples. The holy site draws %.0f pilgrims this year." % [str(rel.get("name", "the faith")), site.name, visitors],
		2, {"civ_ids": [site.civ_id] if site_civ != null else [], "settlement_id": site.id, "region_id": site.region_id, "location": site.name,
			"causes": ["%s is a holy site of %s, and safe roads and open borders now permit a great pilgrimage." % [site.name, str(rel.get("name", "the faith"))]],
			"immediate": "The host settlement gains wealth and prestige; the faith's influence grows.", "icon": "faith"})
	site.add_history("Year %d — %.0f pilgrims visited the holy site." % [world.year, visitors])


static func _maybe_religious_conflict(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> void:
	if world.year - int(civ.culture_identity.get("last_religious_conflict_year", -999)) < 9:
		return
	var maj_share: float = majority_share(civ)
	var tens: float = clampf((1.0 - maj_share) * (1.0 - civ.religious_tolerance) * 1.6 + civ.clergy_power * 0.12 * (1.0 - civ.religious_tolerance), 0.0, 1.0)
	if tens < 0.20 or civ.religious_tolerance > 0.62:
		return
	if maj_share > 0.86:
		return
	if rng.randf() > 0.26 + tens * 0.4:
		return
	civ.culture_identity["last_religious_conflict_year"] = world.year
	civ.stability = clampf(civ.stability - 0.035 - tens * 0.06, 0.0, 1.0)
	civ.unrest = clampf(civ.unrest + 0.04, 0.0, 1.0)
	civ.religious_tension = tens
	var breakdown: Array[Dictionary] = faith_breakdown(world, civ.religion_mix)
	var maj_name: String = str(breakdown[0]["name"]) if not breakdown.is_empty() else "the majority"
	var min_name: String = str(breakdown[1]["name"]) if breakdown.size() > 1 else "a minority"
	if civ.has_law("religious_toleration") and rng.randf() < 0.5:
		world.record_event("religion", "Religious peace holds in %s" % civ.name,
			"When a dispute flares between followers of %s and %s, the realm's toleration law and local clergy calm the streets." % [maj_name, min_name],
			2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
				"causes": ["Religious toleration is law and tolerance stands at %d%%." % int(round(civ.religious_tolerance * 100.0))],
				"immediate": "Tension eases without bloodshed.", "icon": "faith"})
		civ.legitimacy = clampf(civ.legitimacy + 0.01, 0.0, 1.0)
		return
	world.record_event("religion", "Religious strife in %s" % civ.name,
		"A dispute between the followers of %s and the minority of %s turns to riots and boycotts. Clergy on both sides demand answers from the government." % [maj_name, min_name],
		2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": ["Religious minorities make up %d%% of the population, tolerance is only %d%%, and clergy hold great influence." % [int(round((1.0 - majority_share(civ)) * 100.0)), int(round(civ.religious_tolerance * 100.0))]],
			"immediate": "Stability falls and unrest rises; relations with realms of the minority faith cool.", "icon": "faith"})
	var minority_id: int = int(breakdown[1]["id"]) if breakdown.size() > 1 else -1
	for other: CivilizationState in world.alive_civs():
		if other.id != civ.id and majority_id(other) == minority_id:
			civ.relations[str(other.id)] = clampf(civ.relation_with(other.id) - 5.0, -100.0, 100.0)
			var reasons: Array = civ.relation_reasons.get(str(other.id), []) as Array
			reasons.append("Religious strife between %s and %s" % [maj_name, min_name])
			civ.relation_reasons[str(other.id)] = reasons.slice(maxi(0, reasons.size() - 4))


static func _maybe_schism(world: WorldState, rel: Dictionary, rng: RandomNumberGenerator, alive_civs: Array[CivilizationState] = []) -> void:
	var rid: int = int(rel.get("id", -1))
	if world.year - int(rel.get("last_schism_year", -999)) < 32:
		return
	var followers: Array[CivilizationState] = _followers_of(world, rid, alive_civs)
	if followers.size() < 2 or float(rel.get("influence", 0.0)) < 26.0:
		return
	var host: CivilizationState = null
	var founder_cid: int = int(rel.get("founder_civ_id", -1))
	var best_score: float = 0.3
	for c: CivilizationState in followers:
		if c.id == founder_cid and followers.size() > 2:
			# A daughter realm is usually the first to differ.
			if rng.randf() < 0.6:
				continue
		var div: float = 0.0
		var founder: CivilizationState = world.civ(founder_cid)
		if founder != null and founder.culture_id != c.culture_id:
			div += 0.20
		div += (1.0 - c.religious_tolerance) * 0.25
		div += c.clergy_power * 0.18
		div += c.secularism * 0.25
		if c.government in ["republic", "democratic_republic", "merchant_republic", "federation"]:
			div += 0.12
		div += rng.randf() * 0.25
		if div > best_score:
			best_score = div
			host = c
	if host == null or rng.randf() > 0.32:
		return
	rel["last_schism_year"] = world.year
	var denoms_v: Variant = rel.get("denominations", [])
	var denoms: Array = denoms_v if typeof(denoms_v) == TYPE_ARRAY else []
	var new_did: int = 0
	for d: Variant in denoms:
		if typeof(d) == TYPE_DICTIONARY:
			new_did = maxi(new_did, int((d as Dictionary).get("id", 0)) + 1)
	var suffix: String = ["Reformed", "Orthodox", "Free", "Restored", "Renewed", "Evangelical"][new_did % 6]
	var dname: String = "%s (%s)" % [str(rel.get("name", "Faith")), suffix]
	var cause_text: String = SCHISM_CAUSES[rng.randi_range(0, SCHISM_CAUSES.size() - 1)]
	var split_text: String = "Followers in %s hold that %s. They form the %s." % [host.name, cause_text, dname]
	var summary_text: String = str(rel.get("doctrines", [""])[0]) + " — interpreted by the %s." % suffix
	var base_fests: Array = rel.get("festivals", []) if typeof(rel.get("festivals")) == TYPE_ARRAY else []
	var denom_fest: String = "%s Festival of %s" % [suffix, str(base_fests[0]) if not base_fests.is_empty() else "Renewal"]
	var denom_trad: String = "%s households keep the %s fast and read the %s by the %s branch." % [suffix, suffix.to_lower(), str(rel.get("text", "scripture")), suffix.to_lower()]
	var denom_cer: String = "%s coming-of-age vow spoken before the whole congregation" % suffix
	denoms.append({"id": new_did, "name": dname, "parent": 0, "summary": summary_text, "founded_year": world.year, "civ_ids": [host.id], "doctrine": split_text, "festival": denom_fest, "tradition": denom_trad, "ceremony": denom_cer})
	rel["denominations"] = denoms
	rel["zeal"] = clampf(float(rel.get("zeal", 0.5)) + 0.04, 0.0, 1.0)
	host.denomination_id = new_did
	for d2: Variant in denoms:
		if typeof(d2) == TYPE_DICTIONARY and int((d2 as Dictionary).get("id", -1)) == 0:
			var cids_v: Variant = (d2 as Dictionary).get("civ_ids", [])
			var cids: Array = cids_v if typeof(cids_v) == TYPE_ARRAY else []
			cids.erase(host.id)
			(d2 as Dictionary)["civ_ids"] = cids
	# A schism sours relations between the two branches.
	for f: CivilizationState in followers:
		if f.id != host.id and f.denomination_id == 0:
			f.relations[str(host.id)] = clampf(f.relation_with(host.id) - 8.0, -100.0, 100.0)
			host.relations[str(f.id)] = clampf(host.relation_with(f.id) - 8.0, -100.0, 100.0)
			var rr: Array = f.relation_reasons.get(str(host.id), []) as Array
			rr.append("Religious schism: %s" % dname)
			f.relation_reasons[str(host.id)] = rr.slice(maxi(0, rr.size() - 4))
	host.add_history({"year": world.year, "schism": 1.0, "denomination": float(new_did)})
	world.record_event("religion", "Schism divides %s" % str(rel.get("name", "the faith")),
		"%s. The new denomination, %s, takes root in %s under %s leadership." % [split_text, dname, host.name, str(rel.get("clergy_title", "priest")).to_lower()],
		3, {"civ_ids": [host.id, founder_cid] if founder_cid >= 0 and founder_cid != host.id else [host.id], "settlement_id": host.capital_id, "location": host.name,
			"causes": [cause_text + ".", "The faith has grown across different cultures and realms, and %s's clergy and government now read it differently." % host.name],
			"immediate": "The faith splits into rival denominations; relations between their realms cool.", "icon": "faith"})
	rel["history"] = (rel.get("history", []) as Array) + ["Year %d — %s broke away in %s." % [world.year, dname, host.name]]


static func _maybe_reform(world: WorldState, rel: Dictionary, rng: RandomNumberGenerator, alive_civs: Array[CivilizationState] = []) -> void:
	var rid: int = int(rel.get("id", -1))
	if world.year - int(rel.get("last_reform_year", -999)) < 36:
		return
	var followers: Array[CivilizationState] = _followers_of(world, rid, alive_civs)
	if followers.is_empty():
		return
	var reformer: CivilizationState = null
	for c: CivilizationState in followers:
		if c.religious_tolerance <= 0.45:
			continue
		if c.secularism > 0.35:
			reformer = c
			break
		var edu: float = 0.0
		for sid: int in c.settlement_ids:
			var s: SettlementState = world.settlement(sid)
			if s != null:
				edu = maxf(edu, float(s.services.get("education", 0.3)))
		if edu > 0.55:
			reformer = c
			break
	if reformer == null or rng.randf() > 0.40:
		return
	rel["last_reform_year"] = world.year
	var doctrines_v: Variant = rel.get("doctrines", [])
	var doctrines: Array = doctrines_v if typeof(doctrines_v) == TYPE_ARRAY else []
	var new_doc: String = "Reason and mercy complete the old law; every soul may read the %s for itself." % str(rel.get("text", "sacred text"))
	if not doctrines.has(new_doc):
		if doctrines.size() >= 5:
			doctrines[rng.randi_range(0, doctrines.size() - 1)] = new_doc
		else:
			doctrines.append(new_doc)
	rel["doctrines"] = doctrines
	rel["tolerance"] = clampf(float(rel.get("tolerance", 0.5)) + 0.14, 0.1, 0.95)
	for f: CivilizationState in followers:
		f.religious_tolerance = clampf(f.religious_tolerance + 0.08, 0.05, 0.98)
		f.clergy_power = clampf(f.clergy_power - 0.05, 0.0, 0.95)
	reformer.legitimacy = clampf(reformer.legitimacy + 0.015, 0.0, 1.0)
	world.record_event("religion", "Reform renews %s" % str(rel.get("name", "the faith")),
		"Scholars and clergy in %s complete a reformation of %s. The %s now teaches: \"%s\"" % [reformer.name, str(rel.get("name", "the faith")), str(rel.get("text", "holy text")), new_doc],
		2, {"civ_ids": [reformer.id], "settlement_id": reformer.capital_id, "location": reformer.name,
			"causes": ["Rising learning, urban debate and a generation of tolerant believers pressed for renewal."],
			"immediate": "The faith becomes more tolerant; clerical power eases.", "icon": "faith"})
	rel["history"] = (rel.get("history", []) as Array) + ["Year %d — Reformed in %s." % [world.year, reformer.name]]


static func _maybe_emergence(world: WorldState, rng: RandomNumberGenerator) -> void:
	# New religions arise from real conditions: a gifted religious thinker, a
	# shaken society, and enough people to carry a movement.
	if world.year - world.last_emergence_year < 10:
		return
	for civ: CivilizationState in world.alive_civs():
		if world.year - civ.founded_year < 14 or civ.religion_id < 0:
			continue
		var rel: Dictionary = religion_by_id(world, civ.religion_id)
		if rel.is_empty() or world.year - int(rel.get("founded_year", 1)) < 18:
			continue
		var scholar: NotablePerson = null
		for n: NotablePerson in civ.notables:
			if n.alive and (n.role == "scholar" or n.role == "clergyman") and n.skill("learning") > 0.62:
				scholar = n
				break
		var pressure: float = 0.0
		if civ.avg_satisfaction < 0.5:
			pressure += 0.25
		if civ.legitimacy < 0.5:
			pressure += 0.18
		if civ.unrest > 0.3:
			pressure += 0.16
		pressure += float(civ.personality.get("piety", 0.5)) * 0.2
		pressure += civ.secularism * 0.15
		if scholar == null:
			pressure -= 0.28
		if pressure < 0.42 or rng.randf() > 0.16 * pressure * 2.0:
			continue
		var old_rid: int = civ.religion_id
		var new_rel: Dictionary = found_religion(world, civ, {
			"name": "", "prophet": scholar.name if scholar != null else "", "parent_religion_id": old_rid
		}, true)
		# A reform movement does not erase the old faith at once.
		civ.religion_id = old_rid
		civ.religion_mix = normalize_mix({str(old_rid): 0.55, str(new_rel["id"]): 0.45})
		_align_settlement_faith(world, civ, int(new_rel["id"]), 0.45)
		_sync_civ_majority(world, civ, true)
		world.last_emergence_year = world.year
		new_rel["emergence"] = true
		world.record_event("religion", "%s proclaims %s" % [str(new_rel.get("prophet", "A preacher")), str(new_rel.get("name", "a new faith"))],
			"A charismatic teacher, %s, gathers followers in %s with a new vision of %s. The movement grows fastest among the dissatisfied and the young." % [str(new_rel.get("prophet", "a preacher")), civ.name, str(new_rel.get("deity", "the divine"))],
			3, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
				"causes": ["Household satisfaction stands at %d%% and legitimacy at %d%%." % [int(round(civ.avg_satisfaction * 100.0)), int(round(civ.legitimacy * 100.0))],
					"%s preaches a purified teaching within the older faith." % str(new_rel.get("prophet", "A reformer"))],
				"immediate": "A new faith takes 45%% of the realm's believers; the old faith keeps 55%%.", "icon": "faith"})
		return


static func _maybe_syncretism(world: WorldState, rng: RandomNumberGenerator) -> void:
	if world.year - world.last_emergence_year < 10:
		return
	for civ: CivilizationState in world.alive_civs():
		if civ.religion_mix.size() < 2:
			continue
		var rels: Array[Dictionary] = faith_breakdown(world, civ.religion_mix)
		if rels.size() < 2:
			continue
		if float(rels[0]["share"]) < 0.45 or float(rels[1]["share"]) < 0.18:
			continue
		if float(civ.culture_identity.get("openness", 0.5)) < 0.58 or rng.randf() > 0.12:
			continue
		var rel_a: Dictionary = religion_by_id(world, int(rels[0]["id"]))
		var rel_b: Dictionary = religion_by_id(world, int(rels[1]["id"]))
		if rel_a.is_empty() or rel_b.is_empty():
			continue
		var blend_name: String = "United Way of %s and %s" % [str(rel_a.get("deity", "Heaven")).replace("the ", ""), str(rel_b.get("deity", "Earth")).replace("the ", "")]
		var prophet: String = NameGen.person_name(civ.culture_id, rng) + ", a bridge-builder"
		var new_rel: Dictionary = found_religion(world, civ, {
			"name": blend_name, "prophet": prophet,
			"deity": "%s and %s" % [str(rel_a.get("deity", "the divine")), str(rel_b.get("deity", "the spirits"))],
			"doctrines": ["The truths of %s and %s are two lamps in one house." % [str(rel_a.get("name", "the faith")), str(rel_b.get("name", "the faith"))], "Every festival is welcome at the shared table."],
			"parent_religion_id": int(rels[0]["id"])
		}, true)
		civ.religion_id = int(rels[0]["id"])
		civ.religion_mix = normalize_mix({str(rels[0]["id"]): 0.40, str(rels[1]["id"]): 0.20, str(new_rel["id"]): 0.40})
		_align_settlement_faith(world, civ, int(new_rel["id"]), 0.40)
		_sync_civ_majority(world, civ, true)
		world.last_emergence_year = world.year
		civ.stability = clampf(civ.stability + 0.025, 0.0, 1.0)
		world.record_event("religion", "Syncretism unites two faiths in %s" % civ.name,
			"In %s, where followers of %s and %s have lived side by side for generations, %s proclaims a blended faith: the %s." % [civ.name, str(rel_a.get("name", "one faith")), str(rel_b.get("name", "another")), prophet, blend_name],
			3, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
				"causes": ["Generations of intermarriage and shared festivals created a mixed religious community.",
					"The %s people are unusually open to outside ideas." % civ.culture_name],
				"immediate": "A new syncretic religion takes 40%% of the realm's believers; stability rises.", "icon": "faith"})
		return


static func _apply_religious_laws(world: WorldState) -> void:
	# Religious values gently shape laws and government policy.
	for civ: CivilizationState in world.alive_civs():
		var rel: Dictionary = religion_by_id(world, civ.religion_id)
		if rel.is_empty():
			continue
		if civ.government == "theocracy" and not civ.has_law("religious_toleration") and civ.religious_tolerance > 0.6 and float(civ.personality.get("diplomatic", 0.5)) > 0.55:
			# AI theocracies may soften over time through the normal law path; here we just reflect values.
			civ.legitimacy = clampf(civ.legitimacy + 0.002, 0.0, 1.0)
		if civ.has_law("religious_toleration"):
			civ.religious_tolerance = clampf(civ.religious_tolerance + 0.02, 0.05, 0.98)
		civ.religious_tension = tension(civ)


static func create_state_religion(world: WorldState, civ: CivilizationState, name_text: String, deity: String, doctrines: Array, prophet: String, convert_share: float, make_state: bool, tolerance: float) -> Dictionary:
	if world == null or civ == null or not civ.alive:
		return {"ok": false, "message": "Select a living realm first."}
	if name_text.strip_edges() == "":
		return {"ok": false, "message": "Name the faith."}
	if convert_share >= 0.95 and civ.religion_id >= 0 and religion_by_id(world, civ.religion_id).size() > 0:
		# A wholly new faith replaces the old majority in this realm.
		var old_rid: int = civ.religion_id
		var rel: Dictionary = found_religion(world, civ, {"name": name_text, "deity": deity, "doctrines": doctrines, "prophet": prophet, "state": make_state}, true)
		civ.religion_mix = {str(rel["id"]): 1.0}
		civ.religion_id = int(rel["id"])
		if make_state:
			civ.state_religion_id = int(rel["id"])
		civ.denomination_id = 0
		civ.religious_tolerance = clampf(tolerance, 0.05, 0.98)
		for s: SettlementState in world.settlements:
			if s.civ_id == civ.id:
				s.faith_mix = {str(rel["id"]): 1.0}
		_announce_founded(world, rel, civ)
		return {"ok": true, "message": "%s establishes %s as its faith." % [civ.name, name_text]}
	# Otherwise plant a new faith alongside the existing ones.
	var opts: Dictionary = {"name": name_text, "deity": deity, "doctrines": doctrines, "prophet": prophet, "state": false}
	var old_major: int = civ.religion_id
	var new_rel: Dictionary = found_religion(world, civ, opts, true)
	# found_religion set the mix to 100%; restore a mixed society.
	civ.religion_id = old_major
	civ.religion_mix = normalize_mix({str(old_major): maxf(0.05, 1.0 - convert_share), str(new_rel["id"]): clampf(convert_share, 0.05, 0.95)})
	_align_settlement_faith(world, civ, int(new_rel["id"]), clampf(convert_share, 0.05, 0.95))
	if make_state:
		civ.state_religion_id = int(new_rel["id"])
	civ.religious_tolerance = clampf(tolerance, 0.05, 0.98)
	_sync_civ_majority(world, civ, true)
	world.record_event("religion", "%s welcomes %s" % [civ.name, name_text],
		"Missionaries and settlers plant %s in %s. It now claims about %d%% of the population, worshipping %s." % [name_text, civ.name, int(round(convert_share * 100.0)), deity],
		2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": ["A deliberate mission and royal patronage introduced the faith."], "immediate": "A new religious minority takes root in the realm.", "icon": "faith"})
	return {"ok": true, "message": "%s plants %s in %s." % [civ.name, name_text, civ.name]}


static func institute_reform(world: WorldState, civ: CivilizationState, rel_id: int, doctrine: String, new_tolerance: float, make_secular: bool) -> Dictionary:
	var rel: Dictionary = religion_by_id(world, rel_id)
	if rel.is_empty() or civ == null or not civ.alive:
		return {"ok": false, "message": "No valid faith and realm selected."}
	if doctrine.strip_edges() != "":
		var docs_v: Variant = rel.get("doctrines", [])
		var docs: Array = docs_v if typeof(docs_v) == TYPE_ARRAY else []
		docs.append(doctrine.strip_edges())
		if docs.size() > 6:
			docs.pop_front()
		rel["doctrines"] = docs
	rel["last_reform_year"] = world.year
	rel["tolerance"] = clampf(maxf(new_tolerance, float(rel.get("tolerance", 0.5))), 0.05, 0.98)
	for c: CivilizationState in _followers_of(world, rel_id):
		c.religious_tolerance = clampf(new_tolerance, 0.05, 0.98)
	if make_secular:
		civ.secularism = clampf(civ.secularism + 0.15, 0.0, 0.9)
		civ.clergy_power = clampf(civ.clergy_power - 0.10, 0.0, 0.9)
		civ.government = "republic" if civ.government == "theocracy" else civ.government
	world.record_event("religion", "Religious reform in %s" % civ.name,
		"%s's council and clergy proclaim a reform of %s. %s" % [civ.name, str(rel.get("name", "the faith")), ("The realm adopts a more secular public life." if make_secular else "A new teaching is added to the canon: \"%s\"" % doctrine.strip_edges())],
		2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": ["The ruler and learned classes judged that the faith must answer a changing society."],
			"immediate": "Tolerance is now %d%%%s." % [int(round(new_tolerance * 100.0)), "; the realm becomes more secular" if make_secular else ""], "icon": "faith"})
	return {"ok": true, "message": "%s reformed in %s." % [str(rel.get("name", "The faith")), civ.name]}


static func ensure_religion_fields(world: WorldState, rel: Dictionary, rng: RandomNumberGenerator = null, founder_civ: CivilizationState = null, founder_name: String = "") -> void:
	if rel.is_empty():
		return
	var r: RandomNumberGenerator = rng
	if r == null:
		r = IdentitySim.local_rng(world, "religion_fields:%d" % int(rel.get("id", -1)))
	var rid: int = int(rel.get("id", -1))
	if not rel.has("symbol") or str(rel.get("symbol", "")) == "":
		var base_name: String = str(rel.get("name", "faith")) + str(rel.get("deity", ""))
		var idx: int = absi(base_name.hash() + rid * 7) % SYMBOL_POOL.size()
		var sym: Dictionary = SYMBOL_POOL[idx]
		rel["symbol"] = str(sym.get("name", "Sacred Circle"))
		rel["symbol_glyph"] = str(sym.get("glyph", "◎"))
		rel["symbol_meaning"] = str(sym.get("meaning", "faith and community"))
	rel["symbol_color"] = str(rel.get("symbol_color", rel.get("color", _faith_color(rid))))
	if not rel.has("text_mode"):
		var has_writing: bool = false
		if founder_civ != null:
			has_writing = founder_civ.has_tech("writing") or founder_civ.has_tech("printing_press")
		rel["text_mode"] = "written scripture" if has_writing else "oral tradition"
	if not rel.has("oral_traditions") or typeof(rel.get("oral_traditions")) != TYPE_ARRAY or (rel.get("oral_traditions") as Array).is_empty():
		var orals: Array = []
		var oi: int = r.randi_range(0, ORAL_TRADITION_POOL.size() - 1)
		orals.append(str(ORAL_TRADITION_POOL[oi]))
		orals.append("Sayings of %s" % str(founder_name) if str(founder_name) != "" else "Sayings of the first keepers")
		rel["oral_traditions"] = orals
	if not rel.has("ceremonies") or typeof(rel.get("ceremonies")) != TYPE_ARRAY or (rel.get("ceremonies") as Array).is_empty():
		var cerr: Array = CEREMONY_POOL.duplicate()
		var cer: Array = []
		for _i: int in range(3):
			if cerr.is_empty():
				break
			var ci: int = r.randi_range(0, cerr.size() - 1)
			cer.append(str(cerr[ci]))
			cerr.remove_at(ci)
		rel["ceremonies"] = cer
	if not rel.has("traditions") or typeof(rel.get("traditions")) != TYPE_ARRAY or (rel.get("traditions") as Array).is_empty():
		var trr: Array = RELIGIOUS_TRADITION_POOL.duplicate()
		var trs: Array = []
		for _i2: int in range(2):
			if trr.is_empty():
				break
			var ti: int = r.randi_range(0, trr.size() - 1)
			trs.append(str(trr[ti]))
			trr.remove_at(ti)
		rel["traditions"] = trs
	if not rel.has("institutions") or typeof(rel.get("institutions")) != TYPE_ARRAY or (rel.get("institutions") as Array).is_empty():
		var inst: Array = []
		inst.append("College of %s" % str(rel.get("clergy_title", "Keepers")))
		inst.append("House of the %s" % str(rel.get("symbol", "Circle")))
		var doc_text: String = " ".join(_str_array(rel.get("doctrines", []))).to_lower()
		if doc_text.contains("poor") or doc_text.contains("stranger") or doc_text.contains("mercy"):
			inst.append("Houses of Mercy")
		else:
			inst.append(str(INSTITUTION_POOL[r.randi_range(0, INSTITUTION_POOL.size() - 1)]))
		rel["institutions"] = inst
	rel["institution_summary"] = ", ".join(_str_array(rel.get("institutions", [])))
	if not rel.has("dress_code") or str(rel.get("dress_code", "")) == "":
		var zeal_f: float = float(rel.get("zeal", 0.5))
		var doc_low: String = " ".join(_str_array(rel.get("doctrines", []))).to_lower()
		if zeal_f > 0.68:
			rel["dress_code"] = "modest layered robes, covered hair and a %s amulet" % str(rel.get("symbol_glyph", ""))
		elif doc_low.contains("poor") or doc_low.contains("stranger") or doc_low.contains("mercy"):
			rel["dress_code"] = "plain garments with a charity pouch and a %s pin" % str(rel.get("symbol_glyph", ""))
		else:
			rel["dress_code"] = "daily dress with a small %s stitch or pendant" % str(rel.get("symbol_glyph", ""))
	if not rel.has("moral_values") or typeof(rel.get("moral_values")) != TYPE_ARRAY:
		var mv: Array = []
		var low_d: String = " ".join(_str_array(rel.get("doctrines", []))).to_lower()
		if low_d.contains("poor") or low_d.contains("mercy") or low_d.contains("peace"):
			mv.append("Compassion")
		if low_d.contains("oath") or low_d.contains("law") or low_d.contains("consent"):
			mv.append("Justice")
		if low_d.contains("written") or low_d.contains("star") or low_d.contains("read"):
			mv.append("Learning")
		if low_d.contains("work") or low_d.contains("gift") or low_d.contains("land"):
			mv.append("Stewardship")
		if mv.is_empty():
			mv.append("Devotion")
		rel["moral_values"] = mv
	if not rel.has("leaders") or typeof(rel.get("leaders")) != TYPE_ARRAY or (rel.get("leaders") as Array).is_empty():
		var lead_name: String = str(rel.get("leader_name", rel.get("prophet", founder_name)))
		if lead_name == "":
			lead_name = "First Keeper"
		rel["leader_name"] = lead_name
		rel["leader_title"] = str(rel.get("leader_title", rel.get("clergy_title", "Leader")))
		rel["leader_since"] = int(rel.get("leader_since", rel.get("founded_year", 1)))
		rel["leaders"] = [{"name": lead_name, "title": str(rel.get("leader_title", "Leader")), "since": int(rel.get("leader_since", 1)), "until": -1}]
	if not rel.has("communities") or typeof(rel.get("communities")) != TYPE_ARRAY:
		rel["communities"] = []
	if not rel.has("places_of_worship"):
		rel["places_of_worship"] = 0
	if not rel.has("temple_settlements"):
		rel["temple_settlements"] = 0
	if not rel.has("community_count"):
		rel["community_count"] = 0
	if not rel.has("scripture_year"):
		rel["scripture_year"] = 0


static func law_bias(world: WorldState, civ: CivilizationState, lid: String) -> float:
	if world == null or civ == null:
		return 0.0
	var rel: Dictionary = religion_by_id(world, civ.religion_id)
	if rel.is_empty():
		return 0.0
	var doc_text: String = " ".join(_str_array(rel.get("doctrines", []))).to_lower()
	var share: float = majority_share(civ)
	var bias: float = 0.0
	if doc_text.contains("poor") or doc_text.contains("stranger") or doc_text.contains("mercy"):
		if lid in ["grain_dole", "debt_relief", "communal_granaries", "public_health"]:
			bias += 0.10
	if doc_text.contains("written") or doc_text.contains("read") or doc_text.contains("star"):
		if lid == "public_schooling":
			bias += 0.12
	if doc_text.contains("consent") or doc_text.contains("peace"):
		if lid in ["religious_toleration", "free_cities", "open_borders"]:
			bias += 0.10
	if doc_text.contains("work") or doc_text.contains("gift"):
		if lid == "guild_charters":
			bias += 0.08
	if civ.clergy_power > 0.45 and civ.secularism < 0.25:
		if lid == "religious_toleration":
			bias += 0.08 if float(rel.get("tolerance", 0.5)) > 0.6 else -0.10
		if lid == "public_schooling" and civ.clergy_power > 0.62:
			bias -= 0.08
	if civ.state_religion_id == civ.religion_id and share > 0.65:
		if lid in ["military_conscription", "tariff_walls"]:
			bias += 0.04
	return clampf(bias, -0.16, 0.16)


static func historical_origin(world: WorldState, rel: Dictionary) -> String:
	var cid: int = int(rel.get("founder_civ_id", -1))
	var c: CivilizationState = world.civ(cid)
	return "Founded Year %d by %s%s" % [int(rel.get("founded_year", 1)), str(rel.get("prophet", "unknown")), (" of " + c.name) if c != null else ""]
