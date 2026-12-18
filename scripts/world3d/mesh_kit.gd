class_name MeshKit3D
extends RefCounted
## Procedural mesh builder for the 3D world view.
##
## Collects flat or smooth triangles in packed arrays and commits them to an
## ArrayMesh. Two vertex-colour encodings are supported:
##   world mode: COLOR.rgb = albedo, COLOR.a = glow weight (windows, embers).
##   palette mode (characters): COLOR.r = material slot / 8, COLOR.g = shade,
##   COLOR.b = glow; UV2.x = limb id, UV2.y = cloth sway weight.
## Every primitive takes points in clockwise order seen from outside, which is
## Godot's front-face winding, and derives its normal from that winding.

var verts: PackedVector3Array = PackedVector3Array()
var normals: PackedVector3Array = PackedVector3Array()
var colors: PackedColorArray = PackedColorArray()
var uvs: PackedVector2Array = PackedVector2Array()
var uv2s: PackedVector2Array = PackedVector2Array()
var palette_mode: bool = false
var limb: float = 0.0
var sway: float = 0.0
var xf: Transform3D = Transform3D.IDENTITY
## Shade multiplier applied to colours in world mode (cheap baked AO).
var shade: float = 1.0


func _init(p_palette_mode: bool = false) -> void:
	palette_mode = p_palette_mode


func triangle_count() -> int:
	return verts.size() / 3


func is_empty() -> bool:
	return verts.is_empty()


func set_xf(origin: Vector3, yaw: float = 0.0, scale: float = 1.0) -> void:
	xf = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(scale, scale, scale)), origin)


func clear_xf() -> void:
	xf = Transform3D.IDENTITY


func _encode(col: Color, glow: float = 0.0) -> Color:
	if palette_mode:
		# Palette slot is already stored in col.r as slot/8.
		return Color(col.r, clampf(col.g, 0.35, 1.25), clampf(col.b + glow, 0.0, 1.0), 1.0)
	return Color(col.r * shade, col.g * shade, col.b * shade, clampf(glow, 0.0, 1.0))


func _push(p: Vector3, n: Vector3, col: Color, uv: Vector2 = Vector2.ZERO) -> void:
	var wp: Vector3 = xf * p
	var wn: Vector3 = (xf.basis * n).normalized()
	verts.append(wp)
	normals.append(wn)
	colors.append(col)
	uvs.append(uv)
	uv2s.append(Vector2(limb, sway))


## Adds a flat-shaded triangle. Points are clockwise seen from outside.
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, glow: float = 0.0) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var cc: Color = _encode(col, glow)
	# Apply the affine part of xf before winding so mirrored transforms keep faces.
	var wa: Vector3 = xf * a
	var wb: Vector3 = xf * b
	var wc: Vector3 = xf * c
	var wn: Vector3 = (wc - wa).cross(wb - wa).normalized()
	_push_raw(wa, wn, cc)
	_push_raw(wb, wn, cc)
	_push_raw(wc, wn, cc)


func _push_raw(wp: Vector3, wn: Vector3, col: Color) -> void:
	verts.append(wp)
	normals.append(wn)
	colors.append(col)
	uvs.append(Vector2.ZERO)
	uv2s.append(Vector2(limb, sway))


## Adds a flat-shaded triangle with a normal given by the caller.
func tri_n(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, glow: float = 0.0) -> void:
	var cc: Color = _encode(col, glow)
	var wn: Vector3 = (xf.basis * n).normalized()
	_push_raw(xf * a, wn, cc)
	_push_raw(xf * b, wn, cc)
	_push_raw(xf * c, wn, cc)


## Adds a smooth-shaded triangle: each corner carries its own normal.
func tri_s(a: Vector3, na: Vector3, b: Vector3, nb: Vector3, c: Vector3, nc: Vector3, col: Color, glow: float = 0.0) -> void:
	var cc: Color = _encode(col, glow)
	_push(a, na, cc)
	_push(b, nb, cc)
	_push(c, nc, cc)


## Adds a flat quad given clockwise seen from outside: a, b, c, d.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, glow: float = 0.0) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		n = (d - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var cc: Color = _encode(col, glow)
	var wn: Vector3 = (xf.basis * n).normalized()
	var wa: Vector3 = xf * a
	var wb: Vector3 = xf * b
	var wc: Vector3 = xf * c
	var wd: Vector3 = xf * d
	# Recompute against transformed points so planar quads always face out.
	wn = (wc - wa).cross(wb - wa).normalized()
	for p: Vector3 in [wa, wb, wc, wa, wc, wd]:
		_push_raw(p, wn, cc)


## Axis-aligned box in local space (before xf). Top face uses top_col when given.
func box(center: Vector3, size: Vector3, col: Color, glow: float = 0.0, top_col: Variant = null, bottom: bool = false) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var x0: float = center.x - hx
	var x1: float = center.x + hx
	var y0: float = center.y - hy
	var y1: float = center.y + hy
	var z0: float = center.z - hz
	var z1: float = center.z + hz
	var tc: Color = col if top_col == null else (top_col as Color)
	# +Z
	quad(Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1), col, glow)
	# -Z
	quad(Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0), col, glow)
	# +X
	quad(Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), col, glow)
	# -X
	quad(Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(x0, y0, z0), col, glow)
	# +Y
	quad(Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), tc, glow)
	if bottom:
		quad(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x0, y0, z0), col, glow)


## Vertical tapered cylinder standing on base. Faceted sides, optional top cap.
func cylinder(base: Vector3, r0: float, r1: float, height: float, sides: int, col: Color, glow: float = 0.0, cap_top: bool = true, top_col: Variant = null) -> void:
	sides = maxi(3, sides)
	var tc: Color = col if top_col == null else (top_col as Color)
	var top_center: Vector3 = base + Vector3(0.0, height, 0.0)
	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var c0: float = cos(a0)
		var s0: float = sin(a0)
		var c1: float = cos(a1)
		var s1: float = sin(a1)
		var b0: Vector3 = base + Vector3(c0 * r0, 0.0, s0 * r0)
		var b1: Vector3 = base + Vector3(c1 * r0, 0.0, s1 * r0)
		var t0: Vector3 = top_center + Vector3(c0 * r1, 0.0, s0 * r1)
		var t1: Vector3 = top_center + Vector3(c1 * r1, 0.0, s1 * r1)
		quad(b0, b1, t1, t0, col, glow)
		if cap_top and r1 > 0.0005:
			tri(top_center, t0, t1, tc, glow)


## Frustum between two arbitrary points, used for limbs, beams and branches.
func tube(p0: Vector3, r0: float, p1: Vector3, r1: float, sides: int, col: Color, glow: float = 0.0, cap_end: bool = true) -> void:
	sides = maxi(3, sides)
	var axis: Vector3 = p1 - p0
	var length: float = axis.length()
	if length < 1e-5:
		return
	axis /= length
	var up_ref: Vector3 = Vector3(0.0, 0.0, 1.0) if absf(axis.z) < 0.95 else Vector3(0.0, 1.0, 0.0)
	var bx: Vector3 = axis.cross(up_ref).normalized()
	var by: Vector3 = axis.cross(bx).normalized()
	# Build a basis whose local +Y is the tube axis.
	var basis: Basis = Basis(bx, axis, by)
	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var d0: Vector3 = bx * cos(a0) + by * sin(a0)
		var d1: Vector3 = bx * cos(a1) + by * sin(a1)
		var b0: Vector3 = p0 + d0 * r0
		var b1: Vector3 = p0 + d1 * r0
		var t0: Vector3 = p1 + d0 * r1
		var t1: Vector3 = p1 + d1 * r1
		# Orientation: basis(bx, axis, by) is left-handed when bx x axis = -by,
		# so check the face normal against the radial direction and flip if needed.
		var fn: Vector3 = (t1 - b0).cross(b1 - b0)
		var outward: Vector3 = d0 + d1
		if fn.dot(outward) < 0.0:
			quad(b1, b0, t0, t1, col, glow)
		else:
			quad(b0, b1, t1, t0, col, glow)
		if cap_end and r1 > 0.0005:
			var an: Vector3 = (d0.cross(d1))
			if an.dot(axis) < 0.0:
				tri(p1, t0, t1, col, glow)
			else:
				tri(p1, t1, t0, col, glow)


## Cone standing on base with apex above.
func cone(base: Vector3, radius: float, height: float, sides: int, col: Color, glow: float = 0.0) -> void:
	cylinder(base, radius, maxf(0.01, radius * 0.04), height, sides, col, glow, false)


## Faceted sphere (smooth = false) or smooth-shaded sphere. Supports ellipsoids.
func sphere(center: Vector3, radius: float, col: Color, rings: int = 5, segs: int = 8, scale: Vector3 = Vector3.ONE, glow: float = 0.0, smooth: bool = false, col_top: Variant = null) -> void:
	rings = maxi(2, rings)
	segs = maxi(3, segs)
	var tc: Color = col if col_top == null else (col_top as Color)
	var pts: Array = []
	var nrm: Array = []
	for i: int in range(rings + 1):
		var phi: float = PI * float(i) / float(rings)
		var sp: float = sin(phi)
		var cp: float = cos(phi)
		var row_p: Array = []
		for j: int in range(segs + 1):
			var th: float = TAU * float(j) / float(segs)
			var d: Vector3 = Vector3(sp * cos(th), cp, sp * sin(th))
			var lp: Vector3 = Vector3(d.x * scale.x, d.y * scale.y, d.z * scale.z)
			row_p.append([center + lp * radius, Vector3(d.x / maxf(scale.x, 0.001), d.y / maxf(scale.y, 0.001), d.z / maxf(scale.z, 0.001)).normalized()])
		pts.append(row_p)
	for i: int in range(rings):
		for j: int in range(segs):
			var v00: Array = pts[i][j]
			var v01: Array = pts[i][j + 1]
			var v10: Array = pts[i + 1][j]
			var v11: Array = pts[i + 1][j + 1]
			var shade_top: float = 1.0 if tc == col else 0.92
			var c_mid: Color = col.lerp(tc, clampf(1.0 - float(i) / float(rings), 0.0, 1.0)) if tc != col else col
			c_mid = Color(c_mid.r * shade_top, c_mid.g * shade_top, c_mid.b * shade_top)
			if smooth:
				tri_s(v00[0], v00[1], v10[0], v10[1], v11[0], v11[1], col, glow)
				tri_s(v00[0], v00[1], v11[0], v11[1], v01[0], v01[1], col, glow)
			else:
				if i > 0:
					tri(v00[0], v10[0], v11[0], c_mid, glow)
				if i < rings - 1:
					tri(v00[0], v11[0], v01[0], c_mid, glow)


## Lofted body: rings is an Array of [y, rx, rz, cx, cz] or [y, rx, rz].
func loft(rings: Array, sides: int, col: Color, glow: float = 0.0, cap_top: bool = true, cap_bottom: bool = false, col_top: Variant = null) -> void:
	sides = maxi(3, sides)
	if rings.size() < 2:
		return
	var tc: Color = col if col_top == null else (col_top as Color)
	var ring_pts: Array = []
	for ring_v: Variant in rings:
		var ring: Array = ring_v
		var y: float = float(ring[0])
		var rx: float = float(ring[1])
		var rz: float = float(ring[2])
		var cx: float = float(ring[3]) if ring.size() > 3 else 0.0
		var cz: float = float(ring[4]) if ring.size() > 4 else 0.0
		var row: Array = []
		for j: int in range(sides):
			var a: float = TAU * float(j) / float(sides)
			row.append(Vector3(cx + cos(a) * rx, y, cz + sin(a) * rz))
		ring_pts.append(row)
	for i: int in range(rings.size() - 1):
		for j: int in range(sides):
			var k: int = (j + 1) % sides
			var b0: Vector3 = ring_pts[i][j]
			var b1: Vector3 = ring_pts[i][k]
			var t0: Vector3 = ring_pts[i + 1][j]
			var t1: Vector3 = ring_pts[i + 1][k]
			quad(b0, b1, t1, t0, col, glow)
	var top_row: Array = ring_pts[ring_pts.size() - 1]
	var top_c: Vector3 = Vector3.ZERO
	for p: Vector3 in top_row:
		top_c += p
	top_c /= float(sides)
	if cap_top:
		for j: int in range(sides):
			tri(top_c, top_row[j], top_row[(j + 1) % sides], tc, glow)
	if cap_bottom:
		var bot_row: Array = ring_pts[0]
		var bot_c: Vector3 = Vector3.ZERO
		for p: Vector3 in bot_row:
			bot_c += p
		bot_c /= float(sides)
		for j: int in range(sides):
			tri(bot_c, bot_row[(j + 1) % sides], bot_row[j], col, glow)


## Gable roof sitting on base_y. Ridge runs along X when ridge_x is true.
## centre is the middle of the wall-top rectangle. width spans X, depth spans Z.
func gable_roof(centre: Vector3, width: float, depth: float, height: float, overhang: float, ridge_x: bool, roof_col: Color, gable_col: Color, glow: float = 0.0) -> void:
	var w2: float = width * 0.5
	var d2: float = depth * 0.5
	var w: float = w2 + overhang
	var d: float = d2 + overhang
	if ridge_x:
		var a: Vector3 = centre + Vector3(-w, height, 0.0)
		var b: Vector3 = centre + Vector3(w, height, 0.0)
		var c: Vector3 = centre + Vector3(w, 0.0, d)
		var e: Vector3 = centre + Vector3(-w, 0.0, d)
		quad(a, b, c, e, roof_col, glow)
		var a2: Vector3 = centre + Vector3(w, height, 0.0)
		var b2: Vector3 = centre + Vector3(-w, height, 0.0)
		var c2: Vector3 = centre + Vector3(-w, 0.0, -d)
		var e2: Vector3 = centre + Vector3(w, 0.0, -d)
		quad(a2, b2, c2, e2, roof_col, glow)
		# gable ends at +X and -X
		tri(centre + Vector3(w2, height, 0.0), centre + Vector3(w2, 0.0, -d2), centre + Vector3(w2, 0.0, d2), gable_col, glow)
		tri(centre + Vector3(-w2, height, 0.0), centre + Vector3(-w2, 0.0, d2), centre + Vector3(-w2, 0.0, -d2), gable_col, glow)
	else:
		# Ridge runs along Z: half-span along X is w2, ridge half-length along Z is d2.
		var ex: float = w2 + overhang
		var ez: float = d2 + overhang
		var r0: Vector3 = centre + Vector3(0.0, height, ez)
		var r1: Vector3 = centre + Vector3(0.0, height, -ez)
		quad(r0, r1, centre + Vector3(ex, 0.0, -ez), centre + Vector3(ex, 0.0, ez), roof_col, glow)
		quad(r1, r0, centre + Vector3(-ex, 0.0, ez), centre + Vector3(-ex, 0.0, -ez), roof_col, glow)
		tri(centre + Vector3(0.0, height, d2), centre + Vector3(w2, 0.0, d2), centre + Vector3(-w2, 0.0, d2), gable_col, glow)
		tri(centre + Vector3(0.0, height, -d2), centre + Vector3(-w2, 0.0, -d2), centre + Vector3(w2, 0.0, -d2), gable_col, glow)


## Four-sided pyramid roof (square footprint of side width).
func pyramid_roof(centre: Vector3, width: float, height: float, overhang: float, roof_col: Color, glow: float = 0.0, sides: int = 4) -> void:
	var w: float = width * 0.5 + overhang
	var apex: Vector3 = centre + Vector3(0.0, height, 0.0)
	if sides == 4:
		var p0: Vector3 = centre + Vector3(-w, 0.0, -w)
		var p1: Vector3 = centre + Vector3(w, 0.0, -w)
		var p2: Vector3 = centre + Vector3(w, 0.0, w)
		var p3: Vector3 = centre + Vector3(-w, 0.0, w)
		tri(apex, p0, p1, roof_col, glow)
		tri(apex, p1, p2, roof_col, glow)
		tri(apex, p2, p3, roof_col, glow)
		tri(apex, p3, p0, roof_col, glow)
	else:
		for i: int in range(sides):
			var a0: float = TAU * float(i) / float(sides)
			var a1: float = TAU * float(i + 1) / float(sides)
			var q0: Vector3 = centre + Vector3(cos(a0) * w, 0.0, sin(a0) * w)
			var q1: Vector3 = centre + Vector3(cos(a1) * w, 0.0, sin(a1) * w)
			tri(apex, q0, q1, roof_col, glow)


## Horizontal ground quad (faces +Y) centred at centre with size w x d.
func ground_quad(centre: Vector3, w: float, d: float, col: Color, glow: float = 0.0) -> void:
	var x0: float = centre.x - w * 0.5
	var x1: float = centre.x + w * 0.5
	var z0: float = centre.z - d * 0.5
	var z1: float = centre.z + d * 0.5
	quad(Vector3(x0, centre.y, z0), Vector3(x1, centre.y, z0), Vector3(x1, centre.y, z1), Vector3(x0, centre.y, z1), col, glow)


## Horizontal disc (faces +Y), slightly raised for plazas and pads.
func disc(centre: Vector3, radius: float, sides: int, col: Color, glow: float = 0.0) -> void:
	sides = maxi(3, sides)
	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var p0: Vector3 = centre + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1: Vector3 = centre + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		tri(centre, p0, p1, col, glow)


## Thin ribbon quad on the ground from a to b with the given width.
func ground_strip(a: Vector3, b: Vector3, width: float, col: Color, glow: float = 0.0) -> void:
	var d: Vector3 = b - a
	d.y = 0.0
	if d.length_squared() < 1e-6:
		return
	d = d.normalized()
	var side: Vector3 = Vector3(-d.z, 0.0, d.x) * (width * 0.5)
	var p0: Vector3 = a - side
	var p1: Vector3 = a + side
	var p2: Vector3 = b + side
	var p3: Vector3 = b - side
	# Winding for +Y: cross(p2-p0, p1-p0) must point up.
	var n: Vector3 = (p2 - p0).cross(p1 - p0)
	if n.y < 0.0:
		quad(p1, p0, p3, p2, col, glow)
	else:
		quad(p0, p1, p2, p3, col, glow)


## Soft vertical glow column (used for selection beacons) as crossed quads.
func beacon(base: Vector3, width: float, height: float, col: Color, glow: float = 0.0) -> void:
	for k: int in range(2):
		var ang: float = float(k) * PI * 0.5
		var dx: float = cos(ang) * width * 0.5
		var dz: float = sin(ang) * width * 0.5
		var a: Vector3 = base + Vector3(-dx, 0.0, -dz)
		var b: Vector3 = base + Vector3(dx, 0.0, dz)
		var c: Vector3 = base + Vector3(dx, height, dz)
		var e: Vector3 = base + Vector3(-dx, height, -dz)
		quad(a, b, c, e, col, glow)
		quad(b, a, e, c, col, glow)


## Commits the accumulated triangles to a new ArrayMesh with one surface.
func commit(material: Material = null) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = uv2s
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if material != null:
		mesh.surface_set_material(0, material)
	return mesh
