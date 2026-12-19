class_name EnvironmentSim
extends RefCounted
const Prof = preload("res://scripts/simulation/sim_profiler.gd")
## Climate seasons, weather anomalies, natural disasters, epidemics, and slow
## environmental change (forests, soil, pollution, mineral depletion).

# Numbers quoted in docs/REALISM.md. The formulas below read these keys.
const CLIMATE: Dictionary = {
	"quarter_months": [2, 5, 8, 11],
	"temp_cycle_amp": 0.55, "temp_cycle_period": 110.0, "temp_cycle_phase": 0.8,
	"rain_cycle_amp": 0.08, "rain_cycle_period": 95.0, "rain_cycle_phase": 1.7,
	"season_temp": [0.25, 1.0, 0.05, -1.0],
	"season_rain": [1.18, 0.92, 1.0, 0.78],
	"temp_amp_base": 2.0, "temp_amp_lat": 10.0,
	"hot_summer_threshold": 26.0, "hot_summer_rain_cut": 0.72,
}
const REGROWTH: Dictionary = {
	"forest_base": 0.032, "forest_mod": 0.085, "forest_seed": 0.0015,
	"forest_seed_cap": 2.0, "forest_floor": 0.01, "forest_ceil": 0.98,
	"soil_base": 0.028, "soil_mod": 0.08, "soil_seed": 0.0015,
	"soil_floor": 0.3, "soil_ceil": 1.08, "flood_soil_bonus": 0.035, "flood_soil_ceil": 1.12,
	"pollution_decay": 0.05, "rain_decay_bonus": 0.025, "rain_decay_threshold": 1100.0,
}
const DISASTERS: Dictionary = {
	"min_population": 30.0, "cooldown": 8, "min_severity": 0.1, "max_severity": 1.0,
	"volatility_min": 0.5, "volatility_max": 1.5, "kill_cap": 0.5,
	"storm_death_rate": 0.0025, "wildfire_death_rate": 0.006, "earthquake_death_rate": 0.012,
}
const EPIDEMIC: Dictionary = {
	"min_population_share": 0.6, "pop_scale": 500.0, "pop_exponent": 1.15,
	"health_ref": 0.85, "health_weight": 2.1, "water_ref": 0.75, "water_weight": 1.2,
	"pollution_weight": 1.5, "density_ref": 1.0, "density_weight": 1.5,
	"resistance_cap": 0.85, "resistance_weight": 0.7,
	"severity_min": 0.3, "severity_max": 0.72,
}
const HAZARDS: Dictionary = {
	"moisture_et_base": 60.0, "moisture_et_temp": 2.5, "moisture_step": 0.35,
	"moisture_river_bonus": 0.18, "moisture_forest_bonus": 0.08,
	"moisture_floor": 0.05, "moisture_ceil": 1.0,
	"drought_dry_base": 0.7, "drought_dry_weight": 0.55,
	"flood_wet_base": 0.55, "flood_wet_weight": 0.65,
	"wildfire_dry_base": 0.55, "wildfire_dry_weight": 0.7,
	"fire_spread_base": 0.60, "fire_spread_forest_min": 0.16, "fire_spread_forest_span": 0.5,
	"fire_spread_dry_base": 1.4, "fire_spread_max_new": 3, "fire_spread_max_depth": 2,
	"fire_spread_loss": 0.18, "fire_spread_loss_severity": 0.30,
}


static func climate_cycle_for(year: float) -> Dictionary:
	var c: Dictionary = CLIMATE
	return {
		"temperature": float(c["temp_cycle_amp"]) * sin(TAU * year / float(c["temp_cycle_period"]) + float(c["temp_cycle_phase"])),
		"rain": 1.0 + float(c["rain_cycle_amp"]) * sin(TAU * year / float(c["rain_cycle_period"]) + float(c["rain_cycle_phase"])),
	}


static func quarter_season_index_for(month: int) -> int:
	return int((month - 2) / 3)


static func season_weather_for(season_idx: int, lat: float, cycle_t: float, cycle_rain: float, base_temp: float, rainfall: float) -> Dictionary:
	var c: Dictionary = CLIMATE
	var amp: float = float(c["temp_amp_base"]) + float(c["temp_amp_lat"]) * lat
	var seasonal: float = float(c["season_temp"][season_idx]) * amp
	var rain_mult: float = float(c["season_rain"][season_idx])
	if base_temp > float(c["hot_summer_threshold"]) and season_idx == 1:
		rain_mult *= float(c["hot_summer_rain_cut"])
	return {
		"temperature": base_temp + cycle_t + seasonal,
		"rainfall": maxf(0.0, rainfall / 12.0 * rain_mult * cycle_rain),
	}


static func forest_step_for(forest: float, climax: float, recovery_mod: float) -> float:
	var g: Dictionary = REGROWTH
	var growth: float = float(g["forest_base"]) + clampf(recovery_mod, 0.0, 1.0) * float(g["forest_mod"])
	return clampf(forest + (climax - forest) * growth + float(g["forest_seed"]) * minf(1.0, climax * float(g["forest_seed_cap"])), float(g["forest_floor"]), float(g["forest_ceil"]))


static func soil_step_for(soil: float, recovery_mod: float, flood: bool) -> float:
	var g: Dictionary = REGROWTH
	var growth: float = float(g["soil_base"]) + clampf(recovery_mod, 0.0, 1.0) * float(g["soil_mod"])
	var out: float = clampf(soil + (1.0 - soil) * growth + float(g["soil_seed"]), float(g["soil_floor"]), float(g["soil_ceil"]))
	if flood:
		out = minf(float(g["flood_soil_ceil"]), out + float(g["flood_soil_bonus"]))
	return out


static func pollution_decay_for(rainfall: float) -> float:
	var g: Dictionary = REGROWTH
	return float(g["pollution_decay"]) + (float(g["rain_decay_bonus"]) if rainfall > float(g["rain_decay_threshold"]) else 0.0)


static func moisture_equilibrium_for(rain_current: float, temp_current: float, river: bool, forest: float) -> float:
	var h: Dictionary = HAZARDS
	var demand: float = maxf(1.0, float(h["moisture_et_base"]) + maxf(0.0, temp_current) * float(h["moisture_et_temp"]))
	var supply: float = maxf(0.0, rain_current) / demand + (float(h["moisture_river_bonus"]) if river else 0.0) + clampf(forest, 0.0, 1.0) * float(h["moisture_forest_bonus"])
	return clampf(supply, float(h["moisture_floor"]), float(h["moisture_ceil"]))


static func moisture_step_for(current: float, rain_current: float, temp_current: float, river: bool, forest: float) -> float:
	var target: float = moisture_equilibrium_for(rain_current, temp_current, river, forest)
	return clampf(current + (target - current) * float(HAZARDS["moisture_step"]), 0.0, 1.0)


static func drought_risk_for(moisture: float) -> float:
	var h: Dictionary = HAZARDS
	return float(h["drought_dry_base"]) + float(h["drought_dry_weight"]) * (1.0 - clampf(moisture, 0.0, 1.0))


static func flood_risk_for(moisture: float) -> float:
	var h: Dictionary = HAZARDS
	return float(h["flood_wet_base"]) + float(h["flood_wet_weight"]) * clampf(moisture, 0.0, 1.0)


static func wildfire_risk_for(moisture: float) -> float:
	var h: Dictionary = HAZARDS
	return float(h["wildfire_dry_base"]) + float(h["wildfire_dry_weight"]) * (1.0 - clampf(moisture, 0.0, 1.0))


static func wildfire_danger_for(moisture: float) -> float:
	var h: Dictionary = HAZARDS
	var top: float = float(h["wildfire_dry_base"]) + float(h["wildfire_dry_weight"])
	return clampf(wildfire_risk_for(moisture) / top, 0.0, 1.0)


static func wildfire_spread_chance_for(forest: float, moisture: float) -> float:
	var h: Dictionary = HAZARDS
	var fuel: float = clampf((forest - float(h["fire_spread_forest_min"])) / float(h["fire_spread_forest_span"]), 0.0, 1.0)
	var dry: float = clampf(float(h["fire_spread_dry_base"]) - moisture, 0.1, 1.0)
	return float(h["fire_spread_base"]) * fuel * dry


static func disaster_deaths_for(kind: String, population: float, severity: float) -> float:
	var d: Dictionary = DISASTERS
	var rate: float = 0.0
	if kind == "storm":
		rate = float(d["storm_death_rate"])
	elif kind == "wildfire":
		rate = float(d["wildfire_death_rate"])
	elif kind == "earthquake":
		rate = float(d["earthquake_death_rate"])
	return population * rate * severity


static func epidemic_chance_for(population: float, health: float, water: float, pollution: float, density: float, resistance: float, volatility: float) -> float:
	var e: Dictionary = EPIDEMIC
	var chance: float = float(GameData.epidemic_config.get("base_chance", 0.0012)) * volatility
	chance *= pow(maxf(1.0, population / float(e["pop_scale"])), float(e["pop_exponent"]))
	chance *= 1.0 + maxf(0.0, float(e["health_ref"]) - health) * float(e["health_weight"]) + maxf(0.0, float(e["water_ref"]) - water) * float(e["water_weight"]) + pollution * float(e["pollution_weight"]) + maxf(0.0, density - float(e["density_ref"])) * float(e["density_weight"])
	chance *= 1.0 - clampf(resistance, 0.0, float(e["resistance_cap"])) * float(e["resistance_weight"])
	return chance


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
				else:
					var wild_civ: CivilizationState = world.civ(r.owner) if r.owner >= 0 else null
					world.record_event("environment", "%s eases in the wildlands" % old_name, "The %s has passed. Woodland and soil can begin to recover." % old_name.to_lower(), 1, {
						"region_id": r.id, "settlement_id": -1, "civ_ids": [wild_civ.id] if wild_civ != null else [],
						"causes": ["Weather patterns returned to their usual seasonal rhythm."], "cause_ids": [old_event] if old_event > 0 else [],
						"immediate": "Woodland and soil begin to recover.", "location": "Wildlands", "icon": "cloud"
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
	if world.month in CLIMATE["quarter_months"]:
		var _pt: int = Time.get_ticks_usec() if Prof.enabled else 0
		_quarterly_step(world)
		if Prof.enabled: Prof.add("env.quarterly", _pt)


static func _quarterly_step(world: WorldState) -> void:
	# Deterministic slow climate cycles: ~110-year temperature wave, ~95-year rain wave.
	var cycle: Dictionary = climate_cycle_for(float(world.year))
	var cycle_t: float = float(cycle["temperature"])
	var cycle_rain: float = float(cycle["rain"])
	var season_idx: int = quarter_season_index_for(world.month)
	# season_idx from months 2,5,8,11 => spring, summer, autumn, winter.
	_update_season(world, season_idx, cycle_t, cycle_rain)
	_regenerate_environment(world)
	PlanetSim.quarterly_step(world, season_idx, cycle_rain)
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
	var c: Dictionary = CLIMATE
	var amp_base: float = float(c["temp_amp_base"])
	var amp_lat: float = float(c["temp_amp_lat"])
	var season_t: float = float(c["season_temp"][season_idx])
	var rain_base: float = float(c["season_rain"][season_idx])
	var hot_thresh: float = float(c["hot_summer_threshold"])
	var hot_cut: float = float(c["hot_summer_rain_cut"])
	var h_float: float = float(world.height)
	for r: RegionState in world.regions:
		if not r.land:
			continue
		var lat: float = absf((float(r.y) + 0.5) / h_float * 2.0 - 1.0)
		var amp: float = amp_base + amp_lat * lat
		var seasonal: float = season_t * amp
		var base_temp: float = r.temperature
		var rain_mult: float = rain_base
		if base_temp > hot_thresh and season_idx == 1:
			rain_mult *= hot_cut
		r.temp_current = base_temp + cycle_t + seasonal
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
	var n_civs: int = world.civs.size()
	var forest_mods: PackedFloat64Array = PackedFloat64Array()
	var soil_mods: PackedFloat64Array = PackedFloat64Array()
	forest_mods.resize(n_civs)
	soil_mods.resize(n_civs)
	for c: CivilizationState in world.civs:
		if c.id >= 0 and c.id < n_civs:
			forest_mods[c.id] = c.modifier("forest_recovery")
			soil_mods[c.id] = c.modifier("soil_recovery")
	var g: Dictionary = REGROWTH
	var f_base: float = float(g["forest_base"])
	var f_mod: float = float(g["forest_mod"])
	var f_seed: float = float(g["forest_seed"])
	var f_seed_cap: float = float(g["forest_seed_cap"])
	var f_floor: float = float(g["forest_floor"])
	var f_ceil: float = float(g["forest_ceil"])
	var s_base: float = float(g["soil_base"])
	var s_mod: float = float(g["soil_mod"])
	var s_seed: float = float(g["soil_seed"])
	var s_floor: float = float(g["soil_floor"])
	var s_ceil: float = float(g["soil_ceil"])
	var s_flood_bonus: float = float(g["flood_soil_bonus"])
	var s_flood_ceil: float = float(g["flood_soil_ceil"])
	var p_base: float = float(g["pollution_decay"])
	var p_bonus: float = float(g["rain_decay_bonus"])
	var p_thresh: float = float(g["rain_decay_threshold"])
	for r: RegionState in world.regions:
		if not r.land:
			continue
		var forest_mod: float = 0.0
		var soil_mod: float = 0.0
		if r.owner >= 0 and r.owner < n_civs and r.owner < world.civs.size():
			forest_mod = forest_mods[r.owner]
			soil_mod = soil_mods[r.owner]
		# Ground moisture follows rain, heat, rivers, and tree shade.
		r.moisture = moisture_step_for(r.moisture, r.rain_current, r.temp_current, r.river, r.forest)
		# Forest succession and stewardship.
		var f_growth: float = f_base + clampf(forest_mod, 0.0, 1.0) * f_mod
		var f_cur: float = r.forest
		r.forest = clampf(f_cur + (r.forest_climax - f_cur) * f_growth + f_seed * minf(1.0, r.forest_climax * f_seed_cap), f_floor, f_ceil)
		# Soil recovery is slow; floods deposit fresh silt.
		var s_growth: float = s_base + clampf(soil_mod, 0.0, 1.0) * s_mod
		var s_cur: float = r.soil_health
		var s_out: float = clampf(s_cur + (1.0 - s_cur) * s_growth + s_seed, s_floor, s_ceil)
		if r.anomaly == "flood":
			s_out = minf(s_flood_ceil, s_out + s_flood_bonus)
		r.soil_health = s_out
		# Pollution breaks down and washes away slowly.
		var decay: float = p_base + (p_bonus if r.rainfall > p_thresh else 0.0)
		r.pollution = clampf(r.pollution * (1.0 - decay), 0.0, 1.0)


static func _trigger_disasters(world: WorldState, season_idx: int, cycle_rain: float) -> void:
	var rng: RandomNumberGenerator = world.rng("disasters")
	var d: Dictionary = DISASTERS
	var volatility: float = clampf(float(world.settings.get("volatility", 1.0)), float(d["volatility_min"]), float(d["volatility_max"]))
	for s: SettlementState in world.settlements:
		if s.population < float(d["min_population"]):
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
	var d: Dictionary = DISASTERS
	r.anomaly = kind
	r.anomaly_severity = clampf(severity, float(d["min_severity"]), float(d["max_severity"]))
	r.anomaly_months = maxi(1, duration)
	r.disaster_cooldown = int(d["cooldown"])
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
	aridity *= drought_risk_for(r.moisture)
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
	if r.moisture < 0.4:
		causes.append("Ground moisture had already fallen to %d%% before the rains failed." % int(round(r.moisture * 100.0)))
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
	factor *= [1.35, 1.15, 1.0, 0.6][season_idx] * cycle_rain * flood_risk_for(r.moisture)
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
	if r.moisture > 0.72:
		causes.append("Saturated ground (moisture %d%%) could not absorb the new rain." % int(round(r.moisture * 100.0)))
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
	var deaths: float = disaster_deaths_for("storm", s.population, severity)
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
	chance *= (1.35 if r.rainfall < 900.0 else 0.7) * (1.1 if cycle_rain < 1.0 else 0.9) * wildfire_risk_for(r.moisture)
	if rng.randf() > chance:
		return
	var severity: float = rng.randf_range(float(ddef.get("min_severity", 0.4)), float(ddef.get("max_severity", 0.9)))
	ignite_wildfire(world, r, severity)


## Starts a real wildfire in a district and lets embers test dry neighbours.
## Both natural fires and God Mode's Wildfire tool use this transaction.
## Wind-borne embers can ignite neighbouring dry forest districts; fire fronts
## jump at most two district borders and stop after three new ignitions.
## Spread rolls draw from the climate stream so wind and fuel luck stay
## separate from the main disaster rolls.
static func ignite_wildfire(world: WorldState, r: RegionState, severity: float = 0.72) -> Dictionary:
	if world == null or r == null or not r.land:
		return {"ok": false, "message": "Only land can burn."}
	if r.forest < 0.08:
		return {"ok": false, "message": "These lands have too little woodland to carry a wildfire."}
	var sev: float = clampf(severity, float(DISASTERS["min_severity"]), 0.95)
	var s: SettlementState = world.settlement(r.settlement_id) if r.settlement_id >= 0 else null
	var civ: CivilizationState = null
	if s != null:
		civ = world.civ(s.civ_id)
	elif r.owner >= 0:
		civ = world.civ(r.owner)
	var loss: float = clampf(0.22 + 0.32 * sev, 0.05, 0.6)
	r.forest = clampf(r.forest - loss, 0.02, 0.98)
	r.anomaly = "wildfire"
	r.anomaly_severity = sev
	r.anomaly_months = 1
	r.disaster_cooldown = int(DISASTERS["cooldown"])
	var deaths: float = 0.0
	if s != null:
		s.infrastructure = maxf(2.0, s.infrastructure - 4.0 * sev)
		deaths = disaster_deaths_for("wildfire", s.population, sev)
		_kill_population(s, deaths)
	var loc: String = s.name if s != null else "the wildlands"
	var source_name: String = s.name if s != null else "the wild %s district" % r.biome_display().to_lower()
	var causes: Array[String] = ["Dry undergrowth and strong winds let a fire spread through the woods near %s." % loc]
	if r.rainfall < 900.0:
		causes.append("Low rainfall had left the woodland tinder-dry.")
	if r.moisture < 0.45:
		causes.append("Ground moisture had dropped to about %d%%, leaving little resistance to fire." % int(round(r.moisture * 100.0)))
	var immediate: String = "The woods lost %d%% of their cover." % int(round(loss * 100.0))
	if s != null:
		immediate = "About %d people died, homes were lost, and the woods lost %d%% of their cover." % [int(round(deaths)), int(round(loss * 100.0))]
	var title: String = "Wildfire scorches the woods of %s" % s.name if s != null else "Wildfire sweeps a wild district"
	var text: String = "Fire ran through the forest around %s before burning out." % s.name if s != null else "Fire ran through the wild woods and may carry embers into dry neighbouring districts."
	var eid: int = world.record_event("disaster", title, text, 3 if sev >= 0.62 else 2, {
		"region_id": r.id, "settlement_id": s.id if s != null else -1,
		"civ_ids": [civ.id] if civ != null else [], "causes": causes, "immediate": immediate,
		"location": s.name if s != null else "Wildlands", "icon": "flame"
	})
	r.anomaly_event = eid
	if s != null:
		s.add_history("Year %d — Wildfire burned the surrounding forest." % world.year)
	if eid > 0:
		_spread_wildfire(world, r, source_name, eid, sev)
	return {"ok": true, "message": "Wildfire started near %s and may spread into dry neighbouring woods." % loc, "event_id": eid}


static func _spread_wildfire(world: WorldState, origin: RegionState, origin_name: String, origin_eid: int, origin_severity: float) -> void:
	var h: Dictionary = HAZARDS
	var max_depth: int = int(h["fire_spread_max_depth"])
	var max_new: int = int(h["fire_spread_max_new"])
	var rng: RandomNumberGenerator = world.rng("climate")
	var queue: Array[Dictionary] = []
	var burned: Dictionary = {origin.id: true}
	var tested: Dictionary = {origin.id: true}
	for nid: int in origin.neighbors:
		queue.append({"rid": nid, "depth": 1, "parent": origin_eid, "severity": origin_severity, "source": origin_name, "from": origin.id})
	var started: int = 0
	var qi: int = 0
	while qi < queue.size() and started < max_new:
		var front: Dictionary = queue[qi]
		qi += 1
		var nr: RegionState = world.region(int(front["rid"]))
		if nr == null or not nr.land or tested.has(nr.id) or nr.anomaly_months > 0 or nr.disaster_cooldown > 0:
			continue
		tested[nr.id] = true
		if nr.forest < float(h["fire_spread_forest_min"]):
			continue
		if rng.randf() > wildfire_spread_chance_for(nr.forest, nr.moisture):
			continue
		burned[nr.id] = true
		started += 1
		var depth: int = int(front["depth"])
		var severity: float = clampf(float(front["severity"]) * rng.randf_range(0.72, 0.94), 0.25, 0.9)
		var loss: float = clampf(float(h["fire_spread_loss"]) + float(h["fire_spread_loss_severity"]) * severity, 0.05, 0.55)
		var cover_before: float = nr.forest
		nr.forest = clampf(nr.forest - loss, 0.02, 0.98)
		nr.anomaly = "wildfire"
		nr.anomaly_severity = severity
		nr.anomaly_months = 1
		nr.disaster_cooldown = int(DISASTERS["cooldown"])
		var ns: SettlementState = world.settlement(nr.settlement_id) if nr.settlement_id >= 0 else null
		var deaths: float = 0.0
		if ns != null:
			ns.infrastructure = maxf(2.0, ns.infrastructure - 4.0 * severity)
			deaths = disaster_deaths_for("wildfire", ns.population, severity)
			_kill_population(ns, deaths)
		var nc: CivilizationState = null
		if ns != null:
			nc = world.civ(ns.civ_id)
		elif nr.owner >= 0:
			nc = world.civ(nr.owner)
		var causes: Array[String] = ["Embers carried on strong wind crossed from the wildfire at %s." % str(front["source"])]
		causes.append("Woodland here was %d%% covered and ground moisture was %d%%." % [int(round(cover_before * 100.0)), int(round(nr.moisture * 100.0))])
		var immediate: String = "The woods lost %d%% of their cover." % int(round(loss * 100.0))
		if ns != null:
			immediate = "About %d people died, homes were lost, and the woods lost %d%% of their cover." % [int(round(deaths)), int(round(loss * 100.0))]
		var ev_title: String = "Wildfire reaches %s" % ns.name if ns != null else "Wildfire spreads beyond %s" % str(front["source"])
		var ev_text: String = "Spot fires carried by the wind ignited woodland in the neighbouring district near %s." % ns.name if ns != null else "Spot fires carried by the wind ignited woodland in the neighbouring wild district."
		var eid: int = world.record_event("disaster", ev_title, ev_text, 2, {
			"region_id": nr.id, "settlement_id": ns.id if ns != null else -1,
			"civ_ids": [nc.id] if nc != null else [], "causes": causes, "cause_ids": [int(front["parent"])],
			"immediate": immediate, "location": ns.name if ns != null else "Wildlands", "icon": "flame"
		})
		nr.anomaly_event = eid
		if ns != null:
			ns.add_history("Year %d — Wildfire spread in from a neighbouring district." % world.year)
		if depth < max_depth:
			for nn: int in nr.neighbors:
				if nn == int(front["from"]) or burned.has(nn):
					continue
				queue.append({"rid": nn, "depth": depth + 1, "parent": eid, "severity": severity, "source": ns.name if ns != null else str(front["source"]), "from": nr.id})


static func _check_earthquake(world: WorldState, r: RegionState, s: SettlementState, civ: CivilizationState, rng: RandomNumberGenerator, volatility: float) -> void:
	var ddef: Dictionary = GameData.disasters.get("earthquake", {})
	var chance: float = float(ddef.get("base_chance", 0.0015)) * volatility
	if r.biome == "mountains" or r.elevation > 0.55:
		chance *= 1.6
	if rng.randf() > chance:
		return
	var severity: float = rng.randf_range(float(ddef.get("min_severity", 0.3)), float(ddef.get("max_severity", 0.8)))
	s.infrastructure = maxf(2.0, s.infrastructure - 16.0 * severity)
	var deaths: float = disaster_deaths_for("earthquake", s.population, severity)
	_kill_population(s, deaths)
	# Sometimes a fragile building is damaged.
	var damaged: String = ""
	var keys: Array = s.buildings.keys()
	if not keys.is_empty() and rng.randf() < 0.5:
		var bid: String = str(keys[rng.randi_range(0, keys.size() - 1)])
		var lvl: int = int(s.buildings.get(bid, 0))
		if lvl > 1:
			s.buildings[bid] = lvl - 1
			world.touch_buildings(s)
			damaged = GameData.building_name(bid)
		elif rng.randf() < 0.28:
			s.buildings.erase(bid)
			world.touch_buildings(s)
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
	var d: Dictionary = DISASTERS
	var e: Dictionary = EPIDEMIC
	var volatility: float = clampf(float(world.settings.get("volatility", 1.0)), float(d["volatility_min"]), float(d["volatility_max"]))
	var threshold: float = float(GameData.epidemic_config.get("crowding_threshold", 260.0))
	for s: SettlementState in world.settlements:
		if s.population < threshold * float(e["min_population_share"]) or s.epidemic_months > 0:
			continue
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var density: float = s.population / maxf(s.housing_cap, 1.0)
		var services: Dictionary = s.services
		var health: float = float(services.get("health", 0.5))
		var water: float = float(services.get("water", 0.6))
		var resistance: float = float(services.get("plague_resistance", 0.0))
		var chance: float = epidemic_chance_for(s.population, health, water, r.pollution, density, resistance, volatility)
		if rng.randf() > chance:
			continue
		var severity: float = rng.randf_range(float(e["severity_min"]), float(e["severity_max"]))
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
	deaths = minf(deaths, s.population * float(DISASTERS["kill_cap"]))
	var share: float = deaths / s.population
	for cohort: String in ["children", "adults", "elders"]:
		s.cohorts[cohort] = maxf(0.0, float(s.cohorts.get(cohort, 0.0)) * (1.0 - share))
	s.population = maxf(0.0, s.population - deaths)
