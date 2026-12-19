class_name PopulationSim
extends RefCounted
const Pool = preload("res://scripts/simulation/parallel_pool.gd")
static var use_threads: bool = true
static var _w_world: Variant = null
static var _w_active: Array = []
static var _w_ctx: Dictionary = {}
static var _w_growth: float = 1.0
const Prof = preload("res://scripts/simulation/sim_profiler.gd")
## Demography, household needs, social classes, satisfaction, and migration.
## Population is tracked as age cohorts and social classes, not a single number.

const NEED_WEIGHTS: Dictionary = {
	"food": 0.25, "water": 0.10, "housing": 0.12, "clothing": 0.05,
	"comfort": 0.04, "health": 0.09, "education": 0.05, "security": 0.08,
	"employment": 0.09, "prosperity": 0.07, "community": 0.06
}
const CLASS_BASE_SHARES: Dictionary = {"farmers": 0.37, "laborers": 0.23, "artisans": 0.16, "merchants": 0.07, "scholars": 0.04, "officials": 0.05, "landowners": 0.08}
const LIFE_TECHS: Array[String] = ["sanitation", "anatomy", "germ_theory"]
# Demography numbers quoted in docs/REALISM.md. The formulas below read these
# keys, and the realism doc test compares the prose formulas with them.
const DEMOGRAPHY: Dictionary = {
	"cohort_children": 0.29, "cohort_adults": 0.61, "cohort_elders": 0.10,
	"child_years": 168.0, "adult_years": 480.0,
	"births_per_adult": 0.0055,
	"fertility_base": 0.42, "fertility_food": 0.62, "fertility_housing": 0.24,
	"fertility_health": 0.22, "fertility_satisfaction": 0.2, "fertility_satisfaction_mid": 0.5,
	"fertility_prosperity": 0.1, "fertility_community": 0.08,
	"fertility_food_floor": 0.68, "fertility_food_range": 0.32,
	"fertility_food_min": 0.2, "fertility_food_max": 1.0,
	"crowd_start": 0.95, "crowd_span": 0.5, "crowd_penalty": 0.35,
	"war_fertility_penalty": 0.15, "epidemic_fertility_penalty": 0.25,
	"fertility_min": 0.22, "fertility_max": 1.65,
	"pop_limit_slope": 4.0, "pop_limit_min": 0.03, "pop_limit_floor": 0.05,
	"mortality_base": 1.0, "mortality_hunger": 4.0,
	"mortality_food_floor": 0.55, "mortality_food_weight": 2.2,
	"mortality_water_ref": 0.85, "mortality_water_weight": 0.5,
	"mortality_health_ref": 0.5, "mortality_health_weight": 0.65,
	"mortality_crowd_weight": 0.45,
	"mortality_epidemic_base": 0.8, "mortality_epidemic_severity": 1.5,
	"mortality_war": 0.1, "mortality_min": 0.75, "mortality_max": 4.8,
	"death_children": 0.0033, "death_adults": 0.0023, "death_elders": 0.0108,
	"life_base": 27.0, "life_health": 28.0, "life_food": 10.0, "life_education": 4.0,
	"life_pollution": 7.0, "life_tech_bonus": 4.0, "life_min": 22.0, "life_max": 84.0,
}
# Migration numbers quoted in docs/REALISM.md.
const MIGRATION: Dictionary = {
	"min_population": 40.0, "check_every_ticks": 2,
	"satisfaction_floor": 0.5, "food_floor": 0.72,
	"push_satisfaction": 0.0075, "push_food": 0.006, "push_max": 0.009, "push_min": 0.0003,
	"recovery": 0.0006,
	"weight_satisfaction": 0.48, "weight_food": 0.24,
	"weight_employment": 0.14, "weight_prosperity": 0.10,
	"crowd_penalty": 0.22, "epidemic_penalty": 0.12, "coastal_bonus": 0.04,
	"war_penalty": 0.08, "foreign_gain": 0.16, "same_gain": 0.02,
	"distance_penalty": 0.012, "foreign_max_distance": 10.0,
	"foreign_share": 0.35, "move_cap": 0.012, "min_remaining": 30.0, "min_move": 0.5,
}


static func founding_cohorts(population: float) -> Dictionary:
	var d: Dictionary = DEMOGRAPHY
	return {
		"children": population * float(d["cohort_children"]),
		"adults": population * float(d["cohort_adults"]),
		"elders": population * float(d["cohort_elders"]),
	}


static func crowd_pressure_for(population: float, housing_cap: float) -> float:
	var d: Dictionary = DEMOGRAPHY
	return clampf((population / maxf(housing_cap, 1.0) - float(d["crowd_start"])) / float(d["crowd_span"]), 0.0, 1.0)


static func population_limit_factor_for(total_pop: float, pop_cap: int) -> float:
	var d: Dictionary = DEMOGRAPHY
	if pop_cap <= 0 or total_pop <= float(pop_cap):
		return 1.0
	return clampf(1.0 - (total_pop - float(pop_cap)) / float(pop_cap) * float(d["pop_limit_slope"]), float(d["pop_limit_min"]), 1.0)


static func fertility_for(food: float, housing: float, health: float, satisfaction: float, prosperity: float, community: float, crowd_pressure: float, at_war: bool, epidemic_active: bool, epidemic_severity: float, growth_factor: float = 1.0) -> float:
	var d: Dictionary = DEMOGRAPHY
	var fertility: float = float(d["fertility_base"]) + float(d["fertility_food"]) * food + float(d["fertility_housing"]) * housing + float(d["fertility_health"]) * health + float(d["fertility_satisfaction"]) * (satisfaction - float(d["fertility_satisfaction_mid"])) + float(d["fertility_prosperity"]) * prosperity + float(d["fertility_community"]) * community
	fertility *= clampf((food - float(d["fertility_food_floor"])) / float(d["fertility_food_range"]), float(d["fertility_food_min"]), float(d["fertility_food_max"]))
	fertility *= (1.0 - float(d["crowd_penalty"]) * crowd_pressure)
	if at_war:
		fertility -= float(d["war_fertility_penalty"])
	if epidemic_active:
		fertility -= float(d["epidemic_fertility_penalty"]) * epidemic_severity
	fertility = clampf(fertility, float(d["fertility_min"]), float(d["fertility_max"]))
	fertility *= maxf(float(d["pop_limit_floor"]), growth_factor)
	return fertility


static func births_for(adults: float, fertility: float) -> float:
	return adults * float(DEMOGRAPHY["births_per_adult"]) * fertility


static func mortality_for(food: float, water: float, health: float, crowd_pressure: float, at_war: bool, epidemic_active: bool, epidemic_severity: float) -> float:
	var d: Dictionary = DEMOGRAPHY
	var hunger: float = maxf(0.0, 1.0 - food)
	var mortality: float = float(d["mortality_base"]) + hunger * float(d["mortality_hunger"]) + maxf(0.0, float(d["mortality_food_floor"]) - food) * float(d["mortality_food_weight"])
	mortality += maxf(0.0, float(d["mortality_water_ref"]) - water) * float(d["mortality_water_weight"])
	mortality += maxf(0.0, float(d["mortality_health_ref"]) - health) * float(d["mortality_health_weight"])
	mortality += crowd_pressure * float(d["mortality_crowd_weight"])
	if epidemic_active:
		mortality += float(d["mortality_epidemic_base"]) + float(d["mortality_epidemic_severity"]) * epidemic_severity
	if at_war:
		mortality += float(d["mortality_war"])
	return clampf(mortality, float(d["mortality_min"]), float(d["mortality_max"]))


static func life_expectancy_for(health: float, food: float, education: float, pollution: float, era_techs: int) -> float:
	var d: Dictionary = DEMOGRAPHY
	var life: float = float(d["life_base"]) + health * float(d["life_health"]) + food * float(d["life_food"]) + education * float(d["life_education"]) - pollution * float(d["life_pollution"]) + float(era_techs) * float(d["life_tech_bonus"])
	return clampf(life, float(d["life_min"]), float(d["life_max"]))


static func migration_push_for(satisfaction: float, food: float) -> float:
	var m: Dictionary = MIGRATION
	var push: float = 0.0
	if satisfaction < float(m["satisfaction_floor"]):
		push += (float(m["satisfaction_floor"]) - satisfaction) * float(m["push_satisfaction"])
	if food < float(m["food_floor"]):
		push += (float(m["food_floor"]) - food) * float(m["push_food"])
	return clampf(push, 0.0, float(m["push_max"]))


static func migration_attractiveness_for(satisfaction: float, food: float, employment: float, prosperity: float, crowd: float, epidemic_active: bool, coastal: bool, war_exhaustion: float) -> float:
	var m: Dictionary = MIGRATION
	var attr: float = float(m["weight_satisfaction"]) * satisfaction + float(m["weight_food"]) * food + float(m["weight_employment"]) * employment + float(m["weight_prosperity"]) * prosperity
	if crowd > 1.0:
		attr -= (crowd - 1.0) * float(m["crowd_penalty"])
	if epidemic_active:
		attr -= float(m["epidemic_penalty"])
	if coastal:
		attr += float(m["coastal_bonus"])
	attr -= war_exhaustion * float(m["war_penalty"])
	return clampf(attr, 0.0, 1.0)


static func simulate_month(world: WorldState) -> void:
	var total_pop: float = 0.0
	for ps: SettlementState in world.settlements:
		total_pop += ps.population
	var pop_cap: int = int(world.settings.get("population_limit", 0))
	var growth_factor: float = population_limit_factor_for(total_pop, pop_cap)
	# 1. Needs, class moods, and overall satisfaction. Realm-level terms
	# (government, ruler traits, laws, war) are computed once per realm and
	# shared by all of its settlements.
	var civ_ctx: Dictionary = {}
	for c: CivilizationState in world.civs:
		if c.alive:
			civ_ctx[c.id] = _needs_civ_context(world, c)
	# Collect active settlements once. Independent settlements can run their
	# needs and demography updates on worker threads; jobs never share writes
	# and use no random numbers, so results match sequential execution.
	var active: Array = []
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		active.append(s)
	if use_threads and active.size() >= 4 and Pool.threads_available():
		var _tl: int = Time.get_ticks_usec() if Prof.enabled else 0
		_run_parallel_life(world, active, civ_ctx, growth_factor)
		if Prof.enabled: Prof.add("pop.life_parallel", _tl)
	else:
		var _tn: int = Time.get_ticks_usec() if Prof.enabled else 0
		for s: SettlementState in active:
			var civ: CivilizationState = world.civ(s.civ_id)
			_update_needs(world, civ, s, civ_ctx.get(civ.id, {}) as Dictionary)
		if Prof.enabled: Prof.add("pop.needs", _tn)
		# 2. Births, deaths, aging.
		var _td: int = Time.get_ticks_usec() if Prof.enabled else 0
		for s: SettlementState in active:
			var civ: CivilizationState = world.civ(s.civ_id)
			var ctx: Dictionary = civ_ctx.get(civ.id, {}) as Dictionary
			var hint: int = (1 if bool(ctx.get("at_war", false)) else 0) if not ctx.is_empty() else -1
			_demography_month(world, civ, s, growth_factor, hint)
		if Prof.enabled: Prof.add("pop.demography", _td)
	# 3. Migration between connected settlements.
	if world.tick_count % int(MIGRATION["check_every_ticks"]) == 0:
		var _tm: int = Time.get_ticks_usec() if Prof.enabled else 0
		_migration_step(world)
		if Prof.enabled: Prof.add("pop.migration", _tm)


static func _run_parallel_life(world: WorldState, active: Array, ctx: Dictionary, growth_factor: float) -> void:
	_w_world = world
	_w_active = active
	_w_ctx = ctx
	_w_growth = growth_factor
	Pool.run_chunks(Callable(PopulationSim, "_pop_chunk_job"), active.size())
	_w_active = []
	_w_ctx = {}


static func _pop_chunk_job(chunk: int, tasks: int) -> void:
	var w: WorldState = _w_world
	var count: int = _w_active.size()
	var start: int = (count * chunk) / tasks
	var end: int = (count * (chunk + 1)) / tasks
	for index: int in range(start, end):
		var s: SettlementState = _w_active[index]
		var civ: CivilizationState = w.civ(s.civ_id)
		var ctx: Dictionary = _w_ctx.get(civ.id, {}) as Dictionary
		_update_needs(w, civ, s, ctx)
		var hint: int = (1 if bool(ctx.get("at_war", false)) else 0) if not ctx.is_empty() else -1
		_demography_month(w, civ, s, _w_growth, hint)


static func _civ_at_war(world: WorldState, cid: int) -> bool:
	for w: WarState in world.wars:
		if w.active and (w.attacker == cid or w.defender == cid):
			return true
	return false


static func _needs_civ_context(world: WorldState, civ: CivilizationState) -> Dictionary:
	# Realm-level satisfaction terms that are identical for every settlement of
	# a realm this month. Values are stored separately so the per-class
	# arithmetic below keeps the exact original operation order.
	var gov: Dictionary = civ.government_def()
	var gmods: Dictionary = gov.get("modifiers", {})
	var lower_gov: float = float(gmods.get("lower_satisfaction", 0.0))
	var tax_pressure: float = maxf(0.0, civ.tax_rate - 0.17)
	var ruler_just: float = 0.0
	var ruler_greed: float = 0.0
	if civ.ruler != null:
		if civ.ruler.traits.has("just"):
			ruler_just = 0.035
		if civ.ruler.traits.has("greedy"):
			ruler_greed = 0.03
	var law_classes: Array = []
	var active_laws: Array[String] = []
	for lid: String in civ.laws:
		if bool(civ.laws[lid]):
			active_laws.append(lid)
			law_classes.append(GameData.laws.get(lid, {}).get("classes", {}))
	var lower_bonus: float = lower_gov + ruler_just - ruler_greed
	var merchant_sat: float = float(gmods.get("merchant_satisfaction", 0.0))
	var scholar_sat: float = float(gmods.get("scholar_satisfaction", 0.0))
	var landowner_sat: float = float(gmods.get("landowner_satisfaction", 0.0))
	var land_reform: bool = civ.has_law("land_reform")
	var commerce_bonus: bool = civ.modifier("commerce") > 0.15
	var research_bonus: bool = civ.modifier("research_rate") > 0.15
	var stability_legit: float = (civ.stability - 0.5) * 0.16 + (civ.legitimacy - 0.5) * 0.1
	var class_terms: Dictionary = {}
	for class_id: String in GameData.CLASS_IDS:
		var terms: PackedFloat64Array = PackedFloat64Array()
		if class_id in ["farmers", "laborers", "artisans"]:
			terms.append(lower_bonus)
		elif class_id == "merchants":
			terms.append(merchant_sat)
		elif class_id == "scholars":
			terms.append(scholar_sat)
		elif class_id == "landowners":
			terms.append(landowner_sat)
		for cls: Variant in law_classes:
			terms.append(float((cls as Dictionary).get(class_id, 0.0)))
		var sensitivity: float = float(GameData.CLASS_SENSITIVITY.get(class_id, 0.8))
		terms.append(-tax_pressure * sensitivity * 2.1)
		terms.append(-civ.war_exhaustion * (0.22 if class_id in ["laborers", "farmers"] else 0.14))
		terms.append(stability_legit)
		if class_id == "landowners" and land_reform:
			terms.append(-0.04)
		if class_id == "merchants" and commerce_bonus:
			terms.append(0.03)
		if class_id == "scholars" and research_bonus:
			terms.append(0.03)
		class_terms[class_id] = terms
	return {
		"at_war": _civ_at_war(world, civ.id),
		"lower_bonus": lower_bonus,
		"merchant_sat": merchant_sat,
		"scholar_sat": scholar_sat,
		"landowner_sat": landowner_sat,
		"tax_pressure": tax_pressure,
		"law_classes": law_classes,
		"active_laws": active_laws,
		"land_reform": land_reform,
		"commerce_bonus": commerce_bonus,
		"research_bonus": research_bonus,
		"class_terms": class_terms,
	}


static func _update_needs(world: WorldState, civ: CivilizationState, s: SettlementState, civ_ctx: Dictionary = {}) -> void:
	if civ_ctx.is_empty():
		civ_ctx = _needs_civ_context(world, civ)
	var services: Dictionary = s.services
	var unemployment: float = s.unemployment
	var wealth_per_capita: float = s.wealth / maxf(s.population, 1.0)
	var production_per_capita: float = s.production_value / maxf(s.population, 1.0)
	var prosperity: float = clampf(0.2 + log(1.0 + wealth_per_capita * 16.0 + production_per_capita * 4.0) * 0.16, 0.0, 1.0)
	if s.tier == "Town" or s.tier == "City" or s.tier == "Metropolis":
		prosperity = minf(1.0, prosperity + 0.05)
	# Real wages and poverty move household prosperity directly.
	if s.real_wage > 0.0:
		prosperity = clampf(prosperity + clampf((s.real_wage - 1.0) * 0.025, -0.025, 0.025), 0.0, 1.0)
	prosperity = clampf(prosperity - s.poverty_rate * 0.025, 0.0, 1.0)
	var at_war: bool = bool(civ_ctx["at_war"])
	var order: float = float(services.get("order", 0.4))
	var security: float = 0.36 + civ.stability * 0.28 + order * 0.22
	security -= civ.war_exhaustion * 0.16
	if at_war:
		security -= 0.1
	security -= civ.unrest * 0.15
	security = clampf(security, 0.0, 1.0)
	var employment: float = clampf(1.0 - unemployment * 1.35, 0.0, 1.0)
	if s.jobs_total <= 0.0:
		employment = 0.12
	var community: float = clampf(0.28 + civ.stability * 0.38 + order * 0.2 + civ.legitimacy * 0.14, 0.0, 1.0)
	var needs: Dictionary = s.needs
	if needs.is_empty():
		needs = {}
	needs["food"] = clampf(s.last_food_ratio, 0.0, 1.0)
	needs["water"] = clampf(float(services.get("water", 0.6)), 0.0, 1.0)
	needs["housing"] = clampf(float(services.get("housing_ratio", 0.8)), 0.0, 1.0)
	needs["clothing"] = clampf(s.last_clothing_ratio, 0.0, 1.0)
	needs["comfort"] = clampf(float(needs.get("comfort", 0.5)), 0.0, 1.0)
	needs["health"] = clampf(float(services.get("health", 0.5)), 0.0, 1.0)
	needs["education"] = clampf(float(services.get("education", 0.3)), 0.0, 1.0)
	needs["security"] = security
	needs["employment"] = employment
	needs["prosperity"] = prosperity
	needs["community"] = community
	s.needs = needs
	var base: float = 0.0
	for key: String in NEED_WEIGHTS:
		base += float(NEED_WEIGHTS[key]) * float(needs.get(key, 0.5))
	# Class-specific political and economic feelings. Realm terms are cached
	# as ordered addition lists so every floating-point step stays identical.
	var class_terms: Dictionary = civ_ctx["class_terms"]
	var total_sat: float = 0.0
	var total_share: float = 0.0
	for class_id: String in GameData.CLASS_IDS:
		var share: float = float(s.classes.get(class_id, 0.0))
		if share <= 0.0001:
			continue
		var csat: float = base
		var terms: PackedFloat64Array = class_terms[class_id]
		for ti: int in range(terms.size()):
			csat += terms[ti]
		# Class feelings about wages, poverty and inequality.
		if s.real_wage > 0.0:
			csat += clampf((s.real_wage - 1.0) * 0.02, -0.02, 0.02)
		match class_id:
			"laborers":
				csat -= maxf(0.0, s.gini - 0.35) * 0.08 + maxf(0.0, s.poverty_rate - 0.3) * 0.05
			"farmers":
				csat -= maxf(0.0, s.gini - 0.4) * 0.04 + maxf(0.0, s.poverty_rate - 0.4) * 0.03
			"artisans":
				csat -= maxf(0.0, s.poverty_rate - 0.4) * 0.03
			"merchants":
				csat += clampf((s.profit / maxf(s.production_value, 1.0)) * 0.04, -0.02, 0.02)
			"landowners":
				csat += maxf(0.0, s.gini - 0.35) * 0.02
		csat = clampf(csat, 0.0, 1.0)
		s.class_satisfaction[class_id] = csat
		total_sat += csat * share
		total_share += share
	if total_share <= 0.0:
		s.satisfaction = clampf(base, 0.0, 1.0)
	else:
		s.satisfaction = clampf(total_sat / total_share, 0.0, 1.0)
	s.unrest = clampf(s.unrest * 0.94 + maxf(0.0, 0.38 - s.satisfaction) * 0.12, 0.0, 1.0)


static func _demography_month(world: WorldState, civ: CivilizationState, s: SettlementState, growth_factor: float = 1.0, at_war_hint: int = -1) -> void:
	var d: Dictionary = DEMOGRAPHY
	var children: float = float(s.cohorts.get("children", s.population * float(d["cohort_children"])))
	var adults: float = float(s.cohorts.get("adults", s.population * float(d["cohort_adults"])))
	var elders: float = float(s.cohorts.get("elders", s.population * float(d["cohort_elders"])))
	var needs: Dictionary = s.needs
	var food: float = float(needs.get("food", 0.8))
	var housing: float = float(needs.get("housing", 0.8))
	var health: float = float(needs.get("health", 0.5))
	var prosperity: float = float(needs.get("prosperity", 0.5))
	var community: float = float(needs.get("community", 0.5))
	var at_war: bool = _civ_at_war(world, civ.id) if at_war_hint < 0 else at_war_hint == 1
	# Births respond to food, housing, health, and hope. Fertility drops steeply
	# when food is short, so populations settle near what their land can feed
	# instead of growing into permanent famine.
	var crowd_pressure: float = crowd_pressure_for(s.population, s.housing_cap)
	var fertility: float = fertility_for(food, housing, health, s.satisfaction, prosperity, community, crowd_pressure, at_war, s.epidemic_months > 0, s.epidemic_severity, growth_factor)
	var births: float = births_for(adults, fertility)
	# Mortality rises with hunger, bad water, epidemic, crowding, and war.
	var mortality: float = mortality_for(food, float(needs.get("water", 0.7)), health, crowd_pressure, at_war, s.epidemic_months > 0, s.epidemic_severity)
	var deaths_children: float = children * float(d["death_children"]) * mortality
	var deaths_adults: float = adults * float(d["death_adults"]) * mortality
	var deaths_elders: float = elders * float(d["death_elders"]) * mortality
	var child_to_adult: float = children / float(d["child_years"])
	var adult_to_elder: float = adults / float(d["adult_years"])
	children = maxf(0.0, children + births - deaths_children - child_to_adult)
	adults = maxf(0.0, adults + child_to_adult - deaths_adults - adult_to_elder)
	elders = maxf(0.0, elders + adult_to_elder - deaths_elders)
	s.cohorts["children"] = children
	s.cohorts["adults"] = adults
	s.cohorts["elders"] = elders
	s.population = maxf(0.0, children + adults + elders)
	s.tier = s.tier_for_population(s.population)
	# Keep class shares consistent even if population collapses quickly.
	if s.population > 1.0:
		_normalize_classes_in_place(s.classes)


static func _migration_step(world: WorldState) -> void:
	var m: Dictionary = MIGRATION
	var active: Array[SettlementState] = []
	for s: SettlementState in world.settlements:
		if s.population >= float(m["min_population"]):
			var civ: CivilizationState = world.civ(s.civ_id)
			if civ != null and civ.alive:
				active.append(s)
	if active.size() < 2:
		return
	# Cache per-settlement and per-realm facts once; the nested destination
	# scan otherwise repeats coastal checks, realm lookups and war scans.
	var count: int = active.size()
	var civs: Array = []
	var coastal: PackedByteArray = PackedByteArray()
	coastal.resize(count)
	var open_borders: Dictionary = {}
	var sea_range: Dictionary = {}
	var rx: PackedFloat64Array = PackedFloat64Array()
	var ry: PackedFloat64Array = PackedFloat64Array()
	var rax: PackedFloat64Array = PackedFloat64Array()
	var rvalid: PackedByteArray = PackedByteArray()
	rx.resize(count)
	ry.resize(count)
	rax.resize(count)
	rvalid.resize(count)
	var attractiveness: PackedFloat64Array = PackedFloat64Array()
	attractiveness.resize(count)
	var war_pairs: Dictionary = {}
	for w: WarState in world.wars:
		if w.active:
			war_pairs[w.attacker * 100000 + w.defender] = true
			war_pairs[w.defender * 100000 + w.attacker] = true
	for i: int in range(count):
		var s: SettlementState = active[i]
		var civ: CivilizationState = world.civ(s.civ_id)
		civs.append(civ)
		var cid: int = s.civ_id
		if not open_borders.has(cid):
			open_borders[cid] = civ.has_law("open_borders")
		if not sea_range.has(cid):
			sea_range[cid] = Effects.sea_trade_range(civ)
		var reg: RegionState = world.region(s.region_id)
		if reg != null:
			rvalid[i] = 1
			rx[i] = float(reg.x)
			ry[i] = float(reg.y)
			rax[i] = float(reg.x) + 0.5 * float(reg.y & 1)
		var is_c: bool = world.is_coastal(s.region_id)
		coastal[i] = 1 if is_c else 0
		var food: float = float(s.needs.get("food", 1.0))
		var employment: float = float(s.needs.get("employment", 0.7))
		var prosperity: float = float(s.needs.get("prosperity", 0.4))
		attractiveness[i] = clampf(migration_attractiveness_for(s.satisfaction, food, employment, prosperity, s.population / maxf(s.housing_cap, 1.0), s.epidemic_months > 0, is_c, civ.war_exhaustion) + PlanetSim.migration_quality(world, s), 0.0, 1.0)
	for i: int in range(count):
		var src: SettlementState = active[i]
		var food: float = float(src.needs.get("food", 1.0))
		if src.satisfaction >= float(m["satisfaction_floor"]) and food >= float(m["food_floor"]):
			src.migration_out = maxf(0.0, src.migration_out - src.population * float(m["recovery"]))
			continue
		var push: float = migration_push_for(src.satisfaction, food)
		if push <= float(m["push_min"]):
			continue
		var src_civ: CivilizationState = civs[i]
		var src_open: bool = bool(open_borders.get(src.civ_id, false))
		var src_sea_range: float = float(sea_range.get(src.civ_id, 0.0))
		var src_attr: float = attractiveness[i]
		# Choose best reachable destination.
		var best_idx: int = -1
		var best_score: float = -999.0
		var best_foreign: bool = false
		for j: int in range(count):
			if j == i:
				continue
			var dst: SettlementState = active[j]
			var dst_civ: CivilizationState = civs[j]
			if dst_civ == null:
				continue
			var same_civ: bool = dst.civ_id == src.civ_id
			var dist: float = 9999.0
			if rvalid[i] != 0 and rvalid[j] != 0:
				var dx: float = rax[i] - rax[j]
				var dy: float = (ry[i] - ry[j]) * 0.8660254
				dist = sqrt(dx * dx + dy * dy)
			if same_civ:
				# Internal migration can follow roads or coastal sea lanes.
				var connected: bool = world.land_distance(src.region_id, dst.region_id, 12) >= 0
				if not connected and coastal[i] != 0 and coastal[j] != 0:
					connected = src_sea_range > 0.0 and dist <= src_sea_range
				if not connected:
					continue
			else:
				if war_pairs.has(src.civ_id * 100000 + dst.civ_id) or src_civ.embargoes.has(dst.civ_id) or dst_civ.embargoes.has(src.civ_id):
					continue
				if not (bool(open_borders.get(dst.civ_id, false)) or (bool((src_civ.treaties.get(str(dst.civ_id), {}) as Dictionary).get("trade", false)) and src_open)):
					continue
				if dist > float(m["foreign_max_distance"]):
					continue
				if attractiveness[j] < src_attr + float(m["foreign_gain"]):
					continue
			var score: float = attractiveness[j] - dist * float(m["distance_penalty"])
			if score > best_score:
				best_score = score
				best_idx = j
				best_foreign = not same_civ
		if best_idx < 0:
			continue
		var best_dest: SettlementState = active[best_idx]
		if attractiveness[best_idx] <= src_attr + float(m["same_gain"]):
			continue
		var moving: float = src.population * push
		if best_foreign:
			moving *= float(m["foreign_share"])
		moving = minf(moving, src.population * float(m["move_cap"]))
		moving = minf(moving, maxf(0.0, src.population - float(m["min_remaining"])))
		if moving < float(m["min_move"]):
			continue
		# Move people in proportion to each age cohort.
		var share: float = moving / maxf(src.population, 1.0)
		for cohort: String in ["children", "adults", "elders"]:
			var amount: float = float(src.cohorts.get(cohort, 0.0)) * share
			src.cohorts[cohort] = maxf(0.0, float(src.cohorts.get(cohort, 0.0)) - amount)
			best_dest.cohorts[cohort] = float(best_dest.cohorts.get(cohort, 0.0)) + amount
		src.population = maxf(0.0, src.population - moving)
		best_dest.population += moving
		src.migration_out += moving
		best_dest.migration_in += moving
		best_dest.needs["food"] = float(best_dest.needs.get("food", 1.0))


static func annual_step(world: WorldState) -> void:
	# Recompute social structure from the real job mix, then aggregate for civs.
	var class_ids: Array = GameData.CLASS_IDS
	var acc_classes: Array = []
	acc_classes.resize(world.civs.size())
	var acc_sat: Array = []
	acc_sat.resize(world.civs.size())
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		var ca: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		var sa: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		acc_classes[c.id] = ca
		acc_sat[c.id] = sa
	var civ_pop: Dictionary = {}
	var era_techs_by_civ: Dictionary = {}
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		_update_class_structure(world, civ, s)
		civ_pop[civ.id] = float(civ_pop.get(civ.id, 0.0)) + s.population
		var s_classes: Dictionary = s.classes
		var s_sat: Dictionary = s.class_satisfaction
		var ca: Array = acc_classes[civ.id]
		var sa: Array = acc_sat[civ.id]
		var spop: float = s.population
		for i: int in range(class_ids.size()):
			var cid: String = class_ids[i]
			var sv: float = float(s_classes.get(cid, 0.0))
			ca[i] = float(ca[i]) + sv * spop
			sa[i] = float(sa[i]) + float(s_sat.get(cid, 0.5)) * spop * sv
		# Life expectancy lives in services for display.
		var reg: RegionState = world.region(s.region_id)
		var health: float = float(s.services.get("health", 0.5))
		var food: float = s.last_food_ratio
		var pollution: float = reg.pollution if reg != null else 0.0
		var era_techs: int = int(era_techs_by_civ.get(civ.id, -1))
		if era_techs < 0:
			era_techs = 0
			for txt: String in LIFE_TECHS:
				if civ.has_tech(txt):
					era_techs += 1
			era_techs_by_civ[civ.id] = era_techs
		s.services["life_expectancy"] = life_expectancy_for(health, food, float(s.services.get("education", 0.3)), pollution, era_techs)
		# Migration waves get a causal chronicle entry once a year.
		if s.population > 80.0 and s.migration_out / maxf(s.population, 1.0) > 0.035 and world.year - s.last_migration_event_year > 2:
			s.last_migration_event_year = world.year
			var causes: Array[String] = []
			var cause_ids: Array[int] = []
			if s.last_food_crisis_event > 0:
				cause_ids.append(s.last_food_crisis_event)
			if s.satisfaction < 0.45:
				causes.append("Household satisfaction fell to %d%%." % int(round(s.satisfaction * 100.0)))
			if s.last_food_ratio < 0.85:
				causes.append("Food security dropped to %d%%." % int(round(s.last_food_ratio * 100.0)))
			if reg != null and reg.anomaly != "":
				causes.append("%s worsened living conditions." % reg.anomaly_display())
			if causes.is_empty():
				causes.append("Households sought better wages and prospects elsewhere.")
			world.record_event("migration", "Families leave %s" % s.name, "Roughly %d people left %s this year in search of better prospects." % [int(round(s.migration_out)), s.name], 2, {
				"region_id": s.region_id, "settlement_id": s.id, "civ_ids": [civ.id],
				"causes": causes, "cause_ids": cause_ids,
				"immediate": "The settlement lost %d people, easing pressure on housing and stores." % int(round(s.migration_out)),
				"location": s.name, "icon": "road"
			})
		s.migration_in = 0.0
		s.migration_out = 0.0
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		var c_classes: Dictionary = c.classes
		var c_sat: Dictionary = c.class_satisfaction
		var ca: Array = acc_classes[c.id]
		var sa: Array = acc_sat[c.id]
		for i: int in range(class_ids.size()):
			var cid: String = class_ids[i]
			c_classes[cid] = float(ca[i])
			c_sat[cid] = float(sa[i])
		var pop: float = maxf(1.0, float(civ_pop.get(c.id, 1.0)))
		var total_share: float = 0.0
		for cid: String in class_ids:
			var share: float = float(c_classes.get(cid, 0.0)) / pop
			c_classes[cid] = share
			var cs: float = float(c_sat.get(cid, 0.0)) / pop
			c_sat[cid] = cs / maxf(share, 0.0001) if share > 0.0001 else 0.5
			total_share += share
		if total_share > 0.0001:
			for cid: String in class_ids:
				c_classes[cid] = float(c_classes.get(cid, 0.0)) / total_share


static func _update_class_structure(world: WorldState, civ: CivilizationState, s: SettlementState) -> void:
	var mix: Array = world.settlement_plan(s)["job_mix"]
	var farm_jobs: float = float(mix[0])
	var extract_jobs: float = float(mix[1])
	var industry_jobs: float = float(mix[2])
	var trade_jobs: float = float(mix[3])
	var scholar_jobs: float = float(mix[4])
	var admin_jobs: float = float(mix[5])
	var total_jobs: float = maxf(1.0, farm_jobs + extract_jobs + industry_jobs + trade_jobs + scholar_jobs + admin_jobs)
	var unemployed_people: float = maxf(0.0, s.workforce - s.jobs_total)
	var effective_total: float = total_jobs + unemployed_people
	var landowner_share: float = 0.045 if civ.has_law("land_reform") else 0.075
	var working_total: float = maxf(0.05, 1.0 - landowner_share)
	var d_farmers: float = (farm_jobs / effective_total) * working_total
	var d_laborers: float = ((extract_jobs + unemployed_people) / effective_total) * working_total
	var d_artisans: float = (industry_jobs / effective_total) * working_total
	var d_merchants: float = (trade_jobs * 1.8 / effective_total) * working_total
	var d_scholars: float = ((scholar_jobs + float(s.buildings.get("library", 0)) * 3.0) / effective_total) * working_total
	var d_officials: float = ((admin_jobs + 1.5) / effective_total) * working_total
	var cls: Dictionary = s.classes
	var v_farmers: float = float(cls.get("farmers", float(CLASS_BASE_SHARES.get("farmers", 0.1))))
	var v_laborers: float = float(cls.get("laborers", float(CLASS_BASE_SHARES.get("laborers", 0.1))))
	var v_artisans: float = float(cls.get("artisans", float(CLASS_BASE_SHARES.get("artisans", 0.1))))
	var v_merchants: float = float(cls.get("merchants", float(CLASS_BASE_SHARES.get("merchants", 0.1))))
	var v_scholars: float = float(cls.get("scholars", float(CLASS_BASE_SHARES.get("scholars", 0.1))))
	var v_officials: float = float(cls.get("officials", float(CLASS_BASE_SHARES.get("officials", 0.1))))
	var v_landowners: float = float(cls.get("landowners", float(CLASS_BASE_SHARES.get("landowners", 0.1))))
	v_farmers = maxf(0.0001, v_farmers + (d_farmers - v_farmers) * 0.22)
	v_laborers = maxf(0.0001, v_laborers + (d_laborers - v_laborers) * 0.22)
	v_artisans = maxf(0.0001, v_artisans + (d_artisans - v_artisans) * 0.22)
	v_merchants = maxf(0.0001, v_merchants + (d_merchants - v_merchants) * 0.22)
	v_scholars = maxf(0.0001, v_scholars + (d_scholars - v_scholars) * 0.22)
	v_officials = maxf(0.0001, v_officials + (d_officials - v_officials) * 0.22)
	v_landowners = maxf(0.0001, v_landowners + (landowner_share - v_landowners) * 0.22)
	var total: float = v_farmers
	total += v_laborers
	total += v_artisans
	total += v_merchants
	total += v_scholars
	total += v_officials
	total += v_landowners
	if total <= 0.0:
		s.classes = CLASS_BASE_SHARES.duplicate()
		return
	s.classes = {
		"farmers": v_farmers / total,
		"laborers": v_laborers / total,
		"artisans": v_artisans / total,
		"merchants": v_merchants / total,
		"scholars": v_scholars / total,
		"officials": v_officials / total,
		"landowners": v_landowners / total,
	}


static func _normalize_classes_in_place(classes: Dictionary) -> void:
	var total: float = 0.0
	for cid: String in GameData.CLASS_IDS:
		var v: float = maxf(0.0001, float(classes.get(cid, 0.0001)))
		classes[cid] = v
		total += v
	if total <= 0.0:
		classes.clear()
		for cid: String in GameData.CLASS_IDS:
			classes[cid] = float(CLASS_BASE_SHARES.get(cid, 0.1))
		return
	for cid: String in GameData.CLASS_IDS:
		classes[cid] = float(classes[cid]) / total
