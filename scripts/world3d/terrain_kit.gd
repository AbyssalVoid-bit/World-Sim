class_name TerrainKit3D
extends RefCounted
## Smooth 3D terrain for the world view. Builds a heightfield from the real
## region data: elevation, biome, forest, lakes and coast, blends neighbouring
## regions with a Gaussian kernel, flattens town sites, carves river channels
## along the simulation's river flow and paints a per-vertex biome colour that
## can be blended with any WorldMap layer colour.
##
## The build is staged so the game can spread it over several frames:
##   begin_build(world, quality) -> step_heights(budget) -> step_flatten(budget)
##   -> step_rivers(budget) -> step_vertices(budget) -> finish_mesh()
## build(world, quality) runs every stage at once for tests and tools.

const HEX_R: float = 16.0
const SQ3: float = 1.7320508
const SIGMA: float = 17.0
const SIGMA2: float = SIGMA * SIGMA
const W_CUT2: float = 1600.0
const LUT_SCALE: float = 128.0 / SIGMA2
# River channel cross-section (map px = metres): flat bed half-width, bank
# half-width, bed depth below the pre-carve ground, water surface drop below
# the pre-carve ground, and the half-width of the water ribbon mesh.
const RIVER_SEGMENTS: int = 12
const RIVER_CORE: float = 3.8
const RIVER_BANK: float = 9.5
const RIVER_DEPTH: float = 2.2
const RIVER_WATER_DROP: float = 0.5
const RIVER_RIBBON_HALF: float = 3.4

const BIOME_RGB: Dictionary = {
	"grassland": Color("86a84f"),
	"savanna": Color("b5a455"),
	"temperate_forest": Color("4d7b41"),
	"tropical_rainforest": Color("2e7a47"),
	"taiga": Color("48694d"),
	"tundra": Color("8e978a"),
	"desert": Color("d6b979"),
	"mediterranean": Color("9ba45c"),
	"wetland": Color("587c56"),
	"mountains": Color("87857d"),
	"lake": Color("2e7584"),
	"ocean": Color("123845"),
}

var world: WorldState = null
var map_w: float = 1.0
var map_h: float = 1.0
var origin: Vector3 = Vector3.ZERO
var step: float = 4.0
var cols: int = 0
var rows: int = 0
var heights: PackedFloat32Array = PackedFloat32Array()
## Pre-flatten heights. Town-site flattening always reads this array so a
## patch refresh gives the same result as a full rebuild.
var raw_heights: PackedFloat32Array = PackedFloat32Array()
## Flat pre-river heights: raw ground after town-site flattening. Both full
## builds and patch refreshes carve rivers from this array, so a patched
## terrain matches a fresh build exactly.
var flat_heights: PackedFloat32Array = PackedFloat32Array()
## River carve strength per grid cell (0 = dry land, 1 = channel bed).
var river_mask: PackedFloat32Array = PackedFloat32Array()
## River curves built from the simulation's river data: one curve per river
## district, from its centre to its flow_to neighbour (or a coastal pool).
var river_paths: Array = []
var river_mesh: ArrayMesh = null
var _river_tris: int = 0
var _town_zones: Array = []
## Final heights from before the active patch, kept so picking, the camera
## and the crowd stay on the visible mesh until the patched surface uploads.
var _pre_patch_heights: PackedFloat32Array = PackedFloat32Array()
var verts: PackedVector3Array = PackedVector3Array()
var norms: PackedVector3Array = PackedVector3Array()
var uvs: PackedVector2Array = PackedVector2Array()
var indices: PackedInt32Array = PackedInt32Array()
var biome_cols: PackedColorArray = PackedColorArray()
var region_ids: PackedInt32Array = PackedInt32Array()
var region_w: PackedFloat32Array = PackedFloat32Array()
var mesh: ArrayMesh = null
var current_layer: String = "terrain"
var snow_regions: PackedFloat32Array = PackedFloat32Array()

# Staged-build state.
var _b_step_x: float = SQ3 * HEX_R
var _b_grid_rid: PackedInt32Array = PackedInt32Array()
var _b_rx: PackedFloat32Array = PackedFloat32Array()
var _b_ry: PackedFloat32Array = PackedFloat32Array()
var _b_rh: PackedFloat32Array = PackedFloat32Array()
var _b_rland: PackedFloat32Array = PackedFloat32Array()
var _b_rcold: PackedFloat32Array = PackedFloat32Array()
var _b_rr: PackedFloat32Array = PackedFloat32Array()
var _b_rg: PackedFloat32Array = PackedFloat32Array()
var _b_rb: PackedFloat32Array = PackedFloat32Array()
var _b_xo_even: PackedInt32Array = PackedInt32Array()
var _b_xo_odd: PackedInt32Array = PackedInt32Array()
var _b_yc: PackedInt32Array = PackedInt32Array()
var _b_col_acc: PackedColorArray = PackedColorArray()
var _b_land: PackedFloat32Array = PackedFloat32Array()
var _b_row: int = 0
var _b_vrow: int = 0
var _b_flatten_i: int = 0
var _b_rrow: int = 0
var _b_rivers_begun: bool = false

# Staged patch refresh (God Mode terrain edits while a world is loaded).
var _p_active: bool = false
var _p_stage: int = 0
var _p_hgx0: int = 0
var _p_hgx1: int = 0
var _p_hgy0: int = 0
var _p_hgy1: int = 0
var _p_gx0: int = 0
var _p_gx1: int = 0
var _p_gy0: int = 0
var _p_gy1: int = 0
var _p_gy: int = 0
var _p_vy: int = 0
var _p_flat_i: int = 0
var _p_flat: Array[int] = []
var _p_settle_ids: Array[int] = []
var _p_cgx0: int = 0
var _p_cgx1: int = 0
var _p_cgy0: int = 0
var _p_cgy1: int = 0
var _p_cy: int = 0

# Static fast-noise tables (deterministic, built once).
static var _perm: PackedInt32Array = PackedInt32Array()
static var _vals: PackedFloat32Array = PackedFloat32Array()
static var _exp_lut: PackedFloat32Array = PackedFloat32Array()


static func base_center(r: RegionState) -> Vector2:
	return Vector2((float(r.x) + 0.5 * float(r.y & 1)) * SQ3 * HEX_R + SQ3 * HEX_R * 0.5, float(r.y) * 1.5 * HEX_R + HEX_R * 1.15)


static func map_size_for(w: WorldState) -> Vector2:
	return Vector2((float(w.width) + 0.5) * SQ3 * HEX_R, (float(w.height) * 1.5 + 0.7) * HEX_R)


static func hash01(ix: int, iy: int, seed_v: int = 11) -> float:
	var h: int = ix * 374761393 + iy * 668265263 + seed_v * 1442695040
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / 16777215.0


static func vnoise(x: float, y: float, seed_v: int = 11) -> float:
	var ix: int = int(floor(x))
	var iy: int = int(floor(y))
	var fx: float = x - float(ix)
	var fy: float = y - float(iy)
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uy: float = fy * fy * (3.0 - 2.0 * fy)
	var a: float = hash01(ix, iy, seed_v)
	var b: float = hash01(ix + 1, iy, seed_v)
	var c: float = hash01(ix, iy + 1, seed_v)
	var d: float = hash01(ix + 1, iy + 1, seed_v)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)


static func fbm(x: float, y: float, octaves: int = 3, seed_v: int = 11) -> float:
	var total: float = 0.0
	var amp: float = 0.5
	var norm: float = 0.0
	var fx: float = x
	var fy: float = y
	for i: int in range(octaves):
		total += vnoise(fx, fy, seed_v + i * 7) * amp
		norm += amp
		amp *= 0.5
		fx = fx * 2.03 + 17.1
		fy = fy * 2.03 - 9.7
	return total / maxf(norm, 0.0001)


static func _ensure_tables() -> void:
	if _perm.size() == 512:
		return
	var p: PackedInt32Array = PackedInt32Array()
	p.resize(256)
	for i: int in range(256):
		p[i] = i
	var st: int = 123456789
	for i: int in range(255, 0, -1):
		st = (st * 1103515245 + 12345) & 0x7fffffff
		var j: int = st % (i + 1)
		var tmp: int = p[i]
		p[i] = p[j]
		p[j] = tmp
	_perm.resize(512)
	for i: int in range(512):
		_perm[i] = p[i & 255]
	_vals.resize(256)
	st = 987654321
	for i: int in range(256):
		st = (st * 1103515245 + 12345) & 0x7fffffff
		_vals[i] = float(st % 100000) / 100000.0
	_exp_lut.resize(1024)
	for i: int in range(1024):
		_exp_lut[i] = exp(-float(i) / 128.0)


static func _fast_vnoise(x: float, y: float) -> float:
	var fxf: float = floor(x)
	var fyf: float = floor(y)
	var ix: int = int(fxf) & 255
	var iy: int = int(fyf) & 255
	var fx: float = x - fxf
	var fy: float = y - fyf
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uy: float = fy * fy * (3.0 - 2.0 * fy)
	var p0: int = _perm[ix]
	var p1: int = _perm[ix + 1]
	var a: float = _vals[_perm[p0 + iy]]
	var b: float = _vals[_perm[p1 + iy]]
	var c: float = _vals[_perm[p0 + iy + 1]]
	var d: float = _vals[_perm[p1 + iy + 1]]
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)


static func _fast_fbm(x: float, y: float, octaves: int) -> float:
	var total: float = 0.0
	var amp: float = 0.5
	var norm: float = 0.0
	var fx: float = x
	var fy: float = y
	for i: int in range(octaves):
		total += _fast_vnoise(fx, fy) * amp
		norm += amp
		amp *= 0.5
		fx = fx * 2.03 + 17.1
		fy = fy * 2.03 - 9.7
	return total / norm


## Small tileable RGB noise texture used by the terrain, water and foliage shaders.
static func make_noise_texture(size_px: int = 128) -> ImageTexture:
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGB8)
	var p: float = float(size_px)
	for y: int in range(size_px):
		var v: float = float(y) / p
		for x: int in range(size_px):
			var u: float = float(x) / p
			# Tileable smooth noise: blend four shifted lattice lookups.
			var r: float = _tile_noise(u * 4.0, v * 4.0, 4.0, 101)
			var g: float = _tile_noise(u * 8.0, v * 8.0, 8.0, 211)
			var b: float = _tile_noise(u * 16.0, v * 16.0, 16.0, 307)
			img.set_pixel(x, y, Color(r, g, b))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _tile_noise(u: float, v: float, period: float, seed_v: int) -> float:
	var x0: int = int(floor(u))
	var y0: int = int(floor(v))
	var fx: float = u - float(x0)
	var fy: float = v - float(y0)
	var sx: float = fx * fx * (3.0 - 2.0 * fx)
	var sy: float = fy * fy * (3.0 - 2.0 * fy)
	var p: int = int(period)
	var xa: int = ((x0 % p) + p) % p
	var xb: int = (xa + 1) % p
	var ya: int = ((y0 % p) + p) % p
	var yb: int = (ya + 1) % p
	var a: float = hash01(xa, ya, seed_v)
	var b: float = hash01(xb, ya, seed_v)
	var c: float = hash01(xa, yb, seed_v)
	var d: float = hash01(xb, yb, seed_v)
	return lerpf(lerpf(a, b, sx), lerpf(c, d, sx), sy)


# ------------------------------------------------------------ STAGED BUILD --

func begin_build(p_world: WorldState, quality: String = "high") -> void:
	world = p_world
	_ensure_tables()
	var ms: Vector2 = map_size_for(world)
	map_w = ms.x
	map_h = ms.y
	origin = Vector3(-map_w * 0.5, 0.0, -map_h * 0.5)
	step = 4.0
	if quality == "low":
		step = 6.5
	elif quality == "medium":
		step = 5.0
	_b_step_x = SQ3 * HEX_R
	cols = int(ceil(map_w / step)) + 1
	rows = int(ceil(map_h / step)) + 1
	var n_vert: int = cols * rows
	heights.resize(n_vert)
	heights.fill(0.0)
	raw_heights.resize(n_vert)
	raw_heights.fill(0.0)
	flat_heights.resize(n_vert)
	flat_heights.fill(0.0)
	river_mask.resize(n_vert)
	river_mask.fill(0.0)
	river_paths.clear()
	river_mesh = null
	_river_tris = 0
	_town_zones.clear()
	_pre_patch_heights.clear()
	verts.resize(n_vert)
	norms.resize(n_vert)
	uvs.resize(n_vert)
	biome_cols.resize(n_vert)
	region_ids.resize(n_vert * 4)
	region_w.resize(n_vert * 4)
	_b_col_acc.resize(n_vert)
	_b_land.resize(n_vert)
	region_ids.fill(-1)
	region_w.fill(0.0)
	# Per-region tables indexed by region id (no object lookups in the hot loop).
	var n_reg: int = world.regions.size()
	_b_rx.resize(n_reg)
	_b_ry.resize(n_reg)
	_b_rh.resize(n_reg)
	_b_rland.resize(n_reg)
	_b_rcold.resize(n_reg)
	_b_rr.resize(n_reg)
	_b_rg.resize(n_reg)
	_b_rb.resize(n_reg)
	_b_grid_rid.resize(world.width * world.height)
	_b_grid_rid.fill(-1)
	for r: RegionState in world.regions:
		_set_region_tables(r)
		if r.x >= 0 and r.x < world.width and r.y >= 0 and r.y < world.height:
			_b_grid_rid[r.y * world.width + r.x] = r.id
	# Column -> base hex column for even and odd region rows.
	_b_xo_even.resize(cols)
	_b_xo_odd.resize(cols)
	for gx: int in range(cols):
		var mx: float = minf(float(gx) * step, map_w)
		var base_x: float = (mx - _b_step_x * 0.5) / _b_step_x
		_b_xo_even[gx] = int(floor(base_x))
		_b_xo_odd[gx] = int(floor(base_x - 0.5))
	_b_yc.resize(rows)
	for gy: int in range(rows):
		var my: float = minf(float(gy) * step, map_h)
		_b_yc[gy] = int(round((my - HEX_R * 1.15) / (1.5 * HEX_R)))
	_b_row = 0
	_b_vrow = 0
	_b_flatten_i = 0
	_b_rrow = 0
	_b_rivers_begun = false
	_p_active = false
	_p_stage = 0
	_p_flat.clear()
	_p_settle_ids.clear()
	current_layer = "terrain"
	mesh = null


## Fills the per-district tables for one district: blended height, land flag,
## climate factor and biome colour. Called for every district by begin_build
## and again for an edited district by begin_patch.
func _set_region_tables(r: RegionState) -> void:
	var rid: int = r.id
	if rid < 0 or rid >= _b_rx.size():
		return
	var col: Color = BIOME_RGB.get(r.biome, Color("86a84f"))
	if not r.land:
		col = BIOME_RGB.get("lake" if r.lake else "ocean", Color("123845"))
	var e: float = r.elevation
	var h: float = 1.05 + pow(clampf((e - 0.22) / 0.72, 0.0, 1.0), 1.5) * 20.0
	if r.land and r.biome == "mountains":
		h += 5.0 + 5.0 * hash01(r.x, r.y, 71)
	elif r.land and r.biome == "tundra":
		h += 1.6
	if not r.land:
		h = -5.2 if not r.lake else -2.3
	# Climate tint: colder land shifts toward pale olive, hot dry toward sand.
	if r.land:
		var temp: float = r.temperature
		if temp < 2.0:
			col = col.lerp(Color("9aa6a2"), clampf((2.0 - temp) / 14.0, 0.0, 0.55))
		elif temp > 26.0 and r.rainfall < 500.0:
			col = col.lerp(Color("d2b273"), 0.35)
		if r.forest > 0.55 and r.biome in ["grassland", "temperate_forest", "tropical_rainforest", "taiga", "wetland"]:
			col = col.darkened(0.08 + 0.10 * r.forest)
	else:
		col = col.lerp(Color("0d3444"), 0.35 if not r.lake else 0.1)
	var c: Vector2 = base_center(r)
	_b_rx[rid] = c.x
	_b_ry[rid] = c.y
	_b_rh[rid] = h
	_b_rland[rid] = 1.0 if r.land else 0.0
	_b_rcold[rid] = clampf((r.temperature + 5.0) / 15.0, 0.0, 1.0)
	_b_rr[rid] = col.r
	_b_rg[rid] = col.g
	_b_rb[rid] = col.b


func _height_row(gy: int) -> void:
	_height_row_range(gy, 0, cols - 1)


func _height_row_range(gy: int, gx0: int, gx1: int) -> void:
	var ww: int = world.width
	var wh: int = world.height
	var yc: int = _b_yc[gy]
	var my: float = minf(float(gy) * step, map_h)
	var row_off: int = gy * cols
	var lut_cut: int = int(W_CUT2 * LUT_SCALE) + 1
	var lx: PackedFloat32Array = _exp_lut
	var pr: PackedInt32Array = _perm
	var va: PackedFloat32Array = _vals
	for gx: int in range(gx0, gx1 + 1):
		var mx: float = minf(float(gx) * step, map_w)
		var sum_w: float = 0.0
		var sum_h: float = 0.0
		var sum_land: float = 0.0
		var sum_cold: float = 0.0
		var sum_r: float = 0.0
		var sum_g: float = 0.0
		var sum_b: float = 0.0
		var bw0: float = 0.0
		var bw1: float = 0.0
		var bw2: float = 0.0
		var bw3: float = 0.0
		var bi0: int = -1
		var bi1: int = -1
		var bi2: int = -1
		var bi3: int = -1
		for k: int in range(3):
			var yy: int = yc + k - 1
			if yy < 0 or yy >= wh:
				continue
			var xx0: int = _b_xo_odd[gx] if (yy & 1) == 1 else _b_xo_even[gx]
			var grid_row: int = yy * ww
			for dxi: int in range(3):
				var xx: int = xx0 + dxi - 1
				if xx < 0 or xx >= ww:
					continue
				var rid: int = _b_grid_rid[grid_row + xx]
				if rid < 0:
					continue
				var dxp: float = _b_rx[rid] - mx
				var dyp: float = _b_ry[rid] - my
				var d2: float = dxp * dxp + dyp * dyp
				if d2 > W_CUT2:
					continue
				var li: int = int(d2 * LUT_SCALE)
				if li >= lut_cut:
					continue
				var w: float = lx[li]
				if w < 0.004:
					continue
				sum_w += w
				sum_h += w * _b_rh[rid]
				sum_land += w * _b_rland[rid]
				sum_cold += w * _b_rcold[rid]
				sum_r += w * _b_rr[rid]
				sum_g += w * _b_rg[rid]
				sum_b += w * _b_rb[rid]
				if w > bw0:
					bw3 = bw2
					bi3 = bi2
					bw2 = bw1
					bi2 = bi1
					bw1 = bw0
					bi1 = bi0
					bw0 = w
					bi0 = rid
				elif w > bw1:
					bw3 = bw2
					bi3 = bi2
					bw2 = bw1
					bi2 = bi1
					bw1 = w
					bi1 = rid
				elif w > bw2:
					bw3 = bw2
					bi3 = bi2
					bw2 = w
					bi2 = rid
				elif w > bw3:
					bw3 = w
					bi3 = rid
		var idx: int = row_off + gx
		if sum_w <= 0.0:
			heights[idx] = 0.0
			raw_heights[idx] = 0.0
			flat_heights[idx] = 0.0
			_b_land[idx] = 0.0
			_b_col_acc[idx] = Color(0.1235, 0.2196, 0.2667, 1.0)
			var b4z: int = idx * 4
			region_ids[b4z] = -1
			region_ids[b4z + 1] = -1
			region_ids[b4z + 2] = -1
			region_ids[b4z + 3] = -1
			region_w[b4z] = 0.0
			region_w[b4z + 1] = 0.0
			region_w[b4z + 2] = 0.0
			region_w[b4z + 3] = 0.0
			continue
		var inv_w: float = 1.0 / sum_w
		var land_frac: float = sum_land * inv_w
		var h: float = sum_h * inv_w
		_b_land[idx] = land_frac
		_b_col_acc[idx] = Color(sum_r * inv_w, sum_g * inv_w, sum_b * inv_w, 1.0)
		var nw: float = bw0 + bw1 + bw2 + bw3
		if nw < 0.0001:
			nw = 0.0001
		var inv_n: float = 1.0 / nw
		var b4: int = idx * 4
		region_ids[b4] = bi0
		region_ids[b4 + 1] = bi1
		region_ids[b4 + 2] = bi2
		region_ids[b4 + 3] = bi3
		region_w[b4] = bw0 * inv_n
		region_w[b4 + 1] = bw1 * inv_n
		region_w[b4 + 2] = bw2 * inv_n
		region_w[b4 + 3] = bw3 * inv_n
		var hb: float = h
		var lf: float = land_frac
		# Organic shoreline: near the coast, warp the land/water weight with
		# noise so the waterline meanders instead of following grid cells.
		var coast_band: float = clampf(1.0 - absf(land_frac - 0.35) * 2.3, 0.0, 1.0)
		if coast_band > 0.0:
			var fnx: float = mx * 0.045 + 3.0
			var fny: float = my * 0.045 - 7.0
			var cnz: float = 0.0
			var canz: float = 0.5
			for _oc: int in range(2):
				var cfx: float = floor(fnx)
				var cfy: float = floor(fny)
				var cix: int = int(cfx) & 255
				var ciy: int = int(cfy) & 255
				var cfrx: float = fnx - cfx
				var cfry: float = fny - cfy
				var cux: float = cfrx * cfrx * (3.0 - 2.0 * cfrx)
				var cuy: float = cfry * cfry * (3.0 - 2.0 * cfry)
				var cp0: int = pr[cix]
				var cp1: int = pr[cix + 1]
				cnz += lerpf(lerpf(va[pr[cp0 + ciy]], va[pr[cp1 + ciy]], cux), lerpf(va[pr[cp0 + ciy + 1]], va[pr[cp1 + ciy + 1]], cux), cuy) * canz
				canz *= 0.5
				fnx = fnx * 2.03 + 17.1
				fny = fny * 2.03 - 9.7
			cnz = cnz / 0.75 - 0.5
			lf = clampf(land_frac + cnz * 0.72 * coast_band, 0.0, 1.0)
		if lf > 0.35:
			# Hills and ridges from noise, stronger high up.
			var relief: float = clampf((hb - 4.0) / 18.0, 0.0, 1.0)
			var amp: float = 1.1 + 6.5 * relief
			var n: float = 0.0
			var n2: float = 0.0
			# Inline fast fbm for two octave groups.
			var fxn: float = mx * 0.026
			var fyn: float = my * 0.026
			var tn: float = 0.0
			var an: float = 0.5
			for _o: int in range(3):
				var fxf: float = floor(fxn)
				var fyf: float = floor(fyn)
				var ixn: int = int(fxf) & 255
				var iyn: int = int(fyf) & 255
				var fxr: float = fxn - fxf
				var fyr: float = fyn - fyf
				var uxn: float = fxr * fxr * (3.0 - 2.0 * fxr)
				var uyn: float = fyr * fyr * (3.0 - 2.0 * fyr)
				var p0n: int = pr[ixn]
				var p1n: int = pr[ixn + 1]
				tn += lerpf(lerpf(va[pr[p0n + iyn]], va[pr[p1n + iyn]], uxn), lerpf(va[pr[p0n + iyn + 1]], va[pr[p1n + iyn + 1]], uxn), uyn) * an
				an *= 0.5
				fxn = fxn * 2.03 + 17.1
				fyn = fyn * 2.03 - 9.7
			n = tn / 0.875 - 0.5
			var fxn2: float = mx * 0.085 + 5.0
			var fyn2: float = my * 0.085 - 3.0
			var tn2: float = 0.0
			var an2: float = 0.5
			for _o2: int in range(2):
				var fxf2: float = floor(fxn2)
				var fyf2: float = floor(fyn2)
				var ixn2: int = int(fxf2) & 255
				var iyn2: int = int(fyf2) & 255
				var fxr2: float = fxn2 - fxf2
				var fyr2: float = fyn2 - fyf2
				var uxn2: float = fxr2 * fxr2 * (3.0 - 2.0 * fxr2)
				var uyn2: float = fyr2 * fyr2 * (3.0 - 2.0 * fyr2)
				var p0n2: int = pr[ixn2]
				var p1n2: int = pr[ixn2 + 1]
				tn2 += lerpf(lerpf(va[pr[p0n2 + iyn2]], va[pr[p1n2 + iyn2]], uxn2), lerpf(va[pr[p0n2 + iyn2 + 1]], va[pr[p1n2 + iyn2 + 1]], uxn2), uyn2) * an2
				an2 *= 0.5
				fxn2 = fxn2 * 2.03 + 17.1
				fyn2 = fyn2 * 2.03 - 9.7
			n2 = tn2 / 0.75 - 0.5
			h = hb + lf * (n * amp * 2.0 + n2 * (0.5 + relief * 1.4))
			# Soft floor: beaches rise smoothly from the waterline instead of
			# forming a flat clamped shelf.
			var min_h: float = 0.18 + 1.05 * clampf((lf - 0.35) / 0.42, 0.0, 1.0)
			if h < min_h + 0.35:
				var dh: float = h - min_h
				h = min_h + 0.5 * (dh + sqrt(dh * dh + 0.25))
		else:
			# Shallow shelf between the sea floor and the shore.
			var shelf_t: float = clampf(lf / 0.35, 0.0, 1.0)
			var st2: float = shelf_t * shelf_t * (3.0 - 2.0 * shelf_t)
			h = lerpf(hb, -0.2, st2)
		heights[idx] = h
		raw_heights[idx] = h
		flat_heights[idx] = h


func step_heights(budget_usec: int) -> bool:
	var t0: int = Time.get_ticks_usec()
	while _b_row < rows:
		_height_row(_b_row)
		_b_row += 1
		if Time.get_ticks_usec() - t0 >= budget_usec:
			break
	return _b_row >= rows


## Distance from a town centre where flattening fades to zero. Shared by the
## full build and patch refresh so both give the same ground.
func flatten_reach(s: SettlementState) -> float:
	return settle_radius_px(s) * 2.1 + step * 2.0


func _flatten_one(s: SettlementState) -> void:
	var r_s: RegionState = world.region(s.region_id)
	if r_s == null:
		return
	var c: Vector2 = base_center(r_s)
	var sr: float = settle_radius_px(s)
	var hc: float = maxf(0.85, height_at(c.x, c.y, true))
	var reach: float = flatten_reach(s)
	var gx0: int = maxi(0, int(floor((c.x - reach) / step)))
	var gx1: int = mini(cols - 1, int(ceil((c.x + reach) / step)))
	var gy0: int = maxi(0, int(floor((c.y - reach) / step)))
	var gy1: int = mini(rows - 1, int(ceil((c.y + reach) / step)))
	for gy: int in range(gy0, gy1 + 1):
		var dy: float = float(gy) * step - c.y
		var row_off: int = gy * cols
		for gx: int in range(gx0, gx1 + 1):
			var dx: float = float(gx) * step - c.x
			var d: float = sqrt(dx * dx + dy * dy)
			if d >= reach:
				continue
			var t: float = clampf((d - sr * 1.0) / maxf(1.0, sr * 1.1), 0.0, 1.0)
			var k: float = 1.0 - t * t * (3.0 - 2.0 * t)
			var ix: int = row_off + gx
			flat_heights[ix] = lerpf(raw_heights[ix], hc, k)


func step_flatten(budget_usec: int) -> bool:
	var t0: int = Time.get_ticks_usec()
	var n: int = world.settlements.size()
	while _b_flatten_i < n:
		_flatten_one(world.settlements[_b_flatten_i])
		_b_flatten_i += 1
		if Time.get_ticks_usec() - t0 >= budget_usec:
			break
	return _b_flatten_i >= n


# --------------------------------------------------------------- RIVERS --

## Town centres stay dry: rivers fade out inside the built-up footprint and
## its fringe, then carve normally again outside it.
func _build_town_zones() -> void:
	_town_zones.clear()
	if world == null:
		return
	for s: SettlementState in world.settlements:
		var r_s: RegionState = world.region(s.region_id)
		if r_s == null:
			continue
		var c: Vector2 = base_center(r_s)
		var sr: float = settle_radius_px(s)
		_town_zones.append(Vector4(c.x, c.y, sr * 1.12, sr * 1.45))


## Builds one river curve per river district from the simulation data: a
## quadratic curve from the district centre to its flow_to neighbour, with
## the same sideways bend as the 2D map river. A district without a flow
## target falls back to its first non-lake sea neighbour; if none exists it
## gets a small pool at its centre.
func _build_river_paths() -> void:
	river_paths.clear()
	if world == null or flat_heights.size() != cols * rows:
		return
	for r: RegionState in world.regions:
		if not r.river:
			continue
		var c: Vector2 = base_center(r)
		var target: Vector2 = c
		if r.flow_to >= 0:
			var n: RegionState = world.region(r.flow_to)
			if n != null:
				target = base_center(n)
		else:
			for nid: int in r.neighbors:
				var n2: RegionState = world.region(nid)
				if n2 != null and not n2.land and not n2.lake:
					target = base_center(n2)
					break
		var pts: PackedVector2Array = PackedVector2Array()
		var pool: bool = target.distance_squared_to(c) < 0.01
		if pool:
			pts.append(c)
		else:
			var delta: Vector2 = target - c
			var side: Vector2 = delta.orthogonal().normalized()
			var bend: float = sin(float(r.x) * 1.3 + float(r.y) * 0.7) * HEX_R * 0.34
			var mid: Vector2 = c + delta * 0.5 + side * bend
			for i: int in range(RIVER_SEGMENTS + 1):
				var t: float = float(i) / float(RIVER_SEGMENTS)
				pts.append(c.lerp(mid, t).lerp(mid.lerp(target, t), t))
		var hs: PackedFloat32Array = PackedFloat32Array()
		hs.resize(pts.size())
		var x0: float = 1e9
		var y0: float = 1e9
		var x1: float = -1e9
		var y1: float = -1e9
		for i: int in range(pts.size()):
			var p: Vector2 = pts[i]
			hs[i] = flat_height_at(clampf(p.x, 0.0, map_w), clampf(p.y, 0.0, map_h))
			x0 = minf(x0, p.x)
			x1 = maxf(x1, p.x)
			y0 = minf(y0, p.y)
			y1 = maxf(y1, p.y)
		x0 -= RIVER_BANK + 1.0
		y0 -= RIVER_BANK + 1.0
		x1 += RIVER_BANK + 1.0
		y1 += RIVER_BANK + 1.0
		river_paths.append({
			"rid": r.id, "pts": pts, "hs": hs, "pool": pool,
			"x0": x0, "y0": y0, "x1": x1, "y1": y1,
			"gx0": maxi(0, int(floor(x0 / step))), "gx1": mini(cols - 1, int(ceil(x1 / step))),
			"gy0": maxi(0, int(floor(y0 / step))), "gy1": mini(rows - 1, int(ceil(y1 / step))),
		})


## Bilinear height of the flat (post-town, pre-river) heightfield, used for
## the water surface level along a river curve.
func flat_height_at(mx: float, my: float) -> float:
	if cols <= 0 or rows <= 0 or flat_heights.size() != cols * rows:
		return 0.0
	var fx: float = clampf(mx / step, 0.0, float(cols - 1))
	var fy: float = clampf(my / step, 0.0, float(rows - 1))
	var x0: int = mini(int(floor(fx)), cols - 2 if cols > 1 else 0)
	var y0: int = mini(int(floor(fy)), rows - 2 if rows > 1 else 0)
	var x1: int = mini(x0 + 1, cols - 1)
	var y1: int = mini(y0 + 1, rows - 1)
	var tx: float = clampf(fx - float(x0), 0.0, 1.0)
	var ty: float = clampf(fy - float(y0), 0.0, 1.0)
	var r0: int = y0 * cols
	var r1: int = y1 * cols
	return lerpf(lerpf(flat_heights[r0 + x0], flat_heights[r0 + x1], tx), lerpf(flat_heights[r1 + x0], flat_heights[r1 + x1], tx), ty)


## Returns (distance to the curve, pre-carve ground height at the nearest
## curve point) for a point in map pixels.
func _nearest_on_path(path: Dictionary, mx: float, my: float) -> Vector2:
	var pts: PackedVector2Array = path["pts"]
	var hs: PackedFloat32Array = path["hs"]
	if bool(path["pool"]):
		var dx0: float = mx - pts[0].x
		var dy0: float = my - pts[0].y
		return Vector2(sqrt(dx0 * dx0 + dy0 * dy0), hs[0])
	var best_d2: float = 1e20
	var best_h: float = hs[0]
	for i: int in range(pts.size() - 1):
		var ax: float = pts[i].x
		var ay: float = pts[i].y
		var vx: float = pts[i + 1].x - ax
		var vy: float = pts[i + 1].y - ay
		var wx: float = mx - ax
		var wy: float = my - ay
		var seg2: float = vx * vx + vy * vy
		var t: float = clampf((wx * vx + wy * vy) / seg2, 0.0, 1.0) if seg2 > 1e-9 else 0.0
		var qx: float = ax + vx * t
		var qy: float = ay + vy * t
		var dx: float = mx - qx
		var dy: float = my - qy
		var d2: float = dx * dx + dy * dy
		if d2 < best_d2:
			best_d2 = d2
			best_h = lerpf(hs[i], hs[i + 1], t)
	return Vector2(sqrt(best_d2), best_h)


## Carves one grid cell for the river curves active on its row. The channel
## bed follows the pre-carve height at the nearest curve point, so the water
## surface stays level across slopes. Town sites stay dry.
func _carve_cell(idx: int, active: Array) -> void:
	var gx: int = idx % cols
	var gy: int = idx / cols
	var mx: float = minf(float(gx) * step, map_w)
	var my: float = minf(float(gy) * step, map_h)
	var best_f: float = 0.0
	var best_ch: float = 0.0
	for p_v: Variant in active:
		var p: Dictionary = p_v
		if mx < float(p["x0"]) or mx > float(p["x1"]) or my < float(p["y0"]) or my > float(p["y1"]):
			continue
		var nh: Vector2 = _nearest_on_path(p, mx, my)
		var d: float = nh.x
		if d >= RIVER_BANK:
			continue
		var f: float = 1.0
		if d > RIVER_CORE:
			var t: float = clampf((d - RIVER_CORE) / (RIVER_BANK - RIVER_CORE), 0.0, 1.0)
			f = 1.0 - t * t * (3.0 - 2.0 * t)
		if f > best_f:
			best_f = f
			best_ch = nh.y
	if best_f <= 0.0:
		return
	var sup: float = 1.0
	for z_v: Variant in _town_zones:
		var z: Vector4 = z_v
		var dx: float = mx - z.x
		var dy: float = my - z.y
		if absf(dx) > z.w or absf(dy) > z.w:
			continue
		var d2: float = dx * dx + dy * dy
		if d2 >= z.w * z.w:
			continue
		var dt: float = sqrt(d2)
		if dt <= z.z:
			sup = 0.0
			break
		var st: float = (dt - z.z) / maxf(0.001, z.w - z.z)
		var ss: float = st * st * (3.0 - 2.0 * st)
		if ss < sup:
			sup = ss
		if sup <= 0.0:
			break
	var fe: float = best_f * sup
	if fe <= 0.0:
		return
	river_mask[idx] = fe
	heights[idx] = lerpf(flat_heights[idx], best_ch - RIVER_DEPTH, fe)


## Copies the flat heights for one row, then carves the river cells on it.
func _carve_row(gy: int, gx0: int, gx1: int) -> void:
	var row_off: int = gy * cols
	for gx: int in range(gx0, gx1 + 1):
		var idx: int = row_off + gx
		heights[idx] = flat_heights[idx]
		river_mask[idx] = 0.0
	if river_paths.is_empty():
		return
	var active: Array = []
	for p_v: Variant in river_paths:
		var p: Dictionary = p_v
		if gy >= int(p["gy0"]) and gy <= int(p["gy1"]):
			active.append(p)
	if active.is_empty():
		return
	var xs0: int = cols
	var xs1: int = -1
	for p_a: Variant in active:
		var pa: Dictionary = p_a
		xs0 = mini(xs0, int(pa["gx0"]))
		xs1 = maxi(xs1, int(pa["gx1"]))
	xs0 = maxi(xs0, gx0)
	xs1 = mini(xs1, gx1)
	if xs0 > xs1:
		return
	for gx2: int in range(xs0, xs1 + 1):
		_carve_cell(row_off + gx2, active)


## Final terrain stage: carves the river network into the flattened ground.
func step_rivers(budget_usec: int) -> bool:
	if not _b_rivers_begun:
		_b_rivers_begun = true
		_b_rrow = 0
		_build_river_paths()
		_build_town_zones()
	var t0: int = Time.get_ticks_usec()
	while _b_rrow < rows:
		_carve_row(_b_rrow, 0, cols - 1)
		_b_rrow += 1
		if Time.get_ticks_usec() - t0 >= budget_usec:
			break
	return _b_rrow >= rows


func _wpos(mx: float, my: float, y: float) -> Vector3:
	return Vector3(origin.x + mx, y, origin.z + my)


## Builds the translucent water ribbons that follow the river curves just
## below the banks. Where carved ground rises above a ribbon (town sites and
## banks), the opaque terrain hides it, which makes a natural shoreline.
func _rebuild_river_mesh() -> void:
	river_mesh = null
	_river_tris = 0
	if world == null or heights.size() != cols * rows:
		return
	var vs: PackedVector3Array = PackedVector3Array()
	var ns: PackedVector3Array = PackedVector3Array()
	var idxs: PackedInt32Array = PackedInt32Array()
	for p_v: Variant in river_paths:
		var path: Dictionary = p_v
		var pts: PackedVector2Array = path["pts"]
		var hs: PackedFloat32Array = path["hs"]
		if bool(path["pool"]):
			var c: Vector2 = pts[0]
			var yw: float = hs[0] - RIVER_WATER_DROP
			var base_p: int = vs.size()
			vs.append(_wpos(c.x, c.y, yw))
			ns.append(Vector3.UP)
			var segs: int = 12
			for i: int in range(segs):
				var a: float = TAU * float(i) / float(segs)
				var q: Vector2 = c + Vector2(cos(a), sin(a)) * RIVER_RIBBON_HALF
				vs.append(_wpos(q.x, q.y, yw))
				ns.append(Vector3.UP)
			for i: int in range(segs):
				# Clockwise seen from above (Godot front faces), normal up.
				idxs.append(base_p)
				idxs.append(base_p + 1 + i)
				idxs.append(base_p + 1 + ((i + 1) % segs))
			continue
		var n: int = pts.size()
		if n < 2:
			continue
		var base: int = vs.size()
		for i: int in range(n):
			var p: Vector2 = pts[i]
			var tang: Vector2
			if i == 0:
				tang = pts[1] - pts[0]
			elif i == n - 1:
				tang = pts[n - 1] - pts[n - 2]
			else:
				tang = pts[i + 1] - pts[i - 1]
			if tang.length_squared() < 1e-9:
				tang = Vector2.RIGHT
			var td: Vector2 = tang.normalized()
			var sd: Vector2 = Vector2(-td.y, td.x)
			var yw2: float = hs[i] - RIVER_WATER_DROP
			var pl: Vector2 = p - sd * RIVER_RIBBON_HALF
			var pr: Vector2 = p + sd * RIVER_RIBBON_HALF
			vs.append(_wpos(pl.x, pl.y, yw2))
			ns.append(Vector3.UP)
			vs.append(_wpos(pr.x, pr.y, yw2))
			ns.append(Vector3.UP)
		for i: int in range(n - 1):
			var a_i: int = base + i * 2
			var b_i: int = a_i + 1
			var c_i: int = a_i + 2
			var d_i: int = a_i + 3
			# Clockwise seen from above (Godot front faces), normal up.
			idxs.append(a_i)
			idxs.append(c_i)
			idxs.append(b_i)
			idxs.append(b_i)
			idxs.append(c_i)
			idxs.append(d_i)
	if vs.is_empty():
		return
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_INDEX] = idxs
	river_mesh = ArrayMesh.new()
	river_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_river_tris = idxs.size() / 3


func river_path_count() -> int:
	return river_paths.size()


func river_triangle_count() -> int:
	return _river_tris


## Map points of the river curve of one district (empty when it is dry).
func river_path_points(rid: int) -> PackedVector2Array:
	for p_v: Variant in river_paths:
		var p: Dictionary = p_v
		if int(p["rid"]) == rid:
			return p["pts"]
	return PackedVector2Array()


## Bilinear river carve strength (0 = dry land, 1 = channel bed).
func river_strength_at(mx: float, my: float) -> float:
	if cols <= 0 or rows <= 0 or river_mask.size() != cols * rows:
		return 0.0
	var fx: float = clampf(mx / step, 0.0, float(cols - 1))
	var fy: float = clampf(my / step, 0.0, float(rows - 1))
	var x0: int = mini(int(floor(fx)), cols - 2 if cols > 1 else 0)
	var y0: int = mini(int(floor(fy)), rows - 2 if rows > 1 else 0)
	var x1: int = mini(x0 + 1, cols - 1)
	var y1: int = mini(y0 + 1, rows - 1)
	var tx: float = clampf(fx - float(x0), 0.0, 1.0)
	var ty: float = clampf(fy - float(y0), 0.0, 1.0)
	var r0: int = y0 * cols
	var r1: int = y1 * cols
	return lerpf(lerpf(river_mask[r0 + x0], river_mask[r0 + x1], tx), lerpf(river_mask[r1 + x0], river_mask[r1 + x1], tx), ty)


func _vertex_row(gy: int) -> void:
	_vertex_row_range(gy, 0, cols - 1)


func _vertex_row_range(gy: int, gx0: int, gx1: int) -> void:
	var my: float = minf(float(gy) * step, map_h)
	var row_off: int = gy * cols
	var row_u: int = maxi(0, gy - 1) * cols
	var row_d: int = mini(rows - 1, gy + 1) * cols
	for gx: int in range(gx0, gx1 + 1):
		var mx: float = minf(float(gx) * step, map_w)
		var idx: int = row_off + gx
		var h: float = heights[idx]
		verts[idx] = Vector3(origin.x + mx, h, origin.z + my)
		uvs[idx] = Vector2(mx / 32.0, my / 32.0)
		var hl: float = heights[row_off + maxi(0, gx - 1)]
		var hr: float = heights[row_off + mini(cols - 1, gx + 1)]
		var hu: float = heights[row_u + gx]
		var hd: float = heights[row_d + gx]
		norms[idx] = Vector3(hl - hr, 2.0 * step, hu - hd).normalized()
		var base_col: Color = _b_col_acc[idx]
		# Beaches, underwater shelves, high rock and snowcaps.
		if h > 0.0 and h < 1.5:
			var beach_t: float = clampf(1.0 - h / 1.5, 0.0, 1.0)
			base_col = base_col.lerp(Color("d9c58f"), clampf(beach_t * 1.5, 0.0, 0.8))
		if h < 0.0:
			var depth_t: float = clampf(-h / 4.0, 0.0, 1.0)
			var floor_col: Color = Color("2d7784").lerp(Color("0d3144"), depth_t)
			base_col = base_col.lerp(floor_col, 0.75)
		elif h > 19.0:
			var rock_t: float = clampf((h - 19.0) / 12.0, 0.0, 1.0)
			base_col = base_col.lerp(Color("8f8c85"), rock_t * 0.75)
			if h > 27.5:
				base_col = base_col.lerp(Color("e8ecf0"), clampf((h - 27.5) / 6.0, 0.0, 0.8))
		# River channel: wet gravel bed and pale sand/gravel banks.
		var rmask: float = river_mask[idx]
		if rmask > 0.01:
			var gravel: Color = Color("b9aa84").lerp(Color("5f6b63"), clampf((rmask - 0.45) / 0.55, 0.0, 1.0))
			base_col = base_col.lerp(gravel, clampf(rmask * 1.3, 0.0, 0.86))
		# Per-vertex natural mottling so neighbouring cells never look identical.
		var mott: float = 0.92 + 0.16 * _fast_vnoise(mx * 0.19, my * 0.19)
		base_col = Color(base_col.r * mott, base_col.g * mott, base_col.b * mott, 1.0)
		biome_cols[idx] = base_col


func step_vertices(budget_usec: int) -> bool:
	var t0: int = Time.get_ticks_usec()
	while _b_vrow < rows:
		_vertex_row(_b_vrow)
		_b_vrow += 1
		if Time.get_ticks_usec() - t0 >= budget_usec:
			break
	return _b_vrow >= rows


func finish_mesh() -> void:
	# Indices (clockwise seen from above).
	var n_idx: int = (cols - 1) * (rows - 1) * 6
	indices.resize(n_idx)
	var ip: int = 0
	for gy: int in range(rows - 1):
		var row_off: int = gy * cols
		for gx: int in range(cols - 1):
			var a: int = row_off + gx
			var b: int = a + 1
			var c: int = a + cols + 1
			var d: int = a + cols
			indices[ip] = a
			indices[ip + 1] = b
			indices[ip + 2] = c
			indices[ip + 3] = a
			indices[ip + 4] = c
			indices[ip + 5] = d
			ip += 6
	current_layer = "terrain"
	_rebuild_river_mesh()
	mesh = ArrayMesh.new()
	_rebuild_surface(biome_cols)


func build(p_world: WorldState, quality: String = "high") -> void:
	begin_build(p_world, quality)
	while not step_heights(1 << 30):
		pass
	while not step_flatten(1 << 30):
		pass
	while not step_rivers(1 << 30):
		pass
	while not step_vertices(1 << 30):
		pass
	finish_mesh()


# ------------------------------------------------------------ PATCH REFRESH --

## Starts a partial rebuild for the districts in region_ids after a God Mode
## terrain edit. Only cells whose blend samples an edited district are
## recomputed, plus any town site that overlaps them, so the result matches a
## full build without rebuilding the whole world.
func begin_patch(region_ids: Array) -> bool:
	if _p_active or world == null or mesh == null or cols <= 0 or rows <= 0:
		return false
	if _b_rx.size() != world.regions.size() or heights.size() != cols * rows or raw_heights.size() != cols * rows or flat_heights.size() != cols * rows:
		return false
	_ensure_tables()
	var hx0: int = cols - 1
	var hx1: int = 0
	var hy0: int = rows - 1
	var hy1: int = 0
	var any: bool = false
	# A vertex height blends districts within sqrt(W_CUT2) = 40 m of their
	# centre; two extra cells leave room for slopes and neighbour lookups.
	var rad: float = sqrt(W_CUT2) + step * 2.0
	for rid_v: Variant in region_ids:
		var r: RegionState = world.region(int(rid_v))
		if r == null:
			continue
		_set_region_tables(r)
		var c: Vector2 = base_center(r)
		hx0 = mini(hx0, clampi(int(floor((c.x - rad) / step)), 0, cols - 1))
		hx1 = maxi(hx1, clampi(int(ceil((c.x + rad) / step)), 0, cols - 1))
		hy0 = mini(hy0, clampi(int(floor((c.y - rad) / step)), 0, rows - 1))
		hy1 = maxi(hy1, clampi(int(ceil((c.y + rad) / step)), 0, rows - 1))
		any = true
	if not any:
		return false
	_p_hgx0 = hx0
	_p_hgx1 = hx1
	_p_hgy0 = hy0
	_p_hgy1 = hy1
	var px0: float = float(maxi(0, hx0 - 1)) * step
	var px1: float = float(mini(cols - 1, hx1 + 1)) * step
	var py0: float = float(maxi(0, hy0 - 1)) * step
	var py1: float = float(mini(rows - 1, hy1 + 1)) * step
	# Flat (pre-river) heights change on the patched rows and on the whole
	# footprint of every town that is flattened again.
	var fx0: int = hx0
	var fx1: int = hx1
	var fy0: int = hy0
	var fy1: int = hy1
	_p_flat.clear()
	_p_settle_ids.clear()
	for s: SettlementState in world.settlements:
		var r_s: RegionState = world.region(s.region_id)
		if r_s == null:
			continue
		var c_s: Vector2 = base_center(r_s)
		var reach: float = flatten_reach(s)
		if c_s.x + reach < px0 or c_s.x - reach > px1 or c_s.y + reach < py0 or c_s.y - reach > py1:
			continue
		_p_flat.append(s.id)
		_p_settle_ids.append(s.id)
		fx0 = mini(fx0, clampi(int(floor((c_s.x - reach) / step)), 0, cols - 1))
		fx1 = maxi(fx1, clampi(int(ceil((c_s.x + reach) / step)), 0, cols - 1))
		fy0 = mini(fy0, clampi(int(floor((c_s.y - reach) / step)), 0, rows - 1))
		fy1 = maxi(fy1, clampi(int(ceil((c_s.y + reach) / step)), 0, rows - 1))
	# River carving can reach from a changed flat cell to nearby river paths
	# and from there to the channel banks: widen the carve and vertex rects.
	var rm: int = int(ceil(RIVER_BANK / step)) + 2
	_p_cgx0 = maxi(0, fx0 - rm)
	_p_cgx1 = mini(cols - 1, fx1 + rm)
	_p_cgy0 = maxi(0, fy0 - rm)
	_p_cgy1 = mini(rows - 1, fy1 + rm)
	_pre_patch_heights = heights.duplicate()
	_p_gx0 = maxi(0, _p_cgx0 - 1)
	_p_gx1 = mini(cols - 1, _p_cgx1 + 1)
	_p_gy0 = maxi(0, _p_cgy0 - 1)
	_p_gy1 = mini(rows - 1, _p_cgy1 + 1)
	_p_stage = 0
	_p_gy = _p_hgy0
	_p_vy = _p_gy0
	_p_flat_i = 0
	_p_cy = _p_cgy0
	_p_active = true
	return true


## Settlement ids whose flattened site overlaps the current (or latest)
## patch. The 3D view rebuilds these towns once the patch finishes.
func patch_settlement_ids() -> Array[int]:
	return _p_settle_ids.duplicate()


## Advances the staged patch; returns true when the mesh is up to date.
func step_patch(budget_usec: int) -> bool:
	if not _p_active:
		return true
	var t0: int = Time.get_ticks_usec()
	while _p_active:
		if _p_stage == 0:
			_height_row_range(_p_gy, _p_hgx0, _p_hgx1)
			_p_gy += 1
			if _p_gy > _p_hgy1:
				_p_stage = 1
				_p_flat_i = 0
		elif _p_stage == 1:
			if _p_flat_i >= _p_flat.size():
				_build_river_paths()
				_build_town_zones()
				_p_stage = 2
				_p_cy = _p_cgy0
				continue
			var s: SettlementState = world.settlement(_p_flat[_p_flat_i]) if world != null else null
			_p_flat_i += 1
			if s != null:
				_flatten_one(s)
		elif _p_stage == 2:
			if _p_cy > _p_cgy1:
				_p_stage = 3
				_p_vy = _p_gy0
				continue
			_carve_row(_p_cy, _p_cgx0, _p_cgx1)
			_p_cy += 1
		elif _p_stage == 3:
			if _p_vy > _p_gy1:
				# Final upload runs in its own slice so row work stays in budget.
				_p_stage = 4
				continue
			_vertex_row_range(_p_vy, _p_gx0, _p_gx1)
			_p_vy += 1
		else:
			finish_patch()
			return true
		if Time.get_ticks_usec() - t0 >= budget_usec:
			return false
	return true


func finish_patch() -> void:
	_p_active = false
	_p_stage = 0
	_pre_patch_heights = PackedFloat32Array()
	_rebuild_river_mesh()
	if current_layer == "terrain":
		_rebuild_surface(biome_cols)
	# On any other layer the caller re-applies its layer colours with
	# apply_layer_colors, which rebuilds the surface once with those colours.


func _rebuild_surface(cols_arr: PackedColorArray) -> void:
	mesh.clear_surfaces()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols_arr
	arr[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


static func settle_radius_px(s: SettlementState) -> float:
	var rank: int = 1
	match s.tier:
		"Large Village": rank = 2
		"Town": rank = 3
		"City": rank = 4
		"Metropolis": rank = 5
	var base: float = HEX_R * (0.34 + 0.085 * float(rank))
	base *= clampf(0.82 + log(maxf(1.0, s.population)) * 0.045, 0.8, 1.32)
	return clampf(base, 6.0, HEX_R * 1.04) * 1.55


func height_at(mx: float, my: float, raw_grid: bool = false) -> float:
	if cols <= 0 or rows <= 0:
		return 0.0
	var fx: float = clampf(mx / step, 0.0, float(cols - 1))
	var fy: float = clampf(my / step, 0.0, float(rows - 1))
	var x0: int = mini(int(floor(fx)), cols - 2 if cols > 1 else 0)
	var y0: int = mini(int(floor(fy)), rows - 2 if rows > 1 else 0)
	var x1: int = mini(x0 + 1, cols - 1)
	var y1: int = mini(y0 + 1, rows - 1)
	var tx: float = clampf(fx - float(x0), 0.0, 1.0)
	var ty: float = clampf(fy - float(y0), 0.0, 1.0)
	var r0: int = y0 * cols
	var r1: int = y1 * cols
	if raw_grid and raw_heights.size() == heights.size():
		var r00: float = raw_heights[r0 + x0]
		var r10: float = raw_heights[r0 + x1]
		var r01: float = raw_heights[r1 + x0]
		var r11: float = raw_heights[r1 + x1]
		return lerpf(lerpf(r00, r10, tx), lerpf(r01, r11, tx), ty)
	if not raw_grid and _p_active and _pre_patch_heights.size() == heights.size():
		var p00: float = _pre_patch_heights[r0 + x0]
		var p10: float = _pre_patch_heights[r0 + x1]
		var p01: float = _pre_patch_heights[r1 + x0]
		var p11: float = _pre_patch_heights[r1 + x1]
		return lerpf(lerpf(p00, p10, tx), lerpf(p01, p11, tx), ty)
	var h00: float = heights[r0 + x0]
	var h10: float = heights[r0 + x1]
	var h01: float = heights[r1 + x0]
	var h11: float = heights[r1 + x1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), ty)


## World position for a map-pixel point, including terrain height.
func world_pos(mx: float, my: float, y_off: float = 0.0) -> Vector3:
	return Vector3(origin.x + mx, height_at(mx, my) + y_off, origin.z + my)


## Blends the biome colours with layer colours supplied by WorldMap.
func apply_layer_colors(layer: String, layer_cols: PackedColorArray, mix_amount: float) -> void:
	current_layer = layer
	if mesh == null:
		return
	var n: int = cols * rows
	var cols_arr: PackedColorArray = PackedColorArray()
	cols_arr.resize(n)
	if layer == "terrain" or mix_amount <= 0.001 or layer_cols.size() <= 0:
		for i: int in range(n):
			cols_arr[i] = biome_cols[i]
	else:
		var n_cols: int = layer_cols.size()
		for i: int in range(n):
			var base_i: int = i * 4
			var cr: float = 0.0
			var cg: float = 0.0
			var cb: float = 0.0
			for k: int in range(4):
				var rid: int = region_ids[base_i + k]
				var w: float = region_w[base_i + k]
				if rid >= 0 and rid < n_cols and w > 0.0:
					var lc: Color = layer_cols[rid]
					cr += lc.r * w
					cg += lc.g * w
					cb += lc.b * w
			var biome: Color = biome_cols[i]
			var out_c: Color = Color(biome.r + (cr - biome.r) * mix_amount, biome.g + (cg - biome.g) * mix_amount, biome.b + (cb - biome.b) * mix_amount, 1.0)
			cols_arr[i] = out_c
	_rebuild_surface(cols_arr)


func surface_vertex_count() -> int:
	return cols * rows


func triangle_count() -> int:
	return indices.size() / 3
