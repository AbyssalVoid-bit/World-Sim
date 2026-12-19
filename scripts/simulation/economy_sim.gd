class_name EconomySim
extends RefCounted
const Prof = preload("res://scripts/simulation/sim_profiler.gd")
const Pool = preload("res://scripts/simulation/parallel_pool.gd")
static var use_threads: bool = true
static var _parallel_phase: bool = false
static var _w_world: Variant = null
static var _w_active: Array = []
static var _w_results: Array = []
## Monthly economy: production chains, trade, consumption, prices, income and taxes.
## Goods are real stocks; shortages and gluts move prices; trade moves real goods.

const FOOD_NEED_PER_PERSON: float = 0.055
const CLOTHING_NEED_PER_PERSON: float = 0.0035
const POTTERY_NEED_PER_PERSON: float = 0.0016
const FURNITURE_NEED_PER_PERSON: float = 0.00045
const FOOD_BASKET: Dictionary = {"grain": 0.4, "vegetables": 0.2, "fruit": 0.08, "livestock": 0.17, "bread": 0.15}
const TRADE_GOODS: Array[String] = ["grain", "vegetables", "fruit", "livestock", "bread", "timber", "stone", "clay", "iron_ore", "copper_ore", "coal", "lumber", "flour", "iron", "copper", "tools", "clothing", "furniture", "building_materials", "pottery"]
const TARGET_MONTHS_SPECIAL: Dictionary = {"clothing": 2.0, "pottery": 2.0, "furniture": 2.0, "flour": 1.6, "lumber": 1.6, "iron": 1.6, "copper": 1.6, "tools": 2.2, "building_materials": 2.2, "stone": 1.8, "timber": 1.8, "clay": 1.8}
# Working-stock floors for processed goods that construction and upgrades draw on.
const WORKSHOP_STOCK_FLOOR: Dictionary = {
	"tools": 40.0, "building_materials": 160.0, "lumber": 120.0, "iron": 90.0, "copper": 90.0
}
const DURABLE_GOODS: Array[String] = ["tools", "stone", "clay", "iron_ore", "copper_ore", "coal", "iron", "copper", "building_materials", "lumber", "timber"]
# Raw extraction goods stop piling up once local demand is comfortably covered,
# so timber and stone do not flood the market into a permanent price floor.
const RAW_STOCK_FLOOR: Dictionary = {
	"timber": 80.0, "stone": 80.0, "clay": 35.0, "iron_ore": 45.0, "copper_ore": 40.0, "coal": 45.0
}
# Numbers quoted in docs/REALISM.md. Refactored code reads these keys.
const SPOILAGE: Dictionary = {
	"food_base": 0.022, "food_overflow": 0.055, "preserve_scale": 0.7, "preserve_cap": 0.35,
	"durable_base": 0.0012, "durable_overflow": 0.0012,
	"other_base": 0.003, "other_overflow": 0.007, "cap": 0.25,
}
const PRICES: Dictionary = {
	"elasticity": 0.55, "ratio_min": 0.45, "ratio_max": 3.2,
	"stock_base": 1.22, "stock_slope": 0.09, "stock_cap": 4.0,
	"stock_min": 0.86, "stock_max": 1.22,
	"no_supply_mult": 3.6, "no_demand_mult": 0.72,
	"move_rate": 0.2, "reversion": 0.012, "clamp_min": 0.4, "clamp_max": 4.0,
	"min_flow": 0.05, "demand_floor": 0.1,
}
const TAXES: Dictionary = {
	"default_rate": 0.18, "ai_step": 0.02, "ai_min": 0.08, "ai_max": 0.34,
	"setter_min": 0.05, "setter_max": 0.4, "admin_min": 0.55, "admin_max": 1.2, "cap": 0.55,
}
const STATE_COSTS: Dictionary = {
	"admin_per_settlement_a": 0.7, "admin_per_settlement_b": 0.35,
	"admin_per_population": 0.006, "admin_tax_free": 30.0, "admin_tax_share": 0.8,
	"army_per_military": 0.045, "empty_military_multiplier": 0.94,
	"shortfall_stability_per_gold": 0.004, "shortfall_stability_cap": 0.03,
}
const LAND_USE: Dictionary = {
	"lumber_forest_cost": 0.00025, "forest_recovery_scale": 0.35, "forest_recovery_cap": 0.45,
	"crop_soil_cost": 0.00005, "soil_recovery_scale": 0.55, "soil_recovery_cap": 0.7,
	"mine_deposit_cost": 0.00016, "deposit_floor": 0.03,
	"mine_pollution": 0.00012, "industry_pollution": 0.0003,
	"forest_floor": 0.02, "soil_floor": 0.3, "soil_ceiling": 1.15,
}
const TRADE_FLOW_THRESHOLD: float = 0.15


static func spoilage_rate_for(food: bool, durable: bool, overflow: float, food_reserve_mod: float) -> float:
	var s: Dictionary = SPOILAGE
	var preserve: float = clampf(food_reserve_mod * float(s["preserve_scale"]), 0.0, float(s["preserve_cap"]))
	var spoil: float = 0.0
	if food:
		spoil = float(s["food_base"]) * (1.0 - preserve) + overflow * float(s["food_overflow"])
	elif durable:
		spoil = float(s["durable_base"]) + overflow * float(s["durable_overflow"])
	else:
		spoil = float(s["other_base"]) + overflow * float(s["other_overflow"])
	return clampf(spoil, 0.0, float(s["cap"]))


static func price_target_for(base: float, supply: float, demand: float, stock: float) -> float:
	var p: Dictionary = PRICES
	var min_flow: float = float(p["min_flow"])
	if demand > min_flow and supply > min_flow:
		var ratio: float = demand / supply
		var coverage: float = stock / maxf(demand, float(p["demand_floor"]))
		var stock_factor: float = clampf(float(p["stock_base"]) - float(p["stock_slope"]) * minf(coverage, float(p["stock_cap"])), float(p["stock_min"]), float(p["stock_max"]))
		return base * clampf(pow(ratio, float(p["elasticity"])), float(p["ratio_min"]), float(p["ratio_max"])) * stock_factor
	if demand > min_flow and supply <= min_flow:
		return base * float(p["no_supply_mult"])
	if supply > min_flow and demand <= min_flow:
		return base * float(p["no_demand_mult"])
	return base


static func price_after_update_for(current: float, target: float, base: float) -> float:
	var p: Dictionary = PRICES
	var updated: float = current + (target - current) * float(p["move_rate"])
	updated += (base - updated) * float(p["reversion"])
	return clampf(updated, base * float(p["clamp_min"]), base * float(p["clamp_max"]))


static func effective_tax_rate_for(tax_rate: float, tax_efficiency_mod: float, admin_efficiency: float) -> float:
	var t: Dictionary = TAXES
	var admin_eff: float = clampf(admin_efficiency, float(t["admin_min"]), float(t["admin_max"]))
	var tax_eff: float = (1.0 + tax_efficiency_mod) * admin_eff
	return clampf(tax_rate * tax_eff, 0.0, float(t["cap"]))


static func government_costs_for(settlement_count: int, total_pop: float, last_tax_income: float, military: float) -> Dictionary:
	var c: Dictionary = STATE_COSTS
	var admin_cost: float = float(c["admin_per_settlement_a"]) * float(settlement_count) + total_pop * float(c["admin_per_population"]) + float(settlement_count) * float(c["admin_per_settlement_b"])
	admin_cost += maxf(0.0, last_tax_income - float(c["admin_tax_free"])) * float(c["admin_tax_share"])
	var army_cost: float = military * float(c["army_per_military"])
	return {"admin": admin_cost, "army": army_cost, "total": admin_cost + army_cost}


static func initialize_world_market(world: WorldState) -> void:
	for rid: String in GameData.resources:
		if not world.prices.has(rid):
			world.prices[rid] = float(GameData.resources[rid].get("base_price", 1.0))
		world.market_supply[rid] = 0.0
		world.market_demand[rid] = 0.0


static func simulate_month(world: WorldState) -> void:
	var _tref: int = Time.get_ticks_usec() if Prof.enabled else 0
	for c: CivilizationState in world.civs:
		if c.alive:
			Effects.refresh(c)
	if Prof.enabled: Prof.add("economy.effects_refresh", _tref)
	LogisticsSim.prepare_month(world)
	# Disruptions react to last month's recorded input shortages; clear them
	# before this month's production records new ones.
	_update_disruptions(world)
	for s_short: SettlementState in world.settlements:
		s_short.input_shortages.clear()
	for rid: String in GameData.resources:
		world.market_supply[rid] = 0.0
		world.market_demand[rid] = 0.0
	# 1. Production, spoilage, and maintenance. Household and workshop desires
	# are computed once per settlement and reused for production caps and trade.
	var active: Array = []
	var unique_regions: bool = true
	var seen_regions: Dictionary = {}
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		active.append(s)
		if seen_regions.has(s.region_id) or r.settlement_id != s.id:
			unique_regions = false
		seen_regions[s.region_id] = true
	var desires_by_sid: Dictionary = {}
	var targets_by_sid: Dictionary = {}
	if use_threads and active.size() >= 4 and unique_regions and Pool.threads_available():
		if GameData.building_meta.size() != GameData.buildings.size():
			GameData.ensure_meta()
		for s: SettlementState in active:
			world.settlement_plan(s)
		var results: Array = []
		for i: int in range(active.size()):
			results.append({"supply_ops": [], "demand_ops": [], "desires": {}, "targets": {}})
		var _tpar: int = Time.get_ticks_usec() if Prof.enabled else 0
		_run_parallel_production(world, active, results)
		if Prof.enabled: Prof.add("economy.services_desires_produce_parallel", _tpar)
		for i: int in range(active.size()):
			var s: SettlementState = active[i]
			var res: Dictionary = results[i]
			desires_by_sid[s.id] = res["desires"]
			targets_by_sid[s.id] = res["targets"]
			# Replay every individual addition in settlement and recipe order.
			# Summing per-settlement first would change floating-point rounding.
			for op: Variant in res["supply_ops"]:
				var sup_op: Array = op
				var sup_rid: String = str(sup_op[0])
				world.market_supply[sup_rid] = float(world.market_supply.get(sup_rid, 0.0)) + float(sup_op[1])
			for op: Variant in res["demand_ops"]:
				var dem_op: Array = op
				var dem_rid: String = str(dem_op[0])
				world.market_demand[dem_rid] = float(world.market_demand.get(dem_rid, 0.0)) + float(dem_op[1])
	else:
		for s: SettlementState in active:
			var civ: CivilizationState = world.civ(s.civ_id)
			var r: RegionState = world.region(s.region_id)
			var _ts: int = Time.get_ticks_usec() if Prof.enabled else 0
			DevelopmentSim.calculate_services(world, s)
			if Prof.enabled: Prof.add("economy.services", _ts)
			var _td: int = Time.get_ticks_usec() if Prof.enabled else 0
			var desires: Dictionary = _monthly_desires(world, s)
			if Prof.enabled: Prof.add("economy.desires", _td)
			desires_by_sid[s.id] = desires
			var _tp: int = Time.get_ticks_usec() if Prof.enabled else 0
			_produce_settlement(world, civ, s, r, desires)
			if Prof.enabled: Prof.add("economy.produce", _tp)
# 2. Trade flows.
	var _tt: int = Time.get_ticks_usec() if Prof.enabled else 0
	_run_trade(world, desires_by_sid, targets_by_sid)
	if Prof.enabled: Prof.add("economy.trade_total", _tt)
	# 3. Household consumption, unmet needs, and market demand records.
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		var _tc: int = Time.get_ticks_usec() if Prof.enabled else 0
		_consume_settlement(world, s)
		if Prof.enabled: Prof.add("economy.consume", _tc)
	# 4. Market signals and specialization. Prices settle at the end of the
	# month after government supply and construction demand are also recorded.
	var _tpr: int = Time.get_ticks_usec() if Prof.enabled else 0
	LogisticsSim.update_market_signals(world, targets_by_sid)
	_update_specialization(world)
	if Prof.enabled: Prof.add("economy.prices", _tpr)
	# 5. Income, taxes, government upkeep, and prosperity.
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		c.last_tax_income = 0.0
		c.last_expenses = 0.0
		c.last_tariff_income = 0.0
		c.economic_output = 0.0
		c.food_security = 1.0
		c.avg_satisfaction = 0.0
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		var _ta: int = Time.get_ticks_usec() if Prof.enabled else 0
		_settle_accounts(world, civ, s)
		if Prof.enabled: Prof.add("economy.accounts", _ta)
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		var settlements: Array[SettlementState] = world.civ_settlements(c.id)
		var count: int = maxi(1, settlements.size())
		c.avg_satisfaction /= float(count)
		c.food_security /= float(count)
		var _tg: int = Time.get_ticks_usec() if Prof.enabled else 0
		_settle_government_costs(world, c, settlements.size())
		DevelopmentSim.update_civ_admin(world, c)
		if Prof.enabled: Prof.add("economy.gov", _tg)
	_update_civ_economy(world)


static func _produce_settlement(world: WorldState, civ: CivilizationState, s: SettlementState, r: RegionState, desires: Dictionary = {}, supply_buf: Variant = null, demand_buf: Variant = null, supply_ops: Variant = null, demand_ops: Variant = null) -> void:
	s.last_production.clear()
	s.last_consumption.clear()
	s.production_value = 0.0
	s.export_value = 0.0
	s.import_value = 0.0
	s.trade_volume = 0.0
	s.input_cost = 0.0
	s.wage_bill = 0.0
	s.production_cost = 0.0
	s.profit = 0.0
	s.input_shortages.clear()
	s.input_shortage_loss = 0.0
	var inv: Dictionary = s.inventory
	var last_prod: Dictionary = s.last_production
	var last_cons: Dictionary = s.last_consumption
	var water_svc: float = float(s.services.get("water", 0.6))
	var prices: Dictionary = world.prices
	var mods: Dictionary = civ.modifiers
	var farm_out: float = float(mods.get("farm_output", 0.0))
	var orchard_out: float = float(mods.get("orchard_output", 0.0))
	var livestock_out: float = float(mods.get("livestock_output", 0.0))
	var timber_out: float = float(mods.get("timber_output", 0.0))
	var mine_out: float = float(mods.get("mine_output", 0.0))
	var smelter_out: float = float(mods.get("smelter_output", 0.0))
	var tools_out: float = float(mods.get("tools_output", 0.0))
	var industry_eff: float = float(mods.get("industry_efficiency", 0.0))
	var lu: Dictionary = LAND_USE
	var farm_recovery: float = clampf(float(mods.get("forest_recovery", 0.0)) * float(lu["forest_recovery_scale"]), 0.0, float(lu["forest_recovery_cap"]))
	var soil_recovery: float = clampf(float(mods.get("soil_recovery", 0.0)) * float(lu["soil_recovery_scale"]), 0.0, float(lu["soil_recovery_cap"]))
	var drought_res: float = clampf(float(mods.get("drought_resistance", 0.0)), 0.0, 0.75)
	var staff_ratio: float = 1.0
	if s.jobs_total > 0.0:
		staff_ratio = clampf(s.workforce / s.jobs_total, 0.2, 1.0)
	var local_prices: Dictionary = s.local_prices
	# Weather multiplier for agriculture.
	var weather: float = 1.0
	if r.anomaly == "drought":
		weather = 1.0 - 0.58 * r.anomaly_severity * (1.0 - drought_res)
	elif r.anomaly == "flood":
		weather = 1.0 - 0.26 * r.anomaly_severity
	elif r.anomaly == "storm":
		weather = 1.0 - 0.16 * r.anomaly_severity
	# Local snow, wind, erosion and plant cover shape the weather multiplier.
	var weather_agri: float = weather * PlanetSim.agriculture_weather_factor(r) * PlanetSim.soil_factor(r)
	var weather_extract: float = weather * PlanetSim.extraction_weather_factor(r)
	var supply_map: Dictionary = world.market_supply if supply_buf == null else supply_buf
	var demand_map: Dictionary = world.market_demand if demand_buf == null else demand_buf
	var record_ops: bool = supply_ops != null
	var plan: Dictionary = world.settlement_plan(s)
	var recipes: Array = plan["recipes"]
	var season_factor: float = -1.0
	for entry: Array in recipes:
		var kind: int = int(entry[0])
		var lvl: int = int(entry[1])
		var out_id: String = str(entry[2])
		var inputs: Dictionary = entry[3]
		var dep_key: String = str(entry[4])
		var amount: float = float(entry[5])
		var lvl_extra: float = float(maxi(0, lvl - 1))
		var bid: String = str(entry[8]) if entry.size() > 8 else ""
		var recipe_staff: float = float(s.staffing.get(bid, staff_ratio)) if not s.staffing.is_empty() else staff_ratio
		# Stock caps stop workshops and farms from burying themselves in goods.
		if out_id != "":
			if not inputs.is_empty():
				pass  # workshop cap is applied smoothly after env/tech are known
			elif RAW_STOCK_FLOOR.has(out_id):
				var raw_cap: float = 8.0 + float(desires.get(out_id, 0.0)) * 3.0
				raw_cap = maxf(raw_cap, float(RAW_STOCK_FLOOR[out_id]))
				if float(inv.get(out_id, 0.0)) >= raw_cap:
					continue
			elif bool(entry[7]):
				var food_cap: float = 10.0 + float(desires.get(out_id, 0.0)) * 4.0
				if float(inv.get(out_id, 0.0)) >= food_cap:
					continue
		# Recipe yield and environment/technology modifiers (matches _run_recipe).
		var level_factor: float = (1.0 + 0.55 * lvl_extra) * recipe_staff
		var env: float = 1.0
		var tech: float = 1.0
		match kind:
			1:
				if season_factor < 0.0:
					season_factor = EnvironmentSim.season_growth_factor(world, r)
				env = clampf(0.24 + 0.92 * r.effective_fertility(), 0.22, 1.45) * weather_agri * season_factor
				tech = 1.0 + farm_out
				if r.anomaly == "drought":
					tech *= 1.0 + drought_res * 0.18
			2:
				if season_factor < 0.0:
					season_factor = EnvironmentSim.season_growth_factor(world, r)
				env = clampf(0.3 + 0.78 * r.effective_fertility(), 0.25, 1.35) * weather_agri * season_factor * clampf(0.72 + 0.32 * water_svc, 0.5, 1.12)
				tech = 1.0 + farm_out
			3:
				if season_factor < 0.0:
					season_factor = EnvironmentSim.season_growth_factor(world, r)
				env = clampf(0.34 + 0.68 * r.effective_fertility(), 0.25, 1.3) * weather_agri * season_factor * clampf(0.7 + 0.35 * water_svc, 0.5, 1.15)
				tech = 1.0 + farm_out * 0.55 + orchard_out
			4:
				if season_factor < 0.0:
					season_factor = EnvironmentSim.season_growth_factor(world, r)
				env = clampf(0.3 + 0.82 * r.effective_fertility(), 0.24, 1.32) * weather_agri * season_factor
				tech = 1.0 + livestock_out + farm_out * 0.3
			5:
				env = clampf(0.16 + 0.96 * r.forest, 0.2, 1.24) * weather_extract
				tech = 1.0 + timber_out
			6:
				env = clampf(0.16 + 1.02 * float(r.deposits.get(dep_key, 0.0)), 0.18, 1.25) * weather_extract
				tech = 1.0 + mine_out
			7, 8:
				tech = 1.0 + smelter_out + industry_eff * 0.4
			9:
				tech = 1.0 + tools_out + industry_eff * 0.4
			_:
				tech = 1.0 + industry_eff
		# Throttle workshop output smoothly as its store fills, so production and
		# market supply match consumption instead of arriving in sharp bursts.
		if out_id != "" and not inputs.is_empty():
			var stock_cap: float = 12.0 + float(desires.get(out_id, 0.0)) * 3.0
			stock_cap = maxf(stock_cap, WORKSHOP_STOCK_FLOOR.get(out_id, 20.0))
			var room: float = stock_cap - float(inv.get(out_id, 0.0))
			if room <= 0.0:
				continue
			var potential: float = amount * level_factor * env * tech
			level_factor *= clampf(room / maxf(potential, 0.001), 0.0, 1.0)
		var input_ratio: float = 1.0
		if not inputs.is_empty():
			var used_inputs: Dictionary = {}
			for in_id: String in inputs:
				var need_qty: float = float(inputs[in_id]) * level_factor
				var have: float = float(inv.get(in_id, 0.0))
				var ratio: float = 1.0 if need_qty <= 0.0 else clampf(have / need_qty, 0.0, 1.0)
				if ratio < input_ratio:
					input_ratio = ratio
				used_inputs[in_id] = need_qty * input_ratio
				if ratio < 0.999:
					s.input_shortages[in_id] = float(s.input_shortages.get(in_id, 0.0)) + 1.0
			if input_ratio <= 0.001:
				s.input_shortage_loss += amount * level_factor * env * tech
				continue
			for in_id: String in used_inputs:
				var in_qty: float = float(used_inputs[in_id])
				inv[in_id] = maxf(0.0, float(inv.get(in_id, 0.0)) - in_qty)
				last_cons[in_id] = float(last_cons.get(in_id, 0.0)) + in_qty
				s.input_cost += in_qty * float(local_prices.get(in_id, prices.get(in_id, 1.0)))
				if record_ops:
					(demand_ops as Array).append([in_id, in_qty])
				else:
					demand_map[in_id] = float(demand_map.get(in_id, 0.0)) + in_qty
		var out_qty: float = amount * level_factor * input_ratio * env * tech
		if out_qty <= 0.0:
			continue
		# Physical disruption and local specialization shape real output.
		var sector: String = DevelopmentSim.sector_for_building(bid) if bid != "" else "industry"
		out_qty *= _disruption_multiplier(s, sector)
		if s.specialization_goods.has(out_id) and s.specialization_score > 0.2:
			out_qty *= 1.05
		# Tools wear out in mines and workshops. Without tools, output falls.
		if kind >= 5 and kind <= 11 and out_qty > 0.0:
			var tool_need: float = out_qty * 0.02
			var tools_have: float = float(inv.get("tools", 0.0))
			var tool_ratio: float = clampf(tools_have / maxf(tool_need, 0.001), 0.0, 1.0)
			if tool_ratio < 0.999:
				out_qty *= 0.86 + 0.14 * tool_ratio
				s.input_shortages["tools"] = float(s.input_shortages.get("tools", 0.0)) + 1.0
			var used_tools: float = tool_need * tool_ratio
			# Keep a reserve of one tool in the store for founding and repairs.
			if used_tools > 0.0 and tools_have - used_tools >= 1.0:
				inv["tools"] = maxf(0.0, tools_have - used_tools)
				last_cons["tools"] = float(last_cons.get("tools", 0.0)) + used_tools
				s.input_cost += used_tools * float(local_prices.get("tools", prices.get("tools", 14.0)))
				if record_ops:
					(demand_ops as Array).append(["tools", used_tools])
				else:
					demand_map["tools"] = float(demand_map.get("tools", 0.0)) + used_tools
		if out_qty <= 0.0:
			continue
		inv[out_id] = float(inv.get(out_id, 0.0)) + out_qty
		last_prod[out_id] = float(last_prod.get(out_id, 0.0)) + out_qty
		if record_ops:
			(supply_ops as Array).append([out_id, out_qty])
		else:
			supply_map[out_id] = float(supply_map.get(out_id, 0.0)) + out_qty
		s.production_value += out_qty * float(local_prices.get(out_id, prices.get(out_id, 1.0)))
		# Environmental consequences of extraction and industry.
		if kind == 5:
			var cut: float = out_qty * float(lu["lumber_forest_cost"]) * (1.0 - farm_recovery)
			r.forest = clampf(r.forest - cut, float(lu["forest_floor"]), 1.0)
		elif kind >= 1 and kind <= 3:
			var soil_cost: float = out_qty * float(lu["crop_soil_cost"]) * (1.0 - soil_recovery)
			r.soil_health = clampf(r.soil_health - soil_cost, float(lu["soil_floor"]), float(lu["soil_ceiling"]))
		elif kind == 6:
			if r.deposits.has(dep_key):
				r.deposits[dep_key] = maxf(float(lu["deposit_floor"]), float(r.deposits[dep_key]) - out_qty * float(lu["mine_deposit_cost"]))
			r.pollution = clampf(r.pollution + out_qty * float(lu["mine_pollution"]), 0.0, 1.0)
		elif kind == 10:
			r.pollution = clampf(r.pollution + out_qty * float(lu["mine_pollution"]), 0.0, 1.0)
		elif kind == 7 or kind == 8 or kind == 9 or kind == 11:
			r.pollution = clampf(r.pollution + out_qty * float(lu["industry_pollution"]), 0.0, 1.0)
	# Spoilage and storage overflow.
	var _tsp: int = Time.get_ticks_usec() if Prof.enabled else 0
	_apply_spoilage(world, civ, s)
	if Prof.enabled and not _parallel_phase: Prof.add("economy.spoilage", _tsp)
	s.production_value *= (0.9 + 0.12 * clampf(float(s.services.get("commerce", 1.0)), 0.5, 2.0))
	s.wage_bill = s.production_value * 0.42
	s.avg_wage = s.wage_bill / maxf(s.workforce, 1.0)
	s.household_income = s.wage_bill / maxf(s.population, 1.0)
	s.production_cost = s.input_cost + s.wage_bill + float(plan["upkeep"]) + s.freight_cost
	s.profit = s.production_value - s.production_cost
	s.real_wage = clampf(s.avg_wage / maxf(s.cost_of_living * 0.5, 0.25), 0.0, 2.0)
	s.sector_wages = {
		"farm": s.avg_wage * 0.85, "extract": s.avg_wage * 0.95, "industry": s.avg_wage * 1.15,
		"trade": s.avg_wage * 1.25, "civic": s.avg_wage * 1.1,
	}
	# Store maintenance cost on the settlement via a hidden key in services for accounts.
	s.services["maintenance"] = float(plan["upkeep"])


static func _run_recipe(world: WorldState, civ: CivilizationState, s: SettlementState, r: RegionState, bid: String, lvl: int, staff_ratio: float, weather: float, recipe: Dictionary = {}) -> Dictionary:
	if recipe.is_empty():
		recipe = GameData.buildings.get(bid, {}).get("recipe", {})
	var mods: Dictionary = civ.modifiers
	var agri_wx: float = weather * PlanetSim.agriculture_weather_factor(r) * PlanetSim.soil_factor(r)
	var extract_wx: float = weather * PlanetSim.extraction_weather_factor(r)
	var output_id: String = str(recipe.get("output", ""))
	var base_amount: float = float(recipe.get("amount", 0.0))
	var level_factor: float = DevelopmentSim.production_scale(lvl) * staff_ratio
	var env: float = 1.0
	var tech: float = 1.0
	var need: String = str(recipe.get("need", ""))
	match bid:
		"cropland":
			env = clampf(0.24 + 0.92 * r.effective_fertility(), 0.22, 1.45) * agri_wx * EnvironmentSim.season_growth_factor(world, r)
			tech = 1.0 + float(mods.get("farm_output", 0.0))
			if r.anomaly == "drought":
				tech *= 1.0 + clampf(float(mods.get("drought_resistance", 0.0)), 0.0, 0.75) * 0.18
		"market_garden":
			env = clampf(0.3 + 0.78 * r.effective_fertility(), 0.25, 1.35) * agri_wx * EnvironmentSim.season_growth_factor(world, r) * clampf(0.72 + 0.32 * float(s.services.get("water", 0.6)), 0.5, 1.12)
			tech = 1.0 + float(mods.get("farm_output", 0.0))
		"orchard":
			env = clampf(0.34 + 0.68 * r.effective_fertility(), 0.25, 1.3) * agri_wx * EnvironmentSim.season_growth_factor(world, r) * clampf(0.7 + 0.35 * float(s.services.get("water", 0.6)), 0.5, 1.15)
			tech = 1.0 + float(mods.get("farm_output", 0.0)) * 0.55 + float(mods.get("orchard_output", 0.0))
		"pasture":
			env = clampf(0.3 + 0.82 * r.effective_fertility(), 0.24, 1.32) * agri_wx * EnvironmentSim.season_growth_factor(world, r)
			tech = 1.0 + float(mods.get("livestock_output", 0.0)) + float(mods.get("farm_output", 0.0)) * 0.3
		"lumber_camp":
			env = clampf(0.16 + 0.96 * r.forest, 0.2, 1.24) * extract_wx
			tech = 1.0 + float(mods.get("timber_output", 0.0))
		"quarry", "clay_pit", "iron_mine", "copper_mine", "coal_mine":
			var dep_key: String = need.replace("deposit:", "")
			var rich: float = float(r.deposits.get(dep_key, 0.0))
			env = clampf(0.16 + 1.02 * rich, 0.18, 1.25) * extract_wx
			tech = 1.0 + float(mods.get("mine_output", 0.0))
		"iron_smelter", "copper_smelter":
			tech = 1.0 + float(mods.get("smelter_output", 0.0)) + float(mods.get("industry_efficiency", 0.0)) * 0.4
		"smithy", "forge":
			tech = 1.0 + float(mods.get("tools_output", 0.0)) + float(mods.get("industry_efficiency", 0.0)) * 0.4
		_:
			tech = 1.0 + float(mods.get("industry_efficiency", 0.0))
	var inputs: Dictionary = recipe.get("inputs", {})
	var input_ratio: float = 1.0
	var used_inputs: Dictionary = {}
	if not inputs.is_empty():
		for in_id: String in inputs:
			var need_qty: float = float(inputs[in_id]) * level_factor
			var have: float = float(s.inventory.get(in_id, 0.0))
			var ratio: float = 1.0 if need_qty <= 0.0 else clampf(have / need_qty, 0.0, 1.0)
			if ratio < input_ratio:
				input_ratio = ratio
			used_inputs[in_id] = need_qty * input_ratio
	if input_ratio <= 0.001:
		return {"output": output_id, "quantity": 0.0}
	for in_id: String in used_inputs:
		var qty: float = float(used_inputs[in_id])
		s.inventory[in_id] = maxf(0.0, float(s.inventory.get(in_id, 0.0)) - qty)
		s.last_consumption[in_id] = float(s.last_consumption.get(in_id, 0.0)) + qty
		world.market_demand[in_id] = float(world.market_demand.get(in_id, 0.0)) + qty
	var qty_out: float = base_amount * level_factor * input_ratio * env * tech
	return {"output": output_id, "quantity": maxf(0.0, qty_out)}


static func _apply_spoilage(_world: WorldState, civ: CivilizationState, s: SettlementState) -> void:
	var inv: Dictionary = s.inventory
	var total_units: float = 0.0
	for rid: String in inv:
		total_units += maxf(0.0, float(inv[rid]))
	var storage_cap: float = s.storage_cap
	var over: float = clampf((total_units - storage_cap) / maxf(storage_cap, 1.0), 0.0, 1.0)
	var reserve_mod: float = float(civ.modifier("food_reserve"))
	if GameData.resource_meta.size() != GameData.resources.size():
		GameData.ensure_meta()
	var rmeta: Dictionary = GameData.resource_meta
	var sp: Dictionary = SPOILAGE
	var preserve: float = clampf(reserve_mod * float(sp["preserve_scale"]), 0.0, float(sp["preserve_cap"]))
	var cap: float = float(sp["cap"])
	var food_spoil: float = clampf(float(sp["food_base"]) * (1.0 - preserve) + over * float(sp["food_overflow"]), 0.0, cap)
	var durable_spoil: float = clampf(float(sp["durable_base"]) + over * float(sp["durable_overflow"]), 0.0, cap)
	var other_spoil: float = clampf(float(sp["other_base"]) + over * float(sp["other_overflow"]), 0.0, cap)
	for rid: String in inv:
		var qty: float = float(inv[rid])
		if qty <= 0.0:
			continue
		var meta: Variant = rmeta.get(rid)
		var spoil: float = other_spoil
		if meta != null:
			var md: Dictionary = meta
			if bool(md.get("is_food", false)):
				spoil = food_spoil
			elif bool(md.get("is_durable", false)):
				spoil = durable_spoil
		inv[rid] = maxf(0.0, qty * (1.0 - spoil))


static func _run_parallel_production(world: WorldState, active: Array, results: Array) -> void:
	_w_world = world
	_w_active = active
	_w_results = results
	_parallel_phase = true
	Pool.run_chunks(Callable(EconomySim, "_econ_chunk_job"), active.size())
	_parallel_phase = false
	_w_active = []
	_w_results = []


static func _econ_chunk_job(chunk: int, tasks: int) -> void:
	var w: WorldState = _w_world
	var count: int = _w_active.size()
	var start: int = (count * chunk) / tasks
	var end: int = (count * (chunk + 1)) / tasks
	for index: int in range(start, end):
		var s: SettlementState = _w_active[index]
		var civ: CivilizationState = w.civ(s.civ_id)
		var r: RegionState = w.region(s.region_id)
		var res: Dictionary = _w_results[index]
		DevelopmentSim.calculate_services(w, s)
		var desires: Dictionary = _monthly_desires(w, s)
		res["desires"] = desires
		res["targets"] = _target_stocks(w, s, desires)
		_produce_settlement(w, civ, s, r, desires, {}, {}, res["supply_ops"], res["demand_ops"])


static func _sort_buyers(a: Array, b: Array) -> bool:
	return float(a[2]) < float(b[2])


static func _sort_sellers(a: Array, b: Array) -> bool:
	return float(a[1]) > float(b[1])


static func _run_trade(world: WorldState, desires_by_sid: Dictionary = {}, targets_by_sid: Dictionary = {}) -> void:
	var active_sales: Array[SettlementState] = []
	for s: SettlementState in world.settlements:
		if s.population >= 1.0:
			active_sales.append(s)
	if active_sales.size() < 2:
		_mark_routes_inactive(world)
		return
	var desires: Dictionary = {}
	var targets: Dictionary = {}
	for s: SettlementState in active_sales:
		var _tdes: int = Time.get_ticks_usec() if Prof.enabled else 0
		var d: Dictionary = desires_by_sid[s.id] if desires_by_sid.has(s.id) else _monthly_desires(world, s)
		desires[s.id] = d
		if targets_by_sid.has(s.id):
			targets[s.id] = targets_by_sid[s.id]
		else:
			targets[s.id] = _target_stocks(world, s, d)
			targets_by_sid[s.id] = targets[s.id]
		desires_by_sid[s.id] = d
		if Prof.enabled and not targets_by_sid.has(s.id): Prof.add("trade.desires_targets", _tdes)
	# Partner reachability changes only when settlements, treaties, wars, or trade
	# modifiers change, so it is cached and recomputed only when that signature moves.
	var _tsig: int = Time.get_ticks_usec() if Prof.enabled else 0
	var sig: String = _trade_signature(world, false)
	if Prof.enabled: Prof.add("trade.signature", _tsig)
	var partners: Dictionary = {}
	var partner_sets: Dictionary = {}
	if sig == world._trade_partners_sig:
		partners = world._trade_partners
		partner_sets = world._trade_partner_sets
	var _tp0: int = Time.get_ticks_usec() if Prof.enabled else 0
	if partners.is_empty():
		var _tpc: int = Time.get_ticks_usec() if Prof.enabled else 0
		partners = _compute_trade_partners(world, active_sales)
		if Prof.enabled: Prof.add("trade.partner_compute", _tpc)
		world._trade_partners = partners
		world._trade_partners_sig = sig
	if partner_sets.is_empty():
		# Set views of partner lists keep the inner buyer/seller loop O(1) per pair.
		for pid_key: Variant in partners:
			var pset: Dictionary = {}
			for pid_val: Variant in partners[pid_key]:
				pset[int(pid_val)] = true
			partner_sets[int(pid_key)] = pset
		world._trade_partner_sets = partner_sets
	if Prof.enabled: Prof.add("trade.partners", _tp0)
	# Temporary aggregate flows per settlement pair.
	var _tfa: int = Time.get_ticks_usec() if Prof.enabled else 0
	var flow_agg: Dictionary = {}
	var civ_flow: Dictionary = {}
	if Prof.enabled: Prof.add("trade.setup", _tfa)
	# Collect surplus sellers and deficit buyers for every trade good in one
	# pass over settlements, then match each good using compact arrays.
	var _tsc: int = Time.get_ticks_usec() if Prof.enabled else 0
	var n_goods: int = TRADE_GOODS.size()
	var goods_sellers: Array = []
	var goods_buyers: Array = []
	for _ri: int in range(n_goods):
		goods_sellers.append([])
		goods_buyers.append([])
	for s: SettlementState in active_sales:
		var tgt: Dictionary = targets[s.id]
		var inv: Dictionary = s.inventory
		var reg: RegionState = world.region(s.region_id)
		var has_reg: bool = reg != null
		var ax: float = (float(reg.x) + 0.5 * float(reg.y & 1)) if has_reg else 0.0
		var oy: float = float(reg.y) if has_reg else 0.0
		for ri: int in range(n_goods):
			var res_id: String = TRADE_GOODS[ri]
			var inv_qty: float = float(inv.get(res_id, 0.0))
			var incoming_qty: float = float(s.incoming.get(res_id, 0.0))
			var target: float = float(tgt.get(res_id, 0.0))
			var surplus: float = inv_qty - target
			if surplus > maxf(1.2, target * 0.18):
				(goods_sellers[ri] as Array).append([s, surplus - maxf(0.5, target * 0.1), has_reg, ax, oy])
			elif inv_qty + incoming_qty < target * 0.88:
				var want: float = target * 0.96 - inv_qty - incoming_qty
				if want > 0.35:
					(goods_buyers[ri] as Array).append([s, want, (inv_qty + incoming_qty) / maxf(target, 0.1), has_reg, ax, oy])
	if Prof.enabled: Prof.add("trade.scan", _tsc)
	for ri: int in range(n_goods):
		var sellers: Array = goods_sellers[ri]
		var buyers: Array = goods_buyers[ri]
		if sellers.is_empty() or buyers.is_empty():
			continue
		var res_id: String = TRADE_GOODS[ri]
		buyers.sort_custom(_sort_buyers)
		sellers.sort_custom(_sort_sellers)
		var _tm: int = Time.get_ticks_usec() if Prof.enabled else 0
		for buy: Array in buyers:
			var buyer: SettlementState = buy[0]
			var need_left: float = float(buy[1])
			if need_left <= 0.01:
				continue
			var buyer_partner_set: Dictionary = partner_sets[buyer.id]
			var buyer_spend_cap: float = maxf(8.0, buyer.wealth * 0.6)
			# Pick the nearest seller with surplus, iterate a few passes.
			for sell: Array in sellers:
				if need_left <= 0.01:
					break
				var seller: SettlementState = sell[0]
				var left: float = float(sell[1])
				if left <= 0.05 or seller.id == buyer.id:
					continue
				if not buyer_partner_set.has(seller.id):
					continue
				var distance: float = 9999.0
				if bool(buy[3]) and bool(sell[2]):
					var dx: float = float(buy[4]) - float(sell[3])
					var dy: float = (float(buy[5]) - float(sell[4])) * 0.8660254
					distance = sqrt(dx * dx + dy * dy)
				else:
					distance = world.hex_distance(buyer.region_id, seller.region_id)
				var cross_civ: bool = buyer.civ_id != seller.civ_id
				var pact: Dictionary = {}
				var tariff_rate: float = 0.0
				if cross_civ:
					var b_civ: CivilizationState = world.civ(buyer.civ_id)
					var s_civ: CivilizationState = world.civ(seller.civ_id)
					pact = LogisticsSim.pact_for(world, b_civ, s_civ)
					if pact.is_empty() or not bool(pact.get("active", false)):
						continue
					var quota_left: float = float(pact.get("quota", 0.0)) - float(pact.get("month_volume", 0.0))
					if quota_left <= 0.02:
						continue
					need_left = minf(need_left, quota_left)
					tariff_rate = float(pact.get("tariff", 0.04))
				var freight_cap: float = minf(buyer.freight_capacity - buyer.freight_used, seller.freight_capacity - seller.freight_used)
				if freight_cap <= 0.02:
					continue
				var freight_cost: float = LogisticsSim.freight_cost_for(world, buyer, seller)
				var risk: float = LogisticsSim.route_disruption(world, buyer, seller)
				var markup: float = clampf(0.06 + 0.012 * distance, 0.06, 0.24)
				markup -= clampf((buyer.infrastructure + seller.infrastructure) / 200.0 * 0.05, 0.0, 0.05)
				var base_price: float = (float(buyer.local_prices.get(res_id, world.prices.get(res_id, 1.0))) + float(seller.local_prices.get(res_id, world.prices.get(res_id, 1.0)))) * 0.5
				var unit_price: float = base_price * (1.0 + maxf(0.02, markup))
				var unit_total: float = unit_price * (1.0 + tariff_rate) + freight_cost
				var afford: float = buyer_spend_cap / maxf(unit_total, 0.01)
				var qty: float = minf(need_left, minf(left, minf(afford, freight_cap)))
				if qty <= 0.02:
					continue
				var months: int = int(LogisticsSim.FREIGHT["shipment_months"]) + (int(LogisticsSim.FREIGHT["disruption_delay"]) if risk > 0.6 else 0)
				var total_paid: float = LogisticsSim.dispatch_shipment(world, buyer, seller, res_id, qty, unit_price, tariff_rate, freight_cost, months)
				if total_paid <= 0.0:
					continue
				buyer_spend_cap -= total_paid
				need_left -= qty
				sell[1] = left - qty
				if cross_civ:
					LogisticsSim.record_pact_trade(pact, res_id, qty, qty * unit_price)
				else:
					civ_flow[buyer.civ_id] = true
				var key_lo: int = mini(buyer.id, seller.id)
				var key_hi: int = maxi(buyer.id, seller.id)
				var key: int = key_lo * 100000 + key_hi
				if not flow_agg.has(key):
					flow_agg[key] = {"a": key_lo, "b": key_hi, "volume": 0.0, "value": 0.0, "tariff": 0.0, "goods": {}}
				var agg: Dictionary = flow_agg[key]
				agg["volume"] = float(agg["volume"]) + qty
				agg["value"] = float(agg["value"]) + qty * unit_price
				agg["tariff"] = float(agg.get("tariff", 0.0)) + qty * unit_price * tariff_rate
				agg["goods"][res_id] = float(agg["goods"].get(res_id, 0.0)) + qty
		if Prof.enabled: Prof.add("trade.match", _tm)
	var _tsame: int = Time.get_ticks_usec() if Prof.enabled else 0
	_ensure_same_civ_routes(world, active_sales, flow_agg, civ_flow, partners, partner_sets, desires, targets)
	if Prof.enabled: Prof.add("trade.same_civ", _tsame)
	var _troute: int = Time.get_ticks_usec() if Prof.enabled else 0
	_update_routes(world, flow_agg)
	if Prof.enabled: Prof.add("trade.routes", _troute)



# ---------------------- PARTNER REACH CACHES -------------------------------
# Partner reachability is recomputed when the trade signature moves. A shared
# BFS table per settlement region and cached owned-land reach sets replace a
# separate search for every settlement pair, which kept year-100+ worlds busy
# for about a tenth of a second each time infrastructure changed.


static func _compute_trade_partners(world: WorldState, active_sales: Array[SettlementState]) -> Dictionary:
	var partners: Dictionary = {}
	var n: int = active_sales.size()
	for s: SettlementState in active_sales:
		partners[s.id] = []
	var civ_of: Array = []
	var alive_civ: Array[bool] = []
	var civ_ids: PackedInt32Array = PackedInt32Array()
	var region_ids: PackedInt32Array = PackedInt32Array()
	var coastal: Array[bool] = []
	var own_ok: Array[bool] = []
	var owned_reach: Array = []
	var same_reach: PackedFloat64Array = PackedFloat64Array()
	var tc_mod: Dictionary = {}
	var sea_range: Dictionary = {}
	var max_tc: float = -10.0
	var max_infra: float = 0.0
	var n_civs: int = world.civs.size()
	for s: SettlementState in active_sales:
		var c: CivilizationState = world.civ(s.civ_id)
		civ_of.append(c)
		alive_civ.append(c != null and c.alive)
		civ_ids.append(s.civ_id)
		region_ids.append(s.region_id)
		var tc: float = float(c.modifier("trade_capacity")) if c != null else 0.0
		tc_mod[s.civ_id] = tc
		if tc > max_tc:
			max_tc = tc
		if s.infrastructure > max_infra:
			max_infra = s.infrastructure
		coastal.append(world.is_coastal(s.region_id))
		if c != null:
			sea_range[c.id] = Effects.sea_trade_range(c)
		var rf: RegionState = world.region(s.region_id)
		own_ok.append(rf != null and rf.owner == s.civ_id)
		owned_reach.append(null)
		same_reach.append(13.0 + tc * 8.0 + s.infrastructure * 0.035)
	# Cross-civ trade permissions, war blocks and reach limits are per civilization
	# pair, not per settlement pair. Build them in one pass over treaties.
	var trade_ok: Dictionary = {}
	var blocked_pairs: Dictionary = {}
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		for other_var: Variant in c.treaties:
			var other: int = int(other_var)
			if other <= c.id:
				continue
			var co: CivilizationState = world.civ(other)
			if co == null or not co.alive:
				continue
			var key: int = c.id * 1000 + other
			if not bool((c.treaties.get(other_var, {}) as Dictionary).get("trade", false)):
				continue
			if not co.treaty_with(c.id, "trade"):
				continue
			if c.embargoes.has(other) or co.embargoes.has(c.id):
				continue
			trade_ok[key] = true
	for w: WarState in world.wars:
		if w.active:
			var k: int = mini(w.attacker, w.defender) * 1000 + maxi(w.attacker, w.defender)
			blocked_pairs[k] = true
			trade_ok.erase(k)
	var cdim: int = n_civs + 2
	var ok_mat: PackedByteArray = PackedByteArray()
	ok_mat.resize(cdim * cdim)
	ok_mat.fill(0)
	var land_mat: PackedFloat64Array = PackedFloat64Array()
	land_mat.resize(cdim * cdim)
	land_mat.fill(0.0)
	var sea_mat: PackedFloat64Array = PackedFloat64Array()
	sea_mat.resize(cdim * cdim)
	sea_mat.fill(0.0)
	for key_var: Variant in trade_ok:
		var k: int = int(key_var)
		if blocked_pairs.has(k):
			continue
		var ca: CivilizationState = world.civ(k / 1000)
		var cb: CivilizationState = world.civ(k % 1000)
		var reach_a: float = 12.0 + float(tc_mod.get(ca.id, 0.0)) * 8.0
		var reach_b: float = 12.0 + float(tc_mod.get(cb.id, 0.0)) * 8.0
		var land_reach: float = maxf(reach_a, reach_b)
		if world.border_contact(ca.id, cb.id):
			land_reach += 3.0
		var idx: int = ca.id * cdim + cb.id
		if idx >= 0 and idx < ok_mat.size():
			ok_mat[idx] = 1
			land_mat[idx] = land_reach
			sea_mat[idx] = minf(float(sea_range.get(ca.id, 0.0)), float(sea_range.get(cb.id, 0.0)))
	var max_depth: int = int(ceil(maxf(13.0 + max_tc * 8.0 + max_infra * 0.035, 12.0 + max_tc * 8.0 + 3.0))) + 5
	if max_depth < 8:
		max_depth = 8
	var dist_rows: Array = []
	dist_rows.resize(n)
	for i: int in range(n):
		dist_rows[i] = PackedInt32Array()
	for i: int in range(n):
		if not alive_civ[i]:
			continue
		var a: SettlementState = active_sales[i]
		var ca_id: int = civ_ids[i]
		var a_region: int = region_ids[i]
		var a_coast: bool = coastal[i]
		var a_list: Array = partners[a.id]
		for j: int in range(i + 1, n):
			if not alive_civ[j]:
				continue
			var b: SettlementState = active_sales[j]
			var cb_id: int = civ_ids[j]
			var b_region: int = region_ids[j]
			if ca_id == cb_id:
				var connected: bool = false
				if a_region == b_region:
					connected = true
				elif own_ok[i] and own_ok[j]:
					if owned_reach[i] == null:
						owned_reach[i] = world.owned_reach_from(ca_id, a_region)
					connected = (owned_reach[i] as Dictionary).has(b_region)
				else:
					connected = _owned_connected(world, ca_id, a_region, b_region)
				if connected:
					a_list.append(b.id)
					(partners[b.id] as Array).append(a.id)
					continue
				var row: PackedInt32Array = dist_rows[i]
				if row.is_empty():
					row = world.land_distances_fast(a_region, max_depth)
					dist_rows[i] = row
				var ld: int = row[b_region] if b_region >= 0 and b_region < row.size() else -1
				if ld >= 0 and float(ld) <= same_reach[i]:
					a_list.append(b.id)
					(partners[b.id] as Array).append(a.id)
					continue
				if a_coast and coastal[j]:
					var sr: float = float(sea_range.get(ca_id, 0.0))
					if sr > 0.0 and world.hex_distance(a_region, b_region) <= sr:
						a_list.append(b.id)
						(partners[b.id] as Array).append(a.id)
				continue
			var lo_id: int = mini(ca_id, cb_id)
			var hi_id: int = maxi(ca_id, cb_id)
			var midx: int = lo_id * cdim + hi_id
			if midx < 0 or midx >= ok_mat.size() or ok_mat[midx] == 0:
				continue
			var row2: PackedInt32Array = dist_rows[i]
			if row2.is_empty():
				row2 = world.land_distances_fast(a_region, max_depth)
				dist_rows[i] = row2
			var ld2: int = row2[b_region] if b_region >= 0 and b_region < row2.size() else -1
			var ok: bool = ld2 >= 0 and float(ld2) <= land_mat[midx]
			if not ok and a_coast and coastal[j]:
				var common: float = sea_mat[midx]
				if common > 0.0 and world.hex_distance(a_region, b_region) <= common:
					ok = true
			if ok:
				a_list.append(b.id)
				(partners[b.id] as Array).append(a.id)
	return partners


static func _ensure_same_civ_routes(world: WorldState, active_sales: Array[SettlementState], flow_agg: Dictionary, civ_flow: Dictionary, partners: Dictionary = {}, partner_sets: Dictionary = {}, desires_by_sid: Dictionary = {}, targets_by_sid: Dictionary = {}) -> void:
	# Nearby settlements of one realm always exchange a little of whatever they
	# hold in relative surplus, even when both markets sit near their target
	# stocks. Without this floor a self-sufficient two-town realm could go
	# years with no active internal trade route at all.
	var by_civ: Dictionary = {}
	for s: SettlementState in active_sales:
		if s.civ_id < 0:
			continue
		var c: CivilizationState = world.civ(s.civ_id)
		if c == null or not c.alive:
			continue
		if not by_civ.has(c.id):
			by_civ[c.id] = []
		(by_civ[c.id] as Array).append(s)
	for cid_var: Variant in by_civ:
		var cid: int = int(cid_var)
		if bool(civ_flow.get(cid, false)):
			continue
		var list: Array = by_civ[cid]
		if list.size() < 2:
			continue
		var best_pair: Array = []
		var best_dist: int = 999999
		for i: int in range(list.size()):
			for j: int in range(i + 1, list.size()):
				var pa: SettlementState = list[i]
				var pb: SettlementState = list[j]
				if partner_sets.is_empty():
					if not _can_trade(world, pa, pb):
						continue
				elif not (partner_sets.get(pa.id, {}) as Dictionary).has(pb.id):
					continue
				var d: int = world.hex_distance(pa.region_id, pb.region_id)
				if d < best_dist:
					best_dist = d
					best_pair = [pa, pb]
		if best_pair.is_empty():
			continue
		var a: SettlementState = best_pair[0]
		var b: SettlementState = best_pair[1]
		var da: Dictionary = desires_by_sid[a.id] if desires_by_sid.has(a.id) else _monthly_desires(world, a)
		var db: Dictionary = desires_by_sid[b.id] if desires_by_sid.has(b.id) else _monthly_desires(world, b)
		var ta: Dictionary = targets_by_sid[a.id] if targets_by_sid.has(a.id) else _target_stocks(world, a, da)
		var tb: Dictionary = targets_by_sid[b.id] if targets_by_sid.has(b.id) else _target_stocks(world, b, db)
		var best_good: String = ""
		var best_diff: float = 0.0
		var seller: SettlementState = null
		var buyer: SettlementState = null
		for res_var: Variant in ta:
			var rid: String = str(res_var)
			if not tb.has(rid):
				continue
			var xa: float = float(ta.get(rid, 0.0))
			var xb: float = float(tb.get(rid, 0.0))
			if xa < 0.2 or xb < 0.2:
				continue
			var ra: float = float(a.inventory.get(rid, 0.0)) / xa
			var rb: float = float(b.inventory.get(rid, 0.0)) / xb
			var diff: float = absf(ra - rb)
			if diff > best_diff:
				best_diff = diff
				best_good = rid
				if ra > rb:
					seller = a
					buyer = b
				else:
					seller = b
					buyer = a
		if seller == null or buyer == null or best_good == "":
			continue
		var unit_price: float = float(world.prices.get(best_good, 1.0)) * 1.02
		if buyer.wealth <= 0.0:
			continue
		var freight_cap: float = minf(buyer.freight_capacity - buyer.freight_used, seller.freight_capacity - seller.freight_used)
		if freight_cap <= 0.02:
			continue
		var freight_cost: float = LogisticsSim.freight_cost_for(world, buyer, seller)
		var qty: float = minf(0.2, float(seller.inventory.get(best_good, 0.0)) * 0.05)
		qty = minf(qty, buyer.wealth / maxf(unit_price + freight_cost, 0.01))
		qty = minf(qty, freight_cap)
		if qty < TRADE_FLOW_THRESHOLD:
			continue
		var risk: float = LogisticsSim.route_disruption(world, buyer, seller)
		var months: int = int(LogisticsSim.FREIGHT["shipment_months"]) + (int(LogisticsSim.FREIGHT["disruption_delay"]) if risk > 0.6 else 0)
		var cost2: float = qty * unit_price
		LogisticsSim.dispatch_shipment(world, buyer, seller, best_good, qty, unit_price, 0.0, freight_cost, months)
		var key_lo2: int = mini(buyer.id, seller.id)
		var key_hi2: int = maxi(buyer.id, seller.id)
		var key2: int = key_lo2 * 100000 + key_hi2
		if not flow_agg.has(key2):
			flow_agg[key2] = {"a": key_lo2, "b": key_hi2, "volume": 0.0, "value": 0.0, "tariff": 0.0, "goods": {}}
		var agg2: Dictionary = flow_agg[key2]
		agg2["volume"] = float(agg2["volume"]) + qty
		agg2["value"] = float(agg2["value"]) + cost2
		agg2["goods"][best_good] = float(agg2["goods"].get(best_good, 0.0)) + qty
		civ_flow[cid] = true


static func _monthly_desires(world: WorldState, s: SettlementState) -> Dictionary:
	var d: Dictionary = {}
	var desire_r: RegionState = world.region(s.region_id)
	var need_factor: float = PlanetSim.food_need_factor(desire_r) if desire_r != null else 1.0
	var nutrition_need: float = s.population * FOOD_NEED_PER_PERSON * need_factor
	if GameData.resource_meta.size() != GameData.resources.size():
		GameData.ensure_meta()
	var rmeta: Dictionary = GameData.resource_meta
	for fid: String in FOOD_BASKET:
		var nutr: float = float((rmeta.get(fid, {}) as Dictionary).get("nutrition", 1.0))
		d[fid] = nutrition_need * float(FOOD_BASKET[fid]) / maxf(nutr, 0.1)
	d["clothing"] = s.population * CLOTHING_NEED_PER_PERSON
	d["pottery"] = s.population * POTTERY_NEED_PER_PERSON
	d["furniture"] = s.population * FURNITURE_NEED_PER_PERSON
	# Building input demand at full staffing (scaled inputs are cached per plan).
	var plan: Dictionary = world.settlement_plan(s)
	for entry: Array in (plan["recipes"] as Array):
		var scaled_inputs: Dictionary = entry[6]
		if scaled_inputs.is_empty():
			continue
		for in_id: String in scaled_inputs:
			d[in_id] = float(d.get(in_id, 0.0)) + float(scaled_inputs[in_id])
	# Strategic reserves for construction, tool wear and repairs.
	d["tools"] = maxf(float(d.get("tools", 0.0)), 4.0 + s.population * 0.0015)
	d["building_materials"] = maxf(float(d.get("building_materials", 0.0)), 1.5 + s.population * 0.0015)
	d["stone"] = float(d.get("stone", 0.0)) + 2.0
	d["timber"] = float(d.get("timber", 0.0)) + 2.0
	d["clay"] = float(d.get("clay", 0.0)) + 1.0
	d["lumber"] = maxf(float(d.get("lumber", 0.0)), 1.2 + s.population * 0.001)
	return d


static func _target_stocks(world: WorldState, s: SettlementState, desires: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var civ: CivilizationState = world.civ(s.civ_id)
	var reserve_bonus: float = civ.modifier("food_reserve") if civ != null else 0.0
	var infra_bonus: float = clampf(s.infrastructure / 200.0, 0.0, 0.4) * 0.25
	var food_months: float = 2.4 + reserve_bonus * 3.0 + infra_bonus
	var def_months: float = 1.75 + infra_bonus
	for rid: String in desires:
		var months: float = def_months
		if FOOD_BASKET.has(rid):
			months = food_months
		elif TARGET_MONTHS_SPECIAL.has(rid):
			months = float(TARGET_MONTHS_SPECIAL[rid]) + infra_bonus
		out[rid] = float(desires.get(rid, 0.0)) * months
	return out


static func _owned_connected(world: WorldState, civ_id: int, from_rid: int, to_rid: int, max_depth: int = 28) -> bool:
	if from_rid == to_rid:
		return true
	var seen: Dictionary = {from_rid: true}
	var frontier: Array[int] = [from_rid]
	for _d: int in range(max_depth):
		if frontier.is_empty():
			break
		var nxt: Array[int] = []
		for rid: int in frontier:
			for nid: int in world.land_neighbors(rid):
				if nid == to_rid:
					return true
				if seen.has(nid):
					continue
				var n: RegionState = world.region(nid)
				if n != null and n.owner == civ_id:
					seen[nid] = true
					nxt.append(nid)
		frontier = nxt
	return false


static func _trade_signature(world: WorldState, include_infra: bool = true) -> String:
	# Only the integer reach thresholds that trade comparisons actually test
	# are part of the key. Raw trade_capacity modifiers drift every month, but
	# a change that does not move a floored reach cannot change any partner.
	var parts: PackedStringArray = []
	var tc_floor: Dictionary = {}
	var sea_floor: Dictionary = {}
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		tc_floor[c.id] = int(floor(12.0 + float(c.modifier("trade_capacity")) * 8.0))
		sea_floor[c.id] = int(floor(Effects.sea_trade_range(c)))
	for s: SettlementState in world.settlements:
		var cs: CivilizationState = world.civ(s.civ_id)
		var same_floor: int = 0
		var cross_floor: int = 0
		if cs != null:
			var tc: float = float(cs.modifier("trade_capacity"))
			same_floor = int(floor(13.0 + tc * 8.0 + s.infrastructure * 0.035))
			cross_floor = int(tc_floor.get(cs.id, 0))
		if include_infra:
			parts.append("%d/%d/%d/%d/%d/%d" % [s.id, s.civ_id, s.region_id, same_floor, cross_floor, int(round(s.infrastructure * 10.0))])
		else:
			parts.append("%d/%d/%d/%d/%d" % [s.id, s.civ_id, s.region_id, same_floor, cross_floor])
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		var emb: Array = c.embargoes.duplicate()
		emb.sort()
		var tp: Array[String] = []
		for k: String in c.treaties:
			var td: Dictionary = c.treaties[k]
			for kind: String in ["trade", "non_aggression", "alliance"]:
				if bool(td.get(kind, false)):
					tp.append("%s:%s" % [k, kind])
		tp.sort()
		parts.append("c%d r%d s%d e%s t%s" % [c.id, int(tc_floor.get(c.id, 0)), int(sea_floor.get(c.id, 0)), str(emb), ",".join(tp)])
	for w: WarState in world.wars:
		if w.active:
			parts.append("w%d-%d" % [w.attacker, w.defender])
	return "|".join(parts)


static func _can_trade(world: WorldState, a: SettlementState, b: SettlementState) -> bool:
	if a.id == b.id:
		return false
	var ca: CivilizationState = world.civ(a.civ_id)
	var cb: CivilizationState = world.civ(b.civ_id)
	if ca == null or cb == null or not ca.alive or not cb.alive:
		return false
	if world.at_war(a.civ_id, b.civ_id):
		return false
	if ca.embargoes.has(b.civ_id) or cb.embargoes.has(a.civ_id):
		return false
	var distance: float = world.hex_distance(a.region_id, b.region_id)
	if a.civ_id == b.civ_id:
		var reach: float = 13.0 + float(ca.modifier("trade_capacity")) * 8.0 + a.infrastructure * 0.035
		if _owned_connected(world, a.civ_id, a.region_id, b.region_id):
			return true
		var ld: int = world.land_distance(a.region_id, b.region_id, int(reach) + 4)
		if ld >= 0 and float(ld) <= reach:
			return true
		if world.is_coastal(a.region_id) and world.is_coastal(b.region_id):
			var sea_range: float = Effects.sea_trade_range(ca)
			if sea_range > 0.0 and distance <= sea_range:
				return true
		return false
	# Inter-civilization trade needs a trade agreement and a physical link.
	if not ca.treaty_with(cb.id, "trade") or not cb.treaty_with(ca.id, "trade"):
		return false
	var reach_a: float = 12.0 + float(ca.modifier("trade_capacity")) * 8.0
	var reach_b: float = 12.0 + float(cb.modifier("trade_capacity")) * 8.0
	var land_reach: float = maxf(reach_a, reach_b)
	if world.border_contact(a.civ_id, b.civ_id):
		land_reach += 3.0
	var ld2: int = world.land_distance(a.region_id, b.region_id, int(land_reach) + 4)
	if ld2 >= 0 and float(ld2) <= land_reach:
		return true
	if world.is_coastal(a.region_id) and world.is_coastal(b.region_id):
		var range_a: float = Effects.sea_trade_range(ca)
		var range_b: float = Effects.sea_trade_range(cb)
		var common_range: float = minf(range_a, range_b)
		if common_range > 0.0 and distance <= common_range:
			return true
	return false


static func _update_routes(world: WorldState, flow_agg: Dictionary) -> void:
	# Index existing routes by endpoint pair once per month instead of scanning
	# the whole (and potentially very large) route list for every trade flow.
	var by_pair: Dictionary = {}
	for rt: TradeRouteState in world.trade_routes:
		rt.active = false
		var rt_key: int = rt.a_settlement * 100000 + rt.b_settlement
		if not by_pair.has(rt_key):
			by_pair[rt_key] = rt
	for key: int in flow_agg:
		var agg: Dictionary = flow_agg[key]
		if float(agg["volume"]) < TRADE_FLOW_THRESHOLD:
			continue
		var a_sid: int = int(agg["a"])
		var b_sid: int = int(agg["b"])
		var pair_key: int = a_sid * 100000 + b_sid
		var existing: TradeRouteState = by_pair.get(pair_key)
		var sa: SettlementState = world.settlement(a_sid)
		var sb: SettlementState = world.settlement(b_sid)
		if sa == null or sb == null:
			continue
		if existing == null:
			existing = TradeRouteState.new()
			existing.id = world.next_route_id
			world.next_route_id += 1
			existing.a_settlement = a_sid
			existing.b_settlement = b_sid
			existing.created_year = world.year
			world.trade_routes.append(existing)
			by_pair[pair_key] = existing
		existing.a_civ = sa.civ_id
		existing.b_civ = sb.civ_id
		existing.volume = float(agg["volume"])
		existing.value = float(agg["value"])
		existing.goods = (agg["goods"] as Dictionary).duplicate()
		existing.active = true
		existing.last_year = world.year
		existing.distance = LogisticsSim.route_distance(world, sa, sb)
		existing.capacity = LogisticsSim.route_capacity_for(world, sa, sb)
		existing.freight_cost = LogisticsSim.freight_cost_for(world, sa, sb)
		existing.risk = LogisticsSim.route_disruption(world, sa, sb)
		existing.disrupted_months = 1 if existing.risk > 0.3 else 0
		existing.tariff_rate = 0.0
		if sa.civ_id != sb.civ_id:
			var pca: CivilizationState = world.civ(sa.civ_id)
			var pcb: CivilizationState = world.civ(sb.civ_id)
			var pact: Dictionary = LogisticsSim.pact_for(world, pca, pcb)
			existing.tariff_rate = float(pact.get("tariff", 0.0)) if not pact.is_empty() else 0.0
		existing.tariff_paid = float(agg.get("tariff", 0.0))
	# Prune stale, inactive routes from several years ago only when some exist.
	var any_stale: bool = false
	for rt: TradeRouteState in world.trade_routes:
		if not rt.active and world.year - rt.last_year > 2:
			any_stale = true
			break
	if any_stale:
		var kept: Array[TradeRouteState] = []
		for rt: TradeRouteState in world.trade_routes:
			if rt.active or world.year - rt.last_year <= 2:
				kept.append(rt)
		world.trade_routes = kept


static func _mark_routes_inactive(world: WorldState) -> void:
	for rt: TradeRouteState in world.trade_routes:
		rt.active = false


# ---------------------------- CONSUMPTION ---------------------------------


static func _consume_settlement(world: WorldState, s: SettlementState) -> void:
	var food_ids: Array[String] = GameData.food_ids()
	var inv: Dictionary = s.inventory
	var n_food: int = food_ids.size()
	var nutrs: PackedFloat64Array = GameData.food_nutrition()
	var food_r: RegionState = world.region(s.region_id)
	var need_factor: float = PlanetSim.food_need_factor(food_r) if food_r != null else 1.0
	var need_nutrition: float = s.population * FOOD_NEED_PER_PERSON * need_factor
	s.food_nutrition_need = need_nutrition
	var available_nutrition: float = 0.0
	for i: int in range(n_food):
		available_nutrition += float(inv.get(food_ids[i], 0.0)) * nutrs[i]
	var ratio: float = clampf(need_nutrition / maxf(available_nutrition, 0.001), 0.0, 1.0)
	var provided: float = 0.0
	var remaining_nutrition: float = 0.0
	for i: int in range(n_food):
		var fid: String = food_ids[i]
		var have: float = float(inv.get(fid, 0.0))
		var nutr: float = nutrs[i]
		if have <= 0.0:
			remaining_nutrition += have * nutr
			continue
		var eat: float = have * ratio
		var after: float = maxf(0.0, have - eat)
		inv[fid] = after
		provided += eat * nutr
		remaining_nutrition += after * nutr
		s.last_consumption[fid] = float(s.last_consumption.get(fid, 0.0)) + eat
		world.market_demand[fid] = float(world.market_demand.get(fid, 0.0)) + eat
	# Wild forage (fish, game, birds) softens the worst shortage but never replaces farms in good times.
	if provided < need_nutrition and food_r != null:
		var relief: float = minf(need_nutrition - provided, PlanetSim.forage_nutrition(world, s, food_r))
		if relief > 0.0:
			provided += relief
			world.planet["forage_relief"] = float(world.planet.get("forage_relief", 0.0)) + relief
	s.food_nutrition_provided = provided
	s.last_food_ratio = clampf(provided / maxf(need_nutrition, 0.001), 0.0, 1.0)
	if provided < need_nutrition:
		var missing_grain_units: float = (need_nutrition - provided) / 1.0
		world.market_demand["grain"] = float(world.market_demand.get("grain", 0.0)) + missing_grain_units
	# Clothing
	var cloth_need: float = s.population * CLOTHING_NEED_PER_PERSON
	var cloth_have: float = float(s.inventory.get("clothing", 0.0))
	var cloth_use: float = minf(cloth_have, cloth_need)
	s.inventory["clothing"] = maxf(0.0, cloth_have - cloth_use)
	s.last_clothing_ratio = clampf(cloth_use / maxf(cloth_need, 0.001), 0.0, 1.0)
	s.last_consumption["clothing"] = float(s.last_consumption.get("clothing", 0.0)) + cloth_use
	world.market_demand["clothing"] = float(world.market_demand.get("clothing", 0.0)) + cloth_use + maxf(0.0, cloth_need - cloth_use)
	# Pottery and furniture: small comforts with real supply chains.
	var comfort_score: float = 0.0
	var pot_need: float = s.population * POTTERY_NEED_PER_PERSON
	var pot_have: float = float(s.inventory.get("pottery", 0.0))
	var pot_use: float = minf(pot_have, pot_need)
	s.inventory["pottery"] = maxf(0.0, pot_have - pot_use)
	comfort_score += clampf(pot_use / maxf(pot_need, 0.001), 0.0, 1.0)
	s.last_consumption["pottery"] = float(s.last_consumption.get("pottery", 0.0)) + pot_use
	world.market_demand["pottery"] = float(world.market_demand.get("pottery", 0.0)) + pot_use + maxf(0.0, pot_need - pot_use)
	var fur_need: float = s.population * FURNITURE_NEED_PER_PERSON
	var fur_have: float = float(s.inventory.get("furniture", 0.0))
	var fur_use: float = minf(fur_have, fur_need)
	s.inventory["furniture"] = maxf(0.0, fur_have - fur_use)
	comfort_score += clampf(fur_use / maxf(fur_need, 0.001), 0.0, 1.0)
	s.last_consumption["furniture"] = float(s.last_consumption.get("furniture", 0.0)) + fur_use
	world.market_demand["furniture"] = float(world.market_demand.get("furniture", 0.0)) + fur_use + maxf(0.0, fur_need - fur_use)
	s.needs["comfort"] = comfort_score / 2.0
	# Update food months and price for food index.
	s.food_months = remaining_nutrition / maxf(s.population * FOOD_NEED_PER_PERSON, 0.001)


static func update_market_prices(world: WorldState) -> void:
	_update_prices(world)
	LogisticsSim.update_local_prices(world)


static func _update_prices(world: WorldState) -> void:
	# Global stock coverage helps prices respond to inventories, not only flows.
	if GameData.resource_meta.size() != GameData.resources.size():
		GameData.ensure_meta()
	var rids: Array[String] = GameData.resource_ids
	var rmeta: Dictionary = GameData.resource_meta
	var stock: Dictionary = {}
	for rid: String in rids:
		stock[rid] = 0.0
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var inv: Dictionary = s.inventory
		for rid: String in rids:
			stock[rid] = float(stock[rid]) + maxf(0.0, float(inv.get(rid, 0.0)))
	for rid: String in rids:
		var base: float = float((rmeta[rid] as Dictionary)["base_price"])
		var supply: float = float(world.market_supply.get(rid, 0.0))
		var demand: float = float(world.market_demand.get(rid, 0.0))
		var target: float = price_target_for(base, supply, demand, float(stock[rid]))
		world.prices[rid] = price_after_update_for(float(world.prices.get(rid, base)), target, base)


# ------------------------------ ACCOUNTS ----------------------------------


static func _settle_accounts(world: WorldState, civ: CivilizationState, s: SettlementState) -> void:
	var maintenance: float = float(world.settlement_plan(s).get("upkeep", 0.0))
	s.services["maintenance"] = maintenance
	var commerce: float = clampf(float(s.services.get("commerce", 1.0)), 0.5, 2.4)
	var gross: float = s.production_value * (0.58 + 0.1 * commerce)
	var net: float = maxf(0.0, gross - maintenance)
	var law_upkeep: float = Effects.law_upkeep_pct(civ)
	var effective_rate: float = effective_tax_rate_for(civ.tax_rate, float(civ.modifiers.get("tax_efficiency", 0.0)), float(s.services.get("admin_efficiency", 1.0)))
	var taxes: float = net * effective_rate * (1.0 - law_upkeep)
	var kept: float = net - net * effective_rate
	s.income = net
	s.taxes = taxes
	s.wealth += kept
	civ.treasury += taxes
	civ.last_tax_income += taxes
	s.production_cost = s.input_cost + s.wage_bill + maintenance + s.freight_cost
	s.profit = s.production_value - s.production_cost
	_update_class_wealth(s, kept)
	# Poor relief, inequality and food security.
	if s.last_food_ratio < 0.99:
		s.unrest = clampf(s.unrest + (0.99 - s.last_food_ratio) * 0.12, 0.0, 1.0)
	if s.gini > 0.42:
		s.unrest = clampf(s.unrest + (s.gini - 0.42) * 0.05, 0.0, 1.0)
	if s.unemployment > 0.14:
		s.unrest = clampf(s.unrest + (s.unemployment - 0.14) * 0.04, 0.0, 1.0)
	civ.avg_satisfaction += s.satisfaction
	civ.food_security += clampf(s.last_food_ratio, 0.0, 1.0)
	s.last_production["_value"] = s.production_value


static func _settle_government_costs(world: WorldState, civ: CivilizationState, settlement_count: int) -> void:
	var total_pop: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			total_pop += s.population
	# Courts, officials, and public works absorb most tax revenue as realms grow.
	# Levying a share of actual revenue keeps budgets balanced across eras instead
	# of letting early treasuries starve while late treasuries balloon.
	var costs: Dictionary = government_costs_for(settlement_count, total_pop, civ.last_tax_income, civ.military)
	var total_cost: float = float(costs["total"])
	civ.last_expenses = total_cost
	civ.treasury -= total_cost
	if civ.treasury < 0.0:
		var shortfall: float = -civ.treasury
		civ.treasury = 0.0
		civ.military = maxf(0.0, civ.military * float(STATE_COSTS["empty_military_multiplier"]))
		civ.stability = clampf(civ.stability - clampf(shortfall * float(STATE_COSTS["shortfall_stability_per_gold"]), 0.0, float(STATE_COSTS["shortfall_stability_cap"])), 0.0, 1.0)
	# Armies need real tools and iron from the realm's workshops.
	if civ.military > 0.5:
		var need_tools: float = civ.military * 0.012
		var need_iron: float = civ.military * 0.008
		var got_tools: float = 0.0
		var got_iron: float = 0.0
		for sid2: int in civ.settlement_ids:
			var ms: SettlementState = world.settlement(sid2)
			if ms == null or ms.civ_id != civ.id:
				continue
			var take_t: float = minf(maxf(0.0, float(ms.inventory.get("tools", 0.0)) - 1.0), need_tools - got_tools)
			var take_i: float = minf(float(ms.inventory.get("iron", 0.0)), need_iron - got_iron)
			if take_t > 0.0:
				ms.inventory["tools"] = maxf(0.0, float(ms.inventory.get("tools", 0.0)) - take_t)
				got_tools += take_t
				world.market_demand["tools"] = float(world.market_demand.get("tools", 0.0)) + take_t
			if take_i > 0.0:
				ms.inventory["iron"] = maxf(0.0, float(ms.inventory.get("iron", 0.0)) - take_i)
				got_iron += take_i
				world.market_demand["iron"] = float(world.market_demand.get("iron", 0.0)) + take_i
			if got_tools >= need_tools and got_iron >= need_iron:
				break
		var supply_ratio: float = (clampf(got_tools / maxf(need_tools, 0.001), 0.0, 1.0) + clampf(got_iron / maxf(need_iron, 0.001), 0.0, 1.0)) * 0.5
		civ.military_supply = clampf(lerpf(civ.military_supply, supply_ratio, 0.35), 0.0, 1.2)
		if supply_ratio < 0.75:
			civ.military = maxf(0.0, civ.military * (0.985 + 0.015 * supply_ratio))
	else:
		civ.military_supply = clampf(lerpf(civ.military_supply, 1.0, 0.2), 0.0, 1.2)


static func _disruption_multiplier(s: SettlementState, sector: String) -> float:
	var mult: float = 1.0
	var keys: Array[String] = [sector]
	if sector == "farm":
		keys.append("farm")
	elif sector == "extract":
		keys.append("extract")
	elif sector == "industry":
		keys.append("industry")
	elif sector == "trade":
		keys.append("trade")
	if s.disruptions.has("labor"):
		var ld: Dictionary = s.disruptions["labor"] if typeof(s.disruptions["labor"]) == TYPE_DICTIONARY else {}
		mult *= 1.0 - clampf(float(ld.get("severity", 0.0)) * 0.25, 0.0, 0.35)
	for k: String in keys:
		if s.disruptions.has(k):
			var dd: Dictionary = s.disruptions[k] if typeof(s.disruptions[k]) == TYPE_DICTIONARY else {}
			mult *= 1.0 - clampf(float(dd.get("severity", 0.0)) * 0.35, 0.0, 0.45)
	return clampf(mult, 0.35, 1.0)


static func _set_disruption(world: WorldState, s: SettlementState, key: String, label: String, severity: float, months: int, cause: String) -> void:
	if severity <= 0.05 or months <= 0:
		return
	var existing: Dictionary = s.disruptions.get(key, {}) if typeof(s.disruptions.get(key)) == TYPE_DICTIONARY else {}
	var was_active: bool = int(existing.get("months", 0)) > 0
	var new_sev: float = maxf(float(existing.get("severity", 0.0)), clampf(severity, 0.0, 1.0))
	s.disruptions[key] = {"label": label, "severity": snappedf(new_sev, 0.01), "months": maxi(int(existing.get("months", 0)), months), "cause": cause}
	if not was_active and world.year - s.last_disruption_event_year >= 2 and s.population >= 80.0:
		s.last_disruption_event_year = world.year
		world.record_event("economy", "%s: %s" % [s.name, label], "%s in %s. %s" % [label, s.name, cause], 1, {
			"civ_ids": [s.civ_id], "settlement_id": s.id, "region_id": s.region_id,
			"causes": [cause], "immediate": "Output and trade in the district are reduced while the disruption lasts.",
			"location": s.name, "icon": "hammer",
		})


static func _update_disruptions(world: WorldState) -> void:
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		for key_var: Variant in s.disruptions.keys():
			var key: String = str(key_var)
			var dd: Variant = s.disruptions[key]
			if typeof(dd) != TYPE_DICTIONARY:
				s.disruptions.erase(key)
				continue
			var d: Dictionary = dd
			d["months"] = int(d.get("months", 0)) - 1
			if int(d["months"]) <= 0:
				s.disruptions.erase(key)
		var r: RegionState = world.region(s.region_id)
		if r != null:
			if r.anomaly == "drought" and r.anomaly_severity > 0.25:
				_set_disruption(world, s, "farm", "Drought withered fields", r.anomaly_severity * 0.7, 2, "A drought reduced the harvest.")
			elif r.anomaly == "flood" and r.anomaly_severity > 0.2:
				_set_disruption(world, s, "farm", "Flooded fields and roads", r.anomaly_severity * 0.7, 2, "Flood water covered fields and broke roads.")
				_set_disruption(world, s, "trade", "Flooded roads", r.anomaly_severity * 0.5, 2, "Flood water slowed carts and boats.")
			elif r.anomaly == "storm" and r.anomaly_severity > 0.2:
				_set_disruption(world, s, "trade", "Storm closed roads", r.anomaly_severity * 0.6, 2, "A storm damaged roads and harbor works.")
				_set_disruption(world, s, "industry", "Storm damaged workshops", r.anomaly_severity * 0.4, 1, "Wind and rain damaged roofs and kilns.")
			if r.snow > 0.75:
				_set_disruption(world, s, "trade", "Snowbound roads", clampf((r.snow - 0.70) * 0.55, 0.05, 0.22), 1, "Deep snow slowed carts and closed hill tracks.")
			elif r.weather_intensity > 0.72 and r.weather in ["heat", "windy"]:
				_set_disruption(world, s, "trade", "Severe weather slowed travel", 0.14, 1, "Severe heat or wind slowed transport.")
		if s.epidemic_months > 0:
			_set_disruption(world, s, "labor", "Epidemic thinned the workforce", s.epidemic_severity * 0.6, 1, "Fever kept workers at home.")
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ != null and ConflictSim.civ_at_war(world, civ.id):
			_set_disruption(world, s, "trade", "War closed trade roads", 0.5, 1, "War made merchants avoid the roads.")
		var ore_short: float = float(s.input_shortages.get("iron_ore", 0.0)) + float(s.input_shortages.get("coal", 0.0)) + float(s.input_shortages.get("copper_ore", 0.0))
		if ore_short >= 4.0:
			_set_disruption(world, s, "industry", "Smelters short of ore and coal", 0.18, 1, "Input shortages idled furnaces and forges.")
		if float(s.input_shortages.get("tools", 0.0)) >= 4.0:
			_set_disruption(world, s, "extract", "Mines and workshops short of tools", 0.15, 1, "Worn tools slowed extraction and craft work.")


static func _specialization_label(good: String) -> String:
	match good:
		"grain", "flour", "bread":
			return "Grain & Bread"
		"vegetables", "fruit":
			return "Orchards & Gardens"
		"livestock":
			return "Pastoral Herding"
		"timber", "lumber":
			return "Timber & Lumber"
		"stone", "clay", "building_materials":
			return "Stone & Masonry"
		"iron_ore", "iron", "coal", "tools":
			return "Iron & Tools"
		"copper_ore", "copper":
			return "Copper & Bronze"
		"clothing":
			return "Textiles"
		"pottery":
			return "Pottery"
		"furniture":
			return "Woodcraft"
		_:
			return "Mixed"


static func _update_specialization(world: WorldState) -> void:
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var values: Array = []
		var total: float = 0.0
		for rid_var: Variant in s.last_production:
			var rid: String = str(rid_var)
			if rid == "_value":
				continue
			var qty: float = float(s.last_production[rid_var])
			if qty <= 0.0:
				continue
			var val: float = qty * float(s.local_prices.get(rid, world.prices.get(rid, 1.0)))
			values.append([rid, val])
			total += val
		if values.is_empty() or total <= 0.001:
			s.specialization = "Mixed"
			s.specialization_goods.clear()
			s.specialization_score = 0.0
			continue
		values.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
		var top_good: String = str(values[0][0])
		var top_share: float = float(values[0][1]) / total
		s.specialization_goods.clear()
		for i: int in range(mini(3, values.size())):
			s.specialization_goods.append(str(values[i][0]))
		s.specialization_score = snappedf(top_share, 0.01)
		s.specialization = _specialization_label(top_good) if top_share >= 0.2 else "Mixed"


static func _update_class_wealth(s: SettlementState, kept: float) -> void:
	if s.class_wealth.is_empty():
		var mult: Dictionary = {"farmers": 1.0, "laborers": 0.75, "artisans": 1.05, "merchants": 1.5, "scholars": 0.9, "officials": 1.1, "landowners": 1.7}
		var total_w: float = 0.0
		for cid: String in GameData.CLASS_IDS:
			var share: float = float(s.classes.get(cid, 0.0))
			var w: float = share * float(mult.get(cid, 1.0))
			s.class_wealth[cid] = w
			total_w += w
		if total_w > 0.0:
			for cid2: String in GameData.CLASS_IDS:
				s.class_wealth[cid2] = float(s.class_wealth[cid2]) / total_w * maxf(s.wealth, 0.0)
	var weights: Dictionary = {"farmers": 0.22, "laborers": 0.25, "artisans": 0.18, "merchants": 0.15, "scholars": 0.06, "officials": 0.08, "landowners": 0.06}
	var wsum: float = 0.0
	for cid3: String in GameData.CLASS_IDS:
		wsum += float(weights.get(cid3, 0.0))
	if wsum > 0.0 and kept > 0.0:
		for cid4: String in GameData.CLASS_IDS:
			s.class_wealth[cid4] = float(s.class_wealth.get(cid4, 0.0)) + kept * float(weights.get(cid4, 0.0)) / wsum
	var sum_w: float = 0.0
	for cid5: String in GameData.CLASS_IDS:
		sum_w += maxf(0.0, float(s.class_wealth.get(cid5, 0.0)))
	if sum_w > 0.0:
		for cid6: String in GameData.CLASS_IDS:
			s.class_wealth[cid6] = maxf(0.0, float(s.class_wealth[cid6])) / sum_w * maxf(s.wealth, 0.0)
	var pop: float = maxf(s.population, 1.0)
	var mean_w: float = maxf(s.wealth, 0.0) / pop
	if mean_w <= 0.001:
		s.gini = 0.0
		s.poverty_rate = 0.0
		return
	var per_cap: Array = []
	var shares: Array = []
	for cid7: String in GameData.CLASS_IDS:
		var share7: float = maxf(0.0, float(s.classes.get(cid7, 0.0)))
		if share7 <= 0.0001:
			continue
		var pc: float = maxf(0.0, float(s.class_wealth.get(cid7, 0.0))) / maxf(pop * share7, 0.001)
		per_cap.append(pc)
		shares.append(share7)
	var gini_num: float = 0.0
	var poverty: float = 0.0
	for i: int in range(per_cap.size()):
		if float(per_cap[i]) < mean_w * 0.45:
			poverty += float(shares[i])
		for j: int in range(per_cap.size()):
			gini_num += float(shares[i]) * float(shares[j]) * absf(float(per_cap[i]) - float(per_cap[j]))
	s.gini = clampf(gini_num / maxf(2.0 * mean_w, 0.001), 0.0, 1.0)
	s.poverty_rate = clampf(poverty, 0.0, 1.0)


static func _update_civ_economy(world: WorldState) -> void:
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		var pop_sum: float = 0.0
		var out_sum: float = 0.0
		var gini_sum: float = 0.0
		var pov_sum: float = 0.0
		for sid: int in c.settlement_ids:
			var s: SettlementState = world.settlement(sid)
			if s == null or s.civ_id != c.id:
				continue
			pop_sum += s.population
			out_sum += s.production_value
			gini_sum += s.gini * s.population
			pov_sum += s.poverty_rate * s.population
		c.economic_output = out_sum
		c.gini = gini_sum / maxf(pop_sum, 1.0)
		c.poverty_rate = pov_sum / maxf(pop_sum, 1.0)


static func price_index(world: WorldState) -> float:
	var total: float = 0.0
	var base_total: float = 0.0
	for rid: String in ["grain", "vegetables", "livestock", "timber", "stone", "tools", "clothing"]:
		total += float(world.prices.get(rid, 1.0))
		base_total += float(GameData.resources[rid].get("base_price", 1.0))
	return total / maxf(base_total, 0.001)
