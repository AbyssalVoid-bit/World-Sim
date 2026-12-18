class_name NatureKit3D
extends RefCounted
## Procedural vegetation and ground clutter meshes. Each builder returns one
## ArrayMesh ready for MultiMesh instancing; wind weight sits in UV2.x and the
## instance phase/tint comes from INSTANCE_CUSTOM in world_lit.gdshader.

const BARK: Color = Color(0.33, 0.23, 0.155)


static func _rng(seed_v: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	return rng


static func tree_mesh(kind: String, variant: int) -> ArrayMesh:
	match kind:
		"conifer":
			return _conifer(variant)
		"palm":
			return _palm(variant)
		"acacia":
			return _acacia(variant)
	return _broadleaf(variant)


## Low-detail stand-in used for distant trees (a few dozen triangles beside the
## full tree meshes). Same silhouette family, trunk colours, wind weight and
## vertex colours as the full mesh so the swap at the LOD distance is quiet.
static func tree_lod_mesh(kind: String) -> ArrayMesh:
	var k: MeshKit3D = MeshKit3D.new(false)
	match kind:
		"conifer":
			var dark: Color = Color(0.17, 0.34, 0.22)
			k.sway = 0.0
			k.cylinder(Vector3.ZERO, 0.36, 0.22, 1.1, 4, BARK.darkened(0.1))
			k.sway = 0.35
			k.cone(Vector3(0.0, 0.9, 0.0), 1.85, 2.5, 5, dark.darkened(0.06))
			k.sway = 0.75
			k.cone(Vector3(0.0, 2.2, 0.0), 1.25, 2.3, 5, dark)
			k.sway = 1.0
			k.cone(Vector3(0.0, 3.4, 0.0), 0.7, 1.9, 5, dark.lightened(0.12))
		"palm":
			var leaf: Color = Color(0.30, 0.52, 0.24)
			k.sway = 0.2
			k.tube(Vector3(0.0, 0.0, 0.0), 0.24, Vector3(0.5, 4.0, 0.15), 0.15, 4, Color(0.45, 0.35, 0.24))
			k.sway = 0.9
			k.sphere(Vector3(0.55, 4.25, 0.15), 1.55, leaf.darkened(0.08), 2, 5, Vector3(1.25, 0.3, 1.25), 0.0, false, leaf.lightened(0.12))
			k.sway = 0.8
			k.sphere(Vector3(0.15, 4.05, -0.4), 1.0, leaf.darkened(0.14), 2, 4, Vector3(1.1, 0.28, 1.1))
		"acacia":
			var olive: Color = Color(0.40, 0.46, 0.22)
			k.sway = 0.0
			k.tube(Vector3(0.0, 0.0, 0.0), 0.24, Vector3(0.2, 2.3, 0.0), 0.17, 4, BARK)
			k.sway = 0.8
			k.sphere(Vector3(0.25, 2.85, 0.0), 2.15, olive.darkened(0.08), 2, 6, Vector3(1.0, 0.34, 1.0), 0.0, false, olive.lightened(0.12))
		_:
			var green: Color = Color(0.30, 0.50, 0.22)
			k.sway = 0.0
			k.cylinder(Vector3.ZERO, 0.42, 0.28, 0.6, 4, BARK.darkened(0.1))
			k.tube(Vector3(0.0, 0.3, 0.0), 0.28, Vector3(0.1, 2.6, 0.0), 0.2, 4, BARK)
			k.sway = 0.8
			k.sphere(Vector3(0.1, 4.1, 0.0), 1.95, green.darkened(0.08), 2, 6, Vector3(1.0, 0.82, 1.0), 0.0, false, green.lightened(0.14))
			k.sway = 1.0
			k.sphere(Vector3(-0.6, 4.7, 0.3), 1.05, green.darkened(0.02), 2, 5, Vector3(1.0, 0.8, 1.0), 0.0, false, green.lightened(0.16))
	return k.commit()


static func _broadleaf(variant: int) -> ArrayMesh:
	var rng: RandomNumberGenerator = _rng(9001 + variant * 131)
	var k: MeshKit3D = MeshKit3D.new(false)
	var lean: float = rng.randf_range(-0.22, 0.22)
	var h: float = 2.5 + rng.randf_range(0.0, 0.5)
	# Root flare and trunk.
	k.sway = 0.0
	k.cylinder(Vector3.ZERO, 0.5, 0.3, 0.35, 6, BARK.darkened(0.1))
	k.tube(Vector3(0.0, 0.25, 0.0), 0.32, Vector3(lean, h, lean * 0.4), 0.2, 6, BARK)
	# Branches reaching into the canopy.
	k.sway = 0.4
	var tips: Array = []
	for i: int in range(3):
		var a: float = TAU * float(i) / 3.0 + rng.randf_range(-0.4, 0.4)
		var tip: Vector3 = Vector3(cos(a) * 0.95 + lean, h + 0.9 + rng.randf_range(-0.1, 0.35), sin(a) * 0.95 + lean * 0.4)
		k.tube(Vector3(lean * 0.6, h - 0.25, lean * 0.25), 0.17, tip, 0.08, 5, BARK.darkened(0.05))
		tips.append(tip)
	# Canopy: clustered faceted blobs, lit on top, darker beneath.
	var greens: Array = [Color(0.25, 0.44, 0.20), Color(0.31, 0.52, 0.23), Color(0.37, 0.58, 0.26), Color(0.22, 0.40, 0.19)]
	k.sway = 0.85
	var blobs: Array = []
	blobs.append([Vector3(lean, h + 1.55, lean * 0.4), 1.72 * rng.randf_range(0.92, 1.1)])
	for i: int in range(4):
		var a2: float = TAU * float(i) / 4.0 + rng.randf_range(-0.35, 0.35)
		var rr: float = rng.randf_range(0.95, 1.25)
		blobs.append([Vector3(lean + cos(a2) * 1.12, h + 1.05 + rng.randf_range(-0.25, 0.45), lean * 0.4 + sin(a2) * 1.12), rr])
	for i: int in range(blobs.size()):
		var b: Array = blobs[i]
		var bp: Vector3 = b[0]
		var br: float = float(b[1])
		var g: Color = greens[(i + variant) % greens.size()]
		k.sway = 0.7 + 0.1 * float(i)
		k.sphere(bp, br, g.darkened(0.12), 4, 7, Vector3(1.0, 0.86, 1.0), 0.0, false, g.lightened(0.14))
	# Sunlit crown tuft.
	k.sway = 1.0
	k.sphere(Vector3(lean * 1.1, h + 2.15, lean * 0.5), 0.95, greens[1].darkened(0.05), 3, 6, Vector3(1.0, 0.78, 1.0), 0.0, false, greens[2].lightened(0.12))
	return k.commit()


static func _conifer(variant: int) -> ArrayMesh:
	var rng: RandomNumberGenerator = _rng(4407 + variant * 97)
	var k: MeshKit3D = MeshKit3D.new(false)
	k.sway = 0.0
	k.cylinder(Vector3.ZERO, 0.42, 0.24, 0.4, 6, BARK.darkened(0.12))
	k.tube(Vector3(0.0, 0.3, 0.0), 0.25, Vector3(0.0, 2.2, 0.0), 0.16, 6, BARK.darkened(0.04))
	var dark: Color = Color(0.13, 0.28, 0.19)
	var mid: Color = Color(0.18, 0.35, 0.22)
	var light: Color = Color(0.25, 0.44, 0.27)
	var tiers: int = 5
	var base_y: float = 1.1
	var radius: float = 1.8 * rng.randf_range(0.94, 1.08)
	for i: int in range(tiers):
		var t: float = float(i) / float(tiers - 1)
		var r: float = radius * (1.0 - t * 0.78)
		var hgt: float = 2.15 - t * 0.45
		var col: Color = dark.lerp(mid, 0.25 + t * 0.4)
		k.sway = 0.2 + 0.75 * t
		k.cone(Vector3(0.0, base_y + float(i) * 1.0, 0.0), r, hgt, 7, col, 0.0)
		# A short lighter inner cone suggests lit needles on the upper side.
		if i >= 1:
			k.sway = 0.3 + 0.6 * t
			k.cone(Vector3(0.0, base_y + float(i) * 1.0 + hgt * 0.34, 0.0), r * 0.55, hgt * 0.78, 6, col.lerp(light, 0.45))
	return k.commit()


static func _palm(variant: int) -> ArrayMesh:
	var rng: RandomNumberGenerator = _rng(7703 + variant * 53)
	var k: MeshKit3D = MeshKit3D.new(false)
	var bend_x: float = rng.randf_range(0.5, 1.1)
	var bend_z: float = rng.randf_range(-0.35, 0.35)
	var trunk_col: Color = Color(0.47, 0.37, 0.25)
	k.sway = 0.0
	var segs: int = 5
	var top: Vector3 = Vector3.ZERO
	var prev: Vector3 = Vector3.ZERO
	for i: int in range(segs):
		var t: float = float(i + 1) / float(segs)
		top = Vector3(bend_x * t * t, 4.3 * t, bend_z * t * t)
		k.tube(prev, 0.3 - 0.11 * t, top, 0.3 - 0.11 * (t + 0.2), 6, trunk_col.darkened(0.08 * float(i % 2)))
		prev = top
	# Coconuts tucked under the crown.
	k.sphere(top + Vector3(0.28, -0.12, 0.1), 0.17, Color(0.32, 0.24, 0.14), 3, 5)
	k.sphere(top + Vector3(-0.2, -0.16, -0.2), 0.16, Color(0.3, 0.22, 0.13), 3, 5)
	# Fronds: bent, drooping double-sided ribbons.
	var frond_n: int = 8
	for i: int in range(frond_n):
		var a: float = TAU * float(i) / float(frond_n) + rng.randf_range(-0.18, 0.18)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		var length: float = rng.randf_range(2.3, 2.9)
		var g_col: Color = Color(0.27, 0.48, 0.23).lerp(Color(0.38, 0.58, 0.26), rng.randf())
		var p0: Vector3 = top + dir * 0.12
		var p1: Vector3 = top + dir * length * 0.45 + Vector3(0.0, 0.62, 0.0)
		var p2: Vector3 = top + dir * length + Vector3(0.0, -0.35, 0.0)
		var w0: float = 0.36
		var w1: float = 0.42
		k.sway = 0.7
		for s: float in [1.0, -1.0]:
			var s1: Vector3 = side * w0 * s
			var s2: Vector3 = side * w1 * s
			k.quad(p0 - s1 * 0.3, p0 + s1 * 0.3, p1 + s2, p1 - s2, g_col)
		k.sway = 1.0
		k.tri(p1 - side * w1, p1 + side * w1, p2 + Vector3(0.0, 0.35, 0.0), g_col.lightened(0.1))
		# Reverse faces so fronds show from below as well.
		k.sway = 0.75
		k.tri(p0 + side * 0.1, p0 - side * 0.1, p1, g_col.darkened(0.12))
		k.tri(p1, p2, p1 - side * w1 * 0.6, g_col.darkened(0.12))
	return k.commit()


static func _acacia(variant: int) -> ArrayMesh:
	var rng: RandomNumberGenerator = _rng(5519 + variant * 71)
	var k: MeshKit3D = MeshKit3D.new(false)
	var bark: Color = Color(0.3, 0.24, 0.18)
	k.sway = 0.0
	k.cylinder(Vector3.ZERO, 0.4, 0.24, 0.5, 6, bark.darkened(0.08))
	k.tube(Vector3(0.0, 0.4, 0.0), 0.24, Vector3(0.1, 2.2, -0.05), 0.18, 6, bark)
	k.sway = 0.35
	for i: int in range(3):
		var a: float = TAU * float(i) / 3.0 + rng.randf_range(-0.3, 0.3)
		var tip: Vector3 = Vector3(cos(a) * 1.15 + 0.1, 3.55 + rng.randf_range(-0.15, 0.2), sin(a) * 1.15)
		k.tube(Vector3(0.08, 2.0, -0.03), 0.15, tip, 0.07, 5, bark.darkened(0.03))
	# Flat umbrella crown.
	var g_dark: Color = Color(0.36, 0.43, 0.19)
	var g_light: Color = Color(0.52, 0.58, 0.27)
	k.sway = 0.9
	k.sphere(Vector3(0.1, 4.0, 0.0), 2.35, g_dark, 3, 8, Vector3(1.0, 0.34, 1.0), 0.0, false, g_light)
	for i: int in range(3):
		var a2: float = TAU * float(i) / 3.0 + 0.5
		k.sway = 0.85 + 0.05 * float(i)
		k.sphere(Vector3(cos(a2) * 1.35 + 0.1, 3.82, sin(a2) * 1.35), 1.3, g_dark.lightened(0.04), 3, 7, Vector3(1.0, 0.4, 1.0), 0.0, false, g_light.darkened(0.04))
	k.sway = 1.0
	k.sphere(Vector3(0.0, 4.35, 0.05), 1.25, g_dark, 3, 7, Vector3(1.0, 0.42, 1.0), 0.0, false, g_light.lightened(0.05))
	return k.commit()


static func bush_mesh(variant: int) -> ArrayMesh:
	var rng: RandomNumberGenerator = _rng(3301 + variant * 43)
	var k: MeshKit3D = MeshKit3D.new(false)
	var greens: Array = [Color(0.24, 0.40, 0.19), Color(0.30, 0.47, 0.22), Color(0.36, 0.52, 0.25), Color(0.44, 0.48, 0.22)]
	var g0: Color = greens[variant % greens.size()]
	k.sway = 0.35
	k.sphere(Vector3(0.0, 0.42, 0.0), 0.62, g0.darkened(0.12), 3, 6, Vector3(1.05, 0.85, 1.0), 0.0, false, g0.lightened(0.12))
	for i: int in range(2):
		var a: float = rng.randf_range(0.0, TAU)
		var rr: float = rng.randf_range(0.4, 0.55)
		k.sway = 0.5
		k.sphere(Vector3(cos(a) * 0.48, 0.32 + rng.randf_range(0.0, 0.14), sin(a) * 0.48), rr, g0.darkened(0.16), 3, 6, Vector3(1.0, 0.8, 1.0), 0.0, false, g0)
	return k.commit()


static func rock_mesh(variant: int) -> ArrayMesh:
	var rng: RandomNumberGenerator = _rng(2203 + variant * 59)
	var k: MeshKit3D = MeshKit3D.new(false)
	var base: Color = Color(0.45, 0.43, 0.40).lerp(Color(0.52, 0.48, 0.42), rng.randf())
	k.sway = 0.0
	var n: int = 1 + variant % 2
	for i: int in range(n):
		var off: Vector3 = Vector3(rng.randf_range(-0.45, 0.45) * float(i), 0.15, rng.randf_range(-0.45, 0.45) * float(i))
		var rad: float = rng.randf_range(0.55, 0.95) * (1.0 if i == 0 else 0.6)
		k.sphere(off, rad, base.darkened(0.14), 3, 5, Vector3(rng.randf_range(0.85, 1.3), rng.randf_range(0.6, 0.9), rng.randf_range(0.85, 1.25)), 0.0, false, base.lightened(0.12))
	return k.commit()


static func grass_mesh() -> ArrayMesh:
	var k: MeshKit3D = MeshKit3D.new(false)
	var rng: RandomNumberGenerator = _rng(1777)
	for i: int in range(6):
		var a: float = TAU * float(i) / 6.0 + rng.randf_range(-0.3, 0.3)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		var h: float = rng.randf_range(0.32, 0.58)
		var spread: float = rng.randf_range(0.16, 0.30)
		var base_c: Color = Color(0.22, 0.35, 0.16)
		var tip_c: Color = Color(0.44, 0.58, 0.26).lerp(Color(0.56, 0.60, 0.32), float(i % 3) / 2.0)
		var w: float = 0.035
		var b0: Vector3 = dir * 0.04 - side * w
		var b1: Vector3 = dir * 0.04 + side * w
		var mid0: Vector3 = dir * spread * 0.45 - side * w * 0.7 + Vector3(0.0, h * 0.58, 0.0)
		var mid1: Vector3 = dir * spread * 0.45 + side * w * 0.7 + Vector3(0.0, h * 0.58, 0.0)
		var tip: Vector3 = dir * spread + Vector3(0.0, h, 0.0)
		k.sway = 0.35
		k.tri(b0, b1, mid1, base_c)
		k.tri(b0, mid1, mid0, base_c)
		k.sway = 0.85
		k.tri(mid0, mid1, tip, tip_c)
		# Back face so grass is visible from every side.
		k.sway = 0.6
		k.tri(b1, b0, mid0, base_c.darkened(0.1))
		k.tri(b0, tip, mid1, tip_c.darkened(0.08))
	return k.commit()


static func flower_mesh(petal: Color) -> ArrayMesh:
	var k: MeshKit3D = MeshKit3D.new(false)
	var rng: RandomNumberGenerator = _rng(int(petal.r * 991.0) + 41)
	for i: int in range(3):
		var a: float = TAU * float(i) / 3.0 + 0.4
		var p: Vector3 = Vector3(cos(a) * 0.13, 0.0, sin(a) * 0.13)
		var h: float = rng.randf_range(0.26, 0.42)
		var stem_c: Color = Color(0.25, 0.42, 0.20)
		k.sway = 0.5
		k.quad(p + Vector3(-0.018, 0.0, 0.0), p + Vector3(0.018, 0.0, 0.0), p + Vector3(0.018, h, 0.0), p + Vector3(-0.018, h, 0.0), stem_c)
		k.quad(p + Vector3(0.018, 0.0, 0.0), p + Vector3(-0.018, 0.0, 0.0), p + Vector3(-0.018, h, 0.0), p + Vector3(0.018, h, 0.0), stem_c)
		k.sway = 0.9
		k.sphere(p + Vector3(0.0, h + 0.03, 0.0), 0.075, petal.darkened(0.08), 2, 5, Vector3(1.3, 0.6, 1.3), 0.0, false, petal.lightened(0.18))
	return k.commit()


static func wheat_mesh() -> ArrayMesh:
	var k: MeshKit3D = MeshKit3D.new(false)
	var rng: RandomNumberGenerator = _rng(8123)
	var stalk_c: Color = Color(0.62, 0.55, 0.26)
	var head_c: Color = Color(0.84, 0.71, 0.33)
	for i: int in range(4):
		var a: float = TAU * float(i) / 4.0 + rng.randf_range(-0.25, 0.25)
		var p: Vector3 = Vector3(cos(a) * 0.06, 0.0, sin(a) * 0.06)
		var h: float = rng.randf_range(0.72, 0.95)
		var lean: Vector3 = Vector3(cos(a) * 0.08, 0.0, sin(a) * 0.08)
		k.sway = 0.4
		k.quad(p + Vector3(-0.022, 0.0, 0.0), p + Vector3(0.022, 0.0, 0.0), p + lean + Vector3(0.022, h, 0.0), p + lean + Vector3(-0.022, h, 0.0), stalk_c.darkened(0.1))
		k.quad(p + Vector3(0.022, 0.0, 0.0), p + Vector3(-0.022, 0.0, 0.0), p + lean + Vector3(-0.022, h, 0.0), p + lean + Vector3(0.022, h, 0.0), stalk_c.darkened(0.1))
		k.sway = 0.85
		k.sphere(p + lean + Vector3(0.0, h + 0.06, 0.0), 0.075, head_c.darkened(0.1), 2, 5, Vector3(0.9, 2.1, 0.9), 0.0, false, head_c.lightened(0.15))
	return k.commit()


## Small torus-like ring model for 2D-style markers lifted into the world is
## not needed; selection highlights are built in WorldView3D.
static func lantern_mesh() -> ArrayMesh:
	var k: MeshKit3D = MeshKit3D.new(false)
	k.sway = 0.0
	k.tube(Vector3.ZERO, 0.05, Vector3(0.0, 2.1, 0.0), 0.04, 5, BARK)
	k.box(Vector3(0.0, 2.22, 0.0), Vector3(0.3, 0.36, 0.3), Color(1.0, 0.83, 0.5), 0.9)
	k.pyramid_roof(Vector3(0.0, 2.4, 0.0), 0.34, 0.22, 0.05, Color(0.2, 0.17, 0.15))
	return k.commit()
