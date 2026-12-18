class_name EconomySim
extends RefCounted
## Monthly economy: production chains, trade, consumption, prices, income and taxes.
## Goods are real stocks; shortages and gluts move prices; trade moves real goods.

const FOOD_NEED_PER_PERSON: float = 0.055
const CLOTHING_NEED_PER_PERSON: float = 0.0035
const POTTERY_NEED_PER_PERSON: float = 0.0016
const FURNITURE_NEED_PER_PERSON: float = 0.00045
const FOOD_BASKET: Dictionary = {"grain": 0.4, "vegetables": 0.2, "fruit": 0.08, "livestock": 0.17, "bread": 0.15}
const TRADE_GOODS: Array[String] = ["grain", "vegetables", "fruit", "livestock", "bread", "timber", "stone", "clay", "iron_ore", "copper_ore", "coal", "lumber", "flour", "iron", "copper", "tools", "clothing", "furniture", "building_materials", "pottery"]
# Working-stock floors for processed goods that construction and upgrades draw on.
const WORKSHOP_STOCK_FLOOR: Dictionary = {
	"tools": 160.0, "building_materials": 160.0, "lumber": 120.0, "iron": 90.0, "copper": 90.0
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
	for c: CivilizationState in world.civs:
		if c.alive:
			Effects.refresh(c)
	for rid: String in GameData.resources:
		world.market_supply[rid] = 0.0
		world.market_demand[rid] = 0.0
	# 1. Production, spoilage, and maintenance. Household and workshop desires
	# are computed once per settlement and reused for production caps and trade.
	var desires_by_sid: Dictionary = {}
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		DevelopmentSim.calculate_services(world, s)
		var desires: Dictionary = _monthly_desires(world, s)
		desires_by_sid[s.id] = desires
		_produce_settlement(world, civ, s, r, desires)
	# 2. Trade flows.
	_run_trade(world, desires_by_sid)
	# 3. Household consumption, unmet needs, and market demand records.
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		_consume_settlement(world, s)
	# 4. Prices respond to supply, demand, and stock coverage.
	_update_prices(world)
	# 5. Income, taxes, government upkeep, and prosperity.
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		c.last_tax_income = 0.0
		c.last_expenses = 0.0
		c.food_security = 1.0
		c.avg_satisfaction = 0.0
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		_settle_accounts(world, civ, s)
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		var settlements: Array[SettlementState] = world.civ_settlements(c.id)
		var count: int = maxi(1, settlements.size())
		c.avg_satisfaction /= float(count)
		c.food_security /= float(count)
		_settle_government_costs(world, c, settlements.size())
		DevelopmentSim.update_civ_admin(world, c)


static func _produce_settlement(world: WorldState, civ: CivilizationState, s: SettlementState, r: RegionState, desires: Dictionary = {}) -> void:
	s.last_production.clear()
	s.last_consumption.clear()
	s.production_value = 0.0
	s.export_value = 0.0
	s.import_value = 0.0
	s.trade_volume = 0.0
	var mods: Dictionary = civ.modifiers
	var staff_ratio: float = 1.0
	if s.jobs_total > 0.0:
		staff_ratio = clampf(s.workforce / s.jobs_total, 0.2, 1.0)
	# Weather multiplier for agriculture.
	var weather: float = 1.0
	if r.anomaly == "drought":
		var resist: float = clampf(float(mods.get("drought_resistance", 0.0)), 0.0, 0.75)
		weather = 1.0 - 0.58 * r.anomaly_severity * (1.0 - resist)
	elif r.anomaly == "flood":
		weather = 1.0 - 0.26 * r.anomaly_severity
	elif r.anomaly == "storm":
		weather = 1.0 - 0.16 * r.anomaly_severity
	var maintenance: float = 0.0
	for bid: String in s.buildings:
		var lvl: int = int(s.buildings[bid])
		if lvl <= 0:
			continue
		var bdef: Dictionary = GameData.buildings.get(bid, {})
		maintenance += float(bdef.get("upkeep", 0.0)) * (1.0 + 0.35 * float(maxi(0, lvl - 1)))
		var recipe: Dictionary = bdef.get("recipe", {})
		if recipe.is_empty():
			continue
		# Workshops with inputs and non-food extractors produce only to a working
		# stock cap. Without this, a mill with no bakery would grind all the grain
		# into flour, and lumber camps would flood the market with timber.
		var cap_out: String = str(recipe.get("output", ""))
		if cap_out != "":
			if not (recipe.get("inputs", {}) as Dictionary).is_empty():
				var stock_cap: float = 12.0 + float(desires.get(cap_out, 0.0)) * 3.0
				stock_cap = maxf(stock_cap, WORKSHOP_STOCK_FLOOR.get(cap_out, 20.0))
				if float(s.inventory.get(cap_out, 0.0)) >= stock_cap:
					continue
			elif RAW_STOCK_FLOOR.has(cap_out):
				var raw_cap: float = 8.0 + float(desires.get(cap_out, 0.0)) * 3.0
				raw_cap = maxf(raw_cap, float(RAW_STOCK_FLOOR[cap_out]))
				if float(s.inventory.get(cap_out, 0.0)) >= raw_cap:
					continue
			elif GameData.is_food(cap_out):
				# Farmers and herders stop planting or slaughtering once granaries
				# hold several months of food; gluts no longer bury prices or stores.
				var food_cap: float = 10.0 + float(desires.get(cap_out, 0.0)) * 4.0
				if float(s.inventory.get(cap_out, 0.0)) >= food_cap:
					continue
		var result: Dictionary = _run_recipe(world, civ, s, r, bid, lvl, staff_ratio, weather, recipe)
		var out_id: String = str(result.get("output", ""))
		var out_qty: float = float(result.get("quantity", 0.0))
		if out_id != "" and out_qty > 0.0:
			s.inventory[out_id] = float(s.inventory.get(out_id, 0.0)) + out_qty
			s.last_production[out_id] = float(s.last_production.get(out_id, 0.0)) + out_qty
			world.market_supply[out_id] = float(world.market_supply.get(out_id, 0.0)) + out_qty
			s.production_value += out_qty * float(world.prices.get(out_id, 1.0))
			# Environmental consequences of extraction and industry.
			var lu: Dictionary = LAND_USE
			if bid == "lumber_camp":
				var cut: float = out_qty * float(lu["lumber_forest_cost"]) * (1.0 - clampf(float(mods.get("forest_recovery", 0.0)) * float(lu["forest_recovery_scale"]), 0.0, float(lu["forest_recovery_cap"])))
				r.forest = clampf(r.forest - cut, float(lu["forest_floor"]), 1.0)
			elif bid in ["cropland", "market_garden", "orchard"]:
				var soil_cost: float = out_qty * float(lu["crop_soil_cost"]) * (1.0 - clampf(float(mods.get("soil_recovery", 0.0)) * float(lu["soil_recovery_scale"]), 0.0, float(lu["soil_recovery_cap"])))
				r.soil_health = clampf(r.soil_health - soil_cost, float(lu["soil_floor"]), float(lu["soil_ceiling"]))
			elif bid in ["quarry", "clay_pit", "iron_mine", "copper_mine", "coal_mine"]:
				var dep_key: String = str(recipe.get("need", "")).replace("deposit:", "")
				if r.deposits.has(dep_key):
					r.deposits[dep_key] = maxf(float(lu["deposit_floor"]), float(r.deposits[dep_key]) - out_qty * float(lu["mine_deposit_cost"]))
				r.pollution = clampf(r.pollution + out_qty * float(lu["mine_pollution"]), 0.0, 1.0)
			elif bid in ["iron_smelter", "copper_smelter", "forge", "smithy", "kiln"]:
				r.pollution = clampf(r.pollution + out_qty * float(lu["industry_pollution"]), 0.0, 1.0)
			elif bid == "mason":
				r.pollution = clampf(r.pollution + out_qty * float(lu["mine_pollution"]), 0.0, 1.0)
	# Spoilage and storage overflow.
	_apply_spoilage(world, civ, s)
	s.production_value *= (0.9 + 0.12 * clampf(float(s.services.get("commerce", 1.0)), 0.5, 2.0))
	s.avg_wage = (s.production_value * 0.5) / maxf(s.workforce, 1.0)
	# Store maintenance cost on the settlement via a hidden key in services for accounts.
	s.services["maintenance"] = maintenance


static func _run_recipe(world: WorldState, civ: CivilizationState, s: SettlementState, r: RegionState, bid: String, lvl: int, staff_ratio: float, weather: float, recipe: Dictionary = {}) -> Dictionary:
	if recipe.is_empty():
		recipe = GameData.buildings.get(bid, {}).get("recipe", {})
	var mods: Dictionary = civ.modifiers
	var output_id: String = str(recipe.get("output", ""))
	var base_amount: float = float(recipe.get("amount", 0.0))
	var level_factor: float = DevelopmentSim.production_scale(lvl) * staff_ratio
	var env: float = 1.0
	var tech: float = 1.0
	var need: String = str(recipe.get("need", ""))
	match bid:
		"cropland":
			env = clampf(0.24 + 0.92 * r.effective_fertility(), 0.22, 1.45) * weather * EnvironmentSim.season_growth_factor(world, r)
			tech = 1.0 + float(mods.get("farm_output", 0.0))
			if r.anomaly == "drought":
				tech *= 1.0 + clampf(float(mods.get("drought_resistance", 0.0)), 0.0, 0.75) * 0.18
		"market_garden":
			env = clampf(0.3 + 0.78 * r.effective_fertility(), 0.25, 1.35) * weather * EnvironmentSim.season_growth_factor(world, r) * clampf(0.72 + 0.32 * float(s.services.get("water", 0.6)), 0.5, 1.12)
			tech = 1.0 + float(mods.get("farm_output", 0.0))
		"orchard":
			env = clampf(0.34 + 0.68 * r.effective_fertility(), 0.25, 1.3) * weather * EnvironmentSim.season_growth_factor(world, r) * clampf(0.7 + 0.35 * float(s.services.get("water", 0.6)), 0.5, 1.15)
			tech = 1.0 + float(mods.get("farm_output", 0.0)) * 0.55 + float(mods.get("orchard_output", 0.0))
		"pasture":
			env = clampf(0.3 + 0.82 * r.effective_fertility(), 0.24, 1.32) * weather * EnvironmentSim.season_growth_factor(world, r)
			tech = 1.0 + float(mods.get("livestock_output", 0.0)) + float(mods.get("farm_output", 0.0)) * 0.3
		"lumber_camp":
			env = clampf(0.16 + 0.96 * r.forest, 0.2, 1.24) * weather
			tech = 1.0 + float(mods.get("timber_output", 0.0))
		"quarry", "clay_pit", "iron_mine", "copper_mine", "coal_mine":
			var dep_key: String = need.replace("deposit:", "")
			var rich: float = float(r.deposits.get(dep_key, 0.0))
			env = clampf(0.16 + 1.02 * rich, 0.18, 1.25) * weather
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
	var total_units: float = 0.0
	for rid: String in s.inventory:
		total_units += maxf(0.0, float(s.inventory[rid]))
	var over: float = clampf((total_units - s.storage_cap) / maxf(s.storage_cap, 1.0), 0.0, 1.0)
	var reserve_mod: float = float(civ.modifier("food_reserve"))
	for rid: String in s.inventory:
		var qty: float = float(s.inventory[rid])
		if qty <= 0.0:
			continue
		# Baseline spoilage falls with granaries; overflow adds rats and damp.
		var spoil: float = spoilage_rate_for(GameData.is_food(rid), DURABLE_GOODS.has(rid), over, reserve_mod)
		s.inventory[rid] = maxf(0.0, qty * (1.0 - spoil))


# ------------------------------- TRADE ------------------------------------


static func _run_trade(world: WorldState, desires_by_sid: Dictionary = {}) -> void:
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
		var d: Dictionary = desires_by_sid[s.id] if desires_by_sid.has(s.id) else _monthly_desires(world, s)
		desires[s.id] = d
		targets[s.id] = _target_stocks(world, s, d)
	# Partner reachability changes only when settlements, treaties, wars, or trade
	# modifiers change, so it is cached and recomputed only when that signature moves.
	var sig: String = _trade_signature(world)
	var partners: Dictionary = {}
	var partner_sets: Dictionary = {}
	if sig == world._trade_partners_sig:
		partners = world._trade_partners
		partner_sets = world._trade_partner_sets
	if partners.is_empty():
		partners = _compute_trade_partners(world, active_sales)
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
	# Temporary aggregate flows per settlement pair.
	var flow_agg: Dictionary = {}
	var civ_flow: Dictionary = {}
	for res_id: String in TRADE_GOODS:
		var sellers: Array[Dictionary] = []
		var buyers: Array[Dictionary] = []
		for s: SettlementState in active_sales:
			var inv_qty: float = float(s.inventory.get(res_id, 0.0))
			var target: float = float((targets[s.id] as Dictionary).get(res_id, 0.0))
			var surplus: float = inv_qty - target
			if surplus > maxf(1.2, target * 0.18):
				sellers.append({"s": s, "left": surplus - maxf(0.5, target * 0.1)})
			elif inv_qty < target * 0.88:
				var want: float = target * 0.96 - inv_qty
				if want > 0.35:
					buyers.append({"s": s, "want": want, "gap": inv_qty / maxf(target, 0.1)})
		if sellers.is_empty() or buyers.is_empty():
			continue
		buyers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["gap"]) < float(b["gap"]))
		sellers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["left"]) > float(b["left"]))
		var price: float = float(world.prices.get(res_id, 1.0))
		for buy: Dictionary in buyers:
			var buyer: SettlementState = buy["s"]
			var need_left: float = float(buy["want"])
			if need_left <= 0.01:
				continue
			var buyer_partner_set: Dictionary = partner_sets[buyer.id]
			var buyer_spend_cap: float = maxf(8.0, buyer.wealth * 0.6)
			# Pick the nearest seller with surplus, iterate a few passes.
			for sell: Dictionary in sellers:
				if need_left <= 0.01:
					break
				var seller: SettlementState = sell["s"]
				var left: float = float(sell["left"])
				if left <= 0.05 or seller.id == buyer.id:
					continue
				if not buyer_partner_set.has(seller.id):
					continue
				var distance: float = world.hex_distance(buyer.region_id, seller.region_id)
				var markup: float = clampf(0.06 + 0.012 * distance, 0.06, 0.24)
				markup -= clampf((buyer.infrastructure + seller.infrastructure) / 200.0 * 0.05, 0.0, 0.05)
				var unit_price: float = price * (1.0 + maxf(0.02, markup))
				var afford: float = buyer_spend_cap / maxf(unit_price, 0.01)
				var qty: float = minf(need_left, minf(left, afford))
				if qty <= 0.02:
					continue
				var cost: float = qty * unit_price
				buyer.wealth = maxf(0.0, buyer.wealth - cost)
				buyer_spend_cap -= cost
				buyer.inventory[res_id] = float(buyer.inventory.get(res_id, 0.0)) + qty
				buyer.import_value += cost
				seller.inventory[res_id] = maxf(0.0, float(seller.inventory.get(res_id, 0.0)) - qty)
				seller.wealth += cost
				seller.export_value += cost
				buyer.trade_volume += qty
				seller.trade_volume += qty
				need_left -= qty
				sell["left"] = left - qty
				# Custom duties on cross-civilization trade.
				if buyer.civ_id != seller.civ_id:
					var b_civ: CivilizationState = world.civ(buyer.civ_id)
					var s_civ: CivilizationState = world.civ(seller.civ_id)
					var duty: float = cost * 0.04
					if b_civ != null:
						b_civ.treasury += duty
					if s_civ != null:
						s_civ.treasury += duty
				else:
					civ_flow[buyer.civ_id] = true
				var key_lo: int = mini(buyer.id, seller.id)
				var key_hi: int = maxi(buyer.id, seller.id)
				var key: int = key_lo * 100000 + key_hi
				if not flow_agg.has(key):
					flow_agg[key] = {"a": key_lo, "b": key_hi, "volume": 0.0, "value": 0.0, "goods": {}}
				var agg: Dictionary = flow_agg[key]
				agg["volume"] = float(agg["volume"]) + qty
				agg["value"] = float(agg["value"]) + cost
				agg["goods"][res_id] = float(agg["goods"].get(res_id, 0.0)) + qty
	_ensure_same_civ_routes(world, active_sales, flow_agg, civ_flow, partners, partner_sets, desires, targets)
	_update_routes(world, flow_agg)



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
	var civ_of: Dictionary = {}
	var alive_civ: Dictionary = {}
	var tc_mod: Dictionary = {}
	var sea_range: Dictionary = {}
	var coastal: Dictionary = {}
	var max_tc: float = -10.0
	var max_infra: float = 0.0
	for s: SettlementState in active_sales:
		var c: CivilizationState = world.civ(s.civ_id)
		civ_of[s.id] = c
		alive_civ[s.id] = c != null and c.alive
		if c != null and not tc_mod.has(c.id):
			var tc: float = float(c.modifier("trade_capacity"))
			tc_mod[c.id] = tc
			sea_range[c.id] = Effects.sea_trade_range(c)
			max_tc = maxf(max_tc, tc)
		max_infra = maxf(max_infra, s.infrastructure)
		coastal[s.id] = world.is_coastal(s.region_id)
	var war_pairs: Dictionary = {}
	for w: WarState in world.wars:
		if w.active:
			war_pairs[mini(w.attacker, w.defender) * 1000 + maxi(w.attacker, w.defender)] = true
	var max_depth: int = int(ceil(maxf(13.0 + max_tc * 8.0 + max_infra * 0.035, 12.0 + max_tc * 8.0 + 3.0))) + 5
	if max_depth < 8:
		max_depth = 8
	for i: int in range(n):
		var a: SettlementState = active_sales[i]
		if not bool(alive_civ[a.id]):
			continue
		var ca: CivilizationState = civ_of[a.id]
		for j: int in range(i + 1, n):
			var b: SettlementState = active_sales[j]
			if not bool(alive_civ[b.id]):
				continue
			var cb: CivilizationState = civ_of[b.id]
			if ca.embargoes.has(b.civ_id) or cb.embargoes.has(a.civ_id):
				continue
			if a.civ_id == b.civ_id:
				if _fast_owned_connected(world, a.civ_id, a.region_id, b.region_id):
					(partners[a.id] as Array).append(b.id)
					(partners[b.id] as Array).append(a.id)
					continue
				var reach: float = 13.0 + float(tc_mod.get(a.civ_id, 0.0)) * 8.0 + a.infrastructure * 0.035
				var ld: int = _cached_land_distance(world, a.region_id, b.region_id, max_depth)
				if ld >= 0 and float(ld) <= reach:
					(partners[a.id] as Array).append(b.id)
					(partners[b.id] as Array).append(a.id)
					continue
				if bool(coastal[a.id]) and bool(coastal[b.id]):
					var sr: float = float(sea_range.get(a.civ_id, 0.0))
					if sr > 0.0 and world.hex_distance(a.region_id, b.region_id) <= sr:
						(partners[a.id] as Array).append(b.id)
						(partners[b.id] as Array).append(a.id)
				continue
			if war_pairs.has(mini(a.civ_id, b.civ_id) * 1000 + maxi(a.civ_id, b.civ_id)):
				continue
			if not ca.treaty_with(cb.id, "trade") or not cb.treaty_with(ca.id, "trade"):
				continue
			var reach_a: float = 12.0 + float(tc_mod.get(ca.id, 0.0)) * 8.0
			var reach_b: float = 12.0 + float(tc_mod.get(cb.id, 0.0)) * 8.0
			var land_reach: float = maxf(reach_a, reach_b)
			if world.border_contact(a.civ_id, b.civ_id):
				land_reach += 3.0
			var ld2: int = _cached_land_distance(world, a.region_id, b.region_id, max_depth)
			var ok: bool = ld2 >= 0 and float(ld2) <= land_reach
			if not ok and bool(coastal[a.id]) and bool(coastal[b.id]):
				var common: float = minf(float(sea_range.get(ca.id, 0.0)), float(sea_range.get(cb.id, 0.0)))
				if common > 0.0 and world.hex_distance(a.region_id, b.region_id) <= common:
					ok = true
			if ok:
				(partners[a.id] as Array).append(b.id)
				(partners[b.id] as Array).append(a.id)
	return partners


static func _cached_land_distance(world: WorldState, from_rid: int, to_rid: int, max_depth: int) -> int:
	if from_rid == to_rid:
		return 0
	return int(world.land_distance_table(from_rid, max_depth).get(to_rid, -1))


static func _fast_owned_connected(world: WorldState, civ_id: int, from_rid: int, to_rid: int) -> bool:
	if from_rid == to_rid:
		return true
	var rf: RegionState = world.region(from_rid)
	var rt: RegionState = world.region(to_rid)
	if rf == null or rt == null or rf.owner != civ_id or rt.owner != civ_id:
		return _owned_connected(world, civ_id, from_rid, to_rid)
	return world.owned_reach_from(civ_id, from_rid).has(to_rid)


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
		var qty: float = minf(0.2, float(seller.inventory.get(best_good, 0.0)) * 0.05)
		qty = minf(qty, buyer.wealth / maxf(unit_price, 0.01))
		if qty < TRADE_FLOW_THRESHOLD:
			continue
		var cost2: float = qty * unit_price
		buyer.wealth = maxf(0.0, buyer.wealth - cost2)
		seller.wealth += cost2
		buyer.inventory[best_good] = float(buyer.inventory.get(best_good, 0.0)) + qty
		seller.inventory[best_good] = maxf(0.0, float(seller.inventory.get(best_good, 0.0)) - qty)
		buyer.import_value += cost2
		seller.export_value += cost2
		buyer.trade_volume += qty
		seller.trade_volume += qty
		var key_lo2: int = mini(buyer.id, seller.id)
		var key_hi2: int = maxi(buyer.id, seller.id)
		var key2: int = key_lo2 * 100000 + key_hi2
		if not flow_agg.has(key2):
			flow_agg[key2] = {"a": key_lo2, "b": key_hi2, "volume": 0.0, "value": 0.0, "goods": {}}
		var agg2: Dictionary = flow_agg[key2]
		agg2["volume"] = float(agg2["volume"]) + qty
		agg2["value"] = float(agg2["value"]) + cost2
		agg2["goods"][best_good] = float(agg2["goods"].get(best_good, 0.0)) + qty
		civ_flow[cid] = true


static func _monthly_desires(world: WorldState, s: SettlementState) -> Dictionary:
	var d: Dictionary = {}
	var nutrition_need: float = s.population * FOOD_NEED_PER_PERSON
	for fid: String in FOOD_BASKET:
		var nutr: float = float(GameData.resources.get(fid, {}).get("nutrition", 1.0))
		d[fid] = nutrition_need * float(FOOD_BASKET[fid]) / maxf(nutr, 0.1)
	d["clothing"] = s.population * CLOTHING_NEED_PER_PERSON
	d["pottery"] = s.population * POTTERY_NEED_PER_PERSON
	d["furniture"] = s.population * FURNITURE_NEED_PER_PERSON
	# Building input demand at full staffing.
	for bid: String in s.buildings:
		var lvl: int = int(s.buildings[bid])
		var recipe: Dictionary = GameData.buildings.get(bid, {}).get("recipe", {})
		if recipe.is_empty():
			continue
		var scale: float = DevelopmentSim.production_scale(lvl)
		for in_id: String in recipe.get("inputs", {}):
			d[in_id] = float(d.get(in_id, 0.0)) + float(recipe["inputs"][in_id]) * scale
	# Strategic reserves for construction and tools.
	d["tools"] = maxf(float(d.get("tools", 0.0)), 4.0 + s.population * 0.0015)
	d["building_materials"] = maxf(float(d.get("building_materials", 0.0)), 0.8 + s.population * 0.0009)
	d["stone"] = float(d.get("stone", 0.0)) + 1.6
	d["timber"] = float(d.get("timber", 0.0)) + 1.8
	d["clay"] = float(d.get("clay", 0.0)) + 0.9
	d["lumber"] = float(d.get("lumber", 0.0)) + 0.6
	return d


static func _target_stocks(world: WorldState, s: SettlementState, desires: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var civ: CivilizationState = world.civ(s.civ_id)
	var reserve_bonus: float = civ.modifier("food_reserve") if civ != null else 0.0
	var infra_bonus: float = clampf(s.infrastructure / 200.0, 0.0, 0.4)
	for rid: String in desires:
		var months: float = 1.75
		if FOOD_BASKET.has(rid):
			months = 2.4 + reserve_bonus * 3.0
		elif rid in ["clothing", "pottery", "furniture"]:
			months = 2.0
		elif rid in ["flour", "lumber", "iron", "copper"]:
			months = 1.6
		elif rid in ["tools", "building_materials"]:
			months = 2.2
		elif rid in ["stone", "timber", "clay"]:
			months = 1.8
		months += infra_bonus * 0.25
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


static func _trade_signature(world: WorldState) -> String:
	var parts: PackedStringArray = []
	for s: SettlementState in world.settlements:
		# Same-civ overland reach is checked against an integer land distance, so the
		# floored reach captures infrastructure changes exactly without recomputing
		# partner lists every month during slow drought/flood upkeep.
		var cs: CivilizationState = world.civ(s.civ_id)
		var reach_floor: int = 0
		if cs != null:
			reach_floor = int(floor(13.0 + float(cs.modifier("trade_capacity")) * 8.0 + s.infrastructure * 0.035))
		parts.append("%d/%d/%d/%d/%d" % [s.id, s.civ_id, s.region_id, reach_floor, int(round(s.infrastructure * 10.0))])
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
		parts.append("c%d tc%.3f st%.3f e%s t%s" % [c.id, float(c.modifier("trade_capacity")), float(c.modifier("sea_trade")), str(emb), ",".join(tp)])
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
		existing.goods = (agg["goods"] as Dictionary).duplicate(true)
		existing.active = true
		existing.last_year = world.year
	# Prune stale, inactive routes from several years ago.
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
	var need_nutrition: float = s.population * FOOD_NEED_PER_PERSON
	s.food_nutrition_need = need_nutrition
	var available_nutrition: float = 0.0
	for fid: String in food_ids:
		available_nutrition += float(s.inventory.get(fid, 0.0)) * float(GameData.resources[fid].get("nutrition", 1.0))
	var ratio: float = clampf(need_nutrition / maxf(available_nutrition, 0.001), 0.0, 1.0)
	var provided: float = 0.0
	for fid: String in food_ids:
		var have: float = float(s.inventory.get(fid, 0.0))
		if have <= 0.0:
			continue
		var eat: float = have * ratio
		var nutr: float = float(GameData.resources[fid].get("nutrition", 1.0))
		s.inventory[fid] = maxf(0.0, have - eat)
		provided += eat * nutr
		s.last_consumption[fid] = float(s.last_consumption.get(fid, 0.0)) + eat
		world.market_demand[fid] = float(world.market_demand.get(fid, 0.0)) + eat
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
	var comfort_parts: int = 0
	for pair: Array in [["pottery", POTTERY_NEED_PER_PERSON], ["furniture", FURNITURE_NEED_PER_PERSON]]:
		var rid: String = pair[0]
		var need: float = s.population * float(pair[1])
		var have: float = float(s.inventory.get(rid, 0.0))
		var use: float = minf(have, need)
		s.inventory[rid] = maxf(0.0, have - use)
		var part_ratio: float = clampf(use / maxf(need, 0.001), 0.0, 1.0)
		comfort_score += part_ratio
		comfort_parts += 1
		s.last_consumption[rid] = float(s.last_consumption.get(rid, 0.0)) + use
		world.market_demand[rid] = float(world.market_demand.get(rid, 0.0)) + use + maxf(0.0, need - use)
	s.needs["comfort"] = comfort_score / float(maxi(1, comfort_parts))
	# Update food months and price for food index.
	var remaining_nutrition: float = 0.0
	for fid: String in food_ids:
		remaining_nutrition += float(s.inventory.get(fid, 0.0)) * float(GameData.resources[fid].get("nutrition", 1.0))
	s.food_months = remaining_nutrition / maxf(s.population * FOOD_NEED_PER_PERSON, 0.001)


static func _update_prices(world: WorldState) -> void:
	# Global stock coverage helps prices respond to inventories, not only flows.
	var stock: Dictionary = {}
	for rid: String in GameData.resources:
		stock[rid] = 0.0
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		for rid: String in GameData.resources:
			stock[rid] = float(stock[rid]) + maxf(0.0, float(s.inventory.get(rid, 0.0)))
	for rid: String in GameData.resources:
		var base: float = float(GameData.resources[rid].get("base_price", 1.0))
		var supply: float = float(world.market_supply.get(rid, 0.0))
		var demand: float = float(world.market_demand.get(rid, 0.0))
		var target: float = price_target_for(base, supply, demand, float(stock[rid]))
		world.prices[rid] = price_after_update_for(float(world.prices.get(rid, base)), target, base)


# ------------------------------ ACCOUNTS ----------------------------------


static func _settle_accounts(world: WorldState, civ: CivilizationState, s: SettlementState) -> void:
	var maintenance: float = float(s.services.get("maintenance", 0.0))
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
	# Poor relief and food security.
	if s.last_food_ratio < 0.99:
		s.unrest = clampf(s.unrest + (0.99 - s.last_food_ratio) * 0.12, 0.0, 1.0)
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


static func price_index(world: WorldState) -> float:
	var total: float = 0.0
	var base_total: float = 0.0
	for rid: String in ["grain", "vegetables", "livestock", "timber", "stone", "tools", "clothing"]:
		total += float(world.prices.get(rid, 1.0))
		base_total += float(GameData.resources[rid].get("base_price", 1.0))
	return total / maxf(base_total, 0.001)
