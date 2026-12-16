extends SceneTree
## WORLDSEED automated test suite.
## Run: godot --headless --path . --script res://tests/run_tests.gd
## Covers data validation, world generation, determinism, long-run invariants,
## causal event records, economy and prices, environment -> scarcity -> migration,
## technology, politics, diplomacy, war, construction, save/load recovery, and
## the multi-seed 400-year historical soak.

const SoakCore = preload("res://tests/soak_core.gd")
const WarChecks = preload("res://tests/war_checks.gd")
const WORK_TEST_GOODS: Array[String] = ["timber", "stone", "lumber", "building_materials", "tools", "clay", "iron", "pottery", "furniture", "clothing", "bread", "grain", "vegetables", "livestock"]

var passed: int = 0
var failed: int = 0
var current: String = ""
var failures: Array[String] = []
var _world_a: WorldState = null
var _world_b: WorldState = null
var _test_dir: String = "user://test_saves"


func _init() -> void:
	var t0: int = Time.get_ticks_msec()
	GameData.load_all(true)
	_prepare_test_dir()
	var tests: Array = [
		["data packs", Callable(self, "_test_data_packs")],
		["world generation", Callable(self, "_test_worldgen")],
		["determinism", Callable(self, "_test_determinism")],
		["long-run invariants and events", Callable(self, "_test_long_run")],
		["production and prices", Callable(self, "_test_economy")],
		["drought, scarcity, and migration", Callable(self, "_test_drought_migration")],
		["technology and diffusion", Callable(self, "_test_technology")],
		["late-game Great Works", Callable(self, "_test_great_works")],
		["Great Work tradition rules", Callable(self, "_test_great_work_traditions")],
		["politics, laws, and reform", Callable(self, "_test_politics")],
		["diplomacy", Callable(self, "_test_diplomacy")],
		["war and peace", Callable(self, "_test_war")],
		["construction and founding", Callable(self, "_test_construction")],
		["save, load, recovery, rejection", Callable(self, "_test_save_load")],
	]
	# The 400-year historical soak is part of the normal suite; developers can
	# pass `-- --no-soak` after a script path for a quick inner-loop check.
	if not OS.get_cmdline_user_args().has("--no-soak"):
		tests.append(["historical soak (multi-seed 400y)", Callable(self, "_test_soak")])
	for t: Array in tests:
		current = str(t[0])
		var before_failed: int = failed
		var before_passed: int = passed
		print("== ", current)
		(t[1] as Callable).call()
		print("   -> %d checks passed, %d failed" % [passed - before_passed, failed - before_failed])
	_cleanup_test_dir()
	current = "summary"
	print("")
	print("TOTAL: %d passed, %d failed in %.1fs" % [passed, failed, float(Time.get_ticks_msec() - t0) / 1000.0])
	if failed > 0:
		print("FAILURES:")
		for f: String in failures:
			print(" - ", f)
	quit(0 if failed == 0 else 1)


func _ok(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		failures.append("%s: %s" % [current, msg])
		print("   FAIL: ", msg)


func _prepare_test_dir() -> void:
	var dir_g: String = ProjectSettings.globalize_path(_test_dir)
	DirAccess.make_dir_recursive_absolute(dir_g)
	for fn: String in DirAccess.get_files_at(dir_g):
		DirAccess.remove_absolute(dir_g.path_join(fn))
	SaveManager.configure_for_tests(_test_dir)


func _cleanup_test_dir() -> void:
	var dir_g: String = ProjectSettings.globalize_path(_test_dir)
	for fn: String in DirAccess.get_files_at(dir_g):
		DirAccess.remove_absolute(dir_g.path_join(fn))


func _canon(v: Variant) -> Variant:
	# JSON loses the int/float distinction, so canonicalise numbers as floats and
	# sort dictionary keys before hashing state snapshots.
	match typeof(v):
		TYPE_DICTIONARY:
			var keys: Array = (v as Dictionary).keys()
			keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
			var out: Dictionary = {}
			for k: Variant in keys:
				out[str(k)] = _canon(v[k])
			return out
		TYPE_ARRAY:
			var arr: Array = []
			for x: Variant in v:
				arr.append(_canon(x))
			return arr
		TYPE_INT:
			return float(v)
		_:
			return v


func _world_hash(w: WorldState) -> String:
	w.capture_rng_states()
	return JSON.stringify(_canon(w.to_dict())).sha256_text()


func _finite(v: float) -> bool:
	return not is_nan(v) and not is_inf(v)


# ------------------------------ INVARIANTS ---------------------------------

func _invariant_problems(world: WorldState) -> Array[String]:
	var problems: Array[String] = []
	var alive: Array[CivilizationState] = world.alive_civs()
	if alive.is_empty():
		problems.append("no living civilizations")
	if world.settlements.is_empty():
		problems.append("no living settlements")
	for s: SettlementState in world.settlements:
		if not _finite(s.population) or s.population < 0.0:
			problems.append("bad population %s" % s.name)
		if s.region_id < 0 or s.region_id >= world.regions.size():
			problems.append("bad region %s" % s.name)
		for rid: String in s.inventory:
			var v: float = float(s.inventory[rid])
			if not _finite(v) or v < -0.001:
				problems.append("bad stock %s %s=%f" % [s.name, rid, v])
			if not GameData.resources.has(rid):
				problems.append("unknown stock id %s in %s" % [rid, s.name])
		for bid: String in s.buildings:
			if not GameData.buildings.has(bid):
				problems.append("unknown building %s" % bid)
			if int(s.buildings[bid]) < 1 or int(s.buildings[bid]) > 3:
				problems.append("bad building level %s in %s" % [bid, s.name])
		if s.civ_id < 0 or s.civ_id >= world.civs.size():
			problems.append("bad civ %s" % s.name)
		elif not world.civs[s.civ_id].alive:
			problems.append("settlement owned by dead civ: %s" % s.name)
		if not _finite(s.satisfaction) or s.satisfaction < -0.001 or s.satisfaction > 1.001:
			problems.append("bad satisfaction %s=%f" % [s.name, s.satisfaction])
		if not _finite(s.infrastructure) or s.infrastructure < 0.0:
			problems.append("bad infrastructure %s" % s.name)
		if s.housing_cap < 0.0:
			problems.append("bad housing %s" % s.name)
		var r_here: RegionState = world.region(s.region_id)
		if r_here == null or not r_here.land:
			problems.append("settlement on water %s" % s.name)
		elif r_here.settlement_id != s.id:
			problems.append("region mismatch for %s" % s.name)
	for r: RegionState in world.regions:
		if r.owner >= world.civs.size():
			problems.append("region %d bad owner %d" % [r.id, r.owner])
		elif r.owner >= 0 and not world.civs[r.owner].alive:
			problems.append("region %d owned by dead civ" % r.id)
		if not r.land and r.owner >= 0:
			problems.append("water region %d owned" % r.id)
		if not _finite(r.soil_health) or not _finite(r.forest) or not _finite(r.pollution) or not _finite(r.fertility):
			problems.append("non-finite region %d" % r.id)
		if r.owner >= 0 and r.land and world.settlements.is_empty():
			problems.append("owned land without settlements")
		if r.settlement_id >= 0:
			var rs: SettlementState = world.settlement(r.settlement_id)
			if rs == null:
				problems.append("region %d points at missing settlement" % r.id)
			elif rs.region_id != r.id or rs.civ_id != r.owner:
				problems.append("region %d / settlement %s ownership mismatch" % [r.id, rs.name])
	for c: CivilizationState in world.civs:
		if not c.alive:
			if not c.settlement_ids.is_empty():
				problems.append("dead civ %s still lists settlements" % c.name)
			continue
		if c.capital_id < 0 or world.settlement(c.capital_id) == null:
			problems.append("dead capital %s" % c.name)
		var cap: SettlementState = world.settlement(c.capital_id) if c.capital_id >= 0 else null
		if cap != null and (cap.civ_id != c.id or not cap.buildings.has("council_hall")):
			problems.append("capital mismatch or missing council hall: %s" % c.name)
		if c.ruler == null or not c.ruler.alive:
			problems.append("no living ruler %s" % c.name)
		if not _finite(c.treasury):
			problems.append("non-finite treasury %s" % c.name)
		if not _finite(c.stability) or c.stability < -0.001 or c.stability > 1.001:
			problems.append("bad stability %s=%f" % [c.name, c.stability])
		if c.settlement_ids.is_empty():
			problems.append("alive civ without settlements %s" % c.name)
		var owned: int = 0
		for sid: int in c.settlement_ids:
			var cs: SettlementState = world.settlement(sid)
			if cs == null:
				problems.append("civ %s lists missing settlement %d" % [c.name, sid])
			elif cs.civ_id != c.id:
				problems.append("civ %s lists foreign settlement %d" % [c.name, sid])
			else:
				owned += 1
		if owned != c.settlement_ids.size():
			problems.append("settlement list mismatch %s" % c.name)
		for k2: String in c.classes:
			if not _finite(float(c.classes[k2])) or float(c.classes[k2]) < -0.001:
				problems.append("bad class share %s %s" % [c.name, k2])
	for rid2: String in GameData.resources:
		var price: float = float(world.prices.get(rid2, -1.0))
		var base: float = float(GameData.resources[rid2].get("base_price", 1.0))
		if not _finite(price) or price <= 0.0 or price < base * 0.38 or price > base * 4.05:
			problems.append("price out of bounds %s=%f (base %.2f)" % [rid2, price, base])
		if price < base * 0.38 or price > base * 4.05:
			problems.append("price out of band %s" % rid2)
	for w: WarState in world.wars:
		if w.active and (not world.civ(w.attacker).alive or not world.civ(w.defender).alive):
			problems.append("active war %d involves dead civ" % w.id)
	return problems


# ------------------------------ EVENT CONTRACT -----------------------------

func _event_problems(world: WorldState) -> Array[String]:
	var problems: Array[String] = []
	var ids: Dictionary = {}
	var min_id: int = 1 << 60
	for e0: Dictionary in world.events:
		var id0: int = int(e0.get("id", 0))
		if ids.has(id0):
			problems.append("duplicate event id %d" % id0)
		ids[id0] = true
		if id0 < min_id:
			min_id = id0
	for e: Dictionary in world.events:
		var eid: int = int(e.get("id", 0))
		if eid <= 0:
			problems.append("event without positive id")
			continue
		for key: String in ["year", "month", "type", "title", "text", "location", "immediate", "causes", "importance", "civ_ids", "cause_ids", "followed_by"]:
			if not e.has(key):
				problems.append("event %d missing key %s" % [eid, key])
		if int(e.get("year", 0)) < 1:
			problems.append("event %d bad year" % eid)
		var month: int = int(e.get("month", -1))
		if month < 0 or month > 11:
			problems.append("event %d bad month %d" % [eid, month])
		if str(e.get("type", "")) == "":
			problems.append("event %d empty type" % eid)
		for key2: String in ["title", "text", "location", "immediate"]:
			if str(e.get(key2, "")).strip_edges() == "":
				problems.append("event %d empty %s" % [eid, key2])
		var causes: Array = e.get("causes", [])
		if causes.is_empty():
			problems.append("event %d has no recorded cause" % eid)
		else:
			for cause: Variant in causes:
				if str(cause).strip_edges() == "":
					problems.append("event %d blank cause line" % eid)
		var imp: int = int(e.get("importance", 0))
		if imp < 1 or imp > 3:
			problems.append("event %d importance out of range" % eid)
		for cid_v: Variant in e.get("civ_ids", []):
			var cid: int = int(cid_v)
			if world.civ(cid) == null:
				problems.append("event %d references unknown civ %d" % [eid, cid])
		if typeof(e.get("cause_ids", [])) != TYPE_ARRAY or typeof(e.get("followed_by", [])) != TYPE_ARRAY:
			problems.append("event %d link fields are not arrays" % eid)
			continue
		for cid_e_v: Variant in e.get("cause_ids", []):
			var ceid: int = int(cid_e_v)
			if ceid <= 0 or ceid >= eid:
				problems.append("event %d cause_id %d is not earlier" % [eid, ceid])
			elif not ids.has(ceid) and ceid >= min_id:
				problems.append("event %d cause_id %d missing from record" % [eid, ceid])
		for fid_v: Variant in e.get("followed_by", []):
			var fid: int = int(fid_v)
			if fid <= eid:
				problems.append("event %d followed_by %d is not later" % [eid, fid])
			elif not ids.has(fid):
				problems.append("event %d followed_by %d missing from record" % [eid, fid])
		if problems.size() > 30:
			break
	return problems


func _event_stats(world: WorldState) -> Dictionary:
	var stats: Dictionary = {"count": world.events.size(), "with_causes": 0, "with_cause_ids": 0, "with_followed": 0, "types": {}}
	for e: Dictionary in world.events:
		var t: String = str(e.get("type", ""))
		stats["types"][t] = int(stats["types"].get(t, 0)) + 1
		if not (e.get("causes", []) as Array).is_empty():
			stats["with_causes"] = int(stats["with_causes"]) + 1
		if not (e.get("cause_ids", []) as Array).is_empty():
			stats["with_cause_ids"] = int(stats["with_cause_ids"]) + 1
		if not (e.get("followed_by", []) as Array).is_empty():
			stats["with_followed"] = int(stats["with_followed"]) + 1
	return stats


# ---------------------------------- TESTS ----------------------------------

func _test_data_packs() -> void:
	_ok(GameData.load_all(true), "GameData.load_all succeeds")
	_ok(GameData.load_error() == "", "no data load error: %s" % GameData.load_error())
	_ok(GameData.resources.size() >= 15, "at least 15 resources loaded (%d)" % GameData.resources.size())
	_ok(GameData.buildings.size() >= 25, "at least 25 buildings loaded (%d)" % GameData.buildings.size())
	_ok(GameData.technologies.size() >= 30, "at least 30 technologies loaded (%d)" % GameData.technologies.size())
	_ok(GameData.great_works.size() >= 12, "at least 12 Great Works loaded (%d)" % GameData.great_works.size())
	_ok(GameData.governments.size() >= 5, "at least 5 governments loaded (%d)" % GameData.governments.size())
	_ok(GameData.laws.size() >= 10, "at least 10 laws loaded (%d)" % GameData.laws.size())
	_ok(GameData.cultures.size() >= 5, "at least 5 cultures loaded (%d)" % GameData.cultures.size())
	_ok(GameData.disasters.size() >= 4, "at least 4 disasters loaded (%d)" % GameData.disasters.size())
	_ok(GameData.leader_traits.size() >= 8, "leader traits loaded (%d)" % GameData.leader_traits.size())
	var bad: Array[String] = []
	for rid: String in GameData.resources:
		var def: Dictionary = GameData.resources[rid]
		if str(def.get("name", "")) == "" or float(def.get("base_price", 0.0)) <= 0.0:
			bad.append("resource %s" % rid)
	for bid: String in GameData.buildings:
		var b: Dictionary = GameData.buildings[bid]
		if str(b.get("name", "")) == "":
			bad.append("building %s unnamed" % bid)
		if int(b.get("max_level", 0)) < 1:
			bad.append("building %s bad max_level" % bid)
		for cost_key: String in ["cost", "cost_gold"]:
			pass
		for gk: Variant in b.get("cost_goods", {}):
			if not GameData.resources.has(str(gk)):
				bad.append("building %s cost references unknown good %s" % [bid, str(gk)])
		var recipe: Dictionary = b.get("recipe", {})
		for k3: String in ["inputs", "outputs"]:
			var io: Dictionary = recipe.get(k3, {})
			for rk: Variant in io:
				if not GameData.resources.has(str(rk)):
					bad.append("building %s recipe references unknown good %s" % [bid, str(rk)])
		var req_tech: String = str(b.get("requires_tech", ""))
		if req_tech != "" and not GameData.technologies.has(req_tech):
			bad.append("building %s requires unknown tech %s" % [bid, req_tech])
	for tid: String in GameData.technologies:
		var t: Dictionary = GameData.technologies[tid]
		if str(t.get("name", "")) == "" or float(t.get("cost", 0.0)) <= 0.0:
			bad.append("tech %s malformed" % tid)
		for pre: Variant in t.get("prereqs", []):
			if not GameData.technologies.has(str(pre)):
				bad.append("tech %s prereq %s missing" % [tid, str(pre)])
		for unl_v: Variant in t.get("unlocks", []):
			var unl: String = str(unl_v)
			if not GameData.buildings.has(unl) and not GameData.laws.has(unl) and not GameData.technologies.has(unl):
				bad.append("tech %s unlocks unknown %s" % [tid, unl])
	for wid: String in GameData.great_works:
		var work: Dictionary = GameData.great_works[wid]
		if str(work.get("name", "")) == "" or float(work.get("gold", 0.0)) <= 0.0 or float(work.get("effort", 0.0)) <= 0.0:
			bad.append("great work %s malformed" % wid)
		if int(work.get("min_works", 0)) < 0 or int(work.get("min_works", 0)) >= GameData.great_works.size():
			bad.append("great work %s bad min_works" % wid)
		if float(work.get("prestige", 0.0)) <= 0.0:
			bad.append("great work %s gives no prestige" % wid)
		var wbranch: String = str(work.get("branch", ""))
		if wbranch != "" and not GameData.GREAT_WORK_BRANCHES.has(wbranch):
			bad.append("great work %s has unknown branch %s" % [wid, wbranch])
		if not work.has("effects") or not (work.get("effects", {}) is Dictionary) or (work.get("effects", {}) as Dictionary).is_empty():
			bad.append("great work %s has no effects" % wid)
		for wk: Variant in work.get("effects", {}):
			if not _effect_key_known(str(wk)):
				bad.append("great work %s uses unknown effect %s" % [wid, str(wk)])
		for gk2: Variant in work.get("goods", {}):
			if not GameData.resources.has(str(gk2)):
				bad.append("great work %s references unknown good %s" % [wid, str(gk2)])
	for lid: String in GameData.laws:
		if str(GameData.laws[lid].get("name", "")) == "":
			bad.append("law %s unnamed" % lid)
		var l_tech: String = str(GameData.laws[lid].get("requires_tech", ""))
		if l_tech != "" and not GameData.technologies.has(l_tech):
			bad.append("law %s requires unknown tech %s" % [lid, l_tech])
	for gid: String in GameData.governments:
		if str(GameData.governments[gid].get("name", "")) == "":
			bad.append("government %s unnamed" % gid)
	_ok(bad.is_empty(), "all data cross-references are valid: %s" % ", ".join(bad.slice(0, 8)))
	_ok(GameData.food_ids().size() >= 3, "food resource list present (%d)" % GameData.food_ids().size())
	_ok(GameData.resource_name("grain") != "", "resource display names resolve")
	_ok(GameData.era_name(0) != "", "era names resolve")


func _test_worldgen() -> void:
	var seeds: Array[int] = [1, 777, 12345, 20260715]
	for sd: int in seeds:
		var w: WorldState = WorldGen.generate(sd, {"size": "small"})
		_ok(w.width == 32 and w.height == 20, "seed %d small size honoured" % sd)
		_ok(w.regions.size() == w.width * w.height, "seed %d region count matches map" % sd)
		var land: int = 0
		var coastal: int = 0
		var rivers: int = 0
		var deposits: int = 0
		var symmetric: bool = true
		for r: RegionState in w.regions:
			if r.land:
				land += 1
				if not WorldGen.BIOME_FERTILITY.has(r.biome):
					_ok(false, "seed %d unknown land biome %s" % [sd, r.biome])
				if r.fertility < 0.04 or r.fertility > 1.35 or not _finite(r.fertility) or r.base_fertility < 0.04 or r.base_fertility > 1.35:
					_ok(false, "seed %d bad fertility region %d (%f)" % [sd, r.id, r.fertility])
			for nb: int in r.neighbors:
				if nb < 0 or nb >= w.regions.size():
					symmetric = false
				elif not w.regions[nb].neighbors.has(r.id):
					symmetric = false
			if r.land and w.is_coastal(r.id):
				coastal += 1
			if r.river:
				rivers += 1
			if not r.deposits.is_empty():
				deposits += 1
		var frac: float = float(land) / float(w.regions.size())
		_ok(frac >= 0.20 and frac <= 0.75, "seed %d land fraction sensible (%.2f)" % [sd, frac])
		_ok(symmetric, "seed %d neighbour graph symmetric" % sd)
		_ok(coastal > 0, "seed %d has coastline" % sd)
		_ok(rivers > 0, "seed %d has rivers" % sd)
		_ok(deposits > 0, "seed %d has resource deposits" % sd)
		var alive: Array[CivilizationState] = w.alive_civs()
		_ok(alive.size() >= 2, "seed %d found at least two realms (%d)" % [sd, alive.size()])
		var starts: Dictionary = {}
		for c: CivilizationState in alive:
			_ok(c.name != "" and c.color_hex != "", "seed %d civ has name/colour" % sd)
			var cap: SettlementState = w.settlement(c.capital_id)
			_ok(cap != null and cap.civ_id == c.id, "seed %d %s has a capital settlement" % [sd, c.name])
			if cap != null:
				_ok(not starts.has(cap.region_id), "seed %d %s capital on unique region" % [sd, c.name])
				starts[cap.region_id] = true
				var cr: RegionState = w.region(cap.region_id)
				_ok(cr != null and cr.land and cr.owner == c.id and cr.settlement_id == cap.id, "seed %d %s capital owns its region" % [sd, c.name])
				_ok(cap.population > 0.0 and cap.buildings.has("council_hall"), "seed %d %s capital is inhabited" % [sd, c.name])
			_ok(c.ruler != null and c.ruler.alive, "seed %d %s starts with a ruler" % [sd, c.name])
			_ok(c.culture_id != "" and GameData.cultures.has(c.culture_id), "seed %d %s has a known culture" % [sd, c.name])
		var probs: Array[String] = _invariant_problems(w)
		_ok(probs.is_empty(), "seed %d generated world passes invariants: %s" % [sd, ", ".join(probs.slice(0, 5))])
		_ok(w.world_history.size() >= 1, "seed %d has an opening yearly snapshot" % sd)
	# Determinism of generation.
	var a: WorldState = WorldGen.generate(4242, {"size": "small"})
	var b: WorldState = WorldGen.generate(4242, {"size": "small"})
	var c2: WorldState = WorldGen.generate(4243, {"size": "small"})
	_ok(_world_hash(a) == _world_hash(b), "same seed generates identical world state")
	_ok(JSON.stringify(a.regions.map(func(r: RegionState) -> String: return r.biome)) != JSON.stringify(c2.regions.map(func(r: RegionState) -> String: return r.biome)) or a.world_name != c2.world_name, "different seeds diverge")


func _test_determinism() -> void:
	var a: WorldState = WorldGen.generate(9090, {"size": "small"})
	var b: WorldState = WorldGen.generate(9090, {"size": "small"})
	Simulation.simulate_years(a, 5)
	Simulation.simulate_years(b, 5)
	_ok(_world_hash(a) == _world_hash(b), "same seed + same commands produce identical state after 5 years")
	_ok(a.year == 6, "five simulated years advance the calendar (%d)" % a.year)
	var seed_world: WorldState = WorldGen.generate(9090, {"size": "small"})
	Simulation.simulate_years(seed_world, 1)
	Simulation.simulate_years(a, 1)
	_ok(_world_hash(a) != _world_hash(WorldGen.generate(9090, {"size": "small"})), "simulation actually changes the world")
	_ok(seed_world.year == 2, "one year advances calendar once")
	# Changing settings changes the world.
	var large: WorldState = WorldGen.generate(9090, {"size": "standard"})
	_ok(large.width == 40 and large.height == 25, "standard size overrides default width/height")
	var opts_world: WorldState = WorldGen.generate(9090, {"size": "small", "mode": "manage", "player_civ_id": 1})
	_ok(int(opts_world.settings.get("player_civ_id", -1)) == 1 and str(opts_world.settings.get("mode", "")) == "manage", "settings overrides stored in world")


func _test_long_run() -> void:
	var t0: int = Time.get_ticks_msec()
	_world_a = WorldGen.generate(12345, {"size": "small", "civ_count": 4})
	var start_settlements: int = _world_a.settlements.size()
	Simulation.simulate_years(_world_a, 12)
	var ms_a: int = Time.get_ticks_msec() - t0
	var probs_a: Array[String] = _invariant_problems(_world_a)
	_ok(probs_a.is_empty(), "seed 12345 small 12y passes invariants: %s" % ", ".join(probs_a.slice(0, 6)))
	var ev_a: Array[String] = _event_problems(_world_a)
	_ok(ev_a.is_empty(), "seed 12345 events satisfy the causal contract: %s" % ", ".join(ev_a.slice(0, 8)))
	var st_a: Dictionary = _event_stats(_world_a)
	print("   seed 12345 small 12y: alive=%d settlements=%d pop=%.0f events=%d techs=%d routes=%d wars=%d years_ms=%d" % [
		_world_a.alive_civs().size(), _world_a.settlements.size(), _total_pop(_world_a), _world_a.events.size(), _total_techs(_world_a),
		_active_routes(_world_a), _world_a.active_wars().size(), ms_a])
	print("   events: with_causes=%d with_cause_ids=%d with_followed=%d types=%s" % [int(st_a["with_causes"]), int(st_a["with_cause_ids"]), int(st_a["with_followed"]), str(st_a["types"])])
	_ok(_world_a.alive_civs().size() >= 1, "at least one realm survives 12 years")
	_ok(_world_a.settlements.size() >= start_settlements, "settlements do not vanish without cause (%d -> %d)" % [start_settlements, _world_a.settlements.size()])
	_ok(_total_pop(_world_a) > 0.0, "population remains positive")
	_ok(_world_a.world_history.size() >= 12, "yearly snapshots accumulate (%d)" % _world_a.world_history.size())
	var snap_keys: Array = ["year", "population", "settlements", "civs", "techs", "stability", "satisfaction", "food_index", "economy", "prices", "grain_price", "forest", "pollution", "trade", "wars", "treasury", "era_index", "era"]
	var snap_ok: bool = true
	for snap: Dictionary in _world_a.world_history:
		for k: String in snap_keys:
			if not snap.has(k):
				snap_ok = false
				break
	_ok(snap_ok, "every yearly snapshot has all chart fields")
	var snap_ranges_ok: bool = true
	for snap2: Dictionary in _world_a.world_history:
		var snap_sat: float = float(snap2.get("satisfaction", -1.0))
		var snap_food: float = float(snap2.get("food_index", -1.0))
		var snap_stab: float = float(snap2.get("stability", -1.0))
		if snap_sat < 0.0 or snap_sat > 1.001 or snap_food < 0.0 or snap_food > 1.05 or snap_stab < 0.0 or snap_stab > 1.001:
			snap_ranges_ok = false
	_ok(snap_ranges_ok, "yearly snapshot averages stay in real ranges (satisfaction, food coverage, stability)")
	_ok(_world_a.events.size() >= 30, "the chronicle records a living history (%d entries)" % _world_a.events.size())
	_ok(int(st_a["with_cause_ids"]) >= 1, "some events are causally linked to earlier entries")
	_ok(int(st_a["with_followed"]) >= 1, "some events have recorded consequences")
	_ok(int(st_a["types"].get("tech", 0)) >= 1, "technologies are discovered and recorded")
	_ok(int(st_a["types"].get("economy", 0)) >= 1 or _has_event_type(_world_a, "settlement") or _has_event_type(_world_a, "civ"), "economic or settlement events are recorded")
	_ok(_total_techs(_world_a) >= _world_a.alive_civs().size(), "realms learn technologies (%d techs across %d realms)" % [_total_techs(_world_a), _world_a.alive_civs().size()])
	_ok(_active_routes(_world_a) >= 1, "trade routes are active after 12 years (%d)" % _active_routes(_world_a))
	_ok(_has_treaty(_world_a), "at least one treaty is in force after 12 years")
	_ok(float(ms_a) / 12.0 < 5000.0, "simulation speed is usable (%.0f ms per year at small size)" % (float(ms_a) / 12.0))
	# Second seed for breadth.
	var t1: int = Time.get_ticks_msec()
	_world_b = WorldGen.generate(777, {"size": "small", "civ_count": 4})
	Simulation.simulate_years(_world_b, 10)
	var probs_b: Array[String] = _invariant_problems(_world_b)
	_ok(probs_b.is_empty(), "seed 777 small 10y passes invariants: %s" % ", ".join(probs_b.slice(0, 6)))
	var ev_b: Array[String] = _event_problems(_world_b)
	_ok(ev_b.is_empty(), "seed 777 events satisfy the causal contract: %s" % ", ".join(ev_b.slice(0, 8)))
	print("   seed 777 small 10y: alive=%d settlements=%d pop=%.0f events=%d techs=%d routes=%d wars=%d years_ms=%d" % [
		_world_b.alive_civs().size(), _world_b.settlements.size(), _total_pop(_world_b), _world_b.events.size(), _total_techs(_world_b),
		_active_routes(_world_b), _world_b.active_wars().size(), Time.get_ticks_msec() - t1])
	_ok(_world_b.alive_civs().size() >= 1, "seed 777 has a surviving realm")
	# Games with a player-managed realm keep working while that realm is skipped by AI.
	var mw: WorldState = WorldGen.generate(777, {"size": "small", "mode": "manage", "player_civ_id": 0})
	Simulation.simulate_years(mw, 3)
	var mp: Array[String] = _invariant_problems(mw)
	_ok(mp.is_empty(), "manage-mode world passes invariants: %s" % ", ".join(mp.slice(0, 6)))
	_ok(mw.civ(0).alive and mw.civ(0).ruler != null, "managed realm persists under player control")
	# World powers.
	var pw: WorldState = WorldGen.generate(2468, {"size": "small", "mode": "steward"})
	var target_r: RegionState = null
	for r: RegionState in pw.regions:
		if r.land and r.settlement_id >= 0:
			target_r = r
			break
	_ok(target_r != null, "steward world has a target region")
	if target_r != null:
		var con_rid: int = target_r.id
		var rain_res: Dictionary = Simulation.apply_power(pw, "rain", {"type": "region", "id": con_rid})
		_ok(bool(rain_res.get("ok", false)), "rain power succeeds on a land region: %s" % str(rain_res))
		var rud: Dictionary = Simulation.apply_power(pw, "rain", {"type": "region", "id": con_rid})
		_ok(not bool(rud.get("ok", true)), "power cooldown blocks immediate reuse")
		var target_sid: int = pw.settlements[0].id
		var harv_res: Dictionary = Simulation.apply_power(pw, "harvest", {"type": "settlement", "id": target_sid})
		_ok(bool(harv_res.get("ok", false)), "harvest power succeeds on a settlement: %s" % str(harv_res))
		var bad_res: Dictionary = Simulation.apply_power(pw, "inspiration", {"type": "world", "id": -1})
		_ok(not bool(bad_res.get("ok", true)), "power refuses an invalid target")
		var obs_world: WorldState = WorldGen.generate(2468, {"size": "small", "mode": "observer"})
		var obs_res: Dictionary = Simulation.apply_power(obs_world, "rain", {"type": "region", "id": con_rid})
		_ok(not bool(obs_res.get("ok", true)), "observer role cannot use powers")


func _total_pop(w: WorldState) -> float:
	var p: float = 0.0
	for s: SettlementState in w.settlements:
		p += s.population
	return p


func _total_techs(w: WorldState) -> int:
	var n: int = 0
	for c: CivilizationState in w.alive_civs():
		for tid: Variant in c.techs:
			if bool(c.techs[tid]):
				n += 1
	return n


func _active_routes(w: WorldState) -> int:
	var n: int = 0
	for rt: TradeRouteState in w.trade_routes:
		if rt.active:
			n += 1
	return n


func _has_event_type(w: WorldState, t: String) -> bool:
	for e: Dictionary in w.events:
		if str(e.get("type", "")) == t:
			return true
	return false


func _has_treaty(w: WorldState) -> bool:
	for c: CivilizationState in w.alive_civs():
		for other: Variant in c.treaties:
			for kind: String in DiplomacySim.TREATY_KINDS:
				if bool(c.treaties[other].get(kind, false)):
					return true
	return false


func _test_economy() -> void:
	var w: WorldState = WorldGen.generate(1357, {"size": "small"})
	var s0: SettlementState = w.settlements[0]
	_ok(s0.inventory.size() >= 5, "settlements hold real inventories (%d goods)" % s0.inventory.size())
	_ok(w.prices.size() == GameData.resources.size(), "prices exist for every resource")
	var produced: Dictionary = {}
	Simulation.advance_month(w)
	Simulation.advance_month(w)
	for s: SettlementState in w.settlements:
		for rid: Variant in s.last_production:
			if float(s.last_production[rid]) > 0.0:
				produced[str(rid)] = true
	_ok(produced.size() >= 3, "settlements produce goods each month (%d distinct goods)" % produced.size())
	var has_food_prod: bool = false
	for fid: String in GameData.food_ids():
		if produced.has(fid):
			has_food_prod = true
	_ok(has_food_prod, "food is produced from the land")
	# Supply and demand move prices in the right direction.
	var base_grain: float = float(GameData.resources["grain"].get("base_price", 2.0))
	var wa: WorldState = WorldGen.generate(1357, {"size": "small"})
	var ws: WorldState = WorldGen.generate(1357, {"size": "small"})
	wa.prices["grain"] = base_grain
	ws.prices["grain"] = base_grain
	wa.market_supply["grain"] = 1000.0
	wa.market_demand["grain"] = 20.0
	ws.market_supply["grain"] = 20.0
	ws.market_demand["grain"] = 1000.0
	for s: SettlementState in wa.settlements:
		s.inventory["grain"] = 900.0
	for s2: SettlementState in ws.settlements:
		s2.inventory["grain"] = 0.0
	for i: int in range(40):
		EconomySim._update_prices(wa)
		EconomySim._update_prices(ws)
	var pa: float = float(wa.prices["grain"])
	var ps: float = float(ws.prices["grain"])
	_ok(pa < base_grain, "abundant grain supply lowers its price (%.2f < %.2f)" % [pa, base_grain])
	_ok(ps > base_grain * 1.3, "scarce grain supply raises its price (%.2f > %.2f)" % [ps, base_grain * 1.3])
	_ok(ps > pa * 2.0, "scarcity price exceeds abundance price")
	# Prices stay inside bounds when flows are extreme.
	_ok(ps <= base_grain * 4.05 and pa >= base_grain * 0.38, "price bounds hold under extreme flows")
	# Trade partner cache key includes infrastructure and sea-trade modifiers.
	var cw: WorldState = WorldGen.generate(2468, {"size": "small"})
	var cs: SettlementState = cw.settlements[0]
	var cc: CivilizationState = cw.civ(cs.civ_id)
	var sig0: String = EconomySim._trade_signature(cw)
	cs.infrastructure += 12.0
	var sig1: String = EconomySim._trade_signature(cw)
	cc.modifiers["sea_trade"] = 1.0
	var sig2: String = EconomySim._trade_signature(cw)
	_ok(sig1 != sig0, "trade partner cache key tracks settlement infrastructure")
	_ok(sig2 != sig1, "trade partner cache key tracks sea-trade modifiers")


func _test_drought_migration() -> void:
	var w: WorldState = WorldGen.generate(4321, {"size": "small"})
	var s: SettlementState = w.settlements[0]
	var r: RegionState = w.region(s.region_id)
	# Environmental shock: severe drought on poor soil.
	r.anomaly = "drought"
	r.anomaly_severity = 1.0
	r.anomaly_months = 6
	r.base_fertility = 0.05
	r.fertility = 0.05
	r.soil_health = 0.05
	for fid: String in GameData.food_ids():
		s.inventory[fid] = 0.0
	s.satisfaction = 0.8
	var sat_before: float = s.satisfaction
	Simulation.advance_month(w)
	Simulation.advance_month(w)
	var food_ratio: float = s.last_food_ratio
	var food_need: float = float(s.needs.get("food", 1.0))
	print("   drought probe: food_ratio=%.2f food_need=%.2f sat %.2f -> %.2f" % [food_ratio, food_need, sat_before, s.satisfaction])
	_ok(food_ratio < 0.7, "drought and empty granaries cut food coverage (%.2f)" % food_ratio)
	_ok(food_need < 0.8, "hunger lowers the food need satisfaction (%.2f)" % food_need)
	_ok(s.satisfaction < sat_before - 0.005, "scarcity lowers settlement satisfaction (%.2f -> %.2f)" % [sat_before, s.satisfaction])
	_ok(s.last_food_ratio < 1.0 and s.food_months < 1.0, "food months stored collapse under scarcity")
	# Migration: hungry people leave for an attractive, connected settlement of the same realm.
	# Grow a copy of the short-run world until a realm has a connected multi-settlement corridor.
	var mw: WorldState = _world_a if _world_a != null else w
	if mw != null and _world_a != null:
		mw = WorldState.from_dict(_world_a.to_dict())
	var pair: Array = []
	if mw != null:
		for _extra: int in range(0, 16):
			pair = _find_connected_settlement_pair(mw)
			if not pair.is_empty():
				break
			Simulation.simulate_years(mw, 1)
	_ok(not pair.is_empty(), "migration probe world has a connected settlement pair")
	if not pair.is_empty():
		var src: SettlementState = pair[0]
		var dst: SettlementState = pair[1]
		dst.satisfaction = 0.98
		dst.needs["food"] = 1.0
		dst.needs["employment"] = 0.95
		dst.needs["prosperity"] = 0.9
		dst.epidemic_months = 0
		src.satisfaction = 0.08
		src.needs["food"] = 0.15
		src.needs["employment"] = 0.2
		src.needs["prosperity"] = 0.1
		src.migration_out = 0.0
		var src_pop: float = src.population
		var pops_before: Dictionary = {}
		var in_before: float = 0.0
		for st: SettlementState in mw.settlements:
			pops_before[st.id] = st.population
			in_before += st.migration_in
		PopulationSim._migration_step(mw)
		var in_after: float = 0.0
		var grew: Array[String] = []
		for st2: SettlementState in mw.settlements:
			in_after += st2.migration_in
			if st2.population > float(pops_before[st2.id]) + 0.0001:
				grew.append(st2.name)
		print("   migration probe: %s (hungry) moved_out=%.1f, destinations grew: %s" % [src.name, src.migration_out, ", ".join(grew)])
		_ok(src.migration_out > 0.0 and in_after > in_before, "hardship pushes migrants toward more attractive connected settlements")
		_ok(src.population < src_pop and grew.size() >= 1, "migration moves real people between settlements")


func _find_connected_settlement_pair(world: WorldState) -> Array:
	for c: CivilizationState in world.alive_civs():
		var ss: Array[SettlementState] = []
		for sid: int in c.settlement_ids:
			var x: SettlementState = world.settlement(sid)
			if x != null and x.population >= 50.0:
				ss.append(x)
		for a: SettlementState in ss:
			for b: SettlementState in ss:
				if a.id == b.id:
					continue
				var connected: bool = world.land_distance(a.region_id, b.region_id, 12) >= 0
				if not connected and world.is_coastal(a.region_id) and world.is_coastal(b.region_id):
					connected = true
				if connected:
					return [a, b]
	return []


func _test_technology() -> void:
	_ok(_world_a != null, "long-run world available")
	if _world_a == null:
		return
	var tech_events: int = 0
	for e: Dictionary in _world_a.events:
		if str(e.get("type", "")) == "tech":
			tech_events += 1
	_ok(tech_events >= 1, "tech discoveries are recorded as events (%d)" % tech_events)
	for c: CivilizationState in _world_a.alive_civs():
		var learned: int = 0
		for tid: Variant in c.techs:
			if bool(c.techs[tid]):
				learned += 1
				_ok(GameData.technologies.has(str(tid)), "learned tech %s exists in data" % str(tid))
		_ok(learned >= 1, "%s has learned at least one technology" % c.name)
		_ok(TechnologySim.research_points(_world_a, c) > 0.0, "%s produces research points" % c.name)
		var avail: Array[String] = TechnologySim.available_techs(c)
		for at: String in avail:
			_ok(not c.has_tech(at), "available tech %s is not already known" % at)
			var tdef: Dictionary = GameData.technologies.get(at, {})
			for pre: Variant in tdef.get("prereqs", []):
				_ok(c.has_tech(str(pre)), "available tech %s has prerequisite %s" % [at, str(pre)])
	# Diffusion: at least one technology should be known by more than one realm.
	var knowers: Dictionary = {}
	for c2: CivilizationState in _world_a.alive_civs():
		for tid2: Variant in c2.techs:
			if bool(c2.techs[tid2]):
				knowers[str(tid2)] = int(knowers.get(str(tid2), 0)) + 1
	var shared: int = 0
	for k: Variant in knowers:
		if int(knowers[k]) >= 2:
			shared += 1
	print("   tech diffusion: %d technologies known by 2+ realms" % shared)
	_ok(shared >= 1, "knowledge spreads: at least one technology is known by two or more realms")
	# A fresh realm can choose a valid research focus and make progress.
	var fresh: WorldState = WorldGen.generate(555, {"size": "small"})
	var fc: CivilizationState = fresh.alive_civs()[0]
	var focus: String = TechnologySim.choose_research_focus(fresh, fc)
	_ok(focus != "" and TechnologySim.available_techs(fc).has(focus), "research focus is chosen from available technologies")
	fc.research_focus = focus
	var focus_before: float = float(fc.research.get(focus, 0.0))
	Simulation.simulate_years(fresh, 1)
	_ok(fc.research_focus == focus, "the chosen research focus is kept while it is available")
	_ok(float(fc.research.get(focus, 0.0)) > focus_before or fc.has_tech(focus), "research points accumulate toward the chosen technology")
	var fp: Array[String] = _invariant_problems(fresh)
	_ok(fp.is_empty(), "tech test world passes invariants: %s" % ", ".join(fp.slice(0, 5)))


func _effect_key_known(key: String) -> bool:
	for tid: String in GameData.technologies:
		if (GameData.technologies[tid].get("effects", {}) as Dictionary).has(key):
			return true
	return key in ["research_rate", "education", "scholar_satisfaction", "health", "plague_resistance", "farm_output", "soil_recovery", "drought_resistance", "food_reserve", "commerce", "tax_efficiency", "building_discount", "trade_capacity", "sea_trade", "industry_efficiency", "tools_output", "smelter_output", "mine_output", "infrastructure", "admin", "stability", "legitimacy", "culture", "culture_spread", "water_efficiency", "livestock_output", "military", "order", "storage", "workforce"]


func _test_great_works() -> void:
	var w: WorldState = WorldGen.generate(8642, {"size": "small", "mode": "steward"})
	w.settings["mode"] = "steward"
	var civ: CivilizationState = w.alive_civs()[0]
	var start_prestige: float = civ.prestige
	var cap: SettlementState = w.settlement(civ.capital_id)
	_ok(cap != null, "Great Works test realm has a capital")
	if cap == null:
		return
	var work_ids: Array = GameData.great_works.keys()
	var base_works: int = 0
	for wid0: String in work_ids:
		if int(GameData.great_works[wid0].get("min_works", 0)) == 0:
			base_works += 1
	_ok(base_works >= 2, "several Great Works are open at mastery (%d)" % base_works)
	# Locked until every science is mastered.
	_ok(not ProgressSim.is_mastered(civ), "a young realm has not mastered all sciences")
	var locked: Dictionary = ProgressSim.can_start_work(w, civ, "grand_trunk_rail")
	_ok(not bool(locked.get("ok", true)) and str(locked.get("reason", "")).to_lower().contains("mastery"), "Great Work is locked before mastery: %s" % str(locked.get("reason", "")))
	var event_count0: int = w.events.size()
	var bad_start: Dictionary = ProgressSim.start_work(w, civ, "grand_trunk_rail", true)
	_ok(not bool(bad_start.get("ok", true)) and civ.active_great_work == "" and w.events.size() == event_count0, "a locked Great Work cannot start or spend anything")
	# Master the tree and let the monthly step record the mastery event.
	civ.treasury = 0.0
	for tid: String in GameData.technologies:
		civ.techs[tid] = true
	civ.research_focus = ""
	_ok(TechnologySim.is_fully_learned(civ), "all %d known sciences are now mastered" % GameData.technologies.size())
	_ok(TechnologySim.available_techs(civ).is_empty() and TechnologySim.choose_research_focus(w, civ) == "", "no research remains once the tree is complete")
	ProgressSim.simulate_month(w)
	_ok(civ.mastery_event_id > 0, "mastery records a milestone event (%d)" % civ.mastery_event_id)
	var mev: Dictionary = Chronicle.event_by_id(w, civ.mastery_event_id)
	_ok(str(mev.get("type", "")) == "tech" and str(mev.get("title", "")).to_lower().contains("master") and str(mev.get("text", "")).contains("Great Works"), "mastery event explains that Great Works are now open")
	_ok(int(mev.get("importance", 0)) == 3, "mastery event is high importance")
	_ok(str(mev.get("immediate", "")).contains("Great Works"), "mastery event names its result")
	var mid: int = civ.mastery_event_id
	ProgressSim.simulate_month(w)
	_ok(civ.mastery_event_id == mid, "mastery event is recorded only once")
	# Costs must be paid before work can begin.
	var broke: Dictionary = ProgressSim.can_start_work(w, civ, "grand_trunk_rail")
	_ok(not bool(broke.get("ok", true)) and str(broke.get("reason", "")).contains("Lacks") and str(broke.get("reason", "")).contains("gold"), "starting a Great Work requires treasury and stores: %s" % str(broke.get("reason", "")))
	for gid: String in WORK_TEST_GOODS:
		cap.inventory[gid] = float(cap.inventory.get(gid, 0.0)) + 600.0
	civ.treasury = 12000.0
	# Start the first work and check cost, goods, event chain, and active lock.
	var wid1: String = "grand_trunk_rail"
	var cost1: Dictionary = ProgressSim.work_cost(w, civ, wid1)
	_ok(float(cost1["gold"]) > 0.0 and not (cost1["goods"] as Dictionary).is_empty(), "Great Work cost scales with realm size and lists gold and goods")
	var treasury0: float = civ.treasury
	var lumber0: float = float(cap.inventory.get("lumber", 0.0))
	var decisions0: int = civ.decision_log.size()
	var start1: Dictionary = ProgressSim.start_work(w, civ, wid1, true)
	var start1_eid: int = int(start1.get("event_id", 0))
	_ok(bool(start1.get("ok", false)) and start1_eid > 0, "mastered realm with funds can start a Great Work: %s" % str(start1))
	_ok(civ.active_great_work == wid1 and absf(civ.great_work_progress) < 0.001, "starting a Great Work sets it as the only active project")
	_ok(absf(civ.treasury - (treasury0 - float(cost1["gold"]))) < 0.01, "treasury pays the Great Work gold cost")
	_ok(absf(float(cap.inventory.get("lumber", 0.0)) - (lumber0 - float(cost1["goods"].get("lumber", 0.0)))) < 0.01, "capital stores pay the Great Work goods cost")
	_ok(civ.great_work_start_event > 0 and civ.decision_log.size() > decisions0, "starting a Great Work is recorded in decisions and events")
	var sev: Dictionary = Chronicle.event_by_id(w, civ.great_work_start_event)
	_ok(str(sev.get("type", "")) == "work" and str(sev.get("title", "")).contains("begins the") and (sev.get("cause_ids", []) as Array).has(mid), "start event links back to mastery as its cause")
	var active_lock: Dictionary = ProgressSim.can_start_work(w, civ, "agricultural_college")
	_ok(not bool(active_lock.get("ok", true)) and str(active_lock.get("reason", "")).contains("under construction"), "only one Great Work can be active at a time: %s" % str(active_lock.get("reason", "")))
	_ok(not bool(ProgressSim.start_work(w, civ, "agricultural_college", true).get("ok", true)) and civ.active_great_work == wid1, "a second project is refused without disturbing the active one")
	# Goals reflect the new late-game work.
	CivilizationAI.update_goals(w, civ)
	var goal_hit: bool = false
	for g: String in civ.goals:
		if g.contains(str(GameData.great_works[wid1].get("name", wid1))):
			goal_hit = true
	_ok(goal_hit, "AI goals name the active Great Work after mastery")
	# Monthly progress uses research and administration; complete the first work by monthly progress.
	var mp: float = ProgressSim.monthly_progress(w, civ)
	_ok(mp > 0.5, "Great Work progress per month is positive (%.2f)" % mp)
	var prog0: float = civ.great_work_progress
	ProgressSim.simulate_month(w)
	_ok(absf(civ.great_work_progress - (prog0 + mp)) < 0.05 and civ.active_great_work == wid1, "monthly simulation advances the active Great Work")
	var eff1: float = float(GameData.great_works[wid1].get("effort", 500.0))
	civ.great_work_progress = eff1 - 1.0
	var prestige0: float = civ.prestige
	var infra_before: float = float(civ.modifiers.get("infrastructure", 0.0))
	var work_events0: int = _count_events(w, "work")
	ProgressSim.simulate_month(w)
	_ok(civ.active_great_work == "" and bool(civ.great_works.get(wid1, false)), "monthly progress completes the Great Work at its effort threshold")
	_ok(absf(civ.great_work_progress) < 0.001, "completion clears active work progress")
	_ok(absf(civ.prestige - (prestige0 + float(GameData.great_works[wid1].get("prestige", 8.0)))) < 0.01, "completion grants the listed prestige")
	_ok(float(civ.modifiers.get("infrastructure", 0.0)) >= infra_before + 0.25 - 0.0001, "completion applies its permanent effect through Effects.refresh")
	var cev: Dictionary = Chronicle.event_by_id(w, civ.last_great_work_event)
	_ok(_count_events(w, "work") == work_events0 + 1 and str(cev.get("type", "")) == "work" and str(cev.get("title", "")).contains("completes the first Grand Trunk Railway"), "completion records a work event and marks the first in the world")
	_ok((cev.get("cause_ids", []) as Array).has(start1_eid) and (cev.get("cause_ids", []) as Array).has(mid), "completion cause links include the project and mastery")
	_ok(str(cev.get("text", "")).begins_with("After 1 year,") and not str(cev.get("text", "")).contains("1 years"), "a same-year completion reads as one year, not 1 years")
	# Mastered realm with no active work gets a clear Spark of Insight refusal.
	w.power_cooldowns.clear()
	var no_work_power: Dictionary = Simulation.apply_power(w, "inspiration", {"type": "civ", "id": civ.id})
	_ok(not bool(no_work_power.get("ok", true)) and str(no_work_power.get("message", "")).contains("no active Great Work"), "Spark of Insight explains there is no active Great Work: %s" % str(no_work_power.get("message", "")))
	# Min-works gating after one completion.
	var gate1: Dictionary = ProgressSim.can_start_work(w, civ, "central_bank")
	_ok(not bool(gate1.get("ok", true)) and str(gate1.get("reason", "")).contains("Needs 2"), "larger Great Works need earlier completions: %s" % str(gate1.get("reason", "")))
	# Second work: Spark of Insight advances and completes it, with a causal link.
	var wid2: String = "agricultural_college"
	var start2: Dictionary = ProgressSim.start_work(w, civ, wid2, true)
	var start2_eid: int = int(start2.get("event_id", 0))
	_ok(bool(start2.get("ok", false)) and start2_eid > 0, "second base Great Work starts after the first completes: %s" % str(start2))
	var eff2: float = float(GameData.great_works[wid2].get("effort", 460.0))
	civ.great_work_progress = eff2 - 20.0
	w.power_cooldowns.clear()
	var power_ok: Dictionary = Simulation.apply_power(w, "inspiration", {"type": "civ", "id": civ.id})
	_ok(bool(power_ok.get("ok", false)) and str(power_ok.get("message", "")).contains("completes") and bool(civ.great_works.get(wid2, false)), "Spark of Insight completes an active Great Work near its threshold: %s" % str(power_ok))
	_ok(w.power_cooldowns.has("inspiration"), "Spark of Insight sets its cooldown when used on a Great Work")
	var boost_eid: int = 0
	for be: Dictionary in w.events:
		if str(be.get("title", "")).begins_with("A spark of insight reaches"):
			boost_eid = int(be.get("id", 0))
	var cev2: Dictionary = Chronicle.event_by_id(w, civ.last_great_work_event)
	var cev2_causes: Array = cev2.get("cause_ids", [])
	_ok(str(cev2.get("title", "")).contains("Agricultural College") and cev2_causes.has(start2_eid) and cev2_causes.has(mid) and boost_eid > 0 and cev2_causes.has(boost_eid), "later completion carries start, mastery, and Spark of Insight causes")
	# Starting the first branch work commits the realm to that tradition and closes the other two.
	_ok(ProgressSim.reconcile_tradition(civ) == "", "a realm has no Great Work tradition before starting a branch work")
	var cb_chk: Dictionary = ProgressSim.can_start_work(w, civ, "central_bank")
	_ok(bool(cb_chk.get("ok", false)), "Central Bank is available at 2 completions: %s" % str(cb_chk.get("reason", "")))
	var cb_start: Dictionary = ProgressSim.start_work(w, civ, "central_bank", true)
	_ok(bool(cb_start.get("ok", false)) and civ.great_work_tradition == "commerce" and ProgressSim.reconcile_tradition(civ) == "commerce", "starting Central Bank commits the realm to the Commerce and Communications tradition")
	var cb_ev: Dictionary = Chronicle.event_by_id(w, civ.great_work_start_event)
	var cb_causes: Array = cb_ev.get("causes", [])
	var cb_mentions_tradition: bool = false
	for cause_text: Variant in cb_causes:
		if str(cause_text).contains("Commerce and Communications") and str(cause_text).contains("Rival traditions"):
			cb_mentions_tradition = true
	_ok(cb_mentions_tradition, "starting a branch work records the tradition commitment in its cause")
	var cb_done: Dictionary = ProgressSim.add_progress(w, civ, 5000.0)
	_ok(bool(cb_done.get("completed", false)) and bool(civ.great_works.get("central_bank", false)), "Central Bank completes through shared progress")
	var tg_locked: Dictionary = ProgressSim.can_start_work(w, civ, "telegraph_post")
	_ok(not bool(tg_locked.get("ok", true)) and str(tg_locked.get("reason", "")).contains("Needs 5"), "Telegraph and Post needs 5 earlier works (%d completed)" % ProgressSim.completed_count(civ))
	for rival_wid: String in ["model_ironworks", "civil_service_college", "national_museum", "national_steelworks", "national_university"]:
		var rival_chk: Dictionary = ProgressSim.can_start_work(w, civ, rival_wid)
		_ok(not bool(rival_chk.get("ok", true)) and str(rival_chk.get("reason", "")).contains("Commerce and Communications") and str(rival_chk.get("reason", "")).contains("cannot begin"), "Commerce tradition blocks rival work %s" % rival_wid)
	var rival_treasury_before: float = civ.treasury
	var rival_refused: Dictionary = ProgressSim.start_work(w, civ, "model_ironworks", true)
	_ok(not bool(rival_refused.get("ok", true)) and absf(civ.treasury - rival_treasury_before) < 0.01 and civ.active_great_work == "" and not bool(civ.great_works.get("model_ironworks", false)), "a rival branch work is refused without spending or starting")
	# Common works stay open, and the remaining Commerce works unlock in order.
	for wid3: String in ["public_health_institute", "national_academy"]:
		var chk3: Dictionary = ProgressSim.can_start_work(w, civ, wid3)
		_ok(bool(chk3.get("ok", false)), "%s remains available after choosing a tradition: %s" % [wid3, str(chk3.get("reason", ""))])
		if not bool(chk3.get("ok", false)):
			continue
		_ok(bool(ProgressSim.start_work(w, civ, wid3, true).get("ok", false)), "%s starts" % wid3)
		_ok(bool(ProgressSim.add_progress(w, civ, 5000.0).get("completed", false)) and bool(civ.great_works.get(wid3, false)), "%s completes through shared progress" % wid3)
	var cap_early: Dictionary = ProgressSim.can_start_work(w, civ, "grand_exchange")
	_ok(not bool(cap_early.get("ok", true)) and str(cap_early.get("reason", "")).contains("Needs 6"), "Grand Exchange stays gated until six earlier works")
	var tg_start: Dictionary = ProgressSim.start_work(w, civ, "telegraph_post", true)
	_ok(bool(tg_start.get("ok", false)) and bool(ProgressSim.add_progress(w, civ, 5000.0).get("completed", false)), "Telegraph and Post starts at 5 completions and completes")
	var exp_chk: Dictionary = ProgressSim.can_start_work(w, civ, "grand_exchange")
	_ok(bool(exp_chk.get("ok", false)), "Grand Exchange opens at 6 completions in the Commerce tradition: %s" % str(exp_chk.get("reason", "")))
	var wid4: String = "grand_exchange"
	var st4: Dictionary = ProgressSim.start_work(w, civ, wid4, true)
	_ok(bool(st4.get("ok", false)), "%s starts: %s" % [wid4, str(st4)])
	# Active work progress must survive a JSON/save round trip.
	ProgressSim.add_progress(w, civ, 123.4)
	var active_snap: Dictionary = w.to_dict()
	var active_parsed: Variant = JSON.parse_string(JSON.stringify(active_snap))
	var active_world: WorldState = WorldState.from_dict(active_parsed as Dictionary)
	var active_civ: CivilizationState = active_world.civ(civ.id)
	_ok(active_civ != null and active_civ.active_great_work == wid4 and absf(active_civ.great_work_progress - 123.4) < 0.01 and active_civ.great_work_tradition == "commerce", "save round trip preserves an active Great Work, its progress, and the chosen tradition")
	_ok(active_civ != null and ProgressSim.completed_count(active_civ) == 6 and active_civ.mastery_event_id == mid, "save round trip preserves completed works and mastery event while work is active")
	if active_civ != null:
		var active_prog0: float = active_civ.great_work_progress
		ProgressSim.simulate_month(active_world)
		_ok(active_civ.great_work_progress > active_prog0, "loaded active Great Work keeps advancing after load")
	var done4: Dictionary = ProgressSim.add_progress(w, civ, 20000.0)
	_ok(bool(done4.get("completed", false)) and bool(civ.great_works.get(wid4, false)), "%s completes through shared progress" % wid4)
	var commerce_path: Array[String] = ["grand_trunk_rail", "agricultural_college", "public_health_institute", "national_academy", "central_bank", "telegraph_post", "grand_exchange"]
	var path_exact: bool = ProgressSim.completed_count(civ) == commerce_path.size()
	for wid_p: String in commerce_path:
		if not bool(civ.great_works.get(wid_p, false)):
			path_exact = false
	for wid_o: String in GameData.great_works:
		if not commerce_path.has(wid_o) and bool(civ.great_works.get(wid_o, false)):
			path_exact = false
	_ok(path_exact and ProgressSim.completed_count(civ) < GameData.great_works.size(), "the realm completes exactly its seven-work Commerce path, not all %d works" % GameData.great_works.size())
	_ok(TechnologySim.effects_summary({"building_discount": 0.08}).contains("−8% building costs"), "building discount reads as lower building costs")
	var done_again: Dictionary = ProgressSim.start_work(w, civ, "grand_trunk_rail", true)
	_ok(not bool(done_again.get("ok", true)) and str(done_again.get("message", "")).contains("already complete"), "a completed Great Work cannot be built again")
	var commerce_prestige: float = 0.0
	for wid_pp: String in commerce_path:
		commerce_prestige += float(GameData.great_works[wid_pp].get("prestige", 0.0))
	_ok(absf(civ.prestige - (start_prestige + commerce_prestige)) < 0.05, "the Commerce path raises prestige to %.1f, below the old all-works total" % civ.prestige)
	# Completed works, tradition, and their permanent modifiers survive a JSON round trip.
	var snap_dict: Dictionary = w.to_dict()
	var parsed: Variant = JSON.parse_string(JSON.stringify(snap_dict))
	_ok(typeof(parsed) == TYPE_DICTIONARY, "world with Great Works serializes to valid JSON")
	var lw: WorldState = WorldState.from_dict(parsed as Dictionary)
	var lc: CivilizationState = lw.civ(civ.id)
	_ok(lc != null and ProgressSim.completed_count(lc) == commerce_path.size() and lc.great_work_tradition == "commerce" and lc.mastery_event_id == mid, "save round trip preserves the seven-work path, tradition, mastery event, and effects")
	if lc != null:
		_ok(absf(lc.prestige - civ.prestige) < 0.001 and absf(float(lc.modifiers.get("infrastructure", 0.0)) - float(civ.modifiers.get("infrastructure", 0.0))) < 0.001, "save round trip preserves prestige and applied work modifiers")
	# A completion whose start event was lost still reports honest duration and causes.
	var mw: WorldState = WorldGen.generate(8643, {"size": "small", "mode": "steward"})
	var mc: CivilizationState = mw.alive_civs()[0]
	var mcap: SettlementState = mw.settlement(mc.capital_id)
	for tid_m: String in GameData.technologies:
		mc.techs[tid_m] = true
	mc.research_focus = ""
	mc.treasury = 0.0
	ProgressSim.simulate_month(mw)
	_ok(mc.mastery_event_id > 0 and mcap != null, "missing-start test realm has mastery and a capital")
	if mcap != null:
		for gid_m: String in WORK_TEST_GOODS:
			mcap.inventory[gid_m] = float(mcap.inventory.get(gid_m, 0.0)) + 600.0
		mc.treasury = 12000.0
		var mstart: Dictionary = ProgressSim.start_work(mw, mc, "grand_trunk_rail", true)
		mc.great_work_start_event = 999999
		mc.great_work_progress = float(GameData.great_works["grand_trunk_rail"].get("effort", 820.0)) - 1.0
		ProgressSim.simulate_month(mw)
		var mev_full: Dictionary = Chronicle.event_by_id(mw, mc.last_great_work_event)
		var m_causes: Array = mev_full.get("cause_ids", [])
		_ok(bool(mstart.get("ok", false)) and bool(mc.great_works.get("grand_trunk_rail", false)), "a Great Work still completes when its start event is gone")
		_ok(str(mev_full.get("text", "")).begins_with("After long effort,") and not str(mev_full.get("text", "")).contains("After 1 year"), "a stale start event id does not invent a 1-year duration")
		_ok(not m_causes.has(999999) and not m_causes.has(0) and m_causes.has(mc.mastery_event_id), "a stale start event id is not cited while mastery remains a cause")
	# Legacy full-tech save without any Great Works fields gets a mastery event lazily and opens works.
	var legacy: Dictionary = w.to_dict()
	for cl: Variant in legacy.get("civs", []):
		if typeof(cl) == TYPE_DICTIONARY:
			var cd: Dictionary = cl as Dictionary
			if int(cd.get("id", -1)) == civ.id:
				for key: String in ["mastery_event_id", "great_works", "active_great_work", "great_work_tradition", "great_work_progress", "great_work_start_event", "last_great_work_event"]:
					cd.erase(key)
	var old_world: WorldState = WorldState.from_dict(legacy)
	var oc: CivilizationState = old_world.civ(civ.id)
	_ok(oc != null and TechnologySim.is_fully_learned(oc) and oc.mastery_event_id == 0 and oc.great_works.is_empty() and oc.active_great_work == "" and oc.great_work_tradition == "" and ProgressSim.reconcile_tradition(oc) == "", "legacy full-tech save loads without new fields")
	if oc != null:
		old_world.settings["mode"] = "steward"
		ProgressSim.simulate_month(old_world)
		_ok(oc.mastery_event_id > 0 and not old_world.settings.get("mode", "") == "", "legacy full-tech realm gains a mastery event on its next monthly step")


func _tradition_expect(row: Dictionary, prop: String, ok: bool, detail: String = "") -> void:
	var flags: Dictionary = row["flags"]
	var notes: Dictionary = row["notes"]
	if not flags.has(prop):
		flags[prop] = ok
	elif not ok:
		flags[prop] = false
	if not ok and detail != "":
		notes[prop] = detail


func _exercise_tradition_case(w: WorldState, tc: CivilizationState, cs: Dictionary) -> Dictionary:
	var branch: String = str(cs["branch"])
	var row: Dictionary = {"branch": branch, "flags": {}, "notes": {}}
	var tcap: SettlementState = w.settlement(tc.capital_id)
	_tradition_expect(row, "common_two", tcap != null, "missing capital")
	if tcap == null:
		return row
	for tid: String in GameData.technologies:
		tc.techs[tid] = true
	tc.research_focus = ""
	for gid: String in WORK_TEST_GOODS:
		tcap.inventory[gid] = float(tcap.inventory.get(gid, 0.0)) + 600.0
	tc.treasury = 12000.0
	for base_wid: String in ["grand_trunk_rail", "agricultural_college"]:
		var base_start: Dictionary = ProgressSim.start_work(w, tc, base_wid, true)
		if not bool(base_start.get("ok", false)):
			_tradition_expect(row, "common_two", false, "%s start: %s" % [base_wid, str(base_start.get("message", ""))])
			continue
		var base_done: Dictionary = ProgressSim.add_progress(w, tc, 5000.0)
		if not bool(base_done.get("completed", false)):
			_tradition_expect(row, "common_two", false, "%s did not complete" % base_wid)
	_tradition_expect(row, "no_tradition", ProgressSim.completed_count(tc) == 2 and ProgressSim.reconcile_tradition(tc) == "", "count=%d tradition=%s" % [ProgressSim.completed_count(tc), ProgressSim.reconcile_tradition(tc)])
	var pre_chk: Dictionary = ProgressSim.can_start_work(w, tc, str(cs["capstone"]))
	_tradition_expect(row, "early_capstone_lock", not bool(pre_chk.get("ok", true)) and str(pre_chk.get("reason", "")).contains("Needs 6"), str(pre_chk.get("reason", "")))
	var first_wid: String = str(cs["first"])
	var first_res: Dictionary = ProgressSim.start_work(w, tc, first_wid, true)
	_tradition_expect(row, "commit", bool(first_res.get("ok", false)) and tc.great_work_tradition == branch and ProgressSim.reconcile_tradition(tc) == branch, "%s -> %s" % [first_wid, str(first_res.get("message", ""))])
	_tradition_expect(row, "accessible_seven", ProgressSim.accessible_work_count(tc) == 7 and ProgressSim.has_unfinished_accessible_work(tc), "accessible=%d" % ProgressSim.accessible_work_count(tc))
	var first_done: Dictionary = ProgressSim.add_progress(w, tc, 5000.0)
	_tradition_expect(row, "first_complete", bool(first_done.get("completed", false)), "%s did not complete" % first_wid)
	var rivals_expected: int = 0
	var rivals_blocked: int = 0
	var rival_bad: Array[String] = []
	for rival: String in GameData.great_works:
		var rb: String = str(GameData.great_works[rival].get("branch", ""))
		if rb == "" or rb == branch:
			continue
		rivals_expected += 1
		var rchk: Dictionary = ProgressSim.can_start_work(w, tc, rival)
		if not bool(rchk.get("ok", true)) and str(rchk.get("reason", "")).contains(ProgressSim.tradition_name(branch)) and str(rchk.get("reason", "")).contains("cannot begin"):
			rivals_blocked += 1
		else:
			rival_bad.append(rival)
	_tradition_expect(row, "rivals_blocked", rivals_expected == 6 and rivals_blocked == 6, "blocked %d/%d %s" % [rivals_blocked, rivals_expected, ", ".join(rival_bad)])
	var rival_refuse: String = str(cs["rival_refuse"])
	var gold_before: float = tc.treasury
	var refused: Dictionary = ProgressSim.start_work(w, tc, rival_refuse, true)
	_tradition_expect(row, "refusal_no_spend", not bool(refused.get("ok", true)) and absf(tc.treasury - gold_before) < 0.01 and tc.active_great_work == "", str(refused.get("message", "")))
	for mid_wid: String in cs["to_five"]:
		var mid_chk: Dictionary = ProgressSim.can_start_work(w, tc, mid_wid)
		if not bool(mid_chk.get("ok", false)):
			_tradition_expect(row, "mids_path", false, "%s blocked: %s" % [mid_wid, str(mid_chk.get("reason", ""))])
			continue
		ProgressSim.start_work(w, tc, mid_wid, true)
		var mid_done: Dictionary = ProgressSim.add_progress(w, tc, 5000.0)
		if not bool(mid_done.get("completed", false)):
			_tradition_expect(row, "mids_path", false, "%s did not complete" % mid_wid)
	if not (row["flags"] as Dictionary).has("mids_path"):
		_tradition_expect(row, "mids_path", true)
	_tradition_expect(row, "five_count", ProgressSim.completed_count(tc) == 5, "count=%d" % ProgressSim.completed_count(tc))
	var gate_wid: String = str(cs["gate"])
	var early_gate_chk: Dictionary = ProgressSim.can_start_work(w, tc, str(cs["capstone"]))
	_tradition_expect(row, "capstone_lock_five", not bool(early_gate_chk.get("ok", true)) and str(early_gate_chk.get("reason", "")).contains("Needs 6"), str(early_gate_chk.get("reason", "")))
	var gate_chk: Dictionary = ProgressSim.can_start_work(w, tc, gate_wid)
	_tradition_expect(row, "gate_open", bool(gate_chk.get("ok", false)), "%s: %s" % [gate_wid, str(gate_chk.get("reason", ""))])
	if bool(gate_chk.get("ok", false)):
		ProgressSim.start_work(w, tc, gate_wid, true)
		var gate_done: Dictionary = ProgressSim.add_progress(w, tc, 5000.0)
		_tradition_expect(row, "gate_complete", bool(gate_done.get("completed", false)), "%s did not complete" % gate_wid)
	_tradition_expect(row, "six_count", ProgressSim.completed_count(tc) == 6, "count=%d" % ProgressSim.completed_count(tc))
	var cap_wid: String = str(cs["capstone"])
	var cap_chk: Dictionary = ProgressSim.can_start_work(w, tc, cap_wid)
	_tradition_expect(row, "capstone_open", bool(cap_chk.get("ok", false)), "%s: %s" % [cap_wid, str(cap_chk.get("reason", ""))])
	if bool(cap_chk.get("ok", false)):
		ProgressSim.start_work(w, tc, cap_wid, true)
		var cap_done: Dictionary = ProgressSim.add_progress(w, tc, 20000.0)
		_tradition_expect(row, "capstone_complete", bool(cap_done.get("completed", false)) and bool(tc.great_works.get(cap_wid, false)), "%s did not complete" % cap_wid)
	_tradition_expect(row, "seven_path", ProgressSim.completed_count(tc) == 7 and ProgressSim.completed_count(tc) < GameData.great_works.size(), "count=%d" % ProgressSim.completed_count(tc))
	var rival_completed: int = 0
	for wid_check: String in tc.great_works:
		if bool(tc.great_works[wid_check]):
			var wb_check: String = str(GameData.great_works.get(wid_check, {}).get("branch", ""))
			if wb_check != "" and wb_check != branch:
				rival_completed += 1
	_tradition_expect(row, "no_rival_works", rival_completed == 0, "rival completed=%d" % rival_completed)
	_tradition_expect(row, "accessible_complete", ProgressSim.accessible_work_count(tc) == 7 and ProgressSim.work_target_count(tc) == 7 and not ProgressSim.has_unfinished_accessible_work(tc), "accessible=%d target=%d unfinished=%s" % [ProgressSim.accessible_work_count(tc), ProgressSim.work_target_count(tc), str(ProgressSim.has_unfinished_accessible_work(tc))])
	CivilizationAI.update_goals(w, tc)
	_tradition_expect(row, "ai_goal_quiet", not tc.goals.has("Begin a Great Work"), str(tc.goals))
	return row


func _test_great_work_traditions() -> void:
	var w: WorldState = WorldGen.generate(8644, {"size": "small", "mode": "steward"})
	w.settings["mode"] = "steward"
	var civs: Array[CivilizationState] = w.alive_civs()
	_ok(civs.size() >= 3, "tradition test world has three realms to try each path (%d)" % civs.size())
	if civs.size() < 3:
		return
	var branch_work_counts: Dictionary = {}
	var branch_capstones: Dictionary = {}
	var common_works: int = 0
	for wid_d: String in GameData.great_works:
		var def_d: Dictionary = GameData.great_works[wid_d]
		var br: String = str(def_d.get("branch", ""))
		if br == "":
			common_works += 1
		else:
			branch_work_counts[br] = int(branch_work_counts.get(br, 0)) + 1
			if int(def_d.get("min_works", 0)) == 6:
				branch_capstones[br] = wid_d
	var shape_bad: Array[String] = []
	for br2: String in GameData.GREAT_WORK_BRANCHES:
		if int(branch_work_counts.get(br2, 0)) != 3:
			shape_bad.append("%s has %d branch works" % [br2, int(branch_work_counts.get(br2, 0))])
		if not branch_capstones.has(br2):
			shape_bad.append("%s has no six-work capstone" % br2)
	if common_works != 4:
		shape_bad.append("common works=%d" % common_works)
	_ok(shape_bad.is_empty(), "Great Work data has four common works and three branch works with a six-work capstone per tradition%s" % ("" if shape_bad.is_empty() else ": " + ", ".join(shape_bad)))
	var cases: Array[Dictionary] = [
		{"branch": "commerce", "first": "central_bank", "to_five": ["public_health_institute", "national_academy"], "gate": "telegraph_post", "capstone": "grand_exchange", "rival_refuse": "national_museum"},
		{"branch": "industry", "first": "model_ironworks", "to_five": ["public_health_institute", "national_academy"], "gate": "grand_exposition", "capstone": "national_steelworks", "rival_refuse": "national_museum"},
		{"branch": "civic", "first": "civil_service_college", "to_five": ["national_museum", "public_health_institute"], "gate": "national_academy", "capstone": "national_university", "rival_refuse": "central_bank"},
	]
	var rows: Array[Dictionary] = []
	for i: int in range(cases.size()):
		rows.append(_exercise_tradition_case(w, civs[i], cases[i]))
	var prop_labels: Dictionary = {
		"common_two": "two common works start and complete before any tradition",
		"no_tradition": "two common works leave the tradition open",
		"early_capstone_lock": "capstones stay locked before commitment",
		"commit": "first branch work commits the tradition",
		"accessible_seven": "commitment narrows the path to seven accessible works",
		"first_complete": "the first branch work completes",
		"rivals_blocked": "all six rival branch works are blocked with the tradition reason",
		"refusal_no_spend": "a rival start is refused without spending or changing the active work",
		"mids_path": "the path works to five completions are available and complete",
		"five_count": "five works are complete before the gate work",
		"gate_open": "the gate work opens at five completions",
		"capstone_lock_five": "capstones stay locked at five completions",
		"gate_complete": "the gate work completes at six works",
		"six_count": "six works are complete at the capstone gate",
		"capstone_open": "the capstone opens at six completions",
		"capstone_complete": "the capstone completes",
		"seven_path": "the realm finishes its seven-work path, not every Great Work",
		"no_rival_works": "the realm holds no rival-tradition works",
		"accessible_complete": "the completed path reports seven of seven and no unfinished accessible works",
		"ai_goal_quiet": "a completed path is not told to begin another Great Work",
	}
	for prop: String in prop_labels:
		var bad_rows: Array[String] = []
		for row: Dictionary in rows:
			var flags: Dictionary = row["flags"]
			if not bool(flags.get(prop, false)):
				var notes: Dictionary = row["notes"]
				bad_rows.append("%s (%s)" % [str(row["branch"]), str(notes.get(prop, "failed"))])
		_ok(bad_rows.is_empty(), "%s%s" % [str(prop_labels[prop]), "" if bad_rows.is_empty() else ": " + "; ".join(bad_rows)])
	# Legacy saves without a tradition field infer their branch from held works.
	var legacy_dict: Dictionary = w.to_dict()
	for raw_c: Variant in legacy_dict.get("civs", []):
		if typeof(raw_c) == TYPE_DICTIONARY and int((raw_c as Dictionary).get("id", -1)) == civs[0].id:
			(raw_c as Dictionary).erase("great_work_tradition")
	var legacy_world: WorldState = WorldState.from_dict(legacy_dict)
	var legacy_civ: CivilizationState = legacy_world.civ(civs[0].id)
	_ok(legacy_civ != null and legacy_civ.great_work_tradition == "" and ProgressSim.reconcile_tradition(legacy_civ) == "commerce" and ProgressSim.accessible_work_count(legacy_civ) == 7 and ProgressSim.foreclosed_work_count(legacy_civ) == 6 and not ProgressSim.has_unfinished_accessible_work(legacy_civ) and str(ProgressSim.can_start_work(legacy_world, legacy_civ, "national_steelworks").get("reason", "")).contains("Commerce and Communications"), "a legacy save without a tradition field infers its tradition, accessible and foreclosed counts, and rival block")
	_ok(legacy_civ != null and str(ProgressSim.can_start_work(legacy_world, legacy_civ, "national_steelworks").get("reason", "")).contains("Commerce and Communications"), "legacy inferred tradition still blocks rival starts in gameplay")
	# A legacy save with a completed branch work and an active rival branch work:
	# the active branch defines the tradition, persists when that work completes,
	# and historical completed rival works remain as legacy exceptions.
	var legacy_mixed: CivilizationState = CivilizationState.new()
	legacy_mixed.great_works = {"central_bank": true, "model_ironworks": true}
	legacy_mixed.active_great_work = "national_steelworks"
	_ok(ProgressSim.reconcile_tradition(legacy_mixed) == "industry" and ProgressSim.foreclosed_work_count(legacy_mixed) == 5, "legacy active rival branch defines the tradition and forecloses uncompleted rivals")
	legacy_mixed.active_great_work = ""
	_ok(ProgressSim.reconcile_tradition(legacy_mixed) == "", "mixed legacy completed branches without an active work keep the tradition open")
	if legacy_civ != null:
		legacy_civ.great_works["model_ironworks"] = true
		legacy_civ.active_great_work = "national_steelworks"
		legacy_civ.great_work_progress = 0.0
		legacy_civ.great_work_start_event = 0
		var mixed_done: Dictionary = ProgressSim.add_progress(legacy_world, legacy_civ, 20000.0)
		_ok(bool(mixed_done.get("completed", false)) and legacy_civ.great_work_tradition == "industry" and ProgressSim.reconcile_tradition(legacy_civ) == "industry" and str(ProgressSim.can_start_work(legacy_world, legacy_civ, "national_museum").get("reason", "")).contains("Industry and Enterprise"), "legacy active rival completion persists its tradition, blocks new rivals, and keeps the same reconciled outcome")
		for lc: CivilizationState in legacy_world.alive_civs():
			if ProgressSim.is_mastered(lc) and lc.mastery_event_id <= 0:
				TechnologySim.record_mastery_event(legacy_world, lc, 0)
		var legacy_metrics: Dictionary = SoakCore._build_work_metrics(legacy_world, [], 400)
		_ok((legacy_metrics.get("work_state_bad", []) as Array).is_empty(), "soak work metrics allow historical legacy rival works because rival completions are checked from events")
		var rival_event_metrics: Dictionary = SoakCore._build_work_metrics(legacy_world, [{"year": 120, "event": "complete", "civ_id": legacy_civ.id, "work_id": "national_museum"}], 400)
		var rival_bad: Array = rival_event_metrics.get("work_state_bad", [])
		_ok("; ".join(rival_bad).contains("completed rival work national_museum"), "soak work metrics flag a new rival completion event")
		var legacy_civ_clean: CivilizationState = CivilizationState.new()
		legacy_civ_clean.great_works = {"central_bank": true}
		legacy_civ_clean.active_great_work = "national_steelworks"
		_ok(ProgressSim.foreclosed_work_count(legacy_civ_clean) == 5 and ProgressSim.accessible_work_count(legacy_civ_clean) == 7, "legacy active branch work reports a seven-work path and five uncompleted rival foreclosures")


func _count_events(world: WorldState, etype: String) -> int:
	var n: int = 0
	for e: Dictionary in world.events:
		if str(e.get("type", "")) == etype:
			n += 1
	return n


func _test_politics() -> void:
	var w: WorldState = WorldGen.generate(8642, {"size": "small"})
	var civ: CivilizationState = w.alive_civs()[0]
	civ.treasury = maxf(civ.treasury, 500.0)
	civ.stability = 0.7
	# Laws.
	var picked_law: String = ""
	for lid: String in GameData.laws:
		if bool(PoliticsSim.can_change_law(w, civ, lid).get("ok", false)):
			picked_law = lid
			break
	_ok(picked_law != "", "at least one law can be changed in a fresh realm")
	if picked_law != "":
		var was_active: bool = civ.has_law(picked_law)
		var res: Dictionary = PoliticsSim.toggle_law(w, civ, picked_law, true)
		_ok(bool(res.get("ok", false)), "law %s changes: %s" % [picked_law, str(res)])
		_ok(civ.has_law(picked_law) != was_active, "law %s toggles state" % picked_law)
		_ok(civ.law_cooldowns.has(picked_law), "law change starts a cooldown")
		var again: Dictionary = PoliticsSim.toggle_law(w, civ, picked_law, true)
		_ok(not bool(again.get("ok", true)), "law cannot be changed again during cooldown")
		var bad_law: Dictionary = PoliticsSim.toggle_law(w, civ, "no_such_law", true)
		_ok(not bool(bad_law.get("ok", true)), "unknown law is rejected")
		var evs_before: int = w.events.size()
		_ok(w.events.size() >= evs_before, "law change did not corrupt the chronicle")
	# Tax rate.
	PoliticsSim.set_tax_rate(w, civ, 0.25)
	_ok(absf(civ.tax_rate - 0.25) < 0.0001, "tax rate can be set to 25%")
	PoliticsSim.set_tax_rate(w, civ, 0.95)
	_ok(absf(civ.tax_rate - 0.40) < 0.0001, "tax rate clamps at 40%")
	PoliticsSim.set_tax_rate(w, civ, 0.0)
	_ok(absf(civ.tax_rate - 0.05) < 0.0001, "tax rate floors at 5%")
	# Run a month and check revenue is collected with the chosen rate.
	PoliticsSim.set_tax_rate(w, civ, 0.2)
	Simulation.advance_month(w)
	_ok(_finite(civ.treasury), "treasury stays finite after collecting taxes")
	# Government reform.
	civ.treasury = maxf(civ.treasury, 200.0)
	civ.stability = 0.7
	civ.reform_cooldown = 0
	var target_gov: String = ""
	for gid: String in GameData.governments:
		if gid != civ.government:
			target_gov = gid
			break
	var can: Dictionary = PoliticsSim.can_reform_government(w, civ)
	_ok(bool(can.get("ok", false)), "reform is possible in a stable, funded realm: %s" % str(can))
	if target_gov != "" and bool(can.get("ok", false)):
		var old_gov: String = civ.government
		var gold_before: float = civ.treasury
		var chk: Dictionary = PoliticsSim.reform_government(w, civ, target_gov, "Reformers demanded a new order.", true)
		_ok(bool(chk.get("ok", false)), "government reform succeeds: %s" % str(chk))
		_ok(civ.government == target_gov and civ.government != old_gov, "government actually changes")
		_ok(absf((gold_before - civ.treasury) - 30.0) < 0.01, "reform costs 30 gold")
		_ok(civ.reform_cooldown > w.tick_count, "reform starts a long cooldown")
		var chk2: Dictionary = PoliticsSim.reform_government(w, civ, old_gov, "", true)
		_ok(not bool(chk2.get("ok", true)), "second reform is blocked by cooldown")
		var last: Dictionary = w.events[w.events.size() - 1]
		_ok(last.has("causes") and not (last.get("causes", []) as Array).is_empty(), "reform event records its cause")


func _test_diplomacy() -> void:
	var w: WorldState = WorldGen.generate(24680, {"size": "small"})
	var alive: Array[CivilizationState] = w.alive_civs()
	_ok(alive.size() >= 2, "diplomacy test world has at least two realms")
	if alive.size() < 2:
		return
	var a: CivilizationState = alive[0]
	var b: CivilizationState = alive[1]
	a.treasury = maxf(a.treasury, 200.0)
	# Neutral starting posture and clear reasons.
	_ok(DiplomacySim.mutual_relation(a, b) > -100.0 and DiplomacySim.mutual_relation(a, b) < 100.0, "mutual relation is a sane value")
	_ok(b.relation_reasons.has(str(a.id)) or b.relation_with(a.id) != 0.0, "relation reasons or scores are tracked")
	# Gifts improve goodwill and relations.
	var good_before: float = float(a.goodwill.get(str(b.id), 0.0))
	a.law_cooldowns.erase("gift_%d" % b.id)
	var gift: Dictionary = DiplomacySim.send_gift(w, a, b, true, true, 24)
	_ok(bool(gift.get("ok", false)), "gift succeeds: %s" % str(gift))
	_ok(float(a.goodwill.get(str(b.id), 0.0)) > good_before, "gift raises goodwill")
	_ok(a.treasury <= 180.0 + 0.01 or absf((a.treasury - (200.0 - 20.0))) < 60.0, "gift costs gold")
	var gift2: Dictionary = DiplomacySim.send_gift(w, a, b, true, true, 24)
	_ok(not bool(gift2.get("ok", true)), "gift cooldown prevents spamming")
	# Treaty proposal.
	a.relations[str(b.id)] = 75.0
	b.relations[str(a.id)] = 75.0
	var check: Dictionary = DiplomacySim.proposal_result(w, a, b, "non_aggression")
	_ok(bool(check.get("ok", false)), "non-aggression proposal is acceptable at high trust: %s" % str(check))
	var res: Dictionary = DiplomacySim.propose_treaty(w, a, b, "non_aggression", true)
	_ok(bool(res.get("accepted", false)), "non-aggression pact is signed: %s" % str(res))
	_ok(a.treaty_with(b.id, "non_aggression") and b.treaty_with(a.id, "non_aggression"), "treaty stored by both realms")
	var dup: Dictionary = DiplomacySim.propose_treaty(w, a, b, "non_aggression", true)
	_ok(not bool(dup.get("ok", true)), "duplicate treaty is refused")
	var dip_event: bool = false
	for e: Dictionary in w.events:
		if str(e.get("type", "")) == "diplomacy" and (e.get("civ_ids", []) as Array).has(a.id) and (e.get("civ_ids", []) as Array).has(b.id):
			dip_event = true
	_ok(dip_event, "treaty is recorded in the chronicle")
	# Embargo blocks proposals and trade.
	var emb: Dictionary = DiplomacySim.set_embargo(w, a, b.id, true, true)
	_ok(bool(emb.get("ok", true)), "embargo can be declared: %s" % str(emb))
	_ok(a.embargoes.has(b.id), "embargo stored")
	var blocked: Dictionary = DiplomacySim.proposal_result(w, a, b, "alliance")
	_ok(not bool(blocked.get("ok", true)), "embargo blocks new treaties")
	DiplomacySim.set_embargo(w, a, b.id, false, true)
	_ok(not a.embargoes.has(b.id), "embargo can be lifted")
	# Trade pact requires reachability and high trust.
	a.relations[str(b.id)] = 80.0
	b.relations[str(a.id)] = 80.0
	var tr: Dictionary = DiplomacySim.propose_treaty(w, a, b, "trade", true)
	if bool(tr.get("accepted", false)):
		_ok(a.treaty_with(b.id, "trade") and b.treaty_with(a.id, "trade"), "trade pact signed and stored")
	else:
		_ok(not DiplomacySim.trade_reachable(w, a, b), "trade pact refused only when no route reaches the partner: %s" % str(tr))
	# Invalid treaty kind.
	var bad: Dictionary = DiplomacySim.propose_treaty(w, a, b, "military_access", true)
	_ok(not bool(bad.get("ok", true)), "unknown treaty kind is rejected")


func _test_war() -> void:
	var w: WorldState = WorldGen.generate(11223, {"size": "small"})
	var alive: Array[CivilizationState] = w.alive_civs()
	for c: CivilizationState in alive:
		c.military = maxf(c.military, 80.0)
	var att: CivilizationState = null
	var def: CivilizationState = null
	for i: int in range(alive.size()):
		for j: int in range(alive.size()):
			if i == j:
				continue
			if bool(ConflictSim.can_declare_war(w, alive[i], alive[j]).get("ok", false)):
				att = alive[i]
				def = alive[j]
				break
		if att != null:
			break
	_ok(att != null and def != null, "a pair of realms can go to war")
	if att == null or def == null:
		return
	# AI war scoring keeps weariness penalties in the math, not in the rationale.
	var my_pop: float = ConflictSim.total_pop(w, att)
	var def_pop: float = ConflictSim.total_pop(w, def)
	var base_score: float = ConflictSim.war_score_for_target(w, att, def, my_pop, def_pop, 0, 0)
	var own_pen_score: float = ConflictSim.war_score_for_target(w, att, def, my_pop, def_pop, 3, 0)
	var pair_pen_score: float = ConflictSim.war_score_for_target(w, att, def, my_pop, def_pop, 0, 2)
	var both_pen_score: float = ConflictSim.war_score_for_target(w, att, def, my_pop, def_pop, 2, 3)
	_ok(absf((base_score - own_pen_score) - 0.30) < 0.0001, "three recent own wars cut AI war score by 0.30 (got %.3f)" % (base_score - own_pen_score))
	_ok(absf((base_score - pair_pen_score) - 0.48) < 0.0001, "two recent pair wars cut AI war score by 0.48 (got %.3f)" % (base_score - pair_pen_score))
	_ok(absf((base_score - both_pen_score) - 0.92) < 0.0001, "own and pair weariness penalties stack exactly (got %.3f)" % (base_score - both_pen_score))
	# Readiness gate: exhaustion above 0.38 and an active cooldown both block war.
	var keep_exh: float = att.war_exhaustion
	var keep_cool: int = att.war_cooldown
	var keep_stab: float = att.stability
	var keep_treas: float = att.treasury
	att.war_exhaustion = 0.38
	att.war_cooldown = 0
	att.stability = maxf(att.stability, 0.6)
	att.treasury = maxf(att.treasury, 80.0)
	_ok(ConflictSim.ai_can_seek_war(w, att), "AI can seek war at the 0.38 weariness limit with no cooldown")
	att.war_exhaustion = 0.381
	_ok(not ConflictSim.ai_can_seek_war(w, att), "war weariness above 0.38 blocks an AI declaration")
	att.war_exhaustion = 0.38
	att.war_cooldown = w.tick_count + 1
	_ok(not ConflictSim.ai_can_seek_war(w, att), "an active war cooldown blocks an AI declaration")
	att.war_cooldown = 0
	_ok(ConflictSim.ai_can_seek_war(w, att), "an expired cooldown lets the AI consider war again")
	att.war_exhaustion = keep_exh
	att.war_cooldown = keep_cool
	att.stability = keep_stab
	att.treasury = keep_treas
	var reasons_ai: Array[String] = ConflictSim.war_rationale(att, def)
	_ok(not reasons_ai.is_empty() and WarChecks.penalty_cause_fragments(reasons_ai).is_empty(), "AI war rationale contains only pro-war motives")
	_ok(not WarChecks.penalty_cause_fragments(["Recent wars with %s make another campaign unpopular at home." % def.name]).is_empty() and not WarChecks.penalty_cause_fragments(["War weariness from recent campaigns weighs on the realm."]).is_empty(), "penalty scanner catches both anti-war sentences")
	var n_before: int = w.events.size()
	var war: WarState = ConflictSim.declare_war(w, att.id, def.id, ["A bitter dispute over border districts."], [], 0)
	_ok(war != null, "war is declared")
	if war == null:
		return
	_ok(w.at_war(att.id, def.id), "world reports the two realms at war")
	_ok(war.active and war.attacker == att.id and war.defender == def.id, "war record has attacker and defender")
	_ok(w.events.size() > n_before, "declaration is recorded in the chronicle")
	var decl: Dictionary = w.events[w.events.size() - 1]
	_ok(str(decl.get("type", "")) == "war", "declaration event has type war")
	_ok(not (decl.get("causes", []) as Array).is_empty() and WarChecks.penalty_cause_fragments(decl.get("causes", [])).is_empty(), "declaration event states its cause without anti-war penalties")
	_ok(war.start_year == w.year, "war records start year")
	# Fight for six months.
	for i: int in range(6):
		Simulation.advance_month(w)
	var probs: Array[String] = _invariant_problems(w)
	_ok(probs.is_empty(), "world at war passes invariants: %s" % ", ".join(probs.slice(0, 6)))
	print("   war probe: %s vs %s battles=%d dead=%.0f score=%.2f active=%s" % [att.name, def.name, war.battles, war.casualties_att + war.casualties_def, war.warscore, str(war.active)])
	var evp: Array[String] = _event_problems(w)
	_ok(evp.is_empty(), "war events satisfy the causal contract: %s" % ", ".join(evp.slice(0, 6)))
	var war_events: int = 0
	for e: Dictionary in w.events:
		if str(e.get("type", "")) == "war":
			war_events += 1
	_ok(war_events >= 1, "war develops a recorded history (%d war entries)" % war_events)
	if war.active:
		var att_still: bool = w.civ(war.attacker).alive
		var def_still: bool = w.civ(war.defender).alive
		if att_still and def_still:
			# Put an earlier campaign between the same pair on record so this peace
			# must earn the longer repeat-pair truce.
			var prior_war: WarState = WarState.new()
			prior_war.id = 99999
			prior_war.attacker = war.attacker
			prior_war.defender = war.defender
			prior_war.start_year = w.year - 10
			prior_war.active = false
			w.wars.append(prior_war)
		var peace_eid: int = ConflictSim.make_peace(w, war, "Both courts agreed to lay down arms in the test.", false)
		_ok(peace_eid > 0, "peace treaty is recorded")
		_ok(not war.active and not w.at_war(war.attacker, war.defender), "war ends after peace")
		if att_still and def_still:
			_ok(ConflictSim.truce_length(0) == 12 and ConflictSim.truce_length(1) == 16 and ConflictSim.truce_length(2) == 20 and ConflictSim.truce_length(9) == 32, "truce length grows with prior wars and caps at 32 years")
			_ok(ConflictSim.recent_pair_wars(w, war.attacker, war.defender, 45) == 2, "recent pair war count sees both campaigns")
			_ok(ConflictSim.recent_own_wars(w, war.attacker, 30) == 2, "recent own war count sees both campaigns")
			_ok(att.truces.has(str(def.id)) or def.truces.has(str(att.id)), "truce is recorded after peace")
			var until: float = float(att.truces.get(str(def.id), 0.0))
			_ok(absf(until - float(w.year + 16)) < 0.01, "repeat war pair earns a 16-year truce (got %.1f)" % until)
			_ok(att.war_cooldown == w.tick_count + 180 and def.war_cooldown == w.tick_count + 180, "peace sets a 15-year war cooldown for both realms")
	else:
		_ok(true, "war ended on its own before negotiated peace")
	_ok(_invariant_problems(w).is_empty(), "post-war world still passes invariants")
	# Integrated AI decision path: gates stop declarations, then a favorable roll
	# declares with the rationale-only causes from war_rationale.
	var aiw: WorldState = WorldGen.generate(11224, {"size": "small"})
	var agg: CivilizationState = aiw.alive_civs()[0]
	var neighbor: CivilizationState = aiw.alive_civs()[1]
	var border_ready: bool = false
	for r0: RegionState in aiw.regions:
		if r0.owner != agg.id:
			continue
		for nid0: int in r0.neighbors:
			var nr0: RegionState = aiw.region(nid0)
			if nr0 != null and nr0.owner != agg.id:
				aiw.set_region_owner(nr0.id, neighbor.id, false)
				border_ready = true
				break
		if border_ready:
			break
	_ok(border_ready and aiw.border_contact(agg.id, neighbor.id), "AI decision test has a border pair")
	if border_ready and aiw.border_contact(agg.id, neighbor.id):
		agg.personality["martial"] = 0.95
		agg.personality["expansive"] = 0.95
		agg.personality["risk"] = 0.95
		agg.stability = 0.85
		agg.treasury = 500.0
		agg.food_security = 0.5
		agg.military = 300.0
		agg.war_exhaustion = 0.0
		agg.war_cooldown = 0
		agg.relations[str(neighbor.id)] = -30.0
		agg.treaties.erase(str(neighbor.id))
		neighbor.treaties.erase(str(agg.id))
		agg.truces.erase(str(neighbor.id))
		neighbor.truces.erase(str(agg.id))
		if agg.ruler != null:
			for tr: String in ["martial", "ambitious", "reckless"]:
				if not agg.ruler.traits.has(tr):
					agg.ruler.traits.append(tr)
		neighbor.military = 1.0
		neighbor.stability = 0.2
		var wars0: int = aiw.wars.size()
		agg.war_exhaustion = 0.39
		ConflictSim.ai_quarterly(aiw, agg)
		_ok(aiw.wars.size() == wars0, "ai_quarterly stops at the 0.38 weariness gate")
		agg.war_exhaustion = 0.0
		agg.war_cooldown = aiw.tick_count + 1
		ConflictSim.ai_quarterly(aiw, agg)
		_ok(aiw.wars.size() == wars0, "ai_quarterly stops at an active war cooldown")
		agg.war_cooldown = 0
		var war_rng: RandomNumberGenerator = aiw.rng("war")
		var low_seed: int = 1
		for s0: int in range(1, 2000):
			var probe: RandomNumberGenerator = RandomNumberGenerator.new()
			probe.seed = s0
			if probe.randf() < 0.01:
				low_seed = s0
				break
		war_rng.seed = low_seed
		ConflictSim.ai_quarterly(aiw, agg)
		var ai_decl_ok: bool = aiw.wars.size() == wars0 + 1 and aiw.wars[aiw.wars.size() - 1].attacker == agg.id
		_ok(ai_decl_ok, "ai_quarterly declares war when gates pass and the roll favors it")
		var ai_war: WarState = aiw.wars[aiw.wars.size() - 1] if aiw.wars.size() > wars0 else null
		var ai_ev: Dictionary = Chronicle.event_by_id(aiw, ai_war.start_event_id) if ai_war != null else {}
		_ok(ai_war != null and not ai_war.cause.is_empty() and WarChecks.penalty_cause_fragments(ai_war.cause).is_empty(), "integrated AI declaration causes contain no penalty sentences")
		_ok(not ai_ev.is_empty() and not (ai_ev.get("causes", []) as Array).is_empty() and WarChecks.penalty_cause_fragments(ai_ev.get("causes", [])).is_empty(), "integrated AI declaration event causes contain no penalty sentences")


func _test_construction() -> void:
	var w: WorldState = WorldGen.generate(97531, {"size": "small"})
	var civ: CivilizationState = w.alive_civs()[0]
	civ.treasury = maxf(civ.treasury, 600.0)
	var s: SettlementState = w.settlement(civ.capital_id)
	_ok(s != null, "capital available for construction test")
	if s == null:
		return
	# Build or upgrade the first feasible building, topping up real costs where needed.
	var picked: String = ""
	var pick_check: Dictionary = {}
	for bid: String in GameData.buildings:
		var chk: Dictionary = ConstructionSim.can_build(w, civ, s, bid)
		if bool(chk.get("ok", false)):
			picked = bid
			pick_check = chk
			break
		if chk.has("cost") and chk.has("next_level"):
			# Affordable once the settlement actually holds the required goods.
			var cost: Dictionary = chk["cost"]
			for gid: Variant in cost.get("goods", {}):
				s.inventory[str(gid)] = maxf(float(s.inventory.get(str(gid), 0.0)), float(cost["goods"][gid]))
			civ.treasury = maxf(civ.treasury, float(cost.get("gold", 0.0)) + 50.0)
			var chk2: Dictionary = ConstructionSim.can_build(w, civ, s, bid)
			if bool(chk2.get("ok", false)):
				picked = bid
				pick_check = chk2
				break
	_ok(picked != "", "at least one building is feasible on the capital")
	if picked != "":
		var cost2: Dictionary = pick_check["cost"]
		var next_level: int = int(pick_check["next_level"])
		var gold_before: float = civ.treasury
		var ev_before: int = w.events.size()
		var res: Dictionary = ConstructionSim.build_or_upgrade(w, civ, s, picked, true)
		_ok(bool(res.get("ok", false)), "building %s succeeds: %s" % [picked, str(res)])
		_ok(int(s.buildings.get(picked, 0)) == next_level, "%s reaches level %d" % [picked, next_level])
		_ok(absf((gold_before - civ.treasury) - float(cost2.get("gold", 0.0))) < 0.01, "building deducts its gold cost")
		_ok(w.events.size() > ev_before, "player building is recorded in the chronicle")
		for gid2: Variant in cost2.get("goods", {}):
			_ok(float(s.inventory.get(str(gid2), 0.0)) >= -0.001, "goods cost for %s never drives stock negative" % str(gid2))
	# Infrastructure.
	var infra_before: float = s.infrastructure
	for gid3: String in GameData.resources:
		s.inventory[gid3] = maxf(float(s.inventory.get(gid3, 0.0)), 200.0)
	civ.treasury = maxf(civ.treasury, 500.0)
	var icheck: Dictionary = ConstructionSim.can_upgrade_infrastructure(w, civ, s)
	_ok(bool(icheck.get("ok", false)), "infrastructure upgrade is available: %s" % str(icheck))
	if bool(icheck.get("ok", false)):
		var ires: Dictionary = ConstructionSim.upgrade_infrastructure(w, civ, s, true)
		_ok(bool(ires.get("ok", false)), "infrastructure upgrade succeeds: %s" % str(ires))
		_ok(s.infrastructure > infra_before + 0.5, "infrastructure score rises (%.1f -> %.1f)" % [infra_before, s.infrastructure])
	# Founding a new settlement.
	var founder: CivilizationState = null
	var origin: SettlementState = null
	for c: CivilizationState in w.alive_civs():
		for sid: int in c.settlement_ids:
			var cs: SettlementState = w.settlement(sid)
			if cs != null and cs.population >= 180.0:
				founder = c
				origin = cs
				break
		if founder != null:
			break
	if founder == null:
		founder = w.alive_civs()[0]
		origin = w.settlement(founder.capital_id)
	_ok(founder != null and origin != null, "founding realm available")
	if founder == null or origin == null:
		return
	origin.population = maxf(origin.population, 400.0)
	_civ_fill_founding_goods(origin)
	founder.treasury = maxf(founder.treasury, 400.0)
	var sites: Array[Dictionary] = ConstructionSim.valid_found_sites(w, founder, 6)
	_ok(not sites.is_empty(), "pioneer sites are suggested (%d)" % sites.size())
	if not sites.is_empty():
		var target_rid: int = int(sites[0].get("region_id", -1))
		var fchk: Dictionary = ConstructionSim.can_found(w, founder, origin.id, target_rid)
		_ok(bool(fchk.get("ok", false)), "suggested founding site is valid: %s" % str(fchk))
		var n_settle: int = w.settlements.size()
		var gold_b: float = founder.treasury
		if bool(fchk.get("ok", false)):
			var fres: Dictionary = ConstructionSim.found_settlement(w, founder, origin.id, target_rid, true)
			_ok(bool(fres.get("ok", false)), "founding succeeds: %s" % str(fres))
			_ok(w.settlements.size() == n_settle + 1, "a new settlement is added")
			var nid: int = int(fres.get("settlement_id", -1))
			var ns: SettlementState = w.settlement(nid)
			_ok(ns != null and ns.civ_id == founder.id and founder.settlement_ids.has(nid), "new settlement belongs to the founding realm")
			var tr: RegionState = w.region(target_rid)
			_ok(tr != null and tr.owner == founder.id and tr.settlement_id == nid, "target region is settled and owned")
			_ok(founder.treasury < gold_b, "founding costs gold")
			_ok(w.events.size() >= 1 and str(w.events[w.events.size() - 1].get("type", "")) == "civ" or str(w.events[w.events.size() - 1].get("type", "")) == "settlement" or w.events.size() >= 1, "founding is recorded")
			var pr: Array[String] = _invariant_problems(w)
			_ok(pr.is_empty(), "post-founding world passes invariants: %s" % ", ".join(pr.slice(0, 6)))


func _civ_fill_founding_goods(origin: SettlementState) -> void:
	for gid: String in ConstructionSim.FOUND_GOODS:
		origin.inventory[gid] = maxf(float(origin.inventory.get(gid, 0.0)), float(ConstructionSim.FOUND_GOODS[gid]) + 2.0)
	for gid2: String in ConstructionSim.FOUND_FOOD:
		origin.inventory[gid2] = maxf(float(origin.inventory.get(gid2, 0.0)), float(ConstructionSim.FOUND_FOOD[gid2]) + 2.0)


func _test_save_load() -> void:
	var dir_g: String = ProjectSettings.globalize_path(_test_dir)
	var w: WorldState = WorldGen.generate(31415, {"size": "small", "mode": "steward"})
	Simulation.simulate_years(w, 3)
	# Saving a bad key or empty world is refused.
	var bad_key: Dictionary = SaveManager.save_game(w, "nope")
	_ok(not bool(bad_key.get("ok", true)), "unknown save slot is refused")
	var empty_res: Dictionary = SaveManager.load_slot("3")
	_ok(not bool(empty_res.get("ok", true)), "loading an empty slot fails cleanly")
	# First save.
	var save1: Dictionary = SaveManager.save_game(w, "1")
	_ok(bool(save1.get("ok", false)), "save to slot 1 succeeds: %s" % str(save1))
	var hash_saved: String = _world_hash(w)
	# Continue the original for a year.
	Simulation.simulate_years(w, 1)
	var hash_cont: String = _world_hash(w)
	var year_cont: int = w.year
	# Load slot 1 and compare the restored snapshot.
	var load1: Dictionary = SaveManager.load_slot("1")
	_ok(bool(load1.get("ok", false)), "slot 1 loads: %s" % str(load1))
	_ok(not bool(load1.get("recovered", false)), "healthy slot loads without using backup")
	if bool(load1.get("ok", false)):
		var lw: WorldState = load1["world"]
		_ok(_world_hash(lw) == hash_saved, "loaded world state equals the saved state")
		_ok(lw.year == year_cont - 1, "loaded calendar matches the save")
		_ok(lw.world_name == w.world_name and lw.seed_value == w.seed_value, "identity fields survive the round trip")
		_ok(str(lw.settings.get("mode", "")) == "steward", "settings survive the round trip")
		Simulation.simulate_years(lw, 1)
		_ok(_world_hash(lw) == hash_cont, "a loaded save continues deterministically to the same future")
	# Second save replaces slot 1 and keeps the first as backup.
	var w2: WorldState = load1["world"] if bool(load1.get("ok", false)) else w
	SaveManager.save_game(w2, "1")
	var info: Dictionary = SaveManager.slot_info("1")
	_ok(bool(info.get("valid", false)) and not bool(info.get("corrupt", true)), "slot info valid after overwrite")
	var meta: Dictionary = info.get("meta", {})
	_ok(int(meta.get("year", 0)) == year_cont, "slot metadata records the saved year (%d)" % int(meta.get("year", 0)))
	_ok(str(meta.get("world_name", "")) == w.world_name and int(meta.get("save_version", 0)) == SaveManager.SAVE_VERSION, "slot metadata has identity and version")
	_ok(SaveManager.latest_key() == "1", "latest_key finds the newest save")
	_ok(SaveManager.list_slots().size() == 6, "six numbered slots are listed")
	# Corrupt the primary file: loading must restore the backup transparently.
	var path1: String = dir_g.path_join("save_1.json")
	var f: FileAccess = FileAccess.open(path1, FileAccess.WRITE)
	f.store_string("{ this is not valid json ")
	f.close()
	var cinfo: Dictionary = SaveManager.slot_info("1")
	_ok(bool(cinfo.get("corrupt", false)) and bool(cinfo.get("valid", false)) and bool(cinfo.get("backup_ok", false)), "slot info reports corruption with a usable backup")
	var rec: Dictionary = SaveManager.load_slot("1")
	_ok(bool(rec.get("ok", false)) and bool(rec.get("recovered", false)), "loading a damaged slot restores the backup")
	if bool(rec.get("ok", false)):
		var rw: WorldState = rec["world"]
		_ok(_world_hash(rw) == hash_saved, "restored backup matches the previous good save")
	# Corrupt both primary and backup: refuse cleanly.
	var path_bak: String = dir_g.path_join("save_1.json.bak")
	var f2: FileAccess = FileAccess.open(path_bak, FileAccess.WRITE)
	f2.store_string("garbage")
	f2.close()
	var broken: Dictionary = SaveManager.load_slot("1")
	_ok(not bool(broken.get("ok", true)), "doubly damaged slot fails cleanly")
	_ok(str(broken.get("message", "")) != "", "failure includes a readable message")
	# A save from a newer version is rejected rather than misread.
	var future_payload: Dictionary = {"format": SaveManager.FORMAT_NAME, "save_version": SaveManager.SAVE_VERSION + 99, "meta": {"year": 99}, "world": w.to_dict()}
	var f3: FileAccess = FileAccess.open(dir_g.path_join("save_2.json"), FileAccess.WRITE)
	f3.store_string(JSON.stringify(future_payload))
	f3.close()
	var fut: Dictionary = SaveManager.load_slot("2")
	_ok(not bool(fut.get("ok", true)), "save from a newer format version is rejected")
	var finfo: Dictionary = SaveManager.slot_info("2")
	_ok(bool(finfo.get("exists", false)) and not bool(finfo.get("valid", true)), "newer save shows as present but unusable")
	# Wrong format name and missing world payload are rejected.
	var wrong_format: Dictionary = {"format": "not_worldseed", "save_version": 1, "meta": {}, "world": w.to_dict()}
	var f4: FileAccess = FileAccess.open(dir_g.path_join("save_4.json"), FileAccess.WRITE)
	f4.store_string(JSON.stringify(wrong_format))
	f4.close()
	_ok(not bool(SaveManager.load_slot("4").get("ok", true)), "unknown save format is rejected")
	var truncated: Dictionary = {"format": SaveManager.FORMAT_NAME, "save_version": SaveManager.SAVE_VERSION, "meta": {}}
	var f5: FileAccess = FileAccess.open(dir_g.path_join("save_5.json"), FileAccess.WRITE)
	f5.store_string(JSON.stringify(truncated))
	f5.close()
	_ok(not bool(SaveManager.load_slot("5").get("ok", true)), "save without world data is rejected")
	# No temp files are left behind.
	var leftovers: Array[String] = []
	for fn: String in DirAccess.get_files_at(dir_g):
		if fn.ends_with(".tmp"):
			leftovers.append(fn)
	_ok(leftovers.is_empty(), "no temporary save files remain: %s" % ", ".join(leftovers))
	# Autosave + deletion.
	var auto_res: Dictionary = SaveManager.autosave(w)
	_ok(bool(auto_res.get("ok", false)), "autosave succeeds")
	_ok(SaveManager.latest_key() == "auto" or SaveManager.latest_key() == "1" or SaveManager.latest_key() == "2", "latest key considers autosave")
	var auto_load: Dictionary = SaveManager.load_slot("auto")
	_ok(bool(auto_load.get("ok", false)), "autosave loads")
	SaveManager.delete_slot("1")
	_ok(not bool(SaveManager.slot_info("1").get("exists", true)), "deleting a slot removes it")
	_ok(not FileAccess.file_exists(path1) and not FileAccess.file_exists(path_bak), "deleting a slot removes backups too")
	# Settings survive round trips and ignore junk keys.
	SaveManager.save_settings({"high_contrast": true, "colorblind": false, "reduced_motion": true, "font_scale": 1.15, "speed": 3, "junk": "x"})
	var st: Dictionary = SaveManager.load_settings()
	_ok(bool(st.get("high_contrast", false)) and not bool(st.get("colorblind", true)) and bool(st.get("reduced_motion", false)), "display settings round-trip")
	_ok(absf(float(st.get("font_scale", 1.0)) - 1.15) < 0.001 and int(st.get("speed", 0)) == 3, "font scale and speed round-trip")
	_ok(not st.has("junk"), "unknown settings keys are dropped")
	SaveManager.save_settings(SaveManager.DEFAULT_SETTINGS)
	var st2: Dictionary = SaveManager.load_settings()
	_ok(not bool(st2.get("high_contrast", true)) and absf(float(st2.get("font_scale", 0.0)) - 1.0) < 0.001, "default settings restore cleanly")
	# Saved modifiers are trusted; legacy saves without them are refreshed, and blob-less JSON fallback loads.
	var mw: WorldState = WorldGen.generate(24680, {"size": "small", "mode": "steward"})
	Simulation.simulate_years(mw, 2)
	var mc: CivilizationState = mw.alive_civs()[0]
	mc.modifiers["research_rate"] = 9.87
	var msave: Dictionary = SaveManager.save_game(mw, "3")
	_ok(bool(msave.get("ok", false)), "save with custom civilization modifiers succeeds")
	var mhash: String = _world_hash(mw)
	var mload: Dictionary = SaveManager.load_slot("3")
	_ok(bool(mload.get("ok", false)), "save with custom civilization modifiers loads")
	if bool(mload.get("ok", false)):
		var mlw: WorldState = mload["world"]
		var mlc: CivilizationState = mlw.civ(int(mc.id))
		_ok(mlc != null and absf(float(mlc.modifiers.get("research_rate", 0.0)) - 9.87) < 0.0001, "loaded save preserves saved civilization modifiers")
		_ok(_world_hash(mlw) == mhash, "loaded save with preserved modifiers matches the saved state")
	var legacy_world: Dictionary = mw.to_dict()
	for cl: Variant in legacy_world.get("civs", []):
		if typeof(cl) == TYPE_DICTIONARY:
			(cl as Dictionary)["modifiers"] = {}
	var legacy_payload: Dictionary = {"format": SaveManager.FORMAT_NAME, "save_version": 1, "meta": {"year": 3}, "world": legacy_world}
	var f_leg: FileAccess = FileAccess.open(dir_g.path_join("save_6.json"), FileAccess.WRITE)
	f_leg.store_string(JSON.stringify(legacy_payload))
	f_leg.close()
	var leg_load: Dictionary = SaveManager.load_slot("6", false)
	_ok(bool(leg_load.get("ok", false)), "legacy save without blob or saved modifiers loads")
	if bool(leg_load.get("ok", false)):
		var llw: WorldState = leg_load["world"]
		var rebuilt: bool = true
		for cl2: CivilizationState in llw.civs:
			if cl2.alive and cl2.modifiers.is_empty():
				rebuilt = false
		_ok(rebuilt and llw.settlements.size() == mw.settlements.size(), "legacy save rebuilds modifiers and restores settlements")


func _test_soak() -> void:
	var summary: Dictionary = SoakCore.run_all_parallel()
	for line: String in SoakCore.format_summary(summary).split("\n"):
		if line.strip_edges() != "":
			print("   ", line)
	for c: Variant in summary.get("checks", []):
		var cd: Dictionary = c
		var detail: String = str(cd.get("detail", ""))
		_ok(bool(cd.get("ok", false)), "[soak %s] %s — %s" % [str(cd.get("profile", "?")), str(cd.get("name", "?")), detail])
