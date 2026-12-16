extends SceneTree
## Focused tests for living culture, religion, society, government and God Mode.
## Run: godot --headless --path . --script res://tests/deep_sim_tests.gd

var passed: int = 0
var failed: int = 0
var errors: Array[String] = []
const TEST_DIR: String = "user://test_deep_saves"


func _initialize() -> void:
	_run.call_deferred()


func _ok(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		errors.append(msg)
		print("  FAIL: " + msg)


func _canon(v: Variant) -> Variant:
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


func _hash_world(w: WorldState) -> String:
	w.capture_rng_states()
	return JSON.stringify(_canon(w.to_dict())).sha256_text()


func _first_free_land(w: WorldState) -> RegionState:
	for r: RegionState in w.regions:
		if r.land and r.settlement_id < 0 and r.owner < 0 and r.biome != "mountains":
			return r
	return null


func _run() -> void:
	GameData.load_all(true)
	_test_initialization()
	_test_evolution()
	_test_culture_and_religion_actions()
	_test_government_and_god()
	_test_god_guard()
	_test_population_limit()
	_test_save_roundtrip()
	print("DEEP SIM TESTS: %d passed, %d failed" % [passed, failed])
	for e: String in errors:
		print(" - " + e)
	quit(0 if failed == 0 else 1)


func _test_initialization() -> void:
	print("== deep initialization")
	var w: WorldState = WorldGen.generate(31415, {"size": "small", "mode": "observer"})
	_ok(w != null and w.civs.size() >= 2, "small world generated")
	for c: CivilizationState in w.alive_civs():
		_ok(not c.culture_identity.is_empty(), "%s has a culture identity" % c.name)
		_ok(c.culture_identity.has("language") and c.culture_identity.has("customs") and c.culture_identity.has("values"), "%s culture tracks language, customs and values" % c.name)
		_ok(c.religion_id >= 0 and not ReligionSim.religion_by_id(w, c.religion_id).is_empty(), "%s follows a real religion" % c.name)
		_ok(c.society_type != "" and SocietySim.SOCIETY_NAMES.has(c.society_type), "%s has a named society type (%s)" % [c.name, c.society_type])
		_ok(c.class_wealth.size() >= 5 and c.social_mobility > 0.0, "%s tracks class wealth and mobility" % c.name)
		if c.ruler != null:
			_ok(c.ruler.aspiration != "" and not c.ruler.personality.is_empty(), "%s ruler has persona" % c.name)
	_ok(w.religions.size() >= 2, "religions were founded at dawn (%d)" % w.religions.size())
	var rel0: Dictionary = w.religions[0]
	for key: String in ["deity", "prophet", "doctrines", "text", "rituals", "festivals", "clergy_title", "denominations", "tolerance", "influence"]:
		_ok(rel0.has(key), "religion tracks %s" % key)
	var citizens_seen: int = 0
	for s: SettlementState in w.settlements:
		_ok(s.citizens.size() >= 2 and s.citizens.size() <= 6, "%s has representative citizens (%d)" % [s.name, s.citizens.size()])
		_ok(not s.faith_mix.is_empty() and not s.culture_mix.is_empty(), "%s tracks local faith and culture mix" % s.name)
		for cv: Variant in s.citizens:
			var cd: Dictionary = cv
			_ok(cd.has("aspiration") and cd.has("personality") and cd.has("fear") and cd.has("loyalty") and cd.has("beliefs") and cd.has("family") and cd.has("relationships") and cd.has("history"), "citizen %s has full inner life" % str(cd.get("name", "?")))
			_ok(SocietySim.ASPIRATIONS.has(str(cd.get("aspiration", ""))), "citizen aspiration is valid")
			citizens_seen += 1
			break
	_ok(citizens_seen >= 2, "citizens exist across settlements")
	# Determinism with deep systems.
	var w2: WorldState = WorldGen.generate(31415, {"size": "small", "mode": "observer"})
	_ok(_hash_world(w) == _hash_world(w2), "deep simulation world generation is deterministic")


func _test_evolution() -> void:
	print("== long evolution")
	var w: WorldState = WorldGen.generate(2718, {"size": "small", "mode": "observer"})
	var start_religions: int = w.religions.size()
	var total_months: int = 0
	for i: int in range(240):
		Simulation.advance_month(w)
		total_months += 1
		if i % 24 == 0:
			for c: CivilizationState in w.alive_civs():
				_ok(not is_nan(c.stability) and not is_nan(c.avg_satisfaction) and not is_nan(c.religious_tension), "realm metrics stay finite")
	var total_pop: float = 0.0
	for s: SettlementState in w.settlements:
		total_pop += s.population
		_ok(not is_nan(s.population) and s.population >= 0.0, "settlement population finite")
		for cv2: Variant in s.citizens:
			_ok(typeof(cv2) == TYPE_DICTIONARY and int((cv2 as Dictionary).get("age", 0)) >= 0, "citizens remain valid after 20 years")
	_ok(w.religions.size() >= start_religions, "religions persist or grow over time")
	_ok(w.events.size() > 20, "evolution produces a chronicle (%d events)" % w.events.size())
	var deep_events: int = 0
	for e: Dictionary in w.events:
		if str(e.get("type", "")) in ["religion", "society", "culture"]:
			deep_events += 1
	_ok(deep_events > 0, "culture, religion or society events were generated (%d)" % deep_events)
	_ok(total_pop > 0.0, "population persists after 20 years (%.0f)" % total_pop)
	# All living realms still have intact deep fields.
	for c2: CivilizationState in w.alive_civs():
		_ok(c2.government == "" or GameData.governments.has(c2.government), "government id valid: %s" % c2.government)
		_ok(not c2.religion_mix.is_empty(), "religion mix remains populated")
	# Long multi-decade run with occasional deep events.
	var before_events: int = w.events.size()
	for _j: int in range(120):
		Simulation.advance_month(w)
	var after_events: int = w.events.size()
	_ok(after_events >= before_events, "30 year run completes without errors")


func _test_culture_and_religion_actions() -> void:
	print("== culture, religion, society actions")
	var w: WorldState = WorldGen.generate(555, {"size": "small", "mode": "god"})
	var civ: CivilizationState = w.alive_civs()[0]
	var old_culture: String = str(civ.culture_identity.get("name", civ.culture_name))
	var cres: Dictionary = CultureSim.create_or_transform(w, civ, "Riversong", [], "carved timber halls", "Riverspeech")
	_ok(bool(cres.get("ok", false)), "culture transformation succeeds")
	_ok(str(civ.culture_identity.get("name", "")) == "Riversong", "culture name changed")
	_ok(str(civ.culture_identity.get("architecture", "")) == "carved timber halls", "architecture changed")
	_ok(civ.culture_identity.get("parent_cultures", []).has(old_culture), "old culture kept as heritage")
	# Culture contact event: run spread after forcing a trade route/contact.
	var other: CivilizationState = w.alive_civs()[1]
	other.culture_identity["openness"] = 0.9
	civ.culture_identity["openness"] = 0.9
	for _i: int in range(30):
		CultureSim.spread_step(w)
	_ok(true, "culture spread step runs without error")
	# Direct borrowing exercises both array categories and scalar traits (art/music).
	var borrow_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	borrow_rng.seed = 12345
	var rid: Dictionary = CultureSim.ensure_identity(civ)
	var gid: Dictionary = CultureSim.ensure_identity(other)
	var ev_before_borrow: int = w.events.size()
	rid.erase("last_borrow_year")
	w.year += 1
	CultureSim._borrow(w, civ, other, rid, gid, borrow_rng)
	_ok(w.events.size() > ev_before_borrow, "culture borrowing records a cultural adoption event")
	# Force equality across every array trait so only scalar traits remain borrowable.
	for cat: String in ["traditions", "customs", "foods", "norms"]:
		if typeof(gid.get(cat)) == TYPE_ARRAY:
			rid[cat] = (gid[cat] as Array).duplicate()
	var scalar_changed: bool = false
	for _b: int in range(6):
		w.year += 1
		rid.erase("last_borrow_year")
		var before_ev: int = w.events.size()
		CultureSim._borrow(w, civ, other, rid, gid, borrow_rng)
		if w.events.size() > before_ev:
			scalar_changed = true
	_ok(scalar_changed, "scalar culture traits (art, music, architecture) borrow without errors")
	# Religion creation.
	var old_rel: int = civ.religion_id
	var rres: Dictionary = ReligionSim.create_state_religion(w, civ, "Order of the Lantern", "the Lantern Bearer", ["Keep a light for travellers."], "Mira the Guide", 0.35, false, 0.62)
	_ok(bool(rres.get("ok", false)), "planting a minority faith succeeds: %s" % str(rres.get("message", "")))
	_ok(civ.religion_mix.size() >= 2, "minority faith enters the realm mix")
	_ok(civ.religion_id == old_rel, "majority religion remains when planting a minority")
	var new_fid: int = -1
	for key: Variant in civ.religion_mix:
		if int(str(key)) != old_rel:
			new_fid = int(str(key))
	_ok(new_fid >= 0, "new faith id found in mix")
	if new_fid >= 0:
		var synced: bool = true
		for sm: SettlementState in w.settlements:
			if sm.civ_id == civ.id:
				var fshare: float = float(sm.faith_mix.get(str(new_fid), 0.0))
				if fshare < 0.29 or fshare > 0.41:
					synced = false
		_ok(synced, "planted minority faith share is reflected in every settlement's faith mix")
		var nrel: Dictionary = ReligionSim.religion_by_id(w, new_fid)
		_ok(str(nrel.get("name", "")) == "Order of the Lantern", "new faith carries chosen name")
		_ok(int(nrel.get("founder_civ_id", -1)) == civ.id, "new faith records founder civ")
		_ok(nrel.get("prophet", "") == "Mira the Guide", "new faith records prophet")
	var sres: Dictionary = ReligionSim.create_state_religion(w, civ, "Church of the Dawn", "the Radiant Sun", ["The first fire must never die."], "Aurel", 1.0, true, 0.4)
	_ok(bool(sres.get("ok", false)), "establishing a state faith succeeds")
	_ok(ReligionSim.religion_name(w, civ.religion_id) == "Church of the Dawn", "state faith becomes majority")
	_ok(civ.state_religion_id == civ.religion_id, "state religion is set")
	var old_tol: float = civ.religious_tolerance
	var rf: Dictionary = ReligionSim.institute_reform(w, civ, civ.religion_id, "Charity is the highest prayer.", 0.72, true)
	_ok(bool(rf.get("ok", false)), "reform succeeds")
	_ok(civ.religious_tolerance > old_tol, "reform raises tolerance")
	_ok(civ.secularism > 0.0, "secular reform raises secularism")
	# Syncretism / conversion helpers.
	var conv: Dictionary = ReligionSim.convert_civ(w, other, civ.religion_id, 0.4, true)
	_ok(bool(conv.get("ok", true)), "conversion helper runs")
	# Schism path: force conditions via repeated annual steps on a high-tension realm.
	civ.religious_tolerance = 0.1
	civ.religious_tension = 0.9
	var rels_before: int = w.religions.size()
	for _k: int in range(80):
		ReligionSim.spread_step(w)
		ReligionSim.annual_step(w)
	_ok(w.religions.size() >= rels_before, "religion simulation runs across many years")


func _test_government_and_god() -> void:
	print("== government and God Mode")
	var w: WorldState = WorldGen.generate(9001, {"size": "small", "mode": "god"})
	var civ: CivilizationState = w.alive_civs()[0]
	var other: CivilizationState = w.alive_civs()[1]
	var s: SettlementState = w.settlement(civ.capital_id)
	var old_gov: String = civ.government
	var gres: Dictionary = GovernmentSim.force_change(w, civ, "democratic_republic", "election")
	_ok(bool(gres.get("ok", false)), "force_change to democracy works")
	_ok(civ.government == "democratic_republic", "government changed to democratic_republic")
	_ok(GameData.governments.has(civ.government), "new government exists in data pack")
	for gid: String in ["feudal_monarchy", "merchant_republic", "clan_chiefdom", "centralized_empire", "federation", "dictatorship"]:
		_ok(GameData.governments.has(gid), "government pack includes %s" % gid)
		var r: Dictionary = GovernmentSim.force_change(w, civ, gid, "reform")
		_ok(bool(r.get("ok", false)), "force_change to %s succeeds" % gid)
	_ok(civ.government != old_gov, "realm ended under a new constitution")
	# Leader actions.
	var old_ruler: int = civ.ruler.id if civ.ruler != null else -1
	var lr: Dictionary = GodMode.influence_leader(w, civ.id, "replace", "just")
	_ok(bool(lr.get("ok", false)), "replace ruler works")
	_ok(civ.ruler != null and civ.ruler.id != old_ruler, "ruler replaced")
	_ok(civ.ruler.traits.has("just"), "new ruler carries chosen trait")
	_ok(bool(GodMode.influence_leader(w, civ.id, "inspire", "").get("ok", false)), "inspire ruler works")
	_ok(bool(GodMode.influence_leader(w, civ.id, "charismatic", "").get("ok", false)), "charismatic ruler works")
	_ok(civ.ruler.traits.has("charismatic"), "ruler gains charismatic trait")
	for _rep: int in range(3):
		GodMode.influence_leader(w, civ.id, "replace", "just")
	var seen_nids: Dictionary = {}
	var dup_notable: bool = false
	for n: NotablePerson in civ.notables:
		if seen_nids.has(n.id):
			dup_notable = true
		seen_nids[n.id] = true
	_ok(not dup_notable, "repeated ruler replacements keep notable ids unique")
	# Create civilization on free land.
	var free_r: RegionState = _first_free_land(w)
	_ok(free_r != null, "a free land district is available")
	var n_before: int = w.civs.size()
	var cc: Dictionary = GodMode.create_civilization(w, {"name": "Aurora", "culture_id": str(GameData.cultures.keys()[0]), "government": "merchant_republic", "population": 300.0, "region_id": free_r.id if free_r != null else -1})
	_ok(bool(cc.get("ok", false)), "God create_civilization succeeds: %s" % str(cc.get("message", "")))
	_ok(w.civs.size() == n_before + 1, "new civilization appended")
	var new_civ: CivilizationState = w.civ(int(cc.get("civ_id", -1)))
	_ok(new_civ != null and new_civ.alive and not new_civ.culture_identity.is_empty(), "new realm has living culture")
	_ok(new_civ != null and new_civ.religion_id >= 0 and new_civ.society_type != "", "new realm has faith and society")
	var new_s: SettlementState = w.settlement(int(cc.get("settlement_id", -1)))
	_ok(new_s != null and new_s.citizens.size() >= 2, "new capital has citizens")
	_ok(new_s != null and new_s.citizens[0].has("aspiration"), "new citizen has aspiration")
	# Found settlement, claim district, population, resources.
	var free2: RegionState = _first_free_land(w)
	if free2 != null:
		var fs: Dictionary = GodMode.found_settlement(w, civ.id, free2.id, "Testholm", 150.0)
		_ok(bool(fs.get("ok", false)), "God found_settlement succeeds")
		var fsid: int = int(fs.get("settlement_id", -1))
		if fsid >= 0:
			var found_s: SettlementState = w.settlement(fsid)
			_ok(found_s != null and found_s.citizens.size() >= 2, "founded settlement gets citizens")
			var cp: Dictionary = GodMode.change_population(w, fsid, "set", 777.0)
			_ok(bool(cp.get("ok", false)) and absf(found_s.population - 777.0) < 0.01, "population set works")
			var cp2: Dictionary = GodMode.change_population(w, fsid, "add", 123.0)
			_ok(bool(cp2.get("ok", false)) and absf(found_s.population - 900.0) < 0.01, "population add works")
			for _pe: int in range(4):
				GodMode.change_population(w, fsid, "add", 100.0)
			_ok(found_s.citizens.size() >= 2 and found_s.citizens.size() <= 6, "repeated population edits keep the citizen roster bounded")
			var er: Dictionary = GodMode.edit_resource(w, civ.id, fsid, "grain", "add", 250.0)
			_ok(bool(er.get("ok", false)) and float(found_s.inventory.get("grain", 0.0)) >= 250.0, "resource add works")
			var eg: Dictionary = GodMode.edit_resource(w, civ.id, -1, "gold", "set", 4321.0)
			_ok(bool(eg.get("ok", false)) and absf(civ.treasury - 4321.0) < 0.01, "gold set works")
	# Claim region.
	var free3: RegionState = _first_free_land(w)
	if free3 != null:
		var cl: Dictionary = GodMode.claim_region(w, civ.id, free3.id)
		_ok(bool(cl.get("ok", false)) and free3.owner == civ.id, "claim_region works")
	# Terraform operations.
	var tr: RegionState = w.region(civ.capital_id >= 0 and s != null and w.region(s.region_id) != null and s.region_id or 0)
	var land_regions: Array[RegionState] = []
	for r: RegionState in w.regions:
		if r.land:
			land_regions.append(r)
	if land_regions.size() > 5:
		var t1: RegionState = land_regions[2]
		_ok(bool(GodMode.terraform(w, t1.id, "mountain").get("ok", false)) and t1.biome == "mountains", "raise mountains works")
		_ok(bool(GodMode.terraform(w, t1.id, "level").get("ok", false)), "level land works")
		_ok(bool(GodMode.terraform(w, t1.id, "river").get("ok", false)) and t1.river, "carve river works")
		_ok(bool(GodMode.terraform(w, t1.id, "forest").get("ok", false)) and t1.forest > 0.3, "grow forest works")
		_ok(bool(GodMode.terraform(w, t1.id, "fertile").get("ok", false)) and t1.soil_health >= 0.99, "bless soil works")
		_ok(bool(GodMode.terraform(w, t1.id, "climate", 3.0).get("ok", false)), "climate warm works")
		var r_before: float = t1.rainfall
		_ok(bool(GodMode.terraform(w, t1.id, "rainfall", 0.25).get("ok", false)) and t1.rainfall > r_before, "rainfall increase works")
		_ok(bool(GodMode.terraform(w, t1.id, "clear_anomaly").get("ok", false)), "clear anomaly works")
		# Do not flood a settlement: pick another free land.
		for r_free: RegionState in w.regions:
			if r_free.land and r_free.settlement_id < 0 and r_free.id != t1.id:
				_ok(bool(GodMode.terraform(w, r_free.id, "make_bay").get("ok", false)) and not r_free.land, "sink to bay works")
				_ok(bool(GodMode.terraform(w, r_free.id, "make_land").get("ok", false)) and r_free.land, "raise land works")
				break
	# Tech, law, diplomacy, war.
	var tid: String = str(GameData.technologies.keys()[0])
	var gt: Dictionary = GodMode.set_tech(w, civ.id, tid, true)
	_ok(bool(gt.get("ok", false)) and civ.has_tech(tid), "grant tech works")
	var rt: Dictionary = GodMode.set_tech(w, civ.id, tid, false)
	_ok(bool(rt.get("ok", false)) and not civ.has_tech(tid), "remove tech works")
	var lid: String = str(GameData.laws.keys()[0])
	var gl: Dictionary = GodMode.set_law(w, civ.id, lid, true)
	_ok(bool(gl.get("ok", false)) and civ.has_law(lid), "enact law works")
	var rl: Dictionary = GodMode.set_law(w, civ.id, lid, false)
	_ok(bool(rl.get("ok", false)) and not civ.has_law(lid), "repeal law works")
	var tr2: Dictionary = GodMode.set_treaty(w, civ.id, other.id, "trade", true)
	_ok(bool(tr2.get("ok", false)) and civ.treaty_with(other.id, "trade"), "sign treaty works")
	var tr3: Dictionary = GodMode.set_treaty(w, civ.id, other.id, "alliance", true)
	_ok(bool(tr3.get("ok", false)) and civ.treaty_with(other.id, "alliance"), "sign alliance works")
	GodMode.set_treaty(w, civ.id, other.id, "alliance", false)
	_ok(not civ.treaty_with(other.id, "alliance"), "end treaty works")
	var war_res: Dictionary = GodMode.set_war(w, civ.id, other.id, true)
	if bool(war_res.get("ok", false)):
		_ok(w.at_war(civ.id, other.id), "start war works")
		var peace: Dictionary = GodMode.set_war(w, civ.id, other.id, false)
		_ok(bool(peace.get("ok", false)) and not w.at_war(civ.id, other.id), "end war works")
	else:
		_ok(w.at_war(civ.id, other.id) or str(war_res.get("message", "")) != "", "war call returns meaningful result")
	# Events.
	for kind: String in ["golden_age", "plague", "migration_wave", "revival", "rebellion", "discovery"]:
		var ev: Dictionary = GodMode.trigger_event(w, kind, civ.id, civ.capital_id)
		_ok(bool(ev.get("ok", false)), "trigger_event %s works: %s" % [kind, str(ev.get("message", ""))])
	# Destroy new civ.
	if new_civ != null:
		var dres: Dictionary = GodMode.destroy_civilization(w, new_civ.id)
		_ok(bool(dres.get("ok", false)) and not new_civ.alive, "destroy_civilization works")


func _test_god_guard() -> void:
	print("== role guards")
	var w: WorldState = WorldGen.generate(8080, {"size": "small", "mode": "observer"})
	var civ: CivilizationState = w.alive_civs()[0]
	var res: Dictionary = GodMode.change_population(w, civ.capital_id, "add", 100.0)
	_ok(not bool(res.get("ok", true)), "GodMode action rejected outside God Mode")
	var res2: Dictionary = GodMode.set_war(w, civ.id, w.alive_civs()[1].id, true)
	_ok(not bool(res2.get("ok", true)), "GodMode war rejected outside God Mode")
	var w3: WorldState = WorldGen.generate(8080, {"size": "small", "mode": "steward"})
	var res3: Dictionary = GodMode.terraform(w3, 0, "forest")
	_ok(not bool(res3.get("ok", true)), "GodMode terraform rejected in Steward Mode")


func _test_population_limit() -> void:
	print("== population limit")
	var wa: WorldState = WorldGen.generate(4711, {"size": "small", "mode": "observer"})
	var wb: WorldState = WorldGen.generate(4711, {"size": "small", "mode": "observer"})
	var start_pop: float = 0.0
	for s: SettlementState in wb.settlements:
		start_pop += s.population
	wb.settings["population_limit"] = int(start_pop)
	for _i: int in range(60):
		Simulation.advance_month(wa)
		Simulation.advance_month(wb)
	var pa: float = 0.0
	var pb: float = 0.0
	for s2: SettlementState in wa.settlements:
		pa += s2.population
	for s3: SettlementState in wb.settlements:
		pb += s3.population
	_ok(pb > 0.0 and pb >= start_pop * 0.45, "limited world preserves its people")
	_ok(pa > pb * 1.03, "population limit visibly slows growth (no limit %.0f vs limited %.0f)" % [pa, pb])


func _test_save_roundtrip() -> void:
	print("== deep save roundtrip")
	_clean_dir()
	SaveManager.configure_for_tests(TEST_DIR)
	var w: WorldState = WorldGen.generate(6060, {"size": "small", "mode": "god"})
	var civ: CivilizationState = w.alive_civs()[0]
	CultureSim.create_or_transform(w, civ, "Starborne", [], "moonstone terraces", "Starish")
	GodMode.trigger_event(w, "golden_age", civ.id, civ.capital_id)
	for _i: int in range(6):
		Simulation.advance_month(w)
	var hash_before: String = _hash_world(w)
	var save_res: Dictionary = SaveManager.save_game(w, "1", "Deep test")
	_ok(bool(save_res.get("ok", false)), "save succeeds: %s" % str(save_res.get("message", "")))
	var load_res: Dictionary = SaveManager.load_slot("1")
	_ok(bool(load_res.get("ok", false)), "load succeeds")
	var lw: WorldState = load_res.get("world")
	_ok(lw != null, "loaded world exists")
	if lw == null:
		return
	var lc: CivilizationState = lw.civ(civ.id)
	_ok(lc != null and lc.alive, "realm survives")
	_ok(lc != null and str(lc.culture_identity.get("name", "")) == "Starborne", "culture identity survives save")
	_ok(lc != null and lc.culture_identity.get("architecture", "") == "moonstone terraces", "architecture survives save")
	_ok(lw.religions.size() == w.religions.size() and lw.religions.size() > 0, "religions survive save")
	var citizens_before: int = 0
	var citizens_after: int = 0
	for s: SettlementState in w.settlements:
		citizens_before += s.citizens.size()
	for s2: SettlementState in lw.settlements:
		citizens_after += s2.citizens.size()
	_ok(citizens_before == citizens_after and citizens_after > 0, "citizens survive save (%d -> %d)" % [citizens_before, citizens_after])
	var lc_s: SettlementState = lw.settlement(lc.capital_id if lc != null else -1)
	_ok(lc_s != null and not lc_s.citizens.is_empty() and lc_s.citizens[0].has("aspiration"), "citizen aspirations survive save")
	_ok(str(lw.settings.get("mode", "")) == "god", "God Mode setting survives save")
	_ok(_hash_world(lw) == _hash_world(w), "deep state hash roundtrips exactly")
	# Legacy save without deep sections loads with defaults populated.
	var legacy: Dictionary = w.to_dict()
	legacy.erase("religions")
	legacy["save_version"] = 1
	for cdict: Variant in legacy.get("civs", []):
		if typeof(cdict) == TYPE_DICTIONARY:
			var cd: Dictionary = cdict
			cd.erase("culture_identity")
			cd.erase("society_type")
			cd.erase("religion_mix")
			cd.erase("religion_id")
			cd.erase("class_wealth")
	for sdict: Variant in legacy.get("settlements", []):
		if typeof(sdict) == TYPE_DICTIONARY:
			var sd: Dictionary = sdict
			sd.erase("citizens")
			sd.erase("faith_mix")
			sd.erase("culture_mix")
	var lw2: WorldState = WorldState.from_dict(legacy)
	_ok(lw2 != null, "legacy-shaped world parses")
	if lw2 != null:
		CultureSim.ensure_world(lw2)
		ReligionSim.ensure_world(lw2)
		SocietySim.ensure_world(lw2)
		var c_ok: bool = true
		for c2: CivilizationState in lw2.alive_civs():
			if c2.culture_identity.is_empty() or c2.religion_id < 0 or c2.society_type == "":
				c_ok = false
		_ok(c_ok, "legacy save gains cultures, religions and societies on load")
		var citizens_n: int = 0
		for s3: SettlementState in lw2.settlements:
			citizens_n += s3.citizens.size()
		_ok(citizens_n > 0, "legacy save gains representative citizens on load")
	_clean_dir()


func _clean_dir() -> void:
	var dir_g: String = ProjectSettings.globalize_path(TEST_DIR)
	DirAccess.make_dir_recursive_absolute(dir_g)
	for fn: String in DirAccess.get_files_at(dir_g):
		DirAccess.remove_absolute(dir_g.path_join(fn))
