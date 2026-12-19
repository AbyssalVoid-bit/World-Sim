class_name CivilizationAI
extends RefCounted
const Prof = preload("res://scripts/simulation/sim_profiler.gd")
const Pool = preload("res://scripts/simulation/parallel_pool.gd")
static var use_threads: bool = true
static var _w_world: Variant = null
static var _w_civ: Variant = null
static var _w_settlements: Array = []
static var _w_packs: Array = []
static var _w_results: Array = []
static var _w_scan_meta: Array = []
const EMPTY_COST: Dictionary = {"goods": {}, "gold": 0.0}
const EMPTY_GOODS: Dictionary = {}
## Goal-priority civilization AI. Every decision is scored from visible needs,
## resources, traits, and risks, and logged with a plain-language reason.


static func _ai_scan_chunk(chunk: int, tasks: int) -> void:
	var w: WorldState = _w_world
	var civ: CivilizationState = _w_civ
	var count: int = _w_settlements.size()
	var start: int = (count * chunk) / tasks
	var end: int = (count * (chunk + 1)) / tasks
	for idx: int in range(start, end):
		var s: SettlementState = _w_settlements[idx]
		var r: RegionState = w.region(s.region_id)
		var pack: Array = _w_packs[idx]
		var desires: Dictionary = pack[0]
		var ctx: Dictionary = pack[1]
		var cands: Array = []
		for meta_v: Variant in _w_scan_meta:
			var meta: Array = meta_v
			var bid: String = meta[0]
			var current: int = int(s.buildings.get(bid, 0))
			if current >= int(meta[1]):
				continue
			var need: String = meta[2]
			if current == 0 and need != "" and r != null and not ConstructionSim._terrain_ok(w, r, need):
				continue
			var cost: Dictionary = (meta[3] as Dictionary)[current + 1]
			var ok_goods: bool = true
			var cgoods: Dictionary = cost.get("goods", {})
			for gid: String in cgoods:
				if float(s.inventory.get(gid, 0.0)) < float(cgoods[gid]):
					ok_goods = false
					break
			if not ok_goods or civ.treasury < float(cost.get("gold", 0.0)):
				continue
			var check: Dictionary = {"ok": true, "reason": "", "cost": cost, "current": current, "next_level": current + 1, "is_upgrade": current > 0}
			var raw: float = float(_building_utility(w, civ, s, r, bid, check, desires, ctx, false))
			cands.append([bid, check, raw])
		var icheck: Dictionary = {}
		if s.infrastructure < 92.0:
			icheck = ConstructionSim.can_upgrade_infrastructure(w, civ, s, true)
		_w_results[idx] = {"cands": cands, "icheck": icheck}


static func quarterly_step(world: WorldState, civ: CivilizationState) -> void:
	if not civ.alive or Simulation.is_player_controlled(world, civ):
		return
	var _pt0: int = Time.get_ticks_usec() if Prof.enabled else 0
	update_goals(world, civ)
	if Prof.enabled: Prof.add("ai.goals", _pt0)
	var rng: RandomNumberGenerator = world.rng("ai")
	var best: Dictionary = {"type": "none", "score": 0.0}
	var settlements: Array[SettlementState] = world.civ_settlements(civ.id)
	var _pt1: int = Time.get_ticks_usec() if Prof.enabled else 0
	var b_ids: Array[String] = GameData.building_ids if GameData.building_ids.size() == GameData.buildings.size() else []
	if b_ids.is_empty():
		GameData.ensure_meta()
		b_ids = GameData.building_ids
	if GameData.building_meta.size() != GameData.buildings.size():
		GameData.ensure_meta()
	var active: Array = []
	for s: SettlementState in settlements:
		var r0: RegionState = world.region(s.region_id)
		if r0 == null or s.population < 10.0:
			continue
		active.append(s)
	# Shared immutable scan metadata: tech-locked buildings can never be chosen,
	# so drop them once instead of rechecking them in every settlement.
	var _tcost: int = Time.get_ticks_usec() if Prof.enabled else 0
	var scan_meta: Array = []
	for bid: String in b_ids:
		var m: Dictionary = GameData.building_meta.get(bid, {})
		if m.is_empty():
			continue
		var bdef: Dictionary = GameData.buildings.get(bid, {})
		if bdef.is_empty():
			continue
		var tech: String = str(bdef.get("requires_tech", ""))
		if tech != "" and not civ.has_tech(tech):
			continue
		var max_lvl: int = int(m["max_level"])
		var need: String = str((bdef.get("recipe", {}) as Dictionary).get("need", ""))
		var by_level: Dictionary = {}
		for lvl: int in range(1, max_lvl + 1):
			by_level[lvl] = DevelopmentSim.building_cost(world, civ, bid, lvl)
		scan_meta.append([bid, max_lvl, need, by_level])
	if Prof.enabled: Prof.add("ai.q_costs", _tcost)
	var bias_map: Dictionary = _ai_bias_map(civ)
	var civ_over: float = PoliticsSim.overstretch(world, civ)
	if use_threads and active.size() >= 4 and Pool.threads_available():
		# Precompute shared read-only context and building costs on the main thread.
		var _tpacks: int = Time.get_ticks_usec() if Prof.enabled else 0
		var packs: Array = []
		for s: SettlementState in active:
			var desires: Dictionary = EconomySim._monthly_desires(world, s)
			var ctx: Dictionary = _settlement_context(s, civ, bias_map)
			ctx["overstretch"] = civ_over
			packs.append([desires, ctx])
		if Prof.enabled: Prof.add("ai.q_packs", _tpacks)
		var _tworkers: int = Time.get_ticks_usec() if Prof.enabled else 0
		var results: Array = []
		for _i: int in range(active.size()):
			results.append({})
		_w_world = world
		_w_civ = civ
		_w_settlements = active
		_w_packs = packs
		_w_results = results
		_w_scan_meta = scan_meta
		Pool.run_chunks(Callable(CivilizationAI, "_ai_scan_chunk"), active.size())
		if Prof.enabled: Prof.add("ai.workers", _tworkers)
		_w_settlements = []
		_w_packs = []
		_w_results = []
		_w_scan_meta = []
		var _tbest: int = Time.get_ticks_usec() if Prof.enabled else 0
		for idx: int in range(active.size()):
			var s: SettlementState = active[idx]
			var r: RegionState = world.region(s.region_id)
			var res: Dictionary = results[idx]
			var cands: Array = res["cands"]
			for cand: Array in cands:
				var bid: String = cand[0]
				var check: Dictionary = cand[1]
				var score: float = float(cand[2]) + rng.randf_range(-0.5, 0.5)
				if score > float(best["score"]):
					var pack: Array = packs[idx]
					var u: Dictionary = _building_utility(world, civ, s, r, bid, check, pack[0], pack[1], true)
					best = {"type": "build", "score": score, "bid": bid, "settlement_id": s.id,
						"reason": str(u.get("reason", ""))}
			# Public works
			if s.infrastructure < 92.0:
				var icheck: Dictionary = res["icheck"]
				if bool(icheck.get("ok", false)):
					var iscore: float = 2.35 + float(civ.personality.get("industrious", 0.5)) * 0.8
					if s.infrastructure < 35.0:
						iscore += 0.75
					if s.trade_volume > 12.0 or s.tier in ["Town", "City", "Metropolis"]:
						iscore += 0.45
					iscore -= s.infrastructure * 0.016
					iscore += rng.randf_range(-0.45, 0.45)
					if iscore > float(best["score"]):
						best = {"type": "infrastructure", "score": iscore, "settlement_id": s.id,
							"reason": "Better roads and bridges would lower trade costs and help the settlement grow."}
		if Prof.enabled: Prof.add("ai.q_best", _tbest)
	else:
		for s: SettlementState in active:
			var r: RegionState = world.region(s.region_id)
			var desires: Dictionary = EconomySim._monthly_desires(world, s)
			var ctx: Dictionary = _settlement_context(s, civ, bias_map)
			ctx["overstretch"] = civ_over
			for meta_v: Variant in scan_meta:
				var meta: Array = meta_v
				var bid: String = meta[0]
				var _tc: int = Time.get_ticks_usec() if Prof.enabled else 0
				var current: int = int(s.buildings.get(bid, 0))
				if current >= int(meta[1]):
					if Prof.enabled: Prof.add("ai.can_build", _tc)
					continue
				var need: String = meta[2]
				if current == 0 and need != "" and r != null and not ConstructionSim._terrain_ok(world, r, need):
					if Prof.enabled: Prof.add("ai.can_build", _tc)
					continue
				var cost: Dictionary = (meta[3] as Dictionary)[current + 1]
				var ok_goods: bool = true
				var cgoods: Dictionary = cost.get("goods", {})
				for gid: String in cgoods:
					if float(s.inventory.get(gid, 0.0)) < float(cgoods[gid]):
						ok_goods = false
						break
				if not ok_goods or civ.treasury < float(cost.get("gold", 0.0)):
					if Prof.enabled: Prof.add("ai.can_build", _tc)
					continue
				var check: Dictionary = {"ok": true, "reason": "", "cost": cost, "current": current, "next_level": current + 1, "is_upgrade": current > 0}
				if Prof.enabled: Prof.add("ai.can_build", _tc)
				var _tu: int = Time.get_ticks_usec() if Prof.enabled else 0
				var raw_score: float = float(_building_utility(world, civ, s, r, bid, check, desires, ctx, false))
				if Prof.enabled: Prof.add("ai.utility", _tu)
				var score: float = raw_score + rng.randf_range(-0.5, 0.5)
				if score > float(best["score"]):
					var u: Dictionary = _building_utility(world, civ, s, r, bid, check, desires, ctx, true)
					best = {"type": "build", "score": score, "bid": bid, "settlement_id": s.id,
						"reason": str(u.get("reason", ""))}
			# Public works
			if s.infrastructure < 92.0:
				var icheck: Dictionary = ConstructionSim.can_upgrade_infrastructure(world, civ, s, true)
				if bool(icheck["ok"]):
					var iscore: float = 2.35 + float(civ.personality.get("industrious", 0.5)) * 0.8
					if s.infrastructure < 35.0:
						iscore += 0.75
					if s.trade_volume > 12.0 or s.tier in ["Town", "City", "Metropolis"]:
						iscore += 0.45
					iscore -= s.infrastructure * 0.016
					iscore += rng.randf_range(-0.45, 0.45)
					if iscore > float(best["score"]):
						best = {"type": "infrastructure", "score": iscore, "settlement_id": s.id,
							"reason": "Better roads and bridges would lower trade costs and help the settlement grow."}
	if Prof.enabled: Prof.add("ai.scan", _pt1)
	var _pt2: int = Time.get_ticks_usec() if Prof.enabled else 0
	# Expansion to new land.
	var expansion: Dictionary = _consider_expansion(world, civ, settlements, rng)
	if Prof.enabled: Prof.add("ai.expansion", _pt2)
	if float(expansion.get("score", 0.0)) > float(best["score"]):
		best = expansion
	if best["type"] == "none" or float(best["score"]) < 2.95:
		return
	match str(best["type"]):
		"build":
			var s: SettlementState = world.settlement(int(best["settlement_id"]))
			if s == null:
				return
			var res: Dictionary = ConstructionSim.build_or_upgrade(world, civ, s, str(best["bid"]), false, true)
			if bool(res["ok"]):
				civ.last_building_year = world.year
				civ.log_decision("Built %s in %s — %s" % [GameData.building_name(str(best["bid"])), s.name, str(best["reason"])], world.year)
				civ.goals = _move_goal_front(civ.goals, _goal_for_building(str(best["bid"])))
		"infrastructure":
			var s2: SettlementState = world.settlement(int(best["settlement_id"]))
			if s2 != null:
				var res2: Dictionary = ConstructionSim.upgrade_infrastructure(world, civ, s2, false, true)
				if bool(res2["ok"]):
					civ.last_building_year = world.year
					civ.log_decision("Improved roads around %s — %s" % [s2.name, str(best["reason"])], world.year)
		"found":
			var origin: SettlementState = world.settlement(int(best["origin_id"]))
			if origin != null:
				var res3: Dictionary = ConstructionSim.found_settlement(world, civ, origin.id, int(best["region_id"]), false)
				if bool(res3["ok"]):
					civ.log_decision("Founded %s — %s" % [str(res3.get("message", "a new settlement")), str(best["reason"])], world.year)
					civ.goals = _move_goal_front(civ.goals, "Expand to new land")


static func _move_goal_front(goals: Array[String], goal: String) -> Array[String]:
	if goal == "":
		return goals
	var out: Array[String] = [goal]
	for g: String in goals:
		if g != goal and out.size() < 4:
			out.append(g)
	return out


static func _goal_for_building(bid: String) -> String:
	if bid in ["cropland", "market_garden", "orchard", "pasture", "mill", "bakery", "well", "waterworks"]:
		return "Secure food and water"
	if bid in ["house"]:
		return "House a growing population"
	if bid in ["market", "warehouse", "sawmill", "iron_smelter", "copper_smelter", "smithy", "forge", "tailor", "carpenter", "mason", "kiln"]:
		return "Deepen trade and industry"
	if bid in ["school", "library", "hospital"]:
		return "Advance knowledge and public health"
	if bid in ["council_hall"]:
		return "Strengthen administration"
	if bid in ["barracks", "walls"]:
		return "Defend the realm and drill its soldiers"
	if bid == "temple":
		return "Honour the faith and raise public order"
	return "Develop the realm"


static func update_goals(world: WorldState, civ: CivilizationState) -> void:
	var goals: Array[String] = []
	var total_pop: float = 0.0
	var food_months_sum: float = 0.0
	var housing_pressure: float = 0.0
	var count: int = 0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s == null or s.civ_id != civ.id:
			continue
		total_pop += s.population
		food_months_sum += s.food_months
		housing_pressure = maxf(housing_pressure, s.population / maxf(s.housing_cap, 1.0))
		count += 1
	var avg_food: float = food_months_sum / float(maxi(1, count))
	if civ.food_security < 0.9 or avg_food < 2.0:
		goals.append("Secure the food supply")
	if housing_pressure > 0.98:
		goals.append("Build more housing")
	var over_regions: int = world.region_count(civ.id)
	var over_load: float = 1.5 * float(count) + total_pop * 0.0015 + float(over_regions) * 0.04
	var over: float = clampf(over_load / maxf(civ.admin_capacity, 0.5) - 1.0, 0.0, 1.0)
	if over > 0.08:
		goals.append("Strengthen administration")
	if civ.treasury < 45.0:
		goals.append("Refill the treasury")
	if civ.stability < 0.45:
		goals.append("Restore public order")
	var least_loyal: String = ""
	var least_val: float = 0.36
	var class_shares: Dictionary = civ.classes
	var class_sats: Dictionary = civ.class_satisfaction
	for cid: String in class_sats:
		var cs: float = float(class_sats[cid])
		if float(class_shares.get(cid, 0.0)) > 0.05 and cs < least_val:
			least_val = cs
			least_loyal = cid
	if least_loyal != "":
		goals.append("Ease discontent among %s" % GameData.class_display(least_loyal).to_lower())
	var war_foe: CivilizationState = null
	var at_war_now: bool = false
	for w: WarState in world.wars:
		if w.active and (w.attacker == civ.id or w.defender == civ.id):
			at_war_now = true
			war_foe = world.civ(w.defender if w.attacker == civ.id else w.attacker)
			break
	if at_war_now:
		goals.append("Win the war against %s" % (war_foe.name if war_foe != null else "the enemy"))
	elif civ.military < total_pop * 0.04:
		goals.append("Prepare defenses")
	if total_pop > 340.0 and civ.food_security >= 0.9 and civ.treasury >= 80.0 and world.year - civ.last_found_year >= 4:
		goals.append("Expand to new land")
	if TechnologySim.is_fully_learned(civ):
		if civ.active_great_work != "":
			goals.append("Complete the %s" % str(GameData.great_works.get(civ.active_great_work, {}).get("name", "Great Work")))
		elif ProgressSim.has_unfinished_accessible_work(civ):
			goals.append("Begin a Great Work")
	elif civ.research_focus != "":
		goals.append("Research %s" % GameData.tech_name(civ.research_focus))
	if goals.is_empty():
		goals.append("Prosper and grow")
	if goals.size() > 4:
		goals.resize(4)
	civ.goals = goals


static func _ai_bias_map(civ: CivilizationState) -> Dictionary:
	return {
		"research": Effects.ai_bias(civ, "research"),
		"welfare": Effects.ai_bias(civ, "welfare"),
		"wealth": Effects.ai_bias(civ, "wealth"),
		"defense": Effects.ai_bias(civ, "defense"),
		"military": Effects.ai_bias(civ, "military"),
	}


const BUILDING_FARMS: Dictionary = {"cropland": true, "market_garden": true, "orchard": true, "pasture": true}
const BUILDING_MINES: Dictionary = {"quarry": true, "clay_pit": true, "iron_mine": true, "copper_mine": true, "coal_mine": true}


static func _settlement_context(s: SettlementState, civ: CivilizationState = null, biases: Dictionary = {}) -> Dictionary:
	# Precompute which goods this settlement produces and consumes in its current
	# buildings, so scoring all thirty building types does not rescan them each time.
	var produced: Dictionary = {}
	var users: Dictionary = {}
	for bid: String in s.buildings:
		if int(s.buildings[bid]) <= 0:
			continue
		var recipe: Dictionary = GameData.buildings.get(bid, {}).get("recipe", {})
		if recipe.is_empty():
			continue
		var out_id: String = str(recipe.get("output", ""))
		if out_id != "":
			produced[out_id] = true
		for in_id: String in recipe.get("inputs", {}):
			users[in_id] = true
	var inv: Dictionary = s.inventory
	var total_units: float = 0.0
	for res_id: String in inv:
		total_units += maxf(0.0, float(inv[res_id]))
	var serv: Dictionary = s.services
	var ctx: Dictionary = {
		"produced": produced, "users": users,
		"water": float(serv.get("water", 0.7)),
		"waterworks_water": float(serv.get("water", 0.8)),
		"health": float(serv.get("health", 0.5)),
		"total_units": total_units,
		"has_school": s.has_building("school"),
	}
	if civ != null:
		if not biases.is_empty():
			ctx["bias_research"] = float(biases["research"])
			ctx["bias_welfare"] = float(biases["welfare"])
			ctx["bias_wealth"] = float(biases["wealth"])
		else:
			ctx["bias_research"] = Effects.ai_bias(civ, "research")
			ctx["bias_welfare"] = Effects.ai_bias(civ, "welfare")
			ctx["bias_wealth"] = Effects.ai_bias(civ, "wealth")
		ctx["industry_eff"] = float(civ.modifier("industry_efficiency"))
		ctx["research_rate"] = float(civ.modifier("research_rate"))
		ctx["tech_irrigation"] = civ.has_tech("irrigation")
		ctx["tech_bronze"] = civ.has_tech("bronze_working")
		ctx["tech_iron"] = civ.has_tech("iron_working")
	return ctx


static func _ctx_produces(ctx: Dictionary, s: SettlementState, res_id: String) -> bool:
	if ctx.is_empty():
		return _has_local_producer(s, res_id)
	return (ctx["produced"] as Dictionary).has(res_id)


static func _ctx_uses(ctx: Dictionary, s: SettlementState, res_id: String) -> bool:
	if ctx.is_empty():
		return _has_local_user(s, res_id)
	return (ctx["users"] as Dictionary).has(res_id)


static func _building_utility(world: WorldState, civ: CivilizationState, s: SettlementState, r: RegionState, bid: String, check: Dictionary, desires: Dictionary, ctx: Dictionary = {}, want_reason: bool = true) -> Variant:
	var bdef: Dictionary = GameData.buildings[bid]
	var has_ctx: bool = not ctx.is_empty()
	var lvl: int = int(s.buildings.get(bid, 0))
	var next_level: int = int(check.get("next_level", lvl + 1))
	var cost: Dictionary = check.get("cost", EMPTY_COST)
	var pers: Dictionary = civ.personality
	var scholarly: float = float(pers.get("scholarly", 0.5))
	var industrious: float = float(pers.get("industrious", 0.5))
	var ai_research: float = float(ctx["bias_research"]) if has_ctx else Effects.ai_bias(civ, "research")
	var ai_welfare: float = float(ctx["bias_welfare"]) if has_ctx else Effects.ai_bias(civ, "welfare")
	var ai_wealth: float = float(ctx["bias_wealth"]) if has_ctx else Effects.ai_bias(civ, "wealth")
	var pop: float = s.population
	var stier: String = s.tier
	var inv: Dictionary = s.inventory
	var last_prod: Dictionary = s.last_production
	var score: float = 0.0
	var reason: String = ""
	var recipe: Dictionary = bdef.get("recipe", {})
	var need: String = str(recipe.get("need", ""))

	if bid == "house":
		var ratio: float = s.housing_cap / maxf(pop, 1.0)
		if ratio < 1.05:
			score = 6.2 + (1.05 - ratio) * 5.0
			if want_reason: reason = "Homes are overcrowded (%d%% occupancy)." % int(round(ratio * 100.0))
		elif ratio < 1.35:
			score = 2.5
			if want_reason: reason = "Room is needed for a growing population."
		else:
			score = 0.25
			if want_reason: reason = "Housing is already ample."
	elif BUILDING_FARMS.has(bid):
		var months: float = s.food_months
		var pressure: float = clampf(1.15 - months / 3.2, 0.0, 1.15)
		var terrain: float = 1.0
		if bid == "cropland":
			terrain = clampf(r.base_fertility / 0.8, 0.3, 1.25)
			var has_irrig: bool = bool(ctx["tech_irrigation"]) if has_ctx else civ.has_tech("irrigation")
			if r.anomaly == "drought" and has_irrig:
				terrain += 0.1
		elif bid == "market_garden":
			terrain = clampf(0.55 + 0.35 * r.base_fertility, 0.45, 1.15)
		elif bid == "orchard":
			terrain = clampf(r.rainfall / 1100.0, 0.4, 1.1) * clampf(0.6 + 0.4 * r.base_fertility, 0.4, 1.1)
		else:
			terrain = clampf(r.base_fertility / 0.72, 0.4, 1.15)
		score = 1.75 + pressure * 4.5 * terrain + (0.85 if lvl == 0 else 0.0)
		if months > 6.0:
			score -= 2.2
		if s.last_food_ratio < 0.9:
			score += 1.2
		if want_reason: reason = ("Food stores cover only %.1f months." % months) if months < 3.0 else "More food output would support a larger population."
	elif bid == "lumber_camp":
		var timber_need: float = maxf(0.0, 30.0 - float(inv.get("timber", 0.0))) / 30.0
		var forest_ok: float = clampf(r.forest / 0.3, 0.35, 1.0)
		score = 2.15 + timber_need * 3.1 * forest_ok + (0.9 if lvl == 0 else 0.0) + industrious * 0.4
		if r.forest < 0.08:
			score -= 2.0
		if want_reason: reason = "Timber stocks are low and woodland covers %d%% of the district." % int(round(r.forest * 100.0))
	elif BUILDING_MINES.has(bid):
		var dep_key: String = need.replace("deposit:", "")
		var good: String = str(recipe.get("output", dep_key))
		var rich: float = float(r.deposits.get(dep_key, 0.0))
		var chain_ok: bool = true
		if bid == "copper_mine":
			var tb: bool = bool(ctx["tech_bronze"]) if has_ctx else civ.has_tech("bronze_working")
			chain_ok = tb or s.has_building("copper_smelter")
		elif bid == "iron_mine":
			var ti: bool = bool(ctx["tech_iron"]) if has_ctx else civ.has_tech("iron_working")
			chain_ok = ti or s.has_building("iron_smelter")
		elif bid == "coal_mine":
			var tb2: bool = bool(ctx["tech_bronze"]) if has_ctx else civ.has_tech("bronze_working")
			var ti2: bool = bool(ctx["tech_iron"]) if has_ctx else civ.has_tech("iron_working")
			chain_ok = tb2 or ti2
		var stock: float = float(inv.get(good, 0.0))
		var local_user: bool = (ctx["users"] as Dictionary).has(good) if has_ctx else _ctx_uses(ctx, s, good)
		score = 1.8 + rich * 1.9 + (0.95 if lvl == 0 and chain_ok else 0.0) + (0.95 if stock < 10.0 else 0.0) - (1.1 if stock > 45.0 else 0.0)
		score += industrious * 0.55
		if local_user:
			score += 1.0
		if not chain_ok:
			score -= 0.9
		if rich < 0.16:
			score -= 1.2
		if want_reason: reason = "A %s deposit here is %d%% rich and the realm needs %s." % [GameData.resource_name(good).to_lower(), int(round(rich * 100.0)), GameData.resource_name(good).to_lower()]
	elif not recipe.is_empty():
		# Processing and crafting workshops.
		var out_id: String = str(recipe.get("output", ""))
		var inputs: Dictionary = recipe.get("inputs", {})
		var produced: Dictionary = ctx["produced"] if has_ctx else {}
		var any_local: bool = false
		var all_local: bool = true
		for in_id: String in inputs:
			var global_supply: bool = float(world.market_supply.get(in_id, 0.0)) > 0.4
			var produces_local: bool = produced.has(in_id) if has_ctx else _ctx_produces(ctx, s, in_id)
			var local: bool = float(inv.get(in_id, 0.0)) >= float(inputs[in_id]) * 0.6 or produces_local or float(last_prod.get(in_id, 0.0)) > 0.05 or global_supply
			if local:
				any_local = true
			else:
				all_local = false
		if inputs.is_empty():
			any_local = true
			all_local = true
		if not any_local:
			if not want_reason:
				return 0.3
			return {"score": 0.3, "reason": "The settlement cannot yet supply the inputs for %s." % GameData.building_name(bid).to_lower()}
		var out_stock: float = float(inv.get(out_id, 0.0))
		var target: float = maxf(3.5, float(desires.get(out_id, 0.0)) * 2.6)
		var pressure: float = clampf(1.0 - out_stock / target, 0.0, 1.25)
		score = 2.35 + pressure * 2.1 + (0.8 if lvl == 0 else 0.0) + industrious * 0.75 + ai_wealth * 0.15
		score += float(ctx["industry_eff"]) * 1.5 if has_ctx else float(civ.modifier("industry_efficiency")) * 1.5
		if out_id == "tools":
			score += 0.75
			var produces_tools: bool = produced.has("tools") if has_ctx else _ctx_produces(ctx, s, "tools")
			if not produces_tools:
				score += 0.55
			# Once tools cover local needs, stop piling up smithies and forges.
			if out_stock > target * 1.2:
				score = minf(score, 0.8)
		if out_id == "building_materials":
			score += 0.4
		if not all_local:
			score -= 0.65
		if out_stock > target * 2.2:
			score -= 3.0 if out_id == "tools" else 1.8
		var produces_out: bool = produced.has(out_id) if has_ctx else _ctx_produces(ctx, s, out_id)
		if produces_out and lvl == 0:
			score -= 1.0
		if want_reason: reason = "%s demand for %s and %s." % ["Strong" if pressure > 0.45 else "Steady", GameData.resource_name(out_id).to_lower(), "local inputs are ready" if all_local else "some inputs must be imported"]
	elif bid == "market":
		var is_town: bool = stier == "Town" or stier == "City" or stier == "Metropolis"
		if lvl == 0:
			score = 3.9 + minf(1.0, pop * 0.0007) + (ai_wealth * 0.25)
			if want_reason: reason = "A marketplace would raise commerce and tax income."
		elif lvl < 3 and is_town:
			score = 2.25 + industrious * 0.4
			if want_reason: reason = "A larger market suits a growing town."
		else:
			score = 0.5
	elif bid == "warehouse":
		var total_units: float = float(ctx["total_units"]) if has_ctx else 0.0
		if not has_ctx:
			for res_id: String in inv:
				total_units += maxf(0.0, float(inv[res_id]))
		var ratio: float = total_units / maxf(s.storage_cap, 1.0)
		if ratio > 0.68:
			score = 4.0 + (ratio - 0.68) * 7.0
			if want_reason: reason = "Stores are %d%% full; spoilage will climb without more space." % int(round(ratio * 100.0))
		else:
			score = 0.35
	elif bid == "well":
		var water: float = float(ctx["water"]) if has_ctx else float(s.services.get("water", 0.7))
		if lvl < 2 and water < 0.88:
			score = 3.4 + (0.9 - water) * 5.0 + (0.5 if lvl == 0 else 0.0) + ai_welfare * 0.15
			if want_reason: reason = "Water access is only %d%%." % int(round(water * 100.0))
		else:
			score = 0.45
	elif bid == "waterworks":
		var water2: float = float(ctx["waterworks_water"]) if has_ctx else float(s.services.get("water", 0.8))
		if lvl < 2 and water2 < 1.02:
			score = 3.2 + (1.02 - water2) * 4.5 + (0.5 if lvl == 0 else 0.0) + (0.45 if pop > 650.0 else 0.0)
			if want_reason: reason = "Clean water is stretched in a settlement of %d people." % int(pop)
		else:
			score = 0.4
	elif bid == "school":
		if lvl == 0:
			score = 3.55 + scholarly * 1.5 + ai_research * 0.8 + ai_welfare * 0.2
			if want_reason: reason = "A school would raise education and research."
		elif lvl < 3 and pop > 700.0:
			score = 2.45 + scholarly * 0.8
			if want_reason: reason = "More teachers would spread learning further."
		else:
			score = 0.4
	elif bid == "library":
		if lvl == 0:
			var rr: float = float(ctx["research_rate"]) if has_ctx else float(civ.modifier("research_rate"))
			score = 3.7 + scholarly * 1.6 + ai_research * 1.0 + minf(0.5, rr * 1.5)
			var has_school: bool = bool(ctx["has_school"]) if has_ctx else s.has_building("school")
			if has_school:
				score += 0.5
			if want_reason: reason = "A library would turn learning into lasting research."
		elif lvl < 3 and pop > 900.0:
			score = 2.5 + scholarly * 0.9 + ai_research * 0.4
			if want_reason: reason = "Scholars are pressing for more shelf space."
		else:
			score = 0.35
	elif bid == "hospital":
		var health: float = float(ctx["health"]) if has_ctx else float(s.services.get("health", 0.5))
		if lvl == 0:
			score = 3.15 + maxf(0.0, 0.68 - health) * 5.0 + (0.65 if s.epidemic_months > 0 else 0.0) + (0.4 if pop > 500.0 else 0.0) + ai_welfare * 0.25
			if want_reason: reason = "Public health is %d%% and healers are few." % int(round(health * 100.0))
		elif lvl < 3 and pop > 900.0:
			score = 2.35 + ai_welfare * 0.3
			if want_reason: reason = "A larger hospice would serve the growing town."
		else:
			score = 0.35
	elif bid == "temple":
		var rel: Dictionary = ReligionSim.religion_by_id(world, civ.religion_id)
		var piety: float = float(civ.personality.get("piety", 0.5))
		var zeal: float = float(rel.get("zeal", 0.5))
		var devout: bool = civ.society_type == "theocratic"
		if devout:
			if lvl == 0:
				score = 2.35 + piety * 1.05 + civ.clergy_power * 0.85 + (0.7 if civ.society_type == "theocratic" else 0.0)
				if zeal > 0.62:
					score += 0.25
				if civ.religious_tension > 0.25:
					score += 0.25
				if civ.secularism > 0.55:
					score -= 0.85
				if want_reason: reason = "A temple would honour %s and strengthen public order." % str(rel.get("name", "the faith"))
			elif lvl < 3 and pop > 650.0:
				score = 1.75 + piety * 0.8 + civ.clergy_power * 0.6 - 0.25 * float(lvl)
				if want_reason: reason = "A larger temple would serve the growing congregation."
			else:
				score = 0.2
		else:
			score = 0.15
	elif bid == "barracks":
		var martial_b: float = float(pers.get("martial", 0.5))
		var war_now: bool = ConflictSim.civ_at_war(world, civ.id)
		if lvl == 0:
			score = 0.45 + (0.75 if war_now else 0.0) + martial_b * 0.35 + (0.20 if stier == "Town" or stier == "City" else 0.0) + (0.25 if civ.has_law("military_conscription") else 0.0)
			if want_reason: reason = "A barracks would drill and house the realm's soldiers."
		elif lvl < 3 and (war_now or martial_b > 0.62 or civ.has_law("military_conscription")):
			score = 0.55 + (0.50 if war_now else 0.0) + martial_b * 0.25 - 0.18 * float(lvl)
			if want_reason: reason = "Larger barracks would improve training and recruitment."
		else:
			score = 0.22
	elif bid == "walls":
		var war_w: bool = ConflictSim.civ_at_war(world, civ.id)
		var threat: float = 0.0
		if war_w:
			threat = 1.0
		else:
			for other: CivilizationState in world.alive_civs():
				if other.id == civ.id:
					continue
				if world.border_contact(civ.id, other.id):
					threat = maxf(threat, clampf((other.military / maxf(civ.military, 1.0) - 0.95) * 1.2, 0.0, 1.0))
					if other.rivalries.has(str(civ.id)) and int((other.rivalries[str(civ.id)] as Dictionary).get("level", 0)) >= 2:
						threat = maxf(threat, 0.55)
		if lvl == 0:
			var is_cap_w: bool = s.id == civ.capital_id
			score = 0.45 + threat * 1.25 + (0.15 if (stier == "Town" or stier == "City") else 0.0) + (0.15 if is_cap_w else 0.0) + float(pers.get("risk", 0.5)) * -0.20
			if want_reason: reason = "Walls would shelter the settlement against a strong or hostile neighbour."
		elif lvl < 3 and (threat > 0.55 or war_w):
			score = 0.50 + threat * 1.0 - 0.18 * float(lvl)
			if want_reason: reason = "Stronger walls would make the settlement harder to besiege."
		else:
			score = 0.20
	elif bid == "council_hall":
		var over: float = float(ctx["overstretch"]) if has_ctx else -1.0
		if over < 0.0:
			over = PoliticsSim.overstretch(world, civ)
		if lvl == 0:
			var is_town2: bool = stier == "Town" or stier == "City"
			score = 3.75 + over * 6.0 + (0.4 if is_town2 else 0.0)
			if want_reason: reason = "A council hall would strengthen local administration."
		elif over > 0.06 and lvl < 3:
			score = 2.85 + over * 6.0
			if want_reason: reason = "The realm is administratively overstretched."
		else:
			score = 0.5
	else:
		score = 1.0
		if want_reason: reason = "A useful addition to the settlement."
	# Cost pressure and diminishing returns for upgrades.
	if score > 0.5:
		var goods_total: float = 0.0
		var goods_cost: Dictionary = cost.get("goods", EMPTY_GOODS)
		for gid: String in goods_cost:
			goods_total += float(goods_cost[gid])
		score -= float(cost.get("gold", 0.0)) * 0.012 + goods_total * 0.017
		if lvl > 0:
			score -= 0.35
		if next_level > 1:
			score -= 0.15 * float(next_level - 1)
	if not want_reason:
		return maxf(0.0, score)
	if reason == "":
		if want_reason: reason = "It fills a useful role in the settlement."
	return {"score": maxf(0.0, score), "reason": reason}


static func _has_local_producer(s: SettlementState, res_id: String) -> bool:
	for bid: String in s.buildings:
		if int(s.buildings[bid]) <= 0:
			continue
		var recipe: Dictionary = GameData.buildings.get(bid, {}).get("recipe", {})
		if str(recipe.get("output", "")) == res_id:
			return true
	return false


static func _has_local_user(s: SettlementState, res_id: String) -> bool:
	for bid: String in s.buildings:
		if int(s.buildings[bid]) <= 0:
			continue
		var recipe: Dictionary = GameData.buildings.get(bid, {}).get("recipe", {})
		if recipe.get("inputs", {}).has(res_id):
			return true
	return false


static func _consider_expansion(world: WorldState, civ: CivilizationState, settlements: Array[SettlementState], rng: RandomNumberGenerator) -> Dictionary:
	if civ.settlement_ids.size() >= clampi(int(civ.admin_capacity / 1.6), 2, 10):
		return {}
	if world.year - civ.last_found_year < 4 or civ.treasury < 80.0 or civ.food_security < 0.9:
		return {}
	if ConflictSim.civ_at_war(world, civ.id):
		return {}
	var total_pop: float = 0.0
	var housing_pressure: float = 0.0
	for s: SettlementState in settlements:
		total_pop += s.population
		housing_pressure = maxf(housing_pressure, s.population / maxf(s.housing_cap, 1.0))
	if total_pop < 340.0:
		return {}
	# Slow expansion after the first daughter town until the realm's average
	# settlement has filled out, so old towns can grow into cities.
	if settlements.size() >= 2 and total_pop / float(settlements.size()) < 380.0:
		return {}
	var sites: Array[Dictionary] = ConstructionSim.valid_found_sites(world, civ, 6)
	var tried: int = 0
	for site: Dictionary in sites:
		tried += 1
		if tried > 4:
			break
		var origin: SettlementState = world.settlement(int(site["origin_id"]))
		if origin == null:
			continue
		var check: Dictionary = ConstructionSim.can_found(world, civ, origin.id, int(site["region_id"]))
		if not bool(check["ok"]):
			continue
		var r: RegionState = world.region(int(site["region_id"]))
		var score: float = 4.05 + float(civ.personality.get("expansive", 0.5)) * 1.7 + Effects.ai_bias(civ, "expansion") * 0.9
		score += float(site.get("suitability", 0.5)) * 1.3
		score -= float(civ.settlement_ids.size()) * 0.12
		if housing_pressure > 1.0:
			score += 0.8
		if civ.treasury > 180.0:
			score += 0.35
		score += rng.randf_range(-0.45, 0.45)
		var biome_name: String = r.biome_display().to_lower() if r != null else "land"
		return {"type": "found", "score": score, "region_id": int(site["region_id"]), "origin_id": origin.id,
			"reason": "Pioneers could settle fertile %s from %s." % [biome_name, origin.name]}
	return {}


static func annual_step(world: WorldState, civ: CivilizationState) -> void:
	var _pa: int = Time.get_ticks_usec() if Prof.enabled else 0
	if not civ.alive or Simulation.is_player_controlled(world, civ):
		return
	var rng: RandomNumberGenerator = world.rng("ai")
	var _pt: int = Time.get_ticks_usec() if Prof.enabled else 0
	_consider_tax_rate(world, civ)
	if Prof.enabled: Prof.add("ai.annual.tax", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	_consider_laws(world, civ, rng)
	if Prof.enabled: Prof.add("ai.annual.laws", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	_consider_government_reform(world, civ, rng)
	if Prof.enabled: Prof.add("ai.annual.reform", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	update_goals(world, civ)
	if Prof.enabled: Prof.add("ai.annual.goals", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	_claim_frontier(world, civ)
	if Prof.enabled: Prof.add("ai.annual.claim", _pt)
	if Prof.enabled: Prof.add("ai.annual_total", _pa)


static func _claim_frontier(world: WorldState, civ: CivilizationState) -> void:
	# Settled realms slowly absorb unoccupied frontier districts next to their
	# territory. This keeps borders alive on long maps: neighbours eventually meet,
	# trade and friction follow, and no realm stays permanently walled off by a
	# strip of empty land. Growth is deliberately slow (one district every second
	# year) and needs a settled population, a working treasury and public calm.
	if civ.settlement_ids.size() < 2 or civ.treasury < 15.0 or civ.unrest > 0.65:
		return
	if (world.year + civ.id) % 2 != 0:
		return
	var best_rid: int = -1
	var best_score: float = -999.0
	var regions: Array[RegionState] = world.regions
	var rcount: int = regions.size()
	var owned_set: Dictionary = world.owned_region_set(civ.id)
	var own_counts: Dictionary = {}
	for owned_var: Variant in owned_set:
		var own_reg: RegionState = regions[int(owned_var)]
		if not own_reg.land:
			continue
		for nid: int in own_reg.neighbors:
			if nid < 0 or nid >= rcount:
				continue
			var n: RegionState = regions[nid]
			if n.land and not n.lake and n.owner < 0 and n.settlement_id < 0:
				own_counts[nid] = int(own_counts.get(nid, 0)) + 1
	for cand_var: Variant in own_counts:
		var cand_rid: int = int(cand_var)
		var r: RegionState = regions[cand_rid]
		var own_neighbors: int = int(own_counts[cand_var])
		var score: float = float(own_neighbors) * 0.8 + r.base_fertility * 0.5 + r.water * 0.15
		if r.river:
			score += 0.15
		if r.forest > 0.35:
			score += 0.05
		score -= float(r.id) * 0.00001
		if score > best_score or (score == best_score and (best_rid < 0 or cand_rid < best_rid)):
			best_score = score
			best_rid = cand_rid
	if best_rid >= 0:
		world.set_region_owner(best_rid, civ.id)
		world._reach_cache.clear()


static func _consider_tax_rate(world: WorldState, civ: CivilizationState) -> void:
	var target: float = 0.18
	if ConflictSim.civ_at_war(world, civ.id) or civ.treasury < 65.0:
		target = 0.24
	elif civ.avg_satisfaction < 0.48 or civ.unrest > 0.45:
		target = 0.14
	elif civ.treasury > 220.0:
		target = 0.16
	if civ.has_law("grain_dole") or civ.has_law("public_schooling"):
		target += 0.01
	if civ.ruler != null:
		if civ.ruler.traits.has("greedy"):
			target += 0.035
		elif civ.ruler.traits.has("just"):
			target -= 0.025
	target = clampf(target, 0.1, 0.3)
	var t: Dictionary = EconomySim.TAXES
	var old: float = civ.tax_rate
	var step: float = clampf(target - civ.tax_rate, -float(t["ai_step"]), float(t["ai_step"]))
	civ.tax_rate = clampf(civ.tax_rate + step, float(t["ai_min"]), float(t["ai_max"]))
	if absf(civ.tax_rate - old) > 0.004:
		civ.log_decision("Adjusted tax rate to %d%% — %s." % [int(round(civ.tax_rate * 100.0)), "war costs and a thin treasury need revenue" if target > 0.2 else "easing the burden on households" if target < 0.17 else "balancing revenue and contentment"], world.year)


const LAW_WEIGHT_IDS: Dictionary = {
	"lower_satisfaction": 1,
	"research_rate": 2, "education": 2,
	"health": 3, "plague_resistance": 3,
	"stability": 4, "legitimacy": 4,
	"tax_efficiency": 14,
	"commerce": 5, "trade_capacity": 5,
	"food_reserve": 6,
	"farm_output": 7,
	"soil_recovery": 8,
	"forest_recovery": 9,
	"timber_output": 10,
	"military": 11,
	"migration": 12, "culture_spread": 12,
	"culture": 13,
	"workforce": 0, "admin": 0, "storage": 0, "tools_output": 0,
}
const LAW_WEIGHT_COUNT: int = 15
static var _law_meta_version: int = -1
static var _law_meta_order: Array = []
static var _law_meta_by_id: Dictionary = {}
static var _class_index: Dictionary = {}


static func _ensure_law_meta() -> void:
	if _law_meta_version == GameData.data_version and not _law_meta_order.is_empty():
		return
	_law_meta_version = GameData.data_version
	_law_meta_order.clear()
	_law_meta_by_id.clear()
	_class_index.clear()
	for i: int in range(GameData.CLASS_IDS.size()):
		_class_index[GameData.CLASS_IDS[i]] = i
	for lid: String in GameData.laws:
		var law: Dictionary = GameData.laws[lid]
		var effects: Dictionary = law.get("effects", {})
		var eff_ids: Array[int] = []
		var eff_vals: Array[float] = []
		for key: String in effects:
			eff_ids.append(int(LAW_WEIGHT_IDS.get(key, 0)))
			eff_vals.append(float(effects[key]))
		var classes: Dictionary = law.get("classes", {})
		var cls_idx: Array[int] = []
		var cls_vals: Array[float] = []
		for cid: String in classes:
			var ci: int = int(_class_index.get(cid, -1))
			if ci >= 0:
				cls_idx.append(ci)
				cls_vals.append(float(classes[cid]))
		var meta: Dictionary = {
			"lid": lid, "req": str(law.get("requires_tech", "")),
			"eff_ids": eff_ids, "eff_vals": eff_vals,
			"cls_idx": cls_idx, "cls_vals": cls_vals,
			"upkeep": float(law.get("upkeep_pct", 0.0)),
			"landowners_neg": classes.has("landowners") and float(classes["landowners"]) < 0.0,
		}
		_law_meta_by_id[lid] = meta
		_law_meta_order.append(meta)


static func _law_context(world: WorldState, civ: CivilizationState) -> Dictionary:
	_ensure_law_meta()
	var class_vec: PackedFloat64Array = PackedFloat64Array()
	class_vec.resize(maxi(1, GameData.CLASS_IDS.size()))
	class_vec.fill(0.0)
	for i: int in range(GameData.CLASS_IDS.size()):
		class_vec[i] = float(civ.classes.get(GameData.CLASS_IDS[i], 0.0))
	var faction_vec: PackedFloat64Array = PackedFloat64Array()
	faction_vec.resize(maxi(1, GameData.CLASS_IDS.size()))
	faction_vec.fill(0.0)
	for fcid: Variant in civ.factions:
		var fentry: Variant = civ.factions[fcid]
		var fi: int = int(_class_index.get(str(fcid), -1))
		if fi >= 0 and typeof(fentry) == TYPE_DICTIONARY:
			faction_vec[fi] = float((fentry as Dictionary).get("power", 0.0))
	var trait_flags: Dictionary = {}
	var bias_research: float = 0.0
	var bias_welfare: float = 0.0
	var bias_wealth: float = 0.0
	var bias_military: float = 0.0
	if civ.ruler != null:
		for tid: String in civ.ruler.traits:
			trait_flags[tid] = true
			var ai: Dictionary = GameData.leader_traits.get(tid, {}).get("ai", {})
			bias_research += float(ai.get("research", 0.0))
			bias_welfare += float(ai.get("welfare", 0.0))
			bias_wealth += float(ai.get("wealth", 0.0))
			bias_military += float(ai.get("military", 0.0))
	var weights: Array[float] = []
	weights.resize(LAW_WEIGHT_COUNT)
	weights.fill(NAN)
	var landowners_share: float = float(civ.classes.get("landowners", 0.0))
	return {
		"at_war": ConflictSim.civ_at_war(world, civ.id),
		"scholarly": float(civ.personality.get("scholarly", 0.5)),
		"industrial": float(civ.personality.get("industrious", 0.5)),
		"piety": float(civ.personality.get("piety", 0.5)),
		"bias_research": bias_research,
		"bias_welfare": bias_welfare,
		"bias_wealth": bias_wealth,
		"bias_military": bias_military,
		"weights": weights,
		"class_vec": class_vec,
		"faction_vec": faction_vec,
		"trait_flags": trait_flags,
		"upkeep_mult": 4.0 if civ.treasury < 90.0 else 2.0,
		"culture_influence": civ.culture_influence,
		"landowners_high": landowners_share > 0.14,
	}


static func _law_weight(wi: int, world: WorldState, civ: CivilizationState, lctx: Dictionary) -> float:
	match wi:
		1:
			return 4.5 if civ.avg_satisfaction < 0.58 else 1.2
		2:
			return 0.8 + float(lctx["scholarly"]) * 1.7 + float(lctx["bias_research"]) * 0.6
		3:
			return 0.8 + maxf(0.0, 0.65 - civ.avg_satisfaction) * 2.0 + float(lctx["bias_welfare"]) * 0.6
		4:
			return 1.4 + maxf(0.0, 0.58 - civ.stability) * 3.5
		5:
			return 0.8 + float(lctx["industrial"]) * 0.6 + float(lctx["bias_wealth"]) * 0.5
		6:
			return 1.1 + maxf(0.0, 1.0 - civ.food_security) * 3.0 + (0.5 if civ.food_security < 0.92 else 0.0)
		7:
			return 0.9 + maxf(0.0, 1.0 - civ.food_security) * 2.5
		8:
			return 1.0 + (0.5 if civ.food_security < 0.95 else 0.0)
		9:
			return 1.1
		10:
			return 0.5
		11:
			return 1.0 + (1.6 if bool(lctx["at_war"]) else 0.0) + float(lctx["bias_military"]) * 0.5
		12:
			return 0.8
		13:
			return 0.8 + float(lctx["piety"]) * 0.8
		14:
			return 1.0 + maxf(0.0, 80.0 - civ.treasury) / 70.0
		_:
			return 1.0


static func _law_utility_for_meta(world: WorldState, civ: CivilizationState, lid: String, meta: Dictionary, lctx: Dictionary) -> float:
	var score: float = 0.0
	var weights: Array = lctx["weights"]
	var eff_ids: Array = meta["eff_ids"]
	var eff_vals: Array = meta["eff_vals"]
	for i: int in range(eff_ids.size()):
		var wi: int = eff_ids[i]
		var weight: float = float(weights[wi])
		if is_nan(weight):
			weight = _law_weight(wi, world, civ, lctx)
			weights[wi] = weight
		score += float(eff_vals[i]) * weight
	# Class support, weighted by population share and a little political noise.
	var class_delta: float = 0.0
	var class_vec: PackedFloat64Array = lctx["class_vec"]
	var cls_idx: Array = meta["cls_idx"]
	var cls_vals: Array = meta["cls_vals"]
	for i: int in range(cls_idx.size()):
		class_delta += float(class_vec[int(cls_idx[i])]) * float(cls_vals[i])
	score += class_delta * 5.5
	score -= float(meta["upkeep"]) * float(lctx["upkeep_mult"])
	if civ.ruler != null:
		var tf: Dictionary = lctx["trait_flags"]
		if not tf.is_empty():
			match lid:
				"grain_dole", "debt_relief", "land_reform":
					if bool(tf.get("just", false)):
						score += 0.24
					if bool(tf.get("greedy", false)):
						score -= 0.22
				"public_health":
					if bool(tf.get("just", false)):
						score += 0.24
				"public_schooling":
					if bool(tf.get("just", false)):
						score += 0.24
					if bool(tf.get("scholarly", false)):
						score += 0.22
				"free_cities", "tariff_walls":
					if bool(tf.get("greedy", false)):
						score += 0.14
				"military_conscription":
					if bool(tf.get("martial", false)):
						score += 0.24
				"open_borders":
					if bool(tf.get("diplomatic", false)):
						score += 0.18
				"religious_toleration":
					if bool(tf.get("diplomatic", false)):
						score += 0.18
					if bool(tf.get("pious", false)):
						score += 0.1
				"guild_charters", "forest_stewardship":
					if bool(tf.get("pragmatic", false)):
						score += 0.1
	if lid == "military_conscription" and not bool(lctx["at_war"]):
		score -= 0.15
	if lid == "open_borders" and float(lctx["culture_influence"]) > 25.0:
		score += 0.08
	# Faction pressure: powerful factions push for laws they like.
	var faction_vec: PackedFloat64Array = lctx["faction_vec"]
	for i: int in range(cls_idx.size()):
		score += float(faction_vec[int(cls_idx[i])]) * float(cls_vals[i]) * 1.6
	if bool(meta["landowners_neg"]) and bool(lctx["landowners_high"]):
		score -= 0.12
	# Social structure and faith shape which laws a realm favours.
	score += (SocietySim.law_bias(civ, lid) + ReligionSim.law_bias(world, civ, lid)) * 0.4
	return score


static func _law_utility(world: WorldState, civ: CivilizationState, lid: String, lctx: Dictionary = {}) -> float:
	_ensure_law_meta()
	var meta_v: Variant = _law_meta_by_id.get(lid)
	if meta_v == null:
		return 0.0
	if not lctx.has("weights"):
		lctx = _law_context(world, civ)
	return _law_utility_for_meta(world, civ, lid, meta_v, lctx)


static func _consider_laws(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> void:
	var best_lid: String = ""
	var best_gain: float = 0.0
	var lctx: Dictionary = _law_context(world, civ)
	var tick_f: float = float(world.tick_count)
	var law_state: Dictionary = civ.laws
	var cooldowns: Dictionary = civ.law_cooldowns
	var techs: Dictionary = civ.techs
	for meta: Dictionary in _law_meta_order:
		var lid: String = str(meta["lid"])
		var req: String = str(meta["req"])
		if req != "" and not bool(techs.get(req, false)):
			continue
		if float(cooldowns.get(lid, 0.0)) > tick_f:
			continue
		var active: bool = law_state.has(lid) and bool(law_state[lid])
		var u: float = _law_utility_for_meta(world, civ, lid, meta, lctx) + rng.randf_range(-0.08, 0.08)
		if active:
			# Repeal only clearly harmful laws, and keep a margin to avoid flip-flopping.
			if u < -0.38 and absf(u) > best_gain:
				best_gain = absf(u)
				best_lid = lid
		else:
			if u > 0.26 and u > best_gain:
				best_gain = u
				best_lid = lid
	if best_lid == "":
		return
	var was_active: bool = law_state.has(best_lid) and bool(law_state[best_lid])
	var res: Dictionary = PoliticsSim.toggle_law(world, civ, best_lid, false)
	if bool(res.get("ok", false)):
		civ.log_decision("%s %s — %s" % ["Repealed" if was_active else "Enacted", GameData.law_name(best_lid), "factions and conditions favored the change"], world.year)


static func _government_fit_context(world: WorldState, civ: CivilizationState) -> Dictionary:
	var total_pop: float = 0.0
	var education_sum: float = 0.0
	var health_sum: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			total_pop += s.population
			education_sum += float(s.services.get("education", 0.2))
			health_sum += float(s.services.get("health", 0.5))
	return {
		"at_war": ConflictSim.civ_at_war(world, civ.id),
		"over": PoliticsSim.overstretch(world, civ),
		"total_pop": total_pop,
		"education": education_sum / float(maxi(1, civ.settlement_ids.size())),
		"health_sum": health_sum,
		"bias_research": Effects.ai_bias(civ, "research"),
	}


static func _government_fit(world: WorldState, civ: CivilizationState, gid: String, fctx: Dictionary = {}) -> float:
	var g: Dictionary = GameData.governments.get(gid, {})
	var mods: Dictionary = g.get("modifiers", {})
	var fit: float = 0.0
	var use_ctx: bool = not fctx.is_empty()
	var at_war: bool = bool(fctx["at_war"]) if use_ctx else ConflictSim.civ_at_war(world, civ.id)
	var over: float = float(fctx["over"]) if use_ctx else PoliticsSim.overstretch(world, civ)
	var total_pop: float = float(fctx["total_pop"]) if use_ctx else 0.0
	var education: float = float(fctx["education"]) if use_ctx else 0.0
	var bias_research: float = float(fctx["bias_research"]) if use_ctx else Effects.ai_bias(civ, "research")
	if not use_ctx:
		var education_sum: float = 0.0
		for sid: int in civ.settlement_ids:
			var s: SettlementState = world.settlement(sid)
			if s != null and s.civ_id == civ.id:
				total_pop += s.population
				education_sum += float(s.services.get("education", 0.2))
		education = education_sum / float(maxi(1, civ.settlement_ids.size()))
	for key: String in mods:
		var v: float = float(mods[key])
		var weight: float = 0.8
		match key:
			"lower_satisfaction":
				weight = 4.0 if civ.avg_satisfaction < 0.56 else 1.0
			"merchant_satisfaction":
				weight = 1.0 + float(civ.factions.get("merchants", {}).get("power", 0.0)) * 3.0
			"scholar_satisfaction":
				weight = 0.9 + education * 3.0 + float(civ.personality.get("scholarly", 0.5)) * 1.2
			"landowner_satisfaction":
				weight = 0.8 + float(civ.factions.get("landowners", {}).get("power", 0.0)) * 2.5
			"research_rate":
				weight = 0.9 + education * 3.0 + float(civ.personality.get("scholarly", 0.5)) * 2.0 + bias_research * 0.7
			"commerce":
				weight = 0.9 + (1.0 if civ.treasury < 140.0 else 0.3) + float(civ.personality.get("industrious", 0.5)) * 1.2
			"tax_efficiency":
				weight = 0.8 + (1.0 if civ.treasury < 100.0 else 0.3)
			"military":
				weight = 1.0 + (2.0 if at_war else 0.0) + float(civ.personality.get("martial", 0.5)) * 1.5
			"stability":
				weight = 1.2 + maxf(0.0, 0.6 - civ.stability) * 4.0
			"legitimacy":
				weight = 1.0 + maxf(0.0, 0.6 - civ.legitimacy) * 3.0
			"admin":
				weight = 0.6 + (1.8 if over > 0.08 else 0.25)
			"expansion":
				weight = (1.3 if over < 0.05 else -0.8) * (0.5 + float(civ.personality.get("expansive", 0.5)))
			"culture":
				weight = 0.7 + float(civ.personality.get("piety", 0.5)) * 1.4
			"health":
				weight = 0.8 + maxf(0.0, 0.65 - civ.avg_satisfaction) * 2.0
			"trade_capacity":
				weight = 0.8 + float(civ.personality.get("industrious", 0.5)) * 0.8
			_: weight = 0.8
		fit += v * weight
	# Ruler personality matches
	var bias: Dictionary = g.get("bias", {})
	if civ.ruler != null:
		for trait_id: String in civ.ruler.traits:
			fit += float(bias.get(trait_id, 0.0)) * 0.7
	# Structural fit
	if gid in ["republic", "city_state"] and education > 0.32 and civ.has_tech("writing"):
		fit += 0.28
	if gid == "city_state":
		if civ.settlement_ids.size() <= 2:
			fit += 0.35
		else:
			fit -= 0.55
	if gid == "republic" and civ.settlement_ids.size() >= 3:
		fit += 0.18
	if gid == "monarchy" and (at_war or civ.military > total_pop * 0.07):
		fit += 0.32
	if gid == "theocracy" and float(civ.personality.get("piety", 0.5)) > 0.62:
		fit += 0.25
	if gid == "oligarchy" and float(civ.classes.get("merchants", 0.0)) > 0.09 and civ.treasury > 110.0:
		fit += 0.22
	if gid == "tribal_confederation" and civ.settlement_ids.size() <= 2:
		fit += 0.25
	if gid == "tribal_confederation" and civ.settlement_ids.size() >= 4:
		fit -= 0.4
	fit += SocietySim.government_fit_bonus(civ, gid)
	return fit


static func _consider_government_reform(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> void:
	if world.year - civ.founded_year < 12:
		return
	if civ.stability >= 0.52 and civ.crisis_months < 3:
		return
	var check: Dictionary = PoliticsSim.can_reform_government(world, civ)
	if not bool(check["ok"]):
		return
	if rng.randf() > 0.5:
		return
	var fctx: Dictionary = _government_fit_context(world, civ)
	var current_fit: float = _government_fit(world, civ, civ.government, fctx)
	var best_gid: String = ""
	var best_fit: float = current_fit + 0.62
	for gid: String in GameData.governments:
		if gid == civ.government:
			continue
		var f: float = _government_fit(world, civ, gid, fctx)
		if f > best_fit:
			best_fit = f
			best_gid = gid
	if best_gid == "":
		return
	var cause: String = "Low stability (%d%%) and pressure from %s led the government to change." % [int(round(civ.stability * 100.0)), GameData.government_name(best_gid).to_lower()]
	var res: Dictionary = PoliticsSim.reform_government(world, civ, best_gid, cause, false)
	if bool(res.get("ok", false)):
		civ.log_decision("Changed government to %s — %s" % [GameData.government_name(best_gid), cause], world.year)
		Effects.refresh(civ)
