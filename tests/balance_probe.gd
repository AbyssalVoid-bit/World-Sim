extends SceneTree
## Balance probe: prints long-run stats for tuning (developer tool).

func _init() -> void:
	GameData.load_all(true)
	var seeds: Array[int] = [12345]
	var years: int = 50
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() >= 1:
		seeds = []
		for s: String in args[0].split(","):
			seeds.append(int(s))
	if args.size() >= 2:
		years = int(args[1])
	for seed_val: int in seeds:
		var t0: int = Time.get_ticks_msec()
		var world: WorldState = WorldGen.generate(seed_val, {"size": "standard", "mode": "steward"})
		print("\n===== SEED ", seed_val, " name=", world.world_name, " =====")
		for year: int in range(1, years + 1):
			Simulation.simulate_years(world, 1)
			if year % 10 == 0:
				_print_state(world, year, t0)
		_print_final(world, t0)
	quit(0)


func _avg_food(world: WorldState) -> float:
	var sum: float = 0.0
	var wsum: float = 0.0
	for s: SettlementState in world.settlements:
		sum += s.last_food_ratio * s.population
		wsum += s.population
	return sum / maxf(1.0, wsum)


func _avg_sat(world: WorldState) -> float:
	var sum: float = 0.0
	var wsum: float = 0.0
	for s: SettlementState in world.settlements:
		sum += s.satisfaction * s.population
		wsum += s.population
	return sum / maxf(1.0, wsum)


func _print_state(world: WorldState, year: int, t0: int) -> void:
	var pop: float = 0.0
	for s: SettlementState in world.settlements:
		pop += s.population
	var alive: Array[CivilizationState] = world.alive_civs()
	var techs: int = 0
	var wars_active: int = 0
	var routes_active: int = 0
	var treasury: float = 0.0
	for c: CivilizationState in alive:
		techs += c.techs.size()
		treasury += c.treasury
	for w: WarState in world.wars:
		if w.active:
			wars_active += 1
	for rt: TradeRouteState in world.trade_routes:
		if rt.active:
			routes_active += 1
	print("Y%02d pop=%d civs=%d(%d dead) settle=%d techs=%d era=%s food=%.2f sat=%.2f grain=%.2f idx=%.0f routes=%d wars(act/tot)=%d/%d treasury=%.0f ms=%d" % [
		year, int(pop), alive.size(), world.civs.size() - alive.size(), world.settlements.size(), techs, world.era_name,
		_avg_food(world), _avg_sat(world), float(world.prices.get("grain", 0.0)), EconomySim.price_index(world) * 100.0,
		routes_active, wars_active, world.wars.size(), treasury, Time.get_ticks_msec() - t0])


func _print_final(world: WorldState, t0: int) -> void:
	var type_counts: Dictionary = {}
	for e: Dictionary in world.events:
		var t: String = str(e.get("type", "?"))
		type_counts[t] = int(type_counts.get(t, 0)) + 1
	print("Event types: ", type_counts)
	var alive: Array[CivilizationState] = world.alive_civs()
	for c: CivilizationState in alive:
		var s: SettlementState = world.settlement(c.capital_id)
		var pop: float = 0.0
		var sat: float = 0.0
		var ws: int = 0
		for sid: int in c.settlement_ids:
			var cs: SettlementState = world.settlement(sid)
			if cs != null:
				pop += cs.population
				sat += cs.satisfaction * cs.population
				ws += 1
		sat = sat / maxf(1.0, pop)
		var b_total: int = 0
		for sid2: int in c.settlement_ids:
			var cs2: SettlementState = world.settlement(sid2)
			if cs2 != null:
				for bk: String in cs2.buildings:
					b_total += int(cs2.buildings[bk])
		print("  %-14s gov=%-20s ruler=%-26s pop=%6d settle=%2d regions=%2d bldg=%2d techs=%2d stab=%.2f sat=%.2f treasury=%7.0f food=%.2f stored_months=%.1f mil=%.0f" % [
			c.name, c.government, c.ruler.name if c.ruler != null else "-", int(pop), ws, world.region_count(c.id), b_total, c.techs.size(), c.stability, sat, c.treasury, _civ_food(world, c), s.food_months if s != null else 0.0, c.military])
	print("Top techs: ", _top_techs(world))
	for rt: TradeRouteState in world.trade_routes:
		if rt.active:
			print("  route ", rt.a_civ, "-", rt.b_civ, " value=", snappedf(rt.value, 0.1), " goods=", rt.goods.keys())
	for cw: CivilizationState in world.alive_civs():
		var active_treaties: Array[String] = []
		for oKey: String in cw.treaties:
			for kind: String in cw.treaties[oKey]:
				if bool(cw.treaties[oKey][kind]):
					var oc: CivilizationState = world.civ(int(oKey))
					active_treaties.append("%s:%s" % [oc.name if oc != null else oKey, kind.substr(0, 3)])
		var borders: Array[String] = []
		for oc2: CivilizationState in world.alive_civs():
			if oc2.id != cw.id and world.border_contact(cw.id, oc2.id):
				borders.append(oc2.name)
		print("  treaties ", cw.name, ": ", active_treaties, " | borders: ", borders, " | war_cd=", cw.war_cooldown - world.tick_count, " | truces=", cw.truces)
	var first: CivilizationState = world.alive_civs()[0]
	print("Decision log (", first.name, "):")
	for line: String in first.decision_log.slice(maxi(0, first.decision_log.size() - 14)):
		print("   ", line)
	var title_counts: Dictionary = {}
	for e: Dictionary in world.events:
		var t: String = str(e.get("title", ""))
		title_counts[t] = int(title_counts.get(t, 0)) + 1
	var tarr: Array = []
	for k: String in title_counts:
		tarr.append([k, int(title_counts[k])])
	tarr.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	print("Top event titles:")
	for i: int in range(mini(8, tarr.size())):
		print("   ", tarr[i][1], "x ", tarr[i][0])
	for c2: CivilizationState in world.civs:
		if c2.alive:
			print("  goals ", c2.name, ": ", c2.goals, " | tax=", c2.tax_rate, " laws=", c2.laws, " | last_build_year=", c2.last_building_year, " | decisions=", c2.decision_log.size())
	for c3: CivilizationState in world.alive_civs():
		var cap: SettlementState = world.settlement(c3.capital_id)
		if cap == null:
			continue
		var sites: Array[Dictionary] = ConstructionSim.valid_found_sites(world, c3, 4)
		print("  ", c3.name, " admin_cap=", c3.admin_capacity, " sites=", sites.size(), " bldgs=", cap.buildings, " inv(tim/sto/tools/grain/veg/build/iron/copper/cloth)=", snappedf(float(cap.inventory.get("timber", 0.0)), 0.1), "/", snappedf(float(cap.inventory.get("stone", 0.0)), 0.1), "/", snappedf(float(cap.inventory.get("tools", 0.0)), 0.1), "/", snappedf(float(cap.inventory.get("grain", 0.0)), 0.1), "/", snappedf(float(cap.inventory.get("vegetables", 0.0)), 0.1), "/", snappedf(float(cap.inventory.get("building_materials", 0.0)), 0.1), "/", snappedf(float(cap.inventory.get("iron", 0.0)), 0.1), "/", snappedf(float(cap.inventory.get("copper", 0.0)), 0.1), "/", snappedf(float(cap.inventory.get("clothing", 0.0)), 0.2))
		if not sites.is_empty():
			var chk: Dictionary = ConstructionSim.can_found(world, c3, cap.id, int(sites[0]["region_id"]))
			print("    can_found -> ", chk)
		print("    rels: ", _rels(world, c3))
	_invariants(world)
	print("elapsed ms=", Time.get_ticks_msec() - t0)


func _civ_food(world: WorldState, c: CivilizationState) -> float:
	var sum: float = 0.0
	var ws: int = 0
	for sid: int in c.settlement_ids:
		var cs: SettlementState = world.settlement(sid)
		if cs != null:
			sum += cs.last_food_ratio
			ws += 1
	return sum / maxf(1.0, ws)


func _top_techs(world: WorldState) -> String:
	var counts: Dictionary = {}
	for c: CivilizationState in world.alive_civs():
		for tid: String in c.techs:
			counts[tid] = int(counts.get(tid, 0)) + 1
	var arr: Array = []
	for k: String in counts:
		arr.append([str(k), int(counts[k])])
	arr.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var out: Array[String] = []
	for i: int in range(mini(8, arr.size())):
		out.append("%s(%d)" % [str(arr[i][0]), int(arr[i][1])])
	return ", ".join(out)


func _invariants(world: WorldState) -> void:
	var problems: Array[String] = []
	for s: SettlementState in world.settlements:
		if is_nan(s.population) or s.population < 0.0:
			problems.append("bad pop %s" % s.name)
		if s.region_id < 0 or s.region_id >= world.regions.size():
			problems.append("bad region %s" % s.name)
		for rid: String in s.inventory:
			var v: float = float(s.inventory[rid])
			if is_nan(v) or v < -0.001:
				problems.append("neg stock %s %s=%f" % [s.name, rid, v])
		for bid: String in s.buildings:
			if not GameData.buildings.has(bid):
				problems.append("unknown building %s" % bid)
		if s.civ_id < 0 or s.civ_id >= world.civs.size():
			problems.append("bad civ %s" % s.name)
		elif not world.civs[s.civ_id].alive:
			problems.append("owned by dead civ %s" % s.name)
	for r: RegionState in world.regions:
		if r.owner >= world.civs.size():
			problems.append("region bad owner %d" % r.id)
		if not r.land and r.owner >= 0:
			problems.append("water owned %d" % r.id)
		if is_nan(r.soil_health) or is_nan(r.forest) or is_nan(r.pollution):
			problems.append("nan region %d" % r.id)
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		if c.capital_id < 0 or world.settlement(c.capital_id) == null:
			problems.append("dead capital %s" % c.name)
		if c.ruler == null or not c.ruler.alive:
			problems.append("no ruler %s" % c.name)
		for k: String in c.classes:
			if float(c.classes[k]) < -0.001:
				problems.append("neg class %s %s" % [c.name, k])
		var total: float = 0.0
		for cid: String in c.classes:
			total += float(c.classes[cid])
		if absf(total - 1.0) > 0.06:
			problems.append("class sum %s=%.3f" % [c.name, total])
	for k: String in world.prices:
		if is_nan(float(world.prices[k])) or float(world.prices[k]) <= 0.0:
			problems.append("bad price %s" % k)
	for e: Dictionary in world.events:
		if not e.has("title") or not e.has("year"):
			problems.append("bad event")
	if problems.is_empty():
		print("INVARIANTS OK")
	else:
		print("INVARIANTS FAILED (", problems.size(), "): ", ", ".join(problems.slice(0, 20)))


func _rels(world: WorldState, c: CivilizationState) -> String:
	var parts: Array[String] = []
	for o: CivilizationState in world.alive_civs():
		if o.id == c.id:
			continue
		parts.append("%s:%d" % [o.name, int(round(c.relation_with(o.id)))])
	return ", ".join(parts)
