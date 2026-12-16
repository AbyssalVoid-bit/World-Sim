class_name PopulationSim
extends RefCounted
## Demography, household needs, social classes, satisfaction, and migration.
## Population is tracked as age cohorts and social classes, not a single number.

const NEED_WEIGHTS: Dictionary = {
	"food": 0.25, "water": 0.10, "housing": 0.12, "clothing": 0.05,
	"comfort": 0.04, "health": 0.09, "education": 0.05, "security": 0.08,
	"employment": 0.09, "prosperity": 0.07, "community": 0.06
}
const CLASS_BASE_SHARES: Dictionary = {"farmers": 0.37, "laborers": 0.23, "artisans": 0.16, "merchants": 0.07, "scholars": 0.04, "officials": 0.05, "landowners": 0.08}


static func simulate_month(world: WorldState) -> void:
	var total_pop: float = 0.0
	for ps: SettlementState in world.settlements:
		total_pop += ps.population
	var pop_cap: int = int(world.settings.get("population_limit", 0))
	var growth_factor: float = 1.0
	if pop_cap > 0 and total_pop > float(pop_cap):
		growth_factor = clampf(1.0 - (total_pop - float(pop_cap)) / float(pop_cap) * 4.0, 0.03, 1.0)
	# 1. Needs, class moods, and overall satisfaction.
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		_update_needs(world, civ, s)
	# 2. Births, deaths, aging.
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		_demography_month(world, civ, s, growth_factor)
	# 3. Migration between connected settlements.
	if world.tick_count % 2 == 0:
		_migration_step(world)


static func _civ_at_war(world: WorldState, cid: int) -> bool:
	for w: WarState in world.wars:
		if w.active and (w.attacker == cid or w.defender == cid):
			return true
	return false


static func _update_needs(world: WorldState, civ: CivilizationState, s: SettlementState) -> void:
	var services: Dictionary = s.services
	var unemployment: float = s.unemployment
	var wealth_per_capita: float = s.wealth / maxf(s.population, 1.0)
	var production_per_capita: float = s.production_value / maxf(s.population, 1.0)
	var prosperity: float = clampf(0.2 + log(1.0 + wealth_per_capita * 16.0 + production_per_capita * 4.0) * 0.16, 0.0, 1.0)
	if s.tier == "Town" or s.tier == "City" or s.tier == "Metropolis":
		prosperity = minf(1.0, prosperity + 0.05)
	var at_war: bool = _civ_at_war(world, civ.id)
	var security: float = 0.36 + civ.stability * 0.28 + float(services.get("order", 0.4)) * 0.22
	security -= civ.war_exhaustion * 0.16
	if at_war:
		security -= 0.1
	security -= civ.unrest * 0.15
	security = clampf(security, 0.0, 1.0)
	var employment: float = clampf(1.0 - unemployment * 1.35, 0.0, 1.0)
	if s.jobs_total <= 0.0:
		employment = 0.12
	var community: float = clampf(0.28 + civ.stability * 0.38 + float(services.get("order", 0.4)) * 0.2 + civ.legitimacy * 0.14, 0.0, 1.0)
	var needs: Dictionary = {
		"food": clampf(s.last_food_ratio, 0.0, 1.0),
		"water": clampf(float(services.get("water", 0.6)), 0.0, 1.0),
		"housing": clampf(float(services.get("housing_ratio", 0.8)), 0.0, 1.0),
		"clothing": clampf(s.last_clothing_ratio, 0.0, 1.0),
		"comfort": clampf(float(s.needs.get("comfort", 0.5)), 0.0, 1.0),
		"health": clampf(float(services.get("health", 0.5)), 0.0, 1.0),
		"education": clampf(float(services.get("education", 0.3)), 0.0, 1.0),
		"security": security, "employment": employment, "prosperity": prosperity,
		"community": community
	}
	s.needs = needs
	var base: float = 0.0
	for key: String in NEED_WEIGHTS:
		base += float(NEED_WEIGHTS[key]) * float(needs.get(key, 0.5))
	# Class-specific political and economic feelings.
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
	var total_sat: float = 0.0
	var total_share: float = 0.0
	for class_id: String in GameData.CLASS_IDS:
		var share: float = float(s.classes.get(class_id, 0.0))
		if share <= 0.0001:
			continue
		var csat: float = base
		if class_id in ["farmers", "laborers", "artisans"]:
			csat += lower_gov + ruler_just - ruler_greed
		elif class_id == "merchants":
			csat += float(gmods.get("merchant_satisfaction", 0.0))
		elif class_id == "scholars":
			csat += float(gmods.get("scholar_satisfaction", 0.0))
		elif class_id == "landowners":
			csat += float(gmods.get("landowner_satisfaction", 0.0))
		# Laws: support and opposition by class.
		for lid: String in civ.laws:
			if bool(civ.laws[lid]):
				var cls: Dictionary = GameData.laws.get(lid, {}).get("classes", {})
				csat += float(cls.get(class_id, 0.0))
		# Taxes and war weigh differently on each group.
		var sensitivity: float = float(GameData.CLASS_SENSITIVITY.get(class_id, 0.8))
		csat -= tax_pressure * sensitivity * 2.1
		csat -= civ.war_exhaustion * (0.22 if class_id in ["laborers", "farmers"] else 0.14)
		csat += (civ.stability - 0.5) * 0.16 + (civ.legitimacy - 0.5) * 0.1
		if class_id == "landowners" and civ.has_law("land_reform"):
			csat -= 0.04
		if class_id == "merchants" and civ.modifier("commerce") > 0.15:
			csat += 0.03
		if class_id == "scholars" and civ.modifier("research_rate") > 0.15:
			csat += 0.03
		csat = clampf(csat, 0.0, 1.0)
		s.class_satisfaction[class_id] = csat
		total_sat += csat * share
		total_share += share
	if total_share <= 0.0:
		s.satisfaction = clampf(base, 0.0, 1.0)
	else:
		s.satisfaction = clampf(total_sat / total_share, 0.0, 1.0)
	s.unrest = clampf(s.unrest * 0.94 + maxf(0.0, 0.38 - s.satisfaction) * 0.12, 0.0, 1.0)


static func _demography_month(world: WorldState, civ: CivilizationState, s: SettlementState, growth_factor: float = 1.0) -> void:
	var children: float = float(s.cohorts.get("children", s.population * 0.29))
	var adults: float = float(s.cohorts.get("adults", s.population * 0.61))
	var elders: float = float(s.cohorts.get("elders", s.population * 0.10))
	var needs: Dictionary = s.needs
	var food: float = float(needs.get("food", 0.8))
	var housing: float = float(needs.get("housing", 0.8))
	var health: float = float(needs.get("health", 0.5))
	var prosperity: float = float(needs.get("prosperity", 0.5))
	var community: float = float(needs.get("community", 0.5))
	var at_war: bool = _civ_at_war(world, civ.id)
	# Births respond to food, housing, health, and hope. Fertility drops steeply
	# when food is short, so populations settle near what their land can feed
	# instead of growing into permanent famine.
	var crowd_pressure: float = clampf((s.population / maxf(s.housing_cap, 1.0) - 0.95) / 0.5, 0.0, 1.0)
	var fertility: float = 0.42 + 0.62 * food + 0.24 * housing + 0.22 * health + 0.2 * (s.satisfaction - 0.5) + 0.1 * prosperity + 0.08 * community
	fertility *= clampf((food - 0.68) / 0.32, 0.2, 1.0)
	fertility *= (1.0 - 0.35 * crowd_pressure)
	if at_war:
		fertility -= 0.15
	if s.epidemic_months > 0:
		fertility -= 0.25 * s.epidemic_severity
	fertility = clampf(fertility, 0.22, 1.65)
	fertility *= maxf(0.05, growth_factor)
	var births: float = adults * 0.0055 * fertility
	# Mortality rises with hunger, bad water, epidemic, crowding, and war.
	var hunger: float = maxf(0.0, 1.0 - food)
	var mortality: float = 1.0 + hunger * 4.0 + maxf(0.0, 0.55 - food) * 2.2
	mortality += maxf(0.0, 0.85 - float(needs.get("water", 0.7))) * 0.5
	mortality += maxf(0.0, 0.5 - health) * 0.65
	mortality += crowd_pressure * 0.45
	if s.epidemic_months > 0:
		mortality += 0.8 + 1.5 * s.epidemic_severity
	if at_war:
		mortality += 0.1
	mortality = clampf(mortality, 0.75, 4.8)
	var deaths_children: float = children * 0.0033 * mortality
	var deaths_adults: float = adults * 0.0023 * mortality
	var deaths_elders: float = elders * 0.0108 * mortality
	var child_to_adult: float = children / 168.0
	var adult_to_elder: float = adults / 480.0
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
		s.classes = _normalized_classes(s.classes)


static func _migration_step(world: WorldState) -> void:
	var active: Array[SettlementState] = []
	for s: SettlementState in world.settlements:
		if s.population >= 40.0:
			var civ: CivilizationState = world.civ(s.civ_id)
			if civ != null and civ.alive:
				active.append(s)
	if active.size() < 2:
		return
	var attractiveness: Dictionary = {}
	for s: SettlementState in active:
		var civ: CivilizationState = world.civ(s.civ_id)
		var food: float = float(s.needs.get("food", 1.0))
		var employment: float = float(s.needs.get("employment", 0.7))
		var prosperity: float = float(s.needs.get("prosperity", 0.4))
		var attr: float = 0.48 * s.satisfaction + 0.24 * food + 0.14 * employment + 0.1 * prosperity
		var crowd: float = s.population / maxf(s.housing_cap, 1.0)
		if crowd > 1.0:
			attr -= (crowd - 1.0) * 0.22
		if s.epidemic_months > 0:
			attr -= 0.12
		attr += (0.04 if world.is_coastal(world.settlement(s.id).region_id) else 0.0)
		attr -= civ.war_exhaustion * 0.08
		attractiveness[s.id] = clampf(attr, 0.0, 1.0)
	for src: SettlementState in active:
		var food: float = float(src.needs.get("food", 1.0))
		if src.satisfaction >= 0.5 and food >= 0.72:
			src.migration_out = maxf(0.0, src.migration_out - src.population * 0.0006)
			continue
		var push: float = 0.0
		if src.satisfaction < 0.5:
			push += (0.5 - src.satisfaction) * 0.0075
		if food < 0.72:
			push += (0.72 - food) * 0.006
		push = clampf(push, 0.0, 0.009)
		if push <= 0.0003:
			continue
		var src_civ: CivilizationState = world.civ(src.civ_id)
		# Choose best reachable destination.
		var best_dest: SettlementState = null
		var best_score: float = -999.0
		var best_foreign: bool = false
		for dst: SettlementState in active:
			if dst.id == src.id:
				continue
			var dst_civ: CivilizationState = world.civ(dst.civ_id)
			if dst_civ == null:
				continue
			var same_civ: bool = dst.civ_id == src.civ_id
			var dist: float = world.hex_distance(src.region_id, dst.region_id)
			if same_civ:
				# Internal migration can follow roads or coastal sea lanes.
				var connected: bool = world.land_distance(src.region_id, dst.region_id, 12) >= 0
				if not connected and world.is_coastal(src.region_id) and world.is_coastal(dst.region_id):
					connected = Effects.sea_trade_range(src_civ) > 0.0 and dist <= Effects.sea_trade_range(src_civ)
				if not connected:
					continue
			else:
				if world.at_war(src.civ_id, dst.civ_id) or src_civ.embargoes.has(dst.civ_id) or dst_civ.embargoes.has(src.civ_id):
					continue
				if not (dst_civ.has_law("open_borders") or (src_civ.treaty_with(dst_civ.id, "trade") and src_civ.has_law("open_borders"))):
					continue
				if dist > 10.0:
					continue
				if float(attractiveness[dst.id]) < float(attractiveness[src.id]) + 0.16:
					continue
			var score: float = float(attractiveness[dst.id]) - dist * 0.012
			if score > best_score:
				best_score = score
				best_dest = dst
				best_foreign = not same_civ
		if best_dest == null:
			continue
		if float(attractiveness[best_dest.id]) <= float(attractiveness[src.id]) + 0.02:
			continue
		var moving: float = src.population * push
		if best_foreign:
			moving *= 0.35
		moving = minf(moving, src.population * 0.012)
		moving = minf(moving, maxf(0.0, src.population - 30.0))
		if moving < 0.5:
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
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		for k: String in GameData.CLASS_IDS:
			c.classes[k] = 0.0
			c.class_satisfaction[k] = 0.0
	var civ_pop: Dictionary = {}
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		_update_class_structure(civ, s)
		civ_pop[str(civ.id)] = float(civ_pop.get(str(civ.id), 0.0)) + s.population
		for cid: String in GameData.CLASS_IDS:
			civ.classes[cid] = float(civ.classes.get(cid, 0.0)) + float(s.classes.get(cid, 0.0)) * s.population
			civ.class_satisfaction[cid] = float(civ.class_satisfaction.get(cid, 0.0)) + float(s.class_satisfaction.get(cid, 0.5)) * s.population * float(s.classes.get(cid, 0.0))
		# Life expectancy lives in services for display.
		var health: float = float(s.services.get("health", 0.5))
		var food: float = s.last_food_ratio
		var pollution: float = world.region(s.region_id).pollution if world.region(s.region_id) != null else 0.0
		var era_bonus: float = 0.0
		for txt: String in ["sanitation", "anatomy", "germ_theory"]:
			if civ.has_tech(txt):
				era_bonus += 4.0
		var life: float = 27.0 + health * 28.0 + food * 10.0 + float(s.services.get("education", 0.3)) * 4.0 - pollution * 7.0 + era_bonus
		s.services["life_expectancy"] = clampf(life, 22.0, 84.0)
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
			if world.region(s.region_id) != null and world.region(s.region_id).anomaly != "":
				causes.append("%s worsened living conditions." % world.region(s.region_id).anomaly_display())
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
		var pop: float = maxf(1.0, float(civ_pop.get(str(c.id), 1.0)))
		var total_share: float = 0.0
		for cid: String in GameData.CLASS_IDS:
			c.classes[cid] = float(c.classes.get(cid, 0.0)) / pop
			var cs: float = float(c.class_satisfaction.get(cid, 0.0)) / pop
			var share: float = float(c.classes.get(cid, 0.0))
			c.class_satisfaction[cid] = cs / maxf(share, 0.0001) if share > 0.0001 else 0.5
			total_share += float(c.classes[cid])
		if total_share > 0.0001:
			for cid: String in GameData.CLASS_IDS:
				c.classes[cid] = float(c.classes.get(cid, 0.0)) / total_share


static func _update_class_structure(civ: CivilizationState, s: SettlementState) -> void:
	var farm_jobs: float = 0.0
	var extract_jobs: float = 0.0
	var industry_jobs: float = 0.0
	var trade_jobs: float = 0.0
	var scholar_jobs: float = 0.0
	var admin_jobs: float = 0.0
	for bid: String in s.buildings:
		var lvl: int = int(s.buildings[bid])
		var jobs: float = DevelopmentSim.building_jobs(bid, lvl)
		if bid in ["cropland", "market_garden", "orchard", "pasture"]:
			farm_jobs += jobs
		elif bid in ["lumber_camp", "quarry", "clay_pit", "iron_mine", "copper_mine", "coal_mine"]:
			extract_jobs += jobs
		elif bid == "market" or bid == "warehouse":
			trade_jobs += jobs
		elif bid in ["school", "library", "hospital"]:
			scholar_jobs += jobs * 0.55
			admin_jobs += jobs * 0.2
		elif bid == "council_hall":
			admin_jobs += jobs
		else:
			industry_jobs += jobs
	var total_jobs: float = maxf(1.0, farm_jobs + extract_jobs + industry_jobs + trade_jobs + scholar_jobs + admin_jobs)
	var unemployed_people: float = maxf(0.0, s.workforce - s.jobs_total)
	var effective_total: float = total_jobs + unemployed_people
	var landowner_share: float = 0.045 if civ.has_law("land_reform") else 0.075
	var working_total: float = maxf(0.05, 1.0 - landowner_share)
	var desired: Dictionary = {}
	desired["farmers"] = (farm_jobs / effective_total) * working_total
	desired["laborers"] = ((extract_jobs + unemployed_people) / effective_total) * working_total
	desired["artisans"] = (industry_jobs / effective_total) * working_total
	desired["merchants"] = (trade_jobs * 1.8 / effective_total) * working_total
	desired["scholars"] = ((scholar_jobs + float(s.buildings.get("library", 0)) * 3.0) / effective_total) * working_total
	desired["officials"] = ((admin_jobs + 1.5) / effective_total) * working_total
	desired["landowners"] = landowner_share
	# Blend toward the job structure so classes change gradually.
	for cid: String in GameData.CLASS_IDS:
		var current: float = float(s.classes.get(cid, float(CLASS_BASE_SHARES.get(cid, 0.1))))
		s.classes[cid] = current + (float(desired.get(cid, 0.0)) - current) * 0.22
	s.classes = _normalized_classes(s.classes)


static func _normalized_classes(classes: Dictionary) -> Dictionary:
	var total: float = 0.0
	var out: Dictionary = {}
	for cid: String in GameData.CLASS_IDS:
		var v: float = maxf(0.0001, float(classes.get(cid, 0.0001)))
		out[cid] = v
		total += v
	if total <= 0.0:
		return CLASS_BASE_SHARES.duplicate()
	for cid: String in GameData.CLASS_IDS:
		out[cid] = float(out[cid]) / total
	return out
