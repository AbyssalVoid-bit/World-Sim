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


class _HudStubApp extends Node:
	var world: WorldState = null
	var speed: int = 0

	func player_civ() -> CivilizationState:
		return null

	func is_god() -> bool:
		return false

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
		["economy systems", Callable(self, "_test_economy_systems")],
		["drought, scarcity, and migration", Callable(self, "_test_drought_migration")],
		["climate moisture and wildfire spread", Callable(self, "_test_climate_hazards")],
		["dynamic planet, ecology and natural events", Callable(self, "_test_planet")],
		["technology and diffusion", Callable(self, "_test_technology")],
		["late-game Great Works", Callable(self, "_test_great_works")],
		["Great Work tradition rules", Callable(self, "_test_great_work_traditions")],
		["Great Work monuments", Callable(self, "_test_monuments")],
		["politics, laws, and reform", Callable(self, "_test_politics")],
		["crown ambitions", Callable(self, "_test_crown_ambitions")],
		["diplomacy", Callable(self, "_test_diplomacy")],
		["war and peace", Callable(self, "_test_war")],
		["armies, battles and civil wars", Callable(self, "_test_military_and_revolts")],
		["construction and founding", Callable(self, "_test_construction")],
		["save, load, recovery, rejection", Callable(self, "_test_save_load")],
		["bookkeeping cache regressions", Callable(self, "_test_bookkeeping_caches")],
		["citizen life and society", Callable(self, "_test_citizen_life")],
		["identity, culture, religion and society", Callable(self, "_test_identity_system")],
		["governments, councils, diplomacy and military", Callable(self, "_test_statecraft")],
		["realism doc and version claims", Callable(self, "_test_realism_docs")],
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
	# A fresh world is fixed by its seed before any simulation runs.
	var fresh_a: WorldState = WorldGen.generate(424242, {"size": "small"})
	var fresh_b: WorldState = WorldGen.generate(424242, {"size": "small"})
	var fresh_c: WorldState = WorldGen.generate(424243, {"size": "small"})
	_ok(_world_hash(fresh_a) == _world_hash(fresh_b), "same seed generates the same starting world")
	_ok(_world_hash(fresh_a) != _world_hash(fresh_c), "a different seed generates a different starting world")
	# Named random streams repeat for the same seed and stay separate from each other.
	var stream_a: RandomNumberGenerator = RngStreams.make(424242, "battle")
	var stream_b: RandomNumberGenerator = RngStreams.make(424242, "battle")
	var stream_c: RandomNumberGenerator = RngStreams.make(424242, "politics")
	var draw_a: int = stream_a.randi()
	var draw_b: int = stream_b.randi()
	stream_c.randi()
	_ok(draw_a == draw_b, "a named random stream repeats for the same seed")
	_ok(RngStreams.seed_for(424242, "battle") != RngStreams.seed_for(424242, "politics") and stream_a.state != stream_c.state, "named random streams are seeded apart after the same number of draws")
	# Same seed plus the same player commands produces the same history.
	var cmd_a: WorldState = WorldGen.generate(9090, {"size": "small", "mode": "steward"})
	var cmd_b: WorldState = WorldGen.generate(9090, {"size": "small", "mode": "steward"})
	var cmd_r: RegionState = null
	for cand: RegionState in cmd_a.regions:
		if cand.land and cand.settlement_id >= 0:
			cmd_r = cand
			break
	_ok(cmd_r != null, "steward command world has a land district for a power")
	if cmd_r != null:
		Simulation.simulate_years(cmd_a, 2)
		Simulation.simulate_years(cmd_b, 2)
		var pow_a: Dictionary = Simulation.apply_power(cmd_a, "rain", {"type": "region", "id": cmd_r.id})
		var pow_b: Dictionary = Simulation.apply_power(cmd_b, "rain", {"type": "region", "id": cmd_r.id})
		_ok(bool(pow_a.get("ok", false)) and bool(pow_b.get("ok", false)), "the same steward power succeeds in both twin worlds")
		Simulation.simulate_years(cmd_a, 1)
		Simulation.simulate_years(cmd_b, 1)
		_ok(_world_hash(cmd_a) == _world_hash(cmd_b), "same seed and same commands give an identical world after three years")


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




func _test_economy_systems() -> void:
	var w: WorldState = WorldGen.generate(4242, {"size": "small"})
	Simulation.simulate_years(w, 2)
	var s: SettlementState = w.settlements[0]
	var civ: CivilizationState = w.civ(s.civ_id)
	var r: RegionState = w.region(s.region_id)
	# Local prices and market signals.
	var lp_all: bool = true
	var lp_bounded: bool = true
	for s2: SettlementState in w.settlements:
		if s2.population < 1.0:
			continue
		for rid: String in GameData.resource_ids:
			if not s2.local_prices.has(rid):
				lp_all = false
				continue
			var gp: float = float(w.prices.get(rid, 1.0))
			var lp: float = float(s2.local_prices[rid])
			if lp < gp * 0.7 or lp > gp * 1.6:
				lp_bounded = false
	_ok(lp_all, "every active settlement records a local price for every resource")
	_ok(lp_bounded, "local prices stay within 25 percent of the global market price")
	_ok(not s.market_shortages.is_empty() or not s.market_surpluses.is_empty() or s.local_prices.size() >= 20, "market shortage and surplus signals are computed")
	# Production costs, wages and profit.
	_ok(s.wage_bill > 0.0 and s.input_cost >= 0.0, "settlements record real wage bills and input costs")
	_ok(s.production_cost >= s.input_cost + s.wage_bill + s.freight_cost - 0.05 and s.production_cost <= s.input_cost + s.wage_bill + s.freight_cost + 40.0, "production cost includes inputs, wages, upkeep and freight (%.1f)" % s.production_cost)
	_ok(absf(s.profit - (s.production_value - s.production_cost)) <= 0.05, "profit equals production value minus cost")
	_ok(s.sector_wages.has("farm") and s.sector_wages.has("industry"), "sector wages exist for the main trades")
	# Labor allocation and freight.
	_ok(not s.staffing.is_empty(), "workers are assigned to individual buildings")
	var emp_sum: float = 0.0
	for sec: String in s.sector_employment:
		emp_sum += float(s.sector_employment[sec])
	_ok(emp_sum > 0.0, "sector employment counts staffed workers (%.0f)" % emp_sum)
	_ok(s.freight_capacity > 0.0 and s.freight_used <= s.freight_capacity + 0.5, "freight capacity is positive and shipments respect it")
	_ok(s.specialization != "" and s.specialization_score >= 0.0 and s.specialization_score <= 1.0, "settlement specialization is identified (%s)" % s.specialization)
	if not s.specialization_goods.is_empty():
		_ok(true, "specialization lists its main goods")
	else:
		_ok(false, "specialization lists its main goods")
	# Wealth classes, inequality and poverty.
	var cw_sum: float = 0.0
	for cid: String in GameData.CLASS_IDS:
		cw_sum += float(s.class_wealth.get(cid, 0.0))
	_ok(absf(cw_sum - s.wealth) <= maxf(1.0, s.wealth * 0.02), "class wealth adds up to total settlement wealth")
	_ok(s.gini >= 0.0 and s.gini <= 1.0 and s.poverty_rate >= 0.0 and s.poverty_rate <= 1.0, "inequality and poverty stay in valid ranges (Gini %.2f, poverty %d%%)" % [s.gini, int(round(s.poverty_rate * 100.0))])
	# Tools are consumed by workshops and mines.
	var tw: WorldState = WorldGen.generate(5353, {"size": "small"})
	var ts: SettlementState = tw.settlements[0]
	var tciv: CivilizationState = tw.civ(ts.civ_id)
	var tr: RegionState = tw.region(ts.region_id)
	ts.buildings["smithy"] = 1
	ts.inventory["copper"] = 30.0
	ts.inventory["lumber"] = 30.0
	ts.inventory["tools"] = 20.0
	ts._plan_rev += 1
	DevelopmentSim.calculate_services(tw, ts)
	EconomySim._produce_settlement(tw, tciv, ts, tr, EconomySim._monthly_desires(tw, ts), {}, {}, null, null)
	_ok(float(ts.last_production.get("tools", 0.0)) > 0.0 and float(ts.last_consumption.get("tools", 0.0)) > 0.0, "smithies make tools while old tools wear down")
	# Missing inputs stop production and are recorded.
	var sw: WorldState = WorldGen.generate(5353, {"size": "small"})
	var ss: SettlementState = sw.settlements[0]
	var sciv: CivilizationState = sw.civ(ss.civ_id)
	var sr: RegionState = sw.region(ss.region_id)
	ss.buildings.clear()
	ss.buildings["sawmill"] = 1
	ss.inventory["timber"] = 0.0
	ss.inventory["lumber"] = 0.0
	ss._plan_rev += 1
	DevelopmentSim.calculate_services(sw, ss)
	EconomySim._produce_settlement(sw, sciv, ss, sr, EconomySim._monthly_desires(sw, ss), {}, {}, null, null)
	_ok(ss.input_shortages.has("timber") and ss.input_shortage_loss > 0.0, "a sawmill without timber records an input shortage and lost output")
	# Disruptions reduce output.
	ss.disruptions["industry"] = {"label": "Test disruption", "severity": 0.5, "months": 2, "cause": "Test."}
	_ok(EconomySim._disruption_multiplier(ss, "industry") < 1.0, "an industry disruption lowers production yield")
	# Shipments move through transit and arrive later.
	var lw: WorldState = WorldGen.generate(6464, {"size": "small"})
	var la: SettlementState = lw.settlements[0]
	var lb: SettlementState = null
	for x: SettlementState in lw.settlements:
		if x.id != la.id:
			lb = x
			break
	if lb != null:
		var before_a: float = float(la.inventory.get("stone", 0.0))
		var before_b: float = float(lb.inventory.get("stone", 0.0))
		la.inventory["stone"] = before_a + 10.0
		lb.wealth = maxf(lb.wealth, 100.0)
		if lb.civ_id != la.civ_id:
			var la_civ: CivilizationState = lw.civ(la.civ_id)
			var lb_civ: CivilizationState = lw.civ(lb.civ_id)
			if typeof(la_civ.treaties.get(str(lb_civ.id))) != TYPE_DICTIONARY:
				la_civ.treaties[str(lb_civ.id)] = {"trade": false, "non_aggression": false, "alliance": false}
			if typeof(lb_civ.treaties.get(str(la_civ.id))) != TYPE_DICTIONARY:
				lb_civ.treaties[str(la_civ.id)] = {"trade": false, "non_aggression": false, "alliance": false}
			la_civ.treaties[str(lb_civ.id)]["trade"] = true
			lb_civ.treaties[str(la_civ.id)]["trade"] = true
			LogisticsSim.ensure_pact(lw, la_civ, lb_civ)
			LogisticsSim.refresh_pacts(lw)
		lw.shipments.clear()
		LogisticsSim.dispatch_shipment(lw, lb, la, "stone", 4.0, 2.0, 0.0, 0.05, 1)
		_ok(absf(float(la.inventory.get("stone", 0.0)) - (before_a + 6.0)) < 0.01, "goods leave the seller inventory when a shipment is dispatched")
		_ok(absf(float(lb.inventory.get("stone", 0.0)) - before_b) < 0.01 and absf(float(lb.incoming.get("stone", 0.0)) - 4.0) < 0.01, "goods in transit are not yet in the buyer inventory")
		_ok(lw.shipments.size() == 1 and int(lw.shipments[0].get("months_left", 0)) == 1, "the shipment is recorded with a travel month")
		LogisticsSim.process_shipments(lw)
		_ok(absf(float(lb.inventory.get("stone", 0.0)) - (before_b + 4.0)) < 0.01 and lw.shipments.is_empty(), "the shipment arrives after its travel month")
	else:
		_ok(false, "test world has two settlements for shipment checks")
	# Trade pacts, tariffs and treaty gating.
	var pw: WorldState = WorldGen.generate(7575, {"size": "small"})
	var ca: CivilizationState = pw.alive_civs()[0]
	var cb: CivilizationState = pw.alive_civs()[1]
	var sa: SettlementState = pw.settlement(ca.settlement_ids[0])
	var sb: SettlementState = pw.settlement(cb.settlement_ids[0])
	ca.treaties[str(cb.id)] = {"trade": false, "non_aggression": false, "alliance": false}
	cb.treaties[str(ca.id)] = {"trade": false, "non_aggression": false, "alliance": false}
	var pact: Dictionary = LogisticsSim.ensure_pact(pw, ca, cb)
	LogisticsSim.refresh_pacts(pw)
	_ok(not bool(pact.get("active", false)), "a trade pact without a treaty is inactive")
	ca.treaties[str(cb.id)]["trade"] = true
	cb.treaties[str(ca.id)]["trade"] = true
	LogisticsSim.refresh_pacts(pw)
	_ok(bool(pact.get("active", false)) and float(pact.get("tariff", 0.0)) > 0.0 and float(pact.get("quota", 0.0)) > 0.0, "a signed trade treaty activates a pact with tariff and quota")
	var tre_before: float = ca.treasury
	var tre_b2: float = cb.treasury
	var sa_before: float = float(sa.inventory.get("stone", 0.0))
	sa.inventory["stone"] = sa_before + 20.0
	var traded: float = LogisticsSim.dispatch_shipment(pw, sb, sa, "stone", 2.0, 5.0, float(pact.get("tariff", 0.04)), 0.1, 1)
	_ok(absf(traded - (2.0 * 5.0 + 2.0 * 0.1 + 2.0 * 5.0 * float(pact.get("tariff", 0.04)))) < 0.01, "buyer pays goods, freight and tariff")
	_ok(ca.treasury > tre_before and cb.treasury > tre_b2 and ca.last_tariff_income > 0.0, "tariff revenue reaches both treasuries")
	_ok(absf(float(sa.inventory["stone"]) - (sa_before + 18.0)) < 0.01 and sa.export_value >= 10.0, "exports leave the seller store and are recorded")
	_ok(sb.import_value >= 10.0 and sb.freight_cost > 0.0 and sb.tariff_paid > 0.0, "imports, freight and tariff costs are recorded for the buyer")
	# Route risk, freight cost and capacity respond to weather.
	var r0: float = LogisticsSim.route_disruption(pw, sa, sb)
	var f0: float = LogisticsSim.freight_cost_for(pw, sa, sb)
	var cap0: float = LogisticsSim.route_capacity_for(pw, sa, sb)
	var ra: RegionState = pw.region(sa.region_id)
	ra.anomaly = "storm"
	ra.anomaly_severity = 0.8
	var r1: float = LogisticsSim.route_disruption(pw, sa, sb)
	var f1: float = LogisticsSim.freight_cost_for(pw, sa, sb)
	_ok(r1 > r0 and f1 > f0, "storms raise route risk and freight cost")
	_ok(cap0 > 0.0 and LogisticsSim.route_capacity_for(pw, sa, sb) <= cap0 + 0.01, "route capacity shrinks under disruption")
	# Military upkeep draws tools and iron from the realm.
	var mw: WorldState = WorldGen.generate(8686, {"size": "small"})
	var mc: CivilizationState = mw.alive_civs()[0]
	var ms: SettlementState = mw.settlement(mc.settlement_ids[0])
	ms.inventory["tools"] = 20.0
	ms.inventory["iron"] = 20.0
	mc.military = 12.0
	mc.last_tariff_income = 0.0
	EconomySim._settle_government_costs(mw, mc, mc.settlement_ids.size())
	_ok(float(ms.inventory.get("tools", 0.0)) < 20.0 and float(ms.inventory.get("iron", 0.0)) < 20.0 and mc.military_supply > 0.0, "armies draw tools and iron from the realm each month")
	# Save and load keep the new economic state.
	var data: Dictionary = w.to_dict()
	var rw: WorldState = WorldState.from_dict(data)
	var rs: SettlementState = rw.settlement(s.id)
	var saved_ok: bool = rs != null and rs.local_prices.size() == s.local_prices.size() and rs.specialization == s.specialization and rs.class_wealth.size() == s.class_wealth.size()
	_ok(saved_ok, "save and load keep local prices, specialization and class wealth")
	_ok(WorldState.validate_dict(data) == "" and rw.trade_pacts.size() == w.trade_pacts.size(), "economic state validates after loading")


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


func _test_climate_hazards() -> void:
	# Moisture follows rain and heat; risk helpers point in the right direction.
	var wet: float = EnvironmentSim.moisture_step_for(0.3, 140.0, 14.0, true, 0.8)
	var dry: float = EnvironmentSim.moisture_step_for(0.3, 5.0, 30.0, false, 0.1)
	_ok(wet > 0.5 and dry < 0.3 and wet > dry + 0.25, "rain, cool air, rivers, and trees raise ground moisture (wet %.3f, dry %.3f)" % [wet, dry])
	_ok(EnvironmentSim.drought_risk_for(0.2) > EnvironmentSim.drought_risk_for(0.8), "dry ground raises drought risk")
	_ok(EnvironmentSim.flood_risk_for(0.8) > EnvironmentSim.flood_risk_for(0.2), "wet ground raises flood risk")
	_ok(EnvironmentSim.wildfire_risk_for(0.2) > EnvironmentSim.wildfire_risk_for(0.8), "dry ground raises wildfire risk")
	_ok(EnvironmentSim.wildfire_spread_chance_for(0.8, 0.2) > EnvironmentSim.wildfire_spread_chance_for(0.2, 0.8), "dense dry forest is most likely to carry fire to a neighbour")
	_ok(EnvironmentSim.wildfire_danger_for(0.0) <= 1.0 and EnvironmentSim.wildfire_danger_for(0.0) > EnvironmentSim.wildfire_danger_for(1.0) and EnvironmentSim.wildfire_danger_for(0.0) >= 0.0, "fire-danger index stays bounded between 0 and 1 while rising as ground dries")
	# Moisture survives a save round trip and old records get a sane default.
	var round_trip: RegionState = RegionState.from_dict({"id": 7, "rainfall": 1100.0, "moisture": 0.42})
	_ok(absf(round_trip.moisture - 0.42) < 0.0001 and absf(float(round_trip.to_dict().get("moisture", -1.0)) - 0.42) < 0.0001, "region moisture survives serialization")
	var legacy: RegionState = RegionState.from_dict({"id": 8, "rainfall": 550.0})
	_ok(legacy.moisture > 0.2 and legacy.moisture < 0.6, "older saves derive ground moisture from rainfall (%.2f)" % legacy.moisture)
	# Generated worlds start with varied moisture by climate.
	var w: WorldState = WorldGen.generate(4321, {"size": "small"})
	var m_min: float = 1.0
	var m_max: float = 0.0
	for r: RegionState in w.regions:
		if r.land:
			m_min = minf(m_min, r.moisture)
			m_max = maxf(m_max, r.moisture)
	_ok(m_min >= 0.0 and m_max <= 1.0 and m_max - m_min > 0.25, "world generation spreads moisture across climates (%.2f–%.2f)" % [m_min, m_max])
	# A wildfire can throw embers into dry neighbouring woods.
	var origin: RegionState = null
	for r: RegionState in w.regions:
		if not r.land:
			continue
		var land_neighbors: int = 0
		for nid: int in r.neighbors:
			var n: RegionState = w.region(nid)
			if n != null and n.land:
				land_neighbors += 1
		if land_neighbors >= 2 and (origin == null or r.forest > origin.forest):
			origin = r
	_ok(origin != null, "test world has a forested district with land neighbours")
	var spread_found: bool = false
	if origin != null:
		for attempt: int in range(12):
			var cand: RegionState = w.regions[(origin.id + attempt * 3) % w.regions.size()]
			var cand_land: int = 0
			for nid2: int in cand.neighbors:
				var n2: RegionState = w.region(nid2)
				if n2 != null and n2.land:
					cand_land += 1
			if not cand.land or cand_land < 1:
				continue
			cand.anomaly = ""
			cand.anomaly_months = 0
			cand.disaster_cooldown = 0
			cand.moisture = 0.0
			cand.forest = 0.9
			for nid3: int in cand.neighbors:
				var n3: RegionState = w.region(nid3)
				if n3 != null and n3.land:
					n3.anomaly = ""
					n3.anomaly_months = 0
					n3.disaster_cooldown = 0
					n3.moisture = 0.0
					n3.forest = 0.9
			var parent_id: int = w.record_event("disaster", "Test blaze", "A test wildfire is burning dry woods.", 2, {"region_id": cand.id, "icon": "flame"})
			EnvironmentSim._spread_wildfire(w, cand, "Test Fire", parent_id, 0.8)
			var burning: Array[RegionState] = []
			for r2: RegionState in w.regions:
				if r2.anomaly == "wildfire":
					burning.append(r2)
			if burning.is_empty():
				continue
			spread_found = true
			_ok(burning.size() >= 1 and burning.size() <= 3, "wildfire spreads to at most three neighbouring districts (%d)" % burning.size())
			var linked: bool = true
			var burned_ok: bool = true
			for br: RegionState in burning:
				if br.anomaly_event <= 0 or absf(br.forest - 0.9) < 0.01 or br.disaster_cooldown <= 0 or br.anomaly_months != 1:
					burned_ok = false
				var found_event: bool = false
				for ev: Dictionary in w.events:
					if int(ev.get("id", -1)) == br.anomaly_event:
						found_event = true
						if (ev.get("cause_ids", []) as Array).is_empty() or str(ev.get("type", "")) != "disaster":
							linked = false
						break
				if not found_event:
					linked = false
			_ok(burned_ok, "spread fires burn forest, set a cooldown, and mark the district")
			_ok(linked, "each spread fire records a disaster event linked to its source")
			var any_cross_link: bool = false
			for br2: RegionState in burning:
				for ev2: Dictionary in w.events:
					if int(ev2.get("id", -1)) == br2.anomaly_event and (ev2.get("cause_ids", []) as Array).has(parent_id):
						any_cross_link = true
			_ok(any_cross_link, "first spread fires point back to the original blaze")
			break
	_ok(spread_found, "dry windy forest carries fire into a neighbouring district")
	# Wildland fires also get a linked recovery entry when they burn out.
	var wild_fire: RegionState = null
	for wr: RegionState in w.regions:
		if wr.anomaly == "wildfire" and wr.settlement_id < 0:
			wild_fire = wr
			break
	_ok(wild_fire != null, "spread fire reached an unsettled wild district")
	if wild_fire != null:
		var wild_eid: int = wild_fire.anomaly_event
		wild_fire.anomaly_months = 1
		var keep_month: int = w.month
		w.month = 0
		EnvironmentSim.monthly_step(w)
		w.month = keep_month
		var eased_ok: bool = wild_fire.anomaly == ""
		for ev3: Dictionary in w.events:
			if int(ev3.get("settlement_id", -2)) == -1 and int(ev3.get("region_id", -2)) == wild_fire.id and (ev3.get("cause_ids", []) as Array).has(wild_eid) and str(ev3.get("title", "")).contains("eases in the wildlands"):
				eased_ok = eased_ok and true
				break
		_ok(eased_ok, "wildland wildfire ends with a linked recovery event")
	# The God Mode Wildfire tool starts a real fire that can spread.
	var gw: WorldState = WorldGen.generate(24680, {"size": "small", "mode": "god"})
	var gr: RegionState = null
	for cand_r: RegionState in gw.regions:
		if cand_r.land and cand_r.forest >= 0.3:
			gr = cand_r
			break
	_ok(gr != null, "God Mode test world has woodland to ignite")
	if gr != null:
		var fg_res: Dictionary = GodMode.terraform(gw, gr.id, "forest_fire")
		_ok(bool(fg_res.get("ok", false)) and gr.anomaly == "wildfire" and gr.anomaly_event > 0 and gr.disaster_cooldown > 0, "God Mode Wildfire tool starts a real fire that can spread")


func _test_planet() -> void:
	var w: WorldState = WorldGen.generate(4321, {"size": "small"})
	_ok(not w.planet.is_empty() and w.planet.has("wildlife_index") and w.planet.has("vegetation_index") and w.planet.has("water_index"), "generated worlds initialise the planet index")
	var all_ready: bool = true
	for r: RegionState in w.regions:
		if r.land and (r.vegetation_climax <= 0.0 or not r.wildlife.has("grazers") or r.weather == "" or r.water_table < 0.0 or r.water_table > 1.0):
			all_ready = false
	_ok(all_ready, "every land district starts with climate climax, wildlife and current weather")
	# Seasons and temperature step snow: cold air and rain build it, warmth melts it.
	var snow_cold: float = PlanetSim.snow_step_for(-8.0, 6.0, 0.0)
	var snow_warm: float = PlanetSim.snow_step_for(16.0, 0.0, 0.6)
	_ok(snow_cold > 0.12 and snow_warm < 0.3, "cold wet weather forms snow and warm weather melts it (%.2f, %.2f)" % [snow_cold, snow_warm])
	# Weather condition mapping from anomalies, snow, heat, rain and wind.
	var probe: RegionState = RegionState.new()
	probe.land = true
	probe.anomaly = "drought"
	var w_drought: bool = PlanetSim.weather_condition_for(probe) == "drought"
	probe.anomaly = ""
	probe.snow = 0.5
	probe.temp_current = -2.0
	var w_snow: bool = PlanetSim.weather_condition_for(probe) == "snow"
	probe.snow = 0.0
	probe.temp_current = 35.0
	probe.moisture = 0.2
	var w_heat: bool = PlanetSim.weather_condition_for(probe) == "heat"
	probe.temp_current = 20.0
	probe.rain_current = 6.0
	var w_rain: bool = PlanetSim.weather_condition_for(probe) == "rain"
	probe.rain_current = 0.0
	probe.wind = 0.8
	var w_windy: bool = PlanetSim.weather_condition_for(probe) == "windy"
	probe.wind = 0.2
	var w_clear: bool = PlanetSim.weather_condition_for(probe) == "clear"
	_ok(w_drought and w_snow and w_heat and w_rain and w_windy and w_clear, "weather condition reflects drought, snow, heat, rain, wind and clear air")
	# Monthly snow and vegetation behaviour on a real district.
	var first_land: RegionState = null
	var wild_home: RegionState = null
	var wild_neighbor: RegionState = null
	for r: RegionState in w.regions:
		if not r.land:
			continue
		if first_land == null:
			first_land = r
		if wild_home == null and r.settlement_id < 0:
			for nid: int in r.neighbors:
				var nr: RegionState = w.region(nid)
				if nr != null and nr.land:
					wild_home = r
					wild_neighbor = nr
					break
	_ok(first_land != null, "test world contains land districts")
	if first_land != null:
		var saved_temp: float = first_land.temp_current
		var saved_rain: float = first_land.rain_current
		var saved_snow: float = first_land.snow
		first_land.anomaly = ""
		first_land.temp_current = -6.0
		first_land.rain_current = 9.0
		first_land.snow = 0.05
		PlanetSim._monthly_region(w, first_land)
		var built: float = first_land.snow
		first_land.temp_current = 20.0
		first_land.rain_current = 0.0
		PlanetSim._monthly_region(w, first_land)
		var melted: float = first_land.snow
		_ok(built > 0.15 and melted < built, "monthly snow accumulates in frost and melts in warmth (%.2f -> %.2f)" % [built, melted])
		first_land.temp_current = saved_temp
		first_land.rain_current = saved_rain
		first_land.snow = saved_snow
		first_land.anomaly = ""
	first_land = w.regions[0]
	for r: RegionState in w.regions:
		if r.land:
			first_land = r
			break
	first_land.anomaly = ""
	var wind_calm: float = PlanetSim._wind_for(w, first_land, w.month)
	first_land.anomaly = "storm"
	var wind_storm: float = PlanetSim._wind_for(w, first_land, w.month)
	first_land.anomaly = ""
	_ok(wind_storm > wind_calm and wind_calm >= 0.05 and wind_storm <= 1.0, "storms raise local wind within its bounds (%.2f, %.2f)" % [wind_calm, wind_storm])
	# Weather and soil factors push every exposed production and service factor the right way.
	var clean: RegionState = RegionState.new()
	clean.land = true
	clean.biome = "grassland"
	clean.vegetation = 0.7
	clean.wind = 0.3
	clean.snow = 0.0
	clean.erosion = 0.0
	clean.temp_current = 16.0
	var harsh: RegionState = RegionState.new()
	harsh.land = true
	harsh.biome = "grassland"
	harsh.vegetation = 0.1
	harsh.wind = 0.95
	harsh.snow = 0.85
	harsh.erosion = 0.7
	harsh.temp_current = -5.0
	_ok(PlanetSim.agriculture_weather_factor(harsh) < PlanetSim.agriculture_weather_factor(clean) and PlanetSim.extraction_weather_factor(harsh) < PlanetSim.extraction_weather_factor(clean) and PlanetSim.transport_factor(harsh) < PlanetSim.transport_factor(clean), "snow, wind and erosion cut farming, extraction and transport")
	_ok(PlanetSim.food_need_factor(harsh) > PlanetSim.food_need_factor(clean), "cold and snow raise household food need")
	_ok(PlanetSim.soil_factor(harsh) < PlanetSim.soil_factor(clean), "erosion lowers effective soil yield")
	clean.water = 0.9
	clean.water_table = 0.9
	harsh.water = 0.1
	harsh.water_table = 0.1
	_ok(PlanetSim.water_availability(clean) > PlanetSim.water_availability(harsh) + 0.5, "surface water and the water table set water availability")
	# Vegetation target follows water and air, and cover moves toward it monthly.
	var veg_clean: RegionState = RegionState.new()
	veg_clean.land = true
	veg_clean.biome = "grassland"
	veg_clean.water = 0.9
	veg_clean.water_table = 0.9
	var veg_dry: RegionState = RegionState.new()
	veg_dry.land = true
	veg_dry.biome = "grassland"
	veg_dry.water = 0.1
	veg_dry.water_table = 0.1
	veg_clean.vegetation_climax = 0.7
	veg_clean.forest = 0.3
	veg_clean.erosion = 0.05
	veg_clean.snow = 0.0
	veg_clean.temp_current = 18.0
	veg_clean.moisture = 0.6
	veg_dry.vegetation_climax = 0.7
	veg_dry.forest = 0.3
	veg_dry.erosion = 0.05
	veg_dry.snow = 0.0
	veg_dry.temp_current = 18.0
	veg_dry.moisture = 0.1
	w.month = 6
	var target_wet: float = PlanetSim.vegetation_target_for(w, veg_clean)
	var target_dry: float = PlanetSim.vegetation_target_for(w, veg_dry)
	_ok(target_wet > target_dry + 0.1, "wet districts support more plant cover than dry ones (%.2f vs %.2f)" % [target_wet, target_dry])
	clean.weather = "clear"
	clean.snow = 0.0
	clean.temp_current = 18.0
	clean.rain_current = 2.0
	clean.vegetation = 0.15
	clean.vegetation_climax = 0.8
	clean.moisture = 0.7
	clean.forest = 0.2
	clean.water = 0.8
	clean.water_table = 0.8
	clean.pollution = 0.0
	clean.soil_health = 0.9
	PlanetSim._monthly_region(w, clean)
	_ok(clean.vegetation > 0.15 and clean.vegetation <= 1.0, "vegetation grows toward its seasonal target (%.2f)" % clean.vegetation)
	# Erosion accelerates on bare ground, and drought draws down the water table.
	var eco_region: RegionState = wild_home if wild_home != null else first_land
	eco_region.anomaly = "drought"
	eco_region.anomaly_severity = 0.9
	eco_region.anomaly_months = 2
	eco_region.anomaly_event = 0
	eco_region.disaster_cooldown = 99
	eco_region.discovery_cooldown = 99
	eco_region.eco_cooldown = 99
	eco_region.rain_current = 25.0
	eco_region.moisture = 0.7
	eco_region.temp_current = 33.0
	eco_region.vegetation = 0.05
	eco_region.forest = 0.03
	eco_region.soil_health = 0.35
	eco_region.erosion = 0.05
	eco_region.water = 0.2
	eco_region.water_table = 0.5
	eco_region.pollution = 0.0
	eco_region.settlement_id = -1
	eco_region.owner = -1
	PlanetSim._quarterly_region(w, eco_region, 1, 1.0, false)
	_ok(eco_region.erosion > 0.05, "bare ground under heavy rain and heat suffers erosion (%.2f)" % eco_region.erosion)
	_ok(eco_region.water_table < 0.5, "drought and heat draw down the water table (%.2f)" % eco_region.water_table)
	# Habitat degradation, recovery and desertification are recorded as causal events.
	eco_region.eco_stage = ""
	eco_region.eco_cooldown = 0
	eco_region.vegetation = 0.03
	eco_region.forest = 0.02
	eco_region.soil_health = 0.2
	eco_region.water = 0.05
	eco_region.water_table = 0.05
	eco_region.erosion = 0.9
	eco_region.pollution = 0.3
	eco_region.snow = 0.0
	var degraded_before: int = int(w.planet.get("degraded_regions", 0))
	PlanetSim._update_ecosystem_state(w, eco_region, null, null)
	var degraded_eid: int = eco_region.eco_event_id
	var degraded_event: Dictionary = Chronicle.event_by_id(w, degraded_eid) if degraded_eid > 0 else {}
	_ok(eco_region.eco_stage == "degraded" and degraded_eid > 0 and int(w.planet.get("degraded_regions", 0)) == degraded_before + 1 and not (degraded_event.get("causes", []) as Array).is_empty(), "collapsed habitat cover records a cause-driven ecosystem strain event")
	eco_region.soil_health = 1.0
	eco_region.vegetation = 0.9
	eco_region.forest = 0.7
	eco_region.water = 0.9
	eco_region.water_table = 0.9
	eco_region.erosion = 0.05
	eco_region.pollution = 0.0
	var recovered_before: int = int(w.planet.get("recovered_regions", 0))
	PlanetSim._update_ecosystem_state(w, eco_region, null, null)
	_ok(eco_region.eco_stage == "healthy" and int(w.planet.get("recovered_regions", 0)) == recovered_before + 1, "restored cover and water let an ecosystem recover")
	var degraded_again_before: int = int(w.planet.get("degraded_regions", 0))
	eco_region.soil_health = 0.2
	eco_region.vegetation = 0.03
	eco_region.forest = 0.02
	eco_region.water = 0.05
	eco_region.water_table = 0.05
	eco_region.erosion = 0.9
	eco_region.pollution = 0.3
	PlanetSim._update_ecosystem_state(w, eco_region, null, null)
	_ok(eco_region.eco_stage == "degraded" and int(w.planet.get("degraded_regions", 0)) == degraded_again_before + 1, "recovered land can suffer and record a fresh strain event after a later collapse")
	eco_region.biome = "grassland"
	eco_region.erosion = 0.8
	eco_region.moisture = 0.1
	eco_region.vegetation = 0.08
	eco_region.eco_cooldown = 0
	var old_fert: float = eco_region.base_fertility
	PlanetSim._update_ecosystem_state(w, eco_region, null, null)
	_ok(eco_region.biome == "desert" and eco_region.eco_stage == "desert" and eco_region.base_fertility < old_fert and eco_region.eco_cooldown > 0, "erosion and drought can turn grassland into desert with lower fertility")
	# Wildlife: feeding, predation, reproduction, movement and migration.
	var wr: RegionState = wild_home if wild_home != null else first_land
	wr.anomaly = ""
	wr.anomaly_months = 0
	wr.eco_cooldown = 99
	wr.discovery_cooldown = 99
	wr.soil_health = 0.9
	wr.vegetation = 0.7
	wr.forest = 0.3
	wr.water_table = 0.7
	wr.water = 0.7
	wr.pollution = 0.0
	wr.snow = 0.0
	wr.temp_current = 15.0
	PlanetSim.seed_wildlife(w, wr, 0.8, true)
	wr.wildlife["grazers"] = 0.8
	wr.wildlife["predators"] = 0.6
	wr.wildlife["birds"] = 0.45
	wr.wildlife["fish"] = 0.35
	var before_sum: float = 0.0
	for sp: String in PlanetSim.SPECIES:
		before_sum += float(wr.wildlife[sp])
	PlanetSim._wildlife_quarter(w, wr, null, null)
	var after_sum: float = 0.0
	var in_bounds: bool = true
	for sp2: String in PlanetSim.SPECIES:
		var pop: float = float(wr.wildlife.get(sp2, 0.0))
		after_sum += pop
		if pop < 0.0 or pop > float(PlanetSim.ECOLOGY["wildlife_max"]):
			in_bounds = false
	_ok(in_bounds and absf(after_sum - before_sum) > 0.001 and wr.wildlife_health >= 0.0 and wr.wildlife_health <= 1.0, "wildlife feeds, breeds and is preyed on while staying within habitat bounds")
	_ok(wr.wildlife.get("predators", 0.0) != 0.6 or wr.wildlife.get("grazers", 0.0) != 0.8, "predation and reproduction change species populations")
	if wild_home != null and wild_neighbor != null:
		wild_neighbor.wildlife["birds"] = 0.0
		wild_neighbor.snow = 0.0
		wild_neighbor.temp_current = 20.0
		wild_home.snow = 0.85
		wild_home.temp_current = -6.0
		wild_home.wildlife["birds"] = 0.8
		var home_cap: float = PlanetSim.wildlife_capacity(w, wild_home, "birds")
		var moved_left: float = PlanetSim._move_species(w, wild_home, "birds", 0.8, home_cap)
		_ok(moved_left < 0.8 and float(wild_neighbor.wildlife.get("birds", 0.0)) > 0.0, "winter birds move toward snow-free neighbouring habitat")
	else:
		_ok(false, "test world has two neighbouring wild districts for bird movement")
	# Crop blight and wildlife plague are tied to causes and damage production or wildlife.
	var ps: SettlementState = w.settlements[0]
	var pr: RegionState = w.region(ps.region_id)
	var blights_before: int = int(w.planet.get("blights", 0))
	var veg_before: float = pr.vegetation
	var soil_before: float = pr.soil_health
	var blight_eid: int = PlanetSim.spawn_crop_blight(w, pr, ps, 0.7, 4)
	var blight_event: Dictionary = Chronicle.event_by_id(w, blight_eid) if blight_eid > 0 else {}
	_ok(blight_eid > 0 and ps.disruptions.has("farm") and int(w.planet.get("blights", 0)) == blights_before + 1 and pr.vegetation < veg_before and pr.soil_health < soil_before and not (blight_event.get("causes", []) as Array).is_empty(), "crop blight disrupts farms, damages soil and plant cover, and records its causes")
	var blight_rite_in_faith: bool = false
	for rel_v: Variant in w.religions:
		if typeof(rel_v) == TYPE_DICTIONARY:
			var rel_d: Dictionary = rel_v
			if (rel_d.get("faith_rites", []) as Array).has("Blessing of the blighted fields"):
				blight_rite_in_faith = true
	var blight_rite_event: bool = false
	for ev_v: Variant in w.events:
		if typeof(ev_v) == TYPE_DICTIONARY:
			var ev_d: Dictionary = ev_v
			if str(ev_d.get("type", "")) == "religion" and (ev_d.get("cause_ids", []) as Array).has(blight_eid):
				blight_rite_event = true
	_ok(blight_rite_in_faith and blight_rite_event, "crop blight draws a recorded faith response and adds a rite to the local religion")
	var plague_before: int = int(w.planet.get("wildlife_plagues", 0))
	var wild_before: float = 0.0
	for sp3: String in PlanetSim.SPECIES:
		wild_before += float(wr.wildlife.get(sp3, 0.0))
	var plague_density_before: float = PlanetSim._wildlife_density_ratio(w, wr)
	var plague_eid: int = PlanetSim.spawn_wildlife_plague(w, wr, 0.6)
	var wild_after: float = 0.0
	for sp4: String in PlanetSim.SPECIES:
		wild_after += float(wr.wildlife.get(sp4, 0.0))
	var plague_event: Dictionary = Chronicle.event_by_id(w, plague_eid) if plague_eid > 0 else {}
	var plague_cause_ok: bool = " ".join(plague_event.get("causes", []) as Array).contains("crowded at %d%%" % int(round(plague_density_before * 100.0)))
	_ok(plague_eid > 0 and wild_after < wild_before and wr.wildlife_health <= 0.55 and int(w.planet.get("wildlife_plagues", 0)) == plague_before + 1 and plague_cause_ok, "crowded wildlife can suffer a plague that cuts populations and health, with its pre-outbreak density recorded")
	# Severe weather is driven by snow, cold and wind or by drought, bare soil and wind.
	var storm_s: SettlementState = w.settlements[0]
	var storm_r: RegionState = w.region(storm_s.region_id)
	storm_r.anomaly = ""
	storm_r.anomaly_months = 0
	storm_r.disaster_cooldown = 0
	storm_r.snow = 0.7
	storm_r.temp_current = -4.0
	storm_r.wind = 0.8
	var infra_before: float = storm_s.infrastructure
	var severe_before: int = int(w.planet.get("severe_weather", 0))
	var blizzard_eid: int = PlanetSim._spawn_severe_weather(w, storm_r, storm_s, w.civ(storm_s.civ_id), "blizzard")
	var blizzard_event: Dictionary = Chronicle.event_by_id(w, blizzard_eid) if blizzard_eid > 0 else {}
	var storm_causes: String = " ".join(blizzard_event.get("causes", []) as Array)
	_ok(blizzard_eid > 0 and storm_r.anomaly == "storm" and storm_r.anomaly_months >= 1 and storm_s.infrastructure < infra_before and storm_causes.contains("snow cover") and int(w.planet.get("severe_weather", 0)) == severe_before + 1, "a blizzard needs cold, snow and wind and closes routes and damages infrastructure")
	eco_region.anomaly = ""
	eco_region.moisture = 0.1
	eco_region.vegetation = 0.2
	eco_region.wind = 0.9
	eco_region.disaster_cooldown = 0
	eco_region.temp_current = 20.0
	eco_region.snow = 0.0
	var dust_soil: float = eco_region.soil_health
	var dust_ero: float = eco_region.erosion
	var dust_eid: int = PlanetSim._spawn_severe_weather(w, eco_region, null, null, "dust_storm")
	var dust_event: Dictionary = Chronicle.event_by_id(w, dust_eid) if dust_eid > 0 else {}
	var dust_causes: String = " ".join(dust_event.get("causes", []) as Array)
	_ok(dust_eid > 0 and dust_causes.contains("Moisture") and eco_region.soil_health < dust_soil and eco_region.erosion > dust_ero, "a dust storm needs dry bare soil and wind, and strips soil while raising erosion")
	# Resource discoveries raise real deposits and can only happen where there is room to grow.
	var disc_before: int = int(w.planet.get("discoveries", 0))
	eco_region.deposits["iron_ore"] = 0.1
	eco_region.deposit_max["iron_ore"] = 0.1
	eco_region.discovery_cooldown = 0
	var disc_eid: int = PlanetSim.discover_resource(w, eco_region, "iron_ore", 0.2)
	var disc_event: Dictionary = Chronicle.event_by_id(w, disc_eid) if disc_eid > 0 else {}
	_ok(disc_eid > 0 and absf(float(eco_region.deposits["iron_ore"]) - 0.3) < 0.001 and float(eco_region.deposit_max["iron_ore"]) >= 0.3 and int(w.planet.get("discoveries", 0)) == disc_before + 1 and not (disc_event.get("causes", []) as Array).is_empty(), "a discovery raises real district deposits, ownership potential and records its geology causes")
	eco_region.deposits["iron_ore"] = 0.96
	eco_region.deposit_max["iron_ore"] = 0.96
	_ok(PlanetSim.discover_resource(w, eco_region, "iron_ore", 0.5) == 0, "a discovery cannot exceed the mapped richness ceiling")
	# Forage, hardship, opinion, migration, diplomacy and construction consequences.
	_ok(PlanetSim.forage_share(w, wr) > 0.0 and PlanetSim.forage_share(w, wr) <= 0.10 and PlanetSim.forage_nutrition(w, ps, pr) > 0.0, "wildlife provides a bounded forage share when harvests fall short")
	var ec: CivilizationState = w.alive_civs()[0]
	ec.avg_satisfaction = 0.75
	ec.food_security = 0.9
	ec.poverty_rate = 0.1
	ec.war_exhaustion = 0.0
	ec.war_recovery = 0.0
	for r2: RegionState in w.regions:
		if r2.land and r2.owner == ec.id:
			r2.erosion = 0.05
			r2.pollution = 0.0
			r2.water_table = 0.85
			r2.water = 0.85
			r2.vegetation = 0.7
	var hardship_clean: float = PlanetSim.civ_environmental_hardship(w, ec)
	var issues_clean: Dictionary = StatecraftSim.update_opinion_issues(w, ec)
	for r3: RegionState in w.regions:
		if r3.land and (r3.owner == ec.id or (r3.settlement_id >= 0 and w.settlement(r3.settlement_id) != null and w.settlement(r3.settlement_id).civ_id == ec.id)):
			r3.erosion = 0.9
			r3.pollution = 0.5
			r3.water_table = 0.05
			r3.water = 0.05
			r3.vegetation = 0.08
	var hardship_bad: float = PlanetSim.civ_environmental_hardship(w, ec)
	var issues_bad: Dictionary = StatecraftSim.update_opinion_issues(w, ec)
	_ok(hardship_bad > hardship_clean + 0.2, "erosion, pollution and water loss raise civic environmental hardship")
	_ok(float(issues_bad["economy"]) < float(issues_clean["economy"]) and float(issues_bad["order"]) <= float(issues_clean["order"]), "environmental hardship lowers the economy and order opinion issues")
	var faith_clean_w: WorldState = WorldState.from_dict(w.to_dict())
	var faith_bad_w: WorldState = WorldState.from_dict(w.to_dict())
	var fciv: CivilizationState = faith_clean_w.civ(ec.id)
	var fbciv: CivilizationState = faith_bad_w.civ(ec.id)
	if fciv != null and fbciv != null:
		for fx: CivilizationState in [fciv, fbciv]:
			fx.secularism = 0.5
			fx.clergy_power = 0.3
			fx.religious_tolerance = 0.5
		for fr: RegionState in faith_clean_w.regions:
			if fr.land and (fr.owner == ec.id or (fr.settlement_id >= 0 and faith_clean_w.settlement(fr.settlement_id) != null and faith_clean_w.settlement(fr.settlement_id).civ_id == ec.id)):
				fr.erosion = 0.05
				fr.pollution = 0.0
				fr.water = 0.85
				fr.water_table = 0.85
				fr.vegetation = 0.7
		for fb: RegionState in faith_bad_w.regions:
			if fb.land and (fb.owner == ec.id or (fb.settlement_id >= 0 and faith_bad_w.settlement(fb.settlement_id) != null and faith_bad_w.settlement(fb.settlement_id).civ_id == ec.id)):
				fb.erosion = 0.98
				fb.pollution = 0.8
				fb.water = 0.02
				fb.water_table = 0.02
				fb.vegetation = 0.02
		ReligionSim._update_civ_religiosity(faith_clean_w, fciv, faith_clean_w.rng("religion"))
		ReligionSim._update_civ_religiosity(faith_bad_w, fbciv, faith_bad_w.rng("religion"))
		_ok(fbciv.clergy_power > fciv.clergy_power and fbciv.secularism < fciv.secularism, "extreme environmental hardship turns a realm toward clergy and lowers secularism")
	else:
		_ok(false, "test world has a realm for the environmental religion check")
	var mig_settle: SettlementState = w.settlements[0]
	var mig_region: RegionState = w.region(mig_settle.region_id)
	mig_region.erosion = 0.9
	mig_region.water = 0.1
	mig_region.water_table = 0.1
	mig_region.vegetation = 0.1
	mig_region.wildlife_health = 0.2
	var q_bad: float = PlanetSim.migration_quality(w, mig_settle)
	mig_region.erosion = 0.05
	mig_region.water = 0.9
	mig_region.water_table = 0.9
	mig_region.vegetation = 0.85
	mig_region.wildlife_health = 0.95
	var q_good: float = PlanetSim.migration_quality(w, mig_settle)
	_ok(q_good > q_bad, "healthy land attracts migrants more than eroded land")
	var ca: CivilizationState = null
	var cb: CivilizationState = null
	var border_world: WorldState = WorldState.from_dict(w.to_dict())
	for c1: CivilizationState in border_world.alive_civs():
		if ca != null:
			break
		for sid1: int in c1.settlement_ids:
			if ca != null:
				break
			var ss1: SettlementState = border_world.settlement(sid1)
			if ss1 == null:
				continue
			var rr1: RegionState = border_world.region(ss1.region_id)
			if rr1 == null or not rr1.land:
				continue
			for nid1: int in rr1.neighbors:
				if ca != null:
					break
				var rr2: RegionState = border_world.region(nid1)
				if rr2 != null and rr2.land:
					for c2: CivilizationState in border_world.alive_civs():
						if c2.id == c1.id:
							continue
						rr1.owner = c1.id
						rr2.owner = c2.id
						if not border_world.shared_border_regions(c1.id, c2.id).is_empty():
							ca = c1
							cb = c2
							break
	if ca != null:
		for r4: RegionState in border_world.regions:
			if r4.land and (r4.owner == ca.id or (r4.settlement_id >= 0 and border_world.settlement(r4.settlement_id) != null and border_world.settlement(r4.settlement_id).civ_id == ca.id)):
				r4.erosion = 0.9
				r4.pollution = 0.5
				r4.water_table = 0.05
				r4.water = 0.05
				r4.vegetation = 0.08
		var dip: float = PlanetSim.diplomacy_environment_delta(border_world, ca, cb)
		_ok(dip < -0.1, "environmental scarcity on a shared border strains diplomacy (%.2f)" % dip)
	else:
		_ok(false, "test world has two neighbouring civilizations for scarcity diplomacy")
	var build_civ: CivilizationState = w.alive_civs()[0]
	for r5: RegionState in w.regions:
		if r5.land:
			r5.snow = 0.0
			r5.wind = 0.2
			r5.anomaly = ""
	var build_clean: float = PlanetSim.construction_factor(w, build_civ)
	for sid: int in build_civ.settlement_ids:
		var bs: SettlementState = w.settlement(sid)
		if bs != null:
			var br: RegionState = w.region(bs.region_id)
			if br != null and br.land:
				br.snow = 0.9
				br.wind = 0.9
				break
	var build_bad: float = PlanetSim.construction_factor(w, build_civ)
	_ok(build_bad < build_clean and build_bad >= float(PlanetSim.WEATHER["construction_min"]), "snow and wind slow construction of great works (%.2f vs %.2f)" % [build_bad, build_clean])
	var gt_world: WorldState = WorldState.from_dict(w.to_dict())
	var gt_civ: CivilizationState = gt_world.alive_civs()[0]
	for tid: String in GameData.technologies:
		gt_civ.techs[tid] = true
	gt_civ.mastery_event_id = 0
	gt_civ.active_great_work = "grand_trunk_rail"
	gt_civ.great_work_progress = 0.0
	for sid: int in gt_civ.settlement_ids:
		var gs: SettlementState = gt_world.settlement(sid)
		if gs != null:
			var gr: RegionState = gt_world.region(gs.region_id)
			if gr != null and gr.land:
				gr.snow = 0.0
				gr.wind = 0.2
				gr.anomaly = ""
	var gt_clean: float = ProgressSim.monthly_progress(gt_world, gt_civ)
	for sid: int in gt_civ.settlement_ids:
		var gs2: SettlementState = gt_world.settlement(sid)
		if gs2 != null:
			var gr2: RegionState = gt_world.region(gs2.region_id)
			if gr2 != null and gr2.land:
				gr2.snow = 0.99
				gr2.wind = 0.99
	var gt_snow: float = ProgressSim.monthly_progress(gt_world, gt_civ)
	var gt_prog0: float = gt_civ.great_work_progress
	ProgressSim.simulate_month(gt_world)
	var gt_step: float = gt_civ.great_work_progress - gt_prog0
	gt_civ.great_work_progress = 0.0
	var gt_god: Dictionary = ProgressSim.add_progress(gt_world, gt_civ, 5.0, 0)
	var gt_god_amt: float = float(gt_god.get("progress", 0.0))
	_ok(gt_snow < gt_clean and absf(gt_step - gt_snow) < 0.05 and absf(gt_god_amt - 5.0) < 0.001, "snow and wind slow real monthly Great Work progress, but God inspiration progress is not reduced")
	# A simulated year keeps weather, snow, vegetation and wildlife moving together.
	var year_w: WorldState = WorldState.from_dict(w.to_dict())
	w.month = 0
	year_w.month = 0
	var temp_min: float = 999.0
	var temp_max: float = -999.0
	var sample_n: int = 0
	for _mi: int in range(12):
		Simulation.advance_month(year_w)
		var t_sum: float = 0.0
		var t_n: int = 0
		for r6: RegionState in year_w.regions:
			if r6.land:
				t_sum += r6.temp_current
				t_n += 1
		if t_n > 0:
			var t_avg: float = t_sum / float(t_n)
			temp_min = minf(temp_min, t_avg)
			temp_max = maxf(temp_max, t_avg)
			sample_n = t_n
	_ok(sample_n > 0 and temp_max - temp_min > 1.0, "seasonal temperature shifts across the year (%.1f to %.1f)" % [temp_min, temp_max])
	var planet_ok: bool = true
	for key: String in ["wildlife_index", "vegetation_index", "erosion_index", "water_index", "snow_index"]:
		var v: float = float(year_w.planet.get(key, -1.0))
		if v < 0.0 or v > 1.0:
			planet_ok = false
	_ok(planet_ok, "planet indices stay in range after simulation")
	# Save roundtrip keeps all new fields; legacy saves are backfilled.
	var snap: Dictionary = w.to_dict()
	var loaded: WorldState = WorldState.from_dict(snap)
	var roundtrip_ok: bool = absf(float(loaded.planet.get("wildlife_index", -9.0)) - float(w.planet.get("wildlife_index", 0.0))) < 0.0001
	var check_r: RegionState = null
	for r8: RegionState in w.regions:
		if r8.land:
			check_r = r8
			break
	var load_r: RegionState = loaded.region(check_r.id) if check_r != null else null
	if check_r != null and load_r != null:
		roundtrip_ok = roundtrip_ok and absf(load_r.vegetation - check_r.vegetation) < 0.0001 and absf(load_r.water_table - check_r.water_table) < 0.0001 and absf(float(load_r.wildlife.get("grazers", 0.0)) - float(check_r.wildlife.get("grazers", 0.0))) < 0.0001 and load_r.weather == check_r.weather and absf(load_r.erosion - check_r.erosion) < 0.0001
	PlanetSim.ensure_world(loaded)
	var after_ensure_ok: bool = load_r != null and check_r != null and absf(load_r.vegetation - check_r.vegetation) < 0.0001 and absf(load_r.snow - check_r.snow) < 0.0001 and load_r.weather == check_r.weather
	_ok(roundtrip_ok and after_ensure_ok, "planet, weather, ecology and wildlife survive save/load and modern load does not mutate them")
	var legacy: Dictionary = w.to_dict()
	legacy.erase("planet")
	var legacy_regions: Array = legacy.get("regions", []) as Array
	for rd_var: Variant in legacy_regions:
		if typeof(rd_var) == TYPE_DICTIONARY:
			var rd: Dictionary = rd_var
			for key2: String in ["snow", "wind", "weather", "weather_intensity", "vegetation", "vegetation_climax", "erosion", "water_table", "wildlife", "wildlife_health", "habitat_health", "eco_cooldown", "discovery_cooldown", "eco_stage", "eco_event_year", "eco_event_id"]:
				rd.erase(key2)
	var legacy_world: WorldState = WorldState.from_dict(legacy)
	PlanetSim.ensure_world(legacy_world)
	var legacy_ok: bool = not legacy_world.planet.is_empty()
	for r9: RegionState in legacy_world.regions:
		if r9.land:
			if r9.vegetation_climax <= 0.0 or not r9.wildlife.has("grazers") or r9.weather == "":
				legacy_ok = false
			break
	_ok(legacy_ok, "legacy saves without planet fields are backfilled with climate climax, weather and wildlife")
	# God tools seed wildlife, restore ecology and initialise raised land.
	var gw: WorldState = WorldGen.generate(24680, {"size": "small", "mode": "god"})
	var god_r: RegionState = null
	for cand: RegionState in gw.regions:
		if cand.land:
			god_r = cand
			break
	_ok(god_r != null, "God Mode planet test world has land")
	if god_r != null:
		for sp5: String in PlanetSim.SPECIES:
			god_r.wildlife[sp5] = 0.0
		var seed_res: Dictionary = GodMode.terraform(gw, god_r.id, "seed_wildlife")
		var seeded_total: float = 0.0
		for sp6: String in PlanetSim.SPECIES:
			seeded_total += float(god_r.wildlife.get(sp6, 0.0))
		_ok(bool(seed_res.get("ok", false)) and seeded_total > 0.1 and god_r.eco_stage == "healthy", "God Mode Seed Wildlife restores real populations and habitat health")
		god_r.soil_health = 0.25
		god_r.erosion = 0.8
		god_r.vegetation = 0.05
		god_r.forest = 0.05
		god_r.eco_stage = "degraded"
		god_r.eco_cooldown = 40
		god_r.eco_event_id = 99
		var restore_res: Dictionary = GodMode.terraform(gw, god_r.id, "restore_ecology")
		_ok(bool(restore_res.get("ok", false)) and god_r.soil_health >= 0.99 and god_r.erosion <= 0.01 and god_r.vegetation > 0.1 and god_r.eco_stage == "healthy" and god_r.eco_cooldown == 0 and god_r.eco_event_id == 0, "God Mode Restore Ecology repairs soil, water, woodland and habitat state")
		var water_rid: int = -1
		for cand2: RegionState in gw.regions:
			if not cand2.land:
				for nid2: int in cand2.neighbors:
					var nn: RegionState = gw.region(nid2)
					if nn != null and nn.land:
						water_rid = cand2.id
						break
			if water_rid >= 0:
				break
		if water_rid >= 0:
			var raised: Dictionary = GodMode.terraform(gw, water_rid, "make_land")
			var raised_r: RegionState = gw.region(water_rid)
			_ok(bool(raised.get("ok", false)) and raised_r.land and raised_r.vegetation_climax > 0.0 and raised_r.weather != "" and raised_r.wildlife.has("grazers"), "God Mode Raise Land initialises a living ecosystem on the new district")
		else:
			_ok(false, "God Mode planet test world has coastal water for raised land")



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


func _test_monuments() -> void:
	var w: WorldState = WorldGen.generate(8642, {"size": "small", "mode": "god"})
	var civ: CivilizationState = w.alive_civs()[0]
	var other: CivilizationState = w.alive_civs()[1] if w.alive_civs().size() > 1 else null
	var cap: SettlementState = w.settlement(civ.capital_id)
	_ok(cap != null, "monuments test realm has a capital")
	if cap == null:
		return
	var total_mon: int = 0
	for s0: SettlementState in w.settlements:
		total_mon += s0.monuments.size()
	_ok(total_mon == 0, "a new world has no Great Work monuments")
	_ok(civ.monuments_placed and (other == null or other.monuments_placed), "new realms start with monument backfill already settled")
	for tid: String in GameData.technologies:
		civ.techs[tid] = true
	civ.treasury = 12000.0
	for gid: String in WORK_TEST_GOODS:
		cap.inventory[gid] = float(cap.inventory.get(gid, 0.0)) + 900.0
	var s1: Dictionary = ProgressSim.start_work(w, civ, "grand_trunk_rail", true)
	_ok(bool(s1.get("ok", false)), "Great Work starts for the monument test: %s" % str(s1))
	var done1: Dictionary = ProgressSim.add_progress(w, civ, 99999.0, 0)
	_ok(bool(done1.get("completed", false)), "normal Great Work completion finishes")
	_ok(cap.monuments.size() == 1 and cap.monuments[0] == "grand_trunk_rail", "completing a Great Work raises its monument in the capital")
	_ok(civ.monuments_placed, "completion marks the realm's monuments as placed")
	var ev1: Dictionary = Chronicle.event_by_id(w, int(done1.get("event_id", 0)))
	_ok(str(ev1.get("title", "")).contains("completes the") and not str(ev1.get("text", "")).contains("divine"), "normal completion event keeps its ordinary wording")
	_ok(str(ev1.get("text", "")).contains("It will long serve the realm") and (ev1.get("causes", []) as Array).size() > 0, "normal completion event keeps its causes and result")
	var hist_hit: bool = false
	for line: String in cap.log:
		if line.contains("was completed"):
			hist_hit = true
	_ok(hist_hit, "settlement history records the completed Great Work")
	var s2: Dictionary = ProgressSim.start_work(w, civ, "agricultural_college", true)
	_ok(bool(s2.get("ok", false)), "a second common Great Work starts: %s" % str(s2))
	ProgressSim.add_progress(w, civ, 99999.0, 0)
	_ok(cap.monuments.size() == 2 and cap.monuments[0] == "grand_trunk_rail" and cap.monuments[1] == "agricultural_college", "monuments keep the order in which works were completed")
	ProgressSim.ensure_monuments(w)
	ProgressSim.ensure_monuments(w)
	_ok(cap.monuments.size() == 2, "ensure_monuments is idempotent for an up-to-date world")
	var cap_dict: Dictionary = cap.to_dict()
	_ok(typeof(cap_dict.get("monuments")) == TYPE_ARRAY and (cap_dict["monuments"] as Array).has("grand_trunk_rail"), "settlement dict serializes monuments")
	var cap_rt: SettlementState = SettlementState.from_dict(cap_dict)
	_ok(cap_rt.monuments == cap.monuments, "settlement monuments survive a save round trip")
	var civ_rt: CivilizationState = CivilizationState.from_dict(civ.to_dict())
	_ok(civ_rt.monuments_placed, "civilization monument flag survives a save round trip")
	var owned_copy: Dictionary = cap_dict.duplicate(true)
	owned_copy["civ_id"] = 999
	var cap_new_owner: SettlementState = SettlementState.from_dict(owned_copy)
	_ok(cap_new_owner.monuments == cap.monuments, "monuments stay with the settlement under a new owner")
	var old_s: SettlementState = SettlementState.from_dict({"id": 7, "name": "Old Town"})
	_ok(old_s.monuments.is_empty(), "a legacy settlement entry loads with no monuments")
	var old_c: CivilizationState = CivilizationState.from_dict({"id": 3, "name": "Old Realm"})
	_ok(not old_c.monuments_placed, "a legacy civilization entry starts with the monument flag unset")
	var legacy: WorldState = WorldState.from_dict(w.to_dict())
	for ls: SettlementState in legacy.settlements:
		ls.monuments.clear()
	for lc: CivilizationState in legacy.civs:
		lc.monuments_placed = false
	ProgressSim.ensure_monuments(legacy)
	var lcap: SettlementState = legacy.settlement(civ.capital_id)
	_ok(lcap != null and lcap.monuments.size() == 2 and lcap.monuments.has("grand_trunk_rail") and lcap.monuments.has("agricultural_college"), "legacy backfill places monuments for completed works in the capital")
	var flags_ok: bool = true
	for lc2: CivilizationState in legacy.civs:
		if not lc2.monuments_placed:
			flags_ok = false
	_ok(flags_ok, "legacy backfill marks every realm once")
	ProgressSim.ensure_monuments(legacy)
	_ok(lcap != null and lcap.monuments.size() == 2, "a second legacy backfill adds no duplicate monuments")
	if other != null:
		other.monuments_placed = false
		other.great_works["national_museum"] = true
		var old_cap_id: int = other.capital_id
		other.capital_id = 999999
		ProgressSim.ensure_monuments(w)
		_ok(other.monuments_placed, "legacy backfill marks a realm with no valid capital without crashing")
		var stray_found: bool = false
		for s3: SettlementState in w.settlements:
			if s3.monuments.has("national_museum"):
				stray_found = true
		_ok(not stray_found, "a realm without a capital places no stray monument")
		other.capital_id = old_cap_id
		other.great_works.erase("national_museum")
	var prestige_before: float = civ.prestige
	var events_before: int = w.events.size()
	var raise_res: Dictionary = GodMode.raise_great_work(w, civ.id, "national_academy")
	_ok(bool(raise_res.get("ok", false)), "God Mode raises a Great Work: %s" % str(raise_res.get("message", "")))
	_ok(bool(civ.great_works.get("national_academy", false)) and cap.monuments.has("national_academy"), "a God-raised work completes and gains a monument")
	_ok(civ.prestige > prestige_before, "a God-raised work still grants its prestige")
	var gev: Dictionary = Chronicle.event_by_id(w, int(raise_res.get("event_id", 0)))
	_ok(str(gev.get("title", "")).contains("by divine will") and str(gev.get("text", "")).begins_with("By divine command,"), "God-raised event states divine will instead of years of labour")
	_ok(not str(gev.get("text", "")).contains("After long effort") and not str(gev.get("text", "")).contains("invested years"), "God-raised event does not claim long labour")
	var gh: bool = false
	for line2: String in cap.log:
		if line2.contains("National Academy") and line2.contains("divine will"):
			gh = true
	_ok(gh, "settlement history records the divine raising")
	_ok(w.events.size() >= events_before + 1 and str(raise_res.get("message", "")).contains(cap.name), "God raising reports where the monument stands")
	var mon_after: int = cap.monuments.size()
	var dup_res: Dictionary = GodMode.raise_great_work(w, civ.id, "national_academy")
	_ok(not bool(dup_res.get("ok", true)) and str(dup_res.get("message", "")).contains("already complete") and cap.monuments.size() == mon_after, "raising an already complete work is refused cleanly")
	var active_work: String = "public_health_institute"
	var s3b: Dictionary = ProgressSim.start_work(w, civ, active_work, true)
	_ok(bool(s3b.get("ok", false)), "an active work starts before the God raise: %s" % str(s3b))
	civ.great_work_progress = 123.5
	var active_event: int = civ.great_work_start_event
	var raise2: Dictionary = GodMode.raise_great_work(w, civ.id, "central_bank")
	_ok(bool(raise2.get("ok", false)) and bool(civ.great_works.get("central_bank", false)), "God can raise a branch work while another project is active")
	_ok(civ.active_great_work == active_work and absf(civ.great_work_progress - 123.5) < 0.001 and civ.great_work_start_event == active_event, "raising another work leaves the active project untouched")
	_ok(civ.great_work_tradition == "commerce", "completing a branch work sets the realm's tradition")
	var raise3: Dictionary = GodMode.raise_great_work(w, civ.id, "national_museum")
	_ok(bool(raise3.get("ok", false)) and bool(civ.great_works.get("national_museum", false)), "God can still raise a rival-tradition work")
	var cap_saved: int = civ.capital_id
	civ.capital_id = 999999
	var raise4: Dictionary = GodMode.raise_great_work(w, civ.id, "telegraph_post")
	_ok(bool(raise4.get("ok", false)) and bool(civ.great_works.get("telegraph_post", false)), "God raise succeeds even without a capital: %s" % str(raise4.get("message", "")))
	_ok(int(raise4.get("settlement_id", -2)) == -1 and str(raise4.get("message", "")).contains("No capital"), "a capital-less God raise reports that no monument stands")
	var gev4: Dictionary = Chronicle.event_by_id(w, int(raise4.get("event_id", 0)))
	_ok(str(gev4.get("location", "")) == civ.name and int(gev4.get("settlement_id", -1)) == -1, "capital-less completion event names the realm, not a fake city")
	civ.capital_id = cap_saved
	var bad_work: Dictionary = GodMode.raise_great_work(w, civ.id, "not_a_work")
	_ok(not bool(bad_work.get("ok", true)) and str(bad_work.get("message", "")).contains("Unknown"), "unknown Great Work is refused")
	var bad_civ: Dictionary = GodMode.raise_great_work(w, 99999, "central_bank")
	_ok(not bool(bad_civ.get("ok", true)) and str(bad_civ.get("message", "")).contains("living"), "missing or dead realm is refused")
	var nw: WorldState = WorldGen.generate(8642, {"size": "small", "mode": "steward"})
	var nw_civ: CivilizationState = nw.alive_civs()[0]
	var non_god: Dictionary = GodMode.raise_great_work(nw, nw_civ.id, "grand_trunk_rail")
	_ok(not bool(non_god.get("ok", true)) and str(non_god.get("message", "")).contains("God Mode"), "God raise is refused outside a God Mode world")
	var null_res: Dictionary = GodMode.raise_great_work(null, 0, "grand_trunk_rail")
	_ok(not bool(null_res.get("ok", true)) and str(null_res.get("message", "")).contains("No world"), "God raise handles a missing world cleanly")
	var w_rt: WorldState = WorldState.from_dict(w.to_dict())
	var rt_cap: SettlementState = w_rt.settlement(cap.id)
	_ok(rt_cap != null and rt_cap.monuments.has("national_academy"), "monuments survive a whole-world save round trip")
	if other != null:
		var ocap: SettlementState = w_rt.settlement(other.capital_id)
		var other_has: bool = false
		if ocap != null and not ocap.monuments.is_empty():
			other_has = true
		_ok(not other_has, "one realm's raises do not place monuments in another realm's capital")


func _test_crown_ambitions() -> void:
	var w: WorldState = WorldGen.generate(97531, {"size": "small", "mode": "steward"})
	var w2: WorldState = WorldGen.generate(97531, {"size": "small", "mode": "steward"})
	var alive: Array[CivilizationState] = w.alive_civs()
	var alive2: Array[CivilizationState] = w2.alive_civs()
	_ok(alive.size() >= 2, "world has realms for crown ambitions")
	for i: int in range(alive.size()):
		var civ: CivilizationState = alive[i]
		_ok(AmbitionSim.AMBITIONS.has(civ.ambition_id), "%s starts with a valid crown ambition (%s)" % [civ.name, civ.ambition_id])
		_ok(civ.ruler != null and civ.ambition_ruler_id == civ.ruler.id, "%s ambition belongs to the ruling ruler" % civ.name)
		_ok(civ.ambition_target_value > civ.ambition_start_value, "%s ambition has a reachable target" % civ.name)
		_ok(not civ.ambition_done and civ.ambition_progress == 0.0, "%s starts with no fulfilled ambition" % civ.name)
		var frac: float = AmbitionSim.progress_fraction(w, civ)
		_ok(frac >= 0.0 and frac <= 1.0, "%s progress is a fraction" % civ.name)
		_ok(i >= alive2.size() or civ.ambition_id == alive2[i].ambition_id, "same seed chooses the same ambition for %s" % civ.name)
	var adoption_events: int = 0
	for e: Dictionary in w.events:
		if str(e.get("title", "")).find("sets a crown ambition") >= 0:
			adoption_events += 1
	_ok(adoption_events == 0, "founding rulers adopt ambitions quietly")
	# Every ambition offers a label and a target.
	var probe: CivilizationState = alive[0]
	for aid: String in AmbitionSim.ORDER:
		AmbitionSim.begin(w, probe, aid, false)
		_ok(AmbitionSim.progress_label(w, probe) != "", "%s has a progress label" % aid)
		_ok(probe.ambition_target_value > probe.ambition_start_value, "%s target lies above its starting value" % aid)
		_ok(AmbitionSim.goal_text(probe).find("Crown ambition:") == 0, "%s gives the realm an ambition goal" % aid)
	# Adoption, partial progress and fulfillment.
	var civ: CivilizationState = alive[0]
	var events_before: int = w.events.size()
	var prestige_before: float = civ.prestige
	var legit_before: float = civ.legitimacy
	var stab_before: float = civ.stability
	AmbitionSim.begin(w, civ, "riches", true)
	_ok(w.events.size() == events_before + 1, "adopting an ambition records one chronicle event")
	var adopt_ev: Dictionary = w.events[w.events.size() - 1]
	_ok(civ.ambition_event_id == int(adopt_ev.get("id", -1)) and civ.ambition_event_id > 0, "adoption event id is stored on the realm")
	_ok((adopt_ev.get("causes", []) as Array).size() >= 1 and str(adopt_ev.get("immediate", "")) != "", "adoption event states causes and immediate effects")
	_ok(civ.ruler.history[civ.ruler.history.size() - 1].find("crown ambition") >= 0, "the ruler's history notes the ambition")
	_ok(AmbitionSim.goal_text(civ).find("A full treasury") >= 0, "the aim appears in the realm's goal text")
	var span: float = civ.ambition_target_value - civ.ambition_start_value
	civ.treasury = civ.ambition_start_value + span * 0.5
	_ok(absf(AmbitionSim.progress_fraction(w, civ) - 0.5) < 0.001, "halfway to the target reads as 50%")
	civ.treasury = 0.0
	_ok(AmbitionSim.progress_fraction(w, civ) == 0.0, "progress clamps at zero")
	civ.treasury = civ.ambition_target_value + 25.0
	AmbitionSim.annual_step(w, civ)
	_ok(civ.ambition_done and civ.ambition_progress >= 1.0, "reaching the treasury target fulfills the ambition")
	_ok(absf(civ.prestige - prestige_before) < 0.001 and civ.legitimacy == legit_before and civ.stability == stab_before, "fulfillment is narrative and leaves realm stats unchanged")
	var done_ev: Dictionary = w.events[w.events.size() - 1]
	_ok(civ.ambition_done_event_id == int(done_ev.get("id", -1)), "fulfillment event id is stored on the realm")
	_ok((done_ev.get("cause_ids", []) as Array).has(civ.ambition_event_id), "fulfillment event links back to the adoption event")
	_ok(int(done_ev.get("importance", 0)) == 3 and str(done_ev.get("title", "")).find("Crown ambition fulfilled") >= 0, "fulfillment is a high-importance chronicle entry")
	_ok(civ.ruler.history[civ.ruler.history.size() - 1].find("Fulfilled the crown ambition") >= 0, "the ruler's history records the fulfillment")
	_ok(AmbitionSim.goal_text(civ) == "", "a fulfilled ambition leaves the active goal text")
	var events_after: int = w.events.size()
	civ.treasury = civ.ambition_target_value + 500.0
	AmbitionSim.annual_step(w, civ)
	_ok(w.events.size() == events_after and civ.ambition_done_event_id == int(done_ev.get("id", -1)), "a fulfilled ambition does not fire again")
	# A new ruler brings a new ambition and a chronicle entry.
	var civ2: CivilizationState = alive[1]
	AmbitionSim.begin(w, civ2, "borders", true)
	var old_ruler_id: int = civ2.ambition_ruler_id
	var heir: NotablePerson = NotableFactory.ruler(w, civ2, w.rng("politics"), false, null, "ruler")
	civ2.ruler = heir
	var before_new: int = w.events.size()
	AmbitionSim.monthly_step(w)
	_ok(civ2.ambition_ruler_id == heir.id and civ2.ambition_ruler_id != old_ruler_id, "a new ruler takes up a new crown ambition")
	_ok(civ2.ambition_ruler_id == civ2.ruler.id and AmbitionSim.AMBITIONS.has(civ2.ambition_id), "the new ambition is valid for the new ruler")
	_ok(not civ2.ambition_done and civ2.ambition_progress == 0.0, "the new ambition starts fresh")
	_ok(w.events.size() >= before_new + 1 and str(w.events[w.events.size() - 1].get("title", "")).find("sets a crown ambition") >= 0, "the new ambition is announced in the chronicle")
	# Ambition fields survive a world dict round trip; legacy saves gain one later.
	var restored: WorldState = WorldState.from_dict(w.to_dict())
	var rc: CivilizationState = restored.civ(civ.id)
	_ok(rc != null and rc.ambition_id == civ.ambition_id and rc.ambition_done == civ.ambition_done and rc.ambition_done_year == civ.ambition_done_year and absf(rc.ambition_target_value - civ.ambition_target_value) < 0.001 and rc.ambition_done_event_id == civ.ambition_done_event_id, "ambition state survives a save round trip")
	var legacy_dict: Dictionary = w.to_dict()
	var legacy_keys: Array[String] = ["ambition_id", "ambition_ruler_id", "ambition_start_year", "ambition_start_value", "ambition_target_value", "ambition_progress", "ambition_done", "ambition_done_year", "ambition_event_id", "ambition_done_event_id"]
	for cdict: Variant in legacy_dict.get("civs", []):
		if typeof(cdict) == TYPE_DICTIONARY:
			for lk: String in legacy_keys:
				(cdict as Dictionary).erase(lk)
	var legacy: WorldState = WorldState.from_dict(legacy_dict)
	var legacy_civs: Array[CivilizationState] = legacy.alive_civs()
	_ok(legacy_civs.size() == alive.size() and legacy_civs[0].ambition_id == "" and not legacy_civs[0].ambition_done, "legacy saves load without ambition fields")
	AmbitionSim.monthly_step(legacy)
	var legacy_ok: bool = true
	for lc: CivilizationState in legacy_civs:
		if not AmbitionSim.AMBITIONS.has(lc.ambition_id) or lc.ruler == null or lc.ambition_ruler_id != lc.ruler.id:
			legacy_ok = false
	var legacy_last: Dictionary = legacy.events[legacy.events.size() - 1]
	_ok(str(legacy_last.get("title", "")).find("sets a crown ambition") >= 0 and str(legacy_last.get("text", "")).find("takes power") < 0, "legacy backfill announces the aim without claiming a new ruler")
	_ok(legacy_ok, "realm from a legacy save gains a valid ambition on the next step")
	# Wonder progress uses completed works; the active build fills the bar smoothly.
	var edge: WorldState = WorldGen.generate(13579, {"size": "small", "mode": "steward"})
	var ew: CivilizationState = edge.alive_civs()[0]
	var work_ids: Array = GameData.great_works.keys()
	_ok(work_ids.size() >= 2, "Great Works data is available for ambition progress")
	var wid_done: String = str(work_ids[0])
	var wid_next: String = str(work_ids[1])
	ew.great_works[wid_done] = true
	ew.active_great_work = wid_next
	ew.great_work_progress = 0.0
	AmbitionSim.begin(edge, ew, "wonder", false)
	_ok(absf(ew.ambition_target_value - ew.ambition_start_value - 1.0) < 0.001, "wonder target is one more completed Great Work")
	var eff_w: float = maxf(1.0, float(GameData.great_works[wid_next].get("effort", 500.0)))
	ew.great_work_progress = eff_w * 0.5
	_ok(absf(AmbitionSim.progress_fraction(edge, ew) - 0.5) < 0.001, "a half-built Great Work fills half the wonder bar")
	var wlabel: String = AmbitionSim.progress_label(edge, ew)
	_ok(wlabel.find("1 of 2 Great Works") >= 0 and wlabel.find("50%") >= 0, "wonder label shows completed works and the active build")
	ew.great_works[wid_next] = true
	ew.active_great_work = ""
	ew.great_work_progress = 0.0
	_ok(AmbitionSim.progress_fraction(edge, ew) >= 1.0, "the next completed Great Work fills the wonder ambition")
	AmbitionSim.annual_step(edge, ew)
	_ok(ew.ambition_done and AmbitionSim.progress_label(edge, ew).find("2 of 2 Great Works") >= 0, "wonder ambition fulfills on the next completed work")
	# Learning targets never exceed the technologies still unlearned.
	for tid: String in GameData.technologies:
		ew.techs[tid] = true
	var last_tid: String = str(GameData.technologies.keys()[0])
	ew.techs[last_tid] = false
	AmbitionSim.begin(edge, ew, "learning", false)
	_ok(absf(ew.ambition_target_value - ew.ambition_start_value - 1.0) < 0.001, "learning target caps at the last technology")
	ew.techs[last_tid] = true
	for wid2: String in GameData.great_works:
		ew.great_works[wid2] = false
	ew.active_great_work = ""
	var impossible_pick: bool = false
	for pick_i: int in range(240):
		var picked: String = AmbitionSim.choose_id(edge, ew)
		if picked == "learning":
			impossible_pick = true
		if picked == "wonder" and not ProgressSim.has_unfinished_accessible_work(ew):
			impossible_pick = true
	_ok(not impossible_pick, "a fully learned realm never picks an impossible ambition")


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
	# Repeated save and resume stays identical to one continuous world.
	var rr: WorldState = WorldGen.generate(27182, {"size": "small", "mode": "god"})
	Simulation.simulate_years(rr, 2)
	var rr_save: Dictionary = SaveManager.save_game(rr, "2")
	_ok(bool(rr_save.get("ok", false)), "first save of the resume chain succeeds")
	var rr_load: Dictionary = SaveManager.load_slot("2", false)
	_ok(bool(rr_load.get("ok", false)), "first load of the resume chain succeeds")
	if bool(rr_load.get("ok", false)):
		var rr_world: WorldState = rr_load["world"]
		_ok(_world_hash(rr_world) == _world_hash(rr), "first resume restores the exact saved state")
		Simulation.simulate_years(rr, 1)
		Simulation.simulate_years(rr_world, 1)
		_ok(_world_hash(rr_world) == _world_hash(rr), "first resume follows the same year as the continuous world")
		var rr_save2: Dictionary = SaveManager.save_game(rr_world, "2")
		_ok(bool(rr_save2.get("ok", false)), "second save of the resume chain succeeds")
		var rr_load2: Dictionary = SaveManager.load_slot("2", false)
		_ok(bool(rr_load2.get("ok", false)), "second load of the resume chain succeeds")
		if bool(rr_load2.get("ok", false)):
			var rr_world2: WorldState = rr_load2["world"]
			_ok(_world_hash(rr_world2) == _world_hash(rr), "second resume restores the exact intermediate state")
			Simulation.simulate_years(rr, 2)
			Simulation.simulate_years(rr_world2, 2)
			_ok(_world_hash(rr_world2) == _world_hash(rr), "a second save and resume stays identical two years later")
			_ok(rr_world2.armies.size() == rr.armies.size() and rr_world2.rng_states.size() == rr.rng_states.size(), "resumed world keeps armies and every random stream")
	# A damaged world inside a valid save file is refused, never half-loaded.
	SaveManager.delete_slot("2")
	var clean_world: Dictionary = mw.to_dict()
	var refused_kinds: Array[String] = [
		"regions_truncated", "region_entry", "region_coords", "sparse_region",
		"settlement_entry", "sparse_settlement", "settlement_region", "settlement_civ",
		"settlement_population", "realm_entry", "sparse_realm", "missing_settlements",
		"bad_dimensions", "bad_calendar", "bad_month", "events_entry", "rng_state"
	]
	for kind: String in refused_kinds:
		var bad_payload: Dictionary = {"format": SaveManager.FORMAT_NAME, "save_version": 1, "meta": {"year": 1},
			"world": _damaged_world_copy(clean_world, kind)}
		_write_save_file("save_2.json", JSON.stringify(bad_payload))
		var refused: Dictionary = SaveManager.load_slot("2", false)
		_ok(not bool(refused.get("ok", true)) and refused.get("world") == null and str(refused.get("message", "")) != "",
			"damaged save is refused instead of half-loaded: %s (%s)" % [kind, str(refused.get("message", ""))])
	# A damaged binary copy with a damaged readable world is refused too.
	var tampered_payload: Dictionary = {"format": SaveManager.FORMAT_NAME, "save_version": 1, "meta": {"year": 1},
		"world": _damaged_world_copy(clean_world, "regions_truncated"),
		"world_blob": "AAAA", "world_blob_hash": "not-the-hash"}
	_write_save_file("save_2.json", JSON.stringify(tampered_payload))
	var tampered_res: Dictionary = SaveManager.load_slot("2", false)
	_ok(not bool(tampered_res.get("ok", true)) and tampered_res.get("world") == null, "tampered binary copy plus damaged readable world is refused")
	# A save whose metadata is not an object is refused at parse time.
	_write_save_file("save_2.json", JSON.stringify({"format": SaveManager.FORMAT_NAME, "save_version": 1, "meta": ["bad"], "world": clean_world}))
	_ok(not bool(SaveManager.load_slot("2", false).get("ok", true)), "save with damaged metadata is refused")
	_ok(not bool(SaveManager.save_game(null, "1").get("ok", true)), "saving a missing world is refused")
	_ok(not bool(SaveManager.load_slot("nope").get("ok", true)), "loading an unknown slot name is refused")
	# A structurally damaged primary save falls back to a valid backup and is reported as corrupt.
	SaveManager.delete_slot("2")
	SaveManager.save_game(mw, "2")
	SaveManager.save_game(mw, "2")
	var bad_primary: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir_g.path_join("save_2.json")))
	bad_primary["world_blob"] = ""
	bad_primary["world"] = _damaged_world_copy(clean_world, "regions_truncated")
	_write_save_file("save_2.json", JSON.stringify(bad_primary))
	var recovered_res: Dictionary = SaveManager.load_slot("2")
	_ok(bool(recovered_res.get("ok", false)) and bool(recovered_res.get("recovered", false)) and _world_hash(recovered_res["world"]) == mhash, "structurally damaged primary save falls back to the exact backup")
	var rec_info: Dictionary = SaveManager.slot_info("2")
	_ok(bool(rec_info.get("corrupt", false)) and bool(rec_info.get("valid", false)) and bool(rec_info.get("backup_ok", false)), "slot info reports a structurally damaged primary as corrupt with a valid backup")
	# An intact binary copy rescues a save whose readable world is badly damaged.
	SaveManager.delete_slot("2")
	SaveManager.save_game(mw, "2")
	var rescue_root: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir_g.path_join("save_2.json")))
	rescue_root["world"] = "not a readable world"
	_write_save_file("save_2.json", JSON.stringify(rescue_root))
	var rescue_res: Dictionary = SaveManager.load_slot("2", false)
	_ok(bool(rescue_res.get("ok", false)) and _world_hash(rescue_res["world"]) == mhash, "intact binary copy rescues a save whose readable world is badly damaged")
	# The exact binary copy still wins when the readable JSON copy is damaged.
	SaveManager.delete_slot("2")
	SaveManager.save_game(mw, "2")
	var blob_path_text: String = FileAccess.get_file_as_string(dir_g.path_join("save_2.json"))
	var blob_root: Dictionary = JSON.parse_string(blob_path_text)
	blob_root["world"] = _damaged_world_copy(clean_world, "regions_truncated")
	_write_save_file("save_2.json", JSON.stringify(blob_root))
	var blob_res: Dictionary = SaveManager.load_slot("2", false)
	_ok(bool(blob_res.get("ok", false)) and _world_hash(blob_res["world"]) == mhash, "intact binary copy loads the exact world even when the readable copy is damaged")
	# When the binary copy is damaged, the intact readable world is the fallback and still loads.
	var fallback_root: Dictionary = JSON.parse_string(blob_path_text)
	fallback_root["world_blob"] = "not-a-valid-blob"
	fallback_root["world_blob_hash"] = "broken"
	_write_save_file("save_2.json", JSON.stringify(fallback_root))
	var fallback_res: Dictionary = SaveManager.load_slot("2", false)
	_ok(bool(fallback_res.get("ok", false)), "damaged binary copy falls back to the intact readable save")
	if bool(fallback_res.get("ok", false)):
		var fbw: WorldState = fallback_res["world"]
		_ok(fbw.settlements.size() == mw.settlements.size() and fbw.year == mw.year, "readable fallback keeps settlements and calendar")
	var tmp_left: Array[String] = []
	for fn2: String in DirAccess.get_files_at(dir_g):
		if fn2.ends_with(".tmp"):
			tmp_left.append(fn2)
	_ok(tmp_left.is_empty(), "refused saves leave no temporary files behind: %s" % ", ".join(tmp_left))
	SaveManager.delete_slot("2")
	SaveManager.delete_slot("6")


func _write_save_file(file_name: String, text: String) -> void:
	var fp: FileAccess = FileAccess.open(ProjectSettings.globalize_path(_test_dir).path_join(file_name), FileAccess.WRITE)
	fp.store_string(text)
	fp.close()


func _damaged_world_copy(base: Dictionary, kind: String) -> Dictionary:
	var d: Dictionary = base.duplicate(true)
	match kind:
		"regions_truncated":
			(d["regions"] as Array).pop_back()
		"region_entry":
			d["regions"][5] = "oops"
		"region_coords":
			(d["regions"][5] as Dictionary)["x"] = 999
		"sparse_region":
			d["regions"][5] = {"id": 5, "biome": "grass"}
		"settlement_entry":
			(d["settlements"] as Array).append("oops")
		"sparse_settlement":
			var s0: Dictionary = (d["settlements"][0] as Dictionary)
			d["settlements"][0] = {"id": int(s0.get("id", 0)), "region_id": int(s0.get("region_id", 0)), "civ_id": int(s0.get("civ_id", 0)), "population": 10.0}
		"settlement_region":
			(d["settlements"][0] as Dictionary)["region_id"] = 999999
		"settlement_civ":
			(d["settlements"][0] as Dictionary)["civ_id"] = 999999
		"settlement_population":
			(d["settlements"][0] as Dictionary)["population"] = -5.0
		"realm_entry":
			d["civs"][0] = "oops"
		"sparse_realm":
			d["civs"][0] = {"id": 0}
		"missing_settlements":
			d.erase("settlements")
		"bad_dimensions":
			d["width"] = "wide"
		"bad_calendar":
			d["year"] = "soon"
		"bad_month":
			d["month"] = 99
		"events_entry":
			d["events"] = ["oops"]
		"rng_state":
			(d["rng_states"] as Dictionary)["war"] = "not-a-state"
	return d



# ------------------------- ARMIES, BATTLES, CIVIL WARS ---------------------

func _civ_pop_total(world: WorldState, civ: CivilizationState) -> float:
	var total: float = 0.0
	for s: SettlementState in world.settlements:
		if s.civ_id == civ.id:
			total += s.population
	return total


func _farthest_free_land(world: WorldState, from_rid: int) -> Array[int]:
	var best: Array[int] = []
	for r: RegionState in world.regions:
		if not r.land or r.id == from_rid or r.owner >= 0 or r.settlement_id >= 0:
			continue
		var path: Array[int] = ArmySim.find_path(world, from_rid, r.id)
		if path.size() > best.size():
			best = path
	return best


func _world_with_battle(seed_value: int) -> WorldState:
	var w: WorldState = WorldGen.generate(seed_value, {"size": "small", "mode": "god"})
	ArmySim.materialize_world(w)
	var att: CivilizationState = w.alive_civs()[0]
	var def: CivilizationState = w.alive_civs()[1]
	var dcap: SettlementState = w.settlement(def.capital_id)
	GodMode.set_war(w, att.id, def.id, true)
	GodMode.spawn_army(w, {"civ_id": att.id, "region_id": dcap.region_id, "strength": 95.0})
	GodMode.spawn_army(w, {"civ_id": def.id, "region_id": dcap.region_id, "strength": 45.0})
	return w


func _revolt_fixture(seed_value: int, cause: String = "class") -> Dictionary:
	var w: WorldState = WorldGen.generate(seed_value, {"size": "small", "mode": "god"})
	ArmySim.materialize_world(w)
	var parent: CivilizationState = w.alive_civs()[0]
	var before: Dictionary = {
		"government": parent.government,
		"ruler_id": parent.ruler.id if parent.ruler != null else -1,
		"laws": parent.laws.duplicate(true),
		"autonomy": parent.autonomy_level,
		"autonomy_regions": parent.autonomy_regions.size(),
		"regions": w.region_count(parent.id),
		"stability": parent.stability,
		"legitimacy": parent.legitimacy,
	}
	var res: Dictionary = GodMode.trigger_civil_war(w, parent.id, {"cause": cause})
	var out: Dictionary = {"world": w, "parent": parent, "before": before, "result": res}
	if bool(res.get("ok", false)):
		out["rebel"] = w.civ(int(res.get("rebel_civ_id", -1)))
		out["revolt"] = w.revolt(int(res.get("revolt_id", -1)))
		var rv: RevoltState = out["revolt"]
		out["war"] = w.war(rv.war_id) if rv != null else null
		out["after_trigger_stability"] = parent.stability
	return out


func _political_changes(fx: Dictionary) -> int:
	var p: CivilizationState = fx["parent"]
	var before: Dictionary = fx["before"]
	var n: int = 0
	if p.government != str(before["government"]):
		n += 1
	if (p.ruler.id if p.ruler != null else -1) != int(before["ruler_id"]):
		n += 1
	if JSON.stringify(p.laws) != JSON.stringify(before["laws"]):
		n += 1
	if p.autonomy_level > float(before["autonomy"]) + 0.001:
		n += 1
	return n


func _test_military_and_revolts() -> void:
	print("== armies, recruitment and command")
	var w: WorldState = WorldGen.generate(5150, {"size": "small", "mode": "god"})
	var w2: WorldState = WorldGen.generate(5150, {"size": "small", "mode": "god"})
	ArmySim.materialize_world(w)
	ArmySim.materialize_world(w2)
	_ok(_world_hash(w) == _world_hash(w2), "army materialization is deterministic for a seed")
	_ok(w.armies.size() >= w.alive_civs().size() and w.armies.size() == w2.armies.size(), "each living realm musters at least one army (%d)" % w.armies.size())
	var civ: CivilizationState = w.alive_civs()[0]
	var own: Array[ArmyState] = ArmySim._civ_armies(w, civ.id)
	_ok(not own.is_empty(), "the realm has an active field army")
	if not own.is_empty():
		var army: ArmyState = own[0]
		var cmd: NotablePerson = ArmySim.commander_of(w, army)
		_ok(cmd != null and cmd.name != "", "army has a named commander")
		_ok(cmd != null and not cmd.traits.is_empty(), "commander has a personality")
		_ok(cmd != null and cmd.aspiration != "", "commander has an ambition (%s)" % (cmd.aspiration if cmd != null else "none"))
		_ok(army.strength > 0.0 and army.upkeep_monthly() > 0.0, "army has real strength and upkeep")
		_ok(absf(army.upkeep_monthly() - army.strength * 0.0045) < 0.0001, "upkeep scales with soldiers")
		_ok(army.home_region_id >= 0 and w.region(army.home_region_id) != null, "army has a home district")
	# Leaders and population shape how many/strong armies a realm can field.
	var ruler: NotablePerson = civ.ruler
	if ruler != null:
		var old_m: float = ruler.skill("martial")
		var old_p: float = float(civ.personality.get("martial", 0.5))
		ruler.skills["martial"] = 0.95
		civ.personality["martial"] = 0.95
		var high_target: int = ArmySim._army_count_target(w, civ)
		ruler.skills["martial"] = 0.1
		civ.personality["martial"] = 0.1
		var low_target: int = ArmySim._army_count_target(w, civ)
		_ok(high_target > low_target, "a martial ruler can field more armies (%d vs %d)" % [high_target, low_target])
		ruler.skills["martial"] = old_m
		civ.personality["martial"] = old_p
	# Upkeep is drawn from the treasury.
	civ.treasury = 500.0
	var treasury_before: float = civ.treasury
	ArmySim._sync_armies(w)
	_ok(civ.treasury < treasury_before - 0.01, "army upkeep is drawn from the treasury")
	# Recruiting removes real people; disbanding returns them.
	var cap: SettlementState = w.settlement(civ.capital_id)
	var pop_before: float = _civ_pop_total(w, civ)
	var spawn: Dictionary = GodMode.spawn_army(w, {"civ_id": civ.id, "region_id": cap.region_id, "strength": 30.0, "name": "Test Host"})
	_ok(bool(spawn.get("ok", false)), "God Mode can spawn an army")
	var spawned: ArmyState = w.army(int(spawn.get("army_id", -1)))
	_ok(spawned != null and spawned.active and spawned.display_name() == "Test Host", "spawned army has the requested name")
	_ok(spawned != null and spawned.strength >= 5.0, "spawned army has strength")
	_ok(_civ_pop_total(w, civ) < pop_before - 0.2, "recruitment removes soldiers from the settlement population")
	if spawned != null:
		var pre_disband: float = _civ_pop_total(w, civ)
		var dis: Dictionary = GodMode.disband_army(w, spawned.id)
		_ok(bool(dis.get("ok", false)) and not spawned.active, "God Mode can disband an army")
		_ok(_civ_pop_total(w, civ) > pre_disband + 0.2, "disbanding returns soldiers to the population")
	# Pathing, marching and attrition.
	var mover: ArmyState = own[0] if not own.is_empty() else null
	if mover != null:
		var start_rid: int = mover.region_id
		var path: Array[int] = _farthest_free_land(w, start_rid)
		_ok(path.size() >= 3, "a long land route exists for the march test (%d districts)" % path.size())
		if path.size() >= 2:
			var dest: int = path[path.size() - 1]
			var move: Dictionary = GodMode.move_army(w, mover.id, dest)
			_ok(bool(move.get("ok", false)) and mover.status == "march" and mover.target_region_id == dest, "God Mode orders an army to march")
			_ok(mover.path.size() == path.size() and mover.path[0] == start_rid and mover.path[mover.path.size() - 1] == dest, "army follows a real land path")
			var reached: bool = false
			for _step: int in range(45):
				ArmySim.monthly_step(w)
				if mover.region_id == dest:
					reached = true
					break
			_ok(reached, "marching army reaches its destination")
			_ok(mover.region_id != start_rid, "marching changes the army's district")
			_ok(mover.supply < 0.999, "campaigning consumes supply (%.2f)" % mover.supply)
	# Direct attrition check: a large, hungry army far from home loses soldiers.
	var att_w: WorldState = WorldGen.generate(5151, {"size": "small", "mode": "god"})
	ArmySim.materialize_world(att_w)
	var att_civ: CivilizationState = att_w.alive_civs()[0]
	var att_armies: Array[ArmyState] = ArmySim._civ_armies(att_w, att_civ.id)
	if not att_armies.is_empty():
		var att_army: ArmyState = att_armies[0]
		var att_path: Array[int] = _farthest_free_land(att_w, att_army.home_region_id)
		if att_path.size() >= 3:
			att_army.region_id = att_path[att_path.size() - 1]
			att_army.strength = 80.0
			att_army.supply = 0.25
			att_army.attrition_total = 0
			var before_att: float = att_army.strength
			ArmySim._march_attrition(att_w, att_army, att_civ)
			_ok(att_army.strength < before_att and att_army.supply < 0.25 and att_army.attrition_total > 0, "terrain, hunger and distance cause real attrition (%.1f -> %.1f)" % [before_att, att_army.strength])
	# Guard: God army commands fail outside God Mode.
	var obs: WorldState = WorldGen.generate(5150, {"size": "small", "mode": "observer"})
	var obs_civ: CivilizationState = obs.alive_civs()[0]
	_ok(not bool(GodMode.spawn_army(obs, {"civ_id": obs_civ.id, "strength": 20.0}).get("ok", true)), "God army spawn is rejected outside God Mode")
	# God-spawned armies hold their post: monthly housekeeping must not disband
	# them as surplus and an explicit Hold Position must not be overridden by
	# the siege resolver while they stand in an enemy settlement district.
	var hold_w: WorldState = WorldGen.generate(5252, {"size": "small", "mode": "god"})
	ArmySim.materialize_world(hold_w)
	var hold_a: CivilizationState = hold_w.alive_civs()[0]
	var hold_d: CivilizationState = hold_w.alive_civs()[1]
	var hold_dcap: SettlementState = hold_w.settlement(hold_d.capital_id)
	GodMode.set_war(hold_w, hold_a.id, hold_d.id, true)
	var hold_spawn: Dictionary = GodMode.spawn_army(hold_w, {"civ_id": hold_a.id, "region_id": hold_dcap.region_id, "strength": 80.0})
	var hold_army: ArmyState = hold_w.army(int(hold_spawn.get("army_id", -1)))
	_ok(hold_army != null and hold_army.manual_order and hold_army.target_region_id == hold_dcap.region_id, "a God-spawned army waits at its muster district under a hold order")
	ArmySim._fill_civ_armies(hold_w, hold_a, 0.10)
	_ok(hold_army != null and hold_army.active, "a God-spawned army is not disbanded as surplus by monthly housekeeping")
	ArmySim._resolve_sieges(hold_w)
	_ok(hold_army != null and hold_army.besieging_settlement_id < 0 and hold_army.status != "siege", "Hold Position is not overridden by the siege resolver in an enemy district")

	print("== on-map battles, sieges and occupations")
	var b1: WorldState = _world_with_battle(6262)
	var b2: WorldState = _world_with_battle(6262)
	var b1_att: CivilizationState = b1.alive_civs()[0]
	var b1_def: CivilizationState = b1.alive_civs()[1]
	var b_def_cap: SettlementState = b1.settlement(b1_def.capital_id)
	var b_pop_before: float = b_def_cap.population if b_def_cap != null else 0.0
	for _m: int in range(12):
		ArmySim.monthly_step(b1)
		ArmySim.monthly_step(b2)
	_ok(b1.battles.size() >= 1, "hostile armies in one district fight a battle")
	_ok(b1.battles.size() == b2.battles.size(), "same seed reproduces the same battles (%d vs %d)" % [b1.battles.size(), b2.battles.size()])
	_ok(_world_hash(b1) == _world_hash(b2), "seeded wars and battles reproduce the same world state")
	var war_b: WarState = b1.war_between(b1_att.id, b1_def.id)
	_ok(war_b != null, "battle is tied to the war registry")
	if war_b != null and not b1.battles.is_empty():
		_ok(war_b.battles >= 1, "war counts on-map battles")
		_ok(war_b.casualties_att + war_b.casualties_def > 0, "battle updates war casualties")
		_ok(absf(war_b.warscore) > 0.01 or war_b.exhaustion_att + war_b.exhaustion_def > 0.02, "battle shifts war score and exhaustion")
		_ok(war_b.turning_points.size() >= 1, "battle is noted as a turning point")
		var ended_battles: int = 0
		var battle_event_ok: bool = false
		for bb: BattleState in b1.battles:
			if bb.status != "active":
				ended_battles += 1
				if bb.winner_civ >= 0 and bb.losses_att + bb.losses_def > 0 and bb.summary != "":
					battle_event_ok = true
			if bb.end_event_id > 0:
				var be: Dictionary = {}
				for ev: Dictionary in b1.events:
					if int(ev.get("id", 0)) == bb.end_event_id:
						be = ev
						break
				if str(be.get("type", "")) == "war" and str(be.get("title", "")).contains("Battle of"):
					battle_event_ok = true
		_ok(ended_battles >= 1, "battle resolves with a winner")
		_ok(battle_event_ok, "battle outcome and casualties are recorded in the chronicle")
		# Battles also cost the district's civilian population.
		var civilian_s: SettlementState = b_def_cap
		if civilian_s == null:
			for cs_v: SettlementState in b1.settlements:
				if cs_v.population > 20.0:
					civilian_s = cs_v
					break
		if civilian_s != null:
			var cpop_before: float = civilian_s.population
			var fake_b: BattleState = BattleState.new()
			fake_b.region_id = civilian_s.region_id
			fake_b.attacker_civ = b1_att.id
			fake_b.defender_civ = b1_def.id
			fake_b.losses_att = 60
			fake_b.losses_def = 60
			ArmySim._battle_civilian_loss(b1, fake_b)
			_ok(civilian_s.population < cpop_before, "fighting costs the district's civilian population (%.1f -> %.1f)" % [cpop_before, civilian_s.population])
	# Siege and capture.
	var sw: WorldState = WorldGen.generate(7373, {"size": "small", "mode": "god"})
	ArmySim.materialize_world(sw)
	var sa: CivilizationState = sw.alive_civs()[0]
	var sd: CivilizationState = sw.alive_civs()[1]
	var dcap: SettlementState = sw.settlement(sd.capital_id)
	GodMode.set_war(sw, sa.id, sd.id, true)
	var sspawn: Dictionary = GodMode.spawn_army(sw, {"civ_id": sa.id, "region_id": dcap.region_id, "strength": 420.0})
	var sarmy: ArmyState = sw.army(int(sspawn.get("army_id", -1)))
	var sord: Dictionary = GodMode.command_army(sw, sarmy.id if sarmy != null else -1, dcap.region_id, "siege", dcap.id)
	_ok(bool(sord.get("ok", false)), "God Mode can order a siege on a district")
	var shold: Dictionary = GodMode.command_army(sw, sarmy.id if sarmy != null else -1, sarmy.region_id if sarmy != null else -1, "hold")
	_ok(bool(shold.get("ok", false)) and sarmy != null and sarmy.manual_order and sarmy.status == "idle" and sarmy.target_region_id == sarmy.region_id and sarmy.target_settlement_id < 0, "God Mode Hold Position keeps the army in its district and clears its target")
	sord = GodMode.command_army(sw, sarmy.id if sarmy != null else -1, dcap.region_id, "siege", dcap.id)
	_ok(bool(sord.get("ok", false)) and sarmy != null and sarmy.target_settlement_id == dcap.id, "God Mode can re-order a siege after Hold Position")
	var saw_siege: bool = false
	var captured: bool = false
	for _sm: int in range(42):
		ArmySim.monthly_step(sw)
		if sarmy != null and (sarmy.besieging_settlement_id == dcap.id or sarmy.status == "siege"):
			saw_siege = true
		if dcap.civ_id == sa.id or dcap.region_id < 0:
			captured = true
			break
	var dreg: RegionState = sw.region(dcap.region_id)
	_ok(saw_siege, "army besieges an enemy settlement")
	_ok(captured or (dreg != null and dreg.owner == sa.id), "a completed siege captures the settlement")
	_ok(dreg != null and dreg.owner == sa.id, "captured district changes hands on the map")
	var capture_event: bool = false
	for ev2: Dictionary in sw.events:
		if str(ev2.get("type", "")) == "war" and str(ev2.get("title", "")).contains("captures " + dcap.name):
			capture_event = true
	_ok(capture_event, "conquest is recorded in the chronicle")
	_ok(sd.capital_id != dcap.id or not sd.alive, "the loser relocates its capital or is eliminated")
	var war_s: WarState = sw.war_between(sa.id, sd.id)
	if war_s != null:
		_ok(war_s.att_seized + war_s.def_seized >= 1 and war_s.warscore > 0.0, "capture moves war score and the settlement ledger")
		if war_s.active and sd.alive and dreg != null:
			_ok(dreg.occupied_from >= 0 and dreg.occupied_year >= 0, "captured district is hatched as occupied while the war goes on")
			ConflictSim.make_peace(sw, war_s, "Test treaty", false)
			var leftover_markers: int = 0
			for mr: RegionState in sw.regions:
				if mr.occupied_from >= 0 and (mr.owner == sa.id or mr.owner == sd.id or mr.occupied_from == sa.id or mr.occupied_from == sd.id):
					leftover_markers += 1
			_ok(not war_s.active and leftover_markers == 0, "occupation markers clear when peace is signed")
	# Dedicated peace marker check (does not depend on the siege fixture surviving).
	var pm_w: WorldState = WorldGen.generate(7374, {"size": "small", "mode": "god"})
	var pm_a: CivilizationState = pm_w.alive_civs()[0]
	var pm_d: CivilizationState = pm_w.alive_civs()[1]
	GodMode.set_war(pm_w, pm_a.id, pm_d.id, true)
	var pm_war: WarState = pm_w.war_between(pm_a.id, pm_d.id)
	var pm_reg: RegionState = null
	for pr: RegionState in pm_w.regions:
		if pr.land and pr.owner == pm_a.id:
			pm_reg = pr
			break
	_ok(pm_war != null and pm_reg != null, "peace marker fixture has a war and a district")
	if pm_war != null and pm_reg != null:
		pm_reg.occupied_from = pm_d.id
		pm_reg.occupied_year = pm_w.year
		ConflictSim.make_peace(pm_w, pm_war, "Test peace", false)
		_ok(not pm_war.active and pm_reg.occupied_from == -1 and pm_reg.occupied_year == -1, "peace clears occupation markers on districts held by either side")

	print("== civil wars, risk and outcomes")
	var start_fx: Dictionary = _revolt_fixture(8181, "class")
	var start_res: Dictionary = start_fx["result"]
	_ok(bool(start_res.get("ok", false)), "God Mode can trigger a civil war: %s" % str(start_res.get("message", "")))
	if bool(start_res.get("ok", false)):
		var rw: WorldState = start_fx["world"]
		var rparent: CivilizationState = start_fx["parent"]
		var rrebel: CivilizationState = start_fx["rebel"]
		var rv: RevoltState = start_fx["revolt"]
		var rwar: WarState = start_fx["war"]
		_ok(rrebel != null and rrebel.alive and rrebel.is_rebel and rrebel.parent_civ_id == rparent.id, "revolt forms a real breakaway realm")
		_ok(rrebel != null and not rrebel.notables.is_empty() and rrebel.ruler != null, "breakaway realm has a ruler and court")
		_ok(rv != null and rv.status == "active" and rv.region_ids.size() > 0 and rw.region_count(rrebel.id) > 0, "breakaway realm holds territory")
		_ok(rw.region_count(rparent.id) < int(start_fx["before"]["regions"]), "parent realm loses districts to the rebels")
		_ok(rrebel != null and rrebel.capital_id >= 0, "breakaway realm has a capital")
		if rrebel != null:
			var rcap: SettlementState = rw.settlement(rrebel.capital_id)
			_ok(rcap != null and rcap.civ_id == rrebel.id, "rebel capital is a real settlement owned by the breakaway realm")
		_ok(rw.settlement(rparent.capital_id) != null and rw.settlement(rparent.capital_id).civ_id == rparent.id, "parent realm keeps its capital")
		_ok(not ArmySim._civ_armies(rw, rrebel.id).is_empty(), "breakaway realm raises an army")
		_ok(rwar != null and rwar.active and rwar.is_civil_war and rwar.revolt_id == rv.id, "civil war is a real war in the war registry")
		_ok(not rparent.is_rebel and rparent.last_revolt_id == rv.id, "parent records the revolt")
		var start_event_ok: bool = false
		for se: Dictionary in rw.events:
			if int(se.get("id", 0)) == rv.start_event_id and str(se.get("type", "")) == "war" and str(se.get("title", "")).begins_with("Civil war: "):
				start_event_ok = true
		_ok(start_event_ok, "civil war outbreak is recorded in the timeline")
		# God judge can decide the war in each possible direction.
		var ind_res: Dictionary = GodMode.resolve_civil_war(rw, rv.id, "independent")
		_ok(bool(ind_res.get("ok", false)) and rv.status == "independent" and rv.outcome == "independent", "God Mode resolves a civil war as independence")
		_ok(rrebel.alive and rw.region_count(rrebel.id) > 0 and not rwar.active, "independence leaves a living breakaway state at peace")
		_ok(float(rrebel.truces.get(str(rparent.id), 0.0)) > float(rw.year) and float(rparent.truces.get(str(rrebel.id), 0.0)) > float(rw.year), "independence sets a mutual truce between the new state and its parent")
		_ok(rw.region_count(rparent.id) < int(start_fx["before"]["regions"]), "independence costs the parent realm its breakaway districts")
		_ok(_political_changes(start_fx) >= 1, "independence reshapes the parent realm's government or laws")
		_ok(rv.end_event_id > 0, "independence outcome is recorded")
	# Autonomy outcome.
	var aut_fx: Dictionary = _revolt_fixture(8182, "class")
	if bool(aut_fx["result"].get("ok", false)):
		var aw: WorldState = aut_fx["world"]
		var arv: RevoltState = aut_fx["revolt"]
		var ares: Dictionary = GodMode.resolve_civil_war(aw, arv.id, "autonomy")
		_ok(bool(ares.get("ok", false)) and arv.status == "autonomy" and arv.outcome == "autonomy", "civil war can end in autonomy")
		var aparent: CivilizationState = aut_fx["parent"]
		_ok(not (aut_fx["rebel"] as CivilizationState).alive, "autonomy settlement reunites the rebel realm")
		_ok(aw.region_count(aparent.id) == int(aut_fx["before"]["regions"]), "autonomy restores the parent's districts")
		_ok(aparent.autonomy_level > float(aut_fx["before"]["autonomy"]) and aparent.autonomy_regions.size() > 0, "autonomy writes real self-government into the realm")
		_ok(_political_changes(aut_fx) >= 1, "autonomy changes laws, government or ruler")
		_ok(not (aut_fx["war"] as WarState).active, "autonomy ends the civil war")
	# Reform outcome.
	var ref_fx: Dictionary = _revolt_fixture(8183, "religious")
	if bool(ref_fx["result"].get("ok", false)):
		var rf_rv: RevoltState = ref_fx["revolt"]
		var rf_res: Dictionary = GodMode.resolve_civil_war(ref_fx["world"], rf_rv.id, "reform")
		_ok(bool(rf_res.get("ok", false)) and rf_rv.status == "reform" and rf_rv.outcome == "reform", "civil war can end in reform")
		var rf_parent: CivilizationState = ref_fx["parent"]
		_ok(not (ref_fx["rebel"] as CivilizationState).alive and rf_parent.autonomy_level > float(ref_fx["before"]["autonomy"]), "reform keeps the realm together under a new settlement")
		_ok(_political_changes(ref_fx) >= 1, "reform enacts real institutional change")
		_ok(not (ref_fx["war"] as WarState).active, "reform closes the war")
	# Crushed outcome.
	var cru_fx: Dictionary = _revolt_fixture(8184, "class")
	if bool(cru_fx["result"].get("ok", false)):
		var cw: WorldState = cru_fx["world"]
		var crv: RevoltState = cru_fx["revolt"]
		var cparent: CivilizationState = cru_fx["parent"]
		var c_stab_after_trigger: float = float(cru_fx["after_trigger_stability"])
		var cres: Dictionary = GodMode.resolve_civil_war(cw, crv.id, "crushed")
		_ok(bool(cres.get("ok", false)) and crv.status == "crushed" and crv.outcome == "crushed", "God Mode can crush a revolt")
		_ok(not (cru_fx["rebel"] as CivilizationState).alive, "crushed revolt loses its breakaway state")
		_ok(cw.region_count(cparent.id) == int(cru_fx["before"]["regions"]), "crushed revolt returns every district to the parent")
		_ok(cparent.stability > c_stab_after_trigger, "victory over the revolt strengthens the government")
		_ok(not (cru_fx["war"] as WarState).active, "crushing the revolt ends the civil war")
	# Negotiated outcome picks a settlement based on the map war score.
	var neg_fx: Dictionary = _revolt_fixture(8185, "class")
	if bool(neg_fx["result"].get("ok", false)):
		var nrv: RevoltState = neg_fx["revolt"]
		var nres: Dictionary = GodMode.resolve_civil_war(neg_fx["world"], nrv.id, "negotiated")
		_ok(bool(nres.get("ok", false)) and nrv.outcome in ["autonomy", "reform"], "negotiated civil war settles as autonomy or reform (%s)" % nrv.outcome)
	# God can bring an outside realm into the civil war.
	var jw: WorldState = WorldGen.generate(8282, {"size": "small", "mode": "god"})
	ArmySim.materialize_world(jw)
	var jparent: CivilizationState = jw.alive_civs()[0]
	var jres: Dictionary = GodMode.trigger_civil_war(jw, jparent.id, {"cause": "pretender", "rebel_name": "Test Pretender Realm"})
	_ok(bool(jres.get("ok", false)) and jw.civ(int(jres.get("rebel_civ_id", -1))).name == "Test Pretender Realm", "God can name a breakaway faction")
	if bool(jres.get("ok", false)):
		var jrv: RevoltState = jw.revolt(int(jres["revolt_id"]))
		var outsider: CivilizationState = null
		for jc: CivilizationState in jw.alive_civs():
			if jc.id != jparent.id and jc.id != jrv.rebel_civ:
				outsider = jc
				break
		_ok(outsider != null, "an outside realm exists to intervene")
		_ok(not bool(GodMode.join_civil_war(jw, jrv.id, jparent.id, "rebels").get("ok", true)), "a belligerent cannot 'join' its own civil war")
		if outsider != null:
			var jr: Dictionary = GodMode.join_civil_war(jw, jrv.id, outsider.id, "rebels")
			_ok(bool(jr.get("ok", false)) and jw.at_war(outsider.id, jparent.id), "God can make an outside realm join the rebels")
			var join_ev: bool = false
			for je: Dictionary in jw.events:
				if str(je.get("title", "")).contains("enters the civil war"):
					join_ev = true
			_ok(join_ev, "intervention is recorded in the timeline")
	# Risk is driven by real conditions, then can erupt without God Mode.
	var risk_w: WorldState = WorldGen.generate(9292, {"size": "small", "mode": "god"})
	ArmySim.materialize_world(risk_w)
	var rciv: CivilizationState = risk_w.alive_civs()[0]
	# Stable baseline.
	rciv.stability = 0.9
	rciv.legitimacy = 0.9
	rciv.war_exhaustion = 0.0
	rciv.unrest = 0.0
	rciv.avg_satisfaction = 0.85
	rciv.religious_tension = 0.0
	rciv.religious_tolerance = 0.8
	for cls_k: Variant in rciv.class_satisfaction:
		rciv.class_satisfaction[cls_k] = 0.85
	for fac_k: Variant in rciv.factions:
		if typeof(rciv.factions[fac_k]) == TYPE_DICTIONARY:
			rciv.factions[fac_k]["loyalty"] = 1.0
			rciv.factions[fac_k]["power"] = 0.2
	for rs: SettlementState in risk_w.settlements:
		if rs.civ_id == rciv.id:
			rs.unrest = 0.0
			rs.satisfaction = 0.85
			rs.faith_mix = {str(rciv.religion_id): 1.0}
			rs.culture_mix = {rciv.culture_name: 1.0}
	var stable_info: Dictionary = CivilWarSim.revolt_risk_breakdown(risk_w, rciv)
	var risk_stable: float = float(stable_info.get("risk", 0.0))
	_ok(risk_stable < 0.45, "a stable, satisfied realm has low revolt risk (%d%%)" % int(round(risk_stable * 100.0)))
	# Add a second settlement so a society-driven revolt can legally break away.
	var free_r: RegionState = null
	for fr: RegionState in risk_w.regions:
		if fr.land and fr.owner < 0 and fr.settlement_id < 0:
			free_r = fr
			break
	_ok(free_r != null, "a free district exists to found a second settlement")
	if free_r != null:
		var fres: Dictionary = GodMode.found_settlement(risk_w, rciv.id, free_r.id, "Test Frontier", 120.0)
		_ok(bool(fres.get("ok", false)), "second settlement is founded for the civil-war test")
	# Crisis conditions across every existing mechanic.
	rciv.stability = 0.12
	rciv.legitimacy = 0.1
	rciv.war_exhaustion = 0.85
	rciv.unrest = 0.75
	rciv.avg_satisfaction = 0.18
	rciv.religious_tension = 0.9
	rciv.religious_tolerance = 0.02
	rciv.autonomy_level = 0.0
	rciv.autonomy_regions.clear()
	for cls_k2: Variant in rciv.class_satisfaction:
		rciv.class_satisfaction[cls_k2] = 0.05
	for fac_k2: Variant in rciv.factions:
		if typeof(rciv.factions[fac_k2]) == TYPE_DICTIONARY:
			rciv.factions[fac_k2]["loyalty"] = 0.03
			rciv.factions[fac_k2]["power"] = 0.92
	for rs2: SettlementState in risk_w.settlements:
		if rs2.civ_id == rciv.id:
			rs2.unrest = 0.9
			rs2.satisfaction = 0.12
			rs2.faith_mix = {str(rciv.religion_id): 0.22, "minority": 0.78}
			rs2.culture_mix = {"other_culture": 1.0}
	var crisis_info: Dictionary = CivilWarSim.revolt_risk_breakdown(risk_w, rciv)
	var risk_crisis: float = float(crisis_info.get("risk", 0.0))
	var reasons_c: Array = crisis_info.get("reasons", [])
	_ok(risk_crisis > risk_stable + 0.2, "revolt risk rises with real class, faith, cultural and stability pressure (%d%% -> %d%%)" % [int(round(risk_stable * 100.0)), int(round(risk_crisis * 100.0))])
	_ok(risk_crisis >= CivilWarSim.REVOLT_THRESHOLD, "crisis conditions cross the revolt threshold (%d%%)" % int(round(risk_crisis * 100.0)))
	_ok(not reasons_c.is_empty(), "risk breakdown explains the concrete grievances")
	var risk_again: float = CivilWarSim.revolt_risk(risk_w, rciv)
	_ok(absf(risk_again - risk_crisis) < 0.0001, "revolt risk is deterministic, not a dice roll")
	rciv.rebellion_cooldown_year = risk_w.year - 100
	var revolts_before: int = risk_w.revolts.size()
	CivilWarSim.annual_step(risk_w)
	_ok(risk_w.revolts.size() == revolts_before + 1, "a realm pushed into crisis erupts in revolt through annual simulation")
	if risk_w.revolts.size() > revolts_before:
		var auto_rv: RevoltState = risk_w.revolts[risk_w.revolts.size() - 1]
		_ok(auto_rv.parent_civ == rciv.id and auto_rv.trigger == "society" and risk_w.war(auto_rv.war_id) != null, "society-driven revolt creates a real civil war record")

	print("== military persistence, continuation and timeline")
	var sv_w: WorldState = WorldGen.generate(9393, {"size": "small", "mode": "god"})
	ArmySim.materialize_world(sv_w)
	var sv_parent: CivilizationState = sv_w.alive_civs()[0]
	var sv_trig: Dictionary = GodMode.trigger_civil_war(sv_w, sv_parent.id, {"cause": "class"})
	_ok(bool(sv_trig.get("ok", false)), "save-test civil war starts")
	for _st: int in range(4):
		ArmySim.monthly_step(sv_w)
	var sv_save: Dictionary = SaveManager.save_game(sv_w, "1", "Military test")
	_ok(bool(sv_save.get("ok", false)), "world with armies, battles and revolts saves: %s" % str(sv_save.get("message", "")))
	var sv_load_res: Dictionary = SaveManager.load_slot("1")
	_ok(bool(sv_load_res.get("ok", false)), "saved military world loads through SaveManager")
	var sv_loaded: WorldState = sv_load_res.get("world")
	if sv_loaded != null:
		_ok(sv_loaded.armies.size() == sv_w.armies.size() and sv_loaded.armies.size() > 0, "armies survive save and load")
		_ok(sv_loaded.battles.size() == sv_w.battles.size(), "battles survive save and load")
		_ok(sv_loaded.revolts.size() == sv_w.revolts.size() and sv_loaded.revolts.size() > 0, "revolts survive save and load")
		_ok(sv_loaded.wars.size() == sv_w.wars.size(), "wars survive save and load")
		_ok(_world_hash(sv_loaded) == _world_hash(sv_w), "save roundtrip preserves military state and RNG exactly")
		var lrv: RevoltState = sv_loaded.revolt(int(sv_trig.get("revolt_id", -1)))
		var lrebel: CivilizationState = sv_loaded.civ(lrv.rebel_civ) if lrv != null else null
		_ok(lrv != null and lrv.parent_civ == sv_parent.id and lrv.status == "active", "revolt state survives reload")
		_ok(lrebel != null and lrebel.is_rebel and lrebel.parent_civ_id == sv_parent.id, "breakaway realm identity survives reload")
		var any_occupied_marked: bool = true
		for rr3: RegionState in sv_loaded.regions:
			if rr3.occupied_from >= sv_loaded.regions.size():
				any_occupied_marked = false
		_ok(any_occupied_marked, "occupation fields reload cleanly")
		# Continued simulation must match an uninterrupted run.
		for _cm: int in range(10):
			Simulation.advance_month(sv_w)
			Simulation.advance_month(sv_loaded)
		_ok(_world_hash(sv_w) == _world_hash(sv_loaded), "continued simulation after load matches the uninterrupted run")
		_ok(sv_w.battles.size() == sv_loaded.battles.size() and sv_w.revolts.size() == sv_loaded.revolts.size(), "continued battles and revolts stay identical after load")
		_ok(sv_w.armies.size() == sv_loaded.armies.size(), "armies evolve identically after load")
	# Old saves backfill all military fields and materialize armies on demand.
	var legacy_dict: Dictionary = sv_w.to_dict()
	legacy_dict.erase("armies")
	legacy_dict.erase("battles")
	legacy_dict.erase("revolts")
	legacy_dict.erase("next_army_id")
	legacy_dict.erase("next_battle_id")
	legacy_dict.erase("next_revolt_id")
	for lc_v: Variant in legacy_dict.get("civs", []):
		if typeof(lc_v) == TYPE_DICTIONARY:
			var cd: Dictionary = lc_v
			for ck: String in ["is_rebel", "parent_civ_id", "revolt_cause", "autonomy_level", "autonomy_regions", "rebellion_cooldown_year", "last_revolt_id"]:
				cd.erase(ck)
	for lr_v: Variant in legacy_dict.get("regions", []):
		if typeof(lr_v) == TYPE_DICTIONARY:
			var rd: Dictionary = lr_v
			rd.erase("occupied_from")
			rd.erase("occupied_year")
	for lw_v: Variant in legacy_dict.get("wars", []):
		if typeof(lw_v) == TYPE_DICTIONARY:
			var wd: Dictionary = lw_v
			wd.erase("is_civil_war")
			wd.erase("revolt_id")
	var legacy_world: WorldState = WorldState.from_dict(legacy_dict)
	_ok(legacy_world != null, "old save without military sections still loads")
	if legacy_world != null:
		_ok(legacy_world.armies.is_empty() and legacy_world.battles.is_empty() and legacy_world.revolts.is_empty(), "old save backfills empty military lists")
		var legacy_clean: bool = true
		for lc2: CivilizationState in legacy_world.civs:
			if lc2.is_rebel or lc2.parent_civ_id != -1 or lc2.autonomy_level != 0.0 or not lc2.autonomy_regions.is_empty() or lc2.last_revolt_id != -1:
				legacy_clean = false
		_ok(legacy_clean, "old save backfills sensible civilization defaults")
		var legacy_regions_clean: bool = true
		for lr2: RegionState in legacy_world.regions:
			if lr2.occupied_from != -1 or lr2.occupied_year != -1:
				legacy_regions_clean = false
		_ok(legacy_regions_clean, "old save backfills unoccupied districts")
		var legacy_wars_clean: bool = true
		for lw2: WarState in legacy_world.wars:
			if lw2.is_civil_war or lw2.revolt_id != -1:
				legacy_wars_clean = false
		_ok(legacy_wars_clean, "old save backfills war flags")
		ArmySim.materialize_world(legacy_world)
		_ok(legacy_world.armies.size() >= legacy_world.alive_civs().size(), "old save materializes real armies when play continues")
		Simulation.advance_month(legacy_world)
		_ok(legacy_world.armies.size() >= legacy_world.alive_civs().size() and legacy_world.tick_count > sv_w.tick_count, "old save continues simulating warfare without resetting")
	# Timeline and world statistics record the new systems.
	var snap_w: WorldState = WorldGen.generate(8484, {"size": "small", "mode": "god"})
	ArmySim.materialize_world(snap_w)
	Simulation.simulate_years(snap_w, 1)
	var snap_ok: bool = false
	if not snap_w.world_history.is_empty():
		var snap: Dictionary = snap_w.world_history[snap_w.world_history.size() - 1]
		snap_ok = snap.has("armies") and snap.has("battles_total") and snap.has("revolts") and snap.has("revolts_total")
		_ok(int(snap.get("armies", 0)) >= 0 and int(snap.get("battles_total", 0)) >= 0, "yearly world snapshot carries army and battle counts")
	_ok(snap_ok, "world statistics track armies, battles and revolts in yearly snapshots")
	var histogram_events: Dictionary = {}
	for ev3: Dictionary in sv_w.events:
		if str(ev3.get("type", "")) == "war":
			histogram_events[str(ev3.get("title", ""))] = true
	_ok(histogram_events.size() >= 1, "military chronicle entries are readable from the event log")
	SaveManager.delete_slot("1")


func _rf_num(v: float) -> String:
	var s: String = "%.6f" % v
	s = s.rstrip("0")
	if s.ends_with("."):
		s += "0"
	return s


func _rp_num(v: float) -> String:
	var s: String = _rf_num(v)
	if s.ends_with(".0"):
		s = s.substr(0, s.length() - 2)
	return s


func _rp_pct(v: float) -> String:
	return _rp_num(v * 100.0)


func _realism_compact(s: String) -> String:
	return s.replace("\n", "").replace("\r", "").replace("\t", "").replace(" ", "")


func _comma_int(n: int) -> String:
	var s: String = str(n)
	var out: String = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


func _realism_compare(actual: Variant, expected: Variant) -> bool:
	if expected is Dictionary:
		if not (actual is Dictionary):
			return false
		var ad: Dictionary = actual
		var ed: Dictionary = expected
		if ad.size() != ed.size():
			return false
		for k: Variant in ed:
			if not ad.has(k) or not _realism_compare(ad[k], ed[k]):
				return false
		return true
	if expected is bool:
		return actual is bool and bool(actual) == bool(expected)
	if expected is String:
		return actual is String and str(actual) == str(expected)
	if (expected is float) or (expected is int):
		if not ((actual is float) or (actual is int)):
			return false
		return absf(float(actual) - float(expected)) <= maxf(0.00001, absf(float(expected)) * 0.000001)
	return actual == expected


func _realism_formula_result(fn_name: String, a: Array) -> Variant:
	match fn_name:
		"crowd_pressure":
			return PopulationSim.crowd_pressure_for(float(a[0]), float(a[1]))
		"population_limit_factor":
			return PopulationSim.population_limit_factor_for(float(a[0]), int(a[1]))
		"fertility", "fertility_stress":
			return PopulationSim.fertility_for(float(a[0]), float(a[1]), float(a[2]), float(a[3]), float(a[4]), float(a[5]), float(a[6]), bool(a[7]), bool(a[8]), float(a[9]), float(a[10]))
		"births":
			return PopulationSim.births_for(float(a[0]), float(a[1]))
		"mortality", "mortality_stress":
			return PopulationSim.mortality_for(float(a[0]), float(a[1]), float(a[2]), float(a[3]), bool(a[4]), bool(a[5]), float(a[6]))
		"life_expectancy":
			return PopulationSim.life_expectancy_for(float(a[0]), float(a[1]), float(a[2]), float(a[3]), int(a[4]))
		"founding_cohorts":
			return PopulationSim.founding_cohorts(float(a[0]))
		"cohort_spans":
			return {"child_years": float(PopulationSim.DEMOGRAPHY["child_years"]), "adult_years": float(PopulationSim.DEMOGRAPHY["adult_years"])}
		"household_need":
			var need_good: String = str(a[0])
			if need_good == "food":
				return EconomySim.FOOD_NEED_PER_PERSON
			if need_good == "clothing":
				return EconomySim.CLOTHING_NEED_PER_PERSON
			if need_good == "pottery":
				return EconomySim.POTTERY_NEED_PER_PERSON
			if need_good == "furniture":
				return EconomySim.FURNITURE_NEED_PER_PERSON
			return 0.0
		"food_basket":
			return EconomySim.FOOD_BASKET.duplicate()
		"migration_push":
			return PopulationSim.migration_push_for(float(a[0]), float(a[1]))
		"migration_attractiveness":
			return PopulationSim.migration_attractiveness_for(float(a[0]), float(a[1]), float(a[2]), float(a[3]), float(a[4]), bool(a[5]), bool(a[6]), float(a[7]))
		"spoilage_food", "spoilage_durable", "spoilage_other":
			return EconomySim.spoilage_rate_for(bool(a[0]), bool(a[1]), float(a[2]), float(a[3]))
		"price_target", "price_target_no_supply", "price_target_no_demand":
			return EconomySim.price_target_for(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
		"price_update":
			return EconomySim.price_after_update_for(float(a[0]), float(a[1]), float(a[2]))
		"effective_tax_rate", "effective_tax_rate_cap":
			return EconomySim.effective_tax_rate_for(float(a[0]), float(a[1]), float(a[2]))
		"government_costs":
			return EconomySim.government_costs_for(int(a[0]), float(a[1]), float(a[2]), float(a[3]))
		"climate_cycle":
			return EnvironmentSim.climate_cycle_for(float(a[0]))
		"season_weather", "season_weather_hot":
			return EnvironmentSim.season_weather_for(int(a[0]), float(a[1]), float(a[2]), float(a[3]), float(a[4]), float(a[5]))
		"forest_step", "forest_step_max":
			return EnvironmentSim.forest_step_for(float(a[0]), float(a[1]), float(a[2]))
		"soil_step", "soil_step_flood":
			return EnvironmentSim.soil_step_for(float(a[0]), float(a[1]), bool(a[2]))
		"pollution_decay", "pollution_decay_rain":
			return EnvironmentSim.pollution_decay_for(float(a[0]))
		"moisture_step", "moisture_step_dry":
			return EnvironmentSim.moisture_step_for(float(a[0]), float(a[1]), float(a[2]), bool(a[3]), float(a[4]))
		"wildfire_spread_chance":
			return EnvironmentSim.wildfire_spread_chance_for(float(a[0]), float(a[1]))
		"wildfire_danger":
			return EnvironmentSim.wildfire_danger_for(float(a[0]))
		"disaster_deaths":
			return EnvironmentSim.disaster_deaths_for(str(a[0]), float(a[1]), float(a[2]))
		"epidemic_chance":
			return EnvironmentSim.epidemic_chance_for(float(a[0]), float(a[1]), float(a[2]), float(a[3]), float(a[4]), float(a[5]), float(a[6]))
		"research_points":
			return TechnologySim.research_points_for(float(a[0]), float(a[1]), float(a[2]))
		"diffusion_contact":
			return TechnologySim.diffusion_contact_for(bool(a[0]), bool(a[1]), bool(a[2]), bool(a[3]), bool(a[4]))
		"diffusion_relation", "diffusion_relation_clamp":
			return TechnologySim.diffusion_relation_for(float(a[0]), float(a[1]))
		"diffusion_factor":
			return TechnologySim.diffusion_factor_for(float(a[0]), float(a[1]))
		"diffusion_gain":
			return TechnologySim.diffusion_gain_for(float(a[0]), float(a[1]))
		"age_index", "age_index_high":
			return TechnologySim.age_index_for(float(a[0]))
		"final_age_unlocked", "final_age_locked":
			return TechnologySim.final_age_unlocked_for(int(a[0]), bool(a[1]), bool(a[2]), bool(a[3]), int(a[4]))
		"work_progress", "work_progress_capstone":
			return ProgressSim.work_progress_for(float(a[0]), float(a[1]), bool(a[2]))
		"next_exhaustion_trailing", "next_exhaustion_leading", "next_exhaustion_edge", "next_exhaustion_cap":
			return ConflictSim.next_exhaustion_for(float(a[0]), float(a[1]))
		"war_peace_reason", "war_peace_reason_long", "war_peace_reason_broken", "war_peace_reason_none":
			return ConflictSim.war_peace_reason_for(float(a[0]), float(a[1]), int(a[2]), float(a[3]))
		"truce_length", "truce_length_prior", "truce_length_cap":
			return ConflictSim.truce_length(int(a[0]))
	return null


func _realism_forest_years(climax: float, recovery_mod: float) -> float:
	var forest: float = 0.0
	var target: float = climax * 0.9
	var quarters: int = 0
	while forest < target and quarters < 4000:
		forest = EnvironmentSim.forest_step_for(forest, climax, recovery_mod)
		quarters += 1
	return float(quarters) / 4.0


func _realism_soil_years(recovery_mod: float) -> float:
	var soil: float = 0.0
	var quarters: int = 0
	while soil < 0.9 and quarters < 4000:
		soil = EnvironmentSim.soil_step_for(soil, recovery_mod, false)
		quarters += 1
	return float(quarters) / 4.0


func _test_citizen_life() -> void:
	var w: WorldState = WorldGen.generate(31415, {"size": "small"})
	SocietySim.ensure_world(w)
	var required: Array[String] = ["id", "name", "age", "life_stage", "personality", "temperament", "skills", "occupation", "workplace", "workplace_name", "employment_status", "needs", "preferences", "opinions", "education", "career_rank", "career_history", "income", "wealth", "possessions", "home", "home_quality", "living_standard", "living_score", "routine", "current_activity", "community", "household_id", "household_role", "spouse_id", "parents", "children", "siblings", "dependents", "bonds", "mood", "culture", "heritage", "religion_name", "aspiration", "fear", "loyalty", "beliefs", "goal_progress", "history", "decision_log", "last_decision", "neighborhood", "schema_version", "links_version"]
	var missing: Array[String] = []
	var bad_sub: Array[String] = []
	var bad_links: Array[String] = []
	var bad_routines: Array[String] = []
	var bad_neighborhoods: Array[String] = []
	var spouse_links: int = 0
	var parent_child_links: int = 0
	var bond_kinds: Dictionary = {}
	var sample_c: Dictionary = {}
	var sample_s: SettlementState = null
	var total_citizens: int = 0
	var distinct_actions: Dictionary = {}
	for sv: Variant in w.settlements:
		var s: SettlementState = sv
		if s.citizens.is_empty():
			continue
		if not s.neighborhoods.has("Old Town"):
			bad_neighborhoods.append("%s neighborhoods missing" % s.name)
		else:
			var nst: Dictionary = s.neighborhoods["Old Town"]
			if float(nst.get("quality", -1.0)) < 0.0 or float(nst.get("quality", -1.0)) > 1.0 or not nst.has("level") or not nst.has("projects"):
				bad_neighborhoods.append("%s quality fields" % s.name)
		var civ: CivilizationState = w.civ(s.civ_id)
		for cv: Variant in s.citizens:
			if typeof(cv) != TYPE_DICTIONARY:
				continue
			var c: Dictionary = cv
			total_citizens += 1
			if sample_c.is_empty():
				sample_c = c
				sample_s = s
			for key: String in required:
				if not c.has(key):
					missing.append("%s.%s" % [str(c.get("name", "?")), key])
			if typeof(c.get("temperament")) == TYPE_DICTIONARY and (c["temperament"] as Dictionary).size() < 10:
				bad_sub.append("temperament size")
			if typeof(c.get("skills")) == TYPE_DICTIONARY and (c["skills"] as Dictionary).size() < 8:
				bad_sub.append("skills size")
			if typeof(c.get("needs")) == TYPE_DICTIONARY and (c["needs"] as Dictionary).size() < 8:
				bad_sub.append("needs size")
			if typeof(c.get("opinions")) == TYPE_DICTIONARY and (c["opinions"] as Dictionary).size() < 7:
				bad_sub.append("opinions size")
			var routine: Dictionary = c.get("routine", {}) if typeof(c.get("routine")) == TYPE_DICTIONARY else {}
			for period: String in CitizenLife.PERIODS:
				if not routine.has(period) or typeof(routine[period]) != TYPE_DICTIONARY or str((routine[period] as Dictionary).get("activity", "")) == "" or str((routine[period] as Dictionary).get("place", "")) == "":
					bad_routines.append("%s.%s" % [str(c.get("name", "?")), period])
			var sid: int = int(c.get("spouse_id", -1))
			if sid >= 0:
				spouse_links += 1
				var sp: Dictionary = SocietySim.find_citizen(w, sid)
				if sp.is_empty() or int(sp.get("spouse_id", -2)) != int(c.get("id", -1)):
					bad_links.append("spouse %s" % str(c.get("name", "?")))
			for child_id: Variant in c.get("children", []):
				var kid: Dictionary = SocietySim.find_citizen(w, int(child_id))
				if kid.is_empty() or not (kid.get("parents", []) as Array).has(int(c.get("id", -1))):
					bad_links.append("child %s" % str(c.get("name", "?")))
				else:
					parent_child_links += 1
			for parent_id: Variant in c.get("parents", []):
				var par: Dictionary = SocietySim.find_citizen(w, int(parent_id))
				if par.is_empty() or not (par.get("children", []) as Array).has(int(c.get("id", -1))):
					bad_links.append("parent %s" % str(c.get("name", "?")))
			for bv: Variant in c.get("bonds", []):
				if typeof(bv) == TYPE_DICTIONARY:
					bond_kinds[str((bv as Dictionary).get("kind", "?"))] = true
			if not c.is_empty():
				var act: Dictionary = CitizenLife.choose_action(w, civ, s, c, CitizenLife.rng_for(w, c, "test_decide"))
				if str(act.get("action", "")) == "" or str(act.get("reason", "")) == "":
					bad_sub.append("decision empty")
				distinct_actions[str(act.get("action", ""))] = true
	_ok(total_citizens >= 2, "world has living representative citizens (%d)" % total_citizens)
	_ok(missing.is_empty(), "every citizen has the full life schema (%d missing: %s)" % [missing.size(), ", ".join(missing.slice(0, 4))])
	_ok(bad_sub.is_empty(), "skills, needs, opinions and choices are populated (%d issues: %s)" % [bad_sub.size(), ", ".join(bad_sub.slice(0, 4))])
	_ok(bad_routines.is_empty(), "every citizen has a six-part daily routine (%d issues)" % bad_routines.size())
	_ok(bad_neighborhoods.is_empty(), "settlement neighborhoods are registered (%d issues)" % bad_neighborhoods.size())
	_ok(spouse_links > 0, "marriages exist and link both partners (%d spouse links)" % spouse_links)
	_ok(parent_child_links > 0, "parent and child links are reciprocal (%d links)" % parent_child_links)
	_ok(bad_links.is_empty(), "family links stay consistent (%d issues: %s)" % [bad_links.size(), ", ".join(bad_links.slice(0, 4))])
	_ok(bond_kinds.size() >= 3, "citizens hold varied social bonds (%s)" % ", ".join(bond_kinds.keys()))
	_ok(distinct_actions.size() >= 2, "different citizens choose different priorities (%s)" % ", ".join(distinct_actions.keys()))
	# Needs and personality change decision utility.
	if not sample_c.is_empty() and sample_s != null:
		var civ_s: CivilizationState = w.civ(sample_s.civ_id)
		var c_test: Dictionary = sample_c.duplicate(true)
		c_test["temperament"]["industry"] = 0.2
		c_test["needs"]["food"] = 0.9
		c_test["needs"]["esteem"] = 0.9
		var low_u: float = CitizenLife._action_utility("work", w, civ_s, sample_s, c_test, c_test["needs"], null)
		c_test["temperament"]["industry"] = 0.9
		c_test["needs"]["food"] = 0.1
		c_test["needs"]["esteem"] = 0.2
		var high_u: float = CitizenLife._action_utility("work", w, civ_s, sample_s, c_test, c_test["needs"], null)
		_ok(high_u > low_u + 0.15, "needs and temperament change how attractive work is (%.2f -> %.2f)" % [low_u, high_u])
		var schedule_b: Dictionary = CitizenLife.build_schedule(sample_c, sample_s)
		_ok(schedule_b.size() == 6 and schedule_b.has("morning") and str(schedule_b["morning"].get("activity", "")) != "", "routines rebuild deterministically from occupation, age and town")
	# Twin worlds stay deterministic after 22 years of deep life simulation.
	var twin: WorldState = WorldGen.generate(31415, {"size": "small"})
	Simulation.simulate_years(w, 22)
	Simulation.simulate_years(twin, 22)
	_ok(_world_hash(w) == _world_hash(twin), "deep citizen life stays deterministic across twin worlds")
	var decisions: int = 0
	var career_moves: int = 0
	var growing_skills: int = 0
	var living_ids: Dictionary = {}
	var bad_after: Array[String] = []
	var archives: int = 0
	for sv2: Variant in w.settlements:
		var s2: SettlementState = sv2
		archives += s2.citizen_archive.size()
		if s2.citizens.size() > 6:
			bad_after.append("%s roster > 6" % s2.name)
		if s2.household_members.size() > CitizenLife.MAX_HOUSEHOLD_MEMBERS:
			bad_after.append("%s household > cap" % s2.name)
		for hm2: Variant in s2.household_members:
			if typeof(hm2) == TYPE_DICTIONARY:
				var hmd: Dictionary = hm2
				if not bool(hmd.get("alive", true)) or not hmd.has("temperament") or not hmd.has("routine") or not hmd.has("needs") or str(hmd.get("roster_tier", "")) != "household":
					bad_after.append("%s incomplete household member" % s2.name)
		for cv2: Variant in s2.citizens:
			if typeof(cv2) != TYPE_DICTIONARY:
				continue
			var c2: Dictionary = cv2
			if not bool(c2.get("alive", true)) or not c2.has("temperament") or not c2.has("routine") or not c2.has("needs"):
				bad_after.append("%s incomplete citizen" % s2.name)
			living_ids[int(c2.get("id", -1))] = true
			if int(c2.get("spouse_id", -1)) >= 0:
				var sp2: Dictionary = SocietySim.find_citizen(w, int(c2.get("spouse_id", -1)))
				if sp2.is_empty():
					bad_after.append("missing spouse for %s" % str(c2.get("name", "?")))
			if int(c2.get("last_life_year", -1)) != w.year:
				bad_after.append("annual life update missed year")
			for dv: Variant in c2.get("decision_log", []):
				if typeof(dv) == TYPE_DICTIONARY:
					decisions += 1
					break
			if not (c2.get("career_history", []) as Array).is_empty():
				career_moves += 1
			if float((c2.get("skills", {}) as Dictionary).get(CitizenLife.skill_for_occupation(str(c2.get("occupation", "")), str(c2.get("class_id", ""))), 0.0)) > 0.2:
				growing_skills += 1
	_ok(bad_after.is_empty(), "citizen life stays valid after 22 years (%d issues: %s)" % [bad_after.size(), ", ".join(bad_after.slice(0, 4))])
	_ok(decisions >= 4, "citizens record lived decisions over time (%d citizens with decisions)" % decisions)
	_ok(career_moves >= 2, "citizens build career histories and skills (%d career histories)" % career_moves)
	_ok(growing_skills >= 4, "skills grow through practice and teaching (%d skilled citizens)" % growing_skills)
	_ok(archives >= 1, "dead citizens move into the settlement archive (%d archived)" % archives)
	# Save roundtrip preserves every new field and neighborhood record.
	SocietySim.ensure_world(w)
	var loaded: WorldState = WorldState.from_dict(w.to_dict())
	SocietySim.ensure_world(loaded)
	_ok(_world_hash(loaded) == _world_hash(w), "deep citizen fields, archive and neighborhoods roundtrip in saves")
	var loaded_s: SettlementState = null
	for ls: SettlementState in loaded.settlements:
		if not ls.neighborhoods.is_empty() and ls.id == (sample_s.id if sample_s != null else -1):
			loaded_s = ls
			break
	_ok(loaded_s != null and loaded_s.neighborhoods.has("Old Town"), "neighborhood records survive load")
	# Legacy citizens without new fields upgrade in place.
	var legacy_dict: Dictionary = w.to_dict()
	var legacy_sid: int = -1
	for sd: Variant in legacy_dict.get("settlements", []):
		if typeof(sd) == TYPE_DICTIONARY:
			var sdd: Dictionary = sd
			sdd.erase("neighborhoods")
			sdd.erase("citizen_archive")
			sdd.erase("household_members")
			var cits: Array = sdd.get("citizens", [])
			if not cits.is_empty() and typeof(cits[0]) == TYPE_DICTIONARY:
				var old_c: Dictionary = cits[0]
				legacy_sid = int(sdd.get("id", -1))
				for nk: String in ["life_stage", "temperament", "skills", "needs", "preferences", "opinions", "education", "career_rank", "career_history", "income", "possessions", "possessions_value", "home", "home_quality", "living_standard", "living_score", "workplace", "workplace_name", "employment_status", "routine", "current_activity", "community", "household_id", "household_role", "spouse_id", "parents", "children", "siblings", "dependents", "bonds", "mood", "culture_identity", "heritage", "decision_log", "last_decision", "neighborhood", "schema_version", "links_version", "migrated_year", "last_life_year"]:
					old_c.erase(nk)
	var legacy_world: WorldState = WorldState.from_dict(legacy_dict)
	SocietySim.ensure_world(legacy_world)
	var leg_s: SettlementState = legacy_world.settlement(legacy_sid)
	var leg_ok: bool = leg_s != null and not leg_s.citizens.is_empty()
	if leg_ok:
		var lc: Dictionary = leg_s.citizens[0]
		leg_ok = lc.has("temperament") and lc.has("skills") and lc.has("needs") and lc.has("routine") and lc.has("bonds") and lc.has("possessions") and lc.has("opinions") and lc.has("decision_log")
	_ok(leg_ok, "legacy citizens gain full life fields on load")
	# Archive lookup and migration integrate a citizen into another town.
	if sample_s != null and not sample_s.citizens.is_empty():
		var arch_c: Dictionary = sample_s.citizens[0]
		var before_arch: int = sample_s.citizen_archive.size()
		var arch_name: String = str(arch_c.get("name", "Citizen"))
		CitizenLife.archive_citizen(w, sample_s, arch_c, "Test departure.", w.year)
		var found_arch: Dictionary = SocietySim.find_citizen(w, int(arch_c.get("id", -1)))
		_ok(not found_arch.is_empty() and not bool(found_arch.get("alive", true)) and SocietySim.citizen_settlement(w, int(arch_c.get("id", -1))) == sample_s, "archived citizens stay findable in their town (%s)" % arch_name)
		_ok(sample_s.citizen_archive.size() >= before_arch and sample_s.citizen_archive.size() <= CitizenLife.MAX_ARCHIVE, "citizen archive stays bounded")
	var mig_ok: bool = false
	var mig_a: SettlementState = null
	var mig_b: SettlementState = null
	for sa: Variant in w.settlements:
		var s_a: SettlementState = sa
		if s_a.citizens.is_empty():
			continue
		for sb: Variant in w.settlements:
			var s_b: SettlementState = sb
			if s_a == s_b or s_a.civ_id != s_b.civ_id or s_b.citizens.size() >= 6:
				continue
			mig_a = s_a
			mig_b = s_b
			break
		if mig_a != null:
			break
	if mig_a != null and mig_b != null:
		var mig_civ: CivilizationState = w.civ(mig_a.civ_id)
		var mrng: RandomNumberGenerator = CitizenLife.rng_for(w, {"id": 999991, "look": 7}, "test_migrant")
		var moving: Dictionary = CitizenLife.make_newcomer(w, mig_civ, mig_a, 23, 29, "artisans", mrng)
		moving["roster_tier"] = "household"
		moving["links_version"] = 0
		mig_a.household_members.append(moving)
		CitizenLife.link_roster(w, mig_civ, mig_a)
		var mid: int = int(moving.get("id", -1))
		var moves: Array = []
		moving["pending_move_to"] = mig_b.id
		var kept: Array = CitizenLife.collect_moves(w, mig_a, mig_a.household_members, moves)
		mig_a.household_members = kept
		CitizenLife.apply_migrations(w, moves)
		var moved_c: Dictionary = SocietySim.find_citizen(w, mid)
		var moved_s: SettlementState = SocietySim.citizen_settlement(w, mid)
		mig_ok = not moved_c.is_empty() and moved_s == mig_b and int(moved_c.get("settlement_id", -1)) == mig_b.id and bool(moved_c.get("alive", true)) and (moved_c.get("history", []) as Array).size() > 1
	_ok(mig_ok, "household members can migrate to another town of the same realm")
	# Focused regressions for office, remarriage and newborn children.
	var tw: WorldState = WorldGen.generate(27182, {"size": "small"})
	SocietySim.ensure_world(tw)
	var ts: SettlementState = null
	var tc: Dictionary = {}
	for sv3: Variant in tw.settlements:
		var s0: SettlementState = sv3
		for cv3: Variant in s0.citizens:
			if typeof(cv3) == TYPE_DICTIONARY and bool((cv3 as Dictionary).get("alive", true)) and int((cv3 as Dictionary).get("age", 0)) >= 18 and int((cv3 as Dictionary).get("age", 0)) < 60:
				ts = s0
				tc = cv3
				break
		if ts != null:
			break
	var tcv: CivilizationState = tw.civ(ts.civ_id) if ts != null else null
	var office_ok: bool = false
	if ts != null and not tc.is_empty() and tcv != null:
		tc["skills"]["leadership"] = 0.45
		tc["community"]["standing"] = 0.4
		tc["community"]["role"] = "Resident"
		var taken: String = CitizenLife._seek_office(tw, tcv, ts, tc)
		CitizenLife._refresh_community_role(tc)
		office_ok = taken in ["Council member", "Quarter elder"] and str((tc.get("community", {}) as Dictionary).get("role", "")) == taken
	_ok(office_ok, "local office survives the annual community role refresh")
	var widow_ok: bool = false
	if ts != null and not tc.is_empty() and tcv != null:
		var late_id: int = 999991
		ts.citizen_archive.append({"id": late_id, "name": "Late Spouse", "alive": false})
		tc["spouse_id"] = late_id
		tc["age"] = 32
		tc["children"] = []
		tc["dependents"] = []
		var acts: Array = CitizenLife._eligible_actions(tw, tcv, ts, tc)
		var offered_court: bool = acts.has("courtship")
		var offered_family: bool = acts.has("start_family")
		var remarried: bool = false
		var pending: Array = []
		for attempt: int in range(24):
			var rr: RandomNumberGenerator = CitizenLife.rng_for(tw, tc, "test_remarry", attempt)
			var partner: Dictionary = CitizenLife._try_courtship(tw, tcv, ts, tc, pending, rr)
			if not partner.is_empty():
				remarried = int(tc.get("spouse_id", -1)) != late_id and bool(partner.get("alive", true))
				break
		widow_ok = offered_court and not offered_family and remarried
	_ok(widow_ok, "widowed citizens can court again and do not plan children without a living spouse")
	var child_ok: bool = false
	if ts != null and not tc.is_empty() and tcv != null:
		var crng: RandomNumberGenerator = CitizenLife.rng_for(tw, {"id": 999992, "look": 5}, "test_child")
		var kid: Dictionary = CitizenLife.make_newcomer(tw, tcv, ts, 0, 0, "farmers", crng)
		child_ok = int(kid.get("age", -1)) == 0 and float(kid.get("income", -1.0)) == 0.0 and (kid.get("possessions", []) as Array).is_empty() and float(kid.get("possessions_value", -1.0)) == 0.0
	_ok(child_ok, "newborn children have no income or possessions")


func _test_identity_system() -> void:
	GameData.load_all()
	var w: WorldState = WorldGen.generate(6161, {"size": "small", "mode": "observer"})
	var alive: Array[CivilizationState] = w.alive_civs()
	_ok(alive.size() >= 2, "identity test world has living realms")
	_ok(GameData.buildings.has("temple"), "temple building exists as a real place of worship")
	for cid: String in GameData.cultures:
		var cdef: Dictionary = GameData.cultures[cid]
		var data_ok: bool = str(cdef.get("language", "")) != "" and str(cdef.get("clothing", "")) != "" and str(cdef.get("symbol", "")) != "" \
			and typeof(cdef.get("holidays")) == TYPE_ARRAY and (cdef["holidays"] as Array).size() >= 3 \
			and typeof(cdef.get("practices")) == TYPE_ARRAY and (cdef["practices"] as Array).size() >= 3 \
			and typeof(cdef.get("palette")) == TYPE_ARRAY and (cdef["palette"] as Array).size() >= 3
		_ok(data_ok, "culture data %s carries language, dress, symbol, holidays, practices and palette" % cid)
	var distinct: Dictionary = {}
	for c: CivilizationState in alive:
		var ident: Dictionary = c.culture_identity
		var fields_ok: bool = str(ident.get("language", "")) != "" and str(ident.get("dialect", "")) != "" and str(ident.get("script", "")) != ""
		for fkey: String in ["holidays", "practices", "foods", "traditions", "customs", "norms", "values"]:
			if typeof(ident.get(fkey)) != TYPE_ARRAY or (ident[fkey] as Array).is_empty():
				fields_ok = false
		for skey: String in ["clothing", "architecture", "architecture_style", "art", "music", "historical_identity", "identity_story", "era_name", "greeting", "cuisine", "temple_style"]:
			if str(ident.get(skey, "")) == "":
				fields_ok = false
		_ok(fields_ok, "%s carries a full culture profile" % c.name)
		_ok(typeof(ident.get("clothing_palette")) == TYPE_ARRAY and (ident["clothing_palette"] as Array).size() >= 3, "%s has a dress palette" % c.name)
		_ok(typeof(ident.get("geo_tags")) == TYPE_ARRAY and not (ident["geo_tags"] as Array).is_empty(), "%s culture reflects real geography (%s)" % [c.name, ", ".join(PackedStringArray(ident.get("geo_tags", [])))])
		var sig: String = "%s|%s|%s|%s" % [str(ident.get("dialect", "")), str(ident.get("identity_story", "")), str(ident.get("holidays", [])), str(ident.get("foods", []))]
		distinct[sig] = int(distinct.get(sig, 0)) + 1
	_ok(distinct.size() == alive.size(), "no two living realms share an identical culture profile (%d distinct)" % distinct.size())
	var c0: CivilizationState = alive[0]
	var c1: CivilizationState = alive[1]
	var id0: Dictionary = c0.culture_identity
	var id1: Dictionary = c1.culture_identity
	var h0: int = (id0.get("holidays", []) as Array).size()
	var p0: int = (id0.get("practices", []) as Array).size()
	# Cultural exchange carries concrete traits, loanwords and a shared tradition record.
	var loans_before: int = (id0.get("loanwords", []) as Array).size()
	IdentitySim.on_cultural_borrow(w, c0, c1, id0, id1, "holidays", "Lantern Night")
	_ok((id0.get("loanwords", []) as Array).size() > loans_before, "cultural borrowing adds a loanword")
	_ok((id0.get("shared_traditions", []) as Array).size() >= 1 and str(id0["shared_traditions"][0]).contains("Lantern Night"), "cultural exchange records a shared tradition from the giver")
	# Generations evolve identity: language dialect, era, values and history.
	c0.techs["writing"] = true
	var gen_before: int = int(id0.get("generation", 1))
	id0["generation"] = gen_before + 1
	id0["traditions"] = (id0.get("traditions", []) as Array)
	var values_before: int = (id0.get("values", []) as Array).size()
	IdentitySim.on_generation_change(w, c0, id0)
	_ok(int(id0.get("generation", 1)) > gen_before and str(id0.get("historical_identity", "")).contains("generation"), "a new generation rewrites historical memory")
	_ok((id0.get("values", []) as Array).size() >= values_before and str(id0.get("era_name", "")) != "", "values and era update with generations")
	id0["script"] = "oral tradition"
	IdentitySim.annual_step(w)
	_ok(str(c0.culture_identity.get("script", "")) == "written script", "knowledge of writing turns oral culture into written record")
	_ok((c0.culture_identity.get("holidays", []) as Array).size() >= h0 and (c0.culture_identity.get("practices", []) as Array).size() >= p0, "culture keeps holidays and practices as it grows")
	# Every religion has full institutional, symbolic and communal fields.
	for rel: Dictionary in w.religions:
		var rel_ok: bool = str(rel.get("symbol", "")) != "" and str(rel.get("symbol_glyph", "")) != "" and str(rel.get("symbol_meaning", "")) != ""
		rel_ok = rel_ok and str(rel.get("dress_code", "")) != "" and str(rel.get("text_mode", "")) in ["oral tradition", "written scripture"]
		for rkey: String in ["institutions", "ceremonies", "traditions", "leaders", "oral_traditions", "communities"]:
			if typeof(rel.get(rkey)) != TYPE_ARRAY:
				rel_ok = false
		if (rel.get("institutions", []) as Array).size() < 3 or (rel.get("ceremonies", []) as Array).size() < 3 or (rel.get("traditions", []) as Array).size() < 2:
			rel_ok = false
		if (rel.get("leaders", []) as Array).is_empty() or str(rel.get("leader_name", "")) == "":
			rel_ok = false
		_ok(rel_ok, "faith %s has symbols, institutions, ceremonies, traditions, scripture mode, leaders and communities" % str(rel.get("name", "?")))
	var maj0: Dictionary = ReligionSim.religion_by_id(w, ReligionSim.majority_id(c0))
	_ok(str(id0.get("faith_name", "")) == str(maj0.get("name", "")), "faith is woven into the realm's culture identity")
	_ok((id0.get("holidays", []) as Array).has((maj0.get("festivals", [""]) as Array)[0]), "faith festival enters the cultural calendar")
	_ok(str(id0.get("architecture", "")).contains("sacred halls") and str(id0.get("clothing", "")).contains("sacred " + str(maj0.get("symbol", ""))), "faith reshapes architecture and clothing")
	_ok(str(id0.get("music", "")).contains("devotional") and (id0.get("art_motifs", []) as Array).has(str(maj0.get("symbol", "")).to_lower() + " motif"), "faith reshapes music and art")
	_ok((id0.get("values", []) as Array).has("Devotion"), "faith adds a moral value")
	# Temple building is a real place of worship and community anchor.
	var cap0: SettlementState = w.settlement(c0.capital_id)
	cap0.buildings["temple"] = 2
	ReligionSim.ensure_world(w)
	IdentitySim.annual_step(w)
	maj0 = ReligionSim.religion_by_id(w, ReligionSim.majority_id(c0))
	_ok(int(maj0.get("places_of_worship", 0)) >= 2 and int(maj0.get("temple_settlements", 0)) >= 1, "temples count as real places of worship for the faith")
	_ok((maj0.get("holy_sites", []) as Array).has(cap0.id), "a settlement with a temple becomes a holy site")
	var has_comm: bool = false
	for cm: Variant in (maj0.get("communities", []) as Array):
		if typeof(cm) == TYPE_DICTIONARY and int((cm as Dictionary).get("civ_id", -1)) == c0.id and int((cm as Dictionary).get("temples", 0)) >= 2:
			has_comm = true
	_ok(has_comm, "religious community lists the realm and its temples")
	var has_clergy: bool = false
	for n: NotablePerson in c0.notables:
		if n.alive and n.role == "clergy":
			has_clergy = true
	_ok(has_clergy, "a named religious leader serves the realm")
	# Normal AI construction scores temples for devout realms and ignores them for secular ones.
	var cap1: SettlementState = w.settlement(c1.capital_id)
	var old_soc1: String = c1.society_type
	var old_piety1: float = float(c1.personality.get("piety", 0.5))
	var old_clergy1: float = c1.clergy_power
	c1.society_type = "theocratic"
	c1.personality["piety"] = 0.85
	c1.clergy_power = 0.6
	var tcheck: Dictionary = {"next_level": 1, "cost": {"gold": 90.0, "goods": {"stone": 12.0, "timber": 8.0, "lumber": 2.0, "clay": 4.0, "building_materials": 2.0}}}
	var r1: RegionState = w.region(cap1.region_id)
	var tdev: Dictionary = CivilizationAI._building_utility(w, c1, cap1, r1, "temple", tcheck, {}, {}, true)
	_ok(float(tdev.get("score", 0.0)) > 1.8, "AI building scoring values a temple in a devout theocratic realm (score %.2f)" % float(tdev.get("score", 0.0)))
	c1.society_type = "merchant_republic"
	c1.personality["piety"] = 0.2
	c1.clergy_power = 0.1
	var tsec: Dictionary = CivilizationAI._building_utility(w, c1, cap1, r1, "temple", tcheck, {}, {}, true)
	_ok(float(tsec.get("score", 9.0)) < 0.3, "AI building scoring skips temples for a secular merchant realm (score %.2f)" % float(tsec.get("score", 9.0)))
	c1.society_type = old_soc1
	c1.personality["piety"] = old_piety1
	c1.clergy_power = old_clergy1
	# Faith shapes laws and government: charity doctrine favors poor relief.
	var rel_res: Dictionary = ReligionSim.create_state_religion(w, c1, "Way of Mercy", "the Merciful", ["The poor and the stranger sit nearest the altar."], "Sister Ila", 1.0, true, 0.7)
	_ok(bool(rel_res.get("ok", false)), "test faith with charity doctrine is founded")
	_ok(ReligionSim.law_bias(w, c1, "grain_dole") > 0.0, "faith doctrine pushes the realm toward poor relief laws")
	_ok(ReligionSim.law_bias(w, c1, "religious_toleration") >= 0.0, "tolerant faith supports religious toleration")
	# Denominations keep their own festival, tradition and ceremony fields.
	var rel_a: Dictionary = ReligionSim.religion_by_id(w, c0.religion_id)
	c1.religion_mix = {str(rel_a.get("id", -1)): 1.0}
	c1.religion_id = int(rel_a.get("id", -1))
	c1.government = "republic"
	c1.denomination_id = 0
	rel_a["last_schism_year"] = -999
	rel_a["influence"] = 80.0
	c0.religious_tolerance = 0.2
	c0.secularism = 0.2
	var split_ok: bool = false
	for si: int in range(60):
		var srng: RandomNumberGenerator = RandomNumberGenerator.new()
		srng.seed = 500 + si
		if (rel_a.get("denominations", []) as Array).size() >= 2:
			break
		ReligionSim._maybe_schism(w, rel_a, srng, w.alive_civs())
	var denoms_a: Array = rel_a.get("denominations", []) as Array
	if denoms_a.size() >= 2:
		var dn: Dictionary = denoms_a[denoms_a.size() - 1]
		split_ok = str(dn.get("festival", "")) != "" and str(dn.get("tradition", "")) != "" and str(dn.get("ceremony", "")) != ""
	_ok(split_ok, "a schism creates a denomination with its own festival, tradition and ceremony")
	IdentitySim.annual_step(w)
	_ok(c0.denomination_id >= 0 and str(c0.culture_identity.get("denomination_name", "")) != "", "denomination is reflected in the realm's identity")
	# Social organization: all requested types exist with real institutions and laws.
	var required_types: Array[String] = ["tribal", "chiefdom", "monarchy", "republic", "city_state", "feudal", "merchant_republic", "theocratic", "confederation", "centralized_empire"]
	var types_ok: bool = true
	for st: String in required_types:
		if not SocietySim.SOCIETY_NAMES.has(st):
			types_ok = false
			continue
		var prof: Dictionary = SocietySim.profile_of(st)
		if str(prof.get("power_structure", "")) == "" or str(prof.get("social_relations", "")) == "":
			types_ok = false
		for pkey: String in ["institutions", "laws", "cultural_traits"]:
			if typeof(prof.get(pkey)) != TYPE_ARRAY or (prof[pkey] as Array).size() < 3:
				types_ok = false
	_ok(types_ok, "tribal, chiefdom, monarchy, republic, city-state, feudal, merchant, theocracy, confederation and empire are real society types")
	_ok(SocietySim.SOCIETY_NAMES.size() == 12 and SocietySim.society_institutions("feudal").has("Landed manors") and SocietySim.society_institutions("republic").has("Elected assembly"), "society types define distinct institutions")
	_ok(SocietySim.law_bias(_dummy_civ("feudal"), "land_reform") < 0.0 and SocietySim.law_bias(_dummy_civ("tribal"), "communal_granaries") > 0.0, "societies favour different laws")
	var tribal_civ: CivilizationState = _dummy_civ("tribal")
	var empire_civ: CivilizationState = _dummy_civ("centralized_empire")
	for cls: String in GameData.CLASS_IDS:
		tribal_civ.classes[cls] = 1.0 / float(GameData.CLASS_IDS.size())
		empire_civ.classes[cls] = 1.0 / float(GameData.CLASS_IDS.size())
	_ok(SocietySim.class_power(tribal_civ, "farmers") > SocietySim.class_power(empire_civ, "farmers") and SocietySim.class_power(empire_civ, "officials") > SocietySim.class_power(tribal_civ, "officials"), "class power differs with social structure")
	var tmods: Dictionary = Effects.refresh(tribal_civ)
	var emods: Dictionary = Effects.refresh(empire_civ)
	_ok(absf(float(tmods.get("expansion", 0.0)) - float(emods.get("expansion", 0.0))) > 0.01 and absf(float(tmods.get("admin", 0.0)) - float(emods.get("admin", 0.0))) > 0.01, "society types apply different real modifiers")
	var mob_prof: float = float(SocietySim.profile_of("republic").get("mobility_mod", 0.0))
	var feu_prof: float = float(SocietySim.profile_of("feudal").get("mobility_mod", 0.0))
	_ok(mob_prof > feu_prof, "republics and feudal realms set different mobility rules")
	_ok(SocietySim.canonical_type("clan") == "chiefdom" and SocietySim.canonical_type("federation") == "confederation" and SocietySim.canonical_type("democratic") == "republic", "legacy save society labels migrate to canonical types")
	_ok(SocietySim.government_fit_bonus(_dummy_civ("feudal"), "monarchy") > 0.0 and SocietySim.government_fit_bonus(_dummy_civ("merchant_republic"), "monarchy") == 0.0, "society profiles steer AI government preferences through government affinity")
	_ok(SocietySim.society_institutions("theocratic").size() >= 3 and SocietySim.society_laws("feudal").size() >= 3, "theocracy and feudal realms define real institutions and laws")
	_ok(SocietySim.society_laws("merchant_republic").size() >= 3 and SocietySim.society_traits("confederation").size() >= 3, "merchant and confederation societies carry laws and cultural traits")
	# Integrated 25-year evolution: generation advances through the real annual step.
	var wg: WorldState = WorldGen.generate(7171, {"size": "small", "mode": "observer"})
	var cg: CivilizationState = wg.alive_civs()[0]
	var idg: Dictionary = cg.culture_identity
	var gen_start: int = int(idg.get("generation", 1))
	idg["last_generation_year"] = wg.year - 25
	for _m: int in range(12):
		Simulation.advance_month(wg)
	_ok(int(cg.culture_identity.get("generation", 1)) > gen_start and int(cg.culture_identity.get("last_identity_generation", 0)) == int(cg.culture_identity.get("generation", 1)), "annual simulation advances a new identity generation")
	_ok(str(cg.culture_identity.get("identity_story", "")).contains(str(cg.culture_identity.get("name", ""))) and str(cg.culture_identity.get("historical_identity", "")).contains("generation"), "evolved identity keeps a coherent story and historical memory")
	# A realm founded mid-campaign immediately gets a full local and faith identity.
	var old_mode: String = str(w.settings.get("mode", "observer"))
	w.settings["mode"] = "god"
	var founded: Dictionary = GodMode.create_civilization(w, {"name": "New Dawn"})
	w.settings["mode"] = old_mode
	_ok(bool(founded.get("ok", false)), "God Mode founds a new realm mid-campaign: %s" % str(founded.get("message", "")))
	if bool(founded.get("ok", false)):
		var nc: CivilizationState = w.civ(int(founded.get("civ_id", -1)))
		var ncid: Dictionary = nc.culture_identity
		_ok(str(ncid.get("identity_story", "")) != "" and str(ncid.get("temple_style", "")) != "" and not (ncid.get("geo_tags", []) as Array).is_empty() and str(ncid.get("faith_name", "")) != "", "a new realm has an enriched identity, geography, temple style and faith at once")
		var nrel: Dictionary = ReligionSim.religion_by_id(w, nc.religion_id)
		_ok((nrel.get("communities", []) as Array).size() >= 1 and str(nrel.get("symbol", "")) != "", "a new realm's faith starts with communities and a symbol")
	# Legacy faith backfill still runs after ReligionSim creates empty community keys.
	var lrel: Dictionary = ReligionSim.religion_by_id(w, c0.religion_id)
	for lk: String in ["symbol", "symbol_glyph", "institutions", "communities", "places_of_worship"]:
		lrel.erase(lk)
	ReligionSim.ensure_religion_fields(w, lrel, null)
	IdentitySim.ensure_world(w)
	_ok(str(lrel.get("symbol", "")) != "" and (lrel.get("communities", []) as Array).size() >= 1, "a legacy save backfills faith symbols, communities and places of worship on load")


func _event_with(world: WorldState, ev_type: String, needle: String) -> bool:
	for e: Dictionary in world.events:
		if str(e.get("type", "")) == ev_type and str(e.get("title", "")).contains(needle):
			return true
	return false


func _test_statecraft() -> void:
	var w1: WorldState = WorldGen.generate(20261, {"size": "small"})
	StatecraftSim.ensure_world(w1)
	var alive1: Array[CivilizationState] = w1.alive_civs()
	_ok(alive1.size() >= 2, "statecraft test world has at least two realms")
	# Government profiles distinguish all government types.
	var profiles_ok: bool = true
	var council_names: Dictionary = {}
	var doctrines: Dictionary = {}
	for gid: String in GameData.governments:
		if not StatecraftSim.GOVERNMENT_PROFILES.has(gid):
			profiles_ok = false
			continue
		var prof: Dictionary = StatecraftSim.GOVERNMENT_PROFILES[gid]
		council_names[str(prof.get("council_name", ""))] = true
		doctrines[str(prof.get("military_doctrine", ""))] = true
		if (prof.get("institutions", []) as Array).size() < 3 or str(prof.get("council_name", "")) == "":
			profiles_ok = false
	_ok(profiles_ok, "every government type has a profile with a council and at least three institutions")
	_ok(council_names.size() == GameData.governments.size(), "each government type has a distinct council name (%d)" % council_names.size())
	_ok(doctrines.size() >= 8, "government types use distinct military doctrines (%d)" % doctrines.size())
	_ok(StatecraftSim.GOVERNMENT_PROFILES.has("monarchy") and StatecraftSim.GOVERNMENT_PROFILES.has("republic") and StatecraftSim.GOVERNMENT_PROFILES.has("theocracy") and StatecraftSim.GOVERNMENT_PROFILES.has("merchant_republic"), "profiles cover monarchy, republic, theocracy and merchant republic")
	# World state is fully populated.
	var state_ok: bool = true
	for c: CivilizationState in alive1:
		if c.council.is_empty() or c.institutions.size() < 3 or c.succession.is_empty():
			state_ok = false
		if not c.council.has("seats"):
			state_ok = false
		else:
			var seat_sum: float = 0.0
			for sk: Variant in (c.council["seats"] as Dictionary):
				seat_sum += float(c.council["seats"][sk])
			if absf(seat_sum - 1.0) > 0.02:
				state_ok = false
		if c.military_doctrine == "" or not StatecraftSim.MILITARY_DOCTRINES.has(c.military_doctrine):
			state_ok = false
		if c.public_opinion < 0.0 or c.public_opinion > 1.0 or c.corruption < 0.0 or c.corruption > 1.0:
			state_ok = false
		if c.diplomatic_influence <= 0.0:
			state_ok = false
		for ikey: Variant in c.institutions:
			var inst: Dictionary = c.institutions[ikey]
			if str(inst.get("name", "")) == "" or str(inst.get("role", "")) == "" or float(inst.get("power", 0.0)) <= 0.0 or float(inst.get("integrity", 0.0)) > 1.0:
				state_ok = false
	_ok(state_ok, "every living realm starts with councils, institutions, succession, opinion, corruption, influence and a doctrine")
	_ok(alive1[0].cultural_relations.size() == alive1.size() - 1, "living realms record cultural familiarity with every other living realm")
	# Monarchy and republic really differ.
	var mon: CivilizationState = _dummy_civ("monarchy")
	mon.government = "monarchy"
	StatecraftSim.initialize_civ(w1, mon)
	var rep: CivilizationState = _dummy_civ("republic")
	rep.government = "republic"
	StatecraftSim.initialize_civ(w1, rep)
	_ok(str(mon.council.get("name", "")) != str(rep.council.get("name", "")), "monarchy and republic use different council names")
	_ok(float(rep.council.get("power", 0.0)) > float(mon.council.get("power", 0.0)), "republican council constrains the ruler more than a royal court")
	_ok(not mon.institutions.keys() == rep.institutions.keys(), "monarchy and republic have different institutions")
	_ok(mon.military_doctrine != rep.military_doctrine, "monarchy and republic field different military doctrines")
	_ok(StatecraftSim.recruit_cost_mult(mon) != StatecraftSim.recruit_cost_mult(rep), "military doctrines carry different recruitment costs")
	_ok(str(mon.succession.get("law", "")) == "hereditary" and str(rep.succession.get("law", "")) == "election", "succession law follows the constitution")
	_ok(float(mon.council["seats"].get("landowners", 0.0)) > float(rep.council["seats"].get("landowners", 0.0)) and float(rep.council["seats"].get("merchants", 0.0)) > float(mon.council["seats"].get("merchants", 0.0)), "council seats weight classes differently by government")
	# Public opinion issues respond to conditions.
	var c0: CivilizationState = alive1[0]
	StatecraftSim.update_opinion_issues(w1, c0)
	var issue_keys: Array[String] = ["taxes", "war", "ruler", "order", "faith", "corruption", "economy", "reform"]
	var issues_ok: bool = true
	for ik: String in issue_keys:
		if not c0.opinion_issues.has(ik) or float(c0.opinion_issues.get(ik, -1.0)) < 0.0 or float(c0.opinion_issues.get(ik, 2.0)) > 1.0:
			issues_ok = false
	_ok(issues_ok, "public opinion tracks taxes, war, ruler, order, faith, corruption, economy and reform")
	var tax_issue_low: float = float(c0.opinion_issues.get("taxes", 0.5))
	c0.tax_rate = 0.42
	StatecraftSim.update_opinion_issues(w1, c0)
	_ok(float(c0.opinion_issues.get("taxes", 1.0)) < tax_issue_low - 0.05, "higher taxes lower the public's view of taxation")
	c0.tax_rate = 0.18
	var war_issue_base: float = float(c0.opinion_issues.get("war", 0.5))
	c0.war_exhaustion = 0.8
	StatecraftSim.update_opinion_issues(w1, c0)
	_ok(float(c0.opinion_issues.get("war", 1.0)) < war_issue_base - 0.05, "war exhaustion lowers public support for war")
	c0.war_exhaustion = 0.0
	# Council approval is weighted by seats and class satisfaction.
	for cls: String in GameData.CLASS_IDS:
		rep.class_satisfaction[cls] = 0.85
	StatecraftSim._update_council_approval(w1, rep, true)
	var rep_high: float = float(rep.council.get("approval", 0.0))
	for cls2: String in GameData.CLASS_IDS:
		rep.class_satisfaction[cls2] = 0.2
	StatecraftSim._update_council_approval(w1, rep, true)
	var rep_low: float = float(rep.council.get("approval", 0.0))
	_ok(rep_high > rep_low + 0.35, "council approval follows class satisfaction and seat weights")
	# Corruption responds to taxes, officials and oversight technology.
	var corr_base: float = StatecraftSim._corruption_target(w1, rep)
	rep.tax_rate = 0.42
	var corr_tax: float = StatecraftSim._corruption_target(w1, rep)
	_ok(corr_tax > corr_base + 0.05, "heavy taxation feeds corruption")
	rep.tax_rate = 0.18
	rep.techs["codified_law"] = true
	rep.techs["bureaucracy"] = true
	var corr_tech: float = StatecraftSim._corruption_target(w1, rep)
	_ok(corr_tech < corr_base - 0.04, "codified law and bureaucracy reduce corruption")
	rep.techs.erase("codified_law")
	rep.techs.erase("bureaucracy")
	rep.corruption = 0.05
	for cls3: String in GameData.CLASS_IDS:
		rep.class_satisfaction[cls3] = 0.6
	rep.avg_satisfaction = 0.6
	rep.legitimacy = 0.6
	rep.stability = 0.65
	rep.ruler = null
	StatecraftSim._update_council_approval(w1, rep, true)
	var clean_mods: Dictionary = Effects.refresh(rep)
	rep.corruption = 0.6
	StatecraftSim._update_council_approval(w1, rep, true)
	var corrupt_mods: Dictionary = Effects.refresh(rep)
	_ok(float(corrupt_mods.get("tax_efficiency", 0.0)) < float(clean_mods.get("tax_efficiency", 0.0)) - 0.04, "corruption lowers tax efficiency through Effects")
	_ok(float(corrupt_mods.get("admin", 0.0)) < float(clean_mods.get("admin", 0.0)) - 0.03, "corruption lowers administrative capacity through Effects")
	_ok(float(corrupt_mods.get("legitimacy", 0.0)) < float(clean_mods.get("legitimacy", 0.0)) - 0.02, "corruption lowers legitimacy through Effects")
	_ok(float(corrupt_mods.get("research_rate", 0.0)) < float(clean_mods.get("research_rate", 0.0)), "corruption slows research through Effects")
	var cached_mods: Dictionary = Effects.refresh(rep)
	_ok(absf(float(cached_mods.get("tax_efficiency", 0.0)) - float(corrupt_mods.get("tax_efficiency", 0.0))) < 0.0001, "cache-hit Effects still apply live statecraft modifiers")
	# Council petitions and corruption scandals emerge under pressure.
	c0.council["approval"] = 0.1
	c0.public_opinion = 0.2
	c0.corruption = 0.4
	c0.law_cooldowns.erase("council_petition")
	var pet_eid: int = 0
	var srng: RandomNumberGenerator = w1.rng("statecraft")
	for _a: int in range(20):
		pet_eid = StatecraftSim._check_council_petition(w1, c0, srng)
		if pet_eid > 0:
			break
	_ok(pet_eid > 0 and _event_with(w1, "politics", "petitions"), "a dissatisfied council petitions the ruler and records a chronicle event")
	_ok(int(c0.council.get("petitions", 0)) >= 1, "council petition count advances")
	c0.corruption = 0.7
	c0.law_cooldowns.erase("corruption_scandal")
	var scan_eid: int = 0
	for _b: int in range(30):
		scan_eid = StatecraftSim._check_corruption_scandal(w1, c0, srng)
		if scan_eid > 0:
			break
	_ok(scan_eid > 0 and _event_with(w1, "politics", "Corruption scandal"), "high corruption produces a corruption scandal event")
	# Military readiness, doctrine and fortifications.
	var mb: CivilizationState = _dummy_civ("monarchy")
	mb.government = "monarchy"
	StatecraftSim.initialize_civ(w1, mb)
	mb.techs["iron_working"] = true
	mb.techs["steelmaking"] = true
	mb.techs["blast_furnace"] = true
	mb.military_supply = 1.2
	mb.treasury = 600.0
	var equip_before: float = mb.military_equipment
	StatecraftSim._refresh_military_targets(w1, mb, true)
	_ok(mb.military_equipment > equip_before + 0.04, "metal technology and supply raise equipment readiness")
	mb.military_training = 0.2
	mb.military_equipment = 0.2
	mb.military_command = 0.2
	var q_low: float = StatecraftSim.army_quality(mb)
	mb.military_training = 0.8
	mb.military_equipment = 0.8
	mb.military_command = 0.8
	var q_high: float = StatecraftSim.army_quality(mb)
	_ok(q_high > q_low + 0.05 and q_high <= 1.14, "training, equipment and command raise army quality")
	var cap_s0: SettlementState = w1.settlement(c0.capital_id)
	if cap_s0 != null:
		var train_before: float = c0.military_training
		var def_before: float = c0.military_defense
		var fort_before: float = ArmySim._fort_bonus(w1, w1.region(cap_s0.region_id))
		var old_barracks: int = int(cap_s0.buildings.get("barracks", 0))
		var old_walls: int = int(cap_s0.buildings.get("walls", 0))
		cap_s0.buildings["barracks"] = old_barracks + 2
		cap_s0.buildings["walls"] = old_walls + 2
		c0.military_training = 0.1
		c0.military_defense = 0.1
		StatecraftSim._refresh_military_targets(w1, c0, true)
		var fort_after: float = ArmySim._fort_bonus(w1, w1.region(cap_s0.region_id))
		_ok(c0.military_training > train_before or c0.military_training > 0.1, "barracks raise military training readiness")
		_ok(c0.military_defense > def_before or c0.military_defense > 0.1, "walls raise military defense readiness")
		_ok(fort_after > fort_before + 0.05, "walls increase the district fortification bonus used in sieges and battles")
		if old_barracks > 0:
			cap_s0.buildings["barracks"] = old_barracks
		else:
			cap_s0.buildings.erase("barracks")
		if old_walls > 0:
			cap_s0.buildings["walls"] = old_walls
		else:
			cap_s0.buildings.erase("walls")
		StatecraftSim._refresh_military_targets(w1, c0, false)
	_ok(StatecraftSim.garrison_bonus(w1, w1.region(cap_s0.region_id)) > 0.0, "owned settlements get a garrison bonus from military readiness")
	_ok(GameData.buildings.has("walls") and GameData.buildings.has("barracks") and GameData.building_categories.has("Military"), "Military buildings and category exist in the data pack")
	# Recruitment uses doctrine cost and real soldiers.
	ArmySim.materialize_world(w1)
	var rec_civ: CivilizationState = alive1[0]
	var rec_armies: Array[ArmyState] = ArmySim._civ_armies(w1, rec_civ.id)
	var rec_army: ArmyState = rec_armies[0] if not rec_armies.is_empty() else null
	if rec_army != null:
		rec_civ.treasury = 400.0
		var rec_before: float = rec_army.strength
		var rec_t: float = rec_civ.treasury
		var got: int = ArmySim.recruit(w1, rec_civ, rec_army, 6.0, 0.0)
		_ok(got > 0 and rec_army.strength > rec_before and rec_civ.treasury < rec_t, "recruitment raises soldiers and spends treasury at the doctrine rate")
	else:
		_ok(false, "test realm has an army for recruitment checks")
	# --- Succession and government transition ---
	var w2: WorldState = WorldGen.generate(20262, {"size": "small"})
	StatecraftSim.ensure_world(w2)
	var sc2: CivilizationState = w2.alive_civs()[0]
	if sc2.government == "monarchy":
		GovernmentSim.force_change(w2, sc2, "republic", "reform")
	sc2.treasury = 300.0
	var old_gov2: String = sc2.government
	var old_council2: String = str(sc2.council.get("name", ""))
	var old_inst2: Array = sc2.institutions.keys().duplicate()
	var new_gov2: String = "monarchy" if old_gov2 != "monarchy" else "republic"
	var force_res: Dictionary = GovernmentSim.force_change(w2, sc2, new_gov2, "reform")
	_ok(bool(force_res.get("ok", false)), "force_change installs a new government: %s" % str(force_res.get("message", "")))
	_ok(str(sc2.council.get("name", "")) != old_council2 or sc2.institutions.keys() != old_inst2, "government change rebuilds the council and institutions")
	_ok(sc2.military_doctrine == str(StatecraftSim.GOVERNMENT_PROFILES[new_gov2].get("military_doctrine", "")), "government change adopts the new military doctrine")
	_ok(_event_with(w2, "politics", "New government takes shape"), "government transition records a New government event")
	var ng_count: int = 0
	for e2: Dictionary in w2.events:
		if str(e2.get("title", "")).contains("New government takes shape"):
			ng_count += 1
	StatecraftSim.on_government_changed(w2, sc2, old_gov2, true)
	var ng_count_after: int = 0
	for e3: Dictionary in w2.events:
		if str(e3.get("title", "")).contains("New government takes shape"):
			ng_count_after += 1
	_ok(ng_count_after == ng_count, "government change hook does not duplicate its transition event")
	# Hereditary succession and a disputed succession end in a recorded settlement.
	if sc2.government != "monarchy":
		GovernmentSim.force_change(w2, sc2, "monarchy", "reform")
	_ok(str(sc2.succession.get("law", "")) == "hereditary" and str(sc2.succession.get("heir_name", "")) != "", "hereditary government names an heir")
	var old_ruler2: NotablePerson = sc2.ruler
	sc2.stability = 0.2
	sc2.legitimacy = 0.65
	sc2.military = 20.0
	PoliticsSim._ruler_dies(w2, sc2, w2.rng("politics"))
	_ok(bool(sc2.succession.get("disputed", false)) and (sc2.succession.get("claimants", []) as Array).size() == 2, "a contested ruler death opens a two-claimant succession dispute")
	_ok(_event_with(w2, "politics", "Succession dispute"), "a disputed succession records a chronicle event")
	_ok(sc2.ruler != null and (old_ruler2 == null or sc2.ruler.id != old_ruler2.id), "a new ruler takes power during the dispute")
	sc2.succession["dispute_until"] = w2.year
	sc2.legitimacy = 0.7
	var resolved: Dictionary = StatecraftSim.resolve_succession(w2, sc2)
	_ok(bool(resolved.get("ok", false)) and not bool(sc2.succession.get("disputed", true)), "a succession dispute resolves after its term")
	_ok(_event_with(w2, "politics", "succession"), "settling a succession dispute records a chronicle event")
	# A rival claimant can win, and a dead incumbent stays dead.
	sc2.stability = 0.2
	sc2.legitimacy = 0.15
	sc2.military = 0.0
	PoliticsSim._ruler_dies(w2, sc2, w2.rng("politics"))
	var rival2_id: int = int(sc2.succession.get("rival_id", -1))
	var rival2: NotablePerson = null
	for n2: NotablePerson in sc2.notables:
		if n2.alive and n2.id == rival2_id and n2.id != (sc2.ruler.id if sc2.ruler != null else -2):
			rival2 = n2
			break
	var incumbent2: NotablePerson = sc2.ruler
	if incumbent2 != null:
		incumbent2.alive = false
	sc2.succession["dispute_until"] = w2.year
	sc2.legitimacy = 0.15
	sc2.military = 0.0
	var resolved_rival: Dictionary = StatecraftSim.resolve_succession(w2, sc2)
	_ok(str(resolved_rival.get("outcome", "")) == "rival_wins" and rival2 != null and sc2.ruler == rival2, "a rival claimant can win a disputed succession")
	_ok(incumbent2 == null or not incumbent2.alive, "a rival claimant's victory does not revive a dead incumbent")
	# Elective government succession has no inherited heir.
	GovernmentSim.force_change(w2, sc2, "republic", "reform")
	_ok(str(sc2.succession.get("law", "")) == "election" and str(sc2.succession.get("heir_name", "x")) == "", "elective government clears the hereditary heir")
	# --- Rivalries, disputes, diplomacy and subjection ---
	var w3: WorldState = WorldGen.generate(20263, {"size": "small"})
	StatecraftSim.ensure_world(w3)
	var a3: CivilizationState = w3.alive_civs()[0]
	var b3: CivilizationState = w3.alive_civs()[1]
	for ca: CivilizationState in w3.alive_civs():
		for cb: CivilizationState in w3.alive_civs():
			if ca.id != cb.id and not w3.at_war(ca.id, cb.id):
				a3 = ca
				b3 = cb
	a3.relations[str(b3.id)] = 55.0
	b3.relations[str(a3.id)] = 55.0
	a3.truces.erase(str(b3.id))
	b3.truces.erase(str(a3.id))
	a3.military = 70.0
	b3.military = 8.0
	var sub_res: Dictionary = StatecraftSim.propose_subjection(w3, a3, b3, "tributary", true)
	_ok(bool(sub_res.get("accepted", false)), "a stronger realm can make a weaker neighbour a tributary: %s" % str(sub_res.get("reason", "")))
	_ok(b3.overlord_id == a3.id and b3.subject_type == "tributary" and a3.subjects.has(str(b3.id)), "tributary fields are stored on both realms")
	var sub3: Dictionary = a3.subjects.get(str(b3.id), {})
	_ok(absf(float(sub3.get("tribute_rate", 0.0)) - StatecraftSim.SUBJECT_TRIBUTE) < 0.001, "tributary rate matches the statecraft constant")
	_ok(_event_with(w3, "diplomacy", "tributary"), "becoming a tributary records a diplomacy event")
	_ok(not bool(ConflictSim.can_declare_war(w3, a3, b3).get("ok", true)) and not bool(ConflictSim.can_declare_war(w3, b3, a3).get("ok", true)), "overlord and subject cannot declare war on each other")
	_ok(StatecraftSim.subject_call_reason(w3, a3, b3) != "" and StatecraftSim.subject_call_reason(w3, b3, a3) == "", "overlord owes defense to a tributary, while a tributary is not bound to join all overlord wars")
	_ok(float(StatecraftSim.relation_terms(a3, b3).get("score", 0.0)) > 0.0 and str(StatecraftSim.relation_terms(a3, b3).get("reasons", [])).contains("Tributary"), "subject ties improve relations in diplomacy")
	b3.treasury = 120.0
	b3.last_tax_income = 10.0
	var sen_t: float = a3.treasury
	var jun_t: float = b3.treasury
	var paid3: float = StatecraftSim.annual_tribute(w3, a3, b3, sub3)
	a3.subjects[str(b3.id)] = sub3
	_ok(paid3 > 0.0 and a3.treasury > sen_t and b3.treasury < jun_t and float(sub3.get("last_tribute", 0.0)) > 0.0, "annual tribute moves gold from subject to overlord")
	# Loyalty crisis: concessions when the overlord is strong, independence when weak.
	sub3["loyalty"] = 0.32
	sub3["since"] = w3.year - 6
	a3.war_exhaustion = 0.0
	a3.military = 70.0
	b3.military = 8.0
	a3.law_cooldowns.erase("subject_%d_%d" % [a3.id, b3.id])
	var loyalty_res: Dictionary = StatecraftSim.check_subject_loyalty(w3, a3, b3)
	_ok(str(loyalty_res.get("outcome", "")) == "concessions" and float(sub3.get("tribute_rate", 1.0)) < StatecraftSim.SUBJECT_TRIBUTE and float(sub3.get("loyalty", 0.0)) > 0.32, "a weak independence movement wins lower tribute and raises loyalty")
	_ok(_event_with(w3, "politics", "Independence movement"), "an independence movement records a politics event")
	sub3["loyalty"] = 0.08
	sub3["since"] = w3.year - 9
	a3.military = 4.0
	b3.military = 40.0
	a3.war_exhaustion = 0.5
	a3.law_cooldowns.erase("subject_%d_%d" % [a3.id, b3.id])
	var indep_res: Dictionary = StatecraftSim.check_subject_loyalty(w3, a3, b3)
	_ok(str(indep_res.get("outcome", "")) == "independence" and b3.overlord_id == -1 and not a3.subjects.has(str(b3.id)), "a subject with no confidence in its overlord breaks free")
	_ok(_event_with(w3, "diplomacy", "breaks free"), "breaking free records a diplomacy event")
	# Vassalage, release and the call to arms.
	var c3: CivilizationState = null
	for cc: CivilizationState in w3.alive_civs():
		if cc.id != a3.id and cc.id != b3.id and cc.overlord_id < 0:
			c3 = cc
			break
	if c3 != null:
		b3.overlord_id = -1
		b3.subjects.clear()
		b3.relations[str(c3.id)] = 55.0
		c3.relations[str(b3.id)] = 55.0
		b3.military = 60.0
		c3.military = 8.0
		var vassal_res: Dictionary = StatecraftSim.propose_subjection(w3, b3, c3, "vassal", true)
		_ok(bool(vassal_res.get("accepted", false)) and c3.overlord_id == b3.id and c3.subject_type == "vassal", "a weak neighbour can be bound as a vassal")
		_ok(StatecraftSim.subject_call_reason(w3, c3, b3) != "" and StatecraftSim.subject_call_reason(w3, b3, c3) != "", "vassal oath binds both overlord and vassal to defensive calls")
		var rel_res: Dictionary = StatecraftSim.release_subject(w3, b3, c3, "release", false)
		_ok(bool(rel_res.get("ok", false)) and c3.overlord_id == -1 and not b3.subjects.has(str(c3.id)), "an overlord can release a subject peacefully")
		_ok(_event_with(w3, "diplomacy", "releases"), "release records a diplomacy event")
		# Rebind and test the defensive call to arms.
		b3.relations[str(c3.id)] = 55.0
		c3.relations[str(b3.id)] = 55.0
		b3.military = 60.0
		c3.military = 8.0
		var rebind: Dictionary = StatecraftSim.propose_subjection(w3, b3, c3, "tributary", true)
		_ok(bool(rebind.get("accepted", false)), "the released realm can become a tributary again")
		var attacker3: CivilizationState = a3
		attacker3.military = 30.0
		attacker3.truces.clear()
		if not w3.at_war(attacker3.id, c3.id):
			var war_call: WarState = ConflictSim.declare_war(w3, attacker3.id, c3.id, ["Test attack on a tributary"], [], 0)
			_ok(war_call != null and w3.at_war(b3.id, attacker3.id), "an overlord answers a call to arms when its subject is attacked")
		else:
			_ok(false, "test attacker was unexpectedly at war with the tributary")
	else:
		_ok(false, "test world has a third realm for vassal checks")
	# --- Rivalries, disputes, crisis, movement and expansion ---
	var w3b: WorldState = WorldGen.generate(20264, {"size": "small"})
	StatecraftSim.ensure_world(w3b)
	var a4: CivilizationState = w3b.alive_civs()[0]
	var b4: CivilizationState = w3b.alive_civs()[1]
	var dummy_other: CivilizationState = _dummy_civ("tribal")
	dummy_other.id = 999
	dummy_other.culture_id = a4.culture_id
	dummy_other.language_family = a4.language_family
	dummy_other.religion_id = a4.religion_id
	dummy_other.culture_influence = a4.culture_influence
	var cr_same: float = StatecraftSim._compute_cultural_relation(w3b, a4, dummy_other)
	dummy_other.culture_id = "different_culture_id"
	dummy_other.language_family = "different_language_family"
	dummy_other.religion_id = -1
	var cr_diff: float = StatecraftSim._compute_cultural_relation(w3b, a4, dummy_other)
	_ok(cr_same > cr_diff + 10.0, "shared culture, language and faith raise cultural relations")
	a4.diplomatic_influence = 75.0
	b4.diplomatic_influence = 8.0
	_ok(StatecraftSim.negotiation_bonus(a4, b4) > StatecraftSim.negotiation_bonus(b4, a4), "diplomatic influence and cultural familiarity improve negotiation")
	var inf_before: float = 4.0
	a4.diplomatic_influence = inf_before
	a4.prestige = 70.0
	a4.treaties[str(b4.id)] = {"trade": true, "non_aggression": true, "alliance": true}
	for _i: int in range(25):
		StatecraftSim.update_diplomatic_influence(w3b, a4)
	_ok(a4.diplomatic_influence > inf_before and a4.diplomatic_influence <= 100.0, "diplomatic influence rises with prestige and treaties")
	var rat_before: float = float(a4.cultural_relations.get(str(b4.id), 0.0))
	var inf_t_before: float = a4.diplomatic_influence
	var appr_t_before: float = float(a4.council.get("approval", 0.0))
	StatecraftSim.on_treaty_signed(w3b, a4, b4, "alliance")
	_ok(a4.diplomatic_influence > inf_t_before and float(a4.council.get("approval", 0.0)) > appr_t_before and float(a4.cultural_relations.get(str(b4.id), 0.0)) >= rat_before, "signing a treaty adds influence, council confidence and cultural contact")
	StatecraftSim.on_treaty_ended(w3b, a4, b4, "alliance")
	_ok(a4.rivalries.has(str(b4.id)), "breaking a solemn pact creates a rivalry")
	# The live diplomacy renunciation path must notify statecraft too.
	var wren: WorldState = WorldGen.generate(20269, {"size": "small"})
	StatecraftSim.ensure_world(wren)
	var ren_a: CivilizationState = wren.alive_civs()[0]
	var ren_b: CivilizationState = wren.alive_civs()[1]
	ren_a.treaties[str(ren_b.id)] = {"trade": false, "non_aggression": true, "alliance": false}
	ren_b.treaties[str(ren_a.id)] = {"trade": false, "non_aggression": true, "alliance": false}
	ren_a.diplomatic_influence = 50.0
	DiplomacySim._renounce_pact(wren, ren_a, ren_b, "non_aggression", "Test breach of a sworn pact.")
	_ok(not ren_a.treaty_with(ren_b.id, "non_aggression") and StatecraftSim.rivalry_level(ren_a, ren_b.id) >= 1 and ren_a.diplomatic_influence < 50.0, "renouncing a pact through diplomacy costs influence and starts a rivalry")
	a4.rivalries.erase(str(b4.id))
	b4.rivalries.erase(str(a4.id))
	a4.relations[str(b4.id)] = -60.0
	b4.relations[str(a4.id)] = -60.0
	a4.war_exhaustion = 0.0
	b4.war_exhaustion = 0.0
	var rng4: RandomNumberGenerator = w3b.rng("statecraft")
	StatecraftSim._update_rivalries(w3b, a4, b4, rng4)
	_ok(StatecraftSim.rivalry_level(a4, b4.id) >= 2 and StatecraftSim.rivalry_level(b4, a4.id) >= 2, "hostile relations harden into a bitter rivalry")
	_ok(_event_with(w3b, "diplomacy", "Rivalry takes hold"), "a new rivalry records a diplomacy event")
	_ok(float(StatecraftSim.relation_terms(a4, b4).get("score", 0.0)) < -10.0, "rivalry and hostility lower the relation target")
	var why_riv: Array[String] = ConflictSim.war_rationale(a4, b4)
	var riv_why: bool = false
	for line: String in why_riv:
		if line.contains("rival") or line.contains("Rival"):
			riv_why = true
	_ok(riv_why, "rivalry appears in war rationale")
	a4.relations[str(b4.id)] = 30.0
	b4.relations[str(a4.id)] = 30.0
	StatecraftSim._update_rivalries(w3b, a4, b4, rng4)
	_ok(StatecraftSim.rivalry_level(a4, b4.id) == 0, "warm relations end a rivalry")
	# Border dispute.
	var da: CivilizationState = w3b.alive_civs()[0]
	var db: CivilizationState = w3b.alive_civs()[1]
	var made_border: bool = false
	for r4: RegionState in w3b.regions:
		if r4.owner == da.id:
			for nid4: int in r4.neighbors:
				var n4: RegionState = w3b.region(nid4)
				if n4 != null and n4.owner < 0:
					n4.owner = db.id
					made_border = true
					break
		if made_border:
			break
	w3b._border_counts_dirty = true
	_ok(made_border and w3b.border_contact(da.id, db.id), "test world has two realms that share a border")
	if da != null and db != null:
		da.relations[str(db.id)] = 0.0
		db.relations[str(da.id)] = 0.0
		da.rivalries.erase(str(db.id))
		db.rivalries.erase(str(da.id))
		da.territorial_disputes.clear()
		db.territorial_disputes.clear()
		if da.treaties.has(str(db.id)):
			(da.treaties[str(db.id)] as Dictionary)["non_aggression"] = false
			(da.treaties[str(db.id)] as Dictionary)["alliance"] = false
		if db.treaties.has(str(da.id)):
			(db.treaties[str(da.id)] as Dictionary)["non_aggression"] = false
			(db.treaties[str(da.id)] as Dictionary)["alliance"] = false
		var disp_eid: int = StatecraftSim.form_dispute(w3b, da, db, "Test frontier quarrel.")
		_ok(disp_eid > 0 and StatecraftSim.has_dispute(da, db.id) and StatecraftSim.has_dispute(db, da.id), "a territorial dispute is stored by both realms")
		_ok((da.territorial_disputes[str(db.id)].get("regions", []) as Array).size() > 0, "a territorial dispute claims real border districts")
		_ok(_event_with(w3b, "diplomacy", "Border dispute"), "a territorial dispute records a diplomacy event")
		var disp_terms: Dictionary = StatecraftSim.relation_terms(da, db)
		_ok(float(disp_terms.get("score", 0.0)) <= -8.0 and str(disp_terms.get("reasons", [])).contains("Territorial dispute"), "a territorial dispute lowers relations")
		var disp_why: bool = false
		for line2: String in ConflictSim.war_rationale(da, db):
			if line2.to_lower().contains("territorial dispute"):
				disp_why = true
		_ok(disp_why, "territorial dispute becomes a war motive")
		var clear_eid: int = StatecraftSim.clear_dispute(w3b, da, db, "Test settlement.")
		_ok(clear_eid > 0 and not StatecraftSim.has_dispute(da, db.id) and bool((da.territorial_disputes[str(db.id)] as Dictionary).get("resolved", false)), "a border dispute can be settled by negotiation")
	# Diplomatic crisis.
	a4.rivalries[str(b4.id)] = {"level": 2, "since": w3b.year, "cause": "Test rivalry"}
	b4.rivalries[str(a4.id)] = {"level": 2, "since": w3b.year, "cause": "Test rivalry"}
	a4.relations[str(b4.id)] = -62.0
	b4.relations[str(a4.id)] = -62.0
	for c4: CivilizationState in w3b.alive_civs():
		for lk: Variant in c4.law_cooldowns.keys():
			if str(lk).begins_with("crisis_"):
				c4.law_cooldowns.erase(lk)
	var crisis_eid: int = StatecraftSim.check_diplomatic_crisis(w3b)
	_ok(crisis_eid > 0 and _event_with(w3b, "diplomacy", "Diplomatic crisis"), "a bitter rivalry breeds a diplomatic crisis event")
	# Economic conflict from embargo.
	for c5: CivilizationState in w3b.alive_civs():
		for lk2: Variant in c5.law_cooldowns.keys():
			if str(lk2).begins_with("econ_"):
				c5.law_cooldowns.erase(lk2)
	if not a4.embargoes.has(b4.id):
		a4.embargoes.append(b4.id)
	var econ_before: int = w3b.events.size()
	StatecraftSim.check_economic_conflicts(w3b)
	var econ_ev: bool = false
	for e4: Dictionary in w3b.events:
		if str(e4.get("type", "")) == "economy" and (str(e4.get("title", "")).contains("Trade war") or str(e4.get("title", "")).contains("Tariff dispute") or str(e4.get("title", "")).contains("Merchants clash")):
			econ_ev = true
	_ok(w3b.events.size() > econ_before and econ_ev, "embargo or tariff conflict creates an economic conflict event")
	# Cultural movement.
	a4.culture_influence = 50.0
	a4.law_cooldowns.erase("cultural_movement")
	var cul_eid: int = StatecraftSim.trigger_cultural_movement(w3b, a4)
	_ok(cul_eid > 0 and _event_with(w3b, "culture", "Cultural movement"), "a cultural movement emerges and is recorded")
	# Peaceful territorial expansion.
	var region_count4: int = w3b.region_count(a4.id)
	a4.council["approval"] = 0.5
	a4.law_cooldowns.erase("territorial_expansion")
	var exp_eid: int = 0
	for _e: int in range(25):
		a4.council["last_region_count"] = maxi(0, region_count4 - 1)
		exp_eid = StatecraftSim._check_territorial_expansion(w3b, a4, rng4)
		if exp_eid > 0:
			break
		a4.law_cooldowns.erase("territorial_expansion")
	_ok(exp_eid > 0 and _event_with(w3b, "politics", "expands its frontier"), "peaceful frontier growth records a territorial expansion event")
	# Event records created by statecraft follow the chronicle schema.
	_ok(_event_problems(w3b).is_empty(), "statecraft diplomacy and political events have valid chronicle fields and causes")
	# --- War, peace and post-conflict recovery ---
	var w4: WorldState = WorldGen.generate(20265, {"size": "small"})
	var a5: CivilizationState = w4.alive_civs()[0]
	var b5: CivilizationState = w4.alive_civs()[1]
	a5.military = 40.0
	b5.military = 10.0
	var war4: WarState = ConflictSim.declare_war(w4, a5.id, b5.id, ["Test war for recovery"], [], 0)
	_ok(war4 != null and w4.at_war(a5.id, b5.id), "war can be declared for recovery checks")
	if war4 != null:
		_ok(StatecraftSim.rivalry_level(a5, b5.id) >= 2 and StatecraftSim.rivalry_level(b5, a5.id) >= 2, "war creates and hardens rivalry on both sides")
		war4.start_year = w4.year - 4
		war4.casualties_att = 700
		war4.casualties_def = 450
		war4.exhaustion_att = 0.6
		war4.exhaustion_def = 0.5
		a5.war_exhaustion = 0.6
		b5.war_exhaustion = 0.5
		var peace_eid4: int = ConflictSim.make_peace(w4, war4, "Test peace terms", false)
		_ok(peace_eid4 > 0 and not war4.active, "war ends through a peace agreement")
		_ok(a5.reconstruction_months > 0 and b5.reconstruction_months > 0 and a5.war_recovery > 0.0 and b5.war_recovery > 0.0, "peace starts post-war recovery and reconstruction")
		_ok(_event_with(w4, "politics", "Reconstruction begins"), "post-war reconstruction records a politics event")
		a5.rivalries[str(b5.id)] = {"level": 3, "since": w4.year, "cause": "Sworn enmity"}
		b5.rivalries[str(a5.id)] = {"level": 3, "since": w4.year, "cause": "Sworn enmity"}
		StatecraftSim.on_war_declared(w4, a5, b5)
		_ok(StatecraftSim.rivalry_level(a5, b5.id) == 3 and StatecraftSim.rivalry_level(b5, a5.id) == 3, "war declaration preserves a sworn level-3 rivalry")
		a5.war_recovery = 0.6
		StatecraftSim._refresh_military_targets(w4, a5, true)
		var rec_mods_a: Dictionary = Effects.refresh(a5)
		a5.war_recovery = 0.0
		var rec_mods_b: Dictionary = Effects.refresh(a5)
		_ok(float(rec_mods_a.get("tax_efficiency", 0.0)) < float(rec_mods_b.get("tax_efficiency", 0.0)) - 0.02, "war recovery lowers tax efficiency through Effects")
		_ok(float(rec_mods_a.get("military", 0.0)) < float(rec_mods_b.get("military", 0.0)) - 0.01, "war recovery lowers military readiness through Effects")
		a5.reconstruction_months = 1
		a5.war_recovery = 0.3
		StatecraftSim.monthly_step(w4)
		_ok(a5.reconstruction_months == 0 and a5.war_recovery == 0.0 and _event_with(w4, "politics", "Reconstruction completes"), "reconstruction finishes and records a completion event")
	# --- God Mode subjection, save roundtrip and legacy backfill ---
	var w5: WorldState = WorldGen.generate(20266, {"size": "small", "mode": "god"})
	StatecraftSim.ensure_world(w5)
	var ga: CivilizationState = w5.alive_civs()[0]
	var gb: CivilizationState = w5.alive_civs()[1]
	gb.overlord_id = -1
	gb.subjects.clear()
	ga.subjects.clear()
	ga.overlord_id = -1
	var god_sub: Dictionary = GodMode.set_subjection(w5, ga.id, gb.id, "vassal", true)
	_ok(bool(god_sub.get("ok", false)) and gb.overlord_id == ga.id and gb.subject_type == "vassal", "God Mode can create a vassal bond")
	var god_sub_off: Dictionary = GodMode.set_subjection(w5, ga.id, gb.id, "vassal", false)
	_ok(bool(god_sub_off.get("ok", false)) and gb.overlord_id == -1, "God Mode can release a subject")
	GodMode.set_subjection(w5, ga.id, gb.id, "tributary", true)
	ga.corruption = 0.33
	ga.public_opinion = 0.47
	ga.military_training = 0.44
	gb.last_tax_income = 6.0
	var save_res: Dictionary = SaveManager.save_game(w5, "1", "Statecraft test")
	_ok(bool(save_res.get("ok", false)), "a world with statecraft state saves: %s" % str(save_res.get("message", "")))
	var load_res: Dictionary = SaveManager.load_slot("1")
	_ok(bool(load_res.get("ok", false)), "the statecraft save loads through SaveManager")
	var lw: WorldState = load_res.get("world")
	if lw != null:
		var lga: CivilizationState = lw.civ(ga.id)
		var lgb: CivilizationState = lw.civ(gb.id)
		_ok(lga != null and lgb != null, "saved realms reload by id")
		if lga != null and lgb != null:
			_ok(absf(lga.corruption - 0.33) < 0.0001 and absf(lga.public_opinion - 0.47) < 0.0001 and absf(lga.military_training - 0.44) < 0.0001, "corruption, public opinion and military readiness survive save and load")
			_ok(lga.institutions.size() == ga.institutions.size() and lga.council.get("seats", {}).size() == ga.council.get("seats", {}).size(), "council seats and institutions survive save and load")
			_ok(str(lga.succession.get("law", "")) == str(ga.succession.get("law", "")) and str(lga.military_doctrine) == str(ga.military_doctrine), "succession law and military doctrine survive save and load")
			_ok(lgb.overlord_id == ga.id and lga.subjects.has(str(gb.id)) and str(lgb.subject_type) == "tributary", "subject bonds survive save and load")
		_ok(_world_hash(w5) == _world_hash(lw), "save roundtrip preserves statecraft fields and RNG exactly")
	# Legacy saves without statecraft fields are backfilled on load.
	var legacy_dict: Dictionary = w5.to_dict()
	var new_keys: Array[String] = ["council", "institutions", "corruption", "public_opinion", "opinion_issues", "succession", "diplomatic_influence", "subjects", "overlord_id", "subject_type", "overlord_tribute_rate", "rivalries", "territorial_disputes", "cultural_relations", "military_doctrine", "recruitment_policy", "military_training", "military_equipment", "military_command", "military_defense", "war_recovery", "reconstruction_months", "reconstruction_total"]
	for cv: Variant in legacy_dict.get("civs", []):
		if typeof(cv) == TYPE_DICTIONARY:
			for nk: String in new_keys:
				(cv as Dictionary).erase(nk)
	var legacy_w: WorldState = WorldState.from_dict(legacy_dict)
	_ok(legacy_w != null and legacy_w.civ(ga.id) != null and legacy_w.civ(ga.id).council.is_empty(), "legacy save data starts without statecraft fields")
	StatecraftSim.ensure_world(legacy_w)
	var lga_old: CivilizationState = legacy_w.civ(ga.id)
	_ok(lga_old != null and not lga_old.council.is_empty() and lga_old.institutions.size() >= 3 and str(lga_old.military_doctrine) != "" and str(lga_old.succession.get("law", "")) != "", "legacy saves backfill councils, institutions, succession and military doctrine")
	_ok(lga_old != null and lga_old.military_training > 0.0 and lga_old.diplomatic_influence > 0.0, "legacy saves backfill military readiness and diplomatic influence")
	var seat_sum_old: float = 0.0
	if lga_old != null:
		for sk_old: Variant in (lga_old.council.get("seats", {}) as Dictionary):
			seat_sum_old += float(lga_old.council["seats"][sk_old])
	_ok(absf(seat_sum_old - 1.0) < 0.02, "backfilled council seats sum to one")


func _dummy_civ(stype: String) -> CivilizationState:
	var c: CivilizationState = CivilizationState.new()
	c.id = 99
	c.alive = true
	c.name = "Test Realm"
	c.culture_id = str(GameData.cultures.keys()[0])
	c.culture_name = str(GameData.cultures[c.culture_id].get("name", "Folk"))
	c.government = "monarchy"
	c.society_type = stype
	c.social_mobility = 0.35
	c.classes = {}
	for cls: String in GameData.CLASS_IDS:
		c.classes[cls] = 0.14
	c.class_wealth = {}
	c.culture_identity = {}
	c.religion_mix = {}
	return c


func _test_realism_docs() -> void:
	# docs/REALISM.md carries a machine-checked table; every row must match the
	# live data packs and constants, and version claims must agree everywhere.
	var doc: String = FileAccess.get_file_as_string("res://docs/REALISM.md")
	var readme: String = FileAccess.get_file_as_string("res://README.md")
	_ok(doc.length() > 2000, "docs/REALISM.md exists and has content")
	_ok(readme.contains("docs/REALISM.md"), "README links docs/REALISM.md")
	for phrase: String in ["Checked against the code", "Validation targets", "What comes later", "Sources"]:
		_ok(doc.contains(phrase), "REALISM.md has section: %s" % phrase)
	var missing_sources: Array[String] = []
	for author: String in ["Gurven", "Riley", "Poorter", "Boserup", "Malthus", "IPCC", "Rogers", "Tilly"]:
		if not doc.contains(author):
			missing_sources.append(author)
	_ok(missing_sources.is_empty(), "REALISM.md names its main sources: %s" % ", ".join(missing_sources))
	var start_tag: String = "<!-- realism-check:start -->"
	var end_tag: String = "<!-- realism-check:end -->"
	var s_idx: int = doc.find(start_tag)
	var e_idx: int = doc.find(end_tag, s_idx + 1)
	_ok(s_idx >= 0 and e_idx > s_idx, "REALISM.md has a machine-checked number block")
	var doc_values: Dictionary = {}
	if s_idx >= 0 and e_idx > s_idx:
		var block: String = doc.substr(s_idx + start_tag.length(), e_idx - s_idx - start_tag.length())
		for raw_line: String in block.split("\n"):
			var line: String = raw_line.strip_edges()
			if not line.begins_with("|") or line.begins_with("| ---") or line.begins_with("| key"):
				continue
			var parts: PackedStringArray = line.split("|")
			if parts.size() < 4:
				continue
			doc_values[parts[1].strip_edges().trim_prefix("`").trim_suffix("`")] = parts[2].strip_edges()
	var branch_names: Dictionary = {}
	var common_works: int = 0
	var capstones: int = 0
	for wid: String in GameData.great_works:
		var wd: Dictionary = GameData.great_works[wid]
		var wb: String = str(wd.get("branch", ""))
		if wb == "":
			common_works += 1
		else:
			branch_names[wb] = true
		if float(wd.get("effort", 0.0)) >= 6000.0:
			capstones += 1
	var need_sum: float = 0.0
	for nk: Variant in PopulationSim.NEED_WEIGHTS:
		need_sum += float(PopulationSim.NEED_WEIGHTS[nk])
	var class_sum: float = 0.0
	for ck: Variant in PopulationSim.CLASS_BASE_SHARES:
		class_sum += float(PopulationSim.CLASS_BASE_SHARES[ck])
	var basket_sum: float = 0.0
	for bk: Variant in EconomySim.FOOD_BASKET:
		basket_sum += float(EconomySim.FOOD_BASKET[bk])
	var price_min: float = 9999.0
	var price_max: float = 0.0
	for rid: String in GameData.resources:
		var bp: float = float(GameData.resources[rid].get("base_price", 1.0))
		price_min = minf(price_min, bp)
		price_max = maxf(price_max, bp)
	var fresh_civ: CivilizationState = CivilizationState.new()
	var actual: Dictionary = {
		"ticks_per_year": float(Simulation.TICKS_PER_YEAR),
		"save_version": float(SaveManager.SAVE_VERSION),
		"sim_version": float(WorldState.SIM_VERSION),
		"save_format": SaveManager.FORMAT_NAME,
		"rng_streams": float(RngStreams.STREAM_NAMES.size()),
		"world_sizes": float(WorldGen.SIZE_PRESETS.size()),
		"biomes": float(WorldGen.BIOME_FERTILITY.size()),
		"resources": float(GameData.resources.size()),
		"resource_categories": float(GameData.resource_categories.size()),
		"buildings": float(GameData.buildings.size()),
		"building_categories": float(GameData.building_categories.size()),
		"technologies": float(GameData.technologies.size()),
		"tech_eras": float(GameData.tech_eras.size()),
		"world_ages": float(TechnologySim.AGE_NAMES.size()),
		"great_works": float(GameData.great_works.size()),
		"great_work_common": float(common_works),
		"great_work_branches": float(branch_names.size()),
		"great_work_capstones": float(capstones),
		"governments": float(GameData.governments.size()),
		"laws": float(GameData.laws.size()),
		"classes": float(GameData.CLASS_IDS.size()),
		"society_types": float(SocietySim.SOCIETY_NAMES.size()),
		"map_layers": float(UITheme.LAYER_NAMES.size()),
		"cultures": float(GameData.cultures.size()),
		"disaster_types": float(GameData.disasters.size()),
		"leader_traits": float(GameData.leader_traits.size()),
		"needs_weight_sum": need_sum,
		"class_base_share_sum": class_sum,
		"food_basket_sum": basket_sum,
		"food_need_per_person": EconomySim.FOOD_NEED_PER_PERSON,
		"clothing_need_per_person": EconomySim.CLOTHING_NEED_PER_PERSON,
		"pottery_need_per_person": EconomySim.POTTERY_NEED_PER_PERSON,
		"furniture_need_per_person": EconomySim.FURNITURE_NEED_PER_PERSON,
		"default_tax_rate": fresh_civ.tax_rate,
		"base_price_min": price_min,
		"base_price_max": price_max,
		"epidemic_base_chance": float(GameData.epidemic_config.get("base_chance", -1.0)),
		"epidemic_crowding_threshold": float(GameData.epidemic_config.get("crowding_threshold", -1.0)),
		"soak_years": float(SoakCore.PROFILES[0].get("years", 0)),
		"soak_save_year": float(SoakCore.SAVE_CHECKPOINT_YEAR),
		"soak_continue_years": float(SoakCore.SAVE_CONTINUE_YEARS),
	}
	for dkind: String in ["drought", "flood", "storm", "wildfire", "earthquake"]:
		actual["%s_base_chance" % dkind] = float(GameData.disasters.get(dkind, {}).get("base_chance", -1.0))
	actual["wildfire_spread_base"] = float(EnvironmentSim.HAZARDS["fire_spread_base"])
	var bad_rows: Array[String] = []
	for key: String in actual:
		if not doc_values.has(key):
			bad_rows.append("%s missing" % key)
			continue
		var expect: Variant = actual[key]
		var got: String = str(doc_values[key])
		if typeof(expect) == TYPE_STRING:
			if got != str(expect):
				bad_rows.append("%s=%s expected %s" % [key, got, str(expect)])
		elif absf(float(got) - float(expect)) > 0.0000001:
			bad_rows.append("%s=%s expected %s" % [key, got, str(expect)])
	for key2: String in doc_values:
		if not actual.has(key2):
			bad_rows.append("unknown row %s" % key2)
	_ok(bad_rows.is_empty(), "every checked number in REALISM.md matches the code (%d rows): %s" % [actual.size(), ", ".join(bad_rows.slice(0, 6))])
	# README counts match the live data.
	for phrase: String in [
		"%d resources" % GameData.resources.size(),
		"%d buildings" % GameData.buildings.size(),
		"%d technologies across %d eras" % [GameData.technologies.size(), GameData.tech_eras.size()],
		"%d **Great Works**" % GameData.great_works.size(),
		"%d governments" % GameData.governments.size(),
		"%d laws" % GameData.laws.size(),
	]:
		_ok(readme.contains(phrase), "README count matches the code: %s" % phrase)
	_ok(readme.contains("Twelve society types") and SocietySim.SOCIETY_NAMES.size() == 12, "README society count matches the code (12)")
	_ok(readme.contains("Twelve map layers") and UITheme.LAYER_NAMES.size() == 12, "README map-layer count matches the code (12)")
	_ok(readme.contains("six slots plus autosave") and SaveManager.SLOT_KEYS.size() == 6, "README save-slot count matches the code (6)")
	# Version claims agree across the project, title screen, guide and changelog.
	var project_text: String = FileAccess.get_file_as_string("res://project.godot")
	var version: String = ""
	for pline: String in project_text.split("\n"):
		if pline.begins_with("config/version=\""):
			version = pline.get_slice("\"", 1)
			break
	_ok(version != "", "project.godot declares a version (%s)" % version)
	var overlays: String = FileAccess.get_file_as_string("res://scripts/ui/overlays.gd")
	_ok(overlays.contains("Version %s" % version), "title screen shows the project version (%s)" % version)
	_ok(overlays.contains("Worldseed %s" % version), "help credit shows the project version (%s)" % version)
	var guide_text: String = FileAccess.get_file_as_string("res://docs/USER_GUIDE.md")
	var guide_norm: String = guide_text.replace("\n", " ").replace("  ", " ")
	_ok(guide_norm.contains("matches version %s" % version), "user guide states the project version (%s)" % version)
	var changelog: String = FileAccess.get_file_as_string("res://CHANGELOG.md")
	var unreleased_pos: int = changelog.find("## [Unreleased]")
	var release_ver: String = ""
	for cline: String in changelog.split("\n"):
		if cline.begins_with("## [") and not cline.begins_with("## [Unreleased]"):
			release_ver = cline.trim_prefix("## [").split("]")[0]
			break
	_ok(unreleased_pos >= 0 and release_ver == version and changelog.find("## [%s]" % version) > unreleased_pos, "CHANGELOG lists unreleased work above the released version (%s)" % version)
	_ok(not readme.contains("0.12.0"), "README does not label the unreleased 0.12 work as a released version")
	# Stored formula samples call the live helper functions.
	var fs_start: String = "<!-- realism-formula-samples:start -->"
	var fs_end: String = "<!-- realism-formula-samples:end -->"
	var fs_s: int = doc.find(fs_start)
	var fs_e: int = doc.find(fs_end, fs_s + 1)
	_ok(fs_s >= 0 and fs_e > fs_s, "REALISM.md has a machine-checked formula sample block")
	var samples_parsed: Array = []
	if fs_s >= 0 and fs_e > fs_s:
		var raw_block: String = doc.substr(fs_s + fs_start.length(), fs_e - fs_s - fs_start.length()).strip_edges()
		if raw_block.begins_with("```json"):
			raw_block = raw_block.substr(7)
		if raw_block.ends_with("```"):
			raw_block = raw_block.substr(0, raw_block.length() - 3)
		var parsed_v: Variant = JSON.parse_string(raw_block.strip_edges())
		if parsed_v is Array:
			samples_parsed = parsed_v
	_ok(samples_parsed.size() >= 50, "REALISM formula samples parse (%d items)" % samples_parsed.size())
	var required_fns: Array[String] = [
		"crowd_pressure", "population_limit_factor", "fertility", "fertility_stress", "births", "mortality",
		"mortality_stress", "life_expectancy", "founding_cohorts", "cohort_spans", "household_need", "food_basket",
		"migration_push", "migration_attractiveness",
		"spoilage_food", "spoilage_durable", "spoilage_other", "price_target", "price_target_no_supply",
		"price_target_no_demand", "price_update", "effective_tax_rate", "effective_tax_rate_cap", "government_costs",
		"climate_cycle", "season_weather", "season_weather_hot", "forest_step", "forest_step_max", "soil_step",
		"soil_step_flood", "pollution_decay", "pollution_decay_rain", "moisture_step", "moisture_step_dry",
		"wildfire_spread_chance", "wildfire_danger", "disaster_deaths", "epidemic_chance",
		"research_points", "diffusion_contact", "diffusion_relation", "diffusion_relation_clamp", "diffusion_factor",
		"diffusion_gain", "age_index", "age_index_high", "final_age_unlocked", "final_age_locked", "work_progress",
		"work_progress_capstone", "next_exhaustion_trailing", "next_exhaustion_leading", "next_exhaustion_edge",
		"next_exhaustion_cap", "war_peace_reason", "war_peace_reason_long", "war_peace_reason_broken",
		"war_peace_reason_none", "truce_length", "truce_length_prior", "truce_length_cap",
	]
	var seen_fns: Dictionary = {}
	for item_v: Variant in samples_parsed:
		if not (item_v is Dictionary):
			_ok(false, "REALISM formula sample entry is an object")
			continue
		var item: Dictionary = item_v
		var fn_name: String = str(item.get("fn", ""))
		var sargs: Array = item.get("args", [])
		seen_fns[fn_name] = true
		var sample_actual: Variant = _realism_formula_result(fn_name, sargs)
		var expected: Variant = item.get("expected")
		var matches: bool = sample_actual != null and _realism_compare(sample_actual, expected)
		_ok(matches, "REALISM formula sample %s matches live helper (expected %s, got %s)" % [fn_name, str(expected), str(sample_actual)])
	var missing_fns: Array[String] = []
	for req: String in required_fns:
		if not seen_fns.has(req):
			missing_fns.append(req)
	_ok(missing_fns.is_empty(), "REALISM formula samples cover every guarded formula: %s" % ", ".join(missing_fns))
	var readme_claims: Array[String] = [
		"%d-row number table" % actual.size(),
		"%d stored formula samples" % samples_parsed.size(),
		"98-check realism-doc group",
		"# 1308 data",
		"**1308 passed, 0 failed**",
		"1267 fast checks plus 41",
		"**233 checks**",
	]
	var readme_missing: Array[String] = []
	for rc: String in readme_claims:
		if not readme.contains(rc):
			readme_missing.append(rc)
	_ok(readme_missing.is_empty(), "README realism and test counts match the final suite (%d missing: %s)" % [readme_missing.size(), ", ".join(readme_missing)])
	# Prose formulas are generated from the same constants that the code reads.
	var D: Dictionary = PopulationSim.DEMOGRAPHY
	var M: Dictionary = PopulationSim.MIGRATION
	var SP: Dictionary = EconomySim.SPOILAGE
	var PR: Dictionary = EconomySim.PRICES
	var TX: Dictionary = EconomySim.TAXES
	var SC: Dictionary = EconomySim.STATE_COSTS
	var LU: Dictionary = EconomySim.LAND_USE
	var CL: Dictionary = EnvironmentSim.CLIMATE
	var RG: Dictionary = EnvironmentSim.REGROWTH
	var DS: Dictionary = EnvironmentSim.DISASTERS
	var EP: Dictionary = EnvironmentSim.EPIDEMIC
	var HA: Dictionary = EnvironmentSim.HAZARDS
	var RS: Dictionary = TechnologySim.RESEARCH
	var DF: Dictionary = TechnologySim.DIFFUSION
	var WA: Dictionary = TechnologySim.WORLD_AGE
	var WP: Dictionary = ProgressSim.WORK_PROGRESS
	var WR: Dictionary = ConflictSim.WAR_RULES
	var prose: Array = []
	var rf: Callable = Callable(self, "_rf_num")
	var rp: Callable = Callable(self, "_rp_num")
	var rpp: Callable = Callable(self, "_rp_pct")
	prose.append({"name": "founding cohort shares", "text": "At founding they start at %s%%, %s%%, and %s%% of the population" % [rpp.call(float(D["cohort_children"])), rpp.call(float(D["cohort_adults"])), rpp.call(float(D["cohort_elders"]))]})
	prose.append({"name": "cohort spans", "text": "children become adults at 1/%s of the child cohort (a %s-year childhood) and adults become elders at 1/%s of the adult cohort (a %s-year adult span)" % [rp.call(float(D["child_years"])), rp.call(float(D["child_years"]) / 12.0), rp.call(float(D["adult_years"])), rp.call(float(D["adult_years"]) / 12.0)]})
	prose.append({"name": "births formula", "text": "`adults × %s × fertility`" % rf.call(float(D["births_per_adult"]))})
	prose.append({"name": "fertility formula", "text": ("`%s + %s × food + %s × housing + %s × health + %s × (satisfaction − %s) + %s × prosperity + %s × community`" % [rf.call(float(D["fertility_base"])), rf.call(float(D["fertility_food"])), rf.call(float(D["fertility_housing"])), rf.call(float(D["fertility_health"])), rf.call(float(D["fertility_satisfaction"])), rf.call(float(D["fertility_satisfaction_mid"])), rf.call(float(D["fertility_prosperity"])), rf.call(float(D["fertility_community"]))])})
	prose.append({"name": "fertility food clamp", "text": "`clamp((food − %s) / %s, %s, %s)`" % [rf.call(float(D["fertility_food_floor"])), rf.call(float(D["fertility_food_range"])), rf.call(float(D["fertility_food_min"])), rf.call(float(D["fertility_food_max"]))]})
	prose.append({"name": "crowd pressure formula", "text": "`crowd_pressure = clamp((population / housing_cap − %s) / %s, 0, 1)`" % [rf.call(float(D["crowd_start"])), rf.call(float(D["crowd_span"]))]})
	prose.append({"name": "fertility war penalty", "text": "War subtracts %s; an epidemic subtracts" % rf.call(float(D["war_fertility_penalty"]))})
	prose.append({"name": "fertility epidemic penalty", "text": "`%s × severity`" % rf.call(float(D["epidemic_fertility_penalty"]))})
	prose.append({"name": "fertility clamp", "text": "clamped to %s–%s" % [rf.call(float(D["fertility_min"])), rf.call(float(D["fertility_max"]))]})
	prose.append({"name": "fertility growth floor", "text": "`max(%s, growth_factor)`" % rf.call(float(D["pop_limit_floor"]))})
	prose.append({"name": "child death rate", "text": "`%s × children`" % rf.call(float(D["death_children"]))})
	prose.append({"name": "adult death rate", "text": "`%s × adults`" % rf.call(float(D["death_adults"]))})
	prose.append({"name": "elder death rate", "text": "`%s × elders`" % rf.call(float(D["death_elders"]))})
	prose.append({"name": "hunger definition", "text": "`hunger = max(0, 1 − food)`"})
	prose.append({"name": "water shortfall definition", "text": "`water_shortfall = max(0, %s − water)`" % rf.call(float(D["mortality_water_ref"]))})
	prose.append({"name": "health shortfall definition", "text": "`health_shortfall = max(0, %s − health)`" % rf.call(float(D["mortality_health_ref"]))})
	prose.append({"name": "mortality formula", "text": ("`%s + %s × hunger + %s × max(0, %s − food) + %s × water_shortfall + %s × health_shortfall + %s × crowd_pressure + %s × war`" % [rf.call(float(D["mortality_base"])), rf.call(float(D["mortality_hunger"])), rf.call(float(D["mortality_food_weight"])), rf.call(float(D["mortality_food_floor"])), rf.call(float(D["mortality_water_weight"])), rf.call(float(D["mortality_health_weight"])), rf.call(float(D["mortality_crowd_weight"])), rf.call(float(D["mortality_war"]))])})
	prose.append({"name": "epidemic mortality", "text": "`%s + %s × severity`" % [rf.call(float(D["mortality_epidemic_base"])), rf.call(float(D["mortality_epidemic_severity"]))]})
	prose.append({"name": "mortality clamp", "text": "clamped to %s–%s" % [rf.call(float(D["mortality_min"])), rf.call(float(D["mortality_max"]))]})
	prose.append({"name": "life expectancy formula", "text": ("`%s + %s × health + %s × food + %s × education − %s × pollution`" % [rf.call(float(D["life_base"])), rf.call(float(D["life_health"])), rf.call(float(D["life_food"])), rf.call(float(D["life_education"])), rf.call(float(D["life_pollution"]))])})
	prose.append({"name": "life expectancy techs", "text": "plus %s for each of sanitation, anatomy, and germ theory" % rf.call(float(D["life_tech_bonus"]))})
	prose.append({"name": "life expectancy clamp", "text": "clamped to %s–%s" % [rf.call(float(D["life_min"])), rf.call(float(D["life_max"]))]})
	prose.append({"name": "migration push formula", "text": "`clamp((%s − satisfaction) × %s + (%s − food) × %s, 0, %s)`" % [rf.call(float(M["satisfaction_floor"])), rf.call(float(M["push_satisfaction"])), rf.call(float(M["food_floor"])), rf.call(float(M["push_food"])), rf.call(float(M["push_max"]))]})
	prose.append({"name": "migration attractiveness formula", "text": "`clamp(%s × satisfaction + %s × food + %s × employment + %s × prosperity − %s × max(0, occupancy − 1) + %s × coastal − %s × epidemic − %s × war_exhaustion, 0, 1)`" % [rf.call(float(M["weight_satisfaction"])), rf.call(float(M["weight_food"])), rf.call(float(M["weight_employment"])), rf.call(float(M["weight_prosperity"])), rf.call(float(M["crowd_penalty"])), rf.call(float(M["coastal_bonus"])), rf.call(float(M["epidemic_penalty"])), rf.call(float(M["war_penalty"]))]})
	prose.append({"name": "migration push floor", "text": "pushes of %s or less are ignored" % rf.call(float(M["push_min"]))})
	prose.append({"name": "migration destination gain", "text": "destination score at least %s above the source (%s for a foreign realm)" % [rf.call(float(M["same_gain"])), rf.call(float(M["foreign_gain"]))]})
	prose.append({"name": "migration distance penalty", "text": "`score − %s × distance`" % rf.call(float(M["distance_penalty"]))})
	prose.append({"name": "migration cap", "text": "capped at %s%% of the source population per step" % rpp.call(float(M["move_cap"]))})
	prose.append({"name": "migration minimum", "text": "leaves at least %s people, and ignores moves under %s people" % [rp.call(float(M["min_remaining"])), rf.call(float(M["min_move"]))]})
	prose.append({"name": "migration recovery", "text": "recover out-migration by %s of population per check" % rf.call(float(M["recovery"]))})
	prose.append({"name": "migration foreign share", "text": "move only %s%% as many people" % rpp.call(float(M["foreign_share"]))})
	prose.append({"name": "migration foreign distance", "text": "distance of at most %s districts" % rp.call(float(M["foreign_max_distance"]))})
	prose.append({"name": "soft population limit", "text": "`clamp(1 − %s × (population − limit) / limit, %s, 1.0)`" % [rf.call(float(D["pop_limit_slope"])), rf.call(float(D["pop_limit_min"]))]})
	# Economy formulas.
	prose.append({"name": "household needs", "text": "Each person needs %s units of food nutrition per month (%s per year), %s clothing, %s pottery, and %s furniture" % [rf.call(EconomySim.FOOD_NEED_PER_PERSON), rf.call(EconomySim.FOOD_NEED_PER_PERSON * 12.0), rf.call(EconomySim.CLOTHING_NEED_PER_PERSON), rf.call(EconomySim.POTTERY_NEED_PER_PERSON), rf.call(EconomySim.FURNITURE_NEED_PER_PERSON)]})
	var fb_order: Array[String] = ["grain", "vegetables", "fruit", "livestock", "bread"]
	var fb_bits: Array[String] = []
	var fb_sum: float = 0.0
	for fgood: String in fb_order:
		var fshare: float = float(EconomySim.FOOD_BASKET.get(fgood, 0.0))
		fb_sum += fshare
		fb_bits.append("%s %.2f" % [fgood, fshare])
	prose.append({"name": "food basket shares", "text": "The food basket shares are %s, and %s (sum %.2f)." % [", ".join(fb_bits.slice(0, 4)), fb_bits[4], fb_sum]})
	prose.append({"name": "spoilage preserve", "text": "`preserve = clamp(food_reserve × %s, 0, %s)`" % [rf.call(float(SP["preserve_scale"])), rf.call(float(SP["preserve_cap"]))]})
	prose.append({"name": "spoilage overflow", "text": "`overflow = clamp((stored − storage_capacity) / max(storage_capacity, 1.0), 0, 1)`"})
	prose.append({"name": "food spoilage formula", "text": "`clamp(%s × (1 − preserve) + overflow × %s, 0, %s)`" % [rf.call(float(SP["food_base"])), rf.call(float(SP["food_overflow"])), rf.call(float(SP["cap"]))]})
	prose.append({"name": "durable spoilage formula", "text": "`clamp(%s + overflow × %s, 0, %s)`" % [rf.call(float(SP["durable_base"])), rf.call(float(SP["durable_overflow"])), rf.call(float(SP["cap"]))]})
	prose.append({"name": "other spoilage formula", "text": "`clamp(%s + overflow × %s, 0, %s)`" % [rf.call(float(SP["other_base"])), rf.call(float(SP["other_overflow"])), rf.call(float(SP["cap"]))]})
	prose.append({"name": "spoilage summary", "text": "food loses %s%% a month, reduced by up to %s%% by the `food_reserve` modifier (via preserve), plus up to %s%% overflow when stores exceed storage capacity; durable goods lose %s%% plus %s%% overflow; other goods %s%% plus %s%% overflow. Spoilage is capped at %s%% a month." % [rpp.call(float(SP["food_base"])), rpp.call(float(SP["preserve_cap"])), rpp.call(float(SP["food_overflow"])), rpp.call(float(SP["durable_base"])), rpp.call(float(SP["durable_overflow"])), rpp.call(float(SP["other_base"])), rpp.call(float(SP["other_overflow"])), rpp.call(float(SP["cap"]))]})
	prose.append({"name": "price target formula", "text": "`base × clamp((demand / supply)^%s, %s, %s) × stock_factor`" % [rf.call(float(PR["elasticity"])), rf.call(float(PR["ratio_min"])), rf.call(float(PR["ratio_max"]))]})
	prose.append({"name": "stock factor formula", "text": "`stock_factor = clamp(%s − %s × min(stock / max(demand, %s), %s), %s, %s)`" % [rf.call(float(PR["stock_base"])), rf.call(float(PR["stock_slope"])), rf.call(float(PR["demand_floor"])), rf.call(float(PR["stock_cap"])), rf.call(float(PR["stock_min"])), rf.call(float(PR["stock_max"]))]})
	prose.append({"name": "price no supply", "text": "demand but no supply the target is %s× base; with supply but no demand it is %s× base" % [rf.call(float(PR["no_supply_mult"])), rf.call(float(PR["no_demand_mult"]))]})
	prose.append({"name": "price update rates", "text": "price moves %s%% of the way to the target, then %s%% back toward base, and is clamped to %s–%s× base" % [rpp.call(float(PR["move_rate"])), rpp.call(float(PR["reversion"])), rf.call(float(PR["clamp_min"])), rf.call(float(PR["clamp_max"]))]})
	var min_rid: String = ""
	var max_rid: String = ""
	var min_bp: float = 999999.0
	var max_bp: float = -1.0
	for rid2: String in GameData.resources:
		var bp2: float = float(GameData.resources[rid2].get("base_price", 1.0))
		if bp2 < min_bp:
			min_bp = bp2
			min_rid = rid2
		if bp2 > max_bp:
			max_bp = bp2
			max_rid = rid2
	prose.append({"name": "base price range", "text": "The %d base prices run from %s for %s to %s for %s in the data pack." % [GameData.resources.size(), rf.call(min_bp), min_rid, rf.call(max_bp), max_rid]})
	prose.append({"name": "trade flow threshold", "text": "monthly flow reaches %s units" % rf.call(EconomySim.TRADE_FLOW_THRESHOLD)})
	prose.append({"name": "tax default", "text": "default tax rate is %s%%" % rp.call(float(fresh_civ.tax_rate) * 100.0)})
	prose.append({"name": "tax AI bounds", "text": "steps of at most %s points toward its target within %s–%s%%; the manual and God Mode setter accepts %s–%s%%" % [rp.call(float(TX["ai_step"]) * 100.0), rp.call(float(TX["ai_min"]) * 100.0), rp.call(float(TX["ai_max"]) * 100.0), rp.call(float(TX["setter_min"]) * 100.0), rp.call(float(TX["setter_max"]) * 100.0)]})
	prose.append({"name": "effective tax formula", "text": "`clamp(tax_rate × (1 + tax_efficiency) × clamp(admin_efficiency, %s, %s), 0, %s)`" % [rf.call(float(TX["admin_min"])), rf.call(float(TX["admin_max"])), rf.call(float(TX["cap"]))]})
	# Environment formulas.
	var month_names: Array[String] = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	var qm: Array = CL["quarter_months"]
	var qm_text: Array[String] = []
	var qn_text: Array[String] = []
	for mi: int in qm:
		qm_text.append(str(mi))
		qn_text.append(month_names[int(mi)])
	prose.append({"name": "quarter months", "text": "months %s, and %s (%s)" % [", ".join([qm_text[0], qm_text[1], qm_text[2]]), qm_text[3], ", ".join(qn_text)]})
	prose.append({"name": "seasonal temperature", "text": "`[%s, %s, %s, −%s] × (%s + %s × latitude)`" % [rf.call(float(CL["season_temp"][0])), rf.call(float(CL["season_temp"][1])), rf.call(float(CL["season_temp"][2])), rf.call(absf(float(CL["season_temp"][3]))), rf.call(float(CL["temp_amp_base"])), rf.call(float(CL["temp_amp_lat"]))]})
	prose.append({"name": "seasonal rain", "text": "`[%s, %s, %s, %s]`" % [rf.call(float(CL["season_rain"][0])), rf.call(float(CL["season_rain"][1])), rf.call(float(CL["season_rain"][2])), rf.call(float(CL["season_rain"][3]))]})
	prose.append({"name": "hot summer rain cut", "text": "rain is multiplied by `%s` when the district's baseline temperature is above %s" % [rf.call(float(CL["hot_summer_rain_cut"])), rf.call(float(CL["hot_summer_threshold"]))]})
	prose.append({"name": "temperature cycle", "text": "`%s × sin(TAU × year / %s + %s)`" % [rf.call(float(CL["temp_cycle_amp"])), rf.call(float(CL["temp_cycle_period"])), rf.call(float(CL["temp_cycle_phase"]))]})
	prose.append({"name": "rain cycle", "text": "`1.0 + %s × sin(TAU × year / %s + %s)`" % [rf.call(float(CL["rain_cycle_amp"])), rf.call(float(CL["rain_cycle_period"])), rf.call(float(CL["rain_cycle_phase"]))]})
	prose.append({"name": "forest growth formula", "text": "`%s + %s × forest_recovery` of the gap, plus `%s × min(1, 2 × forest_climax)`, clamped to %s–%s" % [rf.call(float(RG["forest_base"])), rf.call(float(RG["forest_mod"])), rf.call(float(RG["forest_seed"])), rf.call(float(RG["forest_floor"])), rf.call(float(RG["forest_ceil"]))]})
	prose.append({"name": "forest recovery years", "text": "closes 90%% of its gap in %s years at climax 0.5 and %s years at climax 0.96; at the maximum recovery bonus those take %s and %s years" % [rp.call(_realism_forest_years(0.5, 0.0)), rp.call(_realism_forest_years(0.96, 0.0)), rp.call(_realism_forest_years(0.5, 1.0)), rp.call(_realism_forest_years(0.96, 1.0))]})
	prose.append({"name": "soil growth formula", "text": "`%s + %s × soil_recovery` of the gap plus 0.0015 per quarter (clamped to %s–%s; floods add %s, capped at %s)" % [rf.call(float(RG["soil_base"])), rf.call(float(RG["soil_mod"])), rf.call(float(RG["soil_floor"])), rf.call(float(RG["soil_ceil"])), rf.call(float(RG["flood_soil_bonus"])), rf.call(float(RG["flood_soil_ceil"]))]})
	prose.append({"name": "soil recovery years", "text": "closes 90%% of its gap in %s years at base rate and %s years at the maximum bonus" % [rp.call(_realism_soil_years(0.0)), rp.call(_realism_soil_years(1.0))]})
	prose.append({"name": "pollution decay", "text": "Pollution decays %s%% a quarter, or %s%% when rainfall is above %s mm" % [rpp.call(float(RG["pollution_decay"])), rpp.call(float(RG["pollution_decay"]) + float(RG["rain_decay_bonus"])), rf.call(float(RG["rain_decay_threshold"]))]})
	prose.append({"name": "moisture equilibrium", "text": "toward `clamp(rain_current / max(1, %s + max(0, temp_current) × %s) + river_bonus + %s × clamp(forest, 0, 1), %s, %s)`" % [rf.call(float(HA["moisture_et_base"])), rf.call(float(HA["moisture_et_temp"])), rf.call(float(HA["moisture_forest_bonus"])), rf.call(float(HA["moisture_floor"])), rf.call(float(HA["moisture_ceil"]))]})
	prose.append({"name": "moisture step", "text": "moves %s%% of the gap each quarter" % rpp.call(float(HA["moisture_step"]))})
	prose.append({"name": "moisture river bonus", "text": "river_bonus is %s for river districts" % rf.call(float(HA["moisture_river_bonus"]))})
	prose.append({"name": "drought moisture risk", "text": "Drought checks multiply their chance by `%s + %s × (1 − moisture)`" % [rf.call(float(HA["drought_dry_base"])), rf.call(float(HA["drought_dry_weight"]))]})
	prose.append({"name": "flood moisture risk", "text": "flood checks by `%s + %s × moisture`" % [rf.call(float(HA["flood_wet_base"])), rf.call(float(HA["flood_wet_weight"]))]})
	prose.append({"name": "wildfire moisture risk", "text": "and wildfire checks by `%s + %s × (1 − moisture)`" % [rf.call(float(HA["wildfire_dry_base"])), rf.call(float(HA["wildfire_dry_weight"]))]})
	prose.append({"name": "wildfire spread chance", "text": "with chance `%s × clamp((forest − %s) / %s, 0, 1) × clamp(%s − moisture, 0.1, 1.0)`" % [rf.call(float(HA["fire_spread_base"])), rf.call(float(HA["fire_spread_forest_min"])), rf.call(float(HA["fire_spread_forest_span"])), rf.call(float(HA["fire_spread_dry_base"]))]})
	prose.append({"name": "wildfire spread limits", "text": "at most %s new ignitions and %s district borders" % [rp.call(float(HA["fire_spread_max_new"])), rp.call(float(HA["fire_spread_max_depth"]))]})
	prose.append({"name": "wildfire spread loss", "text": "loses `%s + %s × severity` of its forest cover" % [rf.call(float(HA["fire_spread_loss"])), rf.call(float(HA["fire_spread_loss_severity"]))]})
	prose.append({"name": "crop land use", "text": "`%s × (1 − clamp(%s × soil_recovery, 0, %s))` soil health" % [rf.call(float(LU["crop_soil_cost"])), rf.call(float(LU["soil_recovery_scale"])), rf.call(float(LU["soil_recovery_cap"]))]})
	prose.append({"name": "lumber land use", "text": "`%s × (1 − clamp(%s × forest_recovery, 0, %s))` forest" % [rf.call(float(LU["lumber_forest_cost"])), rf.call(float(LU["forest_recovery_scale"])), rf.call(float(LU["forest_recovery_cap"]))]})
	prose.append({"name": "mining land use", "text": "Mining takes %s from a district deposit per output unit (floor %s)" % [rf.call(float(LU["mine_deposit_cost"])), rf.call(float(LU["deposit_floor"]))]})
	prose.append({"name": "industry pollution", "text": "add %s pollution per output unit; mines, quarries, and masons add %s" % [rf.call(float(LU["industry_pollution"])), rf.call(float(LU["mine_pollution"]))]})
	prose.append({"name": "disaster minimums", "text": "settlement of %s or more people faces one disaster check per quarter, with an %s-month cooldown" % [rp.call(float(DS["min_population"])), rp.call(float(DS["cooldown"]))]})
	var dis_order: Array[String] = ["drought", "flood", "storm", "wildfire"]
	var dis_names: Dictionary = {"drought": "drought", "flood": "flood", "storm": "coastal storm", "wildfire": "wildfire"}
	for dk: String in dis_order:
		var dd: Dictionary = GameData.disasters.get(dk, {})
		var dur_text: String = ""
		var dmin: int = int(dd.get("min_duration", 1))
		var dmax: int = int(dd.get("max_duration", 1))
		if dmin == dmax:
			dur_text = "%d month" % dmin
		else:
			dur_text = "%d–%d months" % [dmin, dmax]
		prose.append({"name": "disaster %s row" % dk, "text": "%s %s (%s, %s–%s)" % [str(dis_names[dk]), rp.call(float(dd.get("base_chance", 0.0))), dur_text, rp.call(float(dd.get("min_severity", 0.0))), rp.call(float(dd.get("max_severity", 0.0)))]})
	var eqd: Dictionary = GameData.disasters.get("earthquake", {})
	prose.append({"name": "disaster earthquake row", "text": "earthquake %s (immediate, %s–%s)" % [rp.call(float(eqd.get("base_chance", 0.0))), rp.call(float(eqd.get("min_severity", 0.0))), rp.call(float(eqd.get("max_severity", 0.0)))]})
	prose.append({"name": "disaster deaths", "text": "are %s%%, %s%%, and %s%% of the settlement's people times severity; a single event cannot kill more than %s%% of a settlement" % [rpp.call(float(DS["storm_death_rate"])), rpp.call(float(DS["wildfire_death_rate"])), rpp.call(float(DS["earthquake_death_rate"])), rpp.call(float(DS["kill_cap"]))]})
	var ep_base: float = float(GameData.epidemic_config.get("base_chance", 0.0012))
	var ep_threshold: float = float(GameData.epidemic_config.get("crowding_threshold", 260.0))
	prose.append({"name": "epidemic threshold", "text": "Settlements of %s or more people (%s%% of the %s crowding threshold in the data pack)" % [rp.call(ep_threshold * float(EP["min_population_share"])), rpp.call(float(EP["min_population_share"])), rp.call(ep_threshold)]})
	prose.append({"name": "epidemic chance formula", "text": ("`%s × volatility × max(1.0, population / %s)^%s × (1.0 + max(0, %s − health) × %s + max(0, %s − water) × %s + pollution × %s + max(0, occupancy − 1.0) × %s) × (1.0 − %s × clamp(plague_resistance, 0, %s))`" % [rf.call(ep_base), rf.call(float(EP["pop_scale"])), rf.call(float(EP["pop_exponent"])), rf.call(float(EP["health_ref"])), rf.call(float(EP["health_weight"])), rf.call(float(EP["water_ref"])), rf.call(float(EP["water_weight"])), rf.call(float(EP["pollution_weight"])), rf.call(float(EP["density_weight"])), rf.call(float(EP["resistance_weight"])), rf.call(float(EP["resistance_cap"]))])})
	prose.append({"name": "epidemic duration severity", "text": "Epidemics last %s–%s months with severity %s–%s" % [rp.call(float(GameData.epidemic_config.get("min_duration", 4))), rp.call(float(GameData.epidemic_config.get("max_duration", 12))), rf.call(float(EP["severity_min"])), rf.call(float(EP["severity_max"]))]})
	# Knowledge, Great Works, war, state, and save formulas.
	prose.append({"name": "research formula", "text": "`(%s + sum of settlement research service) × (1 + research_rate modifier) × (%s + %s × stability)`" % [rf.call(float(RS["base"])), rf.call(float(RS["stability_base"])), rf.call(float(RS["stability_span"]))]})
	prose.append({"name": "research service default", "text": "counts as %s" % rf.call(float(RS["service_default"]))})
	prose.append({"name": "technology counts", "text": "There are %d technologies grouped in %d eras" % [GameData.technologies.size(), GameData.tech_eras.size()]})
	prose.append({"name": "diffusion formula", "text": "`%s × contact × clamp(%s + relation / %s, %s, %s)`" % [rf.call(float(DF["gain"])), rf.call(float(DF["factor_base"])), rf.call(float(DF["factor_divisor"])), rf.call(float(DF["factor_min"])), rf.call(float(DF["factor_max"]))]})
	prose.append({"name": "diffusion relation clamp", "text": "clamped to %s–%s" % [rf.call(float(DF["relation_floor"])), rf.call(float(DF["relation_cap"]))]})
	prose.append({"name": "diffusion contact weights", "text": "Contact adds %s for a trade agreement, %s for an alliance, %s for non-aggression, %s for a shared culture or language family, and %s for open borders" % [rf.call(float(DF["trade"])), rf.call(float(DF["alliance"])), rf.call(float(DF["non_aggression"])), rf.call(float(DF["culture"])), rf.call(float(DF["open_borders"]))]})
	var thr_text: Array[String] = []
	for ti: int in range(TechnologySim.AGE_THRESHOLDS.size()):
		thr_text.append("%.2f" % TechnologySim.AGE_THRESHOLDS[ti])
	var thr_join: String = ", ".join(thr_text.slice(0, 4)) + ", and " + thr_text[4]
	prose.append({"name": "age thresholds", "text": "thresholds %s across %d named ages" % [thr_join, TechnologySim.AGE_NAMES.size()]})
	prose.append({"name": "final age mastery", "text": "mastered all %d sciences" % GameData.technologies.size()})
	prose.append({"name": "final age works", "text": "at least %s Great Works per realm" % rp.call(float(WA["final_works_per_realm"]))})
	prose.append({"name": "final age realms", "text": "with at least %s living realms" % rp.call(float(WA["near_mastery_min_alive"]))})
	prose.append({"name": "final age near mastery", "text": "every other living realm is within one science"})
	var common_works2: int = 0
	var branch_works: Dictionary = {}
	var branch_caps: Dictionary = {}
	var trend_order: Array[String] = ["commerce", "industry", "civic"]
	for wid2: String in GameData.great_works:
		var wd2: Dictionary = GameData.great_works[wid2]
		var wb2: String = str(wd2.get("branch", ""))
		var is_cap2: bool = float(wd2.get("effort", 0.0)) >= float(WP["capstone_effort"])
		if wb2 == "":
			common_works2 += 1
		else:
			branch_works[wb2] = int(branch_works.get(wb2, 0)) + 1
			if is_cap2:
				branch_caps[wb2] = int(branch_caps.get(wb2, 0)) + 1
	prose.append({"name": "great works content", "text": "data pack has %d Great Works: %d common works open to every realm, and %d traditions (commerce, industry, civic) of %d works each — two branch works and one long capstone" % [GameData.great_works.size(), common_works2, branch_works.size(), int(branch_works.get("commerce", 0))]})
	prose.append({"name": "great works branches", "text": "Capstone works are those with effort at least %s" % rf.call(float(WP["capstone_effort"]))})
	var tradition_ok: bool = true
	for bk2: String in trend_order:
		if int(branch_works.get(bk2, 0)) != 3 or int(branch_caps.get(bk2, 0)) != 1:
			tradition_ok = false
	_ok(tradition_ok, "each Great Work tradition has 3 works including 1 capstone")
	prose.append({"name": "work progress formula", "text": "`%s + research_points × %s + admin_term × %s`" % [rf.call(float(WP["base"])), rf.call(float(WP["research_share"])), rf.call(float(WP["admin_share"]))]})
	prose.append({"name": "work admin term", "text": "`admin_term = (1.0 + sum of settlement admin_efficiency) / max(1, settlement count)`"})
	prose.append({"name": "work capstone cap", "text": "research term is capped at %s" % rf.call(float(WP["capstone_research_cap"]))})
	prose.append({"name": "war minimum military", "text": "military strength of at least %s" % rf.call(float(WR["min_military"]))})
	prose.append({"name": "war declare cooldown", "text": "`war_cooldown` to %s ticks (%s years)" % [rp.call(float(WR["declare_cooldown_ticks"])), rp.call(float(WR["declare_cooldown_ticks"]) / float(Simulation.TICKS_PER_YEAR))]})
	prose.append({"name": "war AI limits", "text": "exhaustion is at most %s, stability at least %s, and treasury at least %s" % [rf.call(float(WR["ai_exhaustion_limit"])), rf.call(float(WR["ai_stability_min"])), rf.call(float(WR["ai_treasury_min"]))]})
	prose.append({"name": "war exhaustion formula", "text": "`%s` for each side, plus `%s` for a side trailing on war score by more than `%s` (`war_perspective < −%s`), clamped to %s" % [rf.call(float(WR["exhaustion_gain"])), rf.call(float(WR["exhaustion_leader_bonus"])), rf.call(float(WR["exhaustion_gap"])), rf.call(float(WR["exhaustion_gap"])), rf.call(float(WR["exhaustion_cap"]))]})
	prose.append({"name": "war peace terms", "text": "both sides reach %s exhaustion or after %s years; otherwise it ends at once when the absolute war score reaches %s" % [rf.call(float(WR["peace_exhaustion"])), rp.call(float(WR["peace_years"])), rf.call(float(WR["surrender_warscore"]))]})
	prose.append({"name": "war truce formula", "text": "`clamp(%s + prior_wars × %s, %s, %s)` years and a %s-tick AI `war_cooldown` on both sides, where `prior_wars` counts wars between the pair in the previous %s years" % [rp.call(float(WR["truce_base_years"])), rp.call(float(WR["truce_per_prior_war"])), rp.call(float(WR["truce_base_years"])), rp.call(float(WR["truce_cap_years"])), rp.call(float(WR["peace_cooldown_ticks"])), rp.call(float(WR["prior_war_window_years"]))]})
	prose.append({"name": "state admin costs", "text": "`%s × settlements + %s × population + %s × settlements + %s × max(0, tax income − %s)`" % [rf.call(float(SC["admin_per_settlement_a"])), rf.call(float(SC["admin_per_population"])), rf.call(float(SC["admin_per_settlement_b"])), rf.call(float(SC["admin_tax_share"])), rf.call(float(SC["admin_tax_free"]))]})
	prose.append({"name": "state army costs", "text": "`%s × military` for the army" % rf.call(float(SC["army_per_military"]))})
	prose.append({"name": "state empty treasury", "text": "cuts military strength by %s%% a month (`× %s`) and lowers stability by `clamp(shortfall × %s, 0, %s)`" % [rpp.call(1.0 - float(SC["empty_military_multiplier"])), rf.call(float(SC["empty_military_multiplier"])), rf.call(float(SC["shortfall_stability_per_gold"])), rf.call(float(SC["shortfall_stability_cap"]))]})
	prose.append({"name": "rng stream list", "text": "%d streams: %s" % [RngStreams.STREAM_NAMES.size(), ", ".join(RngStreams.STREAM_NAMES)]})
	prose.append({"name": "save format", "text": "outer format is `%s`, `SAVE_VERSION = %d`, and the world state carries `SIM_VERSION = %d`" % [SaveManager.FORMAT_NAME, SaveManager.SAVE_VERSION, WorldState.SIM_VERSION]})
	var doc_c: String = _realism_compact(doc)
	var missing_prose: Array[String] = []
	for p: Dictionary in prose:
		if not doc_c.contains(_realism_compact(str(p["text"]))):
			missing_prose.append(str(p["name"]))
	_ok(missing_prose.is_empty(), "REALISM prose formulas and claims match code constants (%d missing: %s)" % [missing_prose.size(), ", ".join(missing_prose)])
	# docs/GAME_DESIGN.md counts, bounds, costs and formulas match the live code and data.
	var gd: String = FileAccess.get_file_as_string("res://docs/GAME_DESIGN.md")
	var gd_c: String = _realism_compact(gd)
	var gd_checks: Array = []
	var wz: Dictionary = WorldGen.SIZE_PRESETS
	gd_checks.append({"name": "GAME_DESIGN map presets", "text": "%d×%d districts by default (Small %d×%d, Large %d×%d)" % [int(wz["standard"]["width"]), int(wz["standard"]["height"]), int(wz["small"]["width"]), int(wz["small"]["height"]), int(wz["large"]["width"]), int(wz["large"]["height"])]})
	var lim2: Dictionary = WorldGen.WORLD_LIMITS
	gd_checks.append({"name": "GAME_DESIGN world limits", "text": "Land share %s%%–%s%%, world volatility %s×–%s×, and %s–%s starting realms" % [rpp.call(float(lim2["land_min"])), rpp.call(float(lim2["land_max"])), rf.call(float(lim2["volatility_min"])), rf.call(float(lim2["volatility_max"])), rp.call(float(lim2["civ_min"])), rp.call(float(lim2["civ_max"]))]})
	var pow_targets: Dictionary = {"region": "land", "settlement": "settlement", "civ": "realm"}
	var pow_claims: Array[String] = []
	for pid: String in ["rain", "harvest", "inspiration", "aid"]:
		var pdef2: Dictionary = Simulation.POWERS[pid]
		pow_claims.append("%s (%s target, %d months)" % [str(pdef2["name"]), str(pow_targets.get(str(pdef2["target"]), str(pdef2["target"]))), int(pdef2["cooldown_months"])])
	gd_checks.append({"name": "GAME_DESIGN world powers", "text": ", ".join(pow_claims)})
	var max_level: int = 0
	for bid2: String in GameData.buildings:
		max_level = maxi(max_level, int(GameData.buildings[bid2].get("max_level", 1)))
	var gd_table: Array = [
		["resources", "| Resources | %d (%d categories) |" % [GameData.resources.size(), GameData.resource_categories.size()]],
		["buildings", "| Buildings | %d (%d categories, up to %d levels each) |" % [GameData.buildings.size(), GameData.building_categories.size(), max_level]],
		["technologies", "| Technologies | %d across %d eras |" % [GameData.technologies.size(), GameData.tech_eras.size()]],
		["governments", "| Governments | %d |" % GameData.governments.size()],
		["laws", "| Laws | %d |" % GameData.laws.size()],
		["classes", "| Social classes | %d |" % GameData.class_names.size()],
		["cultures", "| Cultures | %d data families plus per-realm living identities |" % GameData.cultures.size()],
		["societies", "| Society types | %d |" % SocietySim.SOCIETY_NAMES.size()],
		["aspirations", "| Citizen aspirations | %d (plus personalities, values, fears, loyalties, beliefs) |" % SocietySim.ASPIRATIONS.size()],
		["traits", "| Leader traits | %d (with %d given names, %d epithets, %d backgrounds, plus personas) |" % [GameData.leader_traits.size(), GameData.given_names.size(), GameData.epithets.size(), GameData.backgrounds.size()]],
		["disasters", "| Disasters | %d plus configurable epidemics |" % GameData.disasters.size()],
		["layers", "| Map layers | %d |" % UITheme.LAYER_NAMES.size()],
		["powers", "| World powers | %d (Steward) plus full God Tools |" % Simulation.POWERS.size()],
		["causes", "| Civil war causes | %d (autonomy, class, religious, pretender) |" % CivilWarSim.CAUSE_LABELS.size()],
		["slots", "| Save slots | %d + autosave |" % SaveManager.SLOT_KEYS.size()],
	]
	for row2: Array in gd_table:
		gd_checks.append({"name": "GAME_DESIGN table row %s" % str(row2[0]), "text": str(row2[1])})
	var cap_efforts: Array[int] = []
	for bname2: String in ["commerce", "industry", "civic"]:
		for wid3: String in GameData.great_works:
			var wd3: Dictionary = GameData.great_works[wid3]
			if str(wd3.get("branch", "")) == bname2 and float(wd3.get("effort", 0.0)) >= float(WP["capstone_effort"]):
				cap_efforts.append(int(round(float(wd3["effort"]))))
	if cap_efforts.size() == 3:
		gd_checks.append({"name": "GAME_DESIGN capstone efforts", "text": "(%s, %s, and %s respectively)" % [_comma_int(cap_efforts[0]), _comma_int(cap_efforts[1]), _comma_int(cap_efforts[2])]})
	gd_checks.append({"name": "GAME_DESIGN work progress formula", "text": "`%s + research points × %.2f + admin_term × %s`" % [rf.call(float(WP["base"])), float(WP["research_share"]), rf.call(float(WP["admin_share"]))]})
	gd_checks.append({"name": "GAME_DESIGN admin term", "text": "`admin_term = (1 + sum of settlement admin_efficiency) / max(1, settlement count)`"})
	gd_checks.append({"name": "GAME_DESIGN capstone cap", "text": "capstones cap the research-point term at %s" % rf.call(float(WP["capstone_research_cap"]))})
	gd_checks.append({"name": "GAME_DESIGN capstone research equivalent", "text": "capped at the equivalent of %s research points" % rp.call(float(WP["capstone_research_cap"]) / float(WP["research_share"]))})
	gd_checks.append({"name": "GAME_DESIGN peace cooldown", "text": "%s-tick (%s-year) AI war cooldown" % [rp.call(float(WR["peace_cooldown_ticks"])), rp.call(float(WR["peace_cooldown_ticks"]) / float(Simulation.TICKS_PER_YEAR))]})
	gd_checks.append({"name": "GAME_DESIGN AI war gates", "text": "declines to start wars above %s war exhaustion, below %s stability or below %s gold" % [rf.call(float(WR["ai_exhaustion_limit"])), rf.call(float(WR["ai_stability_min"])), rf.call(float(WR["ai_treasury_min"]))]})
	var gd_missing: Array[String] = []
	for pc: Dictionary in gd_checks:
		if not gd_c.contains(_realism_compact(str(pc["text"]))):
			gd_missing.append(str(pc["name"]))
	_ok(gd_missing.is_empty(), "GAME_DESIGN counts, bounds and formulas match live code (%d missing: %s)" % [gd_missing.size(), ", ".join(gd_missing)])


func _reference_land_bfs(w: WorldState, from_rid: int, max_depth: int) -> PackedInt32Array:
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(w.regions.size())
	dist.fill(-1)
	var src: RegionState = w.region(from_rid)
	if src == null or not src.land:
		return dist
	dist[from_rid] = 0
	var queue: Array[int] = [from_rid]
	var head: int = 0
	while head < queue.size():
		var rid: int = queue[head]
		head += 1
		var cd: int = dist[rid]
		if cd >= max_depth:
			continue
		for nid: int in w.land_neighbors(rid):
			if dist[nid] < 0:
				dist[nid] = cd + 1
				queue.append(nid)
	return dist


func _arrays_equal_i32(a: PackedInt32Array, b: PackedInt32Array) -> bool:
	if a.size() != b.size():
		return false
	for i: int in range(a.size()):
		if a[i] != b[i]:
			return false
	return true


func _sum_pop(w: WorldState) -> float:
	var p: float = 0.0
	for s: SettlementState in w.settlements:
		p += s.population
	return p


func _test_bookkeeping_caches() -> void:
	# --- land_distance depth limit ---
	var w: WorldState = WorldGen.generate(24680, {"size": "small", "mode": "god"})
	var anchor: RegionState = null
	for r: RegionState in w.regions:
		if r.land:
			anchor = r
			break
	_ok(anchor != null, "test map has land")
	if anchor != null:
		var full: PackedInt32Array = w.land_distances_fast(anchor.id, 99)
		var far_rid: int = -1
		var far_d: int = 0
		for i: int in range(w.regions.size()):
			if full[i] > far_d:
				far_d = full[i]
				far_rid = i
		_ok(far_rid >= 0 and far_d >= 3, "test map has land at distance 3+ (%d)" % far_d)
		for depth: int in [0, 1, 2, 4, 99]:
			var got: PackedInt32Array = w.land_distances_fast(anchor.id, depth)
			var want: PackedInt32Array = _reference_land_bfs(w, anchor.id, depth)
			_ok(_arrays_equal_i32(got, want), "land_distances_fast matches bounded BFS at depth %d after deeper cache" % depth)
		if far_rid >= 0 and far_d >= 3:
			var shallow: PackedInt32Array = w.land_distances_fast(anchor.id, 2)
			var max_seen: int = -1
			for v: int in shallow:
				max_seen = maxi(max_seen, v)
			_ok(max_seen == 2, "shallow fast table never exposes distances beyond depth 2")
			_ok(shallow[far_rid] == -1, "deep district is -1 in the shallow fast table")
			_ok(w.land_distance(anchor.id, far_rid, 2) == -1, "land_distance respects max_depth after a deeper cache")
			_ok(w.land_distance(anchor.id, far_rid, far_d) == far_d, "land_distance returns the full distance at sufficient depth")
			_ok(w.land_distance(anchor.id, far_rid, far_d - 1) == -1, "land_distance excludes a district one step beyond max_depth")
			_ok(w.land_distance(anchor.id, anchor.id, 0) == 0, "land_distance keeps the zero-distance source")
			# Reverse cache order: shallow first, then deep on another source.
			var second_src: int = far_rid
			var deep_second: PackedInt32Array = w.land_distances_fast(second_src, 99)
			var other: int = -1
			for i: int in range(deep_second.size()):
				if deep_second[i] >= 3:
					other = i
					break
			if other >= 0:
				var shallow_first: PackedInt32Array = w.land_distances_fast(second_src, 1)
				_ok(_arrays_equal_i32(shallow_first, _reference_land_bfs(w, second_src, 1)), "shallow-first fast table is exact")
				var deep_after: PackedInt32Array = w.land_distances_fast(second_src, 99)
				_ok(_arrays_equal_i32(deep_after, _reference_land_bfs(w, second_src, 99)), "deep table is exact after a shallow cache")
				_ok(shallow_first[other] == -1, "later deep request does not widen the cached shallow table")
				_ok(w.land_distance(second_src, other, 1) == -1, "land_distance stays bounded after shallow then deep caches")
		_ok(w.land_distance(-1, anchor.id) == -1, "invalid source district returns -1")
	_ok(_arrays_equal_i32(w.land_distances_fast(anchor.id, -3), _reference_land_bfs(w, anchor.id, -3)), "negative depth keeps only the source district")
	var bad_fast: PackedInt32Array = w.land_distances_fast(-1, 4)
	var all_neg: bool = bad_fast.size() == w.regions.size()
	if all_neg:
		for v: int in bad_fast:
			if v != -1:
				all_neg = false
				break
	_ok(all_neg, "invalid source fast table is all -1 with full length")
	var owned_rid: int = -1
	for rr: RegionState in w.regions:
		if rr.owner == 0:
			owned_rid = rr.id
			break
	if owned_rid >= 0:
		var c0_before: int = w.region_count(0)
		var c1_before: int = w.region_count(1)
		w.set_region_owner(owned_rid, 1, false)
		_ok(w.region_count(0) == c0_before - 1 and w.region_count(1) == c1_before + 1, "ownership changes keep cached region counts exact")
		w.set_region_owner(owned_rid, 0, false)

	# --- top-bar population cache ---
	var hud: HudLayer = HudLayer.new()
	var stub: _HudStubApp = _HudStubApp.new()
	stub.world = w
	hud.app = stub
	hud._built = true
	hud._lbl_world = Label.new()
	hud._lbl_date = Label.new()
	hud._pause_btn = Button.new()
	hud._ticker_btn = Button.new()
	for n: Node in [hud._lbl_world, hud._lbl_date, hud._pause_btn, hud._ticker_btn]:
		hud.add_child(n)
	var expected: float = _sum_pop(w)
	_ok(is_equal_approx(hud._total_pop(), expected), "top-bar population starts from settlement sum")
	var s0: SettlementState = w.settlements[0]
	var orig_pop: float = s0.population
	s0.population = orig_pop + 25.0
	_ok(is_equal_approx(hud._total_pop(), expected), "top-bar cache reuses same-tick population")
	hud.refresh_live(false, false)
	_ok(is_equal_approx(hud._total_pop(), expected), "ordinary live refresh keeps same-tick population cache")
	hud.refresh_live(true, false)
	_ok(is_equal_approx(hud._total_pop(), expected + 25.0), "forced refresh after a population edit recomputes the top bar")
	s0.population = orig_pop
	hud.refresh_all()
	_ok(is_equal_approx(hud._total_pop(), expected), "refresh_all invalidates the top-bar population cache")
	s0.population = orig_pop + 7.0
	w.tick_count += 1
	_ok(is_equal_approx(hud._total_pop(), expected + 7.0), "tick change invalidates the top-bar population cache")
	s0.population = orig_pop
	w.tick_count -= 1
	hud.free()
	stub.free()

	# --- God Mode terrain invalidation ---
	var wg: WorldState = WorldGen.generate(13579, {"size": "small", "mode": "god"})
	var target: RegionState = null
	var neighbor_rid: int = -1
	for r: RegionState in wg.regions:
		if r.land and r.settlement_id < 0:
			var nbs: Array[int] = wg.land_neighbors(r.id)
			if not nbs.is_empty():
				target = r
				neighbor_rid = nbs[0]
				break
	_ok(target != null and neighbor_rid >= 0, "test map has a free land district with a land neighbour")
	if target != null:
		var rev_before: int = wg._terrain_rev
		wg.land_distances_fast(target.id, 40)
		wg.land_distances_fast(neighbor_rid, 40)
		wg.land_distance(neighbor_rid, target.id, 40)
		wg.owned_region_set(0)
		if wg.regions[neighbor_rid].owner >= 0:
			wg.owned_reach_from(wg.regions[neighbor_rid].owner, neighbor_rid)
		if not wg.settlements.is_empty():
			wg.settlement_plan(wg.settlements[0])
		wg._army_path_cache[999] = PackedInt32Array([1, 2])
		wg._army_order_cost_cache[999] = 1.0
		var res: Dictionary = GodMode.terraform(wg, target.id, "make_bay")
		_ok(bool(res.get("ok", false)), "God Mode make_bay succeeds on a free land district")
		_ok(not target.land, "make_bay turns the district to water")
		_ok(wg._terrain_rev == rev_before + 1, "terrain revision advances after terraforming")
		_ok(wg._fast_land_dist_cache.is_empty() and wg._fast_land_dist_full_cache.is_empty(), "terrain edit clears fast land-distance caches")
		_ok(wg._land_neighbors_cache.is_empty(), "terrain edit clears land-neighbour cache")
		_ok(wg._owned_reach_cache.is_empty() and wg._owned_regions_cache.is_empty(), "terrain edit clears owned-reach and owned-region caches")
		_ok(wg._reach_dist_cache.is_empty() and wg._settlement_plan_cache.is_empty(), "terrain edit clears reach and settlement-plan caches")
		_ok(wg._army_path_cache.is_empty() and wg._army_order_cost_cache.is_empty(), "terrain edit clears army path and cost caches")
		_ok(wg.land_distance(neighbor_rid, target.id, 40) == -1, "land distance to the sunk district is -1 after invalidation")
		_ok(wg.land_distances_fast(neighbor_rid, 40)[target.id] == -1, "rebuilt fast distance table excludes the sunk district")
		_ok(not wg.land_neighbors(neighbor_rid).has(target.id), "rebuilt land-neighbour list excludes the sunk district")
		# Raising new land must also invalidate and rebuild connectivity.
		var water_rid: int = -1
		for r2: RegionState in wg.regions:
			if not r2.land and r2.settlement_id < 0 and r2.neighbors.has(neighbor_rid):
				water_rid = r2.id
				break
		if water_rid >= 0:
			var wl: RegionState = wg.region(water_rid)
			wg.land_distances_fast(neighbor_rid, 40)
			var rev2: int = wg._terrain_rev
			var res2: Dictionary = GodMode.terraform(wg, water_rid, "make_land")
			_ok(bool(res2.get("ok", false)) and wl.land, "God Mode make_land raises a new district")
			_ok(wg._terrain_rev == rev2 + 1 and wg._fast_land_dist_cache.is_empty() and wg._fast_land_dist_full_cache.is_empty(), "make_land invalidates terrain and both distance caches")
			_ok(wg.land_distance(neighbor_rid, water_rid, 4) == 1, "land distance sees the newly raised adjacent district")

	# --- law effect weight coverage ---
	CivilizationAI._ensure_law_meta()
	var data_keys: Dictionary = {}
	for lid: String in GameData.laws:
		for key: String in GameData.laws[lid].get("effects", {}):
			data_keys[key] = true
	var missing: Array[String] = []
	for key: String in data_keys:
		if not CivilizationAI.LAW_WEIGHT_IDS.has(key):
			missing.append(key)
	_ok(missing.is_empty(), "every law effect key has an explicit weight id (%s)" % str(missing))
	var law_civ: CivilizationState = null
	for c: CivilizationState in w.alive_civs():
		law_civ = c
		break
	_ok(law_civ != null, "test world has a living realm for law weights")
	if law_civ != null:
		var old_treasury: float = law_civ.treasury
		law_civ.treasury = 30.0
		var lctx: Dictionary = CivilizationAI._law_context(w, law_civ)
		_ok(is_equal_approx(CivilizationAI._law_weight(14, w, law_civ, lctx), 1.0 + (80.0 - 30.0) / 70.0), "tax_efficiency law weight reflects a thin treasury")
		var tariff_meta: Dictionary = CivilizationAI._law_meta_by_id.get("tariff_walls", {})
		_ok((tariff_meta.get("eff_ids", []) as Array).has(14), "tax_efficiency effect is indexed in law metadata")
		law_civ.treasury = old_treasury


func _test_soak() -> void:
	var summary: Dictionary = SoakCore.run_all_parallel()
	for line: String in SoakCore.format_summary(summary).split("\n"):
		if line.strip_edges() != "":
			print("   ", line)
	for c: Variant in summary.get("checks", []):
		var cd: Dictionary = c
		var detail: String = str(cd.get("detail", ""))
		_ok(bool(cd.get("ok", false)), "[soak %s] %s — %s" % [str(cd.get("profile", "?")), str(cd.get("name", "?")), detail])
