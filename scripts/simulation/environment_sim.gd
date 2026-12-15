class_name EnvironmentSim
extends RefCounted
## Climate seasons, weather anomalies, natural disasters, epidemics, and slow
## environmental change (forests, soil, pollution, mineral depletion).


static func monthly_step(world: WorldState) -> void:
	# Anomaly countdown and recovery entries.
	for r: RegionState in world.regions:
		if r.disaster_cooldown > 0:
			r.disaster_cooldown -= 1
		if r.anomaly_months > 0:
			r.anomaly_months -= 1
			if r.anomaly_months == 0 and r.anomaly != "":
				var old_name: String = r.anomaly_display()
				var old_event: int = r.anomaly_event
				r.anomaly = ""
				r.anomaly_severity = 0.0
				if r.settlement_id >= 0:
					var s: SettlementState = world.settlement(r.settlement_id)
					if s != null:
						var civ: CivilizationState = world.civ(s.civ_id)
						world.record_event("environment", "%s eases in %s" % [old_name, s.name], "The %s has passed. Fields, wells, and roofs can be repaired." % old_name.to_lower(), 1, {
							"region_id": r.id, "settlement_id": s.id, "civ_ids": [s.civ_id] if civ != null else [],
							"causes": ["Weather patterns returned to their usual seasonal rhythm."], "cause_ids": [old_event] if old_event > 0 else [],
							"immediate": "Water access and harvests recover in the coming months.", "location": s.name, "icon": "cloud"
						})
				r.anomaly_event = 0
	for s: SettlementState in world.settlements:
		if s.epidemic_months > 0:
			s.epidemic_months -= 1
			if s.epidemic_months == 0:
				var civ: CivilizationState = world.civ(s.civ_id)
				world.record_event("environment", "Fever fades in %s" % s.name, "The epidemic in %s burns out after %d deaths in the capital's records." % [s.name, 0], 1, {
					"region_id": s.region_id, "settlement_id": s.id, "civ_ids": [s.civ_id] if civ != null else [],
					"causes": ["The outbreak ran out of susceptible households and healers contained it."],
					"cause_ids": [s.epidemic_event] if s.epidemic_event > 0 else [],
					"immediate": "Trade and daily life resume as fear subsides.", "location": s.name, "icon": "cloud"
				})
				s.epidemic_severity = 0.0
				s.epidemic_event = 0
	if world.month in [2, 5, 8, 11]:
		_quarterly_step(world)


static func _quarterly_step(world: WorldState) -> void:
	# Deterministic slow climate cycles: ~110-year temperature wave, ~95-year rain wave.
	var cycle_t: float = 0.55 * sin(TAU * float(world.year) / 110.0 + 0.8)
	var cycle_rain: float = 1.0 + 0.08 * sin(TAU * float(world.year) / 95.0 + 1.7)
	var season_idx: int = [0, 1, 2, 3][(world.month - 2) / 3]
	# season_idx from months 2,5,8,11 => spring, summer, autumn, winter.
	_update_season(world, season_idx, cycle_t, cycle_rain)
	_regenerate_environment(world)
	_trigger_disasters(world, season_idx, cycle_rain)
	_trigger_epidemics(world)
	# Settlement upkeep: drought and flood degrade infrastructure slowly.
	for s: SettlementState in world.settlements:
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		if r.anomaly == "flood":
			s.infrastructure = maxf(2.0, s.infrastructure - 3.5 * r.anomaly_severity)
		elif r.anomaly == "drought":
			s.infrastructure = maxf(2.0, s.infrastructure - 0.8 * r.anomaly_severity)


static func _update_season(world: WorldState, season_idx: int, cycle_t: float, cycle_rain: float) -> void:
	var season_temp: Array[float] = [0.25, 1.0, 0.05, -1.0]
	var season_rain: Array[float] = [1.18, 0.92, 1.0, 0.78]
	for r: RegionState in world.regions:
		if not r.land:
			continue
		var lat: float = absf((float(r.y) + 0.5) / float(world.height) * 2.0 - 1.0)
		var amp: float = 2.0 + 10.0 * lat
		var seasonal: float = season_temp[season_idx] * amp
		r.temp_current = r.temperature + cycle_t + seasonal
		var rain_mult: float = season_rain[season_idx]
		if r.temperature > 26.0 and season_idx == 1:
			rain_mult *= 0.72
		r.rain_current = maxf(0.0, r.rainfall / 12.0 * rain_mult * cycle_rain)


static func season_growth_factor(world: WorldState, region: RegionState) -> float:
	# Used by crop production: seasonal rhythm tempered by latitude/temperature.
	var season_idx: int = [0, 1, 2, 3][(clampi(world.month, 0, 11) - 2 + 12) % 12 / 3] if world.month in [2, 5, 6, 7, 8, 9, 10, 11] else -1
	var base: float = 1.0
	match clampi(world.month, 0, 11):
		11, 0, 1:
			base = 0.8
		2, 3, 4:
			base = 0.96
		5, 6, 7:
			base = 1.07
		8, 9, 10:
			base = 1.12
	if region.temperature > 22.0 and world.month in [11, 0, 1]:
		base = 0.96
	if region.temperature < 4.0:
		base *= 0.82
	return base


static func _regenerate_environment(world: WorldState) -> void:
	for r: RegionState in world.regions:
		if not r.land:
			continue
		var owner: CivilizationState = world.civ(r.owner) if r.owner >= 0 else null
		var forest_mod: float = owner.modifier("forest_recovery") if owner != null else 0.0
		var soil_mod: float = owner.modifier("soil_recovery") if owner != null else 0.0
		# Forest succession and stewardship.
		var growth: float = 0.032 + clampf(forest_mod, 0.0, 1.0) * 0.085
		r.forest = clampf(r.forest + (r.forest_climax - r.forest) * growth + 0.0015 * minf(1.0, r.forest_climax * 2.0), 0.01, 0.98)
		# Soil recovery is slow; floods deposit fresh silt.
		var soil_growth: float = 0.028 + clampf(soil_mod, 0.0, 1.0) * 0.08
		r.soil_health = clampf(r.soil_health + (1.0 - r.soil_health) * soil_growth + 0.0015, 0.3, 1.08)
		if r.anomaly == "flood":
			r.soil_health = minf(1.12, r.soil_health + 0.035)
		# Pollution breaks down and washes away slowly.
		var decay: float = 0.05 + (0.025 if r.rainfall > 1100.0 else 0.0)
		r.pollution = clampf(r.pollution * (1.0 - decay), 0.0, 1.0)


static func _trigger_disasters(world: WorldState, season_idx: int, cycle_rain: float) -> void:
	var rng: RandomNumberGenerator = world.rng("disasters")
	var volatility: float = clampf(float(world.settings.get("volatility", 1.0)), 0.5, 1.5)
	for s: SettlementState in world.settlements:
		if s.population < 30.0:
			continue
		var r: RegionState = world.region(s.region_id)
		if r == null or not r.land or r.anomaly_months > 0 or r.disaster_cooldown > 0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		_check_drought(world, r, s, civ, rng, season_idx, cycle_rain, volatility)
		if r.anomaly_months > 0:
			continue
		_check_flood(world, r, s, civ, rng, season_idx, cycle_rain, volatility)
		if r.anomaly_months > 0:
			continue
		_check_storm(world, r, s, civ, rng, season_idx, volatility)
		if r.anomaly_months > 0:
			continue
		_check_wildfire(world, r, s, civ, rng, season_idx, cycle_rain, volatility)
		if r.anomaly_months > 0:
			continue
		_check_earthquake(world, r, s, civ, rng, volatility)


static func _trigger_disaster(world: WorldState, r: RegionState, s: SettlementState, civ: CivilizationState, kind: String, severity: float, duration: int, title: String, text: String, causes: Array[String], immediate: String, icon: String) -> int:
	r.anomaly = kind
	r.anomaly_severity = clampf(severity, 0.1, 1.0)
	r.anomaly_months = maxi(1, duration)
	r.disaster_cooldown = 8
	var eid: int = world.record_event("disaster", title, text, 3 if severity >= 0.62 else 2, {
		"region_id": r.id, "settlement_id": s.id, "civ_ids": [civ.id] if civ != null else [],
		"causes": causes, "immediate": immediate, "location": s.name, "icon": icon
	})
	r.anomaly_event = eid
	return eid


static func _check_drought(world: WorldState, r: RegionState, s: SettlementState, civ: CivilizationState, rng: RandomNumberGenerator, season_idx: int, cycle_rain: float, volatility: float) -> void:
	var ddef: Dictionary = GameData.disasters.get("drought", {})
	var biomes: Array = ddef.get("biomes", [])
	if not biomes.has(r.biome):
		return
	var chance: float = float(ddef.get("base_chance", 0.007)) * volatility
	var aridity: float = 1.0
	if r.biome in ["desert", "savanna", "mediterranean"]:
		aridity = 1.55
	elif r.biome in ["grassland"]:
		aridity = 1.15
	elif r.biome in ["wetland"]:
		aridity = 0.3
	if r.river:
		aridity *= 0.65
	if r.rainfall < 650.0:
		aridity *= 1.25
	if cycle_rain < 0.98:
		aridity *= 1.2
	var seasonal: float = [1.15, 1.5, 1.0, 0.5][season_idx]
	var tech_mitigation: float = 1.0
	if civ != null:
		tech_mitigation = 1.0 - clampf(civ.modifier("drought_resistance"), 0.0, 0.6) * 0.35
	if rng.randf() > chance * aridity * seasonal * tech_mitigation:
		return
	var severity: float = rng.randf_range(float(ddef.get("min_severity", 0.35)), float(ddef.get("max_severity", 0.9)))
	severity = minf(1.0, severity * (1.0 + (0.12 if cycle_rain < 0.95 else 0.0)))
	var duration: int = rng.randi_range(int(ddef.get("min_duration", 6)), int(ddef.get("max_duration", 24)))
	var causes: Array[String] = ["Seasonal rains failed across the region (annual rainfall about %d mm)." % int(r.rainfall)]
	if r.rainfall < 700.0:
		causes.append("The region's dry climate left little margin in its wells and streams.")
	if cycle_rain < 0.98:
		causes.append("A decades-long dry phase of the climate cycle made rain less reliable.")
	var crop_drop: int = int(round(58.0 * severity * (1.0 - clampf(civ.modifier("drought_resistance") if civ != null else 0.0, 0.0, 0.75))))
	var eid: int = _trigger_disaster(world, r, s, civ, "drought", severity, duration,
		"%s grips %s" % [str(ddef.get("name", "Drought")), s.name],
		"Weeks of heat and failed rain have dried fields and lowered wells around %s. The drought is expected to last about %d months." % [s.name, duration],
		causes, "Crop yields may fall by up to %d%% while the drought lasts." % crop_drop, "sun")
	if rng.randf() < 0.55:
		s.add_history("Year %d — %s began." % [world.year, str(ddef.get("name", "Drought"))])
	if eid <= 0:
		r.anomaly_event = 0


static func _check_flood(world: WorldState, r: RegionState, s: SettlementState, civ: CivilizationState, rng: RandomNumberGenerator, season_idx: int, cycle_rain: float, volatility: float) -> void:
	var ddef: Dictionary = GameData.disasters.get("flood", {})
	var chance: float = float(ddef.get("base_chance", 0.006)) * volatility
	if not (r.river or r.biome == "wetland" or (r.elevation < 0.45 and world.is_coastal(r.id))):
		return
	var factor: float = 1.0
	if r.river:
		factor *= 1.7
	if r.biome == "wetland":
		factor *= 1.35
	if r.elevation > 0.55:
		factor *= 0.35
	factor *= [1.35, 1.15, 1.0, 0.6][season_idx] * cycle_rain
	if rng.randf() > chance * factor:
		return
	var severity: float = rng.randf_range(float(ddef.get("min_severity", 0.3)), float(ddef.get("max_severity", 0.8)))
	var duration: int = rng.randi_range(int(ddef.get("min_duration", 1)), int(ddef.get("max_duration", 3)))
	var causes: Array[String] = []
	if r.river:
		causes.append("The river beside %s overflowed after sustained heavy rain." % s.name)
	elif r.biome == "wetland":
		causes.append("Waterlogged ground could hold no more rain around %s." % s.name)
	else:
		causes.append("A coastal surge and heavy rain pushed water into %s." % s.name)
	if cycle_rain > 1.02:
		causes.append("A wet phase of the climate cycle added to the rainfall.")
	_trigger_disaster(world, r, s, civ, "flood", severity, duration,
		"Floodwaters sweep %s" % s.name,
		"Rivers and drains have overflowed through %s. Fields are under water and some roads are damaged." % s.name,
		causes, "Harvests fall and infrastructure suffers while the water remains.", "water")
	if duration > 0:
		s.add_history("Year %d — Floodwaters entered the settlement." % world.year)


static func _check_storm(world: WorldState, r: RegionState, s: SettlementState, civ: CivilizationState, rng: RandomNumberGenerator, season_idx: int, volatility: float) -> void:
	if not world.is_coastal(r.id):
		return
	var ddef: Dictionary = GameData.disasters.get("storm", {})
	var chance: float = float(ddef.get("base_chance", 0.008)) * volatility * [0.9, 1.15, 1.45, 0.8][season_idx]
	if rng.randf() > chance:
		return
	var severity: float = rng.randf_range(float(ddef.get("min_severity", 0.3)), float(ddef.get("max_severity", 0.85)))
	var duration: int = rng.randi_range(int(ddef.get("min_duration", 1)), int(ddef.get("max_duration", 2)))
	r.forest = clampf(r.forest - 0.06 * severity, 0.01, 0.98)
	s.infrastructure = maxf(2.0, s.infrastructure - 6.0 * severity)
	var deaths: float = s.population * 0.0025 * severity
	_kill_population(s, deaths)
	var causes: Array[String] = ["A coastal gale made landfall at %s." % s.name]
	if season_idx == 2:
		causes.append("Autumn storms gather strength over the warming sea.")
	_trigger_disaster(world, r, s, civ, "storm", severity, duration,
		"Great storm batters %s" % s.name,
		"Coastal winds tore roofs from houses, scattered boats, and felled trees around %s." % s.name,
		causes, "About %d people died and roads and storehouses were damaged." % int(round(deaths)), "storm")
	s.add_history("Year %d — A great storm damaged the settlement." % world.year)


static func _check_wildfire(world: WorldState, r: RegionState, s: SettlementState, civ: CivilizationState, rng: RandomNumberGenerator, season_idx: int, cycle_rain: float, volatility: float) -> void:
	if not (r.forest > 0.3 and season_idx in [1, 2]):
		return
	var ddef: Dictionary = GameData.disasters.get("wildfire", {})
	var chance: float = float(ddef.get("base_chance", 0.004)) * volatility * (r.forest / 0.5)
	chance *= (1.35 if r.rainfall < 900.0 else 0.7) * (1.1 if cycle_rain < 1.0 else 0.9)
	if rng.randf() > chance:
		return
	var severity: float = rng.randf_range(float(ddef.get("min_severity", 0.4)), float(ddef.get("max_severity", 0.9)))
	r.forest = clampf(r.forest - (0.22 + 0.32 * severity), 0.02, 0.98)
	s.infrastructure = maxf(2.0, s.infrastructure - 4.0 * severity)
	var deaths: float = s.population * 0.006 * severity
	_kill_population(s, deaths)
	var causes: Array[String] = ["Dry undergrowth and strong winds let a fire spread through the woods near %s." % s.name]
	if r.rainfall < 900.0:
		causes.append("Low rainfall had left the woodland tinder-dry.")
	_trigger_disaster(world, r, s, civ, "wildfire", severity, 1,
		"Wildfire scorches the woods of %s" % s.name,
		"Fire ran through the forest around %s before burning out." % s.name,
		causes, "About %d people died, homes were lost, and the woods lost %d%% of their cover." % [int(round(deaths)), int(round((0.22 + 0.32 * severity) * 100.0))], "flame")
	r.anomaly_months = 1
	s.add_history("Year %d — Wildfire burned the surrounding forest." % world.year)


static func _check_earthquake(world: WorldState, r: RegionState, s: SettlementState, civ: CivilizationState, rng: RandomNumberGenerator, volatility: float) -> void:
	var ddef: Dictionary = GameData.disasters.get("earthquake", {})
	var chance: float = float(ddef.get("base_chance", 0.0015)) * volatility
	if r.biome == "mountains" or r.elevation > 0.55:
		chance *= 1.6
	if rng.randf() > chance:
		return
	var severity: float = rng.randf_range(float(ddef.get("min_severity", 0.3)), float(ddef.get("max_severity", 0.8)))
	s.infrastructure = maxf(2.0, s.infrastructure - 16.0 * severity)
	var deaths: float = s.population * 0.012 * severity
	_kill_population(s, deaths)
	# Sometimes a fragile building is damaged.
	var damaged: String = ""
	var keys: Array = s.buildings.keys()
	if not keys.is_empty() and rng.randf() < 0.5:
		var bid: String = str(keys[rng.randi_range(0, keys.size() - 1)])
		var lvl: int = int(s.buildings.get(bid, 0))
		if lvl > 1:
			s.buildings[bid] = lvl - 1
			damaged = GameData.building_name(bid)
		elif rng.randf() < 0.28:
			s.buildings.erase(bid)
			damaged = GameData.building_name(bid)
	var causes: Array[String] = ["Tectonic strain beneath the region released in a sudden earthquake."]
	if r.biome == "mountains" or r.elevation > 0.55:
		causes.append("The nearby highlands are geologically restless.")
	var immediate: String = "About %d people died and roads were broken." % int(round(deaths))
	if damaged != "":
		immediate += " The %s was damaged." % damaged
	_trigger_disaster(world, r, s, civ, "earthquake", severity, 1,
		"Earthquake shakes %s" % s.name,
		"The ground heaved beneath %s, cracking walls and toppling chimneys." % s.name,
		causes, immediate, "quake")
	r.anomaly_months = 0
	r.anomaly = ""
	r.anomaly_event = 0
	# Earthquake damage is immediate rather than a lingering weather anomaly.
	s.add_history("Year %d — An earthquake damaged the settlement." % world.year)


static func _trigger_epidemics(world: WorldState) -> void:
	if GameData.epidemic_config.is_empty():
		return
	var rng: RandomNumberGenerator = world.rng("disasters")
	var volatility: float = clampf(float(world.settings.get("volatility", 1.0)), 0.5, 1.5)
	var threshold: float = float(GameData.epidemic_config.get("crowding_threshold", 260.0))
	for s: SettlementState in world.settlements:
		if s.population < threshold * 0.6 or s.epidemic_months > 0:
			continue
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var density: float = s.population / maxf(s.housing_cap, 1.0)
		var services: Dictionary = s.services
		var health: float = float(services.get("health", 0.5))
		var water: float = float(services.get("water", 0.6))
		var resistance: float = float(services.get("plague_resistance", 0.0))
		var chance: float = float(GameData.epidemic_config.get("base_chance", 0.0012)) * volatility
		chance *= pow(maxf(1.0, s.population / 500.0), 1.15)
		chance *= 1.0 + maxf(0.0, 0.85 - health) * 2.1 + maxf(0.0, 0.75 - water) * 1.2 + r.pollution * 1.5 + maxf(0.0, density - 1.0) * 1.5
		chance *= 1.0 - clampf(resistance, 0.0, 0.85) * 0.7
		if rng.randf() > chance:
			continue
		var severity: float = rng.randf_range(0.3, 0.72)
		var duration: int = rng.randi_range(int(GameData.epidemic_config.get("min_duration", 4)), int(GameData.epidemic_config.get("max_duration", 12)))
		s.epidemic_months = duration
		s.epidemic_severity = severity
		var civ: CivilizationState = world.civ(s.civ_id)
		var causes: Array[String] = []
		if density > 1.0:
			causes.append("Crowded housing (%.0f%% occupancy) helped fever spread." % (density * 100.0))
		if health < 0.5:
			causes.append("Public health was weak (score %d/100)." % int(round(health * 100.0)))
		if r.pollution > 0.25:
			causes.append("Polluted air and water around the settlement lowered resistance.")
		if causes.is_empty():
			causes.append("A new fever arrived with travelers and found little resistance.")
		var eid: int = world.record_event("disaster", "Fever sweeps through %s" % s.name,
			"A dangerous fever is spreading through %s. Households are falling ill and trade caravans avoid the streets." % s.name,
			2, {"region_id": s.region_id, "settlement_id": s.id, "civ_ids": [s.civ_id] if civ != null else [],
			"causes": causes, "immediate": "Mortality rises for about %d months and commerce slows." % duration,
			"location": s.name, "icon": "fever"})
		s.epidemic_event = eid
		s.add_history("Year %d — A fever epidemic began." % world.year)


static func _kill_population(s: SettlementState, deaths: float) -> void:
	if deaths <= 0.0 or s.population <= 0.0:
		return
	deaths = minf(deaths, s.population * 0.5)
	var share: float = deaths / s.population
	for cohort: String in ["children", "adults", "elders"]:
		s.cohorts[cohort] = maxf(0.0, float(s.cohorts.get(cohort, 0.0)) * (1.0 - share))
	s.population = maxf(0.0, s.population - deaths)
