class_name CharacterKit3D
extends RefCounted
## Procedural humans for the 3D world: eight body silhouettes with layered
## clothing, hair, hats, tools and anatomy. Geometry stores material slots and
## limb ids; colours come from a per-character palette strip, so 500 people with
## different skin, hair, garments and jobs cost one draw call per silhouette.
##
## Palette slots: 0 skin, 1 cloth primary, 2 cloth secondary, 3 hair,
## 4 accent (metal / gold / leather trim), 5 dark (boots, belts, eyes),
## 6 light cloth (apron, collar), 7 hat / hood.

const VARIANTS: Array[String] = ["tunic", "dress", "robe", "coat", "apron", "armor", "elder", "child"]
const HIP_Y: Dictionary = {"default": 0.9, "child": 0.58}
const SHOULDER_Y: Dictionary = {"default": 1.385, "child": 0.95}
## Head presets per body silhouette: [hair style, hat style, beard slot].
## Every person gets one of these deterministically (role, climate, seed), so
## a crowd mixes straw hats, caps, hoods, scarves, helmets, crowns, long and
## short hair, topknots, braids and beards instead of one cloned head per body.
const HEADS: Dictionary = {
	"tunic": [["short", "straw", -1], ["short", "cap", -1], ["short", "hood", -1], ["bald", "scarf", -1]],
	"dress": [["long", "scarf", -1], ["braid", "cap", -1], ["bun", "straw", -1], ["long", "hood", -1]],
	"robe": [["short", "scholar", -1], ["bald", "hood", 4], ["braid", "scarf", -1], ["topknot", "scholar", -1]],
	"coat": [["short", "merchant", -1], ["long", "cap", -1], ["short", "hood", 3], ["short", "crown", -1]],
	"apron": [["short", "cap", -1], ["short", "straw", -1], ["bald", "scarf", -1], ["short", "hood", -1]],
	"armor": [["short", "helmet", -1], ["short", "helmet", 3], ["bald", "helmet", -1]],
	"elder": [["bald", "hood", 3], ["short", "hood", 3], ["bald", "cap", 3], ["short", "scarf", 3]],
	"child": [["short", "cap", -1], ["short", "straw", -1], ["short", "scarf", -1]],
}
## Preferred head preset for cold regions (hoods, wraps) and hot regions (light
## headwear, bare heads, straw).
const HEADS_COLD: Dictionary = {"tunic": 2, "dress": 3, "robe": 1, "coat": 2, "apron": 3, "armor": 0, "elder": 1, "child": 2}
const HEADS_HOT: Dictionary = {"tunic": 3, "dress": 2, "robe": 2, "coat": 1, "apron": 2, "armor": 2, "elder": 2, "child": 1}


static func _s(slot: int, shade: float = 1.0, glow: float = 0.0) -> Color:
	return Color(float(slot) / 8.0, shade, glow, 1.0)


static func variant_index(variant: String) -> int:
	return maxi(0, VARIANTS.find(variant))


# ---------------------------------------------------------------- GEOMETRY --

static func head_count(variant: String) -> int:
	return (HEADS.get(variant, [["short", "straw", -1]]) as Array).size()


static func _head_style(variant: String, idx: int) -> Array:
	var arr: Array = HEADS.get(variant, [["short", "straw", -1]])
	return arr[posmod(idx, arr.size())]


static func build_variant(variant: String, head_idx: int = 0) -> ArrayMesh:
	var k: MeshKit3D = MeshKit3D.new(true)
	match variant:
		"dress":
			_dress(k, head_idx)
		"robe":
			_robe(k, false, head_idx)
		"coat":
			_coat(k, head_idx)
		"apron":
			_apron(k, head_idx)
		"armor":
			_armor(k, head_idx)
		"elder":
			_robe(k, true, head_idx)
		"child":
			_child(k, head_idx)
		_:
			_tunic(k, head_idx)
	return k.commit()


static func _legs(k: MeshKit3D, trouser_slot: int = 2, boot_slot: int = 5, metal: bool = false) -> void:
	for side: float in [-1.0, 1.0]:
		k.limb = 1.0 if side < 0.0 else 2.0
		k.sway = 0.0
		var hip: Vector3 = Vector3(side * 0.088, 0.91, 0.0)
		var knee: Vector3 = Vector3(side * 0.094, 0.48, 0.012)
		var ankle: Vector3 = Vector3(side * 0.096, 0.095, -0.004)
		k.sphere(hip, 0.086, _s(trouser_slot, 0.9), 2, 6)
		k.tube(hip, 0.084, knee, 0.068, 6, _s(trouser_slot, 0.94))
		k.sphere(knee, 0.07, _s(trouser_slot, 0.9), 2, 5)
		k.tube(knee, 0.064, ankle + Vector3(0.0, 0.04, 0.0), 0.052, 6, _s(trouser_slot, 0.88))
		if metal:
			k.tube(knee + Vector3(0.0, -0.02, 0.0), 0.072, ankle + Vector3(0.0, 0.09, 0.0), 0.06, 6, _s(4, 1.0, 0.0))
			k.sphere(knee + Vector3(0.0, 0.0, 0.04), 0.062, _s(4, 1.06), 2, 5, Vector3(1.0, 1.0, 0.75))
		# Boot and cuff.
		k.tube(ankle + Vector3(0.0, 0.05, 0.0), 0.062, Vector3(side * 0.096, 0.03, 0.0), 0.066, 6, _s(boot_slot, 0.95))
		k.cylinder(Vector3(side * 0.096, 0.24, ankle.z), 0.068, 0.062, 0.085, 6, _s(4 if not metal else 4, 0.95), 0.0, false)
		k.box(Vector3(side * 0.096, 0.052, 0.045), Vector3(0.105, 0.104, 0.26), _s(boot_slot, 1.0))
		k.box(Vector3(side * 0.096, 0.028, 0.15), Vector3(0.112, 0.056, 0.07), _s(5, 0.78))


static func _arms(k: MeshKit3D, sleeve_slot: int, long_sleeve: bool = true, wide: bool = false, bracer: bool = false, pauldron: bool = false, metal: bool = false) -> void:
	for side: float in [-1.0, 1.0]:
		k.limb = 3.0 if side < 0.0 else 4.0
		k.sway = 0.0
		var sh: Vector3 = Vector3(side * 0.205, 1.385, 0.0)
		var el: Vector3 = Vector3(side * 0.236, 1.105, 0.015)
		var wr: Vector3 = Vector3(side * 0.25, 0.845, 0.035)
		var wm: float = 1.22 if wide else 1.0
		k.sphere(sh, 0.076 * wm, _s(sleeve_slot, 0.93), 2, 6)
		k.tube(sh, 0.066 * wm, el, 0.058 * wm, 6, _s(sleeve_slot, 0.96))
		var fore_slot: int = sleeve_slot if long_sleeve else 0
		k.sphere(el, 0.058 * wm if long_sleeve else 0.056, _s(sleeve_slot if long_sleeve else 0, 0.92), 2, 5)
		k.tube(el, 0.056 * (wm * 1.05 if wide else 1.0), wr, 0.044 * (wm * 1.22 if wide else 1.0), 6, _s(fore_slot, 0.98 if fore_slot == 0 else 0.94))
		if long_sleeve and wide:
			k.cylinder(Vector3(wr.x, wr.y - 0.03, wr.z), 0.062, 0.056, 0.09, 6, _s(4, 0.9), 0.0, false)
		elif long_sleeve:
			k.cylinder(Vector3(wr.x, wr.y - 0.02, wr.z), 0.05, 0.047, 0.07, 6, _s(sleeve_slot, 0.86), 0.0, false)
		if bracer or metal:
			var mid: Vector3 = el.lerp(wr, 0.55)
			var bcol: Color = _s(4, 1.0) if metal else _s(5, 1.0)
			k.tube(el.lerp(wr, 0.25), 0.062, el.lerp(wr, 0.95), 0.052, 6, bcol)
		if pauldron:
			k.sphere(sh + Vector3(side * 0.025, 0.035, 0.0), 0.105, _s(4, 1.02), 3, 6, Vector3(1.05, 0.82, 1.0), 0.0, false, _s(4, 1.12))
			k.box(sh + Vector3(side * 0.02, -0.015, 0.0), Vector3(0.2, 0.055, 0.2), _s(5, 1.0))
		k.sphere(wr + Vector3(0.0, -0.058, 0.015), 0.05, _s(0, 0.95), 3, 6, Vector3(0.9, 1.08, 0.82), 0.0, true)
		k.sphere(wr + Vector3(-side * 0.02, -0.035, 0.05), 0.022, _s(0, 0.9), 2, 4)


static func _head(k: MeshKit3D, hair_style: String, hat_style: String, beard_slot: int = -1, head_scale: float = 1.0, head_y: float = 1.62) -> void:
	k.limb = 0.0
	k.sway = 0.0
	var neck_top: float = head_y - 0.07
	k.tube(Vector3(0.0, neck_top - 0.13, 0.0), 0.06, Vector3(0.0, neck_top + 0.04, 0.0), 0.052, 6, _s(0, 0.86))
	k.limb = 5.0
	var hs: float = head_scale
	var hy: float = head_y
	k.sphere(Vector3(0.0, hy, 0.0), 0.132 * hs, _s(0, 0.98), 5, 8, Vector3(0.94, 1.1, 1.0) * hs, 0.0, true, _s(0, 1.04))
	k.sphere(Vector3(0.0, hy - 0.055 * hs, 0.028 * hs), 0.085 * hs, _s(0, 0.93), 3, 6, Vector3(0.9, 0.82, 0.9), 0.0, true)
	k.sphere(Vector3(0.0, hy - 0.008 * hs, 0.132 * hs), 0.03 * hs, _s(0, 0.9), 2, 5, Vector3(0.85, 1.25, 1.1))
	for e: float in [-1.0, 1.0]:
		k.sphere(Vector3(e * 0.126 * hs, hy, 0.0), 0.032 * hs, _s(0, 0.9), 2, 5, Vector3(0.5, 1.0, 0.8))
		k.sphere(Vector3(e * 0.047 * hs, hy + 0.022 * hs, 0.114 * hs), 0.017 * hs, _s(5, 0.72), 2, 4, Vector3(1.0, 1.1, 0.6))
		k.box(Vector3(e * 0.05 * hs, hy + 0.052 * hs, 0.118 * hs), Vector3(0.046 * hs, 0.013 * hs, 0.02 * hs), _s(3, 0.82))
	# Hair cap sitting back from the brow.
	if hair_style != "bald":
		k.loft([[hy + 0.005 * hs, 0.140 * hs, 0.12 * hs, 0.0, -0.03 * hs], [hy + 0.08 * hs, 0.138 * hs, 0.127 * hs, 0.0, -0.028 * hs], [hy + 0.135 * hs, 0.112 * hs, 0.105 * hs, 0.0, -0.022 * hs], [hy + 0.175 * hs, 0.05 * hs, 0.05 * hs, 0.0, -0.012 * hs]], 8, _s(3, 0.95), 0.0, true)
	match hair_style:
		"bun":
			k.sphere(Vector3(0.0, hy + 0.085 * hs, -0.135 * hs), 0.062 * hs, _s(3, 0.92), 3, 6)
			k.box(Vector3(0.0, hy + 0.08 * hs, -0.095 * hs), Vector3(0.07, 0.02, 0.03), _s(4, 0.95))
		"long":
			k.loft([[hy - 0.38 * hs, 0.1 * hs, 0.036 * hs, 0.0, -0.13 * hs], [hy - 0.18 * hs, 0.135 * hs, 0.05 * hs, 0.0, -0.12 * hs], [hy + 0.0 * hs, 0.122 * hs, 0.05 * hs, 0.0, -0.1 * hs]], 7, _s(3, 0.9), 0.0, false)
		"topknot":
			k.sphere(Vector3(0.0, hy + 0.19 * hs, -0.02 * hs), 0.046 * hs, _s(3, 0.94), 3, 6)
			k.cylinder(Vector3(0.0, hy + 0.15 * hs, -0.02 * hs), 0.036 * hs, 0.04 * hs, 0.03 * hs, 6, _s(4, 0.95), 0.0, false)
		"braid":
			k.tube(Vector3(0.0, hy - 0.02 * hs, -0.115 * hs), 0.045 * hs, Vector3(0.05 * hs, hy - 0.36 * hs, -0.135 * hs), 0.026 * hs, 5, _s(3, 0.9))
			k.sphere(Vector3(0.055 * hs, hy - 0.39 * hs, -0.137 * hs), 0.03 * hs, _s(4, 0.95), 2, 5)
	if beard_slot >= 0:
		k.loft([[hy - 0.255 * hs, 0.05 * hs, 0.03 * hs, 0.0, 0.095 * hs], [hy - 0.15 * hs, 0.095 * hs, 0.052 * hs, 0.0, 0.092 * hs], [hy - 0.062 * hs, 0.08 * hs, 0.042 * hs, 0.0, 0.088 * hs]], 6, _s(beard_slot, 0.9), 0.0, false)
		k.box(Vector3(0.0, hy - 0.062 * hs, 0.126 * hs), Vector3(0.1 * hs, 0.022 * hs, 0.03 * hs), _s(beard_slot, 0.86))
	# Headwear.
	match hat_style:
		"straw":
			k.cylinder(Vector3(0.0, hy + 0.135 * hs, 0.0), 0.26 * hs, 0.275 * hs, 0.03 * hs, 10, _s(7, 1.0), 0.0, true, _s(7, 1.08))
			k.cylinder(Vector3(0.0, hy + 0.163 * hs, 0.0), 0.138 * hs, 0.108 * hs, 0.115 * hs, 9, _s(7, 0.95), 0.0, true, _s(7, 1.05))
			k.cylinder(Vector3(0.0, hy + 0.163 * hs, 0.0), 0.143 * hs, 0.14 * hs, 0.036 * hs, 9, _s(4, 0.92), 0.0, false)
		"cap":
			k.cylinder(Vector3(0.0, hy + 0.145 * hs, 0.0), 0.142 * hs, 0.132 * hs, 0.075 * hs, 8, _s(7, 0.95), 0.0, true, _s(7, 1.05))
			k.box(Vector3(0.0, hy + 0.155 * hs, 0.16 * hs), Vector3(0.19 * hs, 0.022 * hs, 0.11 * hs), _s(7, 0.85))
			k.sphere(Vector3(0.0, hy + 0.223 * hs, 0.0), 0.018 * hs, _s(4, 1.0), 2, 4)
		"scholar":
			k.cylinder(Vector3(0.0, hy + 0.145 * hs, 0.0), 0.146 * hs, 0.14 * hs, 0.08 * hs, 9, _s(5, 1.05), 0.0, true)
			k.box(Vector3(0.0, hy + 0.232 * hs, 0.0), Vector3(0.27 * hs, 0.024 * hs, 0.27 * hs), _s(5, 0.95))
			k.box(Vector3(0.085 * hs, hy + 0.215 * hs, 0.08 * hs), Vector3(0.022 * hs, 0.14 * hs, 0.022 * hs), _s(4, 1.0, 0.1))
		"merchant":
			k.cylinder(Vector3(0.0, hy + 0.135 * hs, 0.0), 0.265 * hs, 0.275 * hs, 0.028 * hs, 10, _s(5, 1.05), 0.0, true)
			k.cylinder(Vector3(0.0, hy + 0.155 * hs, 0.0), 0.132 * hs, 0.148 * hs, 0.175 * hs, 9, _s(5, 1.0), 0.0, true)
			k.cylinder(Vector3(0.0, hy + 0.158 * hs, 0.0), 0.14 * hs, 0.146 * hs, 0.04 * hs, 9, _s(4, 1.0, 0.08), 0.0, false)
			k.box(Vector3(0.15 * hs, hy + 0.25 * hs, -0.02 * hs), Vector3(0.03 * hs, 0.16 * hs, 0.12 * hs), _s(7, 1.1))
		"helmet":
			k.sphere(Vector3(0.0, hy + 0.035 * hs, 0.0), 0.155 * hs, _s(4, 1.0), 4, 8, Vector3(1.0, 0.9, 1.06) * hs, 0.0, false, _s(4, 1.12))
			k.cylinder(Vector3(0.0, hy + 0.02 * hs, 0.0), 0.158 * hs, 0.158 * hs, 0.03 * hs, 9, _s(4, 0.9), 0.0, false)
			k.box(Vector3(0.0, hy + 0.0, 0.148 * hs), Vector3(0.036 * hs, 0.115 * hs, 0.03 * hs), _s(4, 0.86))
			k.box(Vector3(0.0, hy + 0.19 * hs, 0.0), Vector3(0.032 * hs, 0.06 * hs, 0.25 * hs), _s(7, 1.05))
			k.box(Vector3(0.0, hy + 0.205 * hs, -0.075 * hs), Vector3(0.05 * hs, 0.075 * hs, 0.16 * hs), _s(7, 0.9))
		"hood":
			k.sphere(Vector3(0.0, hy + 0.045 * hs, -0.062 * hs), 0.156 * hs, _s(7, 0.96), 4, 8, Vector3(1.04, 1.06, 0.76) * hs, 0.0, false, _s(7, 1.04))
			k.loft([[hy - 0.3 * hs, 0.235 * hs, 0.15 * hs, 0.0, -0.055 * hs], [hy - 0.16 * hs, 0.185 * hs, 0.125 * hs, 0.0, -0.05 * hs], [hy + 0.02 * hs, 0.155 * hs, 0.12 * hs, 0.0, -0.045 * hs]], 8, _s(7, 0.9), 0.0, false)
		"scarf":
			k.sphere(Vector3(0.0, hy + 0.05 * hs, -0.04 * hs), 0.15 * hs, _s(7, 0.98), 4, 8, Vector3(1.04, 1.02, 0.88) * hs, 0.0, false, _s(7, 1.06))
			k.loft([[hy - 0.27 * hs, 0.17 * hs, 0.11 * hs, 0.0, -0.075 * hs], [hy - 0.1 * hs, 0.15 * hs, 0.1 * hs, 0.0, -0.075 * hs]], 7, _s(7, 0.9), 0.0, false)
		"crown":
			k.cylinder(Vector3(0.0, hy + 0.15 * hs, 0.0), 0.115 * hs, 0.122 * hs, 0.07 * hs, 8, _s(4, 1.05, 0.22), 0.0, false)
			for i: int in range(5):
				var a: float = TAU * float(i) / 5.0
				k.cone(Vector3(cos(a) * 0.116 * hs, hy + 0.215 * hs, sin(a) * 0.116 * hs), 0.03 * hs, 0.075 * hs, 4, _s(4, 1.1, 0.25))


static func _torso_loft(k: MeshKit3D, rings: Array, col: Color, sides: int = 8, shade_bottom: float = 0.9) -> void:
	k.loft(rings, sides, col, 0.0, true, false, _s(int(col.r * 8.0 + 0.5), 1.04))


static func _tunic(k: MeshKit3D, head_idx: int = 0) -> void:
	_legs(k, 2, 5)
	_arms(k, 1, false)
	k.limb = 0.0
	k.sway = 0.0
	# Tunic body with flared hem.
	k.loft([[0.7, 0.228, 0.158], [0.84, 0.2, 0.142], [0.99, 0.176, 0.124], [1.16, 0.198, 0.133], [1.33, 0.212, 0.135], [1.42, 0.115, 0.09]], 8, _s(1, 0.94), 0.0, true, false, _s(1, 1.03))
	k.loft([[0.66, 0.234, 0.163], [0.74, 0.225, 0.156]], 8, _s(2, 0.92), 0.0, false)
	# Belt and buckle.
	k.loft([[0.955, 0.186, 0.133], [1.02, 0.183, 0.131]], 8, _s(5, 1.05), 0.0, false)
	k.box(Vector3(0.0, 0.99, 0.138), Vector3(0.075, 0.07, 0.03), _s(4, 1.05, 0.08))
	# Collar, laces, pouch.
	k.box(Vector3(0.0, 1.35, 0.132), Vector3(0.12, 0.13, 0.03), _s(6, 0.95))
	k.box(Vector3(0.0, 1.24, 0.14), Vector3(0.03, 0.18, 0.02), _s(5, 1.0))
	k.sphere(Vector3(-0.2, 0.9, 0.045), 0.07, _s(4, 0.9), 3, 6, Vector3(0.8, 1.05, 0.6))
	var hd: Array = _head_style("tunic", head_idx)
	_head(k, str(hd[0]), str(hd[1]), int(hd[2]))


static func _dress(k: MeshKit3D, head_idx: int = 0) -> void:
	_legs(k, 6, 5)
	_arms(k, 1, true)
	k.limb = 0.0
	k.sway = 0.0
	k.loft([[0.93, 0.172, 0.122], [1.12, 0.188, 0.13], [1.32, 0.202, 0.132], [1.42, 0.115, 0.09]], 8, _s(1, 0.96), 0.0, true, false, _s(1, 1.04))
	# Full skirt with trim and sway weight.
	k.sway = 0.2
	k.loft([[0.2, 0.315, 0.255], [0.48, 0.262, 0.2], [0.78, 0.205, 0.15], [0.96, 0.17, 0.12]], 10, _s(1, 0.92), 0.0, false, false, _s(1, 0.97))
	k.sway = 0.3
	k.loft([[0.17, 0.322, 0.262], [0.27, 0.305, 0.248]], 10, _s(2, 0.9), 0.0, false)
	k.sway = 0.0
	# Sash and apron front.
	k.loft([[0.9, 0.182, 0.13], [0.985, 0.18, 0.128]], 8, _s(4, 0.95), 0.0, false)
	k.box(Vector3(0.0, 0.66, 0.205), Vector3(0.21, 0.5, 0.03), _s(6, 0.95))
	k.box(Vector3(0.0, 1.24, 0.132), Vector3(0.1, 0.15, 0.028), _s(6, 0.9))
	var hd: Array = _head_style("dress", head_idx)
	_head(k, str(hd[0]), str(hd[1]), int(hd[2]))


static func _robe(k: MeshKit3D, elder: bool, head_idx: int = 0) -> void:
	_legs(k, 2, 5)
	_arms(k, 1, true, true)
	k.limb = 0.0
	k.sway = 0.25
	k.loft([[0.12, 0.28, 0.215], [0.45, 0.245, 0.19], [0.82, 0.195, 0.145], [1.05, 0.178, 0.128], [1.3, 0.208, 0.137], [1.42, 0.115, 0.09]], 9, _s(1, 0.92), 0.0, true, false, _s(1, 1.02))
	k.sway = 0.3
	k.loft([[0.11, 0.286, 0.22], [0.2, 0.272, 0.21]], 9, _s(4, 0.9), 0.0, false)
	k.sway = 0.0
	# Rope belt, stole and medallion.
	k.loft([[0.97, 0.188, 0.136], [1.03, 0.186, 0.134]], 8, _s(4, 0.92), 0.0, false)
	k.box(Vector3(-0.055, 0.82, 0.155), Vector3(0.065, 1.0, 0.025), _s(4, 0.9))
	k.box(Vector3(0.055, 0.82, 0.155), Vector3(0.065, 1.0, 0.025), _s(4, 0.9))
	k.box(Vector3(0.0, 1.2, 0.146), Vector3(0.11, 0.15, 0.03), _s(4, 1.05, 0.12))
	if elder:
		# Cloak over the shoulders and a staff.
		k.sway = 0.3
		k.loft([[0.3, 0.33, 0.085, 0.0, -0.145], [0.72, 0.3, 0.08, 0.0, -0.15], [1.16, 0.262, 0.08, 0.0, -0.14], [1.38, 0.215, 0.07, 0.0, -0.105]], 8, _s(2, 0.92), 0.0, false)
		k.sway = 0.0
		k.limb = 0.0
		k.tube(Vector3(0.33, 0.0, 0.12), 0.028, Vector3(0.3, 1.5, 0.1), 0.036, 6, _s(5, 0.95))
		k.sphere(Vector3(0.3, 1.5, 0.1), 0.055, _s(4, 1.0, 0.12), 3, 6)
		var hd_e: Array = _head_style("elder", head_idx)
		_head(k, str(hd_e[0]), str(hd_e[1]), int(hd_e[2]))
	else:
		var hd_r: Array = _head_style("robe", head_idx)
		_head(k, str(hd_r[0]), str(hd_r[1]), int(hd_r[2]))


static func _coat(k: MeshKit3D, head_idx: int = 0) -> void:
	_legs(k, 2, 5)
	_arms(k, 1, true)
	k.limb = 0.0
	k.sway = 0.0
	k.loft([[0.86, 0.21, 0.15], [1.0, 0.178, 0.126], [1.16, 0.2, 0.135], [1.33, 0.216, 0.137], [1.42, 0.115, 0.09]], 8, _s(1, 0.95), 0.0, true, false, _s(1, 1.04))
	# Long coat skirt with a trimmed front opening.
	k.sway = 0.18
	k.loft([[0.46, 0.262, 0.19], [0.7, 0.228, 0.16], [0.9, 0.195, 0.135]], 9, _s(1, 0.9), 0.0, false)
	k.sway = 0.0
	k.box(Vector3(0.0, 0.67, 0.172), Vector3(0.075, 0.58, 0.03), _s(4, 0.95))
	k.loft([[0.93, 0.19, 0.136], [1.0, 0.188, 0.134]], 8, _s(5, 1.06), 0.0, false)
	k.box(Vector3(0.0, 0.965, 0.142), Vector3(0.085, 0.075, 0.035), _s(4, 1.08, 0.14))
	# Lapels, collar, buttons.
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 0.075, 1.3, 0.138), Vector3(0.075, 0.23, 0.03), _s(6, 0.96))
		k.box(Vector3(sx * 0.1, 1.44, 0.02), Vector3(0.07, 0.13, 0.1), _s(1, 1.05))
	for i: int in range(3):
		k.sphere(Vector3(0.05, 1.12 + 0.075 * float(i), 0.14), 0.018, _s(4, 1.1, 0.16), 2, 4)
	# Cloak hanging from the shoulders and a satchel.
	k.sway = 0.3
	k.loft([[0.42, 0.315, 0.07, 0.0, -0.15], [0.85, 0.29, 0.078, 0.0, -0.155], [1.25, 0.265, 0.08, 0.0, -0.145], [1.4, 0.215, 0.07, 0.0, -0.108]], 8, _s(2, 0.9), 0.0, false)
	k.sway = 0.0
	k.box(Vector3(0.225, 0.88, 0.04), Vector3(0.11, 0.19, 0.21), _s(5, 1.05))
	k.box(Vector3(0.225, 0.965, 0.04), Vector3(0.12, 0.045, 0.22), _s(4, 0.95))
	var hd: Array = _head_style("coat", head_idx)
	_head(k, str(hd[0]), str(hd[1]), int(hd[2]))


static func _apron(k: MeshKit3D, head_idx: int = 0) -> void:
	_legs(k, 2, 5)
	_arms(k, 1, false)
	k.limb = 0.0
	k.sway = 0.0
	k.loft([[0.72, 0.214, 0.148], [0.9, 0.192, 0.136], [1.06, 0.182, 0.128], [1.24, 0.202, 0.135], [1.36, 0.212, 0.135], [1.42, 0.115, 0.09]], 8, _s(2, 0.95), 0.0, true, false, _s(2, 1.03))
	# Light work apron: bib, skirt and neck straps.
	k.box(Vector3(0.0, 1.2, 0.14), Vector3(0.25, 0.38, 0.032), _s(6, 0.96))
	k.box(Vector3(0.0, 0.8, 0.142), Vector3(0.3, 0.46, 0.036), _s(6, 0.92))
	k.box(Vector3(0.0, 0.585, 0.152), Vector3(0.31, 0.04, 0.04), _s(4, 0.9))
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 0.085, 1.36, 0.118), Vector3(0.036, 0.16, 0.024), _s(4, 0.92))
	k.loft([[0.99, 0.19, 0.135], [1.05, 0.188, 0.133]], 8, _s(5, 1.05), 0.0, false)
	k.box(Vector3(0.0, 1.02, 0.14), Vector3(0.07, 0.065, 0.03), _s(4, 1.05))
	# Pocket with a tool handle.
	k.box(Vector3(0.07, 0.82, 0.165), Vector3(0.11, 0.11, 0.02), _s(6, 0.85))
	k.tube(Vector3(0.07, 0.86, 0.168), 0.016, Vector3(0.075, 1.0, 0.168), 0.02, 5, _s(5, 0.9))
	var hd: Array = _head_style("apron", head_idx)
	_head(k, str(hd[0]), str(hd[1]), int(hd[2]))


static func _armor(k: MeshKit3D, head_idx: int = 0) -> void:
	_legs(k, 2, 5, true)
	_arms(k, 4, false, false, false, true, true)
	k.limb = 0.0
	k.sway = 0.0
	# Cuirass, belt and tabard.
	k.loft([[0.9, 0.195, 0.138], [1.05, 0.186, 0.134], [1.24, 0.218, 0.147], [1.37, 0.224, 0.142], [1.43, 0.12, 0.092]], 8, _s(4, 1.0), 0.0, true, false, _s(4, 1.1))
	k.loft([[0.93, 0.204, 0.146], [1.0, 0.2, 0.142]], 8, _s(5, 1.06), 0.0, false)
	k.box(Vector3(0.0, 0.965, 0.15), Vector3(0.085, 0.075, 0.03), _s(4, 1.1, 0.14))
	k.box(Vector3(0.0, 0.82, 0.15), Vector3(0.13, 0.86, 0.028), _s(1, 0.95))
	k.box(Vector3(0.0, 0.82, -0.148), Vector3(0.14, 0.78, 0.028), _s(1, 0.9))
	k.box(Vector3(0.0, 1.25, 0.152), Vector3(0.1, 0.12, 0.03), _s(4, 1.08, 0.12))
	# Armour skirt (tassets).
	for sx2: float in [-1.0, -0.36, 0.36, 1.0]:
		k.box(Vector3(sx2 * 0.155, 0.8, 0.132 if absf(sx2) < 0.5 else 0.0), Vector3(0.12, 0.25, 0.036 if absf(sx2) < 0.5 else 0.24), _s(4, 0.92))
	# Spear held upright at the right side.
	k.tube(Vector3(0.34, 0.0, 0.06), 0.026, Vector3(0.33, 1.86, 0.05), 0.024, 6, _s(5, 0.95))
	k.cone(Vector3(0.33, 1.86, 0.05), 0.055, 0.28, 4, _s(4, 1.08, 0.1))
	var hd: Array = _head_style("armor", head_idx)
	_head(k, str(hd[0]), str(hd[1]), int(hd[2]))


static func _child(k: MeshKit3D, head_idx: int = 0) -> void:
	# Shorter limbs and a larger head; hip and shoulder pivots match the material.
	for side: float in [-1.0, 1.0]:
		k.limb = 1.0 if side < 0.0 else 2.0
		k.sway = 0.0
		var hip: Vector3 = Vector3(side * 0.06, 0.58, 0.0)
		var knee: Vector3 = Vector3(side * 0.064, 0.31, 0.008)
		var ankle: Vector3 = Vector3(side * 0.066, 0.06, -0.004)
		k.sphere(hip, 0.062, _s(2, 0.9), 2, 5)
		k.tube(hip, 0.06, knee, 0.05, 6, _s(2, 0.94))
		k.tube(knee, 0.047, ankle + Vector3(0.0, 0.02, 0.0), 0.04, 6, _s(2, 0.9))
		k.box(Vector3(side * 0.066, 0.036, 0.032), Vector3(0.08, 0.072, 0.17), _s(5, 1.0))
	for side: float in [-1.0, 1.0]:
		k.limb = 3.0 if side < 0.0 else 4.0
		k.sway = 0.0
		var sh: Vector3 = Vector3(side * 0.128, 0.95, 0.0)
		var el: Vector3 = Vector3(side * 0.15, 0.76, 0.01)
		var wr: Vector3 = Vector3(side * 0.16, 0.59, 0.02)
		k.sphere(sh, 0.052, _s(1, 0.93), 2, 5)
		k.tube(sh, 0.046, el, 0.042, 6, _s(1, 0.96))
		k.tube(el, 0.04, wr, 0.033, 6, _s(1, 0.94))
		k.sphere(wr + Vector3(0.0, -0.035, 0.01), 0.036, _s(0, 0.95), 2, 5)
	k.limb = 0.0
	k.loft([[0.42, 0.158, 0.11], [0.58, 0.14, 0.1], [0.76, 0.135, 0.096], [0.9, 0.146, 0.1], [0.98, 0.085, 0.068]], 8, _s(1, 0.95), 0.0, true, false, _s(1, 1.04))
	k.loft([[0.39, 0.162, 0.114], [0.45, 0.158, 0.11]], 8, _s(2, 0.92), 0.0, false)
	k.loft([[0.56, 0.146, 0.105], [0.6, 0.145, 0.104]], 8, _s(4, 0.92), 0.0, false)
	k.box(Vector3(0.0, 0.9, 0.088), Vector3(0.08, 0.09, 0.024), _s(6, 0.95))
	var hd: Array = _head_style("child", head_idx)
	_head(k, str(hd[0]), str(hd[1]), int(hd[2]), 1.3, 1.17)


# ---------------------------------------------------------------- PALETTES --

static func _pick(rng: RandomNumberGenerator, arr: Array) -> Variant:
	return arr[rng.randi_range(0, arr.size() - 1)]


## Deterministic appearance for a citizen. Returns the variant name and the
## eight palette colours used by the character shader.
static func appearance(cit: Dictionary, civ: CivilizationState, region: RegionState) -> Dictionary:
	var look: int = int(cit.get("look", 1))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = look * 7919 + 17
	var age: int = int(cit.get("age", 30))
	var job: String = str(cit.get("occupation", "")).to_lower()
	var cls: String = str(cit.get("class_id", "")).to_lower()
	var accent: Color = Color(str(civ.color_hex)) if civ != null and Color.html_is_valid(str(civ.color_hex)) else Color(0.79, 0.64, 0.36)
	var culture_bias: float = float(absi(str(civ.culture_id).hash() % 1000)) / 1000.0 if civ != null else 0.5
	var is_cold: bool = region != null and region.temperature < 6.0
	var is_hot: bool = region != null and region.temperature > 23.0
	var role: String = "villager"
	if age < 16:
		role = "child"
	elif _has(job, ["king", "queen", "emperor", "empress", "ruler", "governor", "lord", "lady", "monarch", "chieftain", "prince", "princess"]) or cls in ["royalty", "rulers", "nobles"]:
		role = "ruler"
	elif _has(job, ["soldier", "guard", "captain", "officer", "knight", "sergeant", "general", "watchman", "militia", "archer", "warrior"]) or cls == "soldiers":
		role = "soldier"
	elif _has(job, ["noble", "patrician", "landowner", "magnate", "courtier"]) or cls == "nobles" or (cls == "landowners" and rng.randf() < 0.55):
		role = "noble"
	elif _has(job, ["merchant", "trader", "shopkeeper", "banker", "factor", "broker", "caravan"]) or cls == "merchants":
		role = "merchant"
	elif _has(job, ["priest", "cleric", "monk", "nun", "bishop", "abbot", "preacher", "oracle", "shrine", "temple", "imam", "rabbi"]) or cls in ["clergy", "priests"]:
		role = "clergy"
	elif _has(job, ["scholar", "scribe", "teacher", "sage", "tutor", "student", "librarian", "astronomer", "engineer", "healer", "herbalist", "physician"]) or cls in ["scholars", "scribes"]:
		role = "scholar"
	elif _has(job, ["smith", "baker", "carpenter", "weaver", "potter", "mason", "tailor", "brewer", "artisan", "craftsman", "craftswoman", "tanner", "butcher", "miller", "cooper", "dyer", "joiner", "wheelwright", "builder"]) or cls == "artisans":
		role = "artisan"
	elif _has(job, ["farmer", "farmhand", "plough", "herder", "shepherd", "peasant", "grower", "vine", "harvest"]) or cls == "farmers":
		role = "farmer"
	elif _has(job, ["laborer", "labourer", "miner", "porter", "digger", "navvy", "water carrier", "woodcutter", "fisher"]) or cls == "laborers":
		role = "laborer"
	elif _has(job, ["scholar", "priest", "merchant", "noble", "soldier", "artisan", "farmer", "laborer"]):
		pass
	# --- Variant -----------------------------------------------------------
	var variant: String = "tunic"
	if role == "child":
		variant = "child"
	elif role == "ruler":
		variant = "coat"
	elif role == "soldier":
		variant = "armor"
	elif role in ["noble", "merchant"]:
		variant = "coat" if rng.randf() < (0.85 if role == "noble" else 0.62) else "tunic"
	elif role in ["clergy", "scholar"]:
		variant = "robe" if (role == "clergy" or rng.randf() < 0.7) else "coat"
	elif role == "artisan":
		variant = "apron" if rng.randf() < 0.66 else "tunic"
	elif role == "farmer":
		variant = "dress" if look % 5 == 0 else "tunic"
	elif role == "laborer":
		variant = "dress" if look % 7 == 0 else ("apron" if look % 5 == 1 else "tunic")
	else:
		var roll: int = look % 6
		variant = "dress" if roll == 0 else ("apron" if roll == 1 else ("coat" if roll == 2 and rng.randf() < 0.25 else "tunic"))
	if age >= 60 and role != "ruler" and role != "soldier" and variant != "child":
		if rng.randf() < 0.5:
			variant = "elder"
	# --- Colours -----------------------------------------------------------
	var skin_tones: Array = [Color(0.96, 0.80, 0.68), Color(0.90, 0.72, 0.58), Color(0.82, 0.63, 0.48), Color(0.72, 0.53, 0.38), Color(0.58, 0.41, 0.29), Color(0.45, 0.31, 0.23)]
	var skin: Color = skin_tones[int(absf(float(look) * 3.17 + culture_bias * 2.0)) % skin_tones.size()]
	skin = skin.lerp(skin_tones[(skin_tones.find(skin) + 1 + look % 2) % skin_tones.size()], 0.25)
	var hair_list: Array = [Color(0.10, 0.08, 0.07), Color(0.20, 0.13, 0.085), Color(0.33, 0.22, 0.12), Color(0.46, 0.24, 0.12), Color(0.70, 0.56, 0.34), Color(0.56, 0.24, 0.12)]
	var hair: Color = hair_list[int(absf(float(look) * 1.71 + culture_bias * 5.0)) % hair_list.size()]
	var hair_lean: float = rng.randf()
	if age >= 58:
		if hair_lean < 0.55:
			hair = Color(0.66, 0.66, 0.65) if hair_lean < 0.32 else Color(0.85, 0.85, 0.82)
		elif hair_lean < 0.75:
			hair = hair.lerp(Color(0.7, 0.7, 0.68), 0.55)
	elif age < 18:
		hair = hair.lightened(0.06)
	var primary: Color = Color(0.45, 0.4, 0.3)
	var secondary: Color = Color(0.3, 0.27, 0.22)
	var accent_col: Color = Color(0.45, 0.32, 0.2)
	var hat_col: Color = Color(0.8, 0.7, 0.45)
	var light_col: Color = Color(0.88, 0.85, 0.78)
	match role:
		"farmer":
			primary = _pick(rng, [Color(0.43, 0.47, 0.26), Color(0.52, 0.41, 0.25), Color(0.36, 0.43, 0.31), Color(0.56, 0.49, 0.33), Color(0.46, 0.35, 0.27)])
			secondary = _pick(rng, [Color(0.36, 0.3, 0.2), Color(0.42, 0.38, 0.28), Color(0.3, 0.3, 0.24)])
			accent_col = Color(0.44, 0.32, 0.2)
			hat_col = Color(0.84, 0.72, 0.42)
		"laborer":
			primary = _pick(rng, [Color(0.41, 0.35, 0.28), Color(0.45, 0.43, 0.39), Color(0.37, 0.33, 0.29), Color(0.49, 0.41, 0.31)])
			secondary = Color(0.3, 0.27, 0.24)
			accent_col = Color(0.36, 0.28, 0.2)
			hat_col = Color(0.6, 0.5, 0.36)
		"artisan":
			primary = _pick(rng, [Color(0.56, 0.31, 0.23), Color(0.34, 0.42, 0.5), Color(0.5, 0.44, 0.25), Color(0.42, 0.46, 0.31), Color(0.53, 0.37, 0.44)])
			secondary = primary.lerp(Color(0.42, 0.38, 0.34), 0.5).darkened(0.2)
			accent_col = Color(0.68, 0.52, 0.3) if rng.randf() < 0.5 else Color(0.42, 0.3, 0.19)
			hat_col = primary.lerp(Color(0.7, 0.6, 0.42), 0.4)
			light_col = Color(0.9, 0.87, 0.8)
		"merchant":
			primary = accent.lerp(_pick(rng, [Color(0.34, 0.22, 0.38), Color(0.2, 0.36, 0.42), Color(0.52, 0.22, 0.22), Color(0.24, 0.38, 0.28)]), 0.5).lerp(Color(0.55, 0.3, 0.3), 0.1)
			secondary = primary.darkened(0.32).lerp(Color(0.24, 0.24, 0.28), 0.35)
			accent_col = Color(0.84, 0.68, 0.34)
			hat_col = Color(0.2, 0.18, 0.2)
		"noble":
			primary = accent.lerp(_pick(rng, [Color(0.48, 0.18, 0.24), Color(0.26, 0.22, 0.48), Color(0.18, 0.4, 0.36), Color(0.5, 0.34, 0.14)]), 0.42).lightened(0.03)
			secondary = primary.darkened(0.36).lerp(Color(0.2, 0.18, 0.24), 0.4)
			accent_col = Color(0.92, 0.76, 0.36)
			hat_col = Color(0.2, 0.18, 0.2)
			light_col = Color(0.93, 0.9, 0.84)
		"ruler":
			primary = accent.lerp(_pick(rng, [Color(0.5, 0.16, 0.2), Color(0.24, 0.2, 0.52), Color(0.16, 0.38, 0.4)]), 0.35).lightened(0.05)
			secondary = Color(0.24, 0.2, 0.26)
			accent_col = Color(0.95, 0.79, 0.36)
			hat_col = primary
			light_col = Color(0.95, 0.93, 0.88)
		"soldier":
			primary = accent.lerp(Color(0.6, 0.2, 0.2), 0.2)
			secondary = Color(0.28, 0.28, 0.3)
			accent_col = Color(0.62, 0.65, 0.7)
			hat_col = accent.lightened(0.1)
		"clergy":
			primary = _pick(rng, [Color(0.24, 0.26, 0.34), Color(0.32, 0.29, 0.25), Color(0.36, 0.25, 0.25), Color(0.24, 0.35, 0.31)]).lerp(accent.darkened(0.2), 0.25)
			secondary = primary.darkened(0.3)
			accent_col = Color(0.74, 0.62, 0.36)
			hat_col = primary.darkened(0.12)
			light_col = Color(0.92, 0.9, 0.84)
		"scholar":
			primary = _pick(rng, [Color(0.24, 0.3, 0.4), Color(0.34, 0.3, 0.26), Color(0.3, 0.26, 0.36), Color(0.26, 0.36, 0.32)]).lerp(accent.darkened(0.15), 0.2)
			secondary = primary.darkened(0.28)
			accent_col = Color(0.66, 0.56, 0.38)
			hat_col = Color(0.2, 0.18, 0.2)
		"child":
			var base_child: Array = [Color(0.62, 0.44, 0.32), Color(0.42, 0.52, 0.62), Color(0.56, 0.6, 0.36), Color(0.72, 0.5, 0.42), Color(0.56, 0.48, 0.66)]
			primary = (base_child[rng.randi_range(0, base_child.size() - 1)] as Color).lerp(accent, 0.22).lightened(0.06)
			secondary = Color(0.36, 0.34, 0.34)
			accent_col = Color(0.62, 0.48, 0.3)
			hat_col = primary.lightened(0.1)
		_:
			primary = accent.lerp(_pick(rng, [Color(0.46, 0.4, 0.3), Color(0.36, 0.44, 0.34), Color(0.5, 0.38, 0.3), Color(0.38, 0.38, 0.44)]), 0.35)
			secondary = _pick(rng, [Color(0.36, 0.3, 0.24), Color(0.3, 0.32, 0.32), Color(0.4, 0.34, 0.26)])
			accent_col = Color(0.5, 0.38, 0.24)
			hat_col = primary.lerp(Color(0.8, 0.7, 0.45), 0.4)
	# Culture palette and faith accent give each realm its own visible dress.
	if civ != null:
		var ident: Dictionary = civ.culture_identity
		if ident.is_empty():
			ident = CultureSim.ensure_identity(civ)
		var pal_v: Variant = ident.get("clothing_palette", [])
		if typeof(pal_v) == TYPE_ARRAY and not (pal_v as Array).is_empty():
			var pal: Array = pal_v
			var phex: String = str(pal[(look + role.hash()) % pal.size()] if (look + role.hash()) % pal.size() >= 0 else pal[0])
			if Color.html_is_valid(phex):
				var pcol: Color = Color(phex)
				primary = primary.lerp(pcol, 0.42)
				secondary = secondary.lerp(pcol.darkened(0.28), 0.25)
		var fhex: String = str(ident.get("faith_color", ""))
		if fhex != "" and Color.html_is_valid(fhex):
			accent_col = accent_col.lerp(Color(fhex), 0.35)
	# Cloth variation, climate adaptation, wealth polish.
	var jitter: float = rng.randf_range(-0.05, 0.05)
	primary = Color(clampf(primary.r + jitter, 0.04, 0.96), clampf(primary.g + jitter * 0.8, 0.04, 0.96), clampf(primary.b + jitter * 0.6, 0.04, 0.96))
	if is_hot:
		primary = primary.lightened(0.08)
		light_col = light_col.lerp(Color(0.94, 0.9, 0.8), 0.3)
	if is_cold:
		primary = primary.darkened(0.07)
		secondary = secondary.lerp(Color(0.3, 0.26, 0.24), 0.25)
	# Hair colour guard for grey roles.
	if variant == "elder" and hair.get_luminance() < 0.4:
		hair = Color(0.72, 0.72, 0.7)
	# Head preset: role first, then climate, otherwise a seeded pick.
	var head: int = rng.randi_range(0, head_count(variant) - 1)
	if role == "ruler" and variant == "coat":
		head = 3
	elif is_cold:
		head = int(HEADS_COLD.get(variant, head))
	elif is_hot:
		head = int(HEADS_HOT.get(variant, head))
	elif variant == "coat" and role == "noble":
		head = 0 if head == 3 else head
	var cols: Array = [skin, primary, secondary, hair, accent_col, Color(0.16, 0.12, 0.1), light_col, hat_col]
	return {"variant": variant, "colors": cols, "role": role, "head": head}


static func _has(text: String, keys: Array) -> bool:
	for k: Variant in keys:
		if text.contains(str(k)):
			return true
	return false


## Packs per-character palettes into one RGBA strip texture (8 texels each).
static func build_palette_texture(palettes: Array) -> ImageTexture:
	var count: int = maxi(1, palettes.size())
	var width: int = 4096
	var img: Image = Image.create(width, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 0.5, 1.0))
	for i: int in range(mini(palettes.size(), 512)):
		var cols: Array = palettes[i]
		for s: int in range(8):
			var c: Color = cols[s] if s < cols.size() else Color(0.5, 0.5, 0.5)
			img.set_pixel(i * 8 + s, 0, c)
	return ImageTexture.create_from_image(img)
