class_name SettlementState
extends RefCounted
## A settlement inside one region: its people, buildings, stores, services and mood.

var id: int = 0
var name: String = ""
var region_id: int = 0
var civ_id: int = -1
var founded_year: int = 1
var population: float = 0.0
var cohorts: Dictionary = {"children": 0.0, "adults": 0.0, "elders": 0.0}
var classes: Dictionary = {}
var class_satisfaction: Dictionary = {}
var buildings: Dictionary = {}
var _plan_rev: int = 0
var inventory: Dictionary = {}
var wealth: float = 0.0
var infrastructure: float = 15.0
var satisfaction: float = 0.5
var needs: Dictionary = {}
var last_food_ratio: float = 1.0
var last_clothing_ratio: float = 1.0
var food_months: float = 3.0
var food_nutrition_need: float = 0.0
var food_nutrition_provided: float = 0.0
var workforce: float = 0.0
var jobs_total: float = 0.0
var unemployment: float = 0.0
var housing_cap: float = 0.0
var storage_cap: float = 0.0
var services: Dictionary = {}
var specialization: String = "Mixed"
var tier: String = "Village"
var governor: NotablePerson = null
var production_value: float = 0.0
var last_production: Dictionary = {}
var last_consumption: Dictionary = {}
var trade_volume: float = 0.0
var export_value: float = 0.0
var import_value: float = 0.0
# Interconnected economy fields: local markets, logistics, labor, costs and inequality.
var local_prices: Dictionary = {}
var market_shortages: Dictionary = {}
var market_surpluses: Dictionary = {}
var input_shortages: Dictionary = {}
var input_shortage_loss: float = 0.0
var production_cost: float = 0.0
var input_cost: float = 0.0
var wage_bill: float = 0.0
var freight_cost: float = 0.0
var profit: float = 0.0
var tariff_paid: float = 0.0
var tariff_income: float = 0.0
var labor_supply: float = 0.0
var labor_demand: float = 0.0
var labor_shortage: float = 0.0
var staffing: Dictionary = {}
var sector_employment: Dictionary = {}
var sector_wages: Dictionary = {}
var class_wealth: Dictionary = {}
var gini: float = 0.0
var poverty_rate: float = 0.0
var specialization_goods: Array[String] = []
var specialization_score: float = 0.0
var exports_by_good: Dictionary = {}
var imports_by_good: Dictionary = {}
var freight_capacity: float = 0.0
var freight_used: float = 0.0
var trade_partners: Dictionary = {}
var disruptions: Dictionary = {}
var incoming: Dictionary = {}
var household_income: float = 0.0
var cost_of_living: float = 1.0
var real_wage: float = 0.0
var trade_dependency: float = 0.0
var last_disruption_event_year: int = -99
var income: float = 0.0
var taxes: float = 0.0
var avg_wage: float = 0.0
var migration_in: float = 0.0
var migration_out: float = 0.0
var epidemic_months: int = 0
var epidemic_severity: float = 0.0
var epidemic_event: int = 0
var unrest: float = 0.0
var food_crisis_cooldown: int = 0
var last_food_crisis_event: int = 0
var last_migration_event_year: int = -99
var history: Array[Dictionary] = []
var log: Array[String] = []
var event_ids: Array[int] = []
# Living community fields: representative citizens, local faith and cultural mix.
var citizens: Array = []
var household_members: Array = []
var citizen_archive: Array = []
var neighborhoods: Dictionary = {}
var faith_mix: Dictionary = {}
var culture_mix: Dictionary = {}
# Completed Great Works whose monuments stand in this settlement. Monuments
# belong to the place, not to the realm, so they outlast conquest and collapse.
var monuments: Array[String] = []


func tier_for_population(pop: float) -> String:
	if pop >= 6000.0:
		return "Metropolis"
	if pop >= 1200.0:
		return "City"
	if pop >= 900.0:
		return "Town"
	if pop >= 300.0:
		return "Large Village"
	return "Village"


func total_food_units() -> float:
	var total: float = 0.0
	for rid: String in GameData.food_ids():
		total += float(inventory.get(rid, 0.0)) * float(GameData.resources[rid].get("nutrition", 1.0))
	return total


func add_history(text: String) -> void:
	log.append(text)
	if log.size() > 90:
		log.pop_front()


func building_level(bid: String) -> int:
	return int(buildings.get(bid, 0))


func has_building(bid: String) -> bool:
	return int(buildings.get(bid, 0)) > 0


func housing_use_ratio() -> float:
	if housing_cap <= 0.0:
		return 0.0
	return population / housing_cap


func to_dict() -> Dictionary:
	return {
		"id": id, "name": name, "region_id": region_id, "civ_id": civ_id,
		"founded_year": founded_year, "population": population,
		"cohorts": cohorts.duplicate(true), "classes": classes.duplicate(true),
		"class_satisfaction": class_satisfaction.duplicate(true),
		"buildings": buildings.duplicate(true), "inventory": inventory.duplicate(true),
		"wealth": wealth, "infrastructure": infrastructure, "satisfaction": satisfaction,
		"needs": needs.duplicate(true), "last_food_ratio": last_food_ratio,
		"last_clothing_ratio": last_clothing_ratio, "food_months": food_months,
		"food_nutrition_need": food_nutrition_need,
		"food_nutrition_provided": food_nutrition_provided, "workforce": workforce,
		"jobs_total": jobs_total, "unemployment": unemployment,
		"housing_cap": housing_cap, "storage_cap": storage_cap,
		"services": services.duplicate(true), "specialization": specialization,
		"tier": tier, "governor": governor.to_dict() if governor != null else null,
		"production_value": production_value, "last_production": last_production.duplicate(true),
		"last_consumption": last_consumption.duplicate(true), "trade_volume": trade_volume,
		"export_value": export_value, "import_value": import_value, "income": income,
		"local_prices": local_prices.duplicate(true), "market_shortages": market_shortages.duplicate(true),
		"market_surpluses": market_surpluses.duplicate(true), "input_shortages": input_shortages.duplicate(true),
		"input_shortage_loss": input_shortage_loss, "production_cost": production_cost,
		"input_cost": input_cost, "wage_bill": wage_bill, "freight_cost": freight_cost,
		"profit": profit, "tariff_paid": tariff_paid, "tariff_income": tariff_income,
		"labor_supply": labor_supply, "labor_demand": labor_demand, "labor_shortage": labor_shortage,
		"staffing": staffing.duplicate(true), "sector_employment": sector_employment.duplicate(true),
		"sector_wages": sector_wages.duplicate(true), "class_wealth": class_wealth.duplicate(true),
		"gini": gini, "poverty_rate": poverty_rate,
		"specialization_goods": specialization_goods.duplicate(), "specialization_score": specialization_score,
		"exports_by_good": exports_by_good.duplicate(true), "imports_by_good": imports_by_good.duplicate(true),
		"freight_capacity": freight_capacity, "freight_used": freight_used,
		"trade_partners": trade_partners.duplicate(true), "disruptions": disruptions.duplicate(true),
		"incoming": incoming.duplicate(true), "household_income": household_income,
		"cost_of_living": cost_of_living, "real_wage": real_wage, "trade_dependency": trade_dependency,
		"last_disruption_event_year": last_disruption_event_year,
		"taxes": taxes, "avg_wage": avg_wage, "migration_in": migration_in,
		"migration_out": migration_out, "epidemic_months": epidemic_months,
		"epidemic_severity": epidemic_severity, "epidemic_event": epidemic_event,
		"unrest": unrest, "food_crisis_cooldown": food_crisis_cooldown,
		"last_food_crisis_event": last_food_crisis_event,
		"last_migration_event_year": last_migration_event_year,
		"history": history.duplicate(true), "log": log.duplicate(), "event_ids": event_ids.duplicate(),
		"citizens": citizens.duplicate(true), "household_members": household_members.duplicate(true),
		"citizen_archive": citizen_archive.duplicate(true),
		"neighborhoods": neighborhoods.duplicate(true),
		"faith_mix": faith_mix.duplicate(true),
		"culture_mix": culture_mix.duplicate(true), "monuments": monuments.duplicate()
	}


static func from_dict(d: Dictionary) -> SettlementState:
	var s: SettlementState = SettlementState.new()
	s.id = int(d.get("id", 0))
	s.name = str(d.get("name", "Unnamed"))
	s.region_id = int(d.get("region_id", 0))
	s.civ_id = int(d.get("civ_id", -1))
	s.founded_year = int(d.get("founded_year", 1))
	s.population = float(d.get("population", 0.0))
	s.cohorts = _float_dict(d.get("cohorts", {}))
	s.classes = _float_dict(d.get("classes", {}))
	s.class_satisfaction = _float_dict(d.get("class_satisfaction", {}))
	for k: Variant in d.get("buildings", {}):
		s.buildings[str(k)] = int(d["buildings"][k])
	s.inventory = _float_dict(d.get("inventory", {}))
	s.wealth = float(d.get("wealth", 0.0))
	s.infrastructure = float(d.get("infrastructure", 15.0))
	s.satisfaction = float(d.get("satisfaction", 0.5))
	s.needs = _float_dict(d.get("needs", {}))
	s.last_food_ratio = float(d.get("last_food_ratio", 1.0))
	s.last_clothing_ratio = float(d.get("last_clothing_ratio", 1.0))
	s.food_months = float(d.get("food_months", 3.0))
	s.food_nutrition_need = float(d.get("food_nutrition_need", 0.0))
	s.food_nutrition_provided = float(d.get("food_nutrition_provided", 0.0))
	s.workforce = float(d.get("workforce", 0.0))
	s.jobs_total = float(d.get("jobs_total", 0.0))
	s.unemployment = float(d.get("unemployment", 0.0))
	s.housing_cap = float(d.get("housing_cap", 0.0))
	s.storage_cap = float(d.get("storage_cap", 0.0))
	s.services = _float_dict(d.get("services", {}))
	s.specialization = str(d.get("specialization", "Mixed"))
	s.tier = str(d.get("tier", "Village"))
	if typeof(d.get("governor")) == TYPE_DICTIONARY:
		s.governor = NotablePerson.from_dict(d["governor"])
	else:
		s.governor = null
	s.production_value = float(d.get("production_value", 0.0))
	s.last_production = _float_dict(d.get("last_production", {}))
	s.last_consumption = _float_dict(d.get("last_consumption", {}))
	s.trade_volume = float(d.get("trade_volume", 0.0))
	s.export_value = float(d.get("export_value", 0.0))
	s.import_value = float(d.get("import_value", 0.0))
	s.local_prices = _float_dict(d.get("local_prices", {}))
	s.market_shortages = _float_dict(d.get("market_shortages", {}))
	s.market_surpluses = _float_dict(d.get("market_surpluses", {}))
	s.input_shortages = _float_dict(d.get("input_shortages", {}))
	s.input_shortage_loss = float(d.get("input_shortage_loss", 0.0))
	s.production_cost = float(d.get("production_cost", 0.0))
	s.input_cost = float(d.get("input_cost", 0.0))
	s.wage_bill = float(d.get("wage_bill", 0.0))
	s.freight_cost = float(d.get("freight_cost", 0.0))
	s.profit = float(d.get("profit", 0.0))
	s.tariff_paid = float(d.get("tariff_paid", 0.0))
	s.tariff_income = float(d.get("tariff_income", 0.0))
	s.labor_supply = float(d.get("labor_supply", 0.0))
	s.labor_demand = float(d.get("labor_demand", 0.0))
	s.labor_shortage = float(d.get("labor_shortage", 0.0))
	s.staffing = _float_dict(d.get("staffing", {}))
	s.sector_employment = _float_dict(d.get("sector_employment", {}))
	s.sector_wages = _float_dict(d.get("sector_wages", {}))
	s.class_wealth = _float_dict(d.get("class_wealth", {}))
	s.gini = float(d.get("gini", 0.0))
	s.poverty_rate = float(d.get("poverty_rate", 0.0))
	s.specialization_goods.clear()
	for sg: Variant in d.get("specialization_goods", []):
		s.specialization_goods.append(str(sg))
	s.specialization_score = float(d.get("specialization_score", 0.0))
	s.exports_by_good = _float_dict(d.get("exports_by_good", {}))
	s.imports_by_good = _float_dict(d.get("imports_by_good", {}))
	s.freight_capacity = float(d.get("freight_capacity", 0.0))
	s.freight_used = float(d.get("freight_used", 0.0))
	s.trade_partners = _dict_of_dicts(d.get("trade_partners", {}))
	s.disruptions = _dict_of_dicts(d.get("disruptions", {}))
	s.incoming = _float_dict(d.get("incoming", {}))
	s.household_income = float(d.get("household_income", 0.0))
	s.cost_of_living = float(d.get("cost_of_living", 1.0))
	s.real_wage = float(d.get("real_wage", 0.0))
	s.trade_dependency = float(d.get("trade_dependency", 0.0))
	s.last_disruption_event_year = int(d.get("last_disruption_event_year", -99))
	s.income = float(d.get("income", 0.0))
	s.taxes = float(d.get("taxes", 0.0))
	s.avg_wage = float(d.get("avg_wage", 0.0))
	s.migration_in = float(d.get("migration_in", 0.0))
	s.migration_out = float(d.get("migration_out", 0.0))
	s.epidemic_months = int(d.get("epidemic_months", 0))
	s.epidemic_severity = float(d.get("epidemic_severity", 0.0))
	s.epidemic_event = int(d.get("epidemic_event", 0))
	s.unrest = float(d.get("unrest", 0.0))
	s.food_crisis_cooldown = int(d.get("food_crisis_cooldown", 0))
	s.last_food_crisis_event = int(d.get("last_food_crisis_event", 0))
	s.last_migration_event_year = int(d.get("last_migration_event_year", -99))
	s.history.clear()
	for h: Variant in d.get("history", []):
		if typeof(h) == TYPE_DICTIONARY:
			s.history.append(_numeric_history_entry(h))
	s.log.clear()
	for line: Variant in d.get("log", []):
		s.log.append(str(line))
	s.event_ids.clear()
	for e: Variant in d.get("event_ids", []):
		s.event_ids.append(int(e))
	s.citizens = []
	var raw_cit: Variant = d.get("citizens", [])
	if typeof(raw_cit) == TYPE_ARRAY:
		for ce: Variant in raw_cit:
			if typeof(ce) == TYPE_DICTIONARY:
				s.citizens.append((ce as Dictionary).duplicate(true))
	s.household_members = []
	var raw_hm: Variant = d.get("household_members", [])
	if typeof(raw_hm) == TYPE_ARRAY:
		for he: Variant in raw_hm:
			if typeof(he) == TYPE_DICTIONARY:
				s.household_members.append((he as Dictionary).duplicate(true))
	s.citizen_archive = []
	var raw_arch: Variant = d.get("citizen_archive", [])
	if typeof(raw_arch) == TYPE_ARRAY:
		for ae: Variant in raw_arch:
			if typeof(ae) == TYPE_DICTIONARY:
				s.citizen_archive.append((ae as Dictionary).duplicate(true))
	s.neighborhoods = {}
	var raw_nb: Variant = d.get("neighborhoods", {})
	if typeof(raw_nb) == TYPE_DICTIONARY:
		for nk: Variant in raw_nb:
			if typeof(raw_nb[nk]) == TYPE_DICTIONARY:
				s.neighborhoods[str(nk)] = (raw_nb[nk] as Dictionary).duplicate(true)
	s.faith_mix = _float_dict(d.get("faith_mix", {}))
	s.culture_mix = _float_dict(d.get("culture_mix", {}))
	s.monuments.clear()
	var raw_mon: Variant = d.get("monuments", [])
	if typeof(raw_mon) == TYPE_ARRAY:
		for mw: Variant in raw_mon:
			var mws: String = str(mw)
			if mws != "" and not s.monuments.has(mws):
				s.monuments.append(mws)
	return s


static func _dict_of_dicts(src: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(src) != TYPE_DICTIONARY:
		return out
	for k: Variant in src:
		if typeof(src[k]) == TYPE_DICTIONARY:
			out[str(k)] = (src[k] as Dictionary).duplicate(true)
	return out


static func _float_dict(src: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(src) != TYPE_DICTIONARY:
		return out
	for k: Variant in src:
		out[str(k)] = float(src[k])
	return out


static func _numeric_history_entry(h: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in h:
		var v: Variant = h[k]
		if typeof(v) == TYPE_BOOL:
			out[str(k)] = v
		elif typeof(v) == TYPE_STRING:
			out[str(k)] = v
		else:
			out[str(k)] = float(v)
	return out
