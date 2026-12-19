class_name PlanetSim
extends RefCounted
## Dynamic planet layer: local weather (snow, wind, seasonal conditions),
## vegetation and wildlife ecology, erosion, groundwater, resource discovery
## and cause-driven environmental events. It builds on EnvironmentSim's
## seasonal/moisture layer and feeds real effects into the economy, demography,
## statecraft, diplomacy and construction.

const Prof = preload("res://scripts/simulation/sim_profiler.gd")

const WEATHER: Dictionary = {
	"snow_form_temp": 0.8, "snow_melt_temp": 1.5, "snow_melt_base": 0.16, "snow_melt_temp_slope": 0.045,
	"snow_rain_scale": 0.045, "snow_cold_bonus": 0.045, "snow_max": 1.0,
	"wind_avg": 0.40, "wind_coast": 0.10, "wind_mountain": 0.12, "wind_lat": 0.16,
	"wind_noise": 0.09, "wind_storm": 0.20, "wind_max": 1.0,
	"snow_food_need": 0.06, "cold_food_need": 0.02, "wind_food_need": 0.10,
	"agri_snow": 0.06, "agri_wind": 0.05, "agri_erosion": 0.06,
	"agri_vegetation": 0.04, "agri_min": 0.82, "agri_max": 1.02,
	"extract_snow": 0.05, "extract_wind": 0.05, "extract_erosion": 0.05,
	"extract_min": 0.84, "extract_max": 1.01,
	"transport_snow": 0.05, "transport_wind": 0.04, "transport_min": 0.90, "transport_max": 1.01,
	"construction_snow": 0.04, "construction_wind": 0.025, "construction_snow_floor": 0.88, "construction_wind_floor": 0.92, "construction_min": 0.95, "construction_max": 1.01,
}

const ECOLOGY: Dictionary = {
	"vegetation_rate": 0.045, "vegetation_min": 0.01, "vegetation_max": 1.0,
	"erosion_base": 0.0010, "erosion_slope": 0.0045, "erosion_rain": 0.0018,
	"erosion_use": 0.0060, "erosion_heal": 0.0016, "erosion_forest_heal": 0.0018,
	"erosion_max": 1.0, "erosion_yield_penalty": 0.25,
	"water_table_recharge": 0.012, "water_table_river": 0.007,
	"water_table_lake": 0.005, "water_table_draw_base": 0.004, "water_table_draw_use": 0.012,
	"water_table_drought": 0.018, "water_table_heat": 0.006, "water_table_floor": 0.04, "water_table_ceil": 1.0,
	"fuel_forest_per_pop": 0.0000002, "clearing_forest": 0.0003,
	"wildlife_repro": 0.075, "wildlife_predation": 0.030, "wildlife_move": 0.09,
	"wildlife_cap_min": 0.04, "wildlife_max": 1.25,
	"plague_loss_base": 0.28, "plague_loss_severity": 0.26,
	"blight_soil_loss": 0.025, "blight_vegetation_loss": 0.07,
	"forage_share_base": 0.004, "forage_share_span": 0.030,
	"habitat_degraded": 0.27, "habitat_recovered": 0.55,
	"desert_erosion": 0.60, "desert_moisture": 0.24, "desert_vegetation": 0.15,
	"migration_event_min": 0.035, "migration_event_chance": 0.060,
}

const EVENTS: Dictionary = {
	"severe_weather_chance": 0.00015, "blight_chance": 0.00007, "wildlife_disease_chance": 0.00015,
	"discovery_chance": 0.00002, "discovery_cooldown": 60, "eco_cooldown": 18,
	"blight_months_min": 3, "blight_months_max": 6, "blight_severity_min": 0.30, "blight_severity_max": 0.72,
	"wildlife_plague_severity_min": 0.30, "wildlife_plague_severity_max": 0.80,
	"discovery_amount_min": 0.14, "discovery_amount_max": 0.28,
	"severe_weather_min_pop": 25.0, "severe_weather_infra": 5.5, "dust_soil_loss": 0.035,
	"dust_vegetation_loss": 0.05, "dust_erosion_gain": 0.04,
}

const SPECIES: Array[String] = ["grazers", "predators", "birds", "fish"]
const MINERAL_KEYS: Array[String] = ["stone", "clay", "iron_ore", "copper_ore", "coal"]

const BIOME_VEGETATION: Dictionary = {
	"tundra": 0.24, "taiga": 0.48, "temperate_forest": 0.66, "grassland": 0.92,
	"mediterranean": 0.56, "desert": 0.09, "savanna": 0.74, "tropical_rainforest": 0.88,
	"wetland": 0.86, "mountains": 0.30,
}
const BIOME_GRAZERS: Dictionary = {
	"tundra": 0.22, "taiga": 0.38, "temperate_forest": 0.45, "grassland": 0.92,
	"mediterranean": 0.62, "desert": 0.16, "savanna": 0.88, "tropical_rainforest": 0.40,
	"wetland": 0.45, "mountains": 0.42,
}
const BIOME_PREDATORS: Dictionary = {
	"tundra": 0.20, "taiga": 0.54, "temperate_forest": 0.74, "grassland": 0.46,
	"mediterranean": 0.42, "desert": 0.20, "savanna": 0.60, "tropical_rainforest": 0.78,
	"wetland": 0.42, "mountains": 0.52,
}
const BIOME_BIRDS: Dictionary = {
	"tundra": 0.26, "taiga": 0.42, "temperate_forest": 0.64, "grassland": 0.58,
	"mediterranean": 0.62, "desert": 0.24, "savanna": 0.60, "tropical_rainforest": 0.82,
	"wetland": 0.78, "mountains": 0.40,
}
const BIOME_FISH: Dictionary = {
	"tundra": 0.18, "taiga": 0.52, "temperate_forest": 0.62, "grassland": 0.52,
	"mediterranean": 0.58, "desert": 0.12, "savanna": 0.48, "tropical_rainforest": 0.74,
	"wetland": 0.88, "mountains": 0.46,
}


static func default_planet_state() -> Dictionary:
	return {
		"wildlife_index": 0.0, "vegetation_index": 0.0, "erosion_index": 0.0,
		"water_index": 0.0, "snow_index": 0.0, "migrations": 0, "blights": 0,
		"wildlife_plagues": 0, "severe_weather": 0, "discoveries": 0,
		"degraded_regions": 0, "recovered_regions": 0, "forage_relief": 0.0,
	}


static func _roll(world: WorldState, salt: int, rid: int) -> float:
	var h: int = (int(world.seed_value) * 1103515245 + int(world.year) * 12345 + int(world.month) * 97 + salt * 7919 + rid * 31) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = ((h ^ (h >> 16)) * 2654435761) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


static func _roll_int(world: WorldState, salt: int, rid: int, lo: int, hi: int) -> int:
	var r: float = _roll(world, salt, rid)
	return clampi(lo + int(floor(r * float(hi - lo + 1))), lo, hi)


static func ensure_region(world: WorldState, r: RegionState) -> void:
	if r == null or not r.land:
		return
	var fresh: bool = r.vegetation_climax <= 0.0
	if fresh:
		r.vegetation_climax = float(BIOME_VEGETATION.get(r.biome, 0.5))
		var moist: float = clampf(r.moisture, 0.0, 1.0)
		r.vegetation = clampf(r.vegetation_climax * (0.55 + 0.40 * moist) * (0.72 + 0.28 * clampf(r.soil_health, 0.0, 1.0)), 0.01, 1.0)
		r.snow = 0.0
		r.wind = _wind_for(world, r, world.month)
		r.weather = ""
		r.weather_intensity = 0.0
		r.erosion = clampf((0.04 + 0.10 * clampf((r.elevation - 0.35) * 2.0, 0.0, 1.0)) * (1.2 - r.vegetation * 0.6) * (1.1 if r.biome == "desert" else 1.0), 0.02, 0.24)
		var coast_lake: float = 0.12 if world != null and world.is_coastal(r.id) else 0.0
		if r.biome == "wetland" or r.river:
			coast_lake += 0.15
		r.water_table = clampf(0.24 + r.moisture * 0.48 + coast_lake, 0.10, 0.92)
		r.wildlife = {}
		r.wildlife_health = 1.0
		r.habitat_health = 0.0
		r.eco_cooldown = 0
		r.discovery_cooldown = 0
		r.eco_stage = ""
		r.eco_event_year = -999
		r.eco_event_id = 0
	for sp: String in SPECIES:
		if not r.wildlife.has(sp):
			r.wildlife[sp] = 0.0
	if fresh or not _has_any_wildlife(r):
		seed_wildlife(world, r, 0.72, false)
	r.habitat_health = habitat_quality(world, r)
	_refresh_weather(world, r)


static func ensure_world(world: WorldState) -> void:
	if world == null:
		return
	# Modern saves already carry full planet state; leave them untouched so
	# load/continue reproduces the saved timeline exactly. Only backfill old saves.
	var changed: bool = false
	if world.planet.is_empty():
		world.planet = default_planet_state()
		changed = true
	else:
		var defs: Dictionary = default_planet_state()
		for k: Variant in defs:
			if not world.planet.has(k):
				world.planet[k] = defs[k]
				changed = true
	for r: RegionState in world.regions:
		if r == null or not r.land:
			continue
		if r.vegetation_climax <= 0.0 or r.wildlife.is_empty() or not r.wildlife.has("grazers") or r.weather == "":
			ensure_region(world, r)
			if not _has_any_wildlife(r):
				seed_wildlife(world, r, 0.72, false)
			changed = true
	if changed:
		_update_global_indices(world)


static func initialize_world(world: WorldState) -> void:
	if world == null:
		return
	world.planet = default_planet_state()
	for r: RegionState in world.regions:
		if r == null or not r.land:
			continue
		r.vegetation_climax = 0.0
		ensure_region(world, r)
		seed_wildlife(world, r, 0.68 + 0.12 * _roll(world, 7, r.id), false)
	_update_global_indices(world)


static func _has_any_wildlife(r: RegionState) -> bool:
	for sp: String in SPECIES:
		if float(r.wildlife.get(sp, 0.0)) > 0.001:
			return true
	return false


static func seed_wildlife(world: WorldState, r: RegionState, fraction: float = 1.0, silent: bool = true) -> void:
	if r == null or not r.land:
		return
	if r.wildlife.is_empty() or not r.wildlife.has("grazers"):
		for sp: String in SPECIES:
			r.wildlife[sp] = 0.0
	var frac: float = clampf(fraction, 0.0, 1.2)
	for sp: String in SPECIES:
		var cap: float = wildlife_capacity(world, r, sp)
		var base: float = cap * frac * (0.9 + 0.2 * _roll(world, 41 + sp.hash() % 97, r.id))
		r.wildlife[sp] = clampf(base, 0.0, float(ECOLOGY["wildlife_max"]))
	r.wildlife_health = 1.0
	r.habitat_health = habitat_quality(world, r)


static func water_availability(r: RegionState) -> float:
	if r == null:
		return 0.0
	if not r.land:
		return 1.0 if r.lake else 0.9
	return clampf(0.50 * r.water + 0.50 * r.water_table, 0.03, 1.0)


static func habitat_quality(world: WorldState, r: RegionState) -> float:
	if r == null or not r.land:
		return 0.0
	var soil: float = clampf(r.soil_health / 1.05, 0.0, 1.0)
	var score: float = 0.30 * clampf(r.vegetation, 0.0, 1.0) + 0.22 * clampf(r.forest, 0.0, 1.0) + 0.20 * water_availability(r) + 0.18 * soil + 0.10 * (1.0 - clampf(r.erosion, 0.0, 1.0))
	score -= r.pollution * 0.18 + r.snow * 0.05
	return clampf(score, 0.0, 1.0)


static func land_use_pressure(world: WorldState, r: RegionState) -> float:
	if r == null or not r.land:
		return 0.0
	var pressure: float = 0.02
	if r.settlement_id >= 0 and world != null:
		var s: SettlementState = world.settlement(r.settlement_id)
		if s != null:
			pressure += clampf(s.population / 700.0, 0.0, 0.72)
			for bid: String in ["cropland", "market_garden", "orchard", "pasture", "lumber_camp"]:
				pressure += minf(0.12, float(s.buildings.get(bid, 0)) * 0.025)
			if s.disruptions.has("farm"):
				pressure += 0.05
	return clampf(pressure, 0.0, 1.0)


static func wildlife_capacity(world: WorldState, r: RegionState, species: String, pressure: float = -1.0) -> float:
	if r == null or not r.land:
		return 0.0
	var veg: float = clampf(r.vegetation, 0.0, 1.0)
	var forest: float = clampf(r.forest, 0.0, 1.0)
	var water: float = water_availability(r)
	var ero: float = clampf(r.erosion, 0.0, 1.0)
	var poll: float = clampf(r.pollution, 0.0, 1.0)
	var base: float = 0.0
	match species:
		"grazers":
			base = float(BIOME_GRAZERS.get(r.biome, 0.45)) * (0.25 + 0.75 * veg) * (1.0 - 0.30 * ero) * (1.0 - 0.45 * r.snow)
		"predators":
			base = float(BIOME_PREDATORS.get(r.biome, 0.45)) * (0.25 + 0.45 * veg + 0.40 * forest) * (1.0 - 0.22 * ero) * (1.0 - 0.20 * r.snow)
		"birds":
			base = float(BIOME_BIRDS.get(r.biome, 0.5)) * (0.30 + 0.55 * veg + 0.25 * forest) * (1.0 - 0.15 * ero) * (1.0 - 0.25 * r.snow)
		"fish":
			var aquatic: bool = r.river or r.biome == "wetland" or (world != null and world.is_coastal(r.id))
			base = float(BIOME_FISH.get(r.biome, 0.4)) * (0.20 + 0.80 * water) * (1.0 - 0.55 * poll) * (1.0 - 0.20 * r.snow)
			if not aquatic:
				base *= 0.05
		_:
			base = 0.2
	base *= 1.0 + 0.25 * clampf(water - 0.45, -0.4, 0.5)
	base *= 1.0 - 0.35 * poll
	# Human hunting, farmland and settlement footprint lower carrying capacity.
	var use_p: float = pressure if pressure >= 0.0 else land_use_pressure(world, r)
	var sensitivity: float = 0.40 if species in ["grazers", "fish"] else (0.28 if species == "predators" else 0.16)
	base *= maxf(0.12, 1.0 - use_p * sensitivity)
	if r.snow > 0.55 and species in ["grazers", "birds"]:
		base *= 0.80
	return clampf(base, float(ECOLOGY["wildlife_cap_min"]), 1.0)


static func _wind_for(world: WorldState, r: RegionState, month: int) -> float:
	var w: Dictionary = WEATHER
	var lat: float = 0.0
	if world != null and world.height > 0:
		lat = absf((float(r.y) + 0.5) / float(world.height) * 2.0 - 1.0)
	var base: float = float(w["wind_avg"]) + float(w["wind_lat"]) * lat
	if world != null and world.is_coastal(r.id):
		base += float(w["wind_coast"])
	if r.biome == "mountains" or r.elevation > 0.65:
		base += float(w["wind_mountain"])
	var seasonal: float = 0.07 * sin(TAU * (float(month) + 1.0) / 12.0 + 0.6)
	var noise: float = float(w["wind_noise"]) * sin(float(r.id) * 1.73 + float(world.year if world != null else 1) * 0.29 + float(month) * 0.7)
	var out: float = base + seasonal + noise
	if r.anomaly == "storm":
		out += float(w["wind_storm"])
	if r.anomaly == "drought":
		out += 0.06
	return clampf(out, 0.05, float(w["wind_max"]))


static func snow_step_for(temp: float, rain_mm: float, snow: float) -> float:
	var w: Dictionary = WEATHER
	if temp <= float(w["snow_form_temp"]):
		var cold: float = 1.0 + maxf(0.0, -temp) * float(w["snow_cold_bonus"])
		var add: float = clampf(rain_mm * float(w["snow_rain_scale"]) * cold, 0.0, 0.28)
		return clampf(snow + add, 0.0, float(w["snow_max"]))
	if temp > float(w["snow_melt_temp"]):
		var melt: float = float(w["snow_melt_base"]) + (temp - float(w["snow_melt_temp"])) * float(w["snow_melt_temp_slope"])
		return clampf(snow - melt, 0.0, float(w["snow_max"]))
	return snow


static func weather_condition_for(r: RegionState) -> String:
	if r == null or not r.land:
		return "clear"
	if r.anomaly == "wildfire":
		return "smoke"
	if r.anomaly == "storm":
		return "storm"
	if r.anomaly == "flood":
		return "flood"
	if r.anomaly == "drought":
		return "drought"
	if r.snow > 0.22 and r.temp_current <= 1.0:
		return "snow"
	if r.temp_current >= 32.0 and r.moisture < 0.35:
		return "heat"
	if r.rain_current >= 5.0:
		return "rain"
	if r.wind >= 0.68:
		return "windy"
	return "clear"


static func weather_label(weather: String) -> String:
	match weather:
		"snow": return "Snow"
		"storm": return "Storm"
		"rain": return "Rain"
		"heat": return "Heatwave"
		"windy": return "Strong wind"
		"drought": return "Drought"
		"flood": return "Flood"
		"smoke": return "Wildfire smoke"
		_: return "Clear"


static func _weather_intensity_for(r: RegionState) -> float:
	var intensity: float = maxf(0.0, r.snow * 0.7) + maxf(0.0, r.wind - 0.45) * 0.7 + maxf(0.0, r.rain_current - 4.0) * 0.035 + maxf(0.0, r.temp_current - 29.0) * 0.07
	if r.anomaly != "":
		intensity = maxf(intensity, r.anomaly_severity)
	return clampf(intensity, 0.0, 1.0)


static func _refresh_weather(world: WorldState, r: RegionState) -> void:
	if r == null or not r.land:
		return
	r.wind = _wind_for(world, r, world.month if world != null else 0)
	r.weather = weather_condition_for(r)
	r.weather_intensity = _weather_intensity_for(r)


static func vegetation_target_for(world: WorldState, r: RegionState) -> float:
	if r == null or not r.land:
		return 0.0
	var season: float = EnvironmentSim.season_growth_factor(world, r)
	var dry: float = clampf(0.35 + 0.75 * water_availability(r), 0.25, 1.05)
	var shade: float = 1.0 - 0.22 * clampf(r.forest - 0.35, 0.0, 0.65)
	var use: float = 1.0 - 0.28 * land_use_pressure(world, r)
	var frost: float = 1.0 - 0.30 * r.snow - 0.12 * maxf(0.0, 2.0 - r.temp_current) * 0.1
	var target: float = r.vegetation_climax * season * dry * shade * use * frost
	target *= 1.0 - 0.18 * clampf(r.erosion, 0.0, 1.0) - 0.12 * clampf(r.pollution, 0.0, 1.0)
	return clampf(target, float(ECOLOGY["vegetation_min"]), float(ECOLOGY["vegetation_max"]))


static func food_need_factor(r: RegionState) -> float:
	if r == null or not r.land:
		return 1.0
	var w: Dictionary = WEATHER
	# Ordinary seasons do not raise need; deep snow, hard frost and gales do.
	var snow_extra: float = clampf((clampf(r.snow, 0.0, 1.0) - 0.70) / 0.30, 0.0, 1.0)
	var cold_extra: float = clampf((-r.temp_current - 10.0) / 10.0, 0.0, 1.0)
	var wind_extra: float = clampf((r.wind - 0.90) / 0.10, 0.0, 1.0)
	var factor: float = 1.0 + float(w["snow_food_need"]) * snow_extra + float(w["cold_food_need"]) * cold_extra + float(w["wind_food_need"]) * wind_extra
	return clampf(factor, 1.0, 1.08)


static func agriculture_weather_factor(r: RegionState) -> float:
	if r == null or not r.land:
		return 1.0
	var w: Dictionary = WEATHER
	var f: float = 1.0
	f -= float(w["agri_snow"]) * clampf((clampf(r.snow, 0.0, 1.0) - 0.70) / 0.30, 0.0, 1.0)
	f -= float(w["agri_wind"]) * clampf((r.wind - 0.90) / 0.10, 0.0, 1.0)
	f -= float(w["agri_erosion"]) * clampf((clampf(r.erosion, 0.0, 1.0) - 0.50) / 0.50, 0.0, 1.0)
	f -= float(w["agri_vegetation"]) * clampf((0.25 - clampf(r.vegetation, 0.0, 1.0)) / 0.25, 0.0, 1.0)
	if r.temp_current < -10.0:
		f -= minf(0.06, (-r.temp_current - 10.0) * 0.01)
	return clampf(f, float(w["agri_min"]), float(w["agri_max"]))


static func extraction_weather_factor(r: RegionState) -> float:
	if r == null or not r.land:
		return 1.0
	var w: Dictionary = WEATHER
	var f: float = 1.0
	f -= float(w["extract_snow"]) * clampf((clampf(r.snow, 0.0, 1.0) - 0.70) / 0.30, 0.0, 1.0)
	f -= float(w["extract_wind"]) * clampf((r.wind - 0.90) / 0.10, 0.0, 1.0)
	f -= float(w["extract_erosion"]) * clampf((clampf(r.erosion, 0.0, 1.0) - 0.50) / 0.50, 0.0, 1.0)
	return clampf(f, float(w["extract_min"]), float(w["extract_max"]))


static func transport_factor(r: RegionState) -> float:
	if r == null or not r.land:
		return 1.0
	var w: Dictionary = WEATHER
	var f: float = 1.0
	f -= float(w["transport_snow"]) * clampf((clampf(r.snow, 0.0, 1.0) - 0.70) / 0.30, 0.0, 1.0)
	f -= float(w["transport_wind"]) * clampf((r.wind - 0.90) / 0.10, 0.0, 1.0)
	return clampf(f, float(w["transport_min"]), float(w["transport_max"]))


static func construction_factor(world: WorldState, civ: CivilizationState) -> float:
	if world == null or civ == null:
		return 1.0
	var w: Dictionary = WEATHER
	var n: int = 0
	var acc: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s == null:
			continue
		var r: RegionState = world.region(s.region_id)
		if r == null or not r.land:
			continue
		var f: float = 1.0
		var s_floor: float = float(w["construction_snow_floor"])
		var w_floor: float = float(w["construction_wind_floor"])
		f -= float(w["construction_snow"]) * clampf((clampf(r.snow, 0.0, 1.0) - s_floor) / maxf(1.0 - s_floor, 0.01), 0.0, 1.0)
		f -= float(w["construction_wind"]) * clampf((r.wind - w_floor) / maxf(1.0 - w_floor, 0.01), 0.0, 1.0)
		acc += f
		n += 1
	if n == 0:
		return 1.0
	return clampf(acc / float(n), float(w["construction_min"]), float(w["construction_max"]))


static func soil_factor(r: RegionState) -> float:
	if r == null:
		return 1.0
	# Background erosion is absorbed by normal tillage; only excess erosion cuts yield.
	var loss: float = clampf((clampf(r.erosion, 0.0, 1.0) - 0.50) / 0.50, 0.0, 1.0)
	return 1.0 - float(ECOLOGY["erosion_yield_penalty"]) * loss


static func forage_share(world: WorldState, r: RegionState) -> float:
	if r == null or not r.land:
		return 0.0
	var health: float = clampf(r.wildlife_health, 0.0, 1.0)
	var fish: float = clampf(float(r.wildlife.get("fish", 0.0)), 0.0, 1.0)
	var graz: float = clampf(float(r.wildlife.get("grazers", 0.0)), 0.0, 1.0)
	var birds: float = clampf(float(r.wildlife.get("birds", 0.0)), 0.0, 1.0)
	var abundance: float = fish * 0.42 + graz * 0.40 + birds * 0.18
	return clampf((float(ECOLOGY["forage_share_base"]) + float(ECOLOGY["forage_share_span"]) * abundance) * health * clampf(1.0 - r.pollution * 0.5, 0.2, 1.0), 0.0, 0.10)


static func forage_nutrition(world: WorldState, s: SettlementState, r: RegionState) -> float:
	if s == null or r == null:
		return 0.0
	return s.population * EconomySim.FOOD_NEED_PER_PERSON * forage_share(world, r)


static func civ_environmental_hardship(world: WorldState, civ: CivilizationState) -> float:
	if world == null or civ == null:
		return 0.0
	var acc: float = 0.0
	var n: int = 0
	for rid: int in _civ_land_regions(world, civ):
		var r: RegionState = world.region(rid)
		if r == null:
			continue
		var h: float = 0.38 * clampf(r.erosion, 0.0, 1.0) + 0.24 * clampf(r.pollution, 0.0, 1.0) + 0.26 * maxf(0.0, 0.42 - water_availability(r)) / 0.42 + 0.12 * maxf(0.0, 0.55 - clampf(r.vegetation, 0.0, 1.0)) / 0.55
		acc += clampf(h, 0.0, 1.0)
		n += 1
	return acc / float(maxi(1, n))


static func _civ_land_regions(world: WorldState, civ: CivilizationState) -> Array[int]:
	var out: Array[int] = []
	for s: SettlementState in world.settlements:
		if s.civ_id == civ.id:
			var r: RegionState = world.region(s.region_id)
			if r != null and r.land:
				out.append(r.id)
	if out.is_empty():
		for r2: RegionState in world.regions:
			if r2.land and r2.owner == civ.id:
				out.append(r2.id)
	return out


static func migration_quality(world: WorldState, s: SettlementState) -> float:
	if s == null:
		return 0.0
	var r: RegionState = world.region(s.region_id)
	if r == null or not r.land:
		return 0.0
	var q: float = 0.0
	q -= 0.030 * clampf((clampf(r.erosion, 0.0, 1.0) - 0.55) / 0.45, 0.0, 1.0)
	q -= 0.030 * clampf((0.25 - water_availability(r)) / 0.25, 0.0, 1.0)
	q -= 0.020 * clampf((0.20 - clampf(r.vegetation, 0.0, 1.0)) / 0.20, 0.0, 1.0)
	q += 0.015 * clampf((clampf(r.wildlife_health, 0.0, 1.0) - 0.90) / 0.10, 0.0, 1.0)
	return clampf(q, -0.04, 0.02)


static func diplomacy_environment_delta(world: WorldState, civ: CivilizationState, other: CivilizationState) -> float:
	if world == null or civ == null or other == null or civ.id == other.id:
		return 0.0
	if world.shared_border_regions(civ.id, other.id).is_empty():
		return 0.0
	var h_a: float = civ_environmental_hardship(world, civ)
	var h_b: float = civ_environmental_hardship(world, other)
	var scarcity: float = maxf(0.0, h_a - 0.22) + maxf(0.0, h_b - 0.22)
	if scarcity <= 0.0:
		return 0.0
	return -clampf(scarcity * 10.0, 0.0, 5.0)


static func monthly_step(world: WorldState) -> void:
	if world == null:
		return
	if world.planet.is_empty():
		ensure_world(world)
	if world.settlements.is_empty() and world.tick_count == 0:
		ensure_world(world)
	var _pt: int = Time.get_ticks_usec() if Prof.enabled else 0
	for r: RegionState in world.regions:
		if r.eco_cooldown > 0:
			r.eco_cooldown -= 1
		if r.discovery_cooldown > 0:
			r.discovery_cooldown -= 1
		if not r.land:
			continue
		if r.vegetation_climax <= 0.0:
			ensure_region(world, r)
		_monthly_region(world, r)
	if Prof.enabled:
		Prof.add("planet.monthly", _pt)


static func _monthly_region(world: WorldState, r: RegionState) -> void:
	r.snow = snow_step_for(r.temp_current, r.rain_current, r.snow)
	r.wind = _wind_for(world, r, world.month)
	r.vegetation = clampf(r.vegetation + (vegetation_target_for(world, r) - r.vegetation) * float(ECOLOGY["vegetation_rate"]), float(ECOLOGY["vegetation_min"]), float(ECOLOGY["vegetation_max"]))
	r.weather = weather_condition_for(r)
	r.weather_intensity = _weather_intensity_for(r)


static func quarterly_step(world: WorldState, season_idx: int, cycle_rain: float) -> void:
	var _pt: int = Time.get_ticks_usec() if Prof.enabled else 0
	if world.planet.is_empty():
		ensure_world(world)
	var protected: bool = false
	for r: RegionState in world.regions:
		if not r.land:
			continue
		if r.vegetation_climax <= 0.0:
			ensure_region(world, r)
		_quarterly_region(world, r, season_idx, cycle_rain, protected)
	_update_global_indices(world)
	if Prof.enabled:
		Prof.add("planet.quarterly", _pt)


static func _quarterly_region(world: WorldState, r: RegionState, season_idx: int, cycle_rain: float, _unused: bool) -> void:
	var e: Dictionary = ECOLOGY
	var civ: CivilizationState = world.civ(r.owner) if r.owner >= 0 else null
	var s: SettlementState = world.settlement(r.settlement_id) if r.settlement_id >= 0 else null
	if s != null:
		civ = world.civ(s.civ_id)
	var soil_rec: float = clampf(civ.modifier("soil_recovery"), 0.0, 1.0) if civ != null else 0.0
	var forest_rec: float = clampf(civ.modifier("forest_recovery"), 0.0, 1.0) if civ != null else 0.0
	var water_eff: float = clampf(civ.modifier("water_efficiency"), 0.0, 1.0) if civ != null else 0.0
	var drought_res: float = clampf(civ.modifier("drought_resistance"), 0.0, 1.0) if civ != null else 0.0
	var use: float = land_use_pressure(world, r)
	# Water table: recharge from rain, rivers and lakes, drawdown from people and drought.
	var coast_lake: float = 0.0
	if r.river or r.biome == "wetland":
		coast_lake += float(e["water_table_river"])
	elif world.is_coastal(r.id):
		coast_lake += float(e["water_table_lake"])
	var recharge: float = 0.002 + clampf(r.moisture, 0.0, 1.0) * float(e["water_table_recharge"]) * clampf(cycle_rain * (0.75 + 0.25 * (1.0 - drought_res)), 0.55, 1.25) + coast_lake * clampf(0.5 + r.moisture * 0.8, 0.4, 1.25)
	var draw: float = float(e["water_table_draw_base"]) + use * float(e["water_table_draw_use"]) * (1.0 - 0.45 * water_eff)
	if r.anomaly == "drought":
		draw += float(e["water_table_drought"]) * r.anomaly_severity * (1.0 - 0.35 * drought_res)
	if r.temp_current > 25.0:
		draw += float(e["water_table_heat"]) * clampf((r.temp_current - 25.0) / 12.0, 0.0, 1.0)
	r.water_table = clampf(r.water_table + recharge - draw, float(e["water_table_floor"]), float(e["water_table_ceil"]))
	# Erosion: controlled by plant cover, slope, rain, land use and conservation.
	var slope: float = clampf((r.elevation - 0.35) * 2.0, 0.0, 1.0)
	var rain_f: float = clampf(r.rain_current / 12.0, 0.15, 2.2)
	var protect: float = clampf(0.25 + 0.55 * clampf(r.vegetation, 0.0, 1.0) + 0.65 * clampf(r.forest, 0.0, 1.0), 0.25, 1.35)
	var loss: float = (float(e["erosion_base"]) + float(e["erosion_slope"]) * slope * rain_f + float(e["erosion_use"]) * use * rain_f + float(e["erosion_rain"]) * maxf(0.0, rain_f - 0.75)) / protect
	loss *= 1.0 - 0.40 * soil_rec
	var heal: float = (float(e["erosion_heal"]) + 0.0016 * maxf(0.0, 1.0 - use) + float(e["erosion_forest_heal"]) * clampf(r.forest, 0.0, 1.0)) * (1.0 + 0.50 * soil_rec)
	if r.anomaly == "flood":
		loss += 0.004 * r.anomaly_severity
	r.erosion = clampf(r.erosion + loss - heal, 0.0, float(e["erosion_max"]))
	# Human fuelwood and field clearing; conservation reduces the cut.
	if r.forest > 0.06:
		var cut: float = 0.0
		if s != null:
			cut += s.population * float(e["fuel_forest_per_pop"]) * (1.0 - 0.45 * forest_rec)
			if use > 0.25:
				cut += float(e["clearing_forest"]) * clampf(use - 0.2, 0.0, 0.6) * (1.0 - 0.40 * forest_rec)
		if cut > 0.0:
			r.forest = clampf(r.forest - cut, 0.02, 0.98)
	# Wildlife: feeding, reproduction, predation, movement and disease.
	_wildlife_quarter(world, r, civ, s, use)
	# Habitat state, degradation and rare biome conversion.
	_update_ecosystem_state(world, r, s, civ)
	# Cause-driven natural events.
	_planet_events(world, r, s, civ, season_idx, cycle_rain)


static func _wildlife_quarter(world: WorldState, r: RegionState, _civ: CivilizationState, s: SettlementState, use: float = -1.0) -> void:
	var e: Dictionary = ECOLOGY
	var use_p: float = use if use >= 0.0 else land_use_pressure(world, r)
	var cap_g: float = wildlife_capacity(world, r, "grazers", use_p)
	var cap_p: float = wildlife_capacity(world, r, "predators", use_p)
	var cap_b: float = wildlife_capacity(world, r, "birds", use_p)
	var cap_f: float = wildlife_capacity(world, r, "fish", use_p)
	var g: float = clampf(float(r.wildlife.get("grazers", 0.0)), 0.0, float(e["wildlife_max"]))
	var p: float = clampf(float(r.wildlife.get("predators", 0.0)), 0.0, float(e["wildlife_max"]))
	var b: float = clampf(float(r.wildlife.get("birds", 0.0)), 0.0, float(e["wildlife_max"]))
	var f: float = clampf(float(r.wildlife.get("fish", 0.0)), 0.0, float(e["wildlife_max"]))
	var repro: float = float(e["wildlife_repro"])
	# Feeding: grazers crop vegetation; predators follow prey; birds track plant life.
	var grazing: float = g * 0.016
	r.vegetation = clampf(r.vegetation - grazing, float(e["vegetation_min"]), float(e["vegetation_max"]))
	var prey_factor: float = clampf(g / 0.28, 0.15, 1.25)
	var pred_growth: float = repro * 0.82 * p * (1.0 - p / maxf(cap_p, 0.04)) * prey_factor
	var predation: float = minf(g * 0.45, p * float(e["wildlife_predation"]))
	g = g + repro * g * (1.0 - g / maxf(cap_g, 0.04)) - predation
	if g < 0.02:
		p = maxf(0.0, p - p * 0.18)
	p = p + pred_growth
	var water_ok: float = clampf(water_availability(r) * 1.15, 0.2, 1.05)
	var bird_growth: float = repro * 1.05 * b * (1.0 - b / maxf(cap_b, 0.04)) * clampf(0.45 + 0.7 * r.vegetation, 0.25, 1.2)
	var fish_growth: float = repro * 0.95 * f * (1.0 - f / maxf(cap_f, 0.04)) * water_ok * clampf(1.0 - r.pollution * 0.8, 0.1, 1.0)
	b += bird_growth
	f += fish_growth
	# Seasonal migration and local movement to better habitat.
	var moved: float = 0.0
	var caps: Dictionary = {"grazers": cap_g, "predators": cap_p, "birds": cap_b, "fish": cap_f}
	for sp: String in SPECIES:
		var cur: float = 0.0
		match sp:
			"grazers": cur = g
			"predators": cur = p
			"birds": cur = b
			"fish": cur = f
		var cap: float = float(caps[sp])
		cur = _move_species(world, r, sp, cur, cap, use_p)
		moved += absf(cur - (g if sp == "grazers" else (p if sp == "predators" else (b if sp == "birds" else f))))
		match sp:
			"grazers": g = cur
			"predators": p = cur
			"birds": b = cur
			"fish": f = cur
	r.wildlife["grazers"] = clampf(g, 0.0, float(e["wildlife_max"]))
	r.wildlife["predators"] = clampf(p, 0.0, float(e["wildlife_max"]))
	r.wildlife["birds"] = clampf(b, 0.0, float(e["wildlife_max"]))
	r.wildlife["fish"] = clampf(f, 0.0, float(e["wildlife_max"]))
	var ratio_sum: float = 0.0
	for sp2: String in SPECIES:
		ratio_sum += clampf(float(r.wildlife.get(sp2, 0.0)) / maxf(float(caps[sp2]), 0.05), 0.0, 1.2)
	r.wildlife_health = clampf(r.wildlife_health + (clampf(ratio_sum / 4.0, 0.0, 1.0) - r.wildlife_health) * 0.20, 0.0, 1.0)
	if moved > float(e["migration_event_min"]) and r.eco_cooldown <= 0 and _roll(world, 31, r.id) < float(e["migration_event_chance"]):
		_wildlife_migration_event(world, r, s, moved)


static func _move_species(world: WorldState, r: RegionState, species: String, cur: float, cap: float, pressure: float = -1.0) -> float:
	var e: Dictionary = ECOLOGY
	var winter_birds: bool = species == "birds" and (r.snow > 0.30 or r.temp_current < 2.0)
	if cur <= cap * 1.06 and not winter_birds:
		return cur
	var best: RegionState = null
	var best_pressure: float = 0.0
	var best_score: float = -1.0
	for nid: int in r.neighbors:
		var nr: RegionState = world.region(nid)
		if nr == null or not nr.land:
			continue
		if species == "fish" and not (nr.river or nr.biome == "wetland" or world.is_coastal(nr.id)):
			continue
		var np: float = land_use_pressure(world, nr)
		var ncap: float = wildlife_capacity(world, nr, species, np)
		var npop: float = float(nr.wildlife.get(species, 0.0))
		var room: float = ncap - npop
		if room <= 0.02:
			continue
		var score: float = room
		if species == "birds":
			# Birds favor warmer, snow-free districts in the cold season.
			score += (nr.temp_current - r.temp_current) * 0.02 - (nr.snow - r.snow) * 0.20
			if winter_birds and nr.snow >= r.snow - 0.05:
				continue
		if score > best_score:
			best_score = score
			best = nr
			best_pressure = np
	if best == null:
		return cur
	var amount: float = 0.0
	if winter_birds:
		amount = cur * float(e["wildlife_move"])
	if cur > cap * 1.06:
		amount = maxf(amount, minf(cur * float(e["wildlife_move"]), cur - cap))
	if amount <= 0.0001:
		return cur
	var nroom: float = maxf(0.0, wildlife_capacity(world, best, species, best_pressure) - float(best.wildlife.get(species, 0.0)))
	amount = minf(amount, nroom)
	if amount <= 0.0001:
		return cur
	best.wildlife[species] = clampf(float(best.wildlife.get(species, 0.0)) + amount, 0.0, float(e["wildlife_max"]))
	return maxf(0.0, cur - amount)


static func _update_ecosystem_state(world: WorldState, r: RegionState, s: SettlementState, civ: CivilizationState) -> void:
	var e: Dictionary = ECOLOGY
	r.habitat_health = habitat_quality(world, r)
	if r.eco_stage in ["", "healthy"] and r.habitat_health < float(e["habitat_degraded"]):
		r.eco_stage = "degraded"
		r.eco_event_year = world.year
		world.planet["degraded_regions"] = int(world.planet.get("degraded_regions", 0)) + 1
		var loc: String = s.name if s != null else "the wildlands of District %d,%d" % [r.x + 1, r.y + 1]
		var causes: Array[String] = [
			"Plant cover fell to %d%% and forest cover to %d%%." % [int(round(r.vegetation * 100.0)), int(round(r.forest * 100.0))],
			"Erosion reached %d%% and ground water stood at %d%%." % [int(round(r.erosion * 100.0)), int(round(water_availability(r) * 100.0))],
		]
		if r.pollution > 0.15:
			causes.append("Pollution added %d%% stress to the soil and water." % int(round(r.pollution * 100.0)))
		var eid: int = world.record_event("environment", "Ecosystem under strain in %s" % (s.name if s != null else "District %d,%d" % [r.x + 1, r.y + 1]),
			"Land around %s is losing soil and plant life. Fields, game and water supplies will suffer unless the land can recover." % loc,
			2, {"region_id": r.id, "settlement_id": s.id if s != null else -1, "civ_ids": [civ.id] if civ != null else [],
				"causes": causes, "cause_ids": [r.anomaly_event] if r.anomaly_event > 0 else [],
				"immediate": "Erosion feeds on itself as cover declines; wildlife and crop yields fall.",
				"location": s.name if s != null else "Wildlands", "icon": "leaf"})
		r.eco_event_id = eid
		_faith_rite(world, r, s, civ, "degraded", str(causes[0]), eid)
	elif r.eco_stage == "degraded" and r.habitat_health > float(e["habitat_recovered"]):
		r.eco_stage = "healthy"
		world.planet["recovered_regions"] = int(world.planet.get("recovered_regions", 0)) + 1
		var loc2: String = s.name if s != null else "District %d,%d" % [r.x + 1, r.y + 1]
		var recovery_cause: String = "Lower erosion, restored plant cover (%d%%) and better water (%d%%) let the habitat recover." % [int(round(r.vegetation * 100.0)), int(round(water_availability(r) * 100.0))]
		var rec_eid: int = world.record_event("environment", "Ecosystem recovers in %s" % (s.name if s != null else "District %d,%d" % [r.x + 1, r.y + 1]),
			"Plant cover, soil and water have recovered enough around %s for wildlife and farms to return." % loc2,
			1, {"region_id": r.id, "settlement_id": s.id if s != null else -1, "civ_ids": [civ.id] if civ != null else [],
				"causes": [recovery_cause],
				"cause_ids": [r.eco_event_id] if r.eco_event_id > 0 else [],
				"immediate": "Erosion slows and wildlife capacity rises again.", "location": s.name if s != null else "Wildlands", "icon": "leaf"})
		_faith_rite(world, r, s, civ, "recovery", recovery_cause, rec_eid)
		r.eco_event_id = 0
	if r.biome in ["grassland", "savanna", "mediterranean"] and r.erosion > float(e["desert_erosion"]) and r.moisture < float(e["desert_moisture"]) and r.vegetation < float(e["desert_vegetation"]) and r.eco_cooldown <= 0:
		var old_biome: String = r.biome_display()
		r.biome = "desert"
		r.forest_climax = minf(r.forest_climax, 0.06)
		r.vegetation_climax = float(BIOME_VEGETATION["desert"])
		r.base_fertility = clampf(r.base_fertility * 0.55, 0.02, 1.2)
		r.fertility = r.base_fertility * r.soil_health
		r.eco_stage = "desert"
		r.eco_cooldown = 120
		world.planet["degraded_regions"] = int(world.planet.get("degraded_regions", 0)) + 1
		var loc3: String = s.name if s != null else "District %d,%d" % [r.x + 1, r.y + 1]
		var desert_cause: String = "Erosion reached %d%%, moisture fell to %d%% and plant cover to %d%%." % [int(round(r.erosion * 100.0)), int(round(r.moisture * 100.0)), int(round(r.vegetation * 100.0))]
		var des_eid: int = world.record_event("environment", "Desert claims the land around %s" % (s.name if s != null else "District %d,%d" % [r.x + 1, r.y + 1]),
			"Erosion and drought have stripped the topsoil around %s. The district is now %s instead of %s." % [loc3, "Desert", old_biome.to_lower()],
			3, {"region_id": r.id, "settlement_id": s.id if s != null else -1, "civ_ids": [civ.id] if civ != null else [],
				"causes": [desert_cause],
				"cause_ids": [r.eco_event_id] if r.eco_event_id > 0 else [],
				"immediate": "The district's fertility falls sharply and hardy dry-land species replace the old growth.",
				"location": s.name if s != null else "Wildlands", "icon": "sun"})
		_faith_rite(world, r, s, civ, "degraded", desert_cause, des_eid)
		r.eco_event_id = 0


static func _wildlife_migration_event(world: WorldState, r: RegionState, s: SettlementState, moved: float) -> void:
	r.eco_cooldown = maxi(r.eco_cooldown, 12)
	world.planet["migrations"] = int(world.planet.get("migrations", 0)) + 1
	var loc: String = s.name if s != null else "District %d,%d" % [r.x + 1, r.y + 1]
	var cold: bool = r.snow > 0.30 or r.temp_current < 2.0
	var title: String = "Birds leave %s for warmer country" % loc if cold else "Great herds move beyond %s" % loc
	var text: String = "Flocks are moving out of %s as snow deepens and food grows scarce. They will return with the spring." % loc if cold else "Grazers and birds are moving out of %s toward neighbouring districts with better cover and water." % loc
	world.record_event("environment", title, text, 1, {"region_id": r.id, "settlement_id": s.id if s != null else -1,
		"civ_ids": [s.civ_id] if s != null else ([r.owner] if r.owner >= 0 else []),
		"causes": ["Snow cover is %d%%, plant cover %d%% and wind %d%%." % [int(round(r.snow * 100.0)), int(round(r.vegetation * 100.0)), int(round(r.wind * 100.0))]],
		"cause_ids": [r.anomaly_event] if r.anomaly_event > 0 else [],
		"immediate": "Wildlife density shifts to neighbouring habitats; local forage falls this season.",
		"location": loc, "icon": "bird"})


static func _planet_events(world: WorldState, r: RegionState, s: SettlementState, civ: CivilizationState, _season_idx: int, _cycle_rain: float) -> void:
	var ev: Dictionary = EVENTS
	# Severe weather: blizzards in cold snowy districts and dust storms in dry ones.
	if r.anomaly_months <= 0 and r.disaster_cooldown <= 0:
		var sev_t: float = 0.0
		var kind: String = ""
		if r.temp_current <= 1.0 and r.snow >= 0.32 and r.wind >= 0.46:
			sev_t = float(ev["severe_weather_chance"]) * clampf(r.snow * r.wind * 2.2, 0.2, 1.6) * (0.65 + 0.35 * clampf(r.rain_current / 8.0, 0.0, 1.0))
			kind = "blizzard"
		elif r.biome in ["desert", "savanna", "grassland"] and r.moisture < 0.24 and r.vegetation < 0.32 and r.wind >= 0.55:
			sev_t = float(ev["severe_weather_chance"]) * clampf(r.wind * (0.35 - r.moisture) * 4.0, 0.2, 1.5)
			kind = "dust_storm"
		if kind != "" and (s == null and r.owner < 0):
			sev_t *= 0.55
		if kind != "" and s != null and s.population < float(ev["severe_weather_min_pop"]) and r.owner < 0:
			sev_t = 0.0
		if kind != "" and _roll(world, 11, r.id) < sev_t:
			_spawn_severe_weather(world, r, s, civ, kind)
	# Crop blight in warm, damp districts with cultivated fields.
	if r.eco_cooldown <= 0 and s != null:
		var cropland: float = float(s.buildings.get("cropland", 0)) + float(s.buildings.get("market_garden", 0)) * 0.6 + float(s.buildings.get("orchard", 0)) * 0.5
		if cropland > 0.0 and r.temp_current > 8.0:
			var chance: float = float(ev["blight_chance"]) * clampf(cropland, 0.5, 4.0) * clampf(0.35 + r.moisture * 1.1, 0.2, 1.5) * clampf(0.45 + r.rain_current / 14.0, 0.35, 1.4) * clampf(1.25 - r.vegetation * 0.35, 0.6, 1.2)
			if _roll(world, 23, r.id) < chance:
				var sev: float = rng_range_hash(world, 29, r.id, float(ev["blight_severity_min"]), float(ev["blight_severity_max"]))
				var months: int = _roll_int(world, 37, r.id, int(ev["blight_months_min"]), int(ev["blight_months_max"]))
				spawn_crop_blight(world, r, s, sev, months)
				return
	# Wildlife disease in crowded, stressed populations.
	if r.eco_cooldown <= 0 and _wildlife_density_ratio(world, r) > 0.92 and r.temp_current > 4.0:
		var density: float = _wildlife_density_ratio(world, r)
		var chance2: float = float(ev["wildlife_disease_chance"]) * clampf((density - 0.75) * 2.2, 0.2, 1.8) * clampf(0.5 + r.moisture * 0.9, 0.3, 1.4) * clampf(1.3 - r.wildlife_health * 0.5, 0.5, 1.2)
		if _roll(world, 43, r.id) < chance2:
			var sev2: float = rng_range_hash(world, 47, r.id, float(ev["wildlife_plague_severity_min"]), float(ev["wildlife_plague_severity_max"]))
			spawn_wildlife_plague(world, r, sev2)
			return
	# Resource discoveries (prospecting, erosion exposing seams, technology).
	if r.discovery_cooldown <= 0 and _roll(world, 53, r.id) < _discovery_chance(world, r):
		var key: String = _pick_discovery_key(world, r)
		var amount: float = rng_range_hash(world, 59, r.id, float(ev["discovery_amount_min"]), float(ev["discovery_amount_max"]))
		discover_resource(world, r, key, amount)


static func rng_range_hash(world: WorldState, salt: int, rid: int, lo: float, hi: float) -> float:
	return lo + (hi - lo) * _roll(world, salt, rid)


static func _wildlife_density_ratio(world: WorldState, r: RegionState) -> float:
	var total: float = 0.0
	var cap_total: float = 0.0
	for sp: String in SPECIES:
		total += clampf(float(r.wildlife.get(sp, 0.0)), 0.0, 1.25)
		cap_total += maxf(0.05, wildlife_capacity(world, r, sp))
	return total / maxf(cap_total, 0.05)


static func _discovery_chance(world: WorldState, r: RegionState) -> float:
	var chance: float = float(EVENTS["discovery_chance"])
	# Higher rock potential and technology raise prospecting success.
	var potential: float = clampf((r.elevation - 0.25) * 1.5, 0.0, 1.0) + (0.25 if r.biome == "mountains" else 0.0) + (0.15 if r.river else 0.0)
	chance *= 0.65 + potential
	if world.era_index > 0:
		chance *= 1.0 + 0.16 * float(world.era_index)
	var owner_civ: CivilizationState = world.civ(r.owner) if r.owner >= 0 else null
	if owner_civ != null:
		chance *= 1.0 + 0.08 * float(owner_civ.techs.size())
		if owner_civ.modifier("mine_output") > 0.0:
			chance *= 1.2
	r.discovery_cooldown = int(EVENTS["discovery_cooldown"])
	return clampf(chance, 0.0, 0.01)


static func _pick_discovery_key(world: WorldState, r: RegionState) -> String:
	var weights: Array = []
	for key: String in MINERAL_KEYS:
		var cur: float = float(r.deposits.get(key, 0.0))
		var w: float = maxf(0.05, 0.9 - cur)
		match key:
			"stone":
				w *= 0.6 + r.elevation * 1.2
			"clay":
				w *= 1.2 if (r.river or r.biome == "wetland") else 0.35
			"iron_ore", "copper_ore", "coal":
				w *= 0.25 + clampf((r.elevation - 0.3) * 2.0, 0.0, 1.4) + (0.5 if r.biome == "mountains" else 0.0)
		weights.append(w)
	var roll: float = _roll(world, 61, r.id)
	var acc: float = 0.0
	var total: float = 0.0
	for w2: Variant in weights:
		total += float(w2)
	var target: float = roll * total
	for i: int in range(MINERAL_KEYS.size()):
		acc += float(weights[i])
		if target <= acc:
			return MINERAL_KEYS[i]
	return MINERAL_KEYS[0]


static func _spawn_severe_weather(world: WorldState, r: RegionState, s: SettlementState, civ: CivilizationState, kind: String) -> int:
	var ev: Dictionary = EVENTS
	var sev: float = rng_range_hash(world, 67, r.id, 0.32, 0.82)
	var duration: int = _roll_int(world, 71, r.id, 1, 2)
	var loc: String = s.name if s != null else "the wildlands of District %d,%d" % [r.x + 1, r.y + 1]
	var title: String = ""
	var text: String = ""
	var causes: Array[String] = []
	var immediate: String = ""
	if kind == "blizzard":
		title = "Blizzard buries %s" % loc if s != null else "Blizzard sweeps %s" % loc
		text = "Driven snow has closed roads, buried roofs and frozen pastures around %s. The storm is expected to last about %d month(s)." % [loc, duration]
		causes.append("Cold air (%.0f°C), snow cover at %d%% and wind at %d%% combined into a blizzard." % [r.temp_current, int(round(r.snow * 100.0)), int(round(r.wind * 100.0))])
		immediate = "Crop work and travel stop; exposed people and buildings suffer."
		if s != null:
			s.infrastructure = maxf(2.0, s.infrastructure - float(ev["severe_weather_infra"]) * sev)
	else:
		title = "Dust storm scours %s" % loc if s != null else "Dust storm sweeps %s" % loc
		text = "Dry soil has lifted into a stinging dust storm around %s, stripping fields and burying paths. The storm is expected to last about %d month(s)." % [loc, duration]
		causes.append("Moisture stood at %d%%, plant cover at %d%% and wind at %d%%." % [int(round(r.moisture * 100.0)), int(round(r.vegetation * 100.0)), int(round(r.wind * 100.0))])
		immediate = "Topsoil blows away, crops suffer and roads fill with dust."
		r.soil_health = clampf(r.soil_health - float(ev["dust_soil_loss"]) * sev, 0.3, 1.12)
		r.vegetation = clampf(r.vegetation - float(ev["dust_vegetation_loss"]) * sev, float(ECOLOGY["vegetation_min"]), 1.0)
		r.erosion = clampf(r.erosion + float(ev["dust_erosion_gain"]) * sev, 0.0, 1.0)
		if s != null:
			s.infrastructure = maxf(2.0, s.infrastructure - 3.0 * sev)
	var deaths: float = 0.0
	if s != null:
		deaths = EnvironmentSim.disaster_deaths_for("storm", s.population, sev)
		EnvironmentSim._kill_population(s, deaths)
		immediate += " About %d people died." % int(round(deaths))
	r.anomaly = "storm"
	r.anomaly_severity = clampf(sev, 0.1, 1.0)
	r.anomaly_months = maxi(1, duration)
	r.disaster_cooldown = 8
	r.eco_cooldown = maxi(r.eco_cooldown, 8)
	world.planet["severe_weather"] = int(world.planet.get("severe_weather", 0)) + 1
	var eid: int = world.record_event("disaster", title, text, 3 if sev >= 0.62 else 2, {
		"region_id": r.id, "settlement_id": s.id if s != null else -1, "civ_ids": [civ.id] if civ != null else [],
		"causes": causes, "immediate": immediate, "location": s.name if s != null else "Wildlands", "icon": "storm"})
	r.anomaly_event = eid
	if s != null:
		s.add_history("Year %d — %s." % [world.year, title])
	return eid


static func spawn_crop_blight(world: WorldState, r: RegionState, s: SettlementState, severity: float, months: int) -> int:
	if world == null or r == null or s == null:
		return 0
	if world.planet.is_empty():
		ensure_world(world)
	var sev: float = clampf(severity, 0.1, 1.0)
	var dur: int = maxi(1, months)
	var cause_text: String = "Warm, damp weather (moisture %d%%, rain %.1f mm) and dense fields let blight spread." % [int(round(r.moisture * 100.0)), r.rain_current]
	EconomySim._set_disruption(world, s, "farm", "Crop blight", sev, dur, cause_text)
	r.vegetation = clampf(r.vegetation - float(ECOLOGY["blight_vegetation_loss"]) * sev, float(ECOLOGY["vegetation_min"]), 1.0)
	r.soil_health = clampf(r.soil_health - float(ECOLOGY["blight_soil_loss"]) * sev, 0.3, 1.12)
	r.eco_cooldown = maxi(r.eco_cooldown, 18)
	world.planet["blights"] = int(world.planet.get("blights", 0)) + 1
	var civ: CivilizationState = world.civ(s.civ_id)
	var causes: Array[String] = [cause_text, "Cultivated fields covered %d building level(s) around %s." % [int(s.buildings.get("cropland", 0)) + int(s.buildings.get("market_garden", 0)) + int(s.buildings.get("orchard", 0)), s.name]]
	if r.anomaly_event > 0:
		causes.append("%s had already weakened the plants." % r.anomaly_display())
	var eid: int = world.record_event("disaster", "Crop blight strikes %s" % s.name,
		"A fungal blight is spreading through the fields of %s. Yields will fall while farmers burn infected stalks and resow." % s.name,
		3 if sev >= 0.6 else 2, {"region_id": r.id, "settlement_id": s.id, "civ_ids": [s.civ_id] if civ != null else [],
			"causes": causes, "cause_ids": [r.anomaly_event] if r.anomaly_event > 0 else [],
			"immediate": "Farm output falls for about %d months; food prices may rise." % dur,
			"location": s.name, "icon": "grain"})
	s.add_history("Year %d — Crop blight struck the fields." % world.year)
	_faith_rite(world, r, s, civ, "blight", cause_text, eid)
	return eid


static func spawn_wildlife_plague(world: WorldState, r: RegionState, severity: float) -> int:
	if world == null or r == null or not r.land:
		return 0
	if world.planet.is_empty():
		ensure_world(world)
	var sev: float = clampf(severity, 0.1, 1.0)
	var loss: float = clampf(float(ECOLOGY["plague_loss_base"]) + float(ECOLOGY["plague_loss_severity"]) * sev, 0.1, 0.8)
	var density: float = _wildlife_density_ratio(world, r)
	for sp: String in SPECIES:
		var cur: float = float(r.wildlife.get(sp, 0.0))
		var after: float = cur * (1.0 - loss)
		r.wildlife[sp] = clampf(after, 0.0, float(ECOLOGY["wildlife_max"]))
	r.wildlife_health = clampf(minf(r.wildlife_health, 0.35 + 0.35 * (1.0 - sev)), 0.05, 1.0)
	r.eco_cooldown = maxi(r.eco_cooldown, 18)
	world.planet["wildlife_plagues"] = int(world.planet.get("wildlife_plagues", 0)) + 1
	var s: SettlementState = world.settlement(r.settlement_id) if r.settlement_id >= 0 else null
	var civ: CivilizationState = null
	if s != null:
		civ = world.civ(s.civ_id)
	elif r.owner >= 0:
		civ = world.civ(r.owner)
	var loc: String = s.name if s != null else "the wildlands of District %d,%d" % [r.x + 1, r.y + 1]
	var causes: Array[String] = [
		"Wildlife was crowded at %d%% of local habitat capacity." % int(round(density * 100.0)),
		"Warm, damp conditions (%.0f°C, moisture %d%%) let sickness spread quickly." % [r.temp_current, int(round(r.moisture * 100.0))],
	]
	if r.pollution > 0.15:
		causes.append("Polluted water and ground weakened the animals.")
	var eid: int = world.record_event("environment", "Wildlife plague sweeps %s" % loc,
		"A wasting sickness has killed or driven off many animals around %s. Herds, birds and fish will be scarce for seasons." % loc,
		2, {"region_id": r.id, "settlement_id": s.id if s != null else -1, "civ_ids": [civ.id] if civ != null else [],
			"causes": causes, "cause_ids": [r.anomaly_event] if r.anomaly_event > 0 else [],
			"immediate": "About %d%% of local wildlife was lost; forage and hunting suffer." % int(round(loss * 100.0)),
			"location": s.name if s != null else "Wildlands", "icon": "fever"})
	if s != null:
		s.add_history("Year %d — Wildlife plague struck the district." % world.year)
	_faith_rite(world, r, s, civ, "plague", str(causes[0]), eid)
	return eid


static func _faith_rite(world: WorldState, r: RegionState, s: SettlementState, civ: CivilizationState, kind: String, cause_text: String, cause_eid: int) -> int:
	if world == null or civ == null or r == null:
		return 0
	var rid: int = -1
	if s != null and typeof(s.faith_mix) == TYPE_DICTIONARY and not (s.faith_mix as Dictionary).is_empty():
		var best_share: float = -1.0
		for k: Variant in s.faith_mix:
			var sh: float = float(s.faith_mix[k])
			if sh > best_share:
				best_share = sh
				rid = int(str(k))
	if rid < 0:
		rid = civ.religion_id
	var rel: Dictionary = {}
	for rr: Variant in world.religions:
		if typeof(rr) == TYPE_DICTIONARY and int((rr as Dictionary).get("id", -1)) == rid:
			rel = rr
			break
	if rel.is_empty():
		return 0
	var rites: Dictionary = {"blight": "Blessing of the blighted fields", "plague": "Vigil for the herd and the wild", "degraded": "Litany for the wounded land", "recovery": "Rite of thanks for the healed land"}
	var rite: String = str(rites.get(kind, "Prayer for the land"))
	var faith_rites: Array = []
	if typeof(rel.get("faith_rites")) == TYPE_ARRAY:
		faith_rites = (rel.get("faith_rites") as Array).duplicate()
	if not faith_rites.has(rite) and faith_rites.size() < 12:
		faith_rites.append(rite)
	rel["faith_rites"] = faith_rites
	rel["environmental_rites"] = int(rel.get("environmental_rites", 0)) + 1
	var loc: String = s.name if s != null else "District %d,%d" % [r.x + 1, r.y + 1]
	var title: String = ""
	var immediate: String = "The rite joins the faith's environmental rites and turns public grief into shared observance."
	match kind:
		"blight":
			title = "Faithful bless the blighted fields of %s" % loc
		"plague":
			title = "Vigil kept for the wild creatures of %s" % loc
		"recovery":
			title = "Thanksgiving rite for the healed land of %s" % loc
		_:
			title = "Clergy call a litany for the wounded land of %s" % loc
			immediate = "The rite joins the faith's environmental rites as people ask for the land to heal."
	var causes: Array[String] = [cause_text, "The %s faith of %s answered the loss with a rite for the land." % [str(rel.get("name", "local")), civ.name]]
	var eid: int = world.record_event("religion", title,
		"%s gathered around %s as the %s faith answered the suffering of the land with the %s." % [str(rel.get("name", "The faithful")), loc, str(rel.get("name", "local")), rite],
		1, {"region_id": r.id, "settlement_id": s.id if s != null else -1, "civ_ids": [civ.id],
			"causes": causes, "cause_ids": [cause_eid] if cause_eid > 0 else [], "immediate": immediate,
			"location": loc, "icon": "faith"})
	return eid


static func discover_resource(world: WorldState, r: RegionState, key: String, amount: float) -> int:
	if world == null or r == null or not r.land or not MINERAL_KEYS.has(key):
		return 0
	if world.planet.is_empty():
		ensure_world(world)
	var old: float = float(r.deposits.get(key, 0.0))
	var new_richness: float = clampf(old + maxf(0.02, amount), 0.0, 0.96)
	if new_richness <= old + 0.001:
		return 0
	r.deposits[key] = new_richness
	r.deposit_max[key] = maxf(float(r.deposit_max.get(key, 0.0)), new_richness)
	r.discovery_cooldown = int(EVENTS["discovery_cooldown"])
	world.planet["discoveries"] = int(world.planet.get("discoveries", 0)) + 1
	var s: SettlementState = world.settlement(r.settlement_id) if r.settlement_id >= 0 else null
	var civ: CivilizationState = null
	if s != null:
		civ = world.civ(s.civ_id)
	elif r.owner >= 0:
		civ = world.civ(r.owner)
	var loc: String = s.name if s != null else "District %d,%d" % [r.x + 1, r.y + 1]
	var res_name: String = GameData.resource_name(key)
	var causes: Array[String] = [
		"Prospectors read the geology of %s (elevation %d%%)." % [loc, int(round(r.elevation * 100.0))],
		"Erosion and weathering exposed a new seam in ground that was %d%% mapped." % int(round(old * 100.0)),
	]
	if world.era_index > 0:
		causes.append("Better mining knowledge in the %s made the find possible." % world.era_name)
	var immediate: String = "District %s richness rises from %d%% to %d%%." % [res_name, int(round(old * 100.0)), int(round(new_richness * 100.0))]
	if civ != null:
		civ.prestige += 1.5
		civ.diplomatic_influence = clampf(civ.diplomatic_influence + 0.8, 0.0, 100.0)
		if s != null:
			s.add_history("Year %d — New %s deposits found." % [world.year, res_name])
	var eid: int = world.record_event("economy", "New %s deposits found near %s" % [res_name, loc],
		"Miners have found a fresh vein of %s in %s. The district can support more extraction." % [res_name, loc],
		2, {"region_id": r.id, "settlement_id": s.id if s != null else -1, "civ_ids": [civ.id] if civ != null else [],
			"causes": causes, "immediate": immediate, "location": s.name if s != null else "Wildlands", "icon": "pick"})
	return eid


static func _update_global_indices(world: WorldState) -> void:
	if world == null or world.planet.is_empty():
		return
	var n: int = 0
	var acc_w: float = 0.0
	var acc_v: float = 0.0
	var acc_e: float = 0.0
	var acc_wa: float = 0.0
	var acc_s: float = 0.0
	for r: RegionState in world.regions:
		if not r.land:
			continue
		n += 1
		acc_w += clampf(r.wildlife_health, 0.0, 1.0)
		acc_v += clampf(r.vegetation, 0.0, 1.0)
		acc_e += clampf(r.erosion, 0.0, 1.0)
		acc_wa += water_availability(r)
		acc_s += clampf(r.snow, 0.0, 1.0)
	if n <= 0:
		return
	world.planet["wildlife_index"] = acc_w / float(n)
	world.planet["vegetation_index"] = acc_v / float(n)
	world.planet["erosion_index"] = acc_e / float(n)
	world.planet["water_index"] = acc_wa / float(n)
	world.planet["snow_index"] = acc_s / float(n)


static func wildlife_summary(r: RegionState) -> String:
	if r == null or not r.land:
		return "No land habitat"
	var bits: Array[String] = []
	for sp: String in SPECIES:
		var label: String = sp.capitalize()
		bits.append("%s %d%%" % [label, int(round(clampf(float(r.wildlife.get(sp, 0.0)) / maxf(float(ECOLOGY["wildlife_max"]), 0.01), 0.0, 1.0) * 100.0))])
	return " · ".join(bits)


static func season_label(world: WorldState) -> String:
	if world == null:
		return ""
	return str(world.season_name())

