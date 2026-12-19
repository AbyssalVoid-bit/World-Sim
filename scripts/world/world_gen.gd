class_name WorldGen
extends RefCounted
## Deterministic procedural world generation: continents, climate, biomes,
## rivers, lakes, resource deposits, starting civilizations and settlements.

const CIV_PALETTE: Array[String] = ["#D9A441", "#5DA8A0", "#C96F5B", "#7F9CC4", "#B58AC9", "#8DAA5E", "#D47F9E", "#C7A76C", "#6CA6C9", "#B87E57"]
const SIZE_PRESETS: Dictionary = {
	"small": {"width": 32, "height": 20, "civ_count": 4, "label": "Small"},
	"standard": {"width": 40, "height": 25, "civ_count": 6, "label": "Standard"},
	"large": {"width": 50, "height": 30, "civ_count": 8, "label": "Large"}
}
const BIOME_FERTILITY: Dictionary = {"tundra": 0.22, "taiga": 0.42, "temperate_forest": 0.84, "grassland": 1.0, "mediterranean": 0.88, "desert": 0.14, "savanna": 0.55, "tropical_rainforest": 0.92, "wetland": 0.95, "mountains": 0.18}
const BIOME_FOREST: Dictionary = {"tundra": 0.15, "taiga": 0.78, "temperate_forest": 0.82, "grassland": 0.22, "mediterranean": 0.3, "desert": 0.04, "savanna": 0.38, "tropical_rainforest": 0.92, "wetland": 0.48, "mountains": 0.22}
const DEPOSIT_KEYS: Array[String] = ["stone", "clay", "iron_ore", "copper_ore", "coal"]
const PRESET_EXTRA: Dictionary = {"small": "", "standard": "", "large": ""}
# Bounds quoted in docs/GAME_DESIGN.md. Generation below reads these keys.
const WORLD_LIMITS: Dictionary = {
	"land_min": 0.32, "land_max": 0.58, "volatility_min": 0.5, "volatility_max": 1.5,
	"civ_min": 2, "civ_max": 9, "width_min": 28, "width_max": 64, "height_min": 18, "height_max": 42,
}


static func generate(p_seed: int, raw_settings: Dictionary = {}) -> WorldState:
	var world: WorldState = WorldState.new()
	var settings: Dictionary = WorldState.DEFAULT_SETTINGS.duplicate(true)
	for k: Variant in raw_settings:
		settings[str(k)] = raw_settings[k]
	var size_key: String = str(raw_settings.get("size", settings.get("size", "standard")))
	if not SIZE_PRESETS.has(size_key):
		size_key = "standard"
	var preset: Dictionary = SIZE_PRESETS[size_key]
	settings["size"] = size_key
	# Size presets apply unless the caller overrides the individual value.
	var lim: Dictionary = WORLD_LIMITS
	settings["width"] = clampi(int(raw_settings.get("width", preset["width"])), int(lim["width_min"]), int(lim["width_max"]))
	settings["height"] = clampi(int(raw_settings.get("height", preset["height"])), int(lim["height_min"]), int(lim["height_max"]))
	settings["land_fraction"] = clampf(float(raw_settings.get("land_fraction", settings.get("land_fraction", 0.44))), float(lim["land_min"]), float(lim["land_max"]))
	settings["civ_count"] = clampi(int(raw_settings.get("civ_count", preset["civ_count"])), int(lim["civ_min"]), int(lim["civ_max"]))
	settings["volatility"] = clampf(float(settings.get("volatility", 1.0)), float(lim["volatility_min"]), float(lim["volatility_max"]))
	settings["player_civ_id"] = int(settings.get("player_civ_id", -1))
	world.settings = settings
	world.seed_value = clampi(p_seed, 1, 2147483000)
	world.width = int(settings["width"])
	world.height = int(settings["height"])
	var rng: RandomNumberGenerator = world.rng("worldgen")
	world.world_name = NameGen.world_name(rng)
	_init_regions(world)
	_generate_land(world, rng, float(settings["land_fraction"]))
	_sculpt_land(world, rng)
	_add_lakes_and_rivers(world, rng)
	_classify_climate(world, rng)
	_enrich_regions(world, rng)
	_found_civilizations(world, rng)
	_finish_foundation(world)
	return world


static func _init_regions(world: WorldState) -> void:
	world.regions.clear()
	for y: int in range(world.height):
		for x: int in range(world.width):
			var r: RegionState = RegionState.new()
			r.id = y * world.width + x
			r.x = x
			r.y = y
			for dir_idx: int in range(6):
				var nb: Vector2i = _hex_neighbor(x, y, dir_idx)
				if nb.x >= 0 and nb.y >= 0 and nb.x < world.width and nb.y < world.height:
					r.neighbors.append(nb.y * world.width + nb.x)
			world.regions.append(r)


static func _hex_neighbor(x: int, y: int, dir_idx: int) -> Vector2i:
	var even_offsets: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]
	var odd_offsets: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	var off: Vector2i = even_offsets[dir_idx] if (y & 1) == 0 else odd_offsets[dir_idx]
	return Vector2i(x + off.x, y + off.y)


static func _make_noise(rng: RandomNumberGenerator, freq: float, octaves: int = 4) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = rng.randi_range(1, 2147483000)
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	n.fractal_gain = 0.5
	return n


static func _generate_land(world: WorldState, rng: RandomNumberGenerator, land_fraction: float) -> void:
	# Choose continent "seeds" and grow noise-warped blobs, then keep the top
	# scoring cells so that land share is predictable for any seed.
	var n_cont: int = 3
	if world.width * world.height >= 1250:
		n_cont = 5
	elif world.width * world.height >= 850:
		n_cont = 4
	var centers: Array[Vector2] = []
	var radii: Array[float] = []
	var aspects: Array[float] = []
	var angles: Array[float] = []
	var base_angle: float = rng.randf_range(0.0, TAU)
	for i: int in range(n_cont):
		var ang: float = base_angle + TAU * float(i) / float(n_cont) + rng.randf_range(-0.35, 0.35)
		var dist: float = rng.randf_range(0.18, 0.30)
		var cx: float = world.width * 0.5 + cos(ang) * dist * world.width * 0.9
		var cy: float = world.height * 0.5 + sin(ang) * dist * world.height * 1.05
		if i == 0:
			cx = world.width * rng.randf_range(0.38, 0.62)
			cy = world.height * rng.randf_range(0.38, 0.62)
		cx = clampf(cx, world.width * 0.18, world.width * 0.82)
		cy = clampf(cy, world.height * 0.2, world.height * 0.8)
		centers.append(Vector2(cx, cy * 0.8660254))
		var rad: float = float(mini(world.width, world.height)) * rng.randf_range(0.21, 0.30) * 0.8660254
		radii.append(rad)
		aspects.append(rng.randf_range(0.72, 1.3))
		angles.append(rng.randf_range(0.0, PI))
	var detail: FastNoiseLite = _make_noise(rng, 0.075, 3)
	var warp: FastNoiseLite = _make_noise(rng, 0.04, 2)
	var scores: Dictionary = {}
	for r: RegionState in world.regions:
		var px: float = float(r.x) + 0.5 * float(r.y & 1)
		var py: float = float(r.y) * 0.8660254
		var wx: float = float(warp.get_noise_2d(px, py)) * 2.2
		var wy: float = float(warp.get_noise_2d(px + 41.0, py - 17.0)) * 2.2
		var blob: float = 0.0
		for i: int in range(centers.size()):
			var dx: float = px - centers[i].x + wx
			var dy: float = py - centers[i].y + wy
			var ca: float = cos(angles[i])
			var sa: float = sin(angles[i])
			var rx: float = (dx * ca + dy * sa) / aspects[i]
			var ry: float = (-dx * sa + dy * ca) * aspects[i]
			var d: float = sqrt(rx * rx + ry * ry) / radii[i]
			var b: float = pow(clampf(1.0 - d, 0.0, 1.0), 0.9)
			blob = maxf(blob, b)
		var edge_dist: float = float(mini(mini(r.x, world.width - 1 - r.x), mini(r.y, world.height - 1 - r.y)))
		var edge_penalty: float = 0.0
		if edge_dist < 2.0:
			edge_penalty = 0.45 * (2.0 - edge_dist) / 2.0 + 0.08
		var score: float = blob + float(detail.get_noise_2d(px, py)) * 0.2 + float(detail.get_noise_2d(px * 2.1, py * 2.1)) * 0.08 - edge_penalty
		scores[r.id] = score
	var ids: Array = []
	for r: RegionState in world.regions:
		ids.append(r.id)
	ids.sort_custom(func(a: int, b: int) -> bool: return float(scores[a]) > float(scores[b]))
	var target_land: int = int(round(float(world.regions.size()) * land_fraction))
	for i: int in range(mini(target_land, ids.size())):
		world.regions[int(ids[i])].land = true
		world.regions[int(ids[i])].biome = "grassland"
	# Store raw scores for elevation shaping.
	var meta: Dictionary = {"scores": scores}
	world.set_meta("gen_meta", meta)


static func _sculpt_land(world: WorldState, rng: RandomNumberGenerator) -> void:
	var scores: Dictionary = world.get_meta("gen_meta", {}).get("scores", {})
	var min_s: float = 999.0
	var max_s: float = -999.0
	for r: RegionState in world.regions:
		if r.land:
			var s: float = float(scores.get(r.id, 0.0))
			min_s = minf(min_s, s)
			max_s = maxf(max_s, s)
	var span: float = maxf(0.001, max_s - min_s)
	var ridge: FastNoiseLite = _make_noise(rng, 0.11, 4)
	for r: RegionState in world.regions:
		if not r.land:
			r.elevation = 0.0
			continue
		var norm: float = (float(scores.get(r.id, 0.0)) - min_s) / span
		var rg: float = float(ridge.get_noise_2d(float(r.x) * 3.1, float(r.y) * 3.1)) * 0.5 + 0.5
		var e: float = clampf(0.13 + 0.6 * norm + 0.26 * rg, 0.04, 1.0)
		r.elevation = e


static func _add_lakes_and_rivers(world: WorldState, rng: RandomNumberGenerator) -> void:
	# Lakes: low, flat basins surrounded by land.
	var lake_noise: FastNoiseLite = _make_noise(rng, 0.09, 2)
	var lake_candidates: Array = []
	for r: RegionState in world.regions:
		if not r.land:
			continue
		var edge_dist: int = mini(mini(r.x, world.width - 1 - r.x), mini(r.y, world.height - 1 - r.y))
		if edge_dist < 2:
			continue
		var land_nb: int = 0
		for nid: int in r.neighbors:
			if world.regions[nid].land:
				land_nb += 1
		if land_nb >= 5 and r.elevation < 0.47:
			var score: float = (0.48 - r.elevation) * 2.0 + float(lake_noise.get_noise_2d(float(r.x) * 2.4, float(r.y) * 2.4)) * 0.35 + rng.randf() * 0.08
			lake_candidates.append({"id": r.id, "score": score})
	lake_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	var lake_target: int = clampi(int(world.width * world.height / 140), 3, 8)
	var lake_ids: Array[int] = []
	for cand: Dictionary in lake_candidates:
		if lake_ids.size() >= lake_target:
			break
		var rid: int = int(cand["id"])
		var ok: bool = true
		for existing: int in lake_ids:
			if world.hex_distance(rid, existing) < 2.6:
				ok = false
				break
		if not ok:
			continue
		# Avoid turning a tiny peninsula into a disconnected island.
		var before: int = _largest_land_component(world)
		var r: RegionState = world.regions[rid]
		r.land = false
		r.lake = true
		r.biome = "lake"
		if _largest_land_component(world) < before - int(maxf(2.0, float(before) * 0.03)):
			r.land = true
			r.lake = false
			r.biome = "grassland"
			continue
		lake_ids.append(rid)
	# Rivers: trace steepest descent from highlands toward water.
	var river_starts: Array = []
	for r: RegionState in world.regions:
		if not r.land or r.elevation < 0.4:
			continue
		var touches_water: bool = false
		for nid: int in r.neighbors:
			if not world.regions[nid].land:
				touches_water = true
				break
		if touches_water:
			continue
		var edge_dist: int = mini(mini(r.x, world.width - 1 - r.x), mini(r.y, world.height - 1 - r.y))
		if edge_dist < 2:
			continue
		river_starts.append({"id": r.id, "score": r.elevation + rng.randf() * 0.25})
	river_starts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	var wanted_rivers: int = clampi(int(world.width * world.height / 110), 5, 12)
	var placed: int = 0
	var used_starts: Array[int] = []
	for cand: Dictionary in river_starts:
		if placed >= wanted_rivers:
			break
		var start_id: int = int(cand["id"])
		var too_close: bool = false
		for other: int in used_starts:
			if world.hex_distance(start_id, other) < 3.2:
				too_close = true
				break
		if too_close:
			continue
		var path: Array[int] = []
		var visited: Dictionary = {}
		var cur: int = start_id
		var end_water: int = -1
		for step: int in range(22):
			visited[cur] = true
			path.append(cur)
			var cur_r: RegionState = world.regions[cur]
			var water_nb: int = -1
			var best_land: int = -1
			var best_e: float = cur_r.elevation
			for nid: int in cur_r.neighbors:
				var n: RegionState = world.regions[nid]
				if not n.land:
					water_nb = nid
					break
				if not visited.has(nid) and n.elevation < best_e - 0.004:
					best_e = n.elevation
					best_land = nid
			if water_nb >= 0:
				end_water = water_nb
				break
			if best_land < 0:
				break
			cur = best_land
		if path.size() < 2:
			continue
		# Commit the river.
		for i: int in range(path.size()):
			var rid: int = path[i]
			var rr: RegionState = world.regions[rid]
			rr.river = true
			if i + 1 < path.size():
				rr.flow_to = path[i + 1]
			elif end_water >= 0:
				rr.flow_to = end_water
		used_starts.append(start_id)
		placed += 1


static func _largest_land_component(world: WorldState) -> int:
	var seen: Dictionary = {}
	var best: int = 0
	for r: RegionState in world.regions:
		if not r.land or seen.has(r.id):
			continue
		var stack: Array[int] = [r.id]
		seen[r.id] = true
		var size: int = 0
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			size += 1
			for nid: int in world.regions[cur].neighbors:
				if world.regions[nid].land and not seen.has(nid):
					seen[nid] = true
					stack.append(nid)
		best = maxi(best, size)
	return best


static func _classify_climate(world: WorldState, rng: RandomNumberGenerator) -> void:
	var temp_noise: FastNoiseLite = _make_noise(rng, 0.05, 3)
	var moist_noise: FastNoiseLite = _make_noise(rng, 0.065, 4)
	var detail_noise: FastNoiseLite = _make_noise(rng, 0.14, 2)
	for r: RegionState in world.regions:
		if not r.land:
			r.temperature = 14.0
			r.rainfall = 1000.0
			continue
		var lat: float = absf((float(r.y) + 0.5) / float(world.height) * 2.0 - 1.0)
		var t: float = 30.0 - 44.0 * pow(lat, 1.3) + float(temp_noise.get_noise_2d(float(r.x) * 1.5, float(r.y) * 1.5)) * 7.0
		t -= maxf(0.0, r.elevation - 0.25) * 24.0
		r.temperature = clampf(t, -18.0, 34.0)
		var equatorial: float = exp(-pow((lat - 0.05) / 0.23, 2.0))
		var temperate: float = exp(-pow((lat - 0.52) / 0.28, 2.0))
		var m: float = float(moist_noise.get_noise_2d(float(r.x) * 1.4, float(r.y) * 1.4))
		var rain: float = 450.0 + 1450.0 * equatorial + 760.0 * temperate + m * 850.0
		rain -= maxf(0.0, r.elevation - 0.55) * 500.0
		# Dry rain-shadow for deep interiors on large landmasses.
		var land_nb: int = 0
		for nid: int in r.neighbors:
			if world.regions[nid].land:
				land_nb += 1
		if land_nb == 6 and r.elevation > 0.4:
			rain *= 0.86
		r.rainfall = clampf(rain, 70.0, 2900.0)
	# Coastal moisture boost, then biome assignment.
	for r: RegionState in world.regions:
		if not r.land:
			continue
		var coast: bool = false
		var lake_adj: bool = false
		for nid: int in r.neighbors:
			var n: RegionState = world.regions[nid]
			if not n.land:
				if n.lake:
					lake_adj = true
				else:
					coast = true
		if coast:
			r.rainfall = clampf(r.rainfall + 160.0, 70.0, 3000.0)
		elif lake_adj:
			r.rainfall = clampf(r.rainfall + 100.0, 70.0, 3000.0)
		var dn: float = float(detail_noise.get_noise_2d(float(r.x) * 0.8, float(r.y) * 0.8))
		r.biome = _pick_biome(r.temperature, r.rainfall, r.elevation, dn)


static func _pick_biome(t: float, rain: float, elev: float, dn: float) -> String:
	if elev > 0.8 or (elev > 0.69 and t < 5.0):
		return "mountains"
	if t < -3.0:
		return "tundra"
	if t < 5.0:
		return "taiga"
	if rain < 400.0:
		return "desert" if t > 6.0 else "tundra"
	if t > 21.0 and rain > 1750.0:
		return "tropical_rainforest"
	if t > 18.0 and rain < 720.0:
		return "savanna"
	if elev < 0.36 and rain > 1280.0 and t > 7.0 and dn > -0.25:
		return "wetland"
	if t > 11.0 and t < 23.0 and rain >= 430.0 and rain <= 920.0 and elev < 0.68 and dn > -0.05:
		return "mediterranean"
	if rain > 980.0 and t > 5.0:
		return "temperate_forest"
	return "grassland"


static func _enrich_regions(world: WorldState, rng: RandomNumberGenerator) -> void:
	var n_stone: FastNoiseLite = _make_noise(rng, 0.1, 3)
	var n_clay: FastNoiseLite = _make_noise(rng, 0.12, 2)
	var n_iron: FastNoiseLite = _make_noise(rng, 0.11, 3)
	var n_copper: FastNoiseLite = _make_noise(rng, 0.1, 3)
	var n_coal: FastNoiseLite = _make_noise(rng, 0.09, 3)
	var n_forest: FastNoiseLite = _make_noise(rng, 0.12, 2)
	for r: RegionState in world.regions:
		if not r.land:
			continue
		var coast: bool = false
		var lake_adj: bool = false
		for nid: int in r.neighbors:
			var n: RegionState = world.regions[nid]
			if not n.land:
				if n.lake:
					lake_adj = true
				else:
					coast = true
		var base: float = float(BIOME_FERTILITY.get(r.biome, 0.5))
		var fert: float = base + (0.18 if r.river else 0.0) + (0.08 if lake_adj else 0.0) + (0.03 if coast else 0.0)
		fert += float(n_clay.get_noise_2d(float(r.x) * 0.7 + 50.0, float(r.y) * 0.7)) * 0.1 - r.elevation * 0.06
		r.base_fertility = clampf(fert, 0.04, 1.25)
		r.fertility = r.base_fertility
		r.soil_health = 1.0
		r.water = clampf(0.1 + r.rainfall / 2000.0 * 0.7 + (0.25 if r.river else 0.0) + (0.15 if lake_adj else 0.0) + (0.03 if coast else 0.0), 0.05, 1.0)
		var climax: float = float(BIOME_FOREST.get(r.biome, 0.3))
		climax *= 0.85 + 0.25 * (float(n_forest.get_noise_2d(float(r.x) * 1.3, float(r.y) * 1.3)) * 0.5 + 0.5)
		r.forest_climax = clampf(climax, 0.01, 0.96)
		r.forest = clampf(r.forest_climax * (0.82 + rng.randf() * 0.18), 0.0, 0.98)
		var px: float = float(r.x) * 1.7 + 11.0
		var py: float = float(r.y) * 1.7 - 7.0
		var rs: float = float(n_stone.get_noise_2d(px, py)) * 0.5 + 0.5
		var rc: float = float(n_clay.get_noise_2d(px + 30.0, py + 14.0)) * 0.5 + 0.5
		var ri: float = float(n_iron.get_noise_2d(px - 19.0, py + 44.0)) * 0.5 + 0.5
		var rcu: float = float(n_copper.get_noise_2d(px + 71.0, py - 33.0)) * 0.5 + 0.5
		var rco: float = float(n_coal.get_noise_2d(px - 53.0, py - 62.0)) * 0.5 + 0.5
		var stone: float = (r.elevation - 0.3) * 1.7 + rs * 0.35 if r.elevation > 0.33 else rs * 0.14
		var clay: float = 0.12 + (1.0 - r.elevation) * 0.42 + (0.3 if r.river else 0.0) + (0.12 if lake_adj else 0.0) + rc * 0.3
		var iron: float = (r.elevation - 0.45) * 1.9 + ri * 0.42 if r.elevation > 0.43 else 0.0
		var copper: float = (r.elevation - 0.4) * 1.7 + rcu * 0.42 if r.elevation > 0.38 else 0.0
		var coal: float = (r.elevation - 0.34) * 1.5 + rco * 0.42 if r.elevation > 0.32 else 0.0
		if r.biome == "mountains":
			stone += 0.15
			iron += 0.12
			copper += 0.12
			coal += 0.08
			clay *= 0.5
		r.deposits = {
			"stone": clampf(stone, 0.0, 0.96), "clay": clampf(clay, 0.0, 0.96),
			"iron_ore": clampf(iron, 0.0, 0.96), "copper_ore": clampf(copper, 0.0, 0.96),
			"coal": clampf(coal, 0.0, 0.96)
		}
		r.deposit_max = r.deposits.duplicate(true)
		r.temp_current = r.temperature
		r.rain_current = r.rainfall / 12.0
		r.moisture = EnvironmentSim.moisture_equilibrium_for(r.rain_current, r.temp_current, r.river, r.forest)
	_guarantee_deposits(world, rng)


static func _guarantee_deposits(world: WorldState, rng: RandomNumberGenerator) -> void:
	# Realistic maps can leave a mineral rare. Keep it findable without making
	# every region rich: boost a handful of thematically suitable regions.
	for key: String in DEPOSIT_KEYS:
		var rich: Array[RegionState] = []
		for r: RegionState in world.regions:
			if r.land and float(r.deposits.get(key, 0.0)) >= 0.28:
				rich.append(r)
		var minimum: int = 4 if key in ["iron_ore", "copper_ore", "coal"] else 6
		if rich.size() >= minimum:
			continue
		var candidates: Array[RegionState] = []
		for r: RegionState in world.regions:
			if not r.land or rich.has(r):
				continue
			if key == "stone" and r.elevation >= 0.3:
				candidates.append(r)
			elif key == "clay" and r.elevation <= 0.62:
				candidates.append(r)
			elif key in ["iron_ore", "copper_ore"] and r.elevation >= 0.33:
				candidates.append(r)
			elif key == "coal" and r.elevation >= 0.3:
				candidates.append(r)
		if candidates.size() < minimum:
			for r: RegionState in world.regions:
				if r.land and not rich.has(r) and not candidates.has(r):
					candidates.append(r)
		RngStreams.shuffle(rng, candidates)
		var need: int = minimum - rich.size()
		for i: int in range(mini(need, candidates.size())):
			var rr: RegionState = candidates[i]
			var boosted: float = clampf(rng.randf_range(0.32, 0.58), 0.0, 0.96)
			rr.deposits[key] = maxf(float(rr.deposits.get(key, 0.0)), boosted)
			rr.deposit_max[key] = maxf(float(rr.deposit_max.get(key, 0.0)), boosted)


static func _found_civilizations(world: WorldState, rng: RandomNumberGenerator) -> void:
	var wanted: int = int(world.settings.get("civ_count", 6))
	var starts: Array[int] = _pick_start_sites(world, wanted, rng)
	var actual: int = starts.size()
	world.settings["civ_count"] = actual
	world.next_settlement_id = 0
	world.next_notable_id = 1
	var used_civ_names: Dictionary = {}
	var used_settlement_names: Dictionary = {}
	var culture_ids: Array = GameData.cultures.keys()
	var culture_order: Array = culture_ids.duplicate()
	RngStreams.shuffle(rng, culture_order)
	var start_set: Dictionary = {}
	for rid: int in starts:
		start_set[rid] = true
	for i: int in range(actual):
		var rid: int = starts[i]
		var start_r: RegionState = world.regions[rid]
		# A capital's home district always offers a workable mineral base (copper
		# for bronze tools, iron and coal for the later iron chain, stone and clay
		# for building materials) so no realm is locked out of supplying itself.
		for dep_key: String in ["copper_ore", "iron_ore", "coal", "stone", "clay"]:
			var floor_v: float = {"copper_ore": 0.34, "iron_ore": 0.26, "coal": 0.24, "stone": 0.26, "clay": 0.22}.get(dep_key, 0.2)
			if float(start_r.deposits.get(dep_key, 0.0)) < float(floor_v):
				start_r.deposits[dep_key] = float(floor_v)
			start_r.deposit_max[dep_key] = maxf(float(start_r.deposit_max.get(dep_key, 0.0)), float(start_r.deposits[dep_key]))
		var civ: CivilizationState = CivilizationState.new()
		civ.id = i
		civ.alive = true
		civ.founded_year = 1
		civ.culture_id = str(culture_order[i % culture_order.size()]) if i < culture_order.size() else str(culture_ids[rng.randi_range(0, culture_ids.size() - 1)])
		var cdef: Dictionary = GameData.cultures.get(civ.culture_id, {})
		civ.culture_name = str(cdef.get("name", "Folk"))
		civ.culture_traditions.clear()
		for t: Variant in cdef.get("traditions", []):
			civ.culture_traditions.append(str(t))
		civ.culture_architecture = str(cdef.get("architecture", ""))
		civ.language_family = str(cdef.get("language_family", ""))
		civ.name = NameGen.civ_name(civ.culture_id, rng, used_civ_names)
		civ.adjective = NameGen.adjective_for(civ.culture_id, civ.name)
		civ.color_hex = CIV_PALETTE[i % CIV_PALETTE.size()]
		civ.treasury = rng.randf_range(150.0, 200.0)
		civ.tax_rate = 0.18
		civ.stability = 0.6
		civ.legitimacy = 0.62
		civ.prestige = 5.0
		# Ruler first; trait profile helps choose the initial government.
		civ.ruler = NotableFactory.ruler(world, civ, rng, false, null, "ruler")
		civ.government = _pick_government(civ, start_r, rng)
		civ.ruler.history.clear()
		civ.ruler.history.append("Year 1 — Became %s of %s." % [civ.ruler_title(), civ.name])
		civ.personality = _initial_personality(civ, rng)
		civ.goals = ["secure food", "grow the capital"]
		world.civs.append(civ)
		# Capital settlement.
		var s: SettlementState = SettlementState.new()
		s.id = world.next_settlement_id
		world.next_settlement_id += 1
		s.name = NameGen.settlement_name(civ.culture_id, rng, used_settlement_names)
		s.region_id = rid
		s.civ_id = civ.id
		s.founded_year = 1
		s.population = float(rng.randi_range(218, 262))
		s.cohorts = PopulationSim.founding_cohorts(s.population)
		s.classes = {"farmers": 0.37, "laborers": 0.23, "artisans": 0.16, "merchants": 0.07, "scholars": 0.04, "officials": 0.05, "landowners": 0.08}
		s.buildings = {"house": 1, "cropland": 1, "market_garden": 1, "pasture": 1, "lumber_camp": 1, "market": 1, "council_hall": 1, "well": 1}
		s.inventory = _initial_inventory(rng, start_r)
		s.wealth = 75.0
		s.infrastructure = 18.0
		s.satisfaction = 0.6
		s.last_food_ratio = 1.0
		s.last_clothing_ratio = 1.0
		s.tier = s.tier_for_population(s.population)
		s.governor = NotableFactory.governor(world, civ, rng)
		s.governor.name = NameGen.person_name(civ.culture_id, rng, s.governor.dynasty)
		world.settlements.append(s)
		civ.capital_id = s.id
		civ.settlement_ids = [s.id]
		start_r.settlement_id = s.id
		start_r.was_settled = true
		start_r.owner = civ.id
		start_r.owner_history.append({"year": 1, "civ": civ.id})
		# Claim the capital's neighborhood, leaving other chosen starts alone.
		for nid: int in start_r.neighbors:
			var n: RegionState = world.regions[nid]
			if n.land and not start_set.has(nid) and n.owner < 0:
				n.owner = civ.id
				n.owner_history.append({"year": 1, "civ": civ.id})
		# Court notables.
		civ.notables.append(NotableFactory.courtier(world, civ, rng, "scholar"))
		civ.notables.append(NotableFactory.courtier(world, civ, rng, "merchant"))
		civ.notables.append(NotableFactory.courtier(world, civ, rng, "magistrate"))
		Effects.refresh(civ)


static func _pick_start_sites(world: WorldState, wanted: int, rng: RandomNumberGenerator) -> Array[int]:
	var candidates: Array[Dictionary] = []
	for r: RegionState in world.regions:
		if not r.land or r.lake or r.elevation > 0.76:
			continue
		var lnb: int = world.land_neighbors(r.id).size()
		if lnb < 3:
			continue
		if r.base_fertility < 0.3:
			continue
		var coastal: bool = world.is_coastal(r.id)
		var score: float = r.base_fertility * 0.46 + r.water * 0.2 + (0.12 if r.river else 0.0) + (0.07 if coastal else 0.0) - absf(r.elevation - 0.4) * 0.15 + rng.randf() * 0.1
		candidates.append({"id": r.id, "score": score})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	if candidates.is_empty():
		for r: RegionState in world.regions:
			if r.land:
				candidates.append({"id": r.id, "score": r.base_fertility})
	if candidates.is_empty():
		return []
	var chosen: Array[int] = []
	chosen.append(int(candidates[rng.randi_range(0, mini(5, candidates.size() - 1))]["id"]))
	var min_sep: float = 6.0
	var attempts: int = 0
	while chosen.size() < wanted and attempts < 4:
		for cand: Dictionary in candidates:
			if chosen.size() >= wanted:
				break
			var cid: int = int(cand["id"])
			if chosen.has(cid):
				continue
			var nearest: float = 999.0
			for other: int in chosen:
				nearest = minf(nearest, world.hex_distance(cid, other))
			if nearest < min_sep:
				continue
			chosen.append(cid)
		attempts += 1
		min_sep -= 1.3
		if min_sep < 2.2:
			break
	return chosen


const DAWN_GOVERNMENTS: Array[String] = ["tribal_confederation", "monarchy", "republic", "oligarchy", "theocracy", "city_state"]


static func _pick_government(civ: CivilizationState, start_r: RegionState, rng: RandomNumberGenerator) -> String:
	# Dawn choices use the six founding-era constitutions in their authored order so
	# worlds generated before the 0.10 government expansion stay deterministic; the
	# newer constitutions (feudal monarchy, merchant republic, clan chiefdom, etc.)
	# emerge during play and are available in God Mode.
	var weights: Array[float] = []
	var ids: Array[String] = []
	for gid: String in DAWN_GOVERNMENTS:
		if not GameData.governments.has(gid):
			continue
		var g: Dictionary = GameData.governments[gid]
		var score: float = 1.0
		var bias: Dictionary = g.get("bias", {})
		if civ.ruler != null:
			for trait_id: String in civ.ruler.traits:
				score += float(bias.get(trait_id, 0.0))
		# Small, sensible starting tendencies.
		if gid == "tribal_confederation":
			score += 0.35
		if gid == "city_state" and start_r.water > 0.6:
			score += 0.15
		if gid == "monarchy" and start_r.base_fertility > 0.7:
			score += 0.1
		ids.append(gid)
		weights.append(score)
	return ids[RngStreams.weighted_index(rng, weights)]


static func _initial_personality(civ: CivilizationState, rng: RandomNumberGenerator) -> Dictionary:
	var p: Dictionary = {
		"expansive": rng.randf_range(0.3, 0.75), "martial": rng.randf_range(0.25, 0.7),
		"industrious": rng.randf_range(0.35, 0.8), "scholarly": rng.randf_range(0.3, 0.75),
		"diplomatic": rng.randf_range(0.3, 0.75), "piety": rng.randf_range(0.25, 0.7),
		"risk": rng.randf_range(0.25, 0.7)
	}
	if civ.ruler != null:
		if civ.ruler.traits.has("ambitious") or civ.ruler.traits.has("reckless"):
			p["expansive"] = minf(0.95, float(p["expansive"]) + 0.15)
			p["risk"] = minf(0.95, float(p["risk"]) + 0.12)
		if civ.ruler.traits.has("martial"):
			p["martial"] = minf(0.95, float(p["martial"]) + 0.18)
		if civ.ruler.traits.has("scholarly") or civ.ruler.traits.has("pragmatic"):
			p["scholarly"] = minf(0.95, float(p["scholarly"]) + 0.15)
		if civ.ruler.traits.has("diplomatic"):
			p["diplomatic"] = minf(0.95, float(p["diplomatic"]) + 0.18)
		if civ.ruler.traits.has("greedy"):
			p["industrious"] = minf(0.95, float(p["industrious"]) + 0.12)
		if civ.ruler.traits.has("pious"):
			p["piety"] = minf(0.95, float(p["piety"]) + 0.18)
		if civ.ruler.traits.has("cautious"):
			p["risk"] = maxf(0.05, float(p["risk"]) - 0.15)
	return p


static func _initial_inventory(rng: RandomNumberGenerator, start_r: RegionState) -> Dictionary:
	var inv: Dictionary = {
		"grain": 46.0 + rng.randf_range(0.0, 12.0), "vegetables": 24.0 + rng.randf_range(0.0, 8.0),
		"fruit": 12.0, "livestock": 20.0, "timber": 40.0, "stone": 22.0, "clay": 14.0,
		"lumber": 10.0, "tools": 8.0, "clothing": 18.0, "pottery": 5.0,
		"building_materials": 8.0, "furniture": 3.0, "bread": 4.0, "flour": 0.0,
		"iron_ore": 0.0, "copper_ore": 0.0, "coal": 0.0, "iron": 0.0, "copper": 0.0
	}
	for rid: String in GameData.resources:
		if not inv.has(rid):
			inv[rid] = 0.0
	if start_r.forest < 0.25:
		inv["timber"] = float(inv["timber"]) + 18.0
	if float(start_r.deposits.get("clay", 0.0)) < 0.15:
		inv["clay"] = float(inv["clay"]) + 10.0
	return inv


static func _finish_foundation(world: WorldState) -> void:
	# Deep civilization systems: planet ecology, living culture, religion, society and citizens.
	PlanetSim.initialize_world(world)
	CultureSim.initialize_world(world)
	ReligionSim.initialize_world(world)
	SocietySim.initialize_world(world)
	IdentitySim.initialize_world(world)
	StatecraftSim.initialize_world(world)
	AmbitionSim.initialize_world(world)
	ProgressSim.ensure_monuments(world)
	# Prices start at base values.
	for rid: String in GameData.resources:
		world.prices[rid] = float(GameData.resources[rid].get("base_price", 1.0))
		world.market_supply[rid] = 0.0
		world.market_demand[rid] = 0.0
	# Initial buildings count as known for "first of its kind" events.
	for s: SettlementState in world.settlements:
		for bid: String in s.buildings:
			world.first_buildings[bid] = true
	for c: CivilizationState in world.civs:
		Effects.refresh(c)
		for other: CivilizationState in world.civs:
			if other.id != c.id:
				c.relations[str(other.id)] = 0.0
	# Initial diplomatic attitudes and reasons.
	for c: CivilizationState in world.civs:
		for other: CivilizationState in world.civs:
			if other.id == c.id:
				continue
			DiplomacySim.update_relation(world, c, other, true)
	# Opening chronicle entries.
	for c: CivilizationState in world.civs:
		var s: SettlementState = world.settlement(c.capital_id)
		if s == null:
			continue
		var r: RegionState = world.region(s.region_id)
		var text: String = "The %s people lit their first hearths at %s, among %s. %s leads as %s, and the realm follows %s." % [c.culture_name, s.name, r.biome_display().to_lower() if r != null else "open land", c.ruler.name if c.ruler != null else "the council", c.ruler_title().to_lower(), ReligionSim.religion_name(world, c.religion_id)]
		world.record_event("civ", "%s is founded at %s" % [c.name, s.name], text, 2, {
			"region_id": s.region_id, "settlement_id": s.id, "civ_ids": [c.id],
			"causes": ["A favorable site with fertile soil and fresh water."],
			"immediate": "The first settlement of %s begins with %d people." % [c.name, int(s.population)],
			"location": s.name, "icon": "flag"
		})
	# A small foundation snapshot for charts.
	EconomySim.initialize_world_market(world)
	TechnologySim.update_world_era(world, false)
	Simulation.capture_yearly_snapshot(world)
	world.capture_rng_states()
