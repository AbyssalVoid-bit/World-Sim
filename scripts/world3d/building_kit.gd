class_name BuildingKit3D
extends RefCounted
## Procedural architecture for settlements. One merged mesh is built per
## settlement from its real buildings, tier, population, wealth, culture and
## Great Work monuments, so each town keeps a single draw call. Designs follow
## the settlement's building list: farms get fields and barns, workshops get
## forges and chimneys, civic buildings get halls, columns and towers.

const STONE: Color = Color(0.56, 0.54, 0.50)
const STONE_LIGHT: Color = Color(0.68, 0.65, 0.59)
const STONE_DARK: Color = Color(0.40, 0.38, 0.36)
const WOOD: Color = Color(0.36, 0.25, 0.16)
const WOOD_LIGHT: Color = Color(0.50, 0.37, 0.24)
const WOOD_DARK: Color = Color(0.25, 0.17, 0.11)
const DOOR: Color = Color(0.28, 0.18, 0.11)
const GLASS: Color = Color(1.0, 0.80, 0.48)
const IRON: Color = Color(0.22, 0.23, 0.25)
const GOLD: Color = Color(1.0, 0.82, 0.38)
const MARBLE: Color = Color(0.88, 0.86, 0.80)
const SOIL: Color = Color(0.42, 0.31, 0.21)
const DIRT: Color = Color(0.62, 0.53, 0.39)
const PAVE: Color = Color(0.66, 0.62, 0.54)
const CREAM: Color = Color(0.90, 0.85, 0.74)


static func style_for(civ: CivilizationState) -> Dictionary:
	var arch: String = str(civ.culture_architecture).to_lower() if civ != null else ""
	var cid: String = str(civ.culture_id).to_lower() if civ != null else ""
	var accent: Color = Color(str(civ.color_hex)) if civ != null and Color.html_is_valid(str(civ.color_hex)) else Color(0.79, 0.64, 0.36)
	var ident: Dictionary = civ.culture_identity if civ != null else {}
	if civ != null and ident.is_empty():
		ident = CultureSim.ensure_identity(civ)
	var faith_col_text: String = str(ident.get("faith_color", ""))
	if faith_col_text != "" and Color.html_is_valid(faith_col_text):
		accent = accent.lerp(Color(faith_col_text), 0.28)
	var style_key: String = str(ident.get("architecture_style", "")).to_lower()
	if style_key == "" and civ != null:
		style_key = IdentitySim.style_for_text(arch + " " + cid)
	var key: String = arch + " " + cid
	var style: Dictionary = {}
	if style_key == "stucco" or _has_any(key, ["terracotta", "arcade", "limestone", "aurelan"]):
		style = {"style": "stucco", "wall": Color(0.90, 0.81, 0.63), "wall2": Color(0.83, 0.72, 0.53), "roof": Color(0.71, 0.35, 0.23), "roof2": Color(0.62, 0.29, 0.19), "trim": Color(0.80, 0.72, 0.56), "beam": WOOD}
	elif style_key == "timber" or _has_any(key, ["thatch", "timber", "longhouse", "log", "wood", "forest"]):
		style = {"style": "timber", "wall": Color(0.84, 0.77, 0.63), "wall2": Color(0.75, 0.66, 0.52), "roof": Color(0.68, 0.57, 0.30), "roof2": Color(0.55, 0.45, 0.24), "trim": Color(0.62, 0.58, 0.50), "beam": Color(0.32, 0.22, 0.14)}
	elif style_key == "adobe" or _has_any(key, ["adobe", "mud", "clay", "brick", "ochre", "desert"]):
		style = {"style": "adobe", "wall": Color(0.80, 0.62, 0.42), "wall2": Color(0.72, 0.53, 0.35), "roof": Color(0.54, 0.35, 0.23), "roof2": Color(0.45, 0.28, 0.19), "trim": Color(0.64, 0.50, 0.36), "beam": WOOD}
	elif style_key == "stone" or _has_any(key, ["tile", "pagoda", "slate", "granite", "marble", "stone", "highland", "mountain"]):
		style = {"style": "stone", "wall": Color(0.79, 0.77, 0.71), "wall2": Color(0.68, 0.66, 0.61), "roof": Color(0.29, 0.33, 0.39), "roof2": Color(0.23, 0.26, 0.31), "trim": Color(0.62, 0.62, 0.60), "beam": Color(0.30, 0.25, 0.20)}
	elif style_key == "cloth" or _has_any(key, ["felt", "yurt", "tent", "nomad", "steppe", "cloth"]):
		style = {"style": "cloth", "wall": Color(0.86, 0.81, 0.70), "wall2": Color(0.74, 0.66, 0.52), "roof": accent.lerp(Color(0.80, 0.75, 0.62), 0.45), "roof2": accent.darkened(0.1), "trim": Color(0.64, 0.50, 0.32), "beam": WOOD}
	elif style_key == "painted" or _has_any(key, ["saffron", "painted", "mosaic", "river", "delta", "lotus"]):
		style = {"style": "painted", "wall": Color(0.89, 0.76, 0.52), "wall2": Color(0.80, 0.64, 0.42), "roof": Color(0.30, 0.45, 0.47), "roof2": Color(0.24, 0.36, 0.38), "trim": Color(0.74, 0.62, 0.44), "beam": WOOD}
	else:
		# Deterministic palette for any other culture.
		var h: int = absi((cid + arch).hash()) % 4
		var presets: Array = [
			{"style": "stucco", "wall": Color(0.88, 0.82, 0.68), "wall2": Color(0.80, 0.72, 0.57), "roof": Color(0.62, 0.33, 0.22), "roof2": Color(0.52, 0.27, 0.18), "trim": Color(0.78, 0.70, 0.56), "beam": WOOD},
			{"style": "timber", "wall": Color(0.85, 0.78, 0.64), "wall2": Color(0.76, 0.68, 0.54), "roof": Color(0.56, 0.47, 0.27), "roof2": Color(0.45, 0.37, 0.21), "trim": Color(0.62, 0.58, 0.50), "beam": Color(0.32, 0.22, 0.14)},
			{"style": "stone", "wall": Color(0.78, 0.75, 0.69), "wall2": Color(0.68, 0.65, 0.60), "roof": Color(0.32, 0.35, 0.40), "roof2": Color(0.25, 0.28, 0.33), "trim": Color(0.62, 0.62, 0.60), "beam": Color(0.30, 0.25, 0.20)},
			{"style": "adobe", "wall": Color(0.82, 0.67, 0.48), "wall2": Color(0.72, 0.56, 0.38), "roof": Color(0.50, 0.33, 0.22), "roof2": Color(0.40, 0.26, 0.17), "trim": Color(0.64, 0.52, 0.38), "beam": WOOD},
		]
		style = (presets[h] as Dictionary).duplicate(true)
	style["accent"] = accent
	return style


static func _has_any(text: String, keys: Array) -> bool:
	for k: Variant in keys:
		if text.contains(str(k)):
			return true
	return false


static func _rng(seed_v: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	return rng


static func _tier_rank(tier: String) -> int:
	match tier:
		"Village": return 1
		"Large Village": return 2
		"Town": return 3
		"City": return 4
		"Metropolis": return 5
	return 1


static func _classify(bid: String, kind: String) -> String:
	var low: String = bid.to_lower()
	if kind == "well" or low.contains("waterwork"):
		return "waterworks" if low.contains("waterwork") else "well"
	if low.contains("cropland"):
		return "cropland"
	if low.contains("market_garden") or (low.contains("garden") and not low.contains("market")):
		return "garden"
	if low.contains("orchard"):
		return "orchard"
	if low.contains("pasture"):
		return "pasture"
	if low.contains("lumber"):
		return "lumber_camp"
	if low.contains("quarry"):
		return "quarry"
	if low.contains("clay"):
		return "clay_pit"
	if low.contains("mine"):
		return "mine"
	if low.contains("sawmill"):
		return "sawmill"
	if low.contains("mill"):
		return "mill"
	if low.contains("bakery"):
		return "bakery"
	if low.contains("smelter"):
		return "smelter"
	if low.contains("forge") or low.contains("smithy"):
		return "forge"
	if low.contains("kiln"):
		return "kiln"
	if low.contains("tailor"):
		return "tailor"
	if low.contains("carpenter"):
		return "carpenter"
	if low.contains("mason"):
		return "mason"
	if low.contains("market"):
		return "market"
	if low.contains("warehouse"):
		return "warehouse"
	if low.contains("library"):
		return "library"
	if low.contains("school"):
		return "school"
	if low.contains("council") or low.contains("palace") or low.contains("hall"):
		return "council"
	if low.contains("hospital") or low.contains("hospice"):
		return "hospital"
	if kind == "temple":
		return "temple"
	return "workshop"


## Builds the full merged settlement mesh. Returns mesh, flags, smoke vents
## and clickable structure footprints in world space.
static func build_settlement(world: WorldState, s: SettlementState, feat: Dictionary, terrain: TerrainKit3D, quality: String = "high") -> Dictionary:
	var out: Dictionary = {"mesh": null, "flags": [], "smoke": [], "footprints": [], "triangles": 0}
	var r_s: RegionState = world.region(s.region_id)
	if r_s == null or feat.is_empty():
		return out
	var civ: CivilizationState = world.civ(s.civ_id)
	var stl: Dictionary = style_for(civ)
	var rng: RandomNumberGenerator = _rng(hash("wbuild:%d:%d" % [world.seed_value, s.id]))
	var c_map: Vector2 = TerrainKit3D.base_center(r_s)
	var sr: float = TerrainKit3D.settle_radius_px(s)
	var y0: float = maxf(0.85, terrain.height_at(c_map.x, c_map.y)) + 0.03
	var origin: Vector3 = Vector3(terrain.origin.x + c_map.x, y0, terrain.origin.z + c_map.y)
	var k: MeshKit3D = MeshKit3D.new(false)
	var rank: int = _tier_rank(s.tier)
	var pop: float = s.population
	var is_cap: bool = civ != null and civ.capital_id == s.id
	var rich: float = clampf(s.wealth / 5000.0 + s.infrastructure / 100.0 * 0.6 + float(rank) * 0.07 + (0.15 if is_cap else 0.0), 0.0, 1.2)
	var plaza_r: float = sr * 0.2
	# --- Plaza and paths -----------------------------------------------------
	k.set_xf(origin, 0.0)
	k.disc(Vector3(0.0, 0.035, 0.0), plaza_r, 16, PAVE)
	k.disc(Vector3(0.0, 0.045, 0.0), plaza_r * 0.62, 12, PAVE.lightened(0.08))
	if quality != "low":
		for ring_i: int in range(8):
			var ra: float = TAU * float(ring_i) / 8.0 + 0.2
			k.ground_strip(Vector3(cos(ra) * plaza_r * 0.96, 0.04, sin(ra) * plaza_r * 0.96), Vector3(cos(ra) * sr * 0.72, 0.04, sin(ra) * sr * 0.72), 0.85, DIRT.darkened(0.08))
	# --- Structures ----------------------------------------------------------
	var occupied: Array = []  # [Vector2 pos, float radius]
	var owned: Array = []
	if s.buildings is Dictionary:
		for bid_v: Variant in s.buildings:
			if int(s.buildings[bid_v]) > 0:
				owned.append(str(bid_v))
	var structs: Array = feat.get("structures", [])
	var has_farm: Dictionary = {}
	var farm_kinds: Array = []
	for st_v: Variant in structs:
		var st: Dictionary = st_v
		var cls: String = _classify(str(st["bid"]), str(st["kind"]))
		if cls in ["cropland", "garden", "orchard", "pasture"]:
			has_farm[cls] = (has_farm.get(cls, 0) as int) + 1
	# Reserve space for the plaza and the central well.
	var well_pos: Vector2 = Vector2(cos(1.1) * plaza_r * 0.45, sin(1.1) * plaza_r * 0.45)
	for st_v: Variant in structs:
		var st: Dictionary = st_v
		var bid: String = str(st["bid"])
		var cls: String = _classify(bid, str(st["kind"]))
		if cls == "well":
			continue
		var ang: float = float(st["a"])
		var rad: float = clampf(float(st["d"]) * 1.45, 0.34, 0.64) * sr
		if cls in ["cropland", "garden", "orchard", "pasture"]:
			rad = maxf(sr * 0.42, plaza_r + 3.6)
		var pos: Vector2 = Vector2(cos(ang), sin(ang)) * rad
		occupied.append([pos, 2.5])
		var fp_rad: float = 2.6
		var world_pos: Vector3 = origin + Vector3(pos.x, 0.0, pos.y)
		var face_yaw: float = atan2(-pos.x, -pos.y)
		var syaw: float = face_yaw + rng.randf_range(-0.16, 0.16)
		k.set_xf(world_pos, syaw)
		var info: Dictionary = _build_structure(k, cls, bid, int(st.get("level", 1)), stl, rich, rng, world_pos, syaw, out, s, origin, sr)
		fp_rad = float(info.get("radius", 2.6))
		occupied[occupied.size() - 1][1] = fp_rad
		var fp_center: Vector2 = pos + (info.get("offset", Vector2.ZERO) as Vector2)
		out["footprints"].append({"sid": s.id, "bid": bid, "pos": origin + Vector3(fp_center.x, float(info.get("height", 2.0)), fp_center.y), "radius": fp_rad})
	# --- Civic well and market stalls ---------------------------------------
	k.set_xf(origin, 0.0)
	if rank >= 1:
		_build_well(k, origin + Vector3(well_pos.x, 0.05, well_pos.y), 1.0 if not owned.has("waterworks") else 1.15, rng)
		occupied.append([well_pos, 1.4])
	if owned.has("market") or pop >= 180.0:
		var stall_count: int = clampi(2 + rank / 2 + (1 if owned.has("market") else 0), 2, 4)
		var stall_list: Array = feat.get("stalls", [])
		for i: int in range(mini(stall_count, stall_list.size())):
			var sl: Dictionary = stall_list[i]
			var sa: float = float(sl["a"])
			var sp: Vector2 = Vector2(cos(sa), sin(sa)) * sr * 0.3
			if sp.distance_to(well_pos) < 1.7:
				continue
			k.set_xf(origin + Vector3(sp.x, 0.05, sp.y), -sa + PI * 0.5 + rng.randf_range(-0.2, 0.2))
			_build_stall(k, stl, float(sl.get("c", 0.5)), rng)
			occupied.append([sp, 1.3])
	# --- Houses --------------------------------------------------------------
	var house_list: Array = feat.get("houses", [])
	var n_house: int = clampi(4 + rank * 2 + int(pop / 26.0), 5, house_list.size())
	if quality == "low":
		n_house = maxi(4, int(round(float(n_house) * 0.72)))
	if not owned.is_empty() and not owned.has("house"):
		n_house = maxi(4, n_house - 2)
	for i: int in range(n_house):
		var hd: Dictionary = house_list[i]
		var ha: float = float(hd["a"])
		var hrad: float = clampf(float(hd["d"]), 0.34, 0.9) * sr
		var hpos: Vector2 = Vector2(cos(ha), sin(ha)) * hrad
		var placed: bool = false
		var try_d: float = 0.0
		var try_a: float = 0.0
		var base_w: float = (2.5 + 1.15 * float(hd.get("s", 1.0))) * (1.0 + 0.06 * float(rank - 1))
		var base_d: float = 2.5 + 1.0 * float(hd.get("kind", 0.5))
		var h_clear: float = sqrt(base_w * base_w + base_d * base_d) * 0.5 + 0.35
		for attempt: int in range(4):
			try_a = ha + float(attempt) * 0.42 * (1.0 if attempt % 2 == 1 else -1.0)
			try_d = hrad * (1.0 + 0.11 * float(attempt / 2))
			var cand: Vector2 = Vector2(cos(try_a), sin(try_a)) * minf(try_d, sr * 1.02)
			if cand.length() < plaza_r + h_clear:
				continue
			var ok: bool = true
			for oc: Array in occupied:
				if cand.distance_to(oc[0]) < float(oc[1]) + h_clear:
					ok = false
					break
			if ok:
				hpos = cand
				placed = true
				break
		if not placed:
			continue
		occupied.append([hpos, h_clear])
		var two_floor: bool = (rank >= 3 and float(hd.get("floor", 0.0)) > 0.35) or (rank >= 2 and float(hd.get("floor", 0.0)) > 0.72)
		var face_yaw2: float = atan2(-hpos.x, -hpos.y) + rng.randf_range(-0.14, 0.14)
		var hp_world: Vector3 = origin + Vector3(hpos.x, 0.0, hpos.y)
		k.set_xf(hp_world, face_yaw2)
		_house(k, base_w, base_d, 1.85 + (0.25 if rank >= 3 else 0.0), two_floor, stl, rng, rich, rank, hp_world, out, true)
		out["footprints"].append({"sid": s.id, "bid": "house", "pos": hp_world + Vector3(0.0, 1.6, 0.0), "radius": maxf(1.7, h_clear * 0.9)})
		if placed and float(hrad) / maxf(sr, 1.0) < 0.95 and quality != "low" and i % 2 == 0:
			# Short dirt path from the plaza to the house door.
			var to_c: Vector2 = -hpos.normalized()
			var front: Vector2 = hpos + to_c * (base_d * 0.5 + 0.3)
			k.set_xf(origin, 0.0)
			k.ground_strip(Vector3(well_pos.x, 0.04, well_pos.y), Vector3(front.x, 0.04, front.y), 0.62, DIRT.darkened(0.05))
	# --- Fields around the settlement ---------------------------------------
	_build_fields(k, feat, terrain, origin, sr, has_farm, stl, rng, quality, occupied)
	# --- Great Work monuments ------------------------------------------------
	var mon_list: Array = s.monuments if s.monuments is Array else []
	for mi: int in range(mon_list.size()):
		var wid: String = str(mon_list[mi])
		var mang: float = -PI * 0.5 + float(mi) * 1.15 + float(s.id % 5) * 0.37
		var mrad: float = sr * 1.16
		var mpos: Vector2 = Vector2(cos(mang), sin(mang)) * mrad
		for attempt2: int in range(5):
			var clash: bool = false
			for oc2: Array in occupied:
				if mpos.distance_to(oc2[0]) < float(oc2[1]) + 2.2:
					clash = true
					break
			if not clash:
				break
			mang += 0.33
			mpos = Vector2(cos(mang), sin(mang)) * mrad
		occupied.append([mpos, 2.4])
		var mw: Vector3 = origin + Vector3(mpos.x, 0.0, mpos.y)
		k.set_xf(mw, atan2(-mpos.x, -mpos.y))
		_monument(k, wid, s, rng)
		out["footprints"].append({"sid": s.id, "bid": "monument:" + wid, "pos": mw + Vector3(0.0, 3.0, 0.0), "radius": 2.6})
	k.clear_xf()
	out["triangles"] = k.triangle_count()
	if not k.is_empty():
		out["mesh"] = k.commit()
	return out


# ------------------------------------------------------------------ HOUSES --

static func _house(k: MeshKit3D, w: float, d: float, wall_h: float, two_floor: bool, stl: Dictionary, rng: RandomNumberGenerator, rich: float, rank: int, world_base: Vector3, out: Dictionary, with_smoke: bool) -> void:
	var style: String = str(stl["style"])
	var wall: Color = stl["wall"]
	var wall2: Color = stl["wall2"]
	var roof: Color = stl["roof"]
	var roof2: Color = stl["roof2"]
	var trim: Color = stl["trim"]
	var beam: Color = stl["beam"]
	var accent: Color = stl["accent"]
	var full_h: float = wall_h + (wall_h * 0.82 if two_floor else 0.0)
	if style == "cloth":
		_tent(k, w * 1.15, wall_h, stl, rng)
		return
	# Foundation plinth.
	k.box(Vector3(0.0, 0.2, 0.0), Vector3(w + 0.28, 0.42, d + 0.28), STONE.darkened(0.08))
	# Wall body.
	k.box(Vector3(0.0, 0.42 + full_h * 0.5, 0.0), Vector3(w, full_h, d), wall)
	# Floor band and story band.
	k.box(Vector3(0.0, 0.46 + wall_h * 0.5, 0.0), Vector3(w + 0.08, 0.12, d + 0.08), wall2.darkened(0.05))
	if two_floor:
		k.box(Vector3(0.0, 0.44 + wall_h, 0.0), Vector3(w + 0.12, 0.16, d + 0.12), beam)
		# Jetty upper floor slightly overhanging.
		k.box(Vector3(0.0, 0.44 + wall_h + wall_h * 0.41, 0.0), Vector3(w + 0.16, wall_h * 0.82, d + 0.16), wall.lightened(0.03))
	# Timber framing on visible corners and studs.
	if style == "timber" or style == "stone":
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.box(Vector3(sx * (w * 0.5 - 0.02), 0.42 + full_h * 0.5, sz * (d * 0.5 - 0.02)), Vector3(0.17, full_h, 0.17), beam)
		for sx2: float in [-0.5, 0.5]:
			k.box(Vector3(sx2 * w, 0.42 + full_h * 0.5, d * 0.5 + 0.02), Vector3(0.12, full_h, 0.07), beam)
			k.box(Vector3(sx2 * w, 0.42 + full_h * 0.5, -d * 0.5 - 0.02), Vector3(0.12, full_h, 0.07), beam)
		# Diagonal braces on the front face.
		if full_h > 2.3:
			k.box(Vector3(-w * 0.27, 0.42 + wall_h * 0.72, d * 0.5 + 0.035), Vector3(0.42, 0.1, 0.06), beam)
			k.box(Vector3(w * 0.27, 0.42 + wall_h * 0.72, d * 0.5 + 0.035), Vector3(0.42, 0.1, 0.06), beam)
	elif style == "stucco" and rank >= 2:
		# Cornice strip and corner pilasters.
		k.box(Vector3(0.0, 0.42 + full_h - 0.1, 0.0), Vector3(w + 0.2, 0.18, d + 0.2), trim)
		for sx3: float in [-1.0, 1.0]:
			k.box(Vector3(sx3 * (w * 0.5 + 0.01), 0.42 + full_h * 0.5, d * 0.5 + 0.01), Vector3(0.2, full_h, 0.1), trim)
			k.box(Vector3(sx3 * (w * 0.5 + 0.01), 0.42 + full_h * 0.5, -d * 0.5 - 0.01), Vector3(0.2, full_h, 0.1), trim)
	# Door (front +Z).
	var door_h: float = 1.3
	k.box(Vector3(0.0, 0.44 + door_h * 0.5, d * 0.5 + 0.035), Vector3(0.72, door_h + 0.12, 0.09), beam.darkened(0.15))
	k.box(Vector3(0.0, 0.44 + door_h * 0.5, d * 0.5 + 0.055), Vector3(0.58, door_h, 0.08), DOOR)
	k.box(Vector3(0.0, 0.44 + door_h + 0.1, d * 0.5 + 0.07), Vector3(0.92, 0.12, 0.14), trim if style != "timber" else beam)
	k.box(Vector3(0.36, 0.44 + 0.62, d * 0.5 + 0.1), Vector3(0.07, 0.07, 0.05), GOLD, 0.25)
	k.box(Vector3(0.0, 0.12, d * 0.5 + 0.42), Vector3(1.05, 0.2, 0.5), STONE)
	# Windows: warm glass with frames and shutters.
	var win_glow: float = 0.34 if rich < 0.9 else 0.42
	var y_lo: float = 0.42 + wall_h * 0.6
	for sx4: float in [-1.0, 1.0]:
		if w < 2.9 and sx4 > 0.0 and style == "adobe":
			continue
		_window(k, Vector3(sx4 * w * 0.29, y_lo, d * 0.5 + 0.03), Vector2(0.52, 0.58), Vector3(0, 0, 1), win_glow, trim, beam, accent, true)
		if w > 3.0 or style in ["timber", "stone"]:
			_window(k, Vector3(sx4 * (w * 0.5 + 0.03), y_lo, 0.0), Vector2(0.46, 0.52), Vector3(sx4, 0, 0), win_glow, trim, beam, accent, false)
	if two_floor:
		for sx5: float in [-1.0, 0.0, 1.0]:
			if sx5 == 0.0:
				_window(k, Vector3(0.0, 0.42 + wall_h + wall_h * 0.48, d * 0.5 + 0.11), Vector2(0.5, 0.54), Vector3(0, 0, 1), win_glow, trim, beam, accent, false)
			else:
				_window(k, Vector3(sx5 * w * 0.3, 0.42 + wall_h + wall_h * 0.48, d * 0.5 + 0.11), Vector2(0.46, 0.52), Vector3(0, 0, 1), win_glow, trim, beam, accent, true)
	# Roof.
	var roof_h: float = (1.25 + float(rng.randf_range(0.1, 0.45))) * (1.0 + 0.12 * float(rank - 1))
	if style == "stucco":
		roof_h *= 0.85
	var ridge_x: bool = w >= d * 0.92
	var top_y: float = 0.42 + full_h
	var overhang: float = 0.34 if style != "timber" else 0.42
	var gable_col: Color = wall.darkened(0.05) if style != "timber" else wall2
	k.gable_roof(Vector3(0.0, top_y, 0.0), w, d, roof_h, overhang, ridge_x, roof, gable_col)
	# Roof ridge cap, eave fascia and a second roof tone strip for depth.
	if ridge_x:
		k.box(Vector3(0.0, top_y + roof_h + 0.02, 0.0), Vector3(w + overhang * 2.0 + 0.1, 0.14, 0.26), roof2)
		k.box(Vector3(0.0, top_y + roof_h * 0.52, 0.0), Vector3(w + overhang * 2.0 + 0.02, 0.09, 0.22), roof2)
	else:
		k.box(Vector3(0.0, top_y + roof_h + 0.02, 0.0), Vector3(0.26, 0.14, d + overhang * 2.0 + 0.1), roof2)
		k.box(Vector3(0.0, top_y + roof_h * 0.52, 0.0), Vector3(0.22, 0.09, d + overhang * 2.0 + 0.02), roof2)
	if style == "timber" or style == "adobe":
		# Thatch / mud roof bundles: a few raised bands across the slope.
		var bands: int = 3
		for b_i: int in range(bands):
			var t: float = (float(b_i) + 0.6) / float(bands)
			if ridge_x:
				k.box(Vector3(0.0, top_y + roof_h * (1.0 - t * 0.82), (d * 0.25 + overhang * 0.5) * t), Vector3(w + overhang * 2.0, 0.07, 0.13), roof2.lightened(0.06))
				k.box(Vector3(0.0, top_y + roof_h * (1.0 - t * 0.82), -(d * 0.25 + overhang * 0.5) * t), Vector3(w + overhang * 2.0, 0.07, 0.13), roof2.lightened(0.06))
	# Dormer on larger homes.
	if two_floor and rng.randf() < 0.6:
		var dx: float = rng.randf_range(-w * 0.22, w * 0.22) if ridge_x else 0.0
		var dz: float = 0.0 if ridge_x else rng.randf_range(-d * 0.2, d * 0.2)
		var d_pos: Vector3 = Vector3(dx, top_y + roof_h * 0.42, dz + (d * 0.18 if ridge_x else 0.0))
		if ridge_x:
			k.box(d_pos, Vector3(0.9, 0.7, 0.9), wall)
			k.gable_roof(d_pos + Vector3(0.0, 0.35, 0.0), 0.9, 0.9, 0.45, 0.16, true, roof.lightened(0.05), wall)
			k.box(d_pos + Vector3(0.0, 0.05, 0.48), Vector3(0.4, 0.4, 0.06), GLASS, 0.3)
	# Porch posts for wealthy homes.
	if rich > 0.55 and style in ["stucco", "stone", "timber"]:
		for sx6: float in [-1.0, 1.0]:
			k.box(Vector3(sx6 * 0.62, 0.44 + 0.95, d * 0.5 + 0.62), Vector3(0.12, 1.9, 0.12), beam if style == "timber" else trim)
		k.box(Vector3(0.0, 0.44 + 1.98, d * 0.5 + 0.42), Vector3(1.6, 0.12, 0.95), roof2)
		k.ground_quad(Vector3(0.0, 0.05, d * 0.5 + 0.6), 1.5, 0.9, STONE_LIGHT)
	# Chimney and smoke.
	var chim_x: float = (w * 0.26) * (1.0 if rng.randf() < 0.5 else -1.0)
	var chim: Vector3 = Vector3(chim_x, top_y + roof_h * 0.55 + 0.2, -d * 0.12)
	k.box(chim, Vector3(0.44, 1.55, 0.44), trim.darkened(0.12) if style != "adobe" else wall2)
	k.box(chim + Vector3(0.0, 0.82, 0.0), Vector3(0.56, 0.14, 0.56), STONE_DARK)
	var smoke_p: Vector3 = k.xf.origin + k.xf.basis * (chim + Vector3(0.0, 0.92, 0.0))
	if with_smoke and rng.randf() < (0.5 if rich < 0.8 else 0.8):
		out["smoke"].append(smoke_p)
	# Hanging sign / banner for rich settlements.
	if rich > 0.75 and rng.randf() < 0.5:
		k.box(Vector3(w * 0.5 + 0.02, 0.44 + wall_h * 0.5 + 0.6, 0.0), Vector3(0.08, 0.36, 0.55), accent)
		k.box(Vector3(w * 0.5, 0.44 + wall_h * 0.5 + 0.1, 0.0), Vector3(0.14, 0.9, 0.08), beam)


static func _window(k: MeshKit3D, pos: Vector3, size: Vector2, normal: Vector3, glow: float, trim: Color, beam: Color, accent: Color, shutters: bool) -> void:
	# pos sits on the wall surface; normal is the outward wall axis.
	var n: Vector3 = normal.normalized()
	if absf(n.z) > 0.5:
		var sgn: float = signf(n.z)
		k.box(pos, Vector3(size.x + 0.18, size.y + 0.18, 0.06), trim)
		k.box(pos + n * 0.035, Vector3(size.x, size.y, 0.05), GLASS, glow)
		k.box(pos + n * 0.065, Vector3(0.06, size.y, 0.03), beam)
		k.box(pos + n * 0.065, Vector3(size.x, 0.06, 0.03), beam)
		if shutters:
			for s: float in [-1.0, 1.0]:
				k.box(pos + Vector3(s * (size.x * 0.5 + 0.2), 0.0, sgn * 0.02), Vector3(0.2, size.y + 0.08, 0.06), accent.darkened(0.15))
	else:
		var sgn_x: float = signf(n.x)
		k.box(pos, Vector3(0.06, size.y + 0.18, size.x + 0.18), trim)
		k.box(pos + n * 0.035, Vector3(0.05, size.y, size.x), GLASS, glow)
		k.box(pos + n * 0.065, Vector3(0.03, size.y, 0.06), beam)
		k.box(pos + n * 0.065, Vector3(0.03, 0.06, size.x), beam)
		if shutters:
			for s2: float in [-1.0, 1.0]:
				k.box(pos + Vector3(sgn_x * 0.02, 0.0, s2 * (size.x * 0.5 + 0.2)), Vector3(0.06, size.y + 0.08, 0.2), accent.darkened(0.15))


static func _tent(k: MeshKit3D, w: float, wall_h: float, stl: Dictionary, rng: RandomNumberGenerator) -> void:
	# Round felt tent: low cylinder wall, cone roof, wooden door frame, band.
	var wall: Color = stl["wall"]
	var roof: Color = stl["roof"]
	var trim: Color = stl["trim"]
	var r: float = w * 0.55
	k.cylinder(Vector3(0.0, 0.04, 0.0), r, r * 0.96, wall_h * 0.82, 10, wall, 0.0, false)
	k.cone(Vector3(0.0, 0.04 + wall_h * 0.82, 0.0), r * 1.14, wall_h * 0.85, 10, roof)
	k.cylinder(Vector3(0.0, 0.04 + wall_h * 0.8, 0.0), r * 1.02, r * 1.02, 0.16, 10, roof.darkened(0.15), 0.0, false)
	k.box(Vector3(0.0, 0.04 + wall_h * 0.36, r * 0.97), Vector3(0.75, wall_h * 0.72, 0.1), trim.darkened(0.35))
	k.box(Vector3(0.0, 0.04 + wall_h * 0.36, r * 0.99), Vector3(0.58, wall_h * 0.68, 0.1), DOOR)
	k.cylinder(Vector3(0.0, 0.04 + wall_h * 1.55, 0.0), 0.06, 0.06, 0.5, 5, trim)


# ------------------------------------------------------------- STRUCTURES --

static func _build_structure(k: MeshKit3D, cls: String, bid: String, level: int, stl: Dictionary, rich: float, rng: RandomNumberGenerator, world_pos: Vector3, yaw: float, out: Dictionary, s: SettlementState, origin: Vector3, sr: float) -> Dictionary:
	var info: Dictionary = {"radius": 2.6, "offset": Vector2.ZERO, "height": 2.2}
	var wall: Color = stl["wall"]
	var roof: Color = stl["roof"]
	var roof2: Color = stl["roof2"]
	var trim: Color = stl["trim"]
	var beam: Color = stl["beam"]
	var accent: Color = stl["accent"]
	var lv: float = clampf(float(level), 1.0, 3.0)
	match cls:
		"cropland":
			_barn(k, stl, rng, 3.0 + 0.3 * lv, 2.4, 2.1)
			info["radius"] = 2.4
			info["height"] = 1.8
		"garden":
			_greenhouse_frame(k, stl, rng)
			info["radius"] = 2.3
		"orchard":
			_barn(k, stl, rng, 2.6, 2.2, 1.9)
			info["radius"] = 2.2
		"pasture":
			_barn(k, stl, rng, 3.2 + 0.3 * lv, 2.6, 2.2)
			info["radius"] = 2.6
		"lumber_camp":
			_lumber_camp(k, stl, rng, lv)
			info["radius"] = 2.8
			info["height"] = 1.6
		"quarry":
			_quarry(k, stl, rng, lv)
			info["radius"] = 3.2
			info["height"] = 2.0
		"clay_pit":
			_pit(k, stl, rng, Color(0.62, 0.38, 0.25), lv)
			info["radius"] = 2.8
		"mine":
			var ore: Color = Color(0.45, 0.34, 0.30)
			if bid.contains("iron"):
				ore = Color(0.50, 0.34, 0.30)
			elif bid.contains("copper"):
				ore = Color(0.66, 0.40, 0.25)
			elif bid.contains("coal"):
				ore = Color(0.16, 0.16, 0.17)
			_mine(k, stl, rng, ore, lv)
			info["radius"] = 3.0
			info["height"] = 2.2
		"sawmill":
			_sawmill(k, stl, rng, lv)
			info["radius"] = 3.0
			info["height"] = 2.0
		"mill":
			_mill(k, stl, rng, lv, out, world_pos, yaw)
			info["radius"] = 2.4
			info["height"] = 5.0
		"bakery":
			_bakery(k, stl, rng, lv, out, world_pos, yaw)
			info["radius"] = 2.5
			info["height"] = 2.4
		"smelter":
			_smelter(k, stl, rng, lv, out, world_pos, yaw, trim)
			info["radius"] = 2.7
			info["height"] = 4.0
		"forge":
			_forge(k, stl, rng, lv, out, world_pos, yaw)
			info["radius"] = 2.6
			info["height"] = 2.2
		"kiln":
			_kiln(k, stl, rng, lv, out, world_pos, yaw)
			info["radius"] = 2.4
			info["height"] = 2.6
		"tailor":
			_workshop_house(k, stl, rng, 2.9, 2.7, accent, "cloth", lv)
			info["radius"] = 2.3
		"carpenter":
			_workshop_house(k, stl, rng, 3.2, 2.9, beam, "timber", lv)
			info["radius"] = 2.4
		"mason":
			_workshop_house(k, stl, rng, 3.0, 2.7, STONE_LIGHT, "stone", lv)
			for i: int in range(3):
				k.box(Vector3(1.9 + 0.55 * float(i % 2), 0.35 + 0.38 * float(i / 2), 0.6 - 0.5 * float(i)), Vector3(0.7, 0.55, 0.7), STONE_LIGHT.darkened(0.06 * float(i)))
			info["radius"] = 2.6
		"market":
			_market_hall(k, stl, rng, lv, accent)
			info["radius"] = 2.8
			info["height"] = 2.4
		"warehouse":
			_warehouse(k, stl, rng, 4.6 + 0.3 * lv, 3.0, 2.4 + 0.15 * lv)
			info["radius"] = 3.2
			info["height"] = 2.4
		"library":
			_civic_hall(k, stl, rng, 4.4, 3.0, 2.9, lv, accent, "library")
			info["radius"] = 3.0
			info["height"] = 4.2
		"school":
			_civic_hall(k, stl, rng, 3.8, 2.8, 2.5, lv, accent, "school")
			info["radius"] = 2.8
			info["height"] = 3.2
		"council":
			_civic_hall(k, stl, rng, 5.0, 3.4, 3.1, lv, accent, "council")
			info["radius"] = 3.4
			info["height"] = 5.0
		"hospital":
			_civic_hall(k, stl, rng, 4.2, 2.8, 2.4, lv, Color(0.76, 0.86, 0.74), "hospital")
			info["radius"] = 2.9
			if rng.randf() < 0.7:
				out["smoke"].append(world_pos + Vector3(0.0, 3.6, 0.0))
		"temple":
			_temple(k, stl, rng, lv, accent)
			info["radius"] = 3.0
			info["height"] = 4.5
		"waterworks":
			_waterworks(k, stl, rng, lv)
			info["radius"] = 3.2
			info["height"] = 2.2
		"workshop":
			_workshop_house(k, stl, rng, 3.4, 3.0, accent, "workshop", lv)
			info["radius"] = 2.5
		_:
			_house(k, 3.2, 2.8, 2.0, level >= 2, stl, rng, rich, 2, Vector3.ZERO, out, false)
			info["radius"] = 2.3
	return info


static func _barn(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, w: float, d: float, h: float) -> void:
	var wall: Color = stl["wall2"]
	var roof: Color = stl["roof"].darkened(0.05)
	var beam: Color = stl["beam"]
	k.box(Vector3(0.0, 0.15, 0.0), Vector3(w + 0.2, 0.3, d + 0.2), STONE.darkened(0.12))
	k.box(Vector3(0.0, 0.3 + h * 0.5, 0.0), Vector3(w, h, d), wall.darkened(0.04))
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * (w * 0.5 - 0.04), 0.3 + h * 0.5, d * 0.5 + 0.03), Vector3(0.16, h, 0.08), beam)
		k.box(Vector3(sx * (w * 0.5 - 0.04), 0.3 + h * 0.5, -d * 0.5 - 0.03), Vector3(0.16, h, 0.08), beam)
	k.box(Vector3(0.0, 0.3 + h * 0.5, -d * 0.5 - 0.03), Vector3(0.16, h, 0.08), beam)
	# Big double door with cross braces.
	k.box(Vector3(0.0, 0.3 + h * 0.42, d * 0.5 + 0.04), Vector3(1.6, h * 0.8, 0.1), STONE_DARK)
	k.box(Vector3(-0.38, 0.3 + h * 0.42, d * 0.5 + 0.06), Vector3(0.68, h * 0.72, 0.09), Color(0.56, 0.27, 0.18))
	k.box(Vector3(0.38, 0.3 + h * 0.42, d * 0.5 + 0.06), Vector3(0.68, h * 0.72, 0.09), Color(0.50, 0.24, 0.16))
	k.box(Vector3(0.0, 0.3 + h * 0.84, d * 0.5 + 0.07), Vector3(1.8, 0.14, 0.14), beam)
	k.gable_roof(Vector3(0.0, 0.3 + h, 0.0), w, d, 1.5, 0.36, w >= d, roof, wall.darkened(0.08))
	k.box(Vector3(0.0, 0.3 + h + 1.52, 0.0), Vector3(w + 0.78, 0.12, 0.22), roof.darkened(0.12))
	# Hay bales beside the barn.
	for i: int in range(2):
		k.cylinder(Vector3(w * 0.5 + 0.55, 0.25 + 0.5 * float(i), -0.3 + 0.8 * float(i)), 0.42, 0.42, 0.62, 7, Color(0.80, 0.68, 0.36), 0.0, true, Color(0.88, 0.77, 0.44))


static func _greenhouse_frame(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator) -> void:
	var beam: Color = stl["beam"]
	# Low stone bed frames and vegetable rows with a trellis arch.
	for i: int in range(3):
		var z: float = -1.0 + float(i) * 1.0
		k.box(Vector3(0.0, 0.16, z), Vector3(3.0, 0.3, 0.72), SOIL)
		k.box(Vector3(0.0, 0.36, z), Vector3(2.8, 0.18, 0.5), Color(0.30, 0.52, 0.22), 0.0, Color(0.40, 0.62, 0.28))
		for px: float in [-1.4, 1.4]:
			k.box(Vector3(px, 0.42, z), Vector3(0.14, 0.84, 0.14), WOOD)
	k.box(Vector3(-1.5, 0.25, 0.0), Vector3(0.12, 0.5, 3.1), WOOD)
	k.box(Vector3(1.5, 0.25, 0.0), Vector3(0.12, 0.5, 3.1), WOOD)
	# Trellis arch with climbing greens.
	for sx: float in [-1.25, 1.25]:
		k.box(Vector3(sx, 0.95, -1.35), Vector3(0.1, 1.5, 0.1), beam)
	k.box(Vector3(0.0, 1.72, -1.35), Vector3(2.7, 0.1, 0.1), beam)
	k.sphere(Vector3(-0.8, 1.72, -1.35), 0.38, Color(0.28, 0.48, 0.22), 3, 6)
	k.sphere(Vector3(0.1, 1.8, -1.35), 0.42, Color(0.32, 0.52, 0.24), 3, 6)
	k.sphere(Vector3(0.85, 1.72, -1.35), 0.34, Color(0.28, 0.46, 0.21), 3, 6)


static func _lumber_camp(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, lv: float) -> void:
	var beam: Color = stl["beam"]
	var roof: Color = stl["roof"].darkened(0.12)
	# Lean-to shed.
	for sx: float in [-1.5, 1.5]:
		k.box(Vector3(sx, 1.0, 1.0), Vector3(0.16, 2.0, 0.16), beam)
		k.box(Vector3(sx, 1.45, -0.9), Vector3(0.16, 2.9, 0.16), beam)
	k.box(Vector3(0.0, 2.02, 1.0), Vector3(3.3, 0.14, 0.16), beam)
	k.box(Vector3(0.0, 2.92, -0.9), Vector3(3.3, 0.14, 0.16), beam)
	# Slanted plank roof (single slope).
	var a: Vector3 = Vector3(-1.7, 2.25, 1.35)
	var b: Vector3 = Vector3(1.7, 2.25, 1.35)
	var c: Vector3 = Vector3(1.7, 3.15, -1.15)
	var e: Vector3 = Vector3(-1.7, 3.15, -1.15)
	k.quad(e, c, b, a, roof)
	k.box(Vector3(0.0, 2.2, 1.35), Vector3(3.44, 0.16, 0.1), beam)
	k.box(Vector3(0.0, 3.12, -1.15), Vector3(3.44, 0.16, 0.1), beam)
	# Log stacks.
	var log_c: Color = WOOD_LIGHT
	for row: int in range(2):
		for col: int in range(3 - row):
			var p0: Vector3 = Vector3(-1.4 + float(col) * 0.5 + float(row) * 0.25, 0.26 + float(row) * 0.44, -0.3)
			k.tube(p0, 0.23, p0 + Vector3(0.0, 0.0, 1.8), 0.22, 6, log_c.darkened(0.06 * float(row)))
			k.tube(p0 + Vector3(0.0, 0.0, 0.01), 0.15, p0 + Vector3(0.0, 0.0, 0.02), 0.15, 6, Color(0.74, 0.62, 0.42))
	# Chopping block with axe.
	k.cylinder(Vector3(1.7, 0.05, 0.7), 0.34, 0.32, 0.45, 7, WOOD)
	k.tube(Vector3(1.7, 0.52, 0.7), 0.045, Vector3(1.95, 1.2, 0.55), 0.04, 5, WOOD_LIGHT)
	k.box(Vector3(1.68, 0.55, 0.68), Vector3(0.34, 0.2, 0.08), IRON)


static func _quarry(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, lv: float) -> void:
	var beam: Color = stl["beam"]
	# Rock face blocks.
	var greys: Array = [Color(0.60, 0.59, 0.56), Color(0.52, 0.51, 0.49), Color(0.68, 0.66, 0.62)]
	for i: int in range(5):
		var sx: float = -1.6 + float(i % 3) * 1.15 + rng.randf_range(-0.15, 0.15)
		var sy: float = 0.45 + float(i / 3) * 1.1
		k.box(Vector3(sx, sy, -0.8 - 0.2 * float(i % 2)), Vector3(1.25, 1.15 + 0.2 * float((i + 1) % 2), 1.3), greys[i % 3])
	# Cut stone stacks.
	for i: int in range(4):
		k.box(Vector3(1.4 + 0.5 * float(i % 2), 0.3 + 0.48 * float(i / 2), 0.7 + 0.2 * float(i % 2)), Vector3(0.9, 0.44, 0.64), STONE_LIGHT.darkened(0.05 * float(i)))
	# Wooden derrick.
	k.box(Vector3(-0.3, 1.9, 0.9), Vector3(0.16, 3.6, 0.16), beam)
	k.box(Vector3(1.1, 1.5, 0.9), Vector3(0.16, 2.8, 0.16), beam)
	k.box(Vector3(0.4, 3.45, 0.9), Vector3(2.1, 0.14, 0.14), beam)
	k.box(Vector3(0.4, 2.55, 0.9), Vector3(1.3, 0.1, 0.1), beam)
	for j: int in range(4):
		k.box(Vector3(0.4, 3.3 - 0.2 * float(j), 1.6 + 0.22 * float(j)), Vector3(0.04, 0.9, 0.05), Color(0.75, 0.68, 0.5))


static func _pit(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, clay_col: Color, lv: float) -> void:
	var beam: Color = stl["beam"]
	# Clay mound and drying shed.
	k.sphere(Vector3(0.0, 0.1, -0.5), 1.5, clay_col.darkened(0.12), 3, 7, Vector3(1.2, 0.5, 0.9), 0.0, false, clay_col.lightened(0.1))
	for i: int in range(4):
		var a: float = float(i) * 1.6
		k.sphere(Vector3(cos(a) * 1.15, 0.25, sin(a) * 0.9 + 0.3), 0.45, clay_col.darkened(0.05), 3, 6, Vector3(1.1, 0.9, 1.0), 0.0, false, clay_col.lightened(0.15))
	for sx: float in [-1.6, 1.6]:
		k.box(Vector3(sx, 0.9, 1.2), Vector3(0.14, 1.8, 0.14), beam)
	k.box(Vector3(0.0, 1.86, 0.2), Vector3(3.5, 0.12, 2.4), Color(0.63, 0.48, 0.31))
	for i: int in range(3):
		k.cylinder(Vector3(-0.9 + 0.85 * float(i), 0.05, 1.5), 0.26, 0.32, 0.5, 7, Color(0.66, 0.38, 0.24), 0.0, false)


static func _mine(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, ore: Color, lv: float) -> void:
	var beam: Color = stl["beam"]
	# Rock hill with a timbered mine mouth.
	k.sphere(Vector3(0.0, 0.2, -1.1), 2.1, Color(0.44, 0.42, 0.40), 4, 7, Vector3(1.35, 0.78, 0.9), 0.0, false, Color(0.55, 0.53, 0.50))
	k.sphere(Vector3(1.6, 0.15, -0.8), 1.1, Color(0.40, 0.38, 0.36), 3, 6, Vector3(1.0, 0.8, 1.0), 0.0, false, Color(0.50, 0.48, 0.46))
	k.box(Vector3(0.0, 0.82, 0.3), Vector3(1.5, 1.64, 0.25), Color(0.07, 0.06, 0.06))
	k.box(Vector3(-0.86, 0.9, 0.36), Vector3(0.24, 1.8, 0.3), beam)
	k.box(Vector3(0.86, 0.9, 0.36), Vector3(0.24, 1.8, 0.3), beam)
	k.box(Vector3(0.0, 1.84, 0.36), Vector3(2.2, 0.28, 0.36), beam)
	k.quad(Vector3(-1.0, 1.98, 0.56), Vector3(1.0, 1.98, 0.56), Vector3(0.7, 0.5, 0.9), Vector3(-0.7, 0.5, 0.9), Color(0.12, 0.10, 0.09))
	# Ore heap and cart.
	for i: int in range(3):
		k.sphere(Vector3(1.35 + 0.3 * float(i), 0.22, 0.9 - 0.25 * float(i)), 0.34, ore.darkened(0.05 * float(i)), 2, 5, Vector3.ONE, 0.0, false, ore.lightened(0.18))
	k.box(Vector3(-1.45, 0.5, 0.95), Vector3(0.9, 0.42, 0.62), WOOD)
	k.box(Vector3(-1.45, 0.56, 0.95), Vector3(0.78, 0.3, 0.5), ore.lightened(0.06))
	k.cylinder(Vector3(-1.85, 0.34, 1.28), 0.22, 0.22, 0.08, 8, WOOD_DARK)
	k.cylinder(Vector3(-1.85, 0.26, 0.72), 0.22, 0.22, 0.08, 8, WOOD_DARK)
	k.box(Vector3(-1.4, 0.76, 1.08), Vector3(0.8, 0.07, 0.07), beam)


static func _sawmill(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, lv: float) -> void:
	var beam: Color = stl["beam"]
	var roof: Color = stl["roof"].darkened(0.08)
	# Open shed on posts.
	for sx: float in [-1.6, 1.6]:
		for sz: float in [-1.0, 1.0]:
			k.box(Vector3(sx, 1.05, sz), Vector3(0.18, 2.1, 0.18), beam)
	k.gable_roof(Vector3(0.0, 2.1, 0.0), 3.4, 2.2, 1.05, 0.35, true, roof, beam.lightened(0.15))
	# Saw bench with a big blade.
	k.box(Vector3(0.0, 0.72, 0.0), Vector3(2.0, 0.2, 0.8), WOOD_LIGHT)
	for sx2: float in [-0.8, 0.8]:
		k.box(Vector3(sx2, 0.4, 0.0), Vector3(0.18, 0.7, 0.7), WOOD)
	k.cylinder(Vector3(1.0, 0.6, 0.0), 0.05, 0.05, 0.08, 6, IRON)
	k.cylinder(Vector3(1.08, 0.6, 0.0), 0.52, 0.52, 0.05, 10, IRON.lightened(0.15), 0.0, true, Color(0.55, 0.56, 0.58))
	k.tube(Vector3(0.0, 0.86, -1.3), 0.2, Vector3(2.3, 0.86, -1.3), 0.2, 6, WOOD_LIGHT)
	k.tube(Vector3(0.0, 0.86, -1.7), 0.2, Vector3(2.3, 0.86, -1.7), 0.2, 6, WOOD_LIGHT.darkened(0.07))
	k.box(Vector3(-1.75, 0.4, 0.5), Vector3(0.9, 0.8, 1.4), Color(0.62, 0.46, 0.28))


static func _mill(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, lv: float, out: Dictionary, world_pos: Vector3, yaw: float) -> void:
	var style: String = str(stl["style"])
	var wall: Color = stl["wall"] if style == "stone" else stl["wall2"].darkened(0.05)
	if style == "timber" or style == "stucco" or style == "painted":
		wall = stl["wall"].darkened(0.06)
	var roof: Color = stl["roof"]
	var tower_h: float = 4.3 + 0.35 * lv
	k.cylinder(Vector3(0.0, 0.0, 0.0), 1.75, 1.4, 0.6, 10, STONE_DARK)
	k.cylinder(Vector3(0.0, 0.6, 0.0), 1.55, 1.15, tower_h, 10, wall)
	k.cylinder(Vector3(0.0, 0.6 + tower_h * 0.5, 0.0), 1.42, 1.40, 0.2, 10, stl["trim"])
	k.cone(Vector3(0.0, 0.6 + tower_h, 0.0), 1.42, 1.55, 10, roof)
	# Door and windows on the tower.
	k.box(Vector3(0.0, 0.6 + 0.65, 1.5), Vector3(0.7, 1.3, 0.22), DOOR)
	k.box(Vector3(0.0, 0.6 + 1.36, 1.52), Vector3(0.9, 0.14, 0.26), stl["beam"])
	k.box(Vector3(0.0, 0.6 + tower_h * 0.72, 1.33), Vector3(0.46, 0.6, 0.2), GLASS, 0.36)
	k.box(Vector3(-0.8, 0.6 + tower_h * 0.42, 1.08), Vector3(0.46, 0.56, 0.2), GLASS, 0.32)
	# Hub and axle; the sails are a separate rotating mesh.
	var hub: Vector3 = Vector3(0.0, 0.6 + tower_h * 0.86, 1.72)
	k.tube(hub - Vector3(0.0, 0.0, 0.5), 0.2, hub + Vector3(0.0, 0.0, 0.3), 0.16, 7, stl["beam"])
	out["flags"].append({"type": "mill", "hub": world_pos + Basis(Vector3.UP, yaw) * (hub + Vector3(0.0, 0.0, 0.28)), "yaw": yaw, "radius": 2.6 + 0.15 * lv, "speed": 0.55 + 0.12 * float(lv)})


static func _bakery(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, lv: float, out: Dictionary, world_pos: Vector3, yaw: float) -> void:
	_house(k, 3.2, 2.7, 1.95, lv >= 2 and false, stl, rng, 0.6, 2, Vector3.ZERO, out, false)
	# Domed bread oven and floury chimney on the side.
	var brick: Color = Color(0.62, 0.36, 0.25)
	k.cylinder(Vector3(1.9, 0.05, 0.6), 1.0, 0.92, 0.7, 9, brick.darkened(0.08))
	k.sphere(Vector3(1.9, 0.72, 0.6), 0.88, brick, 4, 9, Vector3(1.0, 0.72, 1.0), 0.0, false, brick.lightened(0.12))
	k.box(Vector3(1.9, 0.62, 1.42), Vector3(0.55, 0.6, 0.2), Color(0.08, 0.05, 0.04))
	k.box(Vector3(1.9, 0.48, 1.44), Vector3(0.42, 0.28, 0.12), Color(1.0, 0.55, 0.2), 0.9)
	k.cylinder(Vector3(2.35, 0.5, 0.1), 0.26, 0.22, 2.3, 7, brick.darkened(0.12))
	k.box(Vector3(2.35, 2.9, 0.1), Vector3(0.62, 0.16, 0.62), STONE_DARK)
	k.box(Vector3(1.9, 0.05, 2.1), Vector3(1.5, 0.14, 0.6), WOOD_LIGHT)  # bread peel table
	for i: int in range(3):
		k.sphere(Vector3(1.45 + 0.42 * float(i), 0.24, 2.1), 0.17, Color(0.82, 0.60, 0.32), 2, 6, Vector3(1.4, 0.75, 0.9))
	out["smoke"].append(world_pos + Basis(Vector3.UP, yaw) * Vector3(2.35, 3.05, 0.1))


static func _smelter(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, lv: float, out: Dictionary, world_pos: Vector3, yaw: float, trim: Color) -> void:
	var stone: Color = Color(0.44, 0.42, 0.40)
	var brick: Color = Color(0.52, 0.31, 0.24)
	# Stone furnace block with tapering chimney.
	k.box(Vector3(0.0, 1.15, 0.0), Vector3(3.2, 2.3, 2.7), stone)
	k.box(Vector3(0.0, 0.2, 0.0), Vector3(3.5, 0.4, 3.0), stone.darkened(0.12))
	k.cylinder(Vector3(0.65, 2.3, -0.45), 0.72, 0.44, 4.2 + 0.4 * lv, 8, brick.darkened(0.06))
	k.cylinder(Vector3(0.65, 6.4 + 0.4 * lv, -0.45), 0.52, 0.46, 0.26, 8, stone.darkened(0.1))
	# Glowing furnace mouths (front and side).
	k.box(Vector3(-0.55, 0.9, 1.36), Vector3(1.0, 0.95, 0.1), Color(0.06, 0.04, 0.03))
	k.box(Vector3(-0.55, 0.82, 1.4), Vector3(0.78, 0.6, 0.08), Color(1.0, 0.48, 0.14), 1.0)
	k.box(Vector3(-0.05, 1.5, 1.36), Vector3(0.9, 0.14, 0.12), DOOR)
	k.box(Vector3(1.62, 0.9, 0.25), Vector3(0.1, 0.7, 0.7), Color(1.0, 0.45, 0.12), 0.85)
	# Ore and ingot piles, bellows housing, work shed roof.
	for i: int in range(4):
		k.box(Vector3(-1.45, 0.34 + 0.26 * float(i / 2), 1.55 + 0.26 * float(i % 2)), Vector3(0.42, 0.2, 0.22), Color(0.72, 0.48, 0.28), 0.08)
	k.sphere(Vector3(1.5, 0.25, -1.3), 0.65, Color(0.36, 0.26, 0.22), 3, 6, Vector3(1.0, 0.7, 1.0), 0.0, false, Color(0.48, 0.34, 0.28))
	for sx: float in [-1.45, 1.45]:
		k.box(Vector3(sx, 0.9, 1.35), Vector3(0.14, 1.8, 0.14), stl["beam"])
	k.box(Vector3(0.0, 1.86, 0.4), Vector3(3.4, 0.12, 2.3), stl["roof"].darkened(0.15))
	out["smoke"].append(world_pos + Basis(Vector3.UP, yaw) * Vector3(0.65, 6.9 + 0.4 * lv, -0.45))


static func _forge(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, lv: float, out: Dictionary, world_pos: Vector3, yaw: float) -> void:
	var roof: Color = stl["roof"].darkened(0.1)
	var beam: Color = stl["beam"]
	var wall: Color = stl["wall2"].darkened(0.06)
	# Stone forge body, open on the front.
	k.box(Vector3(0.0, 0.2, 0.0), Vector3(3.4, 0.4, 2.9), STONE)
	k.box(Vector3(0.0, 1.35, -1.2), Vector3(3.1, 1.9, 0.5), wall)
	k.box(Vector3(-1.35, 1.35, 0.0), Vector3(0.5, 1.9, 2.2), wall)
	k.box(Vector3(1.35, 1.35, 0.0), Vector3(0.5, 1.9, 2.2), wall)
	for sx: float in [-1.3, 1.3]:
		k.box(Vector3(sx, 1.35, 1.26), Vector3(0.2, 2.2, 0.2), beam)
	k.gable_roof(Vector3(0.0, 2.3, 0.0), 4.0, 2.9, 1.25, 0.34, true, roof, beam.lightened(0.16))
	# Hearth with glowing coals and a hood feeding the chimney.
	k.box(Vector3(-0.35, 0.72, -0.45), Vector3(1.45, 0.85, 1.1), STONE_DARK)
	k.box(Vector3(-0.35, 1.02, -0.45), Vector3(1.0, 0.3, 0.7), Color(1.0, 0.45, 0.12), 1.0)
	k.box(Vector3(-0.35, 1.75, -0.5), Vector3(1.25, 0.75, 0.9), stone_or(STONE_DARK, 0.06))
	k.cylinder(Vector3(-0.35, 2.1, -0.5), 0.42, 0.32, 3.3 + 0.3 * lv, 7, Color(0.42, 0.40, 0.38))
	k.box(Vector3(-0.35, 5.4 + 0.3 * lv, -0.5), Vector3(0.78, 0.16, 0.78), STONE_DARK)
	# Anvil, quench tub, tool rack and ingots.
	k.box(Vector3(0.75, 0.62, 0.55), Vector3(0.34, 0.42, 0.62), IRON)
	k.box(Vector3(0.75, 0.38, 0.55), Vector3(0.5, 0.22, 0.5), WOOD_DARK)
	k.box(Vector3(0.75, 0.86, 0.42), Vector3(0.34, 0.14, 0.36), IRON.lightened(0.12))
	k.cylinder(Vector3(1.35, 0.4, 1.0), 0.38, 0.42, 0.52, 8, WOOD, 0.0, false)
	k.cylinder(Vector3(1.35, 0.86, 1.0), 0.34, 0.34, 0.06, 8, Color(0.25, 0.45, 0.55), 0.0, true)
	for i: int in range(3):
		k.box(Vector3(-0.75 + 0.26 * float(i), 0.52, 0.95), Vector3(0.22, 0.12, 0.5), stl["accent"].lerp(GOLD, 0.5), 0.06)
	out["smoke"].append(world_pos + Basis(Vector3.UP, yaw) * Vector3(-0.35, 5.6 + 0.3 * lv, -0.5))


static func stone_or(c: Color, add: float) -> Color:
	return Color(minf(1.0, c.r + add), minf(1.0, c.g + add), minf(1.0, c.b + add))


static func _kiln(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, lv: float, out: Dictionary, world_pos: Vector3, yaw: float) -> void:
	var brick: Color = Color(0.58, 0.36, 0.27)
	k.cylinder(Vector3(0.0, 0.05, 0.0), 1.35, 1.2, 0.5, 9, STONE_DARK)
	k.sphere(Vector3(0.0, 0.55, 0.0), 1.2, brick.darkened(0.06), 5, 10, Vector3(1.0, 1.15, 1.0), 0.0, false, brick.lightened(0.1))
	k.cylinder(Vector3(0.45, 1.55, -0.2), 0.34, 0.26, 1.9 + 0.25 * lv, 7, brick.darkened(0.14))
	k.box(Vector3(0.0, 0.55, 1.28), Vector3(0.6, 0.62, 0.16), Color(0.07, 0.05, 0.04))
	k.box(Vector3(0.0, 0.48, 1.32), Vector3(0.44, 0.32, 0.1), Color(1.0, 0.5, 0.16), 0.95)
	# Drying shed with pots.
	for sx: float in [-1.6]:
		k.box(Vector3(sx, 0.8, 0.9), Vector3(0.14, 1.6, 0.14), stl["beam"])
		k.box(Vector3(sx - 0.8, 0.8, 0.9), Vector3(0.14, 1.6, 0.14), stl["beam"])
		k.box(Vector3(sx - 0.4, 1.66, 0.2), Vector3(1.8, 0.1, 2.0), stl["beam"].lightened(0.15))
	for i: int in range(5):
		var px: float = -2.5 + 0.42 * float(i % 3)
		var pz: float = 0.3 + 0.55 * float(i / 3)
		k.cylinder(Vector3(px, 0.05, pz), 0.12, 0.2, 0.34, 7, Color(0.68, 0.42, 0.27), 0.0, false)
		k.cylinder(Vector3(px, 0.39, pz), 0.2, 0.12, 0.1, 7, Color(0.74, 0.48, 0.32), 0.0, true)
	out["smoke"].append(world_pos + Basis(Vector3.UP, yaw) * Vector3(0.45, 3.55 + 0.25 * lv, -0.2))


static func _workshop_house(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, w: float, d: float, accent: Color, trade: String, lv: float) -> void:
	var wall: Color = stl["wall"]
	var roof: Color = stl["roof"]
	var beam: Color = stl["beam"]
	k.box(Vector3(0.0, 0.2, 0.0), Vector3(w + 0.24, 0.4, d + 0.24), STONE.darkened(0.08))
	k.box(Vector3(0.0, 0.4 + 1.25, 0.0), Vector3(w, 2.5, d), wall)
	k.gable_roof(Vector3(0.0, 2.9, 0.0), w, d, 1.15, 0.32, w >= d, roof, wall.darkened(0.06))
	k.box(Vector3(0.0, 2.92, 0.0), Vector3(w + 0.66, 0.13, 0.24), roof.darkened(0.12))
	# Open shopfront under a striped awning.
	k.box(Vector3(-w * 0.22, 1.3, d * 0.5 + 0.04), Vector3(1.3, 1.5, 0.14), Color(0.10, 0.08, 0.07))
	k.box(Vector3(-w * 0.22, 0.85, d * 0.5 + 0.16), Vector3(1.1, 0.5, 0.34), WOOD_LIGHT)
	k.box(Vector3(-w * 0.22, 1.14, d * 0.5 + 0.2), Vector3(1.05, 0.12, 0.3), accent.lightened(0.12))
	var a_col: Color = accent if accent.get_luminance() < 0.62 else accent.darkened(0.25)
	for i: int in range(4):
		var x0: float = -w * 0.5 - 0.1 + float(i) * (w + 0.2) * 0.26
		var x1: float = x0 + (w + 0.2) * 0.26
		var c_strip: Color = a_col if i % 2 == 0 else CREAM
		k.quad(Vector3(x0, 2.28, d * 0.5 + 1.0), Vector3(x1, 2.28, d * 0.5 + 1.0), Vector3(x1, 2.62, d * 0.5 + 0.06), Vector3(x0, 2.62, d * 0.5 + 0.06), c_strip)
		k.quad(Vector3(x1, 2.62, d * 0.5 + 0.06), Vector3(x0, 2.62, d * 0.5 + 0.06), Vector3(x0, 2.28, d * 0.5 + 1.0), Vector3(x1, 2.28, d * 0.5 + 1.0), c_strip.darkened(0.15))
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * (w * 0.5 + 0.05), 1.25, d * 0.5 + 0.95), Vector3(0.1, 2.2, 0.1), beam)
	if trade == "cloth":
		# Hanging cloth lengths.
		for i: int in range(4):
			var cc: Color = [Color(0.72, 0.26, 0.24), Color(0.26, 0.46, 0.66), Color(0.82, 0.68, 0.32), Color(0.36, 0.56, 0.36)][i]
			k.box(Vector3(w * 0.22 + 0.24 * float(i % 2), 1.75 - 0.05 * float(i), d * 0.5 + 0.42 + 0.1 * float(i)), Vector3(0.2, 0.85, 0.06), cc)
		_window(k, Vector3(w * 0.26, 1.6, d * 0.5 + 0.03), Vector2(0.5, 0.6), Vector3(0, 0, 1), 0.3, stl["trim"], beam, accent, false)
	elif trade == "timber":
		for i: int in range(3):
			k.box(Vector3(w * 0.32 + 0.3 * float(i % 2), 0.3 + 0.3 * float(i / 2), d * 0.5 + 0.5), Vector3(0.3, 0.28, 1.4), WOOD_LIGHT.darkened(0.04 * float(i)))
		_window(k, Vector3(w * 0.26, 1.6, d * 0.5 + 0.03), Vector2(0.5, 0.6), Vector3(0, 0, 1), 0.3, stl["trim"], beam, accent, false)
	else:
		_window(k, Vector3(w * 0.26, 1.6, d * 0.5 + 0.03), Vector2(0.5, 0.6), Vector3(0, 0, 1), 0.3, stl["trim"], beam, accent, false)


static func _market_hall(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, lv: float, accent: Color) -> void:
	var wall: Color = stl["wall"]
	var roof: Color = stl["roof"]
	var beam: Color = stl["beam"]
	var trim: Color = stl["trim"]
	# Open pillared market hall with a raised roof and goods beneath.
	k.box(Vector3(0.0, 0.12, 0.0), Vector3(4.4, 0.24, 3.4), PAVE.darkened(0.06))
	for sx: float in [-1.9, -0.65, 0.65, 1.9]:
		for sz: float in [-1.35, 1.35]:
			k.box(Vector3(sx, 1.35, sz), Vector3(0.24, 2.5, 0.24), trim)
			k.box(Vector3(sx, 0.34, sz), Vector3(0.38, 0.24, 0.38), STONE)
	k.box(Vector3(0.0, 2.66, 0.0), Vector3(4.5, 0.26, 3.3), beam)
	k.gable_roof(Vector3(0.0, 2.78, 0.0), 4.5, 3.2, 1.35, 0.3, true, roof, wall.darkened(0.06))
	k.box(Vector3(0.0, 2.78 + 1.38, 0.0), Vector3(5.2, 0.14, 0.26), roof.darkened(0.14))
	# Banner over the entrance.
	k.box(Vector3(0.0, 2.3, 1.56), Vector3(1.6, 0.42, 0.06), accent)
	# Counters and goods.
	for i: int in range(2):
		var cx: float = -1.0 + 2.0 * float(i)
		k.box(Vector3(cx, 0.62, 0.3), Vector3(1.5, 0.66, 0.9), WOOD_LIGHT)
		k.box(Vector3(cx, 0.98, 0.3), Vector3(1.44, 0.1, 0.84), WOOD)
		for g: int in range(3):
			k.sphere(Vector3(cx - 0.45 + 0.45 * float(g), 1.12, 0.3), 0.17, [Color(0.82, 0.42, 0.24), Color(0.62, 0.72, 0.28), Color(0.86, 0.74, 0.36)][(g + i) % 3], 2, 5)
		k.box(Vector3(cx, 0.2, 0.3), Vector3(1.2, 0.3, 0.5), WOOD_DARK)


static func _warehouse(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, w: float, d: float, h: float) -> void:
	var wall: Color = stl["wall2"].darkened(0.05)
	var roof: Color = stl["roof"].darkened(0.08)
	var beam: Color = stl["beam"]
	k.box(Vector3(0.0, 0.2, 0.0), Vector3(w + 0.3, 0.4, d + 0.3), STONE.darkened(0.1))
	k.box(Vector3(0.0, 0.4 + h * 0.5, 0.0), Vector3(w, h, d), wall)
	for sx: float in [-1.0, -0.34, 0.34, 1.0]:
		k.box(Vector3(sx * (w * 0.5 - 0.05), 0.4 + h * 0.5, d * 0.5 + 0.03), Vector3(0.16, h, 0.08), beam)
		k.box(Vector3(sx * (w * 0.5 - 0.05), 0.4 + h * 0.5, -d * 0.5 - 0.03), Vector3(0.16, h, 0.08), beam)
	k.box(Vector3(0.0, 0.4 + h * 0.5, -d * 0.5 - 0.03), Vector3(w, 0.16, 0.08), beam)
	k.gable_roof(Vector3(0.0, 0.4 + h, 0.0), w, d, 1.5, 0.36, true, roof, wall.darkened(0.07))
	k.box(Vector3(0.0, 0.4 + h + 1.52, 0.0), Vector3(w + 0.78, 0.13, 0.24), roof.darkened(0.13))
	# Loading doors and crates.
	k.box(Vector3(0.0, 0.4 + h * 0.42, d * 0.5 + 0.05), Vector3(1.9, h * 0.78, 0.1), STONE_DARK)
	k.box(Vector3(-0.46, 0.4 + h * 0.42, d * 0.5 + 0.07), Vector3(0.82, h * 0.72, 0.09), DOOR)
	k.box(Vector3(0.46, 0.4 + h * 0.42, d * 0.5 + 0.07), Vector3(0.82, h * 0.72, 0.09), DOOR.lightened(0.06))
	k.box(Vector3(0.0, 0.4 + h * 0.84, d * 0.5 + 0.08), Vector3(2.1, 0.15, 0.15), beam)
	for i: int in range(4):
		var bx: float = 1.75 + 0.62 * float(i % 2)
		var bz: float = 0.4 + 0.56 * float(i / 2)
		k.box(Vector3(bx, 0.34 + 0.5 * float(i / 2), bz), Vector3(0.55, 0.55, 0.55), WOOD_LIGHT.darkened(0.05 * float(i)))
		k.box(Vector3(bx, 0.34 + 0.5 * float(i / 2), bz), Vector3(0.58, 0.08, 0.08), WOOD_DARK)
	k.cylinder(Vector3(-1.9, 0.05, d * 0.5 + 0.55), 0.36, 0.4, 0.82, 8, WOOD.darkened(0.06))
	k.cylinder(Vector3(-1.9, 0.3, d * 0.5 + 0.55), 0.41, 0.41, 0.07, 8, IRON)
	k.cylinder(Vector3(-1.9, 0.68, d * 0.5 + 0.55), 0.41, 0.41, 0.07, 8, IRON)


static func _civic_hall(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, w: float, d: float, h: float, lv: float, accent: Color, role: String) -> void:
	var style: String = str(stl["style"])
	var wall: Color = stl["wall"]
	var roof: Color = stl["roof"]
	var trim: Color = stl["trim"]
	var beam: Color = stl["beam"]
	var stone_wall: bool = style in ["stone", "stucco"] or role == "council"
	var body_col: Color = (Color(0.82, 0.79, 0.71) if stone_wall else wall)
	if role == "library":
		body_col = wall.lightened(0.04)
	# Stepped stylobate.
	k.box(Vector3(0.0, 0.16, 0.1), Vector3(w + 0.9, 0.32, d + 1.0), STONE)
	k.box(Vector3(0.0, 0.4, 0.0), Vector3(w + 0.45, 0.2, d + 0.45), STONE_LIGHT)
	# Main hall.
	k.box(Vector3(0.0, 0.5 + h * 0.5, 0.0), Vector3(w, h, d), body_col)
	k.box(Vector3(0.0, 0.56 + h, 0.0), Vector3(w + 0.3, 0.22, d + 0.3), trim)
	# Tall front columns with bases and capitals.
	var n_col: int = 4 if role != "hospital" else 2
	for i: int in range(n_col):
		var cx: float = -w * 0.5 + 0.55 + float(i) * (w - 1.1) / float(maxi(1, n_col - 1))
		k.box(Vector3(cx, 0.62, d * 0.5 + 0.42), Vector3(0.4, 0.2, 0.4), STONE_LIGHT)
		k.cylinder(Vector3(cx, 0.72, d * 0.5 + 0.42), 0.2, 0.17, h * 0.88, 9, CREAM if style != "stone" else STONE_LIGHT)
		k.box(Vector3(cx, 0.78 + h * 0.88, d * 0.5 + 0.42), Vector3(0.46, 0.2, 0.46), trim)
	# Portico roof / pediment.
	k.box(Vector3(0.0, 0.5 + h + 0.15, d * 0.5 + 0.3), Vector3(w + 0.1, 0.24, 1.3), trim)
	k.box(Vector3(0.0, 0.5 + h + 0.42, d * 0.5 + 0.35), Vector3(w + 0.25, 0.32, 1.4), body_col)
	# Great doors and tall windows.
	k.box(Vector3(0.0, 0.55 + 0.82, d * 0.5 + 0.04), Vector3(1.25, 1.64, 0.1), beam.darkened(0.1))
	k.box(Vector3(0.0, 0.55 + 0.78, d * 0.5 + 0.06), Vector3(1.04, 1.5, 0.09), DOOR)
	k.box(Vector3(0.0, 0.55 + 1.64, d * 0.5 + 0.09), Vector3(1.6, 0.16, 0.16), trim)
	var win_y: float = 0.55 + h * 0.56
	for i: int in range(3):
		var wx: float = (float(i) - 1.0) * w * 0.3
		if absf(wx) < 0.7:
			continue
		_window(k, Vector3(wx, win_y, d * 0.5 + 0.04), Vector2(0.55, 0.95), Vector3(0, 0, 1), 0.36, trim, beam, accent, false)
		_window(k, Vector3(wx, win_y, -d * 0.5 - 0.04), Vector2(0.55, 0.95), Vector3(0, 0, -1), 0.3, trim, beam, accent, false)
	# Main roof.
	var roof_h: float = 1.45 + 0.2 * float(lv)
	k.gable_roof(Vector3(0.0, 0.5 + h + 0.36, 0.0), w, d, roof_h, 0.42, w >= d, roof, body_col.darkened(0.06))
	k.box(Vector3(0.0, 0.5 + h + 0.36 + roof_h + 0.02, 0.0), Vector3(w + 0.9, 0.15, 0.28), roof.darkened(0.14))
	# Role-specific crown: tower, dome or spire.
	var tower_h: float = 0.0
	if role == "council":
		tower_h = 2.6 + 0.3 * lv
		k.box(Vector3(w * 0.28, 0.5 + h + 0.5 + tower_h * 0.5, -d * 0.18), Vector3(1.15, tower_h, 1.15), body_col.lightened(0.03))
		k.pyramid_roof(Vector3(w * 0.28, 0.5 + h + 0.5 + tower_h, -d * 0.18), 1.15, 1.6, 0.2, roof.darkened(0.05))
		k.cylinder(Vector3(w * 0.28, 0.5 + h + 0.5 + tower_h + 1.7, -d * 0.18), 0.035, 0.03, 1.1, 5, GOLD, 0.3)
		k.box(Vector3(w * 0.28, 0.5 + h + 0.5 + tower_h * 0.7, -d * 0.18 + 0.59), Vector3(0.46, 0.52, 0.08), GLASS, 0.4)
		# Realm banners flanking the door.
		for sx: float in [-1.0, 1.0]:
			var bx2: float = sx * (w * 0.5 + 0.3)
			k.cylinder(Vector3(bx2, 0.4, d * 0.5 + 0.6), 0.05, 0.04, h + 1.5, 6, beam)
			k.box(Vector3(bx2 + 0.34, 0.4 + h + 0.7, d * 0.5 + 0.6), Vector3(0.62, 0.95, 0.05), accent)
			k.box(Vector3(bx2 + 0.34, 0.4 + h + 0.15, d * 0.5 + 0.6), Vector3(0.62, 0.26, 0.055), accent.darkened(0.25))
	elif role == "library":
		# Round reading tower with a pointed roof.
		var tr: float = 1.45
		var th: float = 3.4 + 0.3 * lv
		k.cylinder(Vector3(-w * 0.3, 0.5 + h + 0.3, -d * 0.22), tr, tr * 0.94, th, 10, body_col.lightened(0.02))
		k.cylinder(Vector3(-w * 0.3, 0.5 + h + 0.3 + th, -d * 0.22), tr * 1.08, tr * 1.04, 0.24, 10, trim)
		k.cone(Vector3(-w * 0.3, 0.5 + h + 0.54 + th, -d * 0.22), tr * 1.1, 2.3, 10, roof.darkened(0.04))
		k.box(Vector3(-w * 0.3, 0.5 + h + 0.3 + th * 0.62, -d * 0.22 + tr * 0.88), Vector3(0.44, 0.66, 0.14), GLASS, 0.42)
		k.cylinder(Vector3(-w * 0.3, 0.5 + h + 0.54 + th + 2.28, -d * 0.22), 0.04, 0.03, 0.8, 5, GOLD, 0.3)
	elif role == "school":
		# Small bell cupola.
		k.box(Vector3(0.0, 0.5 + h + 0.36 + roof_h + 0.32, 0.0), Vector3(0.8, 0.64, 0.8), body_col.lightened(0.05))
		k.pyramid_roof(Vector3(0.0, 0.5 + h + 0.36 + roof_h + 0.64, 0.0), 0.8, 0.8, 0.14, roof.darkened(0.05))
		k.box(Vector3(0.0, 0.5 + h + 0.36 + roof_h + 0.36, 0.41), Vector3(0.36, 0.36, 0.06), GOLD, 0.25)
	elif role == "hospital":
		# Herb garden and a small chimney.
		for i: int in range(3):
			k.box(Vector3(-1.3 + 1.0 * float(i), 0.22, d * 0.5 + 1.15), Vector3(0.9, 0.34, 0.7), SOIL)
			k.box(Vector3(-1.3 + 1.0 * float(i), 0.44, d * 0.5 + 1.15), Vector3(0.8, 0.2, 0.58), Color(0.32, 0.54, 0.26), 0.0, Color(0.44, 0.64, 0.32))
		k.box(Vector3(w * 0.28, 0.5 + h + roof_h * 0.75, -d * 0.1), Vector3(0.46, 1.5, 0.46), STONE_DARK)
	else:
		# Library-like dome for other halls.
		k.sphere(Vector3(0.0, 0.5 + h + 0.4 + roof_h * 0.6, 0.0), 1.1, trim, 3, 9, Vector3(1.0, 0.75, 1.0), 0.0, false, GOLD.lerp(trim, 0.6))


static func _temple(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, lv: float, accent: Color) -> void:
	var stone: Color = Color(0.84, 0.81, 0.75)
	var roof: Color = stl["roof2"].darkened(0.05)
	for s: float in [-1.0, 1.0]:
		for s2: float in [-1.0, 1.0]:
			k.box(Vector3(s * 1.25, 0.5, s2 * 1.55), Vector3(0.14, 1.0, 0.14), STONE_LIGHT)
	k.box(Vector3(0.0, 0.4, 0.0), Vector3(3.6, 0.8, 4.2), marble_or(stone, 0.0))
	for i: int in range(4):
		var cx: float = -1.3 + 0.867 * float(i)
		k.cylinder(Vector3(cx, 0.8, 2.5), 0.2, 0.17, 2.7, 9, stone.lightened(0.05))
	k.box(Vector3(0.0, 3.6, 0.6), Vector3(3.7, 0.3, 4.5), stone.lightened(0.02))
	k.gable_roof(Vector3(0.0, 3.75, 0.4), 3.7, 4.1, 1.3, 0.3, false, roof, stone.darkened(0.04))
	k.box(Vector3(0.0, 1.75, -0.4), Vector3(2.3, 1.9, 2.3), stone.darkened(0.06))
	k.box(Vector3(0.0, 1.35, 0.76), Vector3(0.9, 1.1, 0.12), Color(0.14, 0.11, 0.08))
	k.box(Vector3(0.0, 1.7, 0.78), Vector3(0.5, 0.6, 0.08), accent.lerp(GOLD, 0.4), 0.3)
	k.sphere(Vector3(0.0, 5.2, 0.4), 0.34, GOLD, 3, 7, Vector3(1.0, 1.4, 1.0), 0.3, false, GOLD.lightened(0.2))


static func marble_or(c: Color, add: float) -> Color:
	return Color(minf(1.0, c.r + add), minf(1.0, c.g + add), minf(1.0, c.b + add))


static func _waterworks(k: MeshKit3D, stl: Dictionary, rng: RandomNumberGenerator, lv: float) -> void:
	var stone: Color = STONE_LIGHT.lerp(stl["trim"], 0.35)
	var water: Color = Color(0.26, 0.52, 0.62)
	var wall2: Color = stl["wall2"]
	var roof: Color = stl["roof"]
	var wall_c: Color = stl["wall"]
	# Paved apron and raised cistern.
	k.box(Vector3(0.0, 0.1, 0.0), Vector3(5.6, 0.2, 3.8), PAVE)
	k.box(Vector3(0.0, 0.7, 0.65), Vector3(3.3, 1.16, 2.15), stone)
	k.box(Vector3(0.0, 1.3, 0.65), Vector3(2.9, 0.06, 1.75), water)
	for sx: float in [-1.58, 1.58]:
		k.box(Vector3(sx, 0.86, 0.65), Vector3(0.22, 1.48, 2.26), stone.darkened(0.07))
	for sz: float in [-0.38, 1.68]:
		k.box(Vector3(0.0, 0.86, sz), Vector3(3.38, 1.48, 0.2), stone.darkened(0.03))
	# Arcade of three arches behind the basin.
	for i: int in range(4):
		var px: float = -1.8 + 1.2 * float(i)
		k.box(Vector3(px, 1.8, -1.05), Vector3(0.32, 3.2, 0.5), stone)
		k.box(Vector3(px, 3.46, -1.05), Vector3(0.46, 0.2, 0.64), stone.darkened(0.08))
	k.box(Vector3(0.0, 3.08, -1.05), Vector3(4.2, 0.42, 0.56), stone.lightened(0.04))
	for i: int in range(3):
		var cx: float = -1.2 + 1.2 * float(i)
		k.cylinder(Vector3(cx, 2.86, -1.05), 0.44, 0.44, 0.22, 10, stone.darkened(0.1))
	# Spouts pouring into the basin.
	for i: int in range(2 + (1 if lv > 1.5 else 0)):
		var sx2: float = -0.95 + 0.95 * float(i)
		k.tube(Vector3(sx2, 2.85, -0.72), 0.075, Vector3(sx2, 1.55, -0.2), 0.055, 6, Color(0.3, 0.56, 0.68), 0.08)
	# Roofed pump house on the right.
	k.box(Vector3(2.85, 1.05, -0.2), Vector3(1.5, 2.0, 1.7), wall2)
	k.box(Vector3(2.85, 0.3, -0.2), Vector3(1.66, 0.6, 1.86), STONE)
	k.gable_roof(Vector3(2.85, 2.05, -0.2), 1.5, 1.7, 0.75, 0.22, true, roof, wall_c)
	k.box(Vector3(2.85, 1.0, 0.66), Vector3(0.62, 1.15, 0.08), DOOR)
	if rng.randf() < 0.5:
		k.box(Vector3(3.5, 3.1, -0.6), Vector3(0.34, 0.9, 0.34), STONE_DARK)


static func _build_well(k: MeshKit3D, pos: Vector3, scale_f: float, rng: RandomNumberGenerator) -> void:
	k.set_xf(pos, rng.randf_range(0.0, TAU), scale_f)
	k.cylinder(Vector3.ZERO, 1.05, 0.98, 0.72, 10, STONE, 0.0, true, STONE_LIGHT.darkened(0.06))
	k.cylinder(Vector3(0.0, 0.66, 0.0), 0.72, 0.72, 0.09, 10, Color(0.14, 0.34, 0.42), 0.0, true, Color(0.28, 0.52, 0.58))
	for sx: float in [-0.85, 0.85]:
		k.box(Vector3(sx, 1.25, 0.0), Vector3(0.14, 1.8, 0.14), WOOD)
	k.box(Vector3(0.0, 2.2, 0.0), Vector3(2.0, 0.12, 0.12), WOOD)
	k.gable_roof(Vector3(0.0, 2.25, 0.0), 1.9, 0.9, 0.62, 0.18, true, Color(0.58, 0.34, 0.22), WOOD_LIGHT)
	k.cylinder(Vector3(-0.55, 1.62, 0.0), 0.2, 0.2, 0.34, 7, WOOD_LIGHT)
	k.box(Vector3(0.0, 1.68, 0.0), Vector3(1.5, 0.07, 0.07), WOOD_DARK)


static func _build_stall(k: MeshKit3D, stl: Dictionary, tone: float, rng: RandomNumberGenerator) -> void:
	var accent: Color = stl["accent"]
	var c1: Color = accent if tone < 0.5 else Color(0.72, 0.30, 0.24)
	var c2: Color = CREAM
	for sx: float in [-0.75, 0.75]:
		k.box(Vector3(sx, 1.05, -0.4), Vector3(0.1, 2.1, 0.1), WOOD)
		k.box(Vector3(sx, 0.85, 0.45), Vector3(0.1, 1.7, 0.1), WOOD)
	k.box(Vector3(0.0, 0.78, 0.4), Vector3(1.7, 0.12, 0.6), WOOD_LIGHT)
	k.box(Vector3(0.0, 0.45, 0.4), Vector3(1.58, 0.55, 0.5), WOOD)
	for i: int in range(4):
		var x0: float = -0.92 + 0.46 * float(i)
		var x1: float = x0 + 0.46
		var col: Color = c1 if i % 2 == 0 else c2
		k.quad(Vector3(x0, 1.85, 0.75), Vector3(x1, 1.85, 0.75), Vector3(x1, 2.2, -0.55), Vector3(x0, 2.2, -0.55), col)
		k.quad(Vector3(x1, 2.2, -0.55), Vector3(x0, 2.2, -0.55), Vector3(x0, 1.85, 0.75), Vector3(x1, 1.85, 0.75), col.darkened(0.14))
	for g: int in range(3):
		k.sphere(Vector3(-0.5 + 0.5 * float(g), 0.95, 0.4), 0.15, [Color(0.84, 0.48, 0.26), Color(0.66, 0.74, 0.30), Color(0.88, 0.76, 0.36)][(g + int(tone * 3.0)) % 3], 2, 5)
	k.box(Vector3(0.8, 0.25, -0.55), Vector3(0.5, 0.5, 0.5), WOOD_LIGHT)


# ------------------------------------------------------------- MONUMENTS --

static func _monument(k: MeshKit3D, wid: String, s: SettlementState, rng: RandomNumberGenerator) -> void:
	var wdef: Dictionary = GameData.great_works.get(wid, {})
	var cat: String = str(wdef.get("category", "Wonder")).to_lower()
	var name_l: String = str(wdef.get("name", wid)).to_lower()
	var kind: String = "obelisks"
	if name_l.contains("observ") or name_l.contains("star") or name_l.contains("sky"):
		kind = "tower"
	elif cat.contains("learn") or cat.contains("science") or name_l.contains("library") or name_l.contains("archive"):
		kind = "rotunda"
	elif cat.contains("culture") or cat.contains("faith") or name_l.contains("temple") or name_l.contains("cathedral") or name_l.contains("mosque"):
		kind = "dome"
	elif cat.contains("industry") or cat.contains("commerce") or name_l.contains("harbor") or name_l.contains("market") or name_l.contains("bridge") or name_l.contains("canal"):
		kind = "arch"
	elif name_l.contains("coloss") or name_l.contains("statue") or name_l.contains("guardian"):
		kind = "statue"
	elif absi(wid.hash()) % 3 == 0:
		kind = "arch"
	elif absi(wid.hash()) % 3 == 1:
		kind = "dome"
	# Shared stepped plinth with gold trim.
	k.box(Vector3(0.0, 0.16, 0.0), Vector3(3.6, 0.32, 3.6), STONE)
	k.box(Vector3(0.0, 0.5, 0.0), Vector3(2.8, 0.38, 2.8), STONE_LIGHT)
	k.box(Vector3(0.0, 0.74, 0.0), Vector3(2.3, 0.14, 2.3), GOLD, 0.22)
	var base_y: float = 0.82
	match kind:
		"tower":
			# Tall observatory tower with a glowing beacon and gilded armillary ring.
			k.cylinder(Vector3(0.0, base_y, 0.0), 1.15, 0.92, 6.4, 10, MARBLE)
			k.cylinder(Vector3(0.0, base_y + 3.1, 0.0), 1.02, 1.0, 0.22, 10, GOLD, 0.18)
			k.cylinder(Vector3(0.0, base_y + 6.4, 0.0), 1.25, 1.2, 0.3, 10, STONE_LIGHT)
			k.sphere(Vector3(0.0, base_y + 6.95, 0.0), 0.82, Color(0.35, 0.45, 0.62), 4, 10, Vector3(1.0, 0.9, 1.0), 0.0, false, Color(0.55, 0.70, 0.88))
			k.cylinder(Vector3(0.0, base_y + 7.7, 0.0), 0.36, 0.05, 1.3, 7, GOLD, 0.4)
			k.box(Vector3(0.0, base_y + 2.0, 0.98), Vector3(0.5, 0.9, 0.12), GLASS, 0.5)
		"rotunda":
			# Domed library: ring of columns and a gilded dome.
			k.cylinder(Vector3(0.0, base_y, 0.0), 1.5, 1.5, 2.6, 12, MARBLE.darkened(0.04))
			for i: int in range(8):
				var a: float = TAU * float(i) / 8.0
				k.cylinder(Vector3(cos(a) * 1.75, base_y, sin(a) * 1.75), 0.17, 0.14, 2.9, 8, CREAM)
			k.cylinder(Vector3(0.0, base_y + 2.9, 0.0), 2.0, 2.0, 0.34, 12, STONE_LIGHT)
			k.sphere(Vector3(0.0, base_y + 3.24, 0.0), 1.85, Color(0.80, 0.84, 0.88), 5, 12, Vector3(1.0, 0.78, 1.0), 0.0, false, GOLD.lerp(MARBLE, 0.45))
			k.cylinder(Vector3(0.0, base_y + 4.7, 0.0), 0.3, 0.05, 1.2, 7, GOLD, 0.4)
			k.sphere(Vector3(0.0, base_y + 5.95, 0.0), 0.22, GOLD, 2, 7, Vector3(1.0, 1.0, 1.0), 0.5)
		"dome":
			# Domed sanctuary with arched entrance and minarets.
			k.box(Vector3(0.0, base_y + 1.5, 0.0), Vector3(2.4, 3.0, 2.4), MARBLE.darkened(0.03))
			k.sphere(Vector3(0.0, base_y + 3.0, 0.0), 1.5, Color(0.82, 0.80, 0.74), 5, 12, Vector3(1.0, 0.95, 1.0), 0.0, false, GOLD.lerp(MARBLE, 0.35))
			k.cylinder(Vector3(0.0, base_y + 4.1, 0.0), 0.24, 0.04, 1.5, 7, GOLD, 0.35)
			k.box(Vector3(0.0, base_y + 0.85, 1.23), Vector3(0.9, 1.7, 0.1), Color(0.24, 0.18, 0.12))
			k.box(Vector3(0.0, base_y + 1.3, 1.26), Vector3(0.52, 0.9, 0.08), GLASS, 0.55)
			for sx: float in [-1.45, 1.45]:
				k.cylinder(Vector3(sx, base_y, 0.0), 0.28, 0.24, 4.4, 8, CREAM)
				k.cone(Vector3(sx, base_y + 4.4, 0.0), 0.32, 1.2, 8, GOLD.lerp(MARBLE, 0.4))
		"arch":
			# Triumphal gate: two marble piers and a spanning arch.
			for sx2: float in [-1.1, 1.1]:
				k.box(Vector3(sx2, base_y + 2.3, 0.0), Vector3(0.82, 4.6, 1.1), MARBLE)
				k.box(Vector3(sx2, base_y + 0.35, 0.0), Vector3(1.02, 0.5, 1.3), STONE_LIGHT)
				k.box(Vector3(sx2, base_y + 4.3, 0.56), Vector3(0.5, 0.56, 0.08), GOLD, 0.3)
			k.box(Vector3(0.0, base_y + 4.72, 0.0), Vector3(3.2, 0.92, 1.15), MARBLE.lightened(0.03))
			k.box(Vector3(0.0, base_y + 4.72, 0.58), Vector3(2.0, 0.44, 0.08), GOLD, 0.3)
			k.box(Vector3(0.0, base_y + 5.26, 0.0), Vector3(3.5, 0.2, 1.3), STONE_LIGHT)
			k.box(Vector3(0.0, base_y + 2.2, 0.0), Vector3(1.5, 0.4, 0.5), MARBLE.darkened(0.08))
		"statue":
			# Colossal figure on a plinth with a raised arm and gilded laurel.
			k.box(Vector3(0.0, base_y + 0.3, 0.0), Vector3(1.9, 0.6, 1.9), MARBLE.darkened(0.05))
			k.loft([[base_y + 0.6, 0.68, 0.62], [base_y + 2.6, 0.55, 0.48], [base_y + 3.8, 0.72, 0.52], [base_y + 4.5, 0.6, 0.44], [base_y + 4.7, 0.3, 0.3]], 8, MARBLE)
			k.sphere(Vector3(0.0, base_y + 5.15, 0.05), 0.48, MARBLE.lightened(0.04), 4, 8, Vector3(1.0, 1.1, 1.0), 0.0, true)
			k.tube(Vector3(0.62, base_y + 4.2, 0.0), 0.2, Vector3(1.15, base_y + 5.8, 0.15), 0.15, 7, MARBLE)
			k.tube(Vector3(-0.62, base_y + 4.1, 0.0), 0.2, Vector3(-0.92, base_y + 2.9, 0.35), 0.15, 7, MARBLE)
			k.sphere(Vector3(1.18, base_y + 5.95, 0.16), 0.3, GOLD, 3, 7, Vector3(1.0, 1.0, 1.0), 0.35)
			k.box(Vector3(0.0, base_y + 3.55, 0.52), Vector3(1.3, 0.22, 0.1), GOLD, 0.25)
		_:
			# Obelisk with gilded pyramidion.
			k.loft([[base_y, 0.78, 0.78], [base_y + 1.2, 0.62, 0.62], [base_y + 6.2, 0.32, 0.32]], 4, MARBLE)
			k.pyramid_roof(Vector3(0.0, base_y + 6.2, 0.0), 0.5, 0.85, 0.04, GOLD, 0.35)
			for f: int in range(4):
				var fa: float = TAU * float(f) / 4.0
				k.box(Vector3(cos(fa) * 0.6, base_y + 2.4, sin(fa) * 0.6), Vector3(0.16, 0.9, 0.16) if f % 2 == 0 else Vector3(0.16, 0.9, 0.16), GOLD, 0.15)


# ------------------------------------------------------------------ FIELDS --

static func _build_fields(k: MeshKit3D, feat: Dictionary, terrain: TerrainKit3D, origin: Vector3, sr: float, farm: Dictionary, stl: Dictionary, rng: RandomNumberGenerator, quality: String, occupied: Array) -> void:
	if farm.is_empty():
		return
	var fields: Array = feat.get("fields", [])
	var farm_list: Array = []
	for cls_v: Variant in farm:
		for _n: int in range(int(farm[cls_v])):
			farm_list.append(str(cls_v))
	if farm_list.is_empty():
		return
	var count: int = mini(fields.size(), maxi(1, farm_list.size() * 2 + 1))
	if quality == "low":
		count = maxi(1, count - 2)
	for i: int in range(count):
		var f: Dictionary = fields[i % fields.size()]
		var fcls: String = str(farm_list[i % farm_list.size()])
		var a: float = float(f["a"]) + rng.randf_range(-0.12, 0.12)
		var fd: float = sr * clampf(float(f["d"]) + 0.16, 0.9, 1.48)
		var length: float = clampf(float(f["h"]) * sr * 0.5, 4.5, 13.0)
		var width: float = clampf(float(f["w"]) * sr * 1.25, 3.2, 8.0)
		var c: Vector2 = Vector2(cos(a), sin(a)) * fd
		var clash: bool = false
		for oc: Array in occupied:
			if c.distance_to(oc[0]) < float(oc[1]) + minf(width, length) * 0.36:
				clash = true
				break
		if clash:
			continue
		occupied.append([c, minf(width, length) * 0.42])
		var yaw: float = atan2(cos(a), sin(a))
		k.set_xf(origin + Vector3(c.x, 0.045, c.y), yaw)
		# Soil bed with a slightly raised rim of darker earth.
		k.ground_quad(Vector3.ZERO, width + 0.5, length + 0.5, SOIL.darkened(0.16), 0.0)
		k.ground_quad(Vector3(0.0, 0.015, 0.0), width, length, SOIL, 0.0)
		var rows: int = clampi(int(width / 0.75), 3, 8)
		match fcls:
			"cropland":
				var crop_col: Color = Color(0.80, 0.67, 0.30)
				for r: int in range(rows):
					var rx: float = -width * 0.5 + (float(r) + 0.5) * width / float(rows)
					k.box(Vector3(rx, 0.09, 0.0), Vector3(width / float(rows) * 0.55, 0.2, length * 0.86), crop_col.darkened(0.08), 0.0, crop_col.lightened(0.1))
				# Scarecrow.
				k.box(Vector3(width * 0.24, 0.72, length * 0.2), Vector3(0.08, 1.4, 0.08), WOOD)
				k.box(Vector3(width * 0.24, 1.05, length * 0.2), Vector3(0.9, 0.08, 0.08), WOOD)
				k.box(Vector3(width * 0.24, 1.2, length * 0.2), Vector3(0.4, 0.42, 0.2), stl["accent"].darkened(0.1))
				k.sphere(Vector3(width * 0.24, 1.58, length * 0.2), 0.16, Color(0.82, 0.72, 0.48), 2, 6)
				k.cone(Vector3(width * 0.24, 1.68, length * 0.2), 0.3, 0.26, 6, Color(0.62, 0.48, 0.26))
			"garden":
				var veg_col: Color = Color(0.30, 0.52, 0.23)
				for r: int in range(rows):
					var rx: float = -width * 0.5 + (float(r) + 0.5) * width / float(rows)
					k.box(Vector3(rx, 0.085, 0.0), Vector3(width / float(rows) * 0.6, 0.17, length * 0.86), veg_col.darkened(0.06), 0.0, veg_col.lightened(0.14))
				for g: int in range(4):
					k.sphere(Vector3(-width * 0.3 + 0.5 * float(g), 0.2, length * 0.42), 0.19, Color(0.70, 0.42, 0.22), 2, 5)
			"orchard":
				k.ground_quad(Vector3(0.0, 0.02, 0.0), width, length, Color(0.36, 0.46, 0.22), 0.0)
				var nx: int = 3 if width > 5.0 else 2
				var nz: int = clampi(int(length / 3.0), 2, 3)
				for ix: int in range(nx):
					for iz: int in range(nz):
						var tx: float = (float(ix) - float(nx - 1) * 0.5) * (width / float(nx))
						var tz: float = (float(iz) - float(nz - 1) * 0.5) * (length / float(nz + 0.3))
						var tc: Vector3 = Vector3(tx, 0.03, tz)
						k.tube(tc, 0.13, tc + Vector3(0.0, 1.15, 0.0), 0.09, 5, WOOD)
						k.sphere(tc + Vector3(0.0, 1.55, 0.0), 0.78, Color(0.28, 0.47, 0.22), 3, 6, Vector3(1.0, 0.85, 1.0), 0.0, false, Color(0.40, 0.60, 0.28))
						k.sphere(tc + Vector3(0.34, 1.42, 0.22), 0.07, Color(0.86, 0.36, 0.22), 2, 4)
						k.sphere(tc + Vector3(-0.28, 1.72, -0.2), 0.07, Color(0.86, 0.36, 0.22), 2, 4)
			"pasture":
				k.ground_quad(Vector3(0.0, 0.02, 0.0), width, length, Color(0.42, 0.56, 0.27), 0.0)
				for s: int in range(6):
					var px: float = (-width * 0.5 if s % 2 == 0 else width * 0.5) if s < 4 else (length * 0.5 if s == 4 else -length * 0.5)
					var pz: float = clampf(float((s % 4) - 1) * length * 0.24, -length * 0.45, length * 0.45)
					var pp: Vector3 = Vector3(clampf(px, -width * 0.5, width * 0.5), 0.0, pz)
					if s == 4:
						pp = Vector3(-width * 0.2, 0.0, length * 0.5)
					elif s == 5:
						pp = Vector3(width * 0.2, 0.0, -length * 0.5)
					k.box(pp + Vector3(0.0, 0.45, 0.0), Vector3(0.14, 0.9, 0.14), WOOD_LIGHT)
				for sh: int in range(3):
					var sp: Vector3 = Vector3(-width * 0.2 + 0.5 * float(sh), 0.5, -length * 0.2 + 0.42 * float(sh))
					k.sphere(sp, 0.36, Color(0.90, 0.88, 0.82), 3, 6, Vector3(0.85, 0.8, 1.25))
					k.sphere(sp + Vector3(0.0, 0.08, 0.46), 0.16, Color(0.22, 0.20, 0.19), 2, 5)
		k.clear_xf()
		# Footprint for farms points back at the field centre.
		k.set_xf(origin, 0.0)
