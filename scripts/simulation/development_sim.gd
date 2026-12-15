class_name DevelopmentSim
extends RefCounted
## Settlement services, housing, storage, workforce and building effectiveness.
## These values turn buildings and region geography into concrete capacities.

static func level_scale(level: int) -> float:
	return 1.0 + 0.45 * float(maxi(0, level - 1))


static func production_scale(level: int) -> float:
	return 1.0 + 0.55 * float(maxi(0, level - 1))


static func building_jobs(bid: String, level: int) -> float:
	var b: Dictionary = GameData.buildings.get(bid, {})
	return float(b.get("jobs", 0.0)) * (1.0 + 0.4 * float(maxi(0, level - 1)))


static func building_cost(world: WorldState, civ: CivilizationState, bid: String, next_level: int) -> Dictionary:
	var b: Dictionary = GameData.buildings.get(bid, {})
	var cost: Dictionary = b.get("cost", {})
	var mult: float = pow(1.6, float(maxi(0, next_level - 1)))
	if next_level > 2:
		mult *= 1.15
	var discount: float = clampf(Effects.mod(civ, "building_discount"), 0.0, 0.45)
	var goods: Dictionary = {}
	for gid: String in cost.get("goods", {}):
		goods[gid] = ceil(float(cost["goods"][gid]) * mult * (1.0 - discount))
	var gold: float = ceil(float(cost.get("gold", 0.0)) * mult * (1.0 - discount))
	return {"goods": goods, "gold": gold}


static func building_upkeep(bid: String, level: int) -> float:
	var b: Dictionary = GameData.buildings.get(bid, {})
	return float(b.get("upkeep", 0.0)) * (1.0 + 0.35 * float(maxi(0, level - 1)))


static func calculate_services(world: WorldState, s: SettlementState) -> Dictionary:
	var r: RegionState = world.region(s.region_id)
	var civ: CivilizationState = world.civ(s.civ_id)
	if r == null or civ == null:
		return {}
	if civ.modifiers.is_empty():
		Effects.refresh(civ)
	var mods: Dictionary = civ.modifiers
	var housing: float = 70.0
	var storage: float = 360.0
	var health_flat: float = 0.0
	var water_flat: float = 0.0
	var education_flat: float = 0.0
	var research_flat: float = 0.0
	var admin_flat: float = 0.0
	var commerce_flat: float = 0.0
	var order_flat: float = 0.0
	var legitimacy_flat: float = 0.0
	var plague_flat: float = 0.0
	for bid: String in s.buildings:
		var lvl: int = int(s.buildings[bid])
		if lvl <= 0:
			continue
		var bdef: Dictionary = GameData.buildings.get(bid, {})
		var eff: Dictionary = bdef.get("effects", {})
		var scale: float = level_scale(lvl)
		housing += float(eff.get("housing", 0.0)) * scale
		storage += float(eff.get("storage", 0.0)) * scale
		health_flat += float(eff.get("health", 0.0)) * scale
		water_flat += float(eff.get("water", 0.0)) * scale
		education_flat += float(eff.get("education", 0.0)) * scale
		research_flat += float(eff.get("research", 0.0)) * scale
		admin_flat += float(eff.get("admin", 0.0)) * scale
		commerce_flat += float(eff.get("commerce", 0.0)) * scale
		order_flat += float(eff.get("order", 0.0)) * scale
		legitimacy_flat += float(eff.get("legitimacy", 0.0)) * scale
		plague_flat += float(eff.get("plague_resistance", 0.0)) * scale
	# Water access
	var drought_hit: float = 0.0
	if r.anomaly == "drought":
		drought_hit = 0.34 * r.anomaly_severity * (1.0 - clampf(float(mods.get("drought_resistance", 0.0)), 0.0, 0.75) * 0.25)
	elif r.anomaly == "flood":
		drought_hit = -0.05 * r.anomaly_severity
	var water: float = clampf(r.water + water_flat + float(mods.get("water_efficiency", 0.0)) * 0.15 - drought_hit, 0.02, 1.25)
	# Housing pressure and public health
	var housing_ratio: float = clampf(housing / maxf(s.population, 1.0), 0.0, 1.5)
	var crowding_penalty: float = clampf((1.0 - housing_ratio) * 0.22, 0.0, 0.22)
	var health: float = 0.32 + health_flat + float(mods.get("health", 0.0)) + (water - 0.5) * 0.18
	health -= r.pollution * 0.28 + crowding_penalty
	if s.epidemic_months > 0:
		health -= 0.2 * s.epidemic_severity
	health += 0.06 * civ.stability
	health = clampf(health, 0.03, 1.0)
	var education: float = clampf(0.08 + education_flat + float(mods.get("education", 0.0)), 0.02, 1.0)
	var research: float = 0.35 + research_flat + s.population * 0.00045
	var commerce: float = clampf(1.0 + commerce_flat + float(mods.get("commerce", 0.0)), 0.5, 2.4)
	var order: float = clampf(0.38 + order_flat + civ.stability * 0.32 + float(mods.get("order", 0.0)) + civ.legitimacy * 0.12, 0.05, 1.0)
	var gov_factor: float = 1.0
	if s.governor != null:
		gov_factor = 0.84 + 0.16 * s.governor.skill("statecraft")
	var admin_efficiency: float = clampf(gov_factor * (1.0 + clampf(civ.legitimacy - 0.5, -0.3, 0.3) * 0.4), 0.55, 1.2)
	# Workforce and jobs
	s.workforce = maxf(0.0, float(s.cohorts.get("adults", 0.0)) * 0.68 * (1.0 + float(mods.get("workforce", 0.0))))
	var jobs: float = 0.0
	for bid: String in s.buildings:
		jobs += building_jobs(bid, int(s.buildings[bid]))
	s.jobs_total = jobs
	if s.workforce > 0.0:
		s.unemployment = clampf((s.workforce - jobs) / s.workforce, 0.0, 0.55)
	else:
		s.unemployment = 0.0
	s.housing_cap = housing
	s.storage_cap = maxf(120.0, storage * (1.0 + float(mods.get("storage", 0.0))))
	var services: Dictionary = {
		"water": water, "health": health, "education": education, "research": research,
		"commerce": commerce, "order": order, "admin": admin_flat,
		"legitimacy": legitimacy_flat, "admin_efficiency": admin_efficiency,
		"housing_ratio": housing_ratio, "plague_resistance": clampf(float(mods.get("plague_resistance", 0.0)) + plague_flat, 0.0, 0.9),
		"market_count": float(s.buildings.get("market", 0)),
		"drought_hit": drought_hit
	}
	s.services = services
	return services


static func update_civ_admin(world: WorldState, civ: CivilizationState) -> void:
	var total: float = 0.0
	var n: int = 0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s == null or s.civ_id != civ.id:
			continue
		total += float(s.services.get("admin", 0.0))
		n += 1
	civ.admin_capacity = (1.2 + 1.8 * float(n if n > 0 else 1) + total) * (1.0 + float(civ.modifiers.get("admin", 0.0)))
