class_name RegionState
extends RefCounted
## One hex-shaped region of the world map. Regions own geography, climate,
## resources, environmental health, and political ownership.

var id: int = 0
var x: int = 0
var y: int = 0
var neighbors: Array[int] = []
var land: bool = false
var lake: bool = false
var elevation: float = 0.0
var temperature: float = 12.0
var rainfall: float = 900.0
var biome: String = "ocean"
var fertility: float = 0.0
var base_fertility: float = 0.0
var soil_health: float = 1.0
var forest: float = 0.0
var forest_climax: float = 0.0
var water: float = 0.0
var river: bool = false
var flow_to: int = -1
var deposits: Dictionary = {}
var deposit_max: Dictionary = {}
var pollution: float = 0.0
var moisture: float = 0.5
var owner: int = -1
var settlement_id: int = -1
var anomaly: String = ""
var anomaly_months: int = 0
var anomaly_severity: float = 0.0
var anomaly_event: int = 0
var disaster_cooldown: int = 0
var temp_current: float = 12.0
var rain_current: float = 0.0
# Dynamic planet fields (PlanetSim): local weather and ecology.
var snow: float = 0.0
var wind: float = 0.4
var weather: String = "clear"
var weather_intensity: float = 0.0
var vegetation: float = 0.0
var vegetation_climax: float = 0.0
var erosion: float = 0.0
var water_table: float = 0.5
var wildlife: Dictionary = {}
var wildlife_health: float = 1.0
var habitat_health: float = 0.0
var eco_cooldown: int = 0
var discovery_cooldown: int = 0
var eco_stage: String = ""
var eco_event_year: int = -999
var eco_event_id: int = 0
var owner_history: Array[Dictionary] = []
var was_settled: bool = false
var occupied_from: int = -1
var occupied_year: int = -1


func is_water() -> bool:
	return not land


func is_coastal() -> bool:
	return false  # Set/checked by WorldState because it needs neighbor data.


func biome_display() -> String:
	if lake:
		return "Lake"
	if not land:
		return "Ocean"
	var names: Dictionary = {
		"tundra": "Tundra", "taiga": "Taiga", "temperate_forest": "Temperate Forest",
		"grassland": "Grassland", "mediterranean": "Mediterranean", "desert": "Desert",
		"savanna": "Savanna", "tropical_rainforest": "Tropical Rainforest",
		"wetland": "Wetlands", "mountains": "Mountains"
	}
	return str(names.get(biome, biome.capitalize()))


func effective_fertility() -> float:
	return maxf(0.0, base_fertility * soil_health)


func anomaly_display() -> String:
	if anomaly == "":
		return ""
	var d: Dictionary = GameData.disasters.get(anomaly, {})
	return str(d.get("name", anomaly.capitalize()))


func to_dict() -> Dictionary:
	return {
		"id": id, "x": x, "y": y, "neighbors": neighbors.duplicate(),
		"land": land, "lake": lake, "elevation": elevation, "temperature": temperature,
		"rainfall": rainfall, "biome": biome, "fertility": fertility,
		"base_fertility": base_fertility, "soil_health": soil_health, "forest": forest,
		"forest_climax": forest_climax, "water": water, "river": river, "flow_to": flow_to,
		"deposits": deposits.duplicate(true), "deposit_max": deposit_max.duplicate(true),
		"pollution": pollution, "moisture": moisture, "owner": owner, "settlement_id": settlement_id,
		"anomaly": anomaly, "anomaly_months": anomaly_months,
		"anomaly_severity": anomaly_severity, "anomaly_event": anomaly_event,
		"disaster_cooldown": disaster_cooldown, "temp_current": temp_current,
		"rain_current": rain_current, "snow": snow, "wind": wind, "weather": weather,
		"weather_intensity": weather_intensity, "vegetation": vegetation,
		"vegetation_climax": vegetation_climax, "erosion": erosion, "water_table": water_table,
		"wildlife": wildlife.duplicate(true), "wildlife_health": wildlife_health,
		"habitat_health": habitat_health, "eco_cooldown": eco_cooldown,
		"discovery_cooldown": discovery_cooldown, "eco_stage": eco_stage,
		"eco_event_year": eco_event_year, "eco_event_id": eco_event_id,
		"owner_history": owner_history.duplicate(true),
		"was_settled": was_settled, "occupied_from": occupied_from,
		"occupied_year": occupied_year
	}


static func from_dict(d: Dictionary) -> RegionState:
	var r: RegionState = RegionState.new()
	r.id = int(d.get("id", 0))
	r.x = int(d.get("x", 0))
	r.y = int(d.get("y", 0))
	r.neighbors.clear()
	for n: Variant in d.get("neighbors", []):
		r.neighbors.append(int(n))
	r.land = bool(d.get("land", false))
	r.lake = bool(d.get("lake", false))
	r.elevation = float(d.get("elevation", 0.0))
	r.temperature = float(d.get("temperature", 12.0))
	r.rainfall = float(d.get("rainfall", 900.0))
	r.biome = str(d.get("biome", "ocean"))
	r.fertility = float(d.get("fertility", 0.0))
	r.base_fertility = float(d.get("base_fertility", 0.0))
	r.soil_health = float(d.get("soil_health", 1.0))
	r.forest = float(d.get("forest", 0.0))
	r.forest_climax = float(d.get("forest_climax", 0.0))
	r.water = float(d.get("water", 0.0))
	r.river = bool(d.get("river", false))
	r.flow_to = int(d.get("flow_to", -1))
	r.deposits.clear()
	for k: Variant in d.get("deposits", {}):
		r.deposits[str(k)] = float(d["deposits"][k])
	r.deposit_max.clear()
	for k: Variant in d.get("deposit_max", {}):
		r.deposit_max[str(k)] = float(d["deposit_max"][k])
	r.pollution = float(d.get("pollution", 0.0))
	r.moisture = clampf(float(d.get("moisture", clampf(r.rainfall / 1100.0, 0.05, 1.0))), 0.0, 1.0)
	r.owner = int(d.get("owner", -1))
	r.settlement_id = int(d.get("settlement_id", -1))
	r.anomaly = str(d.get("anomaly", ""))
	r.anomaly_months = int(d.get("anomaly_months", 0))
	r.anomaly_severity = float(d.get("anomaly_severity", 0.0))
	r.anomaly_event = int(d.get("anomaly_event", 0))
	r.disaster_cooldown = int(d.get("disaster_cooldown", 0))
	r.temp_current = float(d.get("temp_current", r.temperature))
	r.rain_current = float(d.get("rain_current", r.rainfall / 12.0))
	r.snow = float(d.get("snow", 0.0))
	r.wind = float(d.get("wind", 0.4))
	r.weather = str(d.get("weather", "clear"))
	r.weather_intensity = float(d.get("weather_intensity", 0.0))
	r.vegetation = float(d.get("vegetation", 0.0))
	r.vegetation_climax = float(d.get("vegetation_climax", 0.0))
	r.erosion = float(d.get("erosion", 0.0))
	r.water_table = clampf(float(d.get("water_table", 0.5)), 0.0, 1.0)
	r.wildlife = {}
	var raw_wild: Variant = d.get("wildlife", {})
	if typeof(raw_wild) == TYPE_DICTIONARY:
		for wk: Variant in raw_wild:
			r.wildlife[str(wk)] = float(raw_wild[wk])
	r.wildlife_health = clampf(float(d.get("wildlife_health", 1.0)), 0.0, 1.0)
	r.habitat_health = clampf(float(d.get("habitat_health", 0.0)), 0.0, 1.0)
	r.eco_cooldown = int(d.get("eco_cooldown", 0))
	r.discovery_cooldown = int(d.get("discovery_cooldown", 0))
	r.eco_stage = str(d.get("eco_stage", ""))
	r.eco_event_year = int(d.get("eco_event_year", -999))
	r.eco_event_id = int(d.get("eco_event_id", 0))
	r.owner_history.clear()
	for h: Variant in d.get("owner_history", []):
		if typeof(h) == TYPE_DICTIONARY:
			r.owner_history.append({"year": int(h.get("year", 0)), "civ": int(h.get("civ", -1))})
	r.was_settled = bool(d.get("was_settled", false))
	r.occupied_from = int(d.get("occupied_from", -1))
	r.occupied_year = int(d.get("occupied_year", -1))
	return r
