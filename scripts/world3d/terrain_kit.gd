class_name TerrainKit3D
extends RefCounted
## Smooth 3D terrain for the world view. Builds a heightfield from the real
## region data: elevation, biome, forest, lakes and coast, blends neighbouring
## regions with a Gaussian kernel, flattens town sites and paints a per-vertex
## biome colour that can be blended with any WorldMap layer colour.

const HEX_R: float = 16.0
const SQ3: float = 1.7320508
const SIGMA: float = 17.0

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


func build(p_world: WorldState, quality: String = "high") -> void:
	world = p_world
	var ms: Vector2 = map_size_for(world)
	map_w = ms.x
	map_h = ms.y
	origin = Vector3(-map_w * 0.5, 0.0, -map_h * 0.5)
	step = 4.0 if quality != "low" else 6.0
	if quality == "high":
		step = 3.5
	cols = int(ceil(map_w / step)) + 1
	rows = int(ceil(map_h / step)) + 1
	heights.resize(cols * rows)
	# Per-region precomputed height, colour, cold flag and land flag.
	var n_reg: int = world.regions.size()
	var r_h: PackedFloat32Array = PackedFloat32Array()
	var r_l: PackedFloat32Array = PackedFloat32Array()
	var r_land: PackedFloat32Array = PackedFloat32Array()
	var r_col: PackedColorArray = PackedColorArray()
	r_h.resize(n_reg)
	r_l.resize(n_reg)
	r_land.resize(n_reg)
	r_col.resize(n_reg)
	for r: RegionState in world.regions:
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
		r_h[r.id] = h
		r_col[r.id] = col
		r_land[r.id] = 1.0 if r.land else 0.0
		r_l[r.id] = clampf((r.temperature + 5.0) / 15.0, 0.0, 1.0)
	# Height pass: smooth Gaussian blend of nearby regions plus terrain noise.
	var step_x: float = SQ3 * HEX_R
	for gy: int in range(rows):
		var my: float = minf(float(gy) * step, map_h)
		var row_est: float = (my - HEX_R * 1.15) / (1.5 * HEX_R)
		var yc: int = int(round(row_est))
		for gx: int in range(cols):
			var mx: float = minf(float(gx) * step, map_w)
			var sum_h: float = 0.0
			var sum_w: float = 0.0
			var sum_land: float = 0.0
			var sum_cold: float = 0.0
			for dy: int in range(-1, 2):
				var yy: int = yc + dy
				if yy < 0 or yy >= world.height:
					continue
				var xf: float = (mx - step_x * 0.5) / step_x - 0.5 * float(yy & 1)
				var xx0: int = int(floor(xf))
				for dx: int in range(-1, 2):
					var xx: int = xx0 + dx
					if xx < 0 or xx >= world.width:
						continue
					var r: RegionState = world.region_at(xx, yy)
					if r == null:
						continue
					var d: Vector2 = base_center(r) - Vector2(mx, my)
					var w: float = exp(-(d.x * d.x + d.y * d.y) / (SIGMA * SIGMA))
					if w < 0.004:
						continue
					sum_w += w
					sum_h += w * r_h[r.id]
					sum_land += w * r_land[r.id]
					sum_cold += w * r_l[r.id]
			if sum_w <= 0.0:
				heights[gy * cols + gx] = 0.0
				continue
			var land_frac: float = sum_land / sum_w
			var h: float = sum_h / sum_w
			var cold: float = sum_cold / sum_w
			if land_frac > 0.35:
				# Hills and ridges from noise, stronger high up.
				var relief: float = clampf((h - 4.0) / 18.0, 0.0, 1.0)
				var amp: float = 1.1 + 6.5 * relief
				var n: float = fbm(mx * 0.026, my * 0.026, 3, 23) - 0.5
				var n2: float = fbm(mx * 0.085 + 5.0, my * 0.085 - 3.0, 2, 47) - 0.5
				h += land_frac * (n * amp * 2.0 + n2 * (0.5 + relief * 1.4))
				if h < 0.55:
					h = 0.55 + maxf(0.0, h) * 0.25
			else:
				h += (fbm(mx * 0.03, my * 0.03, 2, 61) - 0.5) * 0.8
			heights[gy * cols + gx] = h
	# Flatten town sites so buildings sit on level ground.
	for s: SettlementState in world.settlements:
		var r_s: RegionState = world.region(s.region_id)
		if r_s == null:
			continue
		var c: Vector2 = base_center(r_s)
		var sr: float = settle_radius_px(s)
		var hc: float = maxf(0.85, height_at(c.x, c.y, true))
		var reach: float = sr * 2.1 + step * 2.0
		var gx0: int = maxi(0, int(floor((c.x - reach) / step)))
		var gx1: int = mini(cols - 1, int(ceil((c.x + reach) / step)))
		var gy0: int = maxi(0, int(floor((c.y - reach) / step)))
		var gy1: int = mini(rows - 1, int(ceil((c.y + reach) / step)))
		for gy: int in range(gy0, gy1 + 1):
			var my: float = minf(float(gy) * step, map_h)
			for gx: int in range(gx0, gx1 + 1):
				var mx: float = minf(float(gx) * step, map_w)
				var d: float = Vector2(mx, my).distance_to(c)
				if d >= reach:
					continue
				var t: float = clampf((d - sr * 1.0) / maxf(1.0, sr * 1.1), 0.0, 1.0)
				var k: float = 1.0 - t * t * (3.0 - 2.0 * t)
				heights[gy * cols + gx] = lerpf(heights[gy * cols + gx], hc, k)
	# Vertex buffers: positions, normals, UVs, colours, nearest-region weights.
	var n_vert: int = cols * rows
	verts.resize(n_vert)
	norms.resize(n_vert)
	uvs.resize(n_vert)
	biome_cols.resize(n_vert)
	region_ids.resize(n_vert * 4)
	region_w.resize(n_vert * 4)
	for gy: int in range(rows):
		var my: float = minf(float(gy) * step, map_h)
		var row_est: float = (my - HEX_R * 1.15) / (1.5 * HEX_R)
		var yc: int = int(round(row_est))
		for gx: int in range(cols):
			var mx: float = minf(float(gx) * step, map_w)
			var idx: int = gy * cols + gx
			var h: float = heights[idx]
			verts[idx] = Vector3(origin.x + mx, h, origin.z + my)
			uvs[idx] = Vector2(mx / 32.0, my / 32.0)
			# Normals from neighbouring heights.
			var hl: float = heights[gy * cols + maxi(0, gx - 1)]
			var hr: float = heights[gy * cols + mini(cols - 1, gx + 1)]
			var hu: float = heights[maxi(0, gy - 1) * cols + gx]
			var hd: float = heights[mini(rows - 1, gy + 1) * cols + gx]
			norms[idx] = Vector3(hl - hr, 2.0 * step, hu - hd).normalized()
			# Blend colours and keep the four strongest region neighbours.
			var col_sum: Color = Color(0.0, 0.0, 0.0)
			var w_sum: float = 0.0
			var land_sum: float = 0.0
			var best_ids: Array[int] = [-1, -1, -1, -1]
			var best_w: Array[float] = [0.0, 0.0, 0.0, 0.0]
			for dy: int in range(-1, 2):
				var yy: int = yc + dy
				if yy < 0 or yy >= world.height:
					continue
				var xf: float = (mx - step_x * 0.5) / step_x - 0.5 * float(yy & 1)
				var xx0: int = int(floor(xf))
				for dx: int in range(-1, 2):
					var xx: int = xx0 + dx
					if xx < 0 or xx >= world.width:
						continue
					var r: RegionState = world.region_at(xx, yy)
					if r == null:
						continue
					var dd: Vector2 = base_center(r) - Vector2(mx, my)
					var w: float = exp(-(dd.x * dd.x + dd.y * dd.y) / (SIGMA * SIGMA))
					if w < 0.004:
						continue
					col_sum += r_col[r.id] * w
					w_sum += w
					land_sum += w * r_land[r.id]
					if w > best_w[3]:
						var slot: int = 3
						while slot > 0 and w > best_w[slot - 1]:
							best_w[slot] = best_w[slot - 1]
							best_ids[slot] = best_ids[slot - 1]
							slot -= 1
						best_w[slot] = w
						best_ids[slot] = r.id
			var base_col: Color = col_sum / maxf(w_sum, 0.0001)
			var land_frac: float = land_sum / maxf(w_sum, 0.0001)
			# Beaches, underwater shelves, high rock and snowcaps.
			if land_frac > 0.5 and h < 1.35:
				var beach_t: float = clampf(1.0 - (h - 0.55) / 0.8, 0.0, 1.0)
				base_col = base_col.lerp(Color("d9c58f"), beach_t * 0.75)
			if h < 0.0:
				var depth_t: float = clampf(-h / 4.0, 0.0, 1.0)
				var floor_col: Color = Color("2d7784").lerp(Color("0d3144"), depth_t)
				base_col = base_col.lerp(floor_col, 0.75)
			elif h > 19.0:
				var rock_t: float = clampf((h - 19.0) / 12.0, 0.0, 1.0)
				base_col = base_col.lerp(Color("8f8c85"), rock_t * 0.75)
				if h > 27.5:
					base_col = base_col.lerp(Color("e8ecf0"), clampf((h - 27.5) / 6.0, 0.0, 0.8))
			# Per-vertex natural mottling so neighbouring cells never look identical.
			var mott: float = 0.92 + 0.16 * vnoise(mx * 0.19, my * 0.19, 313)
			base_col = Color(base_col.r * mott, base_col.g * mott, base_col.b * mott)
			biome_cols[idx] = base_col
			var norm_w: float = maxf(0.0001, best_w[0] + best_w[1] + best_w[2] + best_w[3])
			for k: int in range(4):
				region_ids[idx * 4 + k] = best_ids[k]
				region_w[idx * 4 + k] = best_w[k] / norm_w
	# Indices (clockwise seen from above).
	indices.resize((cols - 1) * (rows - 1) * 6)
	var ip: int = 0
	for gy: int in range(rows - 1):
		for gx: int in range(cols - 1):
			var a: int = gy * cols + gx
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
	mesh = ArrayMesh.new()
	_rebuild_surface(biome_cols)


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
		"Village": rank = 1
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
	var h00: float = heights[y0 * cols + x0]
	var h10: float = heights[y0 * cols + x1]
	var h01: float = heights[y1 * cols + x0]
	var h11: float = heights[y1 * cols + x1]
	var h: float = lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), ty)
	if raw_grid:
		return h
	return h


## World position for a map-pixel point, including terrain height.
func world_pos(mx: float, my: float, y_off: float = 0.0) -> Vector3:
	return Vector3(origin.x + mx, height_at(mx, my) + y_off, origin.z + my)


## Blends the biome colours with layer colours supplied by WorldMap.
func apply_layer_colors(layer: String, layer_cols: PackedColorArray, mix_amount: float) -> void:
	current_layer = layer
	if mesh == null:
		return
	var n: int = cols * rows
	var out: PackedColorArray = PackedColorArray()
	out.resize(n)
	if layer == "terrain" or mix_amount <= 0.001 or layer_cols.size() <= 0:
		for i: int in range(n):
			out[i] = biome_cols[i]
	else:
		for i: int in range(n):
			var cc: Color = Color(0.0, 0.0, 0.0)
			var base_i: int = i * 4
			for k: int in range(4):
				var rid: int = region_ids[base_i + k]
				var w: float = region_w[base_i + k]
				if rid >= 0 and rid < layer_cols.size() and w > 0.0:
					cc += layer_cols[rid] * w
			var biome: Color = biome_cols[i]
			out[i] = biome.lerp(cc, mix_amount)
	_rebuild_surface(out)


func surface_vertex_count() -> int:
	return cols * rows


func triangle_count() -> int:
	return indices.size() / 3
