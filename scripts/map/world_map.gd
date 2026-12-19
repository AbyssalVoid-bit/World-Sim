class_name WorldMap
extends Control
## Living, hand-painted world map. Organic coastlines, textured biomes, forests,
## mountains, flowing rivers, farm fields, roads, bridges, detailed settlements
## that grow with population, animated citizens, caravans, boats and weather.
## Twelve thematic layers, smooth pan/zoom, follow camera, hover tooltips and
## click selection for regions, settlements, buildings and individual citizens.

signal region_clicked(rid: int)
signal settlement_clicked(sid: int)
signal army_clicked(aid: int)
signal battle_clicked(bid: int)
signal revolt_clicked(rvid: int)
signal citizen_clicked(sid: int, cid: int)
signal building_clicked(sid: int, bid: String)
signal follow_cancelled

const R: float = 16.0
const SQ3: float = 1.7320508
const BIOME_COLORS: Dictionary = {
	"grassland": "#7fa356", "temperate_forest": "#3f7147", "taiga": "#46695c",
	"tundra": "#98a79e", "desert": "#d8b97a", "savanna": "#b3a154",
	"mediterranean": "#93a55b", "tropical_rainforest": "#2f7a56",
	"wetland": "#56877a", "mountains": "#8b8c92"
}
const RESOURCE_COLORS: Dictionary = {
	"stone": "#bcc4cc", "clay": "#c97f58", "iron_ore": "#8297c2",
	"copper_ore": "#dc8650", "coal": "#454b55"
}
const ANOMALY_COLORS: Dictionary = {
	"drought": "#f0a03c", "flood": "#4aa3d9", "storm": "#a4b2d4", "wildfire": "#e4572e", "blight": "#b58cd9"
}
const OCEAN_DEEP: Color = Color("#0d2a38")
const OCEAN_SHALLOW: Color = Color("#226072")
const LAKE_COLOR: Color = Color("#3a8ea1")
const SAND_COLOR: Color = Color("#dcc48c")
const SOCIETY_COLORS: Dictionary = {
	"tribal": "#c98d5b", "feudal": "#a66b5a", "clan": "#b58a58",
	"merchant_republic": "#d9b24c", "agricultural": "#8fb45e", "nomadic": "#c7ae6f",
	"industrial": "#8d96a3", "centralized_empire": "#b98255", "federation": "#6fae9e",
	"theocratic": "#d8c37e", "democratic": "#76a9d1", "aristocratic": "#9a7ab5",
	"chiefdom": "#c98f5e", "monarchy": "#b98255", "republic": "#76a9d1", "city_state": "#d8a85c",
	"confederation": "#6fae9e",
	"monarchical": "#b98255"
}
const RELIGION_PALETTE: Array[String] = ["#e7ce8a", "#82c4c9", "#d99a8a", "#b7a3df", "#9fd08a", "#e0b46f", "#dba8c4", "#8fb0e0"]

var world: WorldState = null
var layer: String = "political"
var selected: Dictionary = {"type": "world", "id": -1}
var interactive: bool = true
var zoom: float = 1.0
var fit_zoom: float = 1.0
var pan: Vector2 = Vector2.ZERO
var chrome: Rect2 = Rect2(156, 74, 404, 42)
var quality: String = "high"
var show_citizens: bool = true
var show_weather: bool = true
var reduced_motion: bool = false
var _pressing: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _last_mouse: Vector2 = Vector2.ZERO
var _drag_total: float = 0.0
var _last_click_ms: int = -10000
var _last_click_pos: Vector2 = Vector2.ZERO
var _mouse_pos: Vector2 = Vector2.ZERO
var _mouse_inside: bool = false
var _hover_region: int = -1
var _hover_settlement: int = -1
var _hover_citizen_sid: int = -1
var _hover_citizen_id: int = -1
var _hover_building_sid: int = -1
var _hover_building_id: String = ""
var _hover_army: int = -1
var _hover_battle: int = -1
var _hover_revolt: int = -1
var _hover_monument_sid: int = -1
var _hover_monument_wid: String = ""
var _max_pop: float = 1.0
var _max_prod: float = 1.0
var _label_ids: Dictionary = {}
var _time: float = 0.0
var _redraw_accum: float = 0.0
var _cam_target_zoom: float = -1.0
var _cam_target_pan: Vector2 = Vector2.ZERO
var _cam_easing: bool = false
var _follow_target: Dictionary = {}
var _features: Dictionary = {}
var _settle_feat: Dictionary = {}
var _water_dirs: Dictionary = {}
var _road_segments: Array = []
var _select_pulse: float = 0.0
var _settle_sig: String = ""
var _feat_check_accum: float = 0.0
# Static map baking: terrain, terrain details, fields, roads, borders and
# settlement buildings render once into a SubViewport texture. Idle frames draw
# only the light dynamic overlay (labels, units, selection, weather).
var bake_mode: bool = false
var bake_paused: bool = false
var live_paused: bool = false
# Real 3D renderer shown behind this overlay. Set use_2d_fallback to draw the
# classic flat map instead (kept as a safe fallback).
var use_2d_fallback: bool = false
var view3d: WorldView3D = null
var _drag_anchor_map: Vector2 = Vector2.ZERO
var _drag_anchor_valid: bool = false
var _bake_vp: SubViewport = null
var _bake_map: WorldMap = null
var _bake_rect: TextureRect = null
var _bake_dirty: bool = true
var _bake_last_ms: int = -100000
var _bake_content_sig: String = ""
var _bake_camera_pan: Vector2 = Vector2.ZERO
var _bake_camera_zoom: float = -1.0
const BAKE_MIN_INTERVAL_MS: int = 160
# Per-frame draw caches: avoid rebuilding text layout, styleboxes and route
# geometry 20 times per second when the world and camera did not change.
var _stats_world: WorldState = null
var _stats_tick: int = -1
var _stats_count: int = -1
var _label_sb_shadow: StyleBoxFlat = null
var _label_sb_normal: StyleBoxFlat = null
var _label_sb_sel: StyleBoxFlat = null
var _label_sb_hc: bool = false
var _label_cache: Dictionary = {}
var _geo_cache: Dictionary = {}
var _geo_key: String = ""
var _width_cache: Dictionary = {}
var _pill_style_cache: Dictionary = {}
var _ellipse_unit: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	if bake_mode:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(_on_resized)
	mouse_exited.connect(_on_mouse_exited)
	if use_2d_fallback:
		_setup_bake_layer()
	else:
		_setup_3d_layer()


func _setup_3d_layer() -> void:
	view3d = WorldView3D.new()
	view3d.name = "World3D"
	view3d.host_map = self
	view3d.position = Vector2.ZERO
	view3d.size = size
	add_child(view3d)


func _use_3d_active() -> bool:
	return view3d != null and view3d.is_active()


func rotate_view(dyaw: float) -> void:
	if view3d != null:
		view3d.rotate_yaw(dyaw)
		queue_redraw()


func tilt_view(dpitch: float) -> void:
	if view3d != null:
		view3d.tilt_pitch(dpitch)
		queue_redraw()


func _setup_bake_layer() -> void:
	_bake_vp = SubViewport.new()
	_bake_vp.name = "StaticMapBake"
	_bake_vp.disable_3d = true
	_bake_vp.transparent_bg = false
	_bake_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_bake_vp.size = Vector2i(64, 64)
	add_child(_bake_vp)
	_bake_map = WorldMap.new()
	_bake_map.bake_mode = true
	_bake_map.interactive = false
	_bake_vp.add_child(_bake_map)
	_bake_rect = TextureRect.new()
	_bake_rect.name = "StaticMapTexture"
	_bake_rect.texture = _bake_vp.get_texture()
	_bake_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bake_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_bake_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bake_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bake_rect.show_behind_parent = true
	_bake_rect.position = Vector2.ZERO
	_bake_rect.size = size
	add_child(_bake_rect)


func _on_resized() -> void:
	if bake_mode:
		queue_redraw()
		return
	_bake_dirty = true
	if view3d != null:
		view3d.position = Vector2.ZERO
		view3d.size = size
	if world != null and size.x > 40.0 and size.y > 40.0:
		fit_view()
		queue_redraw()


func apply_settings(settings: Dictionary) -> void:
	_width_cache.clear()
	_label_sb_shadow = null
	quality = str(settings.get("graphics_quality", "high"))
	if not quality in ["low", "medium", "high", "custom"]:
		quality = "high"
	show_citizens = bool(settings.get("show_citizens", true))
	show_weather = bool(settings.get("show_weather", true))
	reduced_motion = bool(settings.get("reduced_motion", false))
	_bake_dirty = true
	if view3d != null:
		view3d.apply_settings(settings)
	queue_redraw()


func set_chrome(visible_hud: bool) -> void:
	chrome = Rect2(156, 74, 404, 42) if visible_hud else Rect2(0, 0, 0, 0)
	fit_view()
	_bake_dirty = true
	queue_redraw()


func set_world(new_world: WorldState) -> void:
	world = new_world
	_hover_region = -1
	_hover_settlement = -1
	_hover_army = -1
	_hover_battle = -1
	_hover_revolt = -1
	_hover_monument_sid = -1
	_hover_monument_wid = ""
	_hover_citizen_sid = -1
	_hover_building_sid = -1
	_cam_easing = false
	_cam_target_zoom = -1.0
	_bake_dirty = true
	_bake_content_sig = ""
	_stats_world = null
	_stats_tick = -1
	_label_cache.clear()
	_geo_cache.clear()
	_width_cache.clear()
	_bake_camera_zoom = -1.0
	if not bake_mode:
		_build_features()
		if view3d != null:
			if new_world != null:
				view3d.set_world(new_world)
			else:
				view3d.clear_world()
	call_deferred("_deferred_fit")


func _deferred_fit() -> void:
	if world != null and size.x > 40.0:
		fit_view()
		queue_redraw()


func set_layer(new_layer: String) -> void:
	layer = new_layer
	if view3d != null and not bake_mode:
		view3d.set_layer(new_layer)
	_bake_dirty = true
	queue_redraw()


func set_selection(sel: Dictionary) -> void:
	selected = sel.duplicate()
	queue_redraw()


func set_follow_target(sel: Dictionary) -> void:
	_follow_target = sel.duplicate(true) if sel != null else {}
	queue_redraw()


func refresh() -> void:
	_stats_tick = -1
	_label_cache.clear()
	_geo_cache.clear()
	_check_settlement_features()
	if view3d != null and not bake_mode:
		view3d.sync_world()
	if not bake_mode:
		_bake_dirty = true
	queue_redraw()


func _map_base_size() -> Vector2:
	if world == null:
		return Vector2.ONE
	return Vector2((float(world.width) + 0.5) * SQ3 * R, (float(world.height) * 1.5 + 0.7) * R)


func _view_center() -> Vector2:
	var avail_pos: Vector2 = Vector2(chrome.position.x, chrome.position.y)
	var avail_size: Vector2 = Vector2(size.x - chrome.position.x - chrome.size.x, size.y - chrome.position.y - chrome.size.y)
	avail_size.x = maxf(avail_size.x, 120.0)
	avail_size.y = maxf(avail_size.y, 120.0)
	return avail_pos + avail_size * 0.5


func fit_view() -> void:
	if world == null or size.x < 40.0 or size.y < 40.0:
		return
	var base_size: Vector2 = _map_base_size()
	var avail_pos: Vector2 = Vector2(chrome.position.x, chrome.position.y)
	var avail_size: Vector2 = Vector2(size.x - chrome.position.x - chrome.size.x, size.y - chrome.position.y - chrome.size.y)
	avail_size.x = maxf(avail_size.x, 120.0)
	avail_size.y = maxf(avail_size.y, 120.0)
	fit_zoom = minf(avail_size.x / base_size.x, avail_size.y / base_size.y) * 0.97
	zoom = fit_zoom
	pan = avail_pos + avail_size * 0.5 - base_size * 0.5 * zoom
	_cam_target_zoom = fit_zoom
	_cam_target_pan = pan
	_cam_easing = false


func focus_on_region(rid: int) -> void:
	var r: RegionState = world.region(rid) if world != null else null
	if r == null:
		return
	_focus_world_point(_base_center(r))


func focus_on_settlement(sid: int) -> void:
	var s: SettlementState = world.settlement(sid) if world != null else null
	if s == null:
		return
	var r: RegionState = world.region(s.region_id)
	if r != null:
		_focus_world_point(_base_center(r))


func _focus_world_point(world_pt: Vector2) -> void:
	_focus_world_point_with_zoom(world_pt, maxf(zoom, fit_zoom * (4.6 if _use_3d_active() else 2.2)))


func _focus_world_point_with_zoom(world_pt: Vector2, want_z: float) -> void:
	var max_f: float = 26.0 if _use_3d_active() else 6.0
	var target_z: float = clampf(want_z, fit_zoom * 0.72, fit_zoom * max_f)
	_cam_target_zoom = target_z
	_cam_target_pan = _view_center() - world_pt * target_z
	_cam_easing = true
	if reduced_motion:
		zoom = _cam_target_zoom
		pan = _cam_target_pan
		_cam_easing = false
		queue_redraw()


func focus_on_citizen(sid: int, cid: int) -> void:
	var s: SettlementState = SocietySim.citizen_settlement(world, cid) if world != null else null
	if s == null and world != null:
		s = world.settlement(sid)
	if s == null:
		return
	var r: RegionState = world.region(s.region_id)
	if r == null:
		return
	if _use_3d_active():
		var cp3: Vector2 = view3d.citizen_map_pos(sid, cid)
		if cp3.x < -0.5:
			cp3 = _base_center(r)
		_focus_world_point_with_zoom(cp3, maxf(zoom, fit_zoom * 13.0))
		return
	var rad: float = R * maxf(zoom, fit_zoom * 2.4)
	var off: Vector2 = Vector2.ZERO
	var foc_roster: Array = _citizen_list(s)
	for i: int in range(foc_roster.size()):
		if typeof(foc_roster[i]) == TYPE_DICTIONARY and int((foc_roster[i] as Dictionary).get("id", -1)) == cid:
			off = _citizen_offset(i, foc_roster[i] as Dictionary, rad) / maxf(zoom, 0.001)
			break
	_focus_world_point(_base_center(r) + off)


func _base_center(r: RegionState) -> Vector2:
	return Vector2((float(r.x) + 0.5 * float(r.y & 1)) * SQ3 * R + SQ3 * R * 0.5, float(r.y) * 1.5 * R + R * 1.15)


func _screen_center(r: RegionState) -> Vector2:
	if _use_3d_active():
		var bc: Vector2 = _base_center(r)
		return view3d.project_map(bc.x, bc.y, 0.0)
	return pan + _base_center(r) * zoom


func _hex_points(c: Vector2, radius: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(6):
		var ang: float = deg_to_rad(-90.0 + 60.0 * float(i))
		pts.append(c + Vector2(cos(ang), sin(ang)) * radius)
	return pts


func _hex_loop(c: Vector2, radius: float) -> PackedVector2Array:
	var pts: PackedVector2Array = _hex_points(c, radius)
	pts.append(pts[0])
	return pts


func _alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0))


func _hash01(a: int, b: int = 0) -> float:
	var h: int = absi(hash("%d:%d:%d" % [a, b, 7919]))
	return float(h % 10000) / 10000.0


# ----------------------------- FEATURES -----------------------------------

func _build_features() -> void:
	_features.clear()
	_settle_feat.clear()
	_water_dirs.clear()
	if world == null:
		return
	for r: RegionState in world.regions:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash("wmap:%d:%d:%d" % [world.seed_value, r.x, r.y])
		var blob: Array = []
		for i: int in range(11):
			blob.append(rng.randf_range(0.9, 1.1))
		var trees: Array = []
		var kinds: Array = ["broad", "conifer", "palm", "acacia"]
		var kind_weights: Array = [0.35, 0.35, 0.08, 0.22]
		match r.biome:
			"taiga", "tundra", "mountains":
				kind_weights = [0.05, 0.85, 0.0, 0.1]
			"tropical_rainforest", "wetland":
				kind_weights = [0.42, 0.08, 0.5, 0.0]
			"desert":
				kind_weights = [0.0, 0.0, 0.75, 0.25]
			"savanna", "mediterranean":
				kind_weights = [0.3, 0.15, 0.2, 0.35]
		for _i: int in range(10):
			var pick: float = rng.randf()
			var acc: float = 0.0
			var kind: String = "broad"
			for ki: int in range(kinds.size()):
				acc += float(kind_weights[ki])
				if pick <= acc:
					kind = str(kinds[ki])
					break
			trees.append({
				"a": rng.randf_range(0.0, TAU), "d": sqrt(rng.randf()) * 0.7,
				"s": rng.randf_range(0.68, 1.16), "kind": kind, "tone": rng.randf(),
				"ph": rng.randf_range(0.0, TAU)
			})
		var peaks: Array = []
		for _i: int in range(3):
			peaks.append({"a": rng.randf_range(0.0, TAU), "d": rng.randf_range(0.05, 0.5), "h": rng.randf_range(0.55, 0.95), "w": rng.randf_range(0.3, 0.46)})
		var tufts: Array = []
		for _i: int in range(7):
			tufts.append({"a": rng.randf_range(0.0, TAU), "d": sqrt(rng.randf()) * 0.8, "c": rng.randf(), "s": rng.randf_range(0.7, 1.25)})
		_features[r.id] = {"blob": blob, "trees": trees, "peaks": peaks, "tufts": tufts, "variant": rng.randf()}
	# Nearest water direction for every land region.
	for r2: RegionState in world.regions:
		if not r2.land:
			continue
		var best_dir: Vector2 = Vector2.ZERO
		var best_d: float = 999.0
		for nid: int in r2.neighbors:
			var n: RegionState = world.region(nid)
			if n != null and not n.land and not n.lake:
				var d: float = _base_center(n).distance_to(_base_center(r2))
				if d < best_d:
					best_d = d
					best_dir = (_base_center(n) - _base_center(r2)).normalized()
		_water_dirs[r2.id] = best_dir
	_build_settlement_features()


func _settlement_signature() -> String:
	if world == null:
		return ""
	var parts: PackedStringArray = []
	for s: SettlementState in world.settlements:
		var bh: int = 0
		if s.buildings is Dictionary:
			for bid: Variant in s.buildings:
				var lvl: int = int(s.buildings[bid])
				if lvl > 0:
					bh += (absi(str(bid).hash()) % 1000003 + 1) * lvl
		parts.append("%d:%d:%d" % [s.id, s.civ_id, bh])
	return ",".join(parts)


func _check_settlement_features(force: bool = false) -> void:
	if world == null:
		return
	var sig: String = _settlement_signature()
	if force or sig != _settle_sig:
		_settle_sig = sig
		_build_settlement_features()
		if view3d != null and not bake_mode:
			view3d.sync_world()
		if not bake_mode:
			_bake_dirty = true
		queue_redraw()


func _build_settlement_features() -> void:
	_settle_feat.clear()
	if world == null:
		return
	# Settlement layouts (rebuilt when settlements or their buildings change).
	for s: SettlementState in world.settlements:
		var srng: RandomNumberGenerator = RandomNumberGenerator.new()
		srng.seed = hash("wsettle:%d:%d" % [world.seed_value, s.id])
		var civ: CivilizationState = world.civ(s.civ_id)
		var houses: Array = []
		for _i: int in range(26):
			houses.append({
				"a": srng.randf_range(0.0, TAU), "d": srng.randf_range(0.24, 0.86),
				"s": srng.randf_range(0.72, 1.16), "tone": srng.randf(), "floor": srng.randf(),
				"roof": srng.randf(), "kind": srng.randf()
			})
		houses.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
		var structures: Array = []
		var owned: Array = []
		if s.buildings is Dictionary:
			for bid: Variant in s.buildings:
				if int(s.buildings[bid]) > 0:
					owned.append([str(bid), int(s.buildings[bid])])
		owned.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) * 10 + str(a[0]).length() > int(b[1]) * 10 + str(b[0]).length())
		var shown: int = 0
		for item: Array in owned:
			if shown >= 11:
				break
			var bid2: String = str(item[0])
			var kind2: String = _building_kind(bid2)
			if kind2 == "house":
				continue
			var ang: float = -PI * 0.5 + float(shown) * 2.399 + srng.randf_range(-0.25, 0.25)
			structures.append({
				"bid": bid2, "kind": kind2, "level": int(item[1]),
				"a": ang, "d": 0.34 + 0.07 * float(shown % 3) + srng.randf_range(0.0, 0.06),
				"s": srng.randf_range(0.86, 1.16), "tone": srng.randf()
			})
			shown += 1
		var stalls: Array = []
		for i: int in range(4):
			stalls.append({"a": float(i) * 1.7 + srng.randf_range(-0.2, 0.2), "d": 0.62, "c": srng.randf()})
		var fields: Array = []
		for i: int in range(7):
			fields.append({"a": float(i) * TAU / 7.0 + srng.randf_range(-0.2, 0.2), "d": srng.randf_range(0.92, 1.28), "w": srng.randf_range(0.2, 0.34), "h": srng.randf_range(0.7, 1.1), "c": srng.randf()})
		var has_water: bool = false
		var r_s: RegionState = world.region(s.region_id)
		if r_s != null:
			for nid2: int in r_s.neighbors:
				var nn: RegionState = world.region(nid2)
				if nn != null and not nn.land and not nn.lake:
					has_water = true
					break
		_settle_feat[s.id] = {"houses": houses, "structures": structures, "stalls": stalls, "fields": fields, "coastal": has_water, "seed": srng.randi()}
	_settle_sig = _settlement_signature()


func _building_kind(bid: String) -> String:
	var low: String = bid.to_lower()
	if low.contains("temple") or low.contains("shrine") or low.contains("church") or low.contains("cathedral") or low.contains("monaster") or low.contains("chapel") or low.contains("mosque") or low.contains("altar"):
		return "temple"
	if low.contains("market") and low != "market_garden":
		return "market"
	if low.contains("council") or low.contains("palace") or low.contains("keep") or low.contains("hall") or low.contains("court") or low.contains("capitol"):
		return "civic"
	if low.contains("barrack") or low.contains("fort") or low.contains("garrison") or low.contains("castle") or low.contains("armory") or low.contains("wall"):
		return "military"
	if low.contains("dock") or low.contains("harbor") or low.contains("harbour") or low.contains("port") or low.contains("shipyard") or low.contains("fisher"):
		return "port"
	if low.contains("workshop") or low.contains("forge") or low.contains("smelter") or low.contains("mill") or low.contains("factory") or low.contains("kiln") or low.contains("foundry") or low.contains("weaver") or low.contains("potter") or low.contains("brew") or low.contains("blacksmith"):
		return "industry"
	if low.contains("library") or low.contains("school") or low.contains("university") or low.contains("academy") or low.contains("scriptor") or low.contains("observ"):
		return "scholar"
	if low.contains("cropland") or low.contains("pasture") or low.contains("orchard") or low.contains("farm") or low.contains("garden"):
		return "farm"
	if low.contains("well") or low.contains("waterwork") or low.contains("aqueduct"):
		return "well"
	return "house"


# ----------------------------- INPUT --------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not interactive or world == null:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at(mb.position, 1.14)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at(mb.position, 1.0 / 1.14)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var now_ms: int = Time.get_ticks_msec()
				var is_double: bool = mb.double_click or (now_ms - _last_click_ms < 380 and mb.position.distance_to(_last_click_pos) < 10.0)
				if is_double:
					_last_click_ms = -10000
					_pressing = false
					_focus_at(mb.position)
					return
				_last_click_ms = now_ms
				_last_click_pos = mb.position
				_pressing = true
				_press_pos = mb.position
				_last_mouse = mb.position
				_drag_total = 0.0
				_cam_easing = false
				_drag_anchor_valid = _use_3d_active() and view3d.is_terrain_ready()
				if _drag_anchor_valid:
					_drag_anchor_map = view3d.ground_map_at(mb.position)
			else:
				if _pressing and _drag_total < 6.0:
					_handle_click(mb.position)
				_pressing = false
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and mb.pressed:
			_pressing = true
			_press_pos = mb.position
			_last_mouse = mb.position
			_drag_total = 99.0
			_cam_easing = false
			_drag_anchor_valid = _use_3d_active() and view3d.is_terrain_ready()
			if _drag_anchor_valid:
				_drag_anchor_map = view3d.ground_map_at(mb.position)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and not mb.pressed:
			_pressing = false
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		_mouse_pos = mm.position
		_mouse_inside = true
		if _pressing:
			if _drag_anchor_valid and _use_3d_active():
				pan = view3d.solve_pan_for_anchor(mm.position, _drag_anchor_map, zoom, _view_center(), size)
				_cam_target_pan = pan
			else:
				pan += mm.relative
				_cam_target_pan = pan
			_drag_total += mm.relative.length()
			queue_redraw()
		else:
			_update_hover(mm.position)


func _update_hover(pos: Vector2) -> void:
	var hb0: int = _battle_core_at(pos)
	if hb0 >= 0:
		if _hover_battle != hb0 or _hover_army != -1 or _hover_revolt != -1 or _hover_settlement != -1 or _hover_region != -1 or _hover_monument_sid != -1 or _hover_monument_wid != "":
			_hover_army = -1
			_hover_revolt = -1
			_hover_battle = hb0
			_hover_settlement = -1
			_hover_region = -1
			_hover_citizen_sid = -1
			_hover_citizen_id = -1
			_hover_building_sid = -1
			_hover_building_id = ""
			_hover_monument_sid = -1
			_hover_monument_wid = ""
			queue_redraw()
		return
	# Monuments draw above army markers, so a pointer on a monument targets it
	# first; battle clash cores still win above.
	var mon: Dictionary = _monument_at(pos)
	if not mon.is_empty():
		var msid: int = int(mon.get("sid", -1))
		var mwid: String = str(mon.get("wid", ""))
		if _hover_monument_sid != msid or _hover_monument_wid != mwid or _hover_settlement != msid or _hover_region != -1 or _hover_army != -1 or _hover_battle != -1 or _hover_revolt != -1 or _hover_citizen_sid != -1 or _hover_citizen_id != -1 or _hover_building_sid != -1 or _hover_building_id != "":
			_hover_army = -1
			_hover_revolt = -1
			_hover_battle = -1
			_hover_settlement = msid
			_hover_region = -1
			_hover_citizen_sid = -1
			_hover_citizen_id = -1
			_hover_building_sid = -1
			_hover_building_id = ""
			_hover_monument_sid = msid
			_hover_monument_wid = mwid
			queue_redraw()
		return
	var ha: int = _army_at(pos)
	var hrv: int = _revolt_at(pos) if ha < 0 else -1
	var hb: int = _battle_at(pos) if ha < 0 and hrv < 0 else -1
	if ha >= 0 or hrv >= 0 or hb >= 0:
		if ha != _hover_army or hrv != _hover_revolt or hb != _hover_battle or _hover_settlement != -1 or _hover_region != -1 or _hover_monument_sid != -1 or _hover_monument_wid != "":
			_hover_army = ha
			_hover_revolt = hrv
			_hover_battle = hb
			_hover_settlement = -1
			_hover_region = -1
			_hover_citizen_sid = -1
			_hover_citizen_id = -1
			_hover_building_sid = -1
			_hover_building_id = ""
			_hover_monument_sid = -1
			_hover_monument_wid = ""
			queue_redraw()
		return
	var cs: int = _citizen_at(pos)
	var csid: int = -1
	var cid: int = -1
	if cs >= 0:
		cid = cs
		for s: SettlementState in world.settlements:
			for c: Variant in _citizen_list(s):
				if typeof(c) == TYPE_DICTIONARY and int((c as Dictionary).get("id", -1)) == cid:
					csid = s.id
					break
			if csid >= 0:
				break
	var bld: Array = _building_at(pos)
	var bsid: int = int(bld[0]) if not bld.is_empty() else -1
	var bid: String = str(bld[1]) if not bld.is_empty() else ""
	var sid: int = _settlement_at(pos) if (csid < 0 and bsid < 0) else (bsid if bsid >= 0 else csid)
	var rid: int = -1 if sid >= 0 else _region_at(pos)
	if sid != _hover_settlement or rid != _hover_region or csid != _hover_citizen_sid or cid != _hover_citizen_id or bsid != _hover_building_sid or bid != _hover_building_id or _hover_army != -1 or _hover_battle != -1 or _hover_revolt != -1 or _hover_monument_sid != -1 or _hover_monument_wid != "":
		_hover_army = -1
		_hover_revolt = -1
		_hover_battle = -1
		_hover_settlement = sid
		_hover_region = rid
		_hover_citizen_sid = csid
		_hover_citizen_id = cid
		_hover_building_sid = bsid
		_hover_building_id = bid
		_hover_monument_sid = -1
		_hover_monument_wid = ""
		queue_redraw()


func _on_mouse_exited() -> void:
	_mouse_inside = false
	if not _pressing:
		_hover_region = -1
		_hover_settlement = -1
		_hover_army = -1
		_hover_revolt = -1
		_hover_battle = -1
		_hover_citizen_sid = -1
		_hover_citizen_id = -1
		_hover_building_sid = -1
		_hover_building_id = ""
		_hover_monument_sid = -1
		_hover_monument_wid = ""
		queue_redraw()


func _zoom_at(pos: Vector2, factor: float) -> void:
	var base_zoom: float = _cam_target_zoom if _cam_easing and _cam_target_zoom > 0.0 else zoom
	var base_pan: Vector2 = _cam_target_pan if _cam_easing else pan
	var min_zoom: float = fit_zoom * 0.72
	var max_f: float = 26.0 if _use_3d_active() else 6.0
	var max_zoom: float = fit_zoom * max_f
	var new_zoom: float = clampf(base_zoom * factor, min_zoom, max_zoom)
	if absf(new_zoom - base_zoom) < 0.0001:
		return
	_cam_target_zoom = new_zoom
	if _use_3d_active() and view3d.is_terrain_ready():
		# Keep the landscape point under the cursor fixed while zooming.
		var anchor: Vector2 = view3d.ground_map_for(pos, base_pan, base_zoom)
		_cam_target_pan = view3d.solve_pan_for_anchor(pos, anchor, new_zoom, _view_center(), size)
	else:
		var world_pt: Vector2 = (pos - base_pan) / base_zoom
		_cam_target_pan = pos - world_pt * new_zoom
	_cam_easing = true
	if not _follow_target.is_empty():
		_follow_target = {}
		follow_cancelled.emit()
	if reduced_motion:
		zoom = _cam_target_zoom
		pan = _cam_target_pan
		_cam_easing = false
		queue_redraw()


func _focus_at(pos: Vector2) -> void:
	var bcore_f: int = _battle_core_at(pos)
	if bcore_f >= 0:
		_focus_screen_point(_battle_screen_pos(world.battle(bcore_f)))
		return
	var aid_f: int = _army_at(pos)
	if aid_f >= 0:
		var af: ArmyState = world.army(aid_f)
		if af != null:
			_focus_screen_point(_army_screen_pos(af))
			return
	var bid_f: int = _battle_at(pos)
	if bid_f >= 0:
		_focus_screen_point(_battle_screen_pos(world.battle(bid_f)))
		return
	var cid: int = _citizen_at(pos)
	if cid >= 0:
		for s: SettlementState in world.settlements:
			for c: Variant in _citizen_list(s):
				if typeof(c) == TYPE_DICTIONARY and int((c as Dictionary).get("id", -1)) == cid:
					focus_on_citizen(s.id, cid)
					return
	var bld: Array = _building_at(pos)
	if not bld.is_empty():
		focus_on_settlement(int(bld[0]))
		return
	var sid: int = _settlement_at(pos)
	if sid >= 0:
		focus_on_settlement(sid)
		return
	var rid: int = _region_at(pos)
	if rid >= 0:
		focus_on_region(rid)


func _handle_click(pos: Vector2) -> void:
	var bcore: int = _battle_core_at(pos)
	if bcore >= 0:
		battle_clicked.emit(bcore)
		return
	# Standing monuments draw above army markers, so clicking one opens its
	# settlement even when an army stands in the district.
	var mon_hit: Dictionary = _monument_at(pos)
	if not mon_hit.is_empty():
		settlement_clicked.emit(int(mon_hit.get("sid", -1)))
		return
	var aid: int = _army_at(pos)
	if aid >= 0:
		army_clicked.emit(aid)
		return
	var rvid: int = _revolt_at(pos)
	if rvid >= 0:
		revolt_clicked.emit(rvid)
		return
	var bid: int = _battle_at(pos)
	if bid >= 0:
		battle_clicked.emit(bid)
		return
	# Buildings and the settlement itself take priority over individual
	# citizens: with a crowd on screen a click on the town badge used to pick a
	# passing citizen instead. Citizens remain clickable around the town.
	var bld: Array = _building_at(pos)
	if not bld.is_empty():
		building_clicked.emit(int(bld[0]), str(bld[1]))
		return
	var sid: int = _settlement_at(pos)
	if sid >= 0:
		settlement_clicked.emit(sid)
		return
	var cid: int = _citizen_at(pos)
	if cid >= 0:
		for s: SettlementState in world.settlements:
			for c: Variant in _citizen_list(s):
				if typeof(c) == TYPE_DICTIONARY and int((c as Dictionary).get("id", -1)) == cid:
					citizen_clicked.emit(s.id, cid)
					return
	var rid: int = _region_at(pos)
	if rid >= 0:
		var rr: RegionState = world.region(rid)
		var rowner: CivilizationState = world.civ(rr.owner) if rr != null and rr.owner >= 0 else null
		if rowner != null and rowner.is_rebel:
			for rv2: RevoltState in world.revolts:
				if rv2.status == "active" and rv2.rebel_civ == rowner.id:
					revolt_clicked.emit(rv2.id)
					return
		region_clicked.emit(rid)


func _focus_screen_point(pos: Vector2) -> void:
	if _use_3d_active():
		_focus_world_point_with_zoom(view3d.ground_map_at(pos), maxf(zoom, fit_zoom * 4.6))
		return
	pan = _view_center() - pos
	_cam_target_pan = pan
	_cam_easing = false
	if zoom < fit_zoom * 1.25:
		zoom = fit_zoom * 1.25
	queue_redraw()


func _army_unit(rad: float) -> float:
	return clampf(rad * 0.52, 13.0, 26.0)


func _army_screen_pos(army: ArmyState) -> Vector2:
	if army == null:
		return Vector2(-9999.0, -9999.0)
	var r: RegionState = world.region(army.region_id)
	if r == null:
		return Vector2(-9999.0, -9999.0)
	var c: Vector2 = _screen_center(r)
	var rad: float = R * zoom
	# Spread every army in the district around the town on an orbit (ordered by
	# id so positions are stable). Earlier only same-realm armies were offset,
	# so hostile armies in one district sat on top of each other and read as a
	# single marker. Slots 0-2 stay clear of the battle marker (lower right).
	var slot: int = 0
	for other: ArmyState in world.armies:
		if other.id >= army.id or not other.active or other.strength < 0.5 or other.region_id != army.region_id:
			continue
		slot += 1
	var unit: float = _army_unit(rad)
	var orbit: float = maxf(rad * 0.62, unit * 1.6)
	var ang: float = -PI * 0.75
	var s4: int = slot % 4
	if s4 == 1:
		ang = -PI * 0.25
	elif s4 == 2:
		ang = PI * 0.75
	elif s4 == 3:
		ang = PI * 0.98
	if slot >= 4:
		orbit += float(1 + slot / 4) * unit * 1.85
	return c + Vector2(cos(ang), sin(ang)) * orbit


func _battle_screen_pos(b: BattleState) -> Vector2:
	if b == null:
		return Vector2(-9999.0, -9999.0)
	var r: RegionState = world.region(b.region_id)
	if r == null:
		return Vector2(-9999.0, -9999.0)
	var rad: float = R * zoom
	return _screen_center(r) + Vector2(rad * 0.52, rad * 0.32)


func _rect_point_dist(pos: Vector2, rect: Rect2) -> float:
	var qx: float = clampf(pos.x, rect.position.x, rect.position.x + rect.size.x)
	var qy: float = clampf(pos.y, rect.position.y, rect.position.y + rect.size.y)
	return pos.distance_to(Vector2(qx, qy))


func _army_at(pos: Vector2) -> int:
	if world == null:
		return -1
	var rad: float = R * zoom
	var unit: float = _army_unit(rad)
	var hit_r: float = unit * 1.2
	# Strength plate dimensions match the drawing in _draw_military so a click
	# on the visible number, bars or flag selects the army as well as its body.
	var fs_num: float = clampf(rad * 0.44, 14.0, 21.0)
	var fs_num_i: int = UITheme.fs(int(round(fs_num)))
	var bar_w: float = maxf(unit * 2.3, 34.0)
	var bar_h: float = maxf(4.0, unit * 0.24)
	var mh: float = maxf(2.5, bar_h * 0.62)
	var plate_w: float = bar_w + 8.0
	var plate_h: float = float(fs_num_i) + 2.0 + bar_h + mh + 10.0
	var best: int = -1
	var best_d: float = 1e9
	for a: ArmyState in world.armies:
		if not a.active or a.strength < 0.5:
			continue
		var p: Vector2 = _army_screen_pos(a)
		var d: float = p.distance_to(pos)
		# The banner rises above and left of the body; a click on it should
		# select the army too, especially when units move under the pointer.
		var fp: Vector2 = p + Vector2(-unit * 0.55, -unit * 1.0)
		var fd: float = fp.distance_to(pos) + unit * 0.25
		var plate_rect: Rect2 = Rect2(p.x - plate_w * 0.5, p.y + unit * 1.28, plate_w, plate_h)
		var plate_d: float = _rect_point_dist(pos, plate_rect) + unit * 0.25
		var flag_rect: Rect2 = Rect2(p.x - unit * 0.62, p.y - unit * 1.45, unit * 1.4, unit * 1.15)
		var flag_d: float = _rect_point_dist(pos, flag_rect) + unit * 0.25
		var hd: float = minf(minf(d, fd), minf(plate_d, flag_d))
		if hd < hit_r and hd < best_d:
			best_d = hd
			best = a.id
	return best


func _revolt_size(rad: float) -> float:
	return clampf(rad * 0.44, 12.0, 24.0)


func _revolt_pos(rv: RevoltState) -> Vector2:
	if world == null or rv == null:
		return Vector2(-9999.0, -9999.0)
	var cap: SettlementState = world.settlement(rv.capital_settlement_id)
	if cap == null:
		return Vector2(-9999.0, -9999.0)
	var rr: RegionState = world.region(cap.region_id)
	if rr == null:
		return Vector2(-9999.0, -9999.0)
	var rad: float = R * zoom
	return _screen_center(rr) + Vector2(0.0, -rad * 1.6)


func _revolt_at(pos: Vector2) -> int:
	if world == null:
		return -1
	var rad: float = R * zoom
	var rsz: float = _revolt_size(rad)
	var hit_r: float = maxf(22.0, rsz * 2.0)
	var best: int = -1
	var best_d: float = 1e9
	for rv: RevoltState in world.revolts:
		if rv.status != "active":
			continue
		var d: float = _revolt_pos(rv).distance_to(pos)
		if d < hit_r and d < best_d:
			best_d = d
			best = rv.id
	return best


func _battle_at(pos: Vector2) -> int:
	if world == null:
		return -1
	var rad: float = R * zoom
	var br: float = clampf(rad * 0.46, 16.0, 30.0)
	var now_m: int = world.year * 12 + world.month
	var best: int = -1
	var best_d: float = maxf(24.0, br * 1.25)
	for b: BattleState in world.battles:
		var recent: bool = b.status == "active"
		if not recent:
			var end_m: int = b.end_year * 12 + b.end_month
			recent = now_m - end_m <= 24
		if not recent:
			continue
		var d: float = _battle_screen_pos(b).distance_to(pos)
		if d < best_d:
			best_d = d
			best = b.id
	return best


func _battle_core_at(pos: Vector2) -> int:
	# Active battle markers draw their clash icon over the district centre where
	# armies gather. The central clash icon itself takes priority so a click on
	# the crossed swords opens the battle even when an army plate overlaps it.
	if world == null:
		return -1
	var rad: float = R * zoom
	var br: float = clampf(rad * 0.46, 16.0, 30.0)
	var core: float = maxf(11.0, br * 0.72)
	var best: int = -1
	var best_d: float = core
	for b: BattleState in world.battles:
		if b.status != "active":
			continue
		var d: float = _battle_screen_pos(b).distance_to(pos)
		if d <= best_d:
			best_d = d
			best = b.id
	return best


func _text_width(text: String, fs_i: int) -> float:
	var key: String = "%d|%s" % [fs_i, text]
	var w: Variant = _width_cache.get(key)
	if w != null:
		return float(w)
	var font: Font = UITheme.body_font()
	var measured: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_i).x
	if _width_cache.size() > 900:
		_width_cache.clear()
	_width_cache[key] = measured
	return measured


func _pill_style(bg: Color, border: Color) -> StyleBoxFlat:
	var key: String = "%s|%s" % [bg.to_html(), border.to_html()]
	var sb: Variant = _pill_style_cache.get(key)
	if sb != null:
		return sb
	if _pill_style_cache.size() > 64:
		_pill_style_cache.clear()
	var made: StyleBoxFlat = UIKit.sb(bg, border, 6, 1)
	_pill_style_cache[key] = made
	return made


func _military_font_text(pos: Vector2, text: String, w: float, size_px: float, col: Color) -> void:
	var font: Font = UITheme.body_font()
	var fs_i: int = UITheme.fs(int(round(size_px)))
	var measured: float = maxf(w, _text_width(text, fs_i) + 10.0)
	var x: float = pos.x + (w - measured) * 0.5
	var outline: int = clampi(int(round(float(fs_i) * 0.3)), 3, 6)
	draw_string_outline(font, Vector2(x, pos.y), text, HORIZONTAL_ALIGNMENT_CENTER, measured, fs_i, outline, Color(0.025, 0.04, 0.055, 0.92))
	draw_string(font, Vector2(x, pos.y), text, HORIZONTAL_ALIGNMENT_CENTER, measured, fs_i, col)


func _military_pill(center: Vector2, text: String, size_px: float, col: Color, border: Color, bg: Color = Color(0.045, 0.062, 0.082, 0.9)) -> void:
	var font: Font = UITheme.body_font()
	var fs_i: int = UITheme.fs(int(round(size_px)))
	var tw: float = _text_width(text, fs_i)
	var pad_x: float = 9.0
	var ph: float = float(fs_i) + 10.0
	var rect: Rect2 = Rect2(center.x - tw * 0.5 - pad_x, center.y - ph * 0.5, tw + pad_x * 2.0, ph)
	draw_style_box(_pill_style(bg, border), rect)
	draw_string(font, Vector2(center.x - tw * 0.5, center.y + float(fs_i) * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_i, col)


func _pill_rect(center: Vector2, text: String, size_px: float) -> Rect2:
	var font: Font = UITheme.body_font()
	var fs_i: int = UITheme.fs(int(round(size_px)))
	var tw: float = _text_width(text, fs_i)
	var pad_x: float = 9.0
	var ph: float = float(fs_i) + 10.0
	return Rect2(center.x - tw * 0.5 - pad_x, center.y - ph * 0.5, tw + pad_x * 2.0, ph)


func _military_font_rect(pos: Vector2, text: String, w: float, size_px: float) -> Rect2:
	var font: Font = UITheme.body_font()
	var fs_i: int = UITheme.fs(int(round(size_px)))
	var measured: float = maxf(w, _text_width(text, fs_i) + 10.0)
	var x: float = pos.x + (w - measured) * 0.5
	return Rect2(x, pos.y - float(fs_i) * 0.85, measured, float(fs_i) * 1.15)


func _claim_label_rect(rect: Rect2, occupied: Array[Rect2], step: float) -> float:
	# Keep military labels legible: when a pill or caption would cover an
	# already placed label, move it down in whole steps (then up if needed).
	for i: int in range(10):
		var dy: float = float(i) * step
		var r: Rect2 = Rect2(rect.position + Vector2(0.0, dy), rect.size)
		var hit: bool = false
		for o: Rect2 in occupied:
			if r.intersects(o.grow(2.0)):
				hit = true
				break
		if not hit:
			occupied.append(r)
			return dy
	for i2: int in range(1, 6):
		var dy2: float = -float(i2) * step
		var r2: Rect2 = Rect2(rect.position + Vector2(0.0, dy2), rect.size)
		var hit2: bool = false
		for o2: Rect2 in occupied:
			if r2.intersects(o2.grow(2.0)):
				hit2 = true
				break
		if not hit2:
			occupied.append(r2)
			return dy2
	occupied.append(rect)
	return 0.0


func _draw_military(rad: float) -> void:
	if world == null:
		return
	var now_m: int = world.year * 12 + world.month
	var pulse: float = 0.5 + 0.5 * sin(_time * 4.2) if not reduced_motion else 0.6
	var zoom_ratio: float = zoom / maxf(fit_zoom, 0.001)
	var fs_num: float = clampf(rad * 0.44, 14.0, 21.0)
	var fs_name: float = clampf(rad * 0.34, 12.0, 17.0)
	var fs_battle: float = clampf(rad * 0.40, 14.0, 19.0)
	var fs_label: float = clampf(rad * 0.36, 13.0, 18.0)
	var unit_rad: float = _army_unit(rad)
	# Reserve battle labels first so siege and revolt pills never cover the
	# clash outcome or round/loss captions when several markers share a district.
	var label_rects: Array[Rect2] = []
	var battle_label_dy: Dictionary = {}
	for b0: BattleState in world.battles:
		var active0: bool = b0.status == "active"
		var sel0: bool = str(selected.get("type", "")) == "battle" and int(selected.get("id", -1)) == b0.id
		var hov0: bool = _hover_battle == b0.id
		var end_m0: int = b0.end_year * 12 + b0.end_month
		var age_m0: int = now_m - end_m0
		if not active0 and age_m0 > 24 and not sel0:
			continue
		var bp0: Vector2 = _battle_screen_pos(b0)
		if bp0.x < -70.0 or bp0.y < -70.0 or bp0.x > size.x + 70.0 or bp0.y > size.y + 70.0:
			continue
		var br0: float = clampf(rad * 0.46, 16.0, 30.0)
		var fs_b0: float = clampf(rad * 0.40, 14.0, 19.0)
		var fs_l0: float = clampf(rad * 0.36, 13.0, 18.0)
		var pill_text0: String = ""
		var sub_text0: String = ""
		if active0:
			pill_text0 = "Battle of %s" % b0.place_name(world)
			sub_text0 = "Round %d · %d losses" % [maxi(1, b0.rounds), b0.losses_att + b0.losses_def]
		else:
			var show0: bool = age_m0 <= 2 or sel0 or hov0
			if show0:
				var wc0: CivilizationState = world.civ(b0.winner_civ)
				pill_text0 = "%s won" % (wc0.name if wc0 != null else "Victory")
				sub_text0 = "%d losses · %d rounds" % [b0.losses_att + b0.losses_def, maxi(1, b0.rounds)]
		if pill_text0 == "":
			continue
		var bly0: float = bp0.y + br0 * 1.42 + 16.0
		var prect0: Rect2 = _pill_rect(Vector2(bp0.x, bly0), pill_text0, fs_b0)
		var sub_y0: float = bly0 + 14.0 + float(UITheme.fs(int(round(fs_l0)))) * 0.45
		var srect0: Rect2 = _military_font_rect(Vector2(bp0.x - 110.0, sub_y0), sub_text0, 220.0, fs_l0)
		var block0: Rect2 = prect0.merge(srect0)
		var dy0: float = _claim_label_rect(block0, label_rects, prect0.size.y + 4.0)
		battle_label_dy[b0.id] = dy0
	# Reserve army markers too so revolt and siege pills stay clear of flags and
	# strength plates when several armies camp on a capital.
	for a0: ArmyState in world.armies:
		if not a0.active or a0.strength < 0.5:
			continue
		var p0: Vector2 = _army_screen_pos(a0)
		if p0.x < -50.0 or p0.y < -50.0 or p0.x > size.x + 50.0 or p0.y > size.y + 50.0:
			continue
		var fs_num0: float = clampf(rad * 0.44, 14.0, 21.0)
		var fs_num_i0: int = UITheme.fs(int(round(fs_num0)))
		var bar_w0: float = maxf(unit_rad * 2.3, 34.0)
		var bar_h0: float = maxf(4.0, unit_rad * 0.24)
		var mh0: float = maxf(2.5, bar_h0 * 0.62)
		var plate_w0: float = bar_w0 + 8.0
		var plate_h0: float = float(fs_num_i0) + 2.0 + bar_h0 + mh0 + 10.0
		label_rects.append(Rect2(p0.x - plate_w0 * 0.5, p0.y + unit_rad * 1.28, plate_w0, plate_h0))
		label_rects.append(Rect2(p0.x - unit_rad * 1.2, p0.y - unit_rad * 1.8, unit_rad * 2.4, unit_rad * 1.9))
	for r: RegionState in world.regions:
		if not r.land or r.owner < 0:
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad * 2.0 or c.y < -rad * 2.0 or c.x > size.x + rad * 2.0 or c.y > size.y + rad * 2.0:
			continue
		if r.occupied_from >= 0 and r.occupied_year >= 0:
			# Occupied territory: wide bold diagonal amber hatching with a dark
			# under-stroke so the stripes stay legible around markers and labels.
			var hw: float = maxf(2.2, rad * 0.085)
			for hi: int in range(-5, 6):
				var off: float = float(hi) * rad * 0.22
				var ha: Vector2 = c + Vector2(-rad * 1.14, off + rad * 0.42)
				var hb: Vector2 = c + Vector2(rad * 1.14, off - rad * 0.72)
				draw_line(ha, hb, Color(0.12, 0.07, 0.02, 0.72), hw + maxf(2.0, rad * 0.065), true)
				draw_line(ha, hb, Color(1.0, 0.8, 0.4, 0.82), hw, true)
			draw_polyline(_blob_loop(r.id, c, rad * 1.08), Color(1.0, 0.8, 0.42, 0.94), maxf(2.8, rad * 0.12), true)
		var owner: CivilizationState = world.civ(r.owner)
		if owner != null and owner.is_rebel:
			var rcol: Color = Color("#ff6b5e")
			draw_polyline(_blob_loop(r.id, c, rad * 1.02), Color(0.12, 0.03, 0.03, 0.55), maxf(4.4, rad * 0.22), true)
			draw_polyline(_blob_loop(r.id, c, rad * 1.02), _alpha(rcol, 0.66 + 0.3 * pulse), maxf(2.6, rad * 0.13), true)
			draw_circle(c + Vector2(0, -rad * 0.62), maxf(2.6, rad * 0.12), _alpha(rcol, 0.85))
	# Rebel standards at the capital of each active civil war.
	for rv: RevoltState in world.revolts:
		if rv.status != "active":
			continue
		var rp: Vector2 = _revolt_pos(rv)
		if rp.x < -50.0 or rp.y < -50.0 or rp.x > size.x + 50.0 or rp.y > size.y + 50.0:
			continue
		var rsz: float = _revolt_size(rad)
		var rpulse: float = 0.5 + 0.5 * sin(_time * 5.0 + float(rv.id)) if not reduced_motion else 0.75
		draw_circle(rp + Vector2(rsz * 0.4, 0.0), rsz * 1.35, Color(0.08, 0.02, 0.02, 0.4))
		draw_circle(rp + Vector2(rsz * 0.4, 0.0), rsz * 1.15, Color(0.98, 0.25, 0.18, 0.16 + 0.14 * rpulse))
		draw_line(rp + Vector2(0, rsz * 1.2), rp + Vector2(0, -rsz * 1.35), Color(0.06, 0.04, 0.03, 0.92), maxf(3.2, rsz * 0.25), true)
		draw_line(rp + Vector2(0, rsz * 1.2), rp + Vector2(0, -rsz * 1.35), Color("#f2e3c2"), maxf(1.8, rsz * 0.15), true)
		var rwave: float = sin(_time * 5.0 + float(rv.id)) * rsz * 0.1 if not reduced_motion else 0.0
		var rflag: PackedVector2Array = PackedVector2Array([
			rp + Vector2(0, -rsz * 1.35), rp + Vector2(rsz * 1.6, -rsz * 0.86 + rwave),
			rp + Vector2(rsz * 1.34, -rsz * 0.36 + rwave), rp + Vector2(rsz * 1.5, -rsz * 0.08 + rwave),
			rp + Vector2(0, -rsz * 0.38)
		])
		draw_colored_polygon(rflag, Color("#ff5544"))
		draw_polyline(PackedVector2Array([rflag[0], rflag[1], rflag[2], rflag[3], rflag[4], rflag[0]]), Color(0.1, 0.03, 0.02, 0.9), maxf(1.8, rsz * 0.11), true)
		draw_circle(rp + Vector2(rsz * 0.55, -rsz * 0.82), maxf(2.4, rsz * 0.2), Color("#ffe2ad"))
		draw_circle(rp + Vector2(0, -rsz * 1.38), maxf(2.2, rsz * 0.16), Color("#fff0c8"))
		var rcap_y: float = rp.y + rsz * 1.5 + float(UITheme.fs(11)) * 0.7
		var rrect: Rect2 = _pill_rect(Vector2(rp.x, rcap_y), "REVOLT", 11.5)
		var rdy: float = _claim_label_rect(rrect, label_rects, rrect.size.y + 4.0)
		_military_pill(Vector2(rp.x, rcap_y + rdy), "REVOLT", 11.5, Color("#ffe1d2"), Color(1.0, 0.4, 0.32, 0.85), Color(0.12, 0.04, 0.035, 0.9))
	# Marching routes.
	for a2: ArmyState in world.armies:
		if not a2.active or a2.path_index + 1 >= a2.path.size():
			continue
		var pts: PackedVector2Array = PackedVector2Array()
		for pi: int in range(a2.path_index, a2.path.size()):
			var pr: RegionState = world.region(a2.path[pi])
			if pr != null:
				pts.append(_screen_center(pr))
		if pts.size() >= 2:
			var ac: CivilizationState = world.civ(a2.civ_id)
			var route_col: Color = UITheme.civ_color(ac) if ac != null else UITheme.accent()
			draw_polyline(pts, Color(0.04, 0.06, 0.08, 0.35), maxf(3.4, rad * 0.14), true)
			draw_polyline(pts, _alpha(route_col.lightened(0.15), 0.72), maxf(2.0, rad * 0.085), true)
			var nxt: RegionState = world.region(a2.path[a2.path_index + 1])
			if nxt != null:
				var np: Vector2 = _screen_center(nxt)
				var dir: Vector2 = (np - pts[0]).normalized() if pts[0].distance_to(np) > 1.0 else Vector2.RIGHT
				var tip: Vector2 = np - dir * rad * 0.55
				draw_colored_polygon(PackedVector2Array([tip + dir * rad * 0.26, tip + Vector2(-dir.y, dir.x) * rad * 0.17, tip - Vector2(-dir.y, dir.x) * rad * 0.17]), _alpha(route_col.lightened(0.2), 0.95))
	# Armies.
	var name_rects: Array[Rect2] = []
	for a: ArmyState in world.armies:
		if not a.active or a.strength < 0.5:
			continue
		var p: Vector2 = _army_screen_pos(a)
		if p.x < -50.0 or p.y < -50.0 or p.x > size.x + 50.0 or p.y > size.y + 50.0:
			continue
		var civ: CivilizationState = world.civ(a.civ_id)
		var col: Color = UITheme.civ_color(civ) if civ != null else Color("#d9c07a")
		if civ != null and civ.is_rebel:
			col = col.lightened(0.12)
		var unit: float = unit_rad
		var bob: float = sin(_time * 3.0 + float(a.id) * 1.3) * unit * 0.1 if not reduced_motion else 0.0
		var sel_a: bool = str(selected.get("type", "")) == "army" and int(selected.get("id", -1)) == a.id
		var hov_a: bool = _hover_army == a.id
		if a.status == "march" and not reduced_motion:
			for di: int in range(2):
				var dp: float = fmod(_time * 26.0 + float(di) * 9.0, 16.0)
				draw_circle(p + Vector2(unit * 0.5 + dp, unit * 0.8 + float(di) * 2.2), maxf(1.4, unit * 0.12), _alpha(Color(0.95, 0.88, 0.7), 0.4))
		if sel_a or hov_a:
			draw_arc(p + Vector2(0, bob), unit * 1.4 + pulse * 2.0, 0.0, TAU, 24, Color(0, 0, 0, 0.58), maxf(4.4, unit * 0.32), true)
			draw_arc(p + Vector2(0, bob), unit * 1.4 + pulse * 2.0, 0.0, TAU, 24, UITheme.accent(), maxf(2.2, unit * 0.15), true)
		draw_circle(p + Vector2(0, unit * 0.98), unit * 0.84, Color(0.03, 0.05, 0.07, 0.38))
		var body_c: Vector2 = p + Vector2(0, unit * 0.24 + bob)
		draw_circle(body_c, unit * 0.84, Color(0.035, 0.05, 0.07, 0.92))
		draw_circle(body_c, unit * 0.72, col.darkened(0.1))
		for fi: int in range(3):
			var fx: float = (float(fi) - 1.0) * unit * 0.42
			var step: float = sin(_time * 6.0 + float(fi) * 1.7 + float(a.id)) * unit * 0.12 if (a.status == "march" and not reduced_motion) else 0.0
			var fp: Vector2 = p + Vector2(fx, unit * 0.6 + bob + absf(step))
			draw_circle(fp, unit * 0.16, Color("#f4e0c4"))
			draw_line(fp + Vector2(0, unit * 0.12), fp + Vector2(step * 0.7, unit * 0.46), col.darkened(0.25), maxf(2.0, unit * 0.17), true)
		var pole_top: Vector2 = p + Vector2(-unit * 0.56, -unit * 1.34 + bob)
		var pole_bottom: Vector2 = p + Vector2(-unit * 0.56, unit * 0.66 + bob)
		draw_line(pole_bottom, pole_top, Color(0.04, 0.06, 0.08, 0.88), maxf(2.8, unit * 0.2), true)
		draw_line(pole_bottom, pole_top, Color("#e9dbbf"), maxf(1.4, unit * 0.11), true)
		var wave: float = sin(_time * 5.0 + float(a.id)) * unit * 0.09 if not reduced_motion else 0.0
		var flag_pts: PackedVector2Array = PackedVector2Array([
			pole_top, pole_top + Vector2(unit * 1.22, unit * 0.08 + wave),
			pole_top + Vector2(unit * 0.98, unit * 0.48 + wave), pole_top + Vector2(unit * 1.14, unit * 0.86 + wave),
			pole_top + Vector2(0, unit * 0.66)
		])
		draw_colored_polygon(flag_pts, col)
		draw_polyline(PackedVector2Array([flag_pts[0], flag_pts[1], flag_pts[2], flag_pts[3], flag_pts[4], flag_pts[0]]), Color(0.04, 0.06, 0.08, 0.92), maxf(1.8, unit * 0.12), true)
		if civ != null and civ.is_rebel:
			draw_line(pole_top + Vector2(unit * 0.08, unit * 0.42), pole_top + Vector2(unit * 1.0, unit * 0.42), Color("#ffde9c"), maxf(1.8, unit * 0.12), true)
		draw_circle(p + Vector2(-unit * 0.56, -unit * 1.37 + bob), maxf(2.2, unit * 0.15), Color("#fff0c8"))
		draw_circle(body_c, unit * 0.4, Color(0.05, 0.07, 0.1, 0.94))
		draw_arc(body_c, unit * 0.4, 0.0, TAU, 18, col.lightened(0.35), maxf(1.8, unit * 0.14), true)
		draw_circle(body_c, unit * 0.15, col.lightened(0.4))
		# Strength plate: the manpower number sits inside the dark plate above
		# the strength and morale bars so it never collides with the banner or
		# the emblem, and stays readable at every zoom level.
		var fs_num_i: int = UITheme.fs(int(round(fs_num)))
		var num_h: float = float(fs_num_i) + 2.0
		var bar_w: float = maxf(unit * 2.3, 34.0)
		var bar_h: float = maxf(4.0, unit * 0.24)
		var mh: float = maxf(2.5, bar_h * 0.62)
		var plate_w: float = bar_w + 8.0
		var plate_h: float = num_h + bar_h + mh + 10.0
		var plate_x: float = p.x - plate_w * 0.5
		var plate_y: float = p.y + unit * 1.28
		draw_style_box(UIKit.sb(Color(0.03, 0.045, 0.06, 0.88), Color(0.0, 0.0, 0.0, 0.0), 5, 0), Rect2(plate_x, plate_y, plate_w, plate_h))
		_military_font_text(Vector2(plate_x, plate_y + float(fs_num_i) + 1.0), str(int(round(a.strength))), plate_w, fs_num, Color("#fff6dc"))
		var bx: float = p.x - bar_w * 0.5
		var by: float = plate_y + num_h + 3.0
		# Strength is absolute manpower, not a share of itself: the bar grows with
		# the army's size and shrinks when attrition or losses thin its ranks.
		var s_ratio: float = clampf(float(a.strength) / (float(a.strength) + 120.0), 0.0, 1.0)
		draw_rect(Rect2(bx, by, bar_w, bar_h), Color(0.06, 0.08, 0.1, 0.92))
		draw_rect(Rect2(bx + 1.0, by + 1.0, (bar_w - 2.0) * s_ratio, bar_h - 2.0), Color("#62c276") if s_ratio > 0.4 else Color("#e3a24a"))
		draw_rect(Rect2(bx, by + bar_h + 1.5, bar_w, mh), Color(0.06, 0.08, 0.1, 0.9))
		draw_rect(Rect2(bx + 1.0, by + bar_h + 2.0, (bar_w - 2.0) * clampf(a.morale, 0.0, 1.0), maxf(1.2, mh - 1.5)), Color("#7fb6e6"))
		if zoom_ratio >= 1.45 or sel_a or hov_a:
			var short_name: String = a.display_name() if (sel_a or hov_a or a.name == "") else a.name
			var name_y: float = plate_y + plate_h + float(UITheme.fs(int(round(fs_name)))) + 4.0
			var name_w: float = unit * 6.4
			var name_rect: Rect2 = Rect2(p.x - name_w * 0.5, name_y - float(UITheme.fs(int(round(fs_name)))), name_w, float(UITheme.fs(int(round(fs_name)))) + 4.0)
			var collides: bool = false
			for prev_rect: Rect2 in name_rects:
				if prev_rect.intersects(name_rect):
					collides = true
					break
			if sel_a or hov_a or not collides:
				name_rects.append(name_rect)
				_military_font_text(Vector2(p.x - unit * 3.2, name_y), short_name, unit * 6.4, fs_name, _alpha(Color("#f7eedb"), 0.96 if (sel_a or hov_a) else 0.86))
		if a.status == "fighting":
			draw_circle(p + Vector2(unit * 0.98, -unit * 1.0 + bob), unit * 0.3, Color(0.06, 0.04, 0.04, 0.9))
			draw_circle(p + Vector2(unit * 0.98, -unit * 1.0 + bob), unit * 0.2, Color("#ff7a52"))
		elif a.status == "siege":
			draw_circle(p + Vector2(unit * 0.98, -unit * 1.0 + bob), unit * 0.32, Color(0.06, 0.04, 0.04, 0.88))
			draw_arc(p + Vector2(unit * 0.98, -unit * 1.0 + bob), unit * 0.24, 0.0, TAU, 14, Color("#ffb04a"), maxf(2.0, unit * 0.14), true)
		elif a.status == "march":
			draw_circle(p + Vector2(unit * 0.98, -unit * 1.0 + bob), unit * 0.3, Color(0.06, 0.04, 0.04, 0.86))
			draw_colored_polygon(PackedVector2Array([p + Vector2(unit * 0.76, -unit * 1.04 + bob), p + Vector2(unit * 1.12, -unit * 1.16 + bob), p + Vector2(unit * 1.04, -unit * 0.82 + bob)]), Color("#8fe3a0"))
	# Siege rings and progress labels under the settlement name.
	var drawn_sieges: Dictionary = {}
	for a3: ArmyState in world.armies:
		if not a3.active or a3.besieging_settlement_id < 0 or drawn_sieges.has(a3.besieging_settlement_id):
			continue
		drawn_sieges[a3.besieging_settlement_id] = true
		var ss: SettlementState = world.settlement(a3.besieging_settlement_id)
		if ss == null:
			continue
		var sr: RegionState = world.region(ss.region_id)
		if sr == null:
			continue
		var sc: Vector2 = _screen_center(sr)
		if sc.x < -rad * 2.0 or sc.y < -rad * 2.0 or sc.x > size.x + rad * 2.0 or sc.y > size.y + rad * 2.0:
			continue
		var ring_r: float = rad * (0.9 + 0.035 * pulse)
		draw_arc(sc, ring_r, 0.0, TAU, 34, Color(0.06, 0.04, 0.025, 0.82), maxf(5.2, rad * 0.21), true)
		draw_arc(sc, ring_r, -PI * 0.5, -PI * 0.5 + TAU * clampf(a3.siege_progress / 100.0, 0.0, 1.0), 34, Color("#ffb04a"), maxf(3.2, rad * 0.13), true)
		var siege_civ: CivilizationState = world.civ(a3.civ_id)
		var siege_col: Color = UITheme.civ_color(siege_civ) if siege_civ != null else Color("#ff9d3d")
		for si: int in range(4):
			var sang: float = TAU * float(si) / 4.0 + _time * 0.35
			draw_circle(sc + Vector2(cos(sang), sin(sang)) * ring_r, maxf(2.6, rad * 0.095), Color(0.05, 0.04, 0.03, 0.85))
			draw_circle(sc + Vector2(cos(sang), sin(sang)) * ring_r, maxf(1.8, rad * 0.065), siege_col.lightened(0.2))
		var s_label_y: float = sc.y + _settle_radius(ss, rad) * 1.08 + 7.0 + float(UITheme.fs(11)) + 20.0
		var stext: String = "Siege %d%%" % int(round(a3.siege_progress))
		var srect: Rect2 = _pill_rect(Vector2(sc.x, s_label_y), stext, 12.5)
		var sdy: float = _claim_label_rect(srect, label_rects, srect.size.y + 4.0)
		_military_pill(Vector2(sc.x, s_label_y + sdy), stext, 12.5, Color("#ffe0a8"), Color(1.0, 0.62, 0.24, 0.82), Color(0.09, 0.06, 0.035, 0.9))
	# Battles: animated clashes and recent outcomes.
	for b: BattleState in world.battles:
		var active_b: bool = b.status == "active"
		var sel_b: bool = str(selected.get("type", "")) == "battle" and int(selected.get("id", -1)) == b.id
		var hov_b: bool = _hover_battle == b.id
		var end_m: int = b.end_year * 12 + b.end_month
		var age_m: int = now_m - end_m
		if not active_b and age_m > 24 and not sel_b:
			continue
		var bp: Vector2 = _battle_screen_pos(b)
		if bp.x < -70.0 or bp.y < -70.0 or bp.x > size.x + 70.0 or bp.y > size.y + 70.0:
			continue
		var br: float = clampf(rad * 0.46, 16.0, 30.0)
		var aciv_b: CivilizationState = world.civ(b.attacker_civ)
		var dciv_b: CivilizationState = world.civ(b.defender_civ)
		var acol_b: Color = UITheme.civ_color(aciv_b) if aciv_b != null else Color("#e0705a")
		var dcol_b: Color = UITheme.civ_color(dciv_b) if dciv_b != null else Color("#5a8fe0")
		if active_b:
			var bpulse: float = 0.5 + 0.5 * sin(_time * 9.0 + float(b.id)) if not reduced_motion else 0.7
			var flick: float = 0.72 + 0.28 * bpulse
			draw_circle(bp, br * (1.42 + bpulse * 0.26), Color(0.95, 0.3, 0.14, 0.24 * flick))
			draw_circle(bp, br * 1.1, Color(0.05, 0.035, 0.035, 0.94))
			draw_arc(bp, br * 1.06, PI * 0.55, PI * 1.45, 18, acol_b.lightened(0.18), maxf(3.6, br * 0.2), true)
			draw_arc(bp, br * 1.06, -PI * 0.45, PI * 0.45, 18, dcol_b.lightened(0.18), maxf(3.6, br * 0.2), true)
			draw_arc(bp, br * 1.18, 0.0, TAU, 30, Color("#ff9a52"), maxf(1.8, br * 0.09), true)
			var sw: float = br * 0.68
			for side: int in [-1, 1]:
				var pivot: Vector2 = bp + Vector2(float(side) * br * 0.16, 0)
				var ang: float = float(side) * (0.55 + bpulse * 0.3)
				var tip: Vector2 = pivot + Vector2(cos(-PI * 0.5 + ang), sin(-PI * 0.5 + ang)) * sw * 1.3
				var hilt: Vector2 = pivot + Vector2(cos(PI * 0.5 + ang), sin(PI * 0.5 + ang)) * sw * 0.68
				draw_line(hilt, tip, Color(0.04, 0.03, 0.03, 0.88), maxf(4.6, br * 0.23), true)
				draw_line(hilt, tip, Color("#f7edd6"), maxf(2.6, br * 0.13), true)
				var gd: Vector2 = Vector2(cos(-PI * 0.5 + ang), sin(-PI * 0.5 + ang))
				draw_line(hilt - Vector2(-gd.y, gd.x) * br * 0.2, hilt + Vector2(-gd.y, gd.x) * br * 0.2, Color("#d9a441"), maxf(2.2, br * 0.11), true)
			draw_circle(bp, br * (0.26 + 0.12 * bpulse), Color(1.0, 0.86, 0.42, 0.95 * flick))
			if not reduced_motion:
				var charge: float = fmod(_time * 1.6 + float(b.id) * 0.37, 1.0)
				for side: int in [-1, 1]:
					var ccol: Color = acol_b if side < 0 else dcol_b
					var cxp: float = bp.x + float(side) * br * (1.95 - charge * 0.72)
					var cyp: float = bp.y + sin(_time * 7.0 + float(side) * 1.4 + float(b.id)) * br * 0.16
					draw_circle(Vector2(cxp, cyp), maxf(2.8, br * 0.19), Color(0.04, 0.04, 0.05, 0.88))
					draw_circle(Vector2(cxp, cyp), maxf(1.9, br * 0.13), ccol.lightened(0.25))
				for sp: int in range(4):
					var sa: float = float(sp) * TAU / 4.0 + _time * 2.7 + float(b.id)
					var sdist: float = br * (0.52 + 0.45 * bpulse) + 3.0
					draw_circle(bp + Vector2(cos(sa), sin(sa)) * sdist, maxf(1.4, br * 0.075), Color(1.0, 0.72, 0.3, 0.85))
			var bly: float = bp.y + br * 1.42 + 16.0 + float(battle_label_dy.get(b.id, 0.0))
			_military_pill(Vector2(bp.x, bly), "Battle of %s" % b.place_name(world), fs_battle, Color("#ffe2bd"), Color(1.0, 0.58, 0.3, 0.88), Color(0.085, 0.045, 0.035, 0.92))
			_military_font_text(Vector2(bp.x - 110.0, bly + 14.0 + float(UITheme.fs(int(round(fs_label)))) * 0.45), "Round %d · %d losses" % [maxi(1, b.rounds), b.losses_att + b.losses_def], 220.0, fs_label, Color("#ffe3c8"))
		else:
			var wc: CivilizationState = world.civ(b.winner_civ)
			var wcol: Color = UITheme.civ_color(wc) if wc != null else UITheme.accent()
			var show_outcome: bool = age_m <= 2 or sel_b or hov_b
			if show_outcome:
				draw_circle(bp, br * 1.12, Color(0.045, 0.06, 0.075, 0.86))
				draw_arc(bp, br * 1.08, 0.0, TAU, 26, Color(0.04, 0.06, 0.08, 0.9), maxf(4.0, br * 0.2), true)
				draw_arc(bp, br * 1.08, 0.0, TAU, 26, wcol.lightened(0.25), maxf(2.8, br * 0.13), true)
				draw_circle(bp, br * 0.62, wcol.darkened(0.25))
				for si2: int in range(5):
					var sa2: float = -PI * 0.5 + TAU * float(si2) / 5.0
					var sa3: float = sa2 + TAU / 10.0
					draw_line(bp + Vector2(cos(sa2), sin(sa2)) * br * 0.72, bp + Vector2(cos(sa3), sin(sa3)) * br * 0.3, Color("#fff0cc"), maxf(2.4, br * 0.13), true)
				draw_circle(bp, br * 0.16, Color("#fff4d8"))
			else:
				# Old outcomes fade to a quiet small ring so they do not cover districts,
				# occupation hatching, settlement labels or living armies.
				draw_circle(bp, br * 0.66, Color(0.045, 0.06, 0.075, 0.78))
				draw_arc(bp, br * 0.64, 0.0, TAU, 22, Color(0.04, 0.06, 0.08, 0.85), maxf(2.6, br * 0.13), true)
				draw_arc(bp, br * 0.64, 0.0, TAU, 22, wcol.lightened(0.2), maxf(1.8, br * 0.09), true)
				draw_circle(bp, br * 0.2, wcol.lightened(0.25))
			# Outcome pills stay loud for a couple of months, then the marker
			# quiets down to a ring so recent battles never bury the map.
			if show_outcome:
				var oly: float = bp.y + br * 1.42 + 16.0 + float(battle_label_dy.get(b.id, 0.0))
				_military_pill(Vector2(bp.x, oly), "%s won" % (wc.name if wc != null else "Victory"), fs_battle, Color("#fff2d8"), wcol.lightened(0.3), Color(0.06, 0.07, 0.07, 0.9))
				_military_font_text(Vector2(bp.x - 110.0, oly + 14.0 + float(UITheme.fs(int(round(fs_label)))) * 0.45), "%d losses · %d rounds" % [b.losses_att + b.losses_def, maxi(1, b.rounds)], 220.0, fs_label, Color("#f3e6cf"))
		if sel_b or hov_b:
			draw_arc(bp, br * 1.5 + pulse * 2.0, 0.0, TAU, 28, Color(0, 0, 0, 0.58), 4.4, true)
			draw_arc(bp, br * 1.5 + pulse * 2.0, 0.0, TAU, 28, UITheme.accent(), 2.4, true)


func _detail_zoom() -> bool:
	if _use_3d_active():
		return zoom >= fit_zoom * 3.2
	return zoom >= fit_zoom * 1.12 and quality != "low"


func _citizens_visible(rad: float) -> bool:
	if _use_3d_active():
		return interactive and show_citizens and zoom >= fit_zoom * 3.0
	return interactive and show_citizens and quality != "low" and rad >= 6.5 and zoom >= fit_zoom * 0.92


func _citizen_offset(idx: int, c: Dictionary, rad: float) -> Vector2:
	var look: float = float(c.get("look", idx * 37 + 11))
	var dir: float = 1.0 if idx % 2 == 0 else -1.0
	var ang: float = look * 1.7 + _time * (0.24 + 0.045 * fmod(look, 5.0)) * dir
	var orbit: float = 0.38 + 0.11 * fmod(look, 4.0)
	var bob: float = sin(_time * 3.1 + look) * 0.04
	return Vector2(cos(ang) * orbit, sin(ang) * 0.56 * orbit + bob)


func _citizen_screen_pos(s: SettlementState, c: Dictionary, idx: int, c_screen: Vector2, rad: float) -> Vector2:
	var sr: float = _settle_radius(s, rad)
	return c_screen + Vector2(0, rad * 0.08) + _citizen_offset(idx, c, sr)


func _citizen_at(pos: Vector2) -> int:
	if world == null or not _citizens_visible(R * zoom):
		return -1
	if _use_3d_active():
		return view3d.citizen_at_screen(pos)
	var best: int = -1
	var best_d: float = 10.0
	for s: SettlementState in world.settlements:
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var c_screen: Vector2 = _screen_center(r)
		if c_screen.distance_to(pos) > R * zoom * 1.6:
			continue
		var rad: float = R * zoom
		var pick_roster: Array = _citizen_list(s)
		for i: int in range(pick_roster.size()):
			if typeof(pick_roster[i]) != TYPE_DICTIONARY:
				continue
			var c: Dictionary = pick_roster[i]
			if not bool(c.get("alive", true)):
				continue
			var cp: Vector2 = _citizen_screen_pos(s, c, i, c_screen, rad)
			var d: float = cp.distance_to(pos)
			if d < best_d:
				best_d = d
				best = int(c.get("id", -1))
	return best


func _building_at(pos: Vector2) -> Array:
	if world == null or not _detail_zoom():
		return []
	if _use_3d_active():
		return view3d.building_at_screen(pos)
	var rad: float = R * zoom
	for s: SettlementState in world.settlements:
		var feat: Dictionary = _settle_feat.get(s.id, {})
		if feat.is_empty():
			continue
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var cs: Vector2 = _screen_center(r)
		if cs.distance_to(pos) > rad * 1.9:
			continue
		var sr: float = _settle_radius(s, rad)
		for st_v: Variant in feat.get("structures", []):
			var st: Dictionary = st_v
			var p: Vector2 = cs + _polar(float(st["a"]), float(st["d"]) * sr * 0.92)
			if p.distance_to(pos) < maxf(11.0, sr * 0.34):
				return [s.id, str(st["bid"])]
	return []


func _settlement_at(pos: Vector2) -> int:
	if world == null:
		return -1
	var best: int = -1
	var best_d: float = 1e9
	var rad: float = R * zoom
	for s: SettlementState in world.settlements:
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var c: Vector2 = _screen_center(r)
		var sr: float = maxf(13.0, _settle_radius(s, rad) * 1.15)
		var d: float = pos.distance_to(c)
		if d < sr and d < best_d:
			best_d = d
			best = s.id
	return best


func _region_at(pos: Vector2) -> int:
	if world == null:
		return -1
	var p: Vector2 = (pos - pan) / zoom
	if _use_3d_active() and view3d.is_terrain_ready():
		p = view3d.ground_map_at(pos)
	var step_x: float = SQ3 * R
	var row_est: float = (p.y - R * 1.15) / (1.5 * R)
	var r_est: int = int(round(row_est))
	var best: int = -1
	var best_d: float = R * 1.02
	for dy: int in range(-1, 2):
		var yy: int = r_est + dy
		if yy < 0 or yy >= world.height:
			continue
		var xf: float = (p.x - step_x * 0.5) / step_x - 0.5 * float(yy & 1)
		var xx0: int = int(floor(xf))
		for dx: int in range(-1, 2):
			var xx: int = xx0 + dx
			if xx < 0 or xx >= world.width:
				continue
			var r: RegionState = world.region_at(xx, yy)
			if r == null:
				continue
			var d: float = p.distance_to(_base_center(r))
			if d < best_d:
				best_d = d
				best = r.id
	return best


func _process(delta: float) -> void:
	if world == null or bake_mode:
		return
	if not live_paused:
		_feat_check_accum += delta
		if _feat_check_accum >= 0.75:
			_feat_check_accum = 0.0
			_check_settlement_features()
			if _bake_vp != null and _compute_bake_content_sig() != _bake_content_sig:
				_bake_dirty = true
	var cam_moved: bool = false
	var pan_before: Vector2 = pan
	var zoom_before: float = zoom
	if not reduced_motion and not live_paused:
		_time += delta
		_select_pulse = 0.5 + 0.5 * sin(_time * 3.0)
	# Follow camera or focus easing. This runs even with reduced motion, where
	# the camera snaps to the followed target instead of easing toward it.
	if not _follow_target.is_empty():
		var wp: Vector2 = _follow_world_point()
		if _follow_target.has("type"):
			# Following a citizen zooms in to street level so their routine is visible.
			if str(_follow_target.get("type", "")) == "citizen":
				var close_z: float = fit_zoom * (12.0 if _use_3d_active() else 3.0)
				if zoom < close_z - 0.001:
					var zstep: float = 1.0 if reduced_motion else clampf(delta * 3.2, 0.0, 1.0)
					zoom = lerpf(zoom, close_z, zstep)
			var desired: Vector2 = _view_center() - wp * zoom
			if reduced_motion:
				pan = desired
			else:
				pan = pan.lerp(desired, clampf(delta * 5.0, 0.0, 1.0))
			_cam_target_pan = pan
			_cam_target_zoom = zoom
			_cam_easing = false
	elif _cam_easing:
		if reduced_motion:
			zoom = _cam_target_zoom
			pan = _cam_target_pan
			_cam_easing = false
		else:
			zoom = lerpf(zoom, _cam_target_zoom, clampf(delta * 10.0, 0.0, 1.0))
			pan = pan.lerp(_cam_target_pan, clampf(delta * 10.0, 0.0, 1.0))
			if absf(zoom - _cam_target_zoom) < 0.001 and pan.distance_to(_cam_target_pan) < 0.6:
				zoom = _cam_target_zoom
				pan = _cam_target_pan
				_cam_easing = false
	cam_moved = pan.distance_to(pan_before) > 0.01 or absf(zoom - zoom_before) > 0.0001
	_maybe_update_bake()
	if live_paused:
		if cam_moved:
			queue_redraw()
		return
	if reduced_motion:
		if cam_moved:
			queue_redraw()
		return
	if not interactive:
		# Title backdrop: the baked layer is static, so skip continuous redraws.
		return
	_redraw_accum += delta
	var interval: float = 0.05 if quality == "high" else (0.08 if quality == "medium" else 0.14)
	if _redraw_accum >= interval:
		_redraw_accum = 0.0
		queue_redraw()


func _bake_pixel_scale() -> float:
	var vis: Vector2 = get_viewport().get_visible_rect().size
	if vis.x < 10.0:
		return 1.0
	var win: Vector2 = Vector2(DisplayServer.window_get_size())
	if win.x < 10.0:
		return 1.0
	return clampf(win.x / vis.x, 0.75, 3.0)


func _compute_bake_content_sig() -> String:
	if world == null:
		return ""
	var h: int = 17
	h = h * 31 + layer.hash()
	h = h * 31 + quality.hash()
	h = h * 31 + world.settlements.size()
	for s: SettlementState in world.settlements:
		var pop_flags: int = (1 if s.population >= 150.0 else 0) + (2 if s.population >= 360.0 else 0) + (4 if s.population >= 500.0 else 0)
		h = h * 31 + s.id * 7 + s.civ_id * 13 + s.tier.hash() % 1009 + pop_flags * 3 + (1 if s.infrastructure >= 68.0 else 0) * 5
		h = h * 31 + int(round(s.infrastructure / 10.0)) + s.monuments.size() * 11
	for c: CivilizationState in world.civs:
		if c.alive:
			h = h * 31 + c.id * 3 + c.capital_id * 5 + c.society_type.hash() % 997 + c.government.hash() % 991
			h = h * 31 + (1 if c.clergy_power > 0.48 else 0) * 7 + c.culture_id.hash() % 983 + c.religion_id * 17
			h = h * 31 + c.denomination_id * 23
	h = h * 31 + (1 if _is_data_layer() else 0)
	if not _is_data_layer():
		for r: RegionState in world.regions:
			h = h * 31 + r.owner * 3 + (r.anomaly.hash() % 499 if r.anomaly != "" else 0) + (1 if r.lake else 0) * 2
			# Forest cover, soil colour and terrain details are painted into the bake.
			h = h * 31 + int(round(r.forest * 16.0)) * 3 + int(round(r.soil_health * 16.0)) * 5
	if layer == "environment":
		for r: RegionState in world.regions:
			if r.land:
				h = h * 31 + int(round(r.moisture * 24.0)) * 7 + int(round(r.soil_health * 16.0)) * 5 + int(round(r.forest * 16.0)) * 3
				if r.anomaly != "":
					h = h * 31 + r.anomaly.hash() % 499
	if layer == "trade" or layer == "economy":
		for rt: TradeRouteState in world.trade_routes:
			h = h * 31 + rt.a_settlement * 7 + rt.b_settlement * 11 + rt.a_civ * 3 + rt.b_civ * 5 + (1 if rt.active else 0) * 2 + int(round(rt.value * 4.0))
	return str(h) + ":" + _settle_sig


func _maybe_update_bake() -> void:
	if _bake_vp == null or size.x < 8.0 or size.y < 8.0:
		return
	if _bake_map.zoom != zoom or _bake_map.pan != pan or _bake_map.size != size:
		_bake_dirty = true
	if bake_paused:
		_update_bake_rect_transform()
		return
	if not _bake_dirty:
		_update_bake_rect_transform()
		return
	var now: int = Time.get_ticks_msec()
	var moving: bool = _pressing or _cam_easing or not _follow_target.is_empty()
	var min_wait: int = BAKE_MIN_INTERVAL_MS if moving else 260
	if _bake_camera_zoom > 0.0 and now - _bake_last_ms < min_wait:
		_update_bake_rect_transform()
		return
	_bake_now()
	_update_bake_rect_transform()


func _bake_now() -> void:
	if _bake_map == null or world == null:
		return
	_bake_last_ms = Time.get_ticks_msec()
	_bake_dirty = false
	_bake_content_sig = _compute_bake_content_sig()
	var ps: float = _bake_pixel_scale()
	var px: Vector2i = Vector2i(clampi(int(round(size.x * ps)), 64, 4096), clampi(int(round(size.y * ps)), 64, 4096))
	if _bake_vp.size != px:
		_bake_vp.size = px
	_bake_vp.size_2d_override = Vector2i(maxi(8, int(round(size.x))), maxi(8, int(round(size.y))))
	_bake_vp.size_2d_override_stretch = true
	var bm: WorldMap = _bake_map
	bm.world = world
	bm.layer = layer
	bm.zoom = zoom
	bm.fit_zoom = fit_zoom
	bm.pan = pan
	bm.quality = quality
	bm.show_citizens = false
	bm.show_weather = false
	bm.reduced_motion = true
	bm.selected = {"type": "world", "id": -1}
	bm.chrome = chrome
	bm.position = Vector2.ZERO
	bm.size = size
	bm._features = _features
	bm._settle_feat = _settle_feat
	bm._water_dirs = _water_dirs
	bm._settle_sig = _settle_sig
	bm.queue_redraw()
	_bake_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_bake_camera_pan = pan
	_bake_camera_zoom = zoom


func _update_bake_rect_transform() -> void:
	if _bake_rect == null or _bake_camera_zoom <= 0.0:
		return
	var ratio: float = zoom / maxf(_bake_camera_zoom, 0.0001)
	if absf(ratio - 1.0) < 0.00001 and pan.is_equal_approx(_bake_camera_pan):
		_bake_rect.position = Vector2.ZERO
		_bake_rect.scale = Vector2.ONE
	else:
		_bake_rect.position = pan - _bake_camera_pan * ratio
		_bake_rect.scale = Vector2(ratio, ratio)
	_bake_rect.size = size


func _follow_world_point() -> Vector2:
	if world == null:
		return Vector2.ZERO
	var t: String = str(_follow_target.get("type", ""))
	var id: int = int(_follow_target.get("id", -1))
	if t == "settlement":
		var s: SettlementState = world.settlement(id)
		if s != null:
			var r: RegionState = world.region(s.region_id)
			if r != null:
				return _base_center(r)
	elif t == "citizen":
		if _use_3d_active():
			var cp3: Vector2 = view3d.citizen_map_pos(int(_follow_target.get("sid", -1)), id)
			if cp3.x > -0.5:
				return cp3
		var s2: SettlementState = SocietySim.citizen_settlement(world, id)
		if s2 == null:
			s2 = world.settlement(int(_follow_target.get("sid", -1)))
		if s2 != null:
			var r2: RegionState = world.region(s2.region_id)
			if r2 != null:
				return _base_center(r2)
	elif t == "civ":
		var c: CivilizationState = world.civ(id)
		if c != null and c.alive:
			var cap: SettlementState = world.settlement(c.capital_id)
			if cap != null:
				var r3: RegionState = world.region(cap.region_id)
				if r3 != null:
					return _base_center(r3)
	elif t == "army":
		var fa: ArmyState = world.army(id)
		if fa != null:
			var far: RegionState = world.region(fa.region_id)
			if far != null:
				return _base_center(far)
	elif t == "battle":
		var fb: BattleState = world.battle(id)
		if fb != null:
			var fbr: RegionState = world.region(fb.region_id)
			if fbr != null:
				return _base_center(fbr)
	elif t == "revolt":
		var frv: RevoltState = world.revolt(id)
		if frv != null:
			var frs: SettlementState = world.settlement(frv.seed_settlement_id)
			if frs != null:
				var frr: RegionState = world.region(frs.region_id)
				if frr != null:
					return _base_center(frr)
	elif t == "notable":
		var c2: CivilizationState = world.civ(int(_follow_target.get("civ_id", -1)))
		if c2 != null and c2.alive:
			var r4: RegionState = null
			for s3: SettlementState in world.settlements:
				if s3.governor != null and s3.governor.id == id:
					r4 = world.region(s3.region_id)
					break
			if r4 == null:
				var cap2: SettlementState = world.settlement(c2.capital_id)
				if cap2 != null:
					r4 = world.region(cap2.region_id)
			if r4 != null:
				return _base_center(r4)
	return (_view_center() - pan) / maxf(zoom, 0.001)


# ----------------------------- DRAWING ------------------------------------

func _draw() -> void:
	if world == null:
		draw_rect(Rect2(Vector2.ZERO, size), UITheme.bg_deep())
		return
	if bake_mode:
		_draw_bake_layer()
		return
	# Static terrain and buildings live in the baked layer texture behind us;
	# this pass only draws live overlays.
	_prepare_stats()
	var rad: float = R * zoom
	var is3d: bool = _use_3d_active()
	_geo_key = "%s|%.4f|%s|%d" % [str(pan), zoom, str(size), world.tick_count]
	if layer == "trade" or layer == "economy":
		_draw_trade_flows(rad)
	_draw_selection(rad)
	_draw_settlements(rad)
	_draw_military(rad)
	_draw_settlement_labels(rad)
	if not is3d and not _is_data_layer() and quality != "low":
		_draw_traffic(rad)
		_draw_ambient_motion(rad)
	if not is3d:
		_draw_atmosphere(rad)
	if _mouse_inside and not _pressing and (_hover_region >= 0 or _hover_settlement >= 0 or _hover_citizen_id >= 0 or _hover_building_sid >= 0 or _hover_army >= 0 or _hover_battle >= 0 or _hover_revolt >= 0 or _hover_monument_sid >= 0):
		_draw_tooltip()


func _draw_bake_layer() -> void:
	_prepare_stats()
	var rad: float = R * zoom
	var view: Rect2 = Rect2(Vector2(-rad * 3.0, -rad * 3.0), size + Vector2(rad * 6.0, rad * 6.0))
	_draw_ocean(view, rad)
	_road_segments.clear()
	_draw_land(view, rad)
	_draw_layer_marks(rad)
	_draw_rivers(rad, 0.92 if not _is_data_layer() else 0.62)
	_draw_roads(rad)
	_draw_bridges(rad)
	if layer == "trade" or layer == "economy":
		_draw_trade_routes(rad)
	_draw_outlines(rad)
	_draw_settlements_baked(rad)
	_draw_monuments(rad)


func _is_data_layer() -> bool:
	return layer in ["population", "resources", "economy", "infrastructure", "trade", "environment", "climate"]


func _prepare_stats() -> void:
	if world == _stats_world and world.tick_count == _stats_tick and world.settlements.size() == _stats_count:
		return
	_stats_world = world
	_stats_tick = world.tick_count
	_stats_count = world.settlements.size()
	_max_pop = 1.0
	_max_prod = 1.0
	_label_ids.clear()
	var ranked: Array = []
	for s: SettlementState in world.settlements:
		_max_pop = maxf(_max_pop, s.population)
		_max_prod = maxf(_max_prod, s.production_value)
		ranked.append([s.population, s.id])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var keep_n: int = 18 if quality != "low" else 11
	for i: int in range(mini(keep_n, ranked.size())):
		_label_ids[int(ranked[i][1])] = true


func _biome_col(r: RegionState) -> Color:
	if not r.land:
		if r.lake:
			return LAKE_COLOR.lightened(0.06) if UITheme.high_contrast else LAKE_COLOR
		var depth: float = clampf(1.0 - r.elevation * 2.4, 0.0, 1.0)
		var oc: Color = OCEAN_SHALLOW.lerp(OCEAN_DEEP, depth)
		return oc.lightened(0.12) if UITheme.high_contrast else oc
	var col: Color = Color(str(BIOME_COLORS.get(r.biome, "#667a5a")))
	col = col.lerp(Color("#2f6e47"), clampf(r.forest * 0.32, 0.0, 0.32))
	if r.biome == "mountains" or r.elevation > 0.66:
		col = col.lerp(Color("#b9b3a6"), clampf((r.elevation - 0.58) * 1.1, 0.0, 0.42))
	col = col.lightened(clampf((r.elevation - 0.42) * 0.22, 0.0, 0.10))
	if UITheme.high_contrast:
		col = col.lightened(0.12)
	return col


func _heat(t: float, low: Color, mid: Color, high: Color) -> Color:
	var x: float = clampf(t, 0.0, 1.0)
	if x < 0.5:
		return low.lerp(mid, x * 2.0)
	return mid.lerp(high, (x - 0.5) * 2.0)


func _fill_color(r: RegionState) -> Color:
	var water: bool = not r.land
	match layer:
		"terrain":
			return _biome_col(r)
		"climate":
			if water:
				return _biome_col(r).lerp(Color("#173a52"), 0.35)
			var tn: float = clampf(((r.temperature + 8.0) / 36.0), 0.0, 1.0)
			var col: Color = Color("#3f6f9e").lerp(Color("#8fb27a"), clampf(tn * 2.0, 0.0, 1.0)) if tn < 0.5 else Color("#8fb27a").lerp(Color("#d98b4a"), (tn - 0.5) * 2.0)
			var rn: float = clampf((r.rainfall - 100.0) / 1500.0, 0.0, 1.0)
			if rn < 0.36:
				col = col.lerp(Color("#c9aa6c"), (0.36 - rn) * 1.6)
			elif rn > 0.66:
				col = col.lerp(Color("#2a6f8f"), (rn - 0.66) * 1.5)
			if r.river:
				col = col.lightened(0.06)
			return col.lightened(0.1) if UITheme.high_contrast else col
		"political":
			if water:
				return _biome_col(r).lerp(Color("#0d1a26"), 0.18)
			if r.owner >= 0:
				var civ: CivilizationState = world.civ(r.owner)
				var col2: Color = UITheme.civ_color(civ)
				return _biome_col(r).lerp(col2, 0.46).darkened(0.02)
			return _biome_col(r).lerp(Color("#3a4a53"), 0.38).darkened(0.08)
		"population":
			if water:
				return _biome_col(r).lerp(Color("#0c1620"), 0.5)
			var pop: float = 0.0
			if r.settlement_id >= 0:
				var s: SettlementState = world.settlement(r.settlement_id)
				if s != null:
					pop = s.population
			if pop <= 0.0:
				return Color("#17242e").lerp(_biome_col(r), 0.12)
			var heat: float = pow(clampf(pop / _max_pop, 0.0, 1.0), 0.55)
			return _heat(heat, Color("#1b3a55"), Color("#c7b14b"), Color("#ef6a45"))
		"resources":
			var base: Color = _biome_col(r) if not water else _biome_col(r).lerp(Color("#0c1722"), 0.4)
			return base.lerp(Color("#151f29"), 0.45)
		"economy":
			if water:
				return _biome_col(r).lerp(Color("#0b141d"), 0.55)
			if r.settlement_id >= 0:
				var s2: SettlementState = world.settlement(r.settlement_id)
				if s2 != null:
					var t: float = pow(clampf(s2.production_value / _max_prod, 0.0, 1.0), 0.6)
					return _heat(t, Color("#143229"), Color("#3c7f62"), Color("#f0c15a"))
			if r.owner >= 0:
				var civ2: CivilizationState = world.civ(r.owner)
				var cc: Color = UITheme.civ_color(civ2)
				return Color("#16242f").lerp(cc, 0.16)
			return Color("#111b24")
		"infrastructure":
			if water:
				return _biome_col(r).lerp(Color("#0b141d"), 0.55)
			if r.settlement_id >= 0:
				var s3: SettlementState = world.settlement(r.settlement_id)
				if s3 != null:
					return _heat(clampf(s3.infrastructure / 100.0, 0.0, 1.0), Color("#233245"), Color("#3f7f9e"), Color("#a6e3f2"))
			if r.owner >= 0:
				return Color("#1a2735")
			return Color("#111a23")
		"trade":
			if water:
				return _biome_col(r).lerp(Color("#091420"), 0.45)
			if r.owner >= 0:
				var civ3: CivilizationState = world.civ(r.owner)
				return _biome_col(r).lerp(Color("#0f1a25"), 0.45).lerp(UITheme.civ_color(civ3), 0.20)
			return _biome_col(r).lerp(Color("#0d1620"), 0.58)
		"culture":
			if water:
				return _biome_col(r).lerp(Color("#0b141d"), 0.30)
			if r.owner >= 0:
				var civ4: CivilizationState = world.civ(r.owner)
				if civ4 != null:
					return _biome_col(r).lerp(UITheme.culture_color(civ4.culture_id, civ4.id), 0.58).darkened(0.02)
			return _biome_col(r).lerp(Color("#2c3945"), 0.5).darkened(0.1)
		"religion":
			if water:
				return _biome_col(r).lerp(Color("#0b141d"), 0.30)
			if r.owner >= 0:
				var civ5: CivilizationState = world.civ(r.owner)
				if civ5 != null:
					return _biome_col(r).lerp(_religion_color(civ5), 0.58).darkened(0.02)
			return _biome_col(r).lerp(Color("#39424a"), 0.5).darkened(0.1)
		"society":
			if water:
				return _biome_col(r).lerp(Color("#0b141d"), 0.30)
			if r.owner >= 0:
				var civ6: CivilizationState = world.civ(r.owner)
				if civ6 != null:
					return _biome_col(r).lerp(Color(str(SOCIETY_COLORS.get(civ6.society_type, "#b98255"))), 0.58).darkened(0.02)
			return _biome_col(r).lerp(Color("#39424a"), 0.5).darkened(0.1)
		"environment":
			if water:
				var wcol: Color = _biome_col(r)
				if r.pollution > 0.12:
					wcol = wcol.lerp(Color("#5b4c70"), clampf(r.pollution * 0.8, 0.0, 0.45))
				return wcol
			var soil: Color = Color("#b08a4a").lerp(Color("#4f7f4a"), clampf((r.soil_health - 0.35) / 0.8, 0.0, 1.0))
			soil = soil.lerp(Color("#1f5a38"), clampf(r.forest, 0.0, 1.0) * 0.5)
			soil = soil.lerp(Color("#c9a55c"), clampf(0.5 - r.moisture, 0.0, 0.45) * 0.9)
			soil = soil.lerp(Color("#2d6e7d"), clampf(r.moisture - 0.62, 0.0, 0.38) * 0.8)
			soil = soil.lerp(Color("#7a5f8f"), clampf(r.pollution * 1.8, 0.0, 0.65))
			return soil
	return _biome_col(r)


func _religion_color(civ: CivilizationState) -> Color:
	var rel: Dictionary = ReligionSim.religion_by_id(world, civ.religion_id)
	if not rel.is_empty():
		var col_v: Variant = rel.get("color", "")
		if typeof(col_v) == TYPE_STRING and str(col_v) != "":
			var cc: Color = Color(str(col_v))
			if cc.a > 0.1:
				return cc
	var key: String = str(civ.religion_id)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("faith:" + key)
	var idx: int = rng.randi_range(0, RELIGION_PALETTE.size() - 1)
	return Color(RELIGION_PALETTE[idx])


func _polar(angle: float, radius: float) -> Vector2:
	return Vector2(cos(angle), sin(angle) * 0.66) * radius


func _blob_points(rid: int, c: Vector2, rad: float) -> PackedVector2Array:
	if _use_3d_active() and view3d.is_terrain_ready() and world != null:
		# Project the organic territory blob onto the 3D terrain surface.
		var r3: RegionState = world.region(rid)
		if r3 == null:
			return _hex_points(c, rad)
		var feat3: Dictionary = _features.get(rid, {})
		var blob3: Array = feat3.get("blob", [])
		var mc: Vector2 = _base_center(r3)
		var map_rad: float = rad / maxf(zoom, 0.0001)
		var pts3: PackedVector2Array = PackedVector2Array()
		var n3: int = 10
		for i3: int in range(n3):
			var ang3: float = -PI * 0.5 + TAU * float(i3) / float(n3)
			var f3: float = float(blob3[i3 % blob3.size()]) if not blob3.is_empty() else 1.0
			var mp3: Vector2 = mc + Vector2(cos(ang3), sin(ang3)) * map_rad * f3
			pts3.append(view3d.project_map(mp3.x, mp3.y, 0.35))
		return pts3
	var feat: Dictionary = _features.get(rid, {})
	var pts: PackedVector2Array = PackedVector2Array()
	if feat.is_empty():
		return _hex_points(c, rad)
	var blob: Array = feat.get("blob", [])
	var n: int = 10
	for i: int in range(n):
		var ang: float = -PI * 0.5 + TAU * float(i) / float(n)
		var f: float = float(blob[i % blob.size()]) if not blob.is_empty() else 1.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad * f)
	return pts


func _blob_loop(rid: int, c: Vector2, rad: float) -> PackedVector2Array:
	var pts: PackedVector2Array = _blob_points(rid, c, rad)
	if not pts.is_empty():
		pts.append(pts[0])
	return pts


func _has_water_neighbor(r: RegionState) -> bool:
	for nid: int in r.neighbors:
		var n: RegionState = world.region(nid)
		if n != null and not n.land and not n.lake:
			return true
	return false


func _draw_ocean(view: Rect2, rad: float) -> void:
	# Deep sea gradient backdrop.
	draw_rect(view, Color("#0c2532"))
	var bands: int = 10
	for i: int in range(bands):
		var t: float = float(i) / float(bands - 1)
		var col: Color = Color("#0c2532").lerp(Color("#123b4a"), t * 0.6)
		var y0: float = view.position.y + view.size.y * float(i) / float(bands)
		draw_rect(Rect2(Vector2(view.position.x, y0), Vector2(view.size.x, view.size.y / float(bands) + 1.0)), col)
	# Animated wave strokes.
	if not reduced_motion and quality != "low":
		var wave_n: int = 34 if quality == "high" else 18
		for i: int in range(wave_n):
			var wx: float = fmod(float(i) * 197.3 + _time * (6.0 + float(i % 5) * 2.0), size.x + 180.0) - 90.0
			var wy: float = fmod(float(i) * 113.7 + sin(_time * 0.4 + float(i)) * 14.0, size.y + 60.0) - 30.0
			var len_w: float = 14.0 + float(i % 4) * 6.0
			draw_arc(Vector2(wx, wy), len_w, PI * 1.12, PI * 1.88, 8, Color(0.65, 0.9, 0.95, 0.13), 1.4, true)
	# Shallow water halos around land.
	for r: RegionState in world.regions:
		if not r.land:
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad * 2.5 or c.y < -rad * 2.5 or c.x > size.x + rad * 2.5 or c.y > size.y + rad * 2.5:
			continue
		var shallow: Color = Color("#3d8c96")
		if layer == "political" or layer == "culture" or layer == "religion" or layer == "society":
			shallow = Color("#2e7b8a")
		draw_colored_polygon(_blob_points(r.id, c + Vector2(rad * 0.06, rad * 0.1), rad * 1.56), _alpha(shallow, 0.22 if quality != "low" else 0.16))
		draw_colored_polygon(_blob_points(r.id, c, rad * 1.32), _alpha(Color("#57a3a5"), 0.16))
	# Lakes and water-region layer tint.
	if _is_data_layer():
		for r2: RegionState in world.regions:
			if r2.land:
				continue
			if r2.lake:
				var cl: Vector2 = _screen_center(r2)
				if cl.x < -rad * 2.0 or cl.y < -rad * 2.0 or cl.x > size.x + rad * 2.0 or cl.y > size.y + rad * 2.0:
					continue
				draw_colored_polygon(_blob_points(r2.id, cl, rad * 1.08), _alpha(_fill_color(r2), 0.72))
	for r3: RegionState in world.regions:
		if r3.land or not r3.lake:
			continue
		var cl2: Vector2 = _screen_center(r3)
		if cl2.x < -rad * 2.0 or cl2.y < -rad * 2.0 or cl2.x > size.x + rad * 2.0 or cl2.y > size.y + rad * 2.0:
			continue
		if not _is_data_layer():
			draw_colored_polygon(_blob_points(r3.id, cl2, rad * 1.2), _alpha(SAND_COLOR, 0.5))
			draw_colored_polygon(_blob_points(r3.id, cl2, rad * 1.06), LAKE_COLOR)
			draw_arc(cl2, rad * 0.72, 0.0, TAU, 14, Color(0.75, 0.93, 0.95, 0.22), 1.6, true)
			if quality == "high":
				draw_arc(cl2 + Vector2(rad * 0.15, rad * 0.1), rad * 0.42, 0.2, 2.4, 9, Color(1, 1, 1, 0.16), 1.3, true)


func _draw_land(view: Rect2, rad: float) -> void:
	var art: bool = not _is_data_layer()
	var detail: int = 2 if quality == "high" else (1 if quality == "medium" else 0)
	var rad_cull: float = rad * 1.7
	# Pass 1: landmass underlay and base blobs.
	for r: RegionState in world.regions:
		if not r.land:
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad_cull or c.y < -rad_cull or c.x > size.x + rad_cull or c.y > size.y + rad_cull:
			continue
		var coastal: bool = _has_water_neighbor(r)
		if art:
			# Warm sand rim and subtle ink shadow under the landmass.
			draw_colored_polygon(_blob_points(r.id, c + Vector2(rad * 0.05, rad * 0.12), rad * 1.18), _alpha(Color(0.02, 0.10, 0.14), 0.28))
			draw_colored_polygon(_blob_points(r.id, c, rad * (1.16 if coastal else 1.08)), SAND_COLOR if coastal else _fill_color(r).darkened(0.08))
			draw_colored_polygon(_blob_points(r.id, c, rad * (1.02 if coastal else 1.07)), _fill_color(r))
		else:
			draw_colored_polygon(_blob_points(r.id, c, rad * 1.05), _fill_color(r))
		# Soft sunlit highlight and cool shade for volume.
		if detail > 0:
			var varn: float = float(_features.get(r.id, {}).get("variant", 0.5))
			draw_colored_polygon(_blob_points(r.id, c + Vector2(-rad * 0.14, -rad * 0.16), rad * 0.68), _alpha(Color(1.0, 0.98, 0.82), 0.055 + varn * 0.035))
			draw_colored_polygon(_blob_points(r.id, c + Vector2(rad * 0.16, rad * 0.2), rad * 0.72), _alpha(Color(0.02, 0.08, 0.12), 0.08))
	# Pass 2: terrain details.
	for r2: RegionState in world.regions:
		if not r2.land:
			continue
		var c2: Vector2 = _screen_center(r2)
		if c2.x < -rad_cull or c2.y < -rad_cull or c2.x > size.x + rad_cull or c2.y > size.y + rad_cull:
			continue
		if art:
			_draw_region_terrain(r2, c2, rad, detail)
		else:
			# Light texture on data layers keeps land readable without hiding data.
			if detail > 0 and r2.forest > 0.35:
				var fcol: Color = Color("#1f5237")
				draw_colored_polygon(_blob_points(r2.id, c2 + Vector2(rad * 0.04, rad * 0.08), rad * 0.55), _alpha(fcol, 0.10 + r2.forest * 0.10))
	# Settlements' farm fields sit under buildings.
	if art and detail > 0:
		for s: SettlementState in world.settlements:
			var rs: RegionState = world.region(s.region_id)
			if rs == null:
				continue
			var cs: Vector2 = _screen_center(rs)
			if cs.x < -rad_cull or cs.y < -rad_cull or cs.x > size.x + rad_cull or cs.y > size.y + rad_cull:
				continue
			_draw_fields(s, cs, rad, detail)


func _draw_region_terrain(r: RegionState, c: Vector2, rad: float, detail: int) -> void:
	var feat: Dictionary = _features.get(r.id, {})
	if feat.is_empty() or rad < 3.0:
		return
	var tufts: Array = feat.get("tufts", [])
	var base_col: Color = _fill_color(r)
	var dry: bool = r.biome in ["desert", "savanna", "mediterranean"]
	# Grass tufts, flowers, sand ripples or snow specks.
	if detail > 0 and rad >= 5.0:
		var tuft_count: int = clampi(int(r.forest * 2.0) + (3 if detail == 2 else 1), 1, 6)
		for i: int in range(mini(tuft_count, tufts.size())):
			var t: Dictionary = tufts[i]
			var p: Vector2 = c + _polar(float(t["a"]), float(t["d"]) * rad * 0.92)
			var sz: float = (1.7 + float(t["s"]) * 1.6) * clampf(rad / 20.0, 0.55, 1.5)
			if r.biome == "desert":
				draw_arc(p, sz * 3.2, PI * 0.08, PI * 0.92, 8, _alpha(Color("#b8965c"), 0.42), maxf(1.0, sz * 0.5), true)
			elif r.biome == "tundra":
				draw_circle(p, sz * 1.3, _alpha(Color("#e6efec"), 0.3))
			elif r.biome == "wetland":
				draw_line(p, p + Vector2(0, -sz * 3.4), _alpha(Color("#4a7d58"), 0.65), maxf(1.0, sz * 0.35), true)
				draw_circle(p + Vector2(0, -sz * 3.4), sz * 0.45, _alpha(Color("#7b5a3c"), 0.75))
			else:
				var gcol: Color = Color("#5d8a3f") if not dry else Color("#c7ae5f")
				if base_col.v > 0.32:
					gcol = gcol.lightened(0.08)
				draw_line(p, p + Vector2(-sz * 0.9, -sz * 2.1), _alpha(gcol, 0.65), maxf(1.0, sz * 0.42), true)
				draw_line(p + Vector2(sz * 0.4, 0), p + Vector2(sz * 0.9, -sz * 2.4), _alpha(gcol.lightened(0.1), 0.65), maxf(1.0, sz * 0.42), true)
				draw_line(p + Vector2(sz * 0.9, 0), p + Vector2(sz * 1.5, -sz * 1.7), _alpha(gcol, 0.6), maxf(1.0, sz * 0.38), true)
				if detail == 2 and float(t["c"]) > 0.72 and not dry:
					draw_circle(p + Vector2(sz * 1.2, -sz * 2.7), maxf(0.9, sz * 0.42), _alpha(Color("#f2df8e"), 0.8))
	# Hills for mid elevation.
	if detail > 0 and rad >= 8.0 and r.biome != "mountains" and r.elevation > 0.52 and r.elevation <= 0.72:
		var hp: Vector2 = c + Vector2(-rad * 0.1, rad * 0.05)
		draw_arc(hp, rad * 0.34, PI * 1.08, PI * 1.92, 10, _alpha(base_col.darkened(0.25), 0.55), maxf(1.2, rad * 0.07), true)
		draw_arc(hp + Vector2(rad * 0.13, -rad * 0.02), rad * 0.22, PI * 1.1, PI * 1.9, 8, _alpha(base_col.lightened(0.25), 0.5), maxf(1.0, rad * 0.055), true)
	# Forests: individual trees in several species.
	if r.forest > 0.1 and detail > 0:
		var max_trees: int = 10 if detail == 2 else 5
		var tree_n: int = clampi(int(round(r.forest * float(max_trees))), 1, max_trees)
		var trees: Array = feat.get("trees", [])
		if rad >= 5.0:
			for i2: int in range(mini(tree_n, trees.size())):
				var tr: Dictionary = trees[i2]
				var tp: Vector2 = c + _polar(float(tr["a"]), float(tr["d"]) * rad * 0.9 + rad * 0.04)
				var tsize: float = clampf(rad * 0.20, 2.6, 10.5) * float(tr["s"])
				_draw_tree(tp, tsize, str(tr["kind"]), float(tr["tone"]), r, float(tr["ph"]))
		else:
			# Distant canopy blobs.
			for i3: int in range(mini(tree_n, 4)):
				var tr2: Dictionary = trees[i3] if i3 < trees.size() else {}
				var tp2: Vector2 = c + _polar(float(tr2.get("a", float(i3))) * 0.5, rad * 0.35 * float(i3 % 2) + rad * 0.1)
				draw_circle(tp2, rad * 0.34, _alpha(Color("#285f43"), 0.6))
				draw_circle(tp2 + Vector2(-rad * 0.08, -rad * 0.1), rad * 0.2, _alpha(Color("#4f8a56"), 0.5))
	# Mountain peaks.
	if r.biome == "mountains" or r.elevation > 0.68:
		var peaks: Array = feat.get("peaks", [])
		var count: int = 3 if r.biome == "mountains" else 2
		if detail == 1:
			count = 2
		for i4: int in range(mini(count, peaks.size())):
			var pk: Dictionary = peaks[i4]
			var pp: Vector2 = c + _polar(float(pk["a"]), float(pk["d"]) * rad * 0.72)
			var hgt: float = rad * (0.62 + float(pk["h"]) * 0.55)
			var wid: float = rad * float(pk["w"]) * 0.9
			_draw_peak(pp, wid, hgt, r, i4)
	# Reeds / pools in wetlands.
	if r.biome == "wetland" and detail == 2 and rad >= 8.0:
		var wp: Vector2 = c + Vector2(rad * 0.22, rad * 0.14)
		draw_colored_polygon(_hex_points(wp, rad * 0.2), _alpha(Color("#3d8894"), 0.52))
		draw_arc(wp, rad * 0.16, 0.4, 2.6, 8, _alpha(Color("#bfe3dc"), 0.32), 1.2, true)


func _draw_tree(p: Vector2, s: float, kind: String, tone: float, r: RegionState, phase: float) -> void:
	var snow: bool = r.biome in ["taiga", "tundra"] or r.temperature < 0.0
	var sway: float = 0.0
	if not reduced_motion:
		sway = sin(_time * 1.3 + phase) * s * 0.08
	# Ground shadow.
	draw_circle(p + Vector2(s * 0.42, s * 0.3), s * 0.72, Color(0.03, 0.12, 0.1, 0.22))
	if kind == "conifer":
		draw_rect(Rect2(p.x - s * 0.1, p.y - s * 0.05, s * 0.2, s * 0.55), Color("#5d4630"))
		var g1: Color = Color("#2d6147").lerp(Color("#3b7651"), tone)
		var g2: Color = g1.lightened(0.14)
		if snow:
			g2 = g2.lerp(Color("#d9e6e2"), 0.35)
		for layer_i: int in range(3):
			var w: float = s * (1.0 - float(layer_i) * 0.24)
			var y0: float = p.y - s * (0.25 + float(layer_i) * 0.55)
			var tip: Vector2 = Vector2(p.x + sway * float(layer_i + 1), y0 - s * 0.95)
			draw_colored_polygon(PackedVector2Array([tip, Vector2(p.x - w * 0.7, y0), Vector2(p.x + w * 0.7, y0)]), g1 if layer_i < 2 else g2)
			if snow and layer_i == 2:
				draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-w * 0.28, s * 0.3), tip + Vector2(w * 0.2, s * 0.24)]), Color(0.92, 0.97, 0.96, 0.85))
	elif kind == "palm":
		var trunk_col: Color = Color("#8a6b45")
		draw_line(p, p + Vector2(sway * 2.2, -s * 1.35), trunk_col, maxf(1.2, s * 0.18), true)
		var top: Vector2 = p + Vector2(sway * 2.2, -s * 1.35)
		for fi: int in range(5):
			var ang: float = -PI * 0.95 + float(fi) * 0.52
			var tip2: Vector2 = top + Vector2(cos(ang), sin(ang) * 0.75) * s * 0.95
			draw_line(top, tip2, Color("#4c8a50").lerp(Color("#7aad58"), tone), maxf(1.2, s * 0.16), true)
		draw_circle(top, s * 0.15, Color("#6b8e45"))
	elif kind == "acacia":
		draw_line(p, p + Vector2(sway, -s * 0.95), Color("#6d5036"), maxf(1.2, s * 0.16), true)
		var crown: Vector2 = p + Vector2(sway, -s * 1.12)
		draw_colored_polygon(PackedVector2Array([crown + Vector2(-s * 1.1, s * 0.1), crown + Vector2(-s * 0.55, -s * 0.34), crown + Vector2(0.0, -s * 0.24), crown + Vector2(s * 0.65, -s * 0.34), crown + Vector2(s * 1.15, s * 0.08), crown + Vector2(s * 0.4, s * 0.24), crown + Vector2(-s * 0.4, s * 0.22)]), Color("#7f9150").lerp(Color("#a2a85e"), tone))
		draw_line(crown + Vector2(-s * 0.7, -s * 0.1), crown + Vector2(s * 0.7, -s * 0.15), _alpha(Color("#c4c074"), 0.5), maxf(1.0, s * 0.1), true)
	else:
		draw_rect(Rect2(p.x - s * 0.11, p.y - s * 0.05, s * 0.22, s * 0.6), Color("#654a33"))
		var crown2: Vector2 = p + Vector2(sway, -s * 0.55)
		var base_g: Color = Color("#3b7a4b").lerp(Color("#5d9b57"), tone)
		draw_circle(crown2 + Vector2(-s * 0.28, s * 0.12), s * 0.55, base_g.darkened(0.15))
		draw_circle(crown2 + Vector2(s * 0.32, s * 0.08), s * 0.5, base_g.darkened(0.05))
		draw_circle(crown2 + Vector2(0.0, -s * 0.16), s * 0.64, base_g)
		draw_circle(crown2 + Vector2(-s * 0.2, -s * 0.32), s * 0.34, base_g.lightened(0.16))
		if snow:
			draw_circle(crown2 + Vector2(0.0, -s * 0.42), s * 0.3, Color(0.9, 0.96, 0.95, 0.72))


func _draw_peak(p: Vector2, w: float, h: float, r: RegionState, idx: int) -> void:
	var base_y: float = p.y + h * 0.25
	var tip: Vector2 = p + Vector2(0, -h * 0.75)
	var left: Vector2 = Vector2(p.x - w, base_y)
	var right: Vector2 = Vector2(p.x + w, base_y)
	# Shadow side and light side.
	draw_colored_polygon(PackedVector2Array([tip, left, Vector2(p.x - w * 0.15, base_y)]), Color("#6d7078"))
	draw_colored_polygon(PackedVector2Array([tip, Vector2(p.x - w * 0.15, base_y), right]), Color("#a8a49b"))
	draw_colored_polygon(PackedVector2Array([tip, Vector2(p.x - w * 0.52, p.y - h * 0.08), Vector2(p.x - w * 0.2, p.y - h * 0.18), Vector2(p.x + w * 0.14, p.y - h * 0.02)]), Color("#e9ece7"))
	draw_colored_polygon(PackedVector2Array([tip, Vector2(p.x - w * 0.2, p.y - h * 0.18), Vector2(p.x - w * 0.02, p.y + h * 0.02)]), Color("#8c9aa6"))
	if r.temperature < 2.0 or r.biome == "mountains":
		draw_line(tip, Vector2(p.x - w * 0.42, p.y - h * 0.18), Color(1, 1, 1, 0.4), maxf(1.0, w * 0.06), true)
	if idx == 0:
		draw_line(Vector2(p.x + w * 0.12, base_y - h * 0.12), right, Color(0, 0, 0, 0.18), maxf(1.0, w * 0.06), true)


func _draw_fields(s: SettlementState, c: Vector2, rad: float, detail: int) -> void:
	var feat: Dictionary = _settle_feat.get(s.id, {})
	if feat.is_empty():
		return
	var fields: Array = feat.get("fields", [])
	var crop_lvl: int = int(s.buildings.get("cropland", 0)) + int(s.buildings.get("orchard", 0)) + int(s.buildings.get("pasture", 0)) + int(s.buildings.get("market_garden", 0))
	if crop_lvl <= 0:
		return
	var sr: float = _settle_radius(s, rad)
	var count: int = clampi(2 + crop_lvl, 2, 7)
	if detail == 1:
		count = mini(count, 4)
	var grain: float = 0.5 + 0.5 * sin(float(world.month) / 12.0 * TAU + float(s.id))
	var base_gold: Color = Color("#d7b65a").lerp(Color("#b89d4d"), grain * 0.4)
	for i: int in range(mini(count, fields.size())):
		var f: Dictionary = fields[i]
		var center: Vector2 = c + _polar(float(f["a"]), float(f["d"]) * sr * 1.22 + sr * 0.35)
		var w: float = sr * float(f["w"]) * 1.1
		var h: float = sr * float(f["h"]) * 0.48
		var ang: float = float(f["a"]) + 0.35
		var ux: Vector2 = Vector2(cos(ang), sin(ang) * 0.55)
		var uy: Vector2 = Vector2(-sin(ang) * 0.55, cos(ang))
		var pts: PackedVector2Array = PackedVector2Array([
			center - ux * w - uy * h, center + ux * w - uy * h,
			center + ux * w + uy * h, center - ux * w + uy * h
		])
		var fcol: Color = base_gold.lerp(Color("#8fb24f"), float(f["c"]) * 0.65)
		draw_colored_polygon(pts, _alpha(fcol, 0.86))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.25, 0.2, 0.1, 0.4), maxf(1.0, sr * 0.035), true)
		if detail == 2:
			var rows: int = 3
			for row_i: int in range(1, rows):
				var t: float = float(row_i) / float(rows)
				draw_line(center - ux * w + uy * h * (t * 2.0 - 1.0), center + ux * w + uy * h * (t * 2.0 - 1.0), _alpha(fcol.darkened(0.3), 0.5), maxf(1.0, sr * 0.03), true)


# ----------------------------- RIVERS & ROADS -----------------------------

func _draw_layer_marks(rad: float) -> void:
	if layer == "resources":
		_draw_deposits(rad)
	elif layer == "environment":
		_draw_anomalies(rad)
	# Disasters remain visible as subtle markers on the living map.
	if not _is_data_layer() and quality != "low":
		_draw_anomaly_tints(rad)


func _draw_anomaly_tints(rad: float) -> void:
	for r: RegionState in world.regions:
		if r.anomaly == "":
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad * 2.0 or c.y < -rad * 2.0 or c.x > size.x + rad * 2.0 or c.y > size.y + rad * 2.0:
			continue
		var col: Color = Color(str(ANOMALY_COLORS.get(r.anomaly, "#f0a03c")))
		draw_colored_polygon(_blob_points(r.id, c, rad * 1.06), _alpha(col, 0.2))
		var glyph: String = {"drought": "☀", "flood": "≈", "storm": "ϟ", "wildfire": "▲", "blight": "✿"}.get(r.anomaly, "!")
		var font: Font = UITheme.body_font()
		var fs: int = clampi(int(rad * 0.85), 9, 18)
		var tw: float = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-tw * 0.5, rad * 0.9), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw_rivers(rad: float, opacity: float) -> void:
	var flow: float = _time if not reduced_motion else 0.0
	for r: RegionState in world.regions:
		if not r.river:
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad * 3.0 or c.y < -rad * 3.0 or c.x > size.x + rad * 3.0 or c.y > size.y + rad * 3.0:
			continue
		var target: Vector2 = c
		if r.flow_to >= 0:
			var n: RegionState = world.region(r.flow_to)
			if n != null:
				target = _screen_center(n)
		else:
			for nid: int in r.neighbors:
				var n2: RegionState = world.region(nid)
				if n2 != null and not n2.land and not n2.lake:
					target = _screen_center(n2)
					break
		if target == c:
			draw_circle(c, maxf(2.0, rad * 0.16), _alpha(Color("#3f93b5"), opacity))
			draw_circle(c, maxf(1.2, rad * 0.10), _alpha(Color("#8dd3e8"), opacity * 0.7))
			continue
		var delta: Vector2 = target - c
		var side: Vector2 = delta.orthogonal().normalized()
		var bend: float = sin(float(r.x) * 1.3 + float(r.y) * 0.7) * rad * 0.34
		var mid: Vector2 = c + delta * 0.5 + side * bend
		var pts: PackedVector2Array = PackedVector2Array()
		var steps: int = 7
		for i: int in range(steps + 1):
			var t: float = float(i) / float(steps)
			pts.append(c.lerp(mid, t).lerp(mid.lerp(target, t), t))
		# Wide shaded bank, dark river body, bright inner current.
		draw_polyline(pts, _alpha(Color(0.12, 0.22, 0.18), opacity * 0.36), maxf(4.0, rad * 0.24), true)
		draw_polyline(pts, _alpha(Color("#2a7191"), opacity * 0.95), maxf(2.6, rad * 0.16), true)
		draw_polyline(pts, _alpha(Color("#59b1d2"), opacity), maxf(1.5, rad * 0.09), true)
		if not reduced_motion and quality != "low" and rad >= 9.0:
			var phase: float = fmod(flow * 0.55 + float(r.id) * 0.37, 1.0)
			var idx_f: float = phase * float(pts.size() - 1)
			var i0: int = clampi(int(idx_f), 0, pts.size() - 2)
			var a: Vector2 = pts[i0].lerp(pts[i0 + 1], idx_f - float(i0))
			var b: Vector2 = pts[min(i0 + 1, pts.size() - 1)].lerp(pts[mini(i0 + 2, pts.size() - 1)], 0.35)
			draw_line(a, b, _alpha(Color("#d8f2f8"), 0.72), maxf(1.2, rad * 0.055), true)


func _draw_roads(rad: float) -> void:
	var strong: bool = layer in ["infrastructure", "trade", "economy"]
	var art: bool = not _is_data_layer()
	if not strong and not art:
		return
	_road_segments.clear()
	var alpha_base: float = 0.58 if strong else 0.42
	var scale_f: float = clampf(rad / (R * maxf(fit_zoom, 0.01)), 0.7, 2.2)
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		var pts: Array = []
		for sid: int in civ.settlement_ids:
			var s: SettlementState = world.settlement(sid)
			if s != null and s.civ_id == civ.id:
				var r: RegionState = world.region(s.region_id)
				if r != null:
					pts.append({"c": _screen_center(r), "infra": s.infrastructure, "id": s.id})
		for i: int in range(pts.size()):
			var a: Dictionary = pts[i]
			var best_d: float = 1e9
			var best_j: int = -1
			for j: int in range(pts.size()):
				if i == j:
					continue
				var d: float = (a["c"] as Vector2).distance_to((pts[j] as Dictionary)["c"] as Vector2)
				if d < best_d:
					best_d = d
					best_j = j
			if best_j < 0 or best_j < i:
				continue
			var b: Dictionary = pts[best_j]
			var infra: float = clampf((float(a["infra"]) + float(b["infra"])) / 200.0, 0.0, 1.0)
			var width: float = (1.2 + infra * 2.4) * scale_f
			var pa: Vector2 = a["c"]
			var pb: Vector2 = b["c"]
			var dist: float = pa.distance_to(pb)
			if dist < 2.0:
				continue
			var bend: float = minf(rad * 1.4, dist * 0.12) * (1.0 if int(a["id"]) < int(b["id"]) else -1.0)
			var mid: Vector2 = (pa + pb) * 0.5 + (pb - pa).orthogonal().normalized() * bend
			var seg: PackedVector2Array = PackedVector2Array()
			var steps: int = 10 if quality != "low" else 5
			for k: int in range(steps + 1):
				var t: float = float(k) / float(steps)
				seg.append(pa.lerp(mid, t).lerp(mid.lerp(pb, t), t))
			var road_col: Color = Color("#d8bd8a") if not strong else Color("#f0d6a0")
			draw_polyline(seg, _alpha(Color(0.22, 0.16, 0.1), alpha_base * 0.7), width + maxf(1.6, width * 0.65), true)
			draw_polyline(seg, _alpha(road_col, alpha_base + (0.16 if strong else 0.0)), width, true)
			if quality == "high" and art and strong == false:
				# Pale wheel-rut highlight.
				draw_polyline(seg, _alpha(Color(1, 0.95, 0.8), 0.25), maxf(0.8, width * 0.35), true)
			_road_segments.append({"pts": seg, "width": width, "infra": infra, "civ": civ.id})



func _draw_bridges(rad: float) -> void:
	if quality == "low" or _is_data_layer() or _road_segments.is_empty():
		return
	for r: RegionState in world.regions:
		if not r.river:
			continue
		var c: Vector2 = _screen_center(r)
		var target: Vector2 = c
		if r.flow_to >= 0:
			var n: RegionState = world.region(r.flow_to)
			if n != null:
				target = _screen_center(n)
		if target == c:
			continue
		var mid: Vector2 = (c + target) * 0.5
		for rs_v: Variant in _road_segments:
			var rs: Dictionary = rs_v
			var seg: PackedVector2Array = rs["pts"]
			var hit: bool = false
			var hit_pt: Vector2 = mid
			for k: int in range(seg.size() - 1):
				var cp: Vector2 = Geometry2D.get_closest_point_to_segment(mid, seg[k], seg[k + 1])
				if cp.distance_to(mid) < maxf(7.0, rad * 0.55):
					hit = true
					hit_pt = cp
					break
			if hit:
				var dir: Vector2 = (target - c).normalized()
				var side: Vector2 = dir.orthogonal()
				var bw: float = maxf(6.0, rad * 0.34)
				var bh: float = maxf(3.0, rad * 0.16)
				var pts: PackedVector2Array = PackedVector2Array([
					hit_pt - dir * bw * 0.5 - side * bh, hit_pt + dir * bw * 0.5 - side * bh,
					hit_pt + dir * bw * 0.5 + side * bh, hit_pt - dir * bw * 0.5 + side * bh
				])
				draw_colored_polygon(pts, Color("#9a7047"))
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#5c3f27"), maxf(1.0, rad * 0.04), true)
				draw_line(hit_pt - dir * bw * 0.5, hit_pt + dir * bw * 0.5, Color("#c79b68"), maxf(1.2, rad * 0.055), true)
				break


func _draw_trade_routes(rad: float) -> void:
	var active: Array = []
	for rt: TradeRouteState in world.trade_routes:
		if rt.active and (rt.a_civ != rt.b_civ or rt.value >= 0.8):
			active.append(rt)
	active.sort_custom(func(a: TradeRouteState, b: TradeRouteState) -> bool: return a.value < b.value)
	for rt2: TradeRouteState in active:
		_draw_route_curve(rt2, rad, 0.86, true)


func _draw_trade_flows(rad: float) -> void:
	# The route curves are baked under the settlements; these moving glints keep
	# the live layer animated without redrawing the whole terrain.
	if reduced_motion or quality == "low":
		return
	for rt: TradeRouteState in world.trade_routes:
		if not rt.active or (rt.a_civ == rt.b_civ and rt.value < 0.8):
			continue
		var g: Dictionary = _draw_route_geometry(rt, rad)
		if g.is_empty():
			continue
		var a: Vector2 = g["a"]
		var b: Vector2 = g["b"]
		var mid: Vector2 = g["mid"]
		var col: Color = Color(1.0, 0.96, 0.78)
		var width: float = clampf(0.9 + sqrt(maxf(rt.value, 0.0)) * 0.32, 1.2, 5.0) * clampf(rad / (R * maxf(fit_zoom, 0.01)), 0.75, 1.7)
		var phase: float = fmod(_time * 0.35 + float(rt.id) * 0.21, 1.0)
		for k: int in range(3):
			var tt: float = fmod(phase + float(k) / 3.0, 1.0)
			var p1: Vector2 = a.lerp(mid, tt).lerp(mid.lerp(b, tt), tt)
			var tt2: float = minf(1.0, tt + 0.045)
			var p2: Vector2 = a.lerp(mid, tt2).lerp(mid.lerp(b, tt2), tt2)
			draw_line(p1, p2, _alpha(col, 0.62), maxf(1.2, width * 0.5), true)


func _draw_ambient_motion(rad: float) -> void:
	# Light moving details that stay crisp on the dynamic layer: river glints
	# and hearth/industrial smoke, while terrain and buildings remain baked.
	if reduced_motion or quality == "low":
		return
	var flow: float = _time
	for r: RegionState in world.regions:
		if not r.river:
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad * 3.0 or c.y < -rad * 3.0 or c.x > size.x + rad * 3.0 or c.y > size.y + rad * 3.0:
			continue
		var target: Vector2 = c
		if r.flow_to >= 0:
			var n: RegionState = world.region(r.flow_to)
			if n != null:
				target = _screen_center(n)
		else:
			for nid: int in r.neighbors:
				var n2: RegionState = world.region(nid)
				if n2 != null and not n2.land and not n2.lake:
					target = _screen_center(n2)
					break
		if target == c or rad < 9.0:
			continue
		var delta: Vector2 = target - c
		var side: Vector2 = delta.orthogonal().normalized()
		var bend: float = sin(float(r.x) * 1.3 + float(r.y) * 0.7) * rad * 0.34
		var mid: Vector2 = c + delta * 0.5 + side * bend
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(8):
			var t: float = float(i) / 7.0
			pts.append(c.lerp(mid, t).lerp(mid.lerp(target, t), t))
		var phase: float = fmod(flow * 0.55 + float(r.id) * 0.37, 1.0)
		var idx_f: float = phase * float(pts.size() - 1)
		var i0: int = clampi(int(idx_f), 0, pts.size() - 2)
		var a: Vector2 = pts[i0].lerp(pts[i0 + 1], idx_f - float(i0))
		var b: Vector2 = pts[min(i0 + 1, pts.size() - 1)].lerp(pts[mini(i0 + 2, pts.size() - 1)], 0.35)
		draw_line(a, b, _alpha(Color("#d8f2f8"), 0.68), maxf(1.1, rad * 0.05), true)
	for s: SettlementState in world.settlements:
		if s.population < 150.0:
			continue
		var rr: RegionState = world.region(s.region_id)
		if rr == null:
			continue
		var sc: Vector2 = _screen_center(rr)
		if sc.x < -rad * 3.0 or sc.y < -rad * 3.0 or sc.x > size.x + rad * 3.0 or sc.y > size.y + rad * 3.0:
			continue
		var sr: float = _settle_radius(s, rad)
		if sr < 3.0:
			continue
		var puffs: int = 3 if s.population >= 500.0 else 2
		for k2: int in range(puffs):
			var t2: float = fmod(flow * 0.34 + float(k2) * 0.37 + float(s.id) * 0.19, 1.0)
			var puff: Vector2 = sc + Vector2(sr * (0.16 + 0.17 * float(k2)), -sr * (0.5 + 0.7 * t2))
			draw_circle(puff, sr * (0.07 + 0.12 * t2), Color(0.92, 0.9, 0.86, 0.18 * (1.0 - t2)))


func _draw_route_geometry(rt: TradeRouteState, rad: float) -> Dictionary:
	var cached: Dictionary = _geo_cache.get(rt.id, {})
	if not cached.is_empty() and str(cached.get("k", "")) == _geo_key and int(cached.get("sa", -1)) == rt.a_settlement and int(cached.get("sb", -1)) == rt.b_settlement:
		return cached
	var sa: SettlementState = world.settlement(rt.a_settlement)
	var sb: SettlementState = world.settlement(rt.b_settlement)
	if sa == null or sb == null:
		return {}
	var ra: RegionState = world.region(sa.region_id)
	var rb: RegionState = world.region(sb.region_id)
	if ra == null or rb == null:
		return {}
	var a: Vector2 = _screen_center(ra)
	var b: Vector2 = _screen_center(rb)
	var dist: float = a.distance_to(b)
	if dist < 1.0:
		return {}
	var bend: float = minf(rad * 3.6, dist * 0.16) * (1.0 if rt.a_settlement < rt.b_settlement else -1.0)
	var mid: Vector2 = (a + b) * 0.5 + (b - a).orthogonal().normalized() * bend
	var out: Dictionary = {"a": a, "b": b, "mid": mid, "dist": dist, "k": _geo_key, "sa": rt.a_settlement, "sb": rt.b_settlement}
	if _geo_cache.size() > 2400:
		_geo_cache.clear()
	_geo_cache[rt.id] = out
	return out


func _bezier_pts(a: Vector2, mid: Vector2, b: Vector2, steps: int = 14) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		pts.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
	return pts


func _draw_route_curve(rt: TradeRouteState, rad: float, alpha: float, strong: bool) -> void:
	var g: Dictionary = _draw_route_geometry(rt, rad)
	if g.is_empty():
		return
	var a: Vector2 = g["a"]
	var b: Vector2 = g["b"]
	var mid: Vector2 = g["mid"]
	var col: Color = Color("#f2b85c") if rt.a_civ != rt.b_civ else Color("#8fd0c8")
	if rt.a_civ != rt.b_civ:
		var ca: CivilizationState = world.civ(rt.a_civ)
		if ca != null:
			col = col.lerp(UITheme.civ_color(ca), 0.25)
	var width: float = clampf(0.9 + sqrt(maxf(rt.value, 0.0)) * 0.32, 1.2, 5.0) * clampf(rad / (R * maxf(fit_zoom, 0.01)), 0.75, 1.7)
	var pts: PackedVector2Array = _bezier_pts(a, mid, b, 14)
	draw_polyline(pts, _alpha(Color(0.02, 0.05, 0.07), alpha * 0.45), width + 2.2, true)
	draw_polyline(pts, _alpha(col, alpha), width, true)
	# Animated flow dashes along the route.
	if not reduced_motion and strong:
		var phase: float = fmod(_time * 0.35 + float(rt.id) * 0.21, 1.0)
		var n: int = 3
		for k: int in range(n):
			var tt: float = fmod(phase + float(k) / float(n), 1.0)
			var p1: Vector2 = a.lerp(mid, tt).lerp(mid.lerp(b, tt), tt)
			var tt2: float = minf(1.0, tt + 0.045)
			var p2: Vector2 = a.lerp(mid, tt2).lerp(mid.lerp(b, tt2), tt2)
			draw_line(p1, p2, _alpha(Color(1.0, 0.96, 0.78), 0.62), maxf(1.2, width * 0.5), true)
	if strong and rt.value >= 6.0:
		var prev: Vector2 = pts[pts.size() - 2]
		var dir: Vector2 = (pts[pts.size() - 1] - prev).normalized()
		var side: Vector2 = dir.orthogonal()
		var tip: Vector2 = pts[pts.size() - 1]
		var sz: float = clampf(3.0 + width * 1.4, 4.0, 9.0)
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * sz + side * sz * 0.6, tip - dir * sz - side * sz * 0.6]), _alpha(col, alpha))


func _draw_traffic(rad: float) -> void:
	if reduced_motion or quality == "low":
		return
	# Trade caravans and ships moving along active routes.
	var idx: int = 0
	for rt: TradeRouteState in world.trade_routes:
		if not rt.active or rt.value < 1.0:
			continue
		var g: Dictionary = _draw_route_geometry(rt, rad)
		if g.is_empty():
			continue
		var a: Vector2 = g["a"]
		var b: Vector2 = g["b"]
		var mid: Vector2 = g["mid"]
		var sa: SettlementState = world.settlement(rt.a_settlement)
		var sb: SettlementState = world.settlement(rt.b_settlement)
		var sea: bool = _settle_feat.get(sa.id if sa != null else -1, {}).get("coastal", false) and _settle_feat.get(sb.id if sb != null else -1, {}).get("coastal", false) and rt.a_civ != rt.b_civ
		var t: float = fmod(_time * (0.055 if not sea else 0.04) + float(idx) * 0.37 + float(rt.id) * 0.11, 1.0)
		if idx % 2 == 1:
			t = 1.0 - t
		var p: Vector2 = a.lerp(mid, t).lerp(mid.lerp(b, t), t)
		var p2: Vector2 = a.lerp(mid, minf(1.0, t + 0.02)).lerp(mid.lerp(b, minf(1.0, t + 0.02)), minf(1.0, t + 0.02))
		var dir: Vector2 = (p2 - p).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.RIGHT
		var sz: float = clampf(rad * 0.14, 2.6, 6.0)
		if sea:
			# Small sailing boat with pale sail.
			var side: Vector2 = dir.orthogonal()
			var hull: PackedVector2Array = PackedVector2Array([p - dir * sz * 1.6, p - dir * sz * 0.6 + side * sz * 0.6, p + dir * sz * 0.7 + side * sz * 0.55, p + dir * sz * 1.7, p + dir * sz * 0.7 - side * sz * 0.55, p - dir * sz * 0.6 - side * sz * 0.6])
			draw_colored_polygon(hull, Color("#7a5638"))
			draw_colored_polygon(PackedVector2Array([p - dir * sz * 0.1, p + Vector2(0, -sz * 2.0), p + dir * sz * 1.1 - Vector2(0, sz * 0.4)]), Color("#f1e6cf"))
			draw_line(p - dir * sz * 0.2, p + Vector2(0, -sz * 2.2), Color("#4d3523"), maxf(1.0, sz * 0.16), true)
		else:
			# Pack animal with rider and cargo.
			var side2: Vector2 = dir.orthogonal()
			draw_circle(p + Vector2(sz * 0.3, sz * 0.7), sz * 0.95, Color(0.05, 0.08, 0.08, 0.22))
			var body_col: Color = Color("#a6805b") if idx % 3 != 0 else Color("#d9c7a3")
			draw_line(p - dir * sz * 0.6 + side2 * sz * 0.3, p - dir * sz * 0.7 + side2 * sz * 1.2, Color("#4a3423"), maxf(1.1, sz * 0.28), true)
			draw_line(p + dir * sz * 0.7 + side2 * sz * 0.3, p + dir * sz * 0.75 + side2 * sz * 1.2, Color("#4a3423"), maxf(1.1, sz * 0.28), true)
			draw_circle(p, sz, body_col)
			draw_circle(p + dir * sz * 1.15 - side2 * sz * 0.25, sz * 0.55, body_col.lightened(0.08))
			draw_circle(p - side2 * sz * 0.55, sz * 0.55, Color("#8c5d40"))
			draw_circle(p + Vector2(0, -sz * 0.75), sz * 0.42, Color("#e0c49a"))
		idx += 1
		if idx > 42:
			break
	# A few birds gliding over forests.
	if quality == "high" and rad > 5.0:
		for i: int in range(5):
			var bx: float = fmod(float(i) * 263.0 + _time * (9.0 + float(i) * 2.0), size.x + 120.0) - 60.0
			var by: float = 150.0 + float(i) * 96.0 + sin(_time * 0.7 + float(i)) * 16.0
			var flap: float = sin(_time * 5.0 + float(i) * 1.7) * 4.0
			draw_polyline(PackedVector2Array([Vector2(bx - 7, by - flap), Vector2(bx, by), Vector2(bx + 7, by - flap)]), Color(0.96, 0.95, 0.88, 0.6), 1.4, true)


# ----------------------------- LAYER MARKS --------------------------------

func _draw_deposits(rad: float) -> void:
	for r: RegionState in world.regions:
		if not r.land or r.deposits.is_empty():
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad or c.y < -rad or c.x > size.x + rad or c.y > size.y + rad:
			continue
		var keys: Array = r.deposits.keys()
		keys.sort()
		var rich_keys: Array = []
		for k: Variant in keys:
			if float(r.deposits[k]) >= 0.06:
				rich_keys.append(str(k))
		var n: int = rich_keys.size()
		if n == 0:
			continue
		for i: int in range(n):
			var key: String = rich_keys[i]
			var rich: float = clampf(float(r.deposits[key]), 0.0, 1.0)
			var ang: float = -PI * 0.5 + TAU * float(i) / float(maxi(n, 1))
			var offset: float = rad * (0.0 if n == 1 else 0.38)
			var p: Vector2 = c + Vector2(cos(ang), sin(ang)) * offset
			var dot_r: float = clampf(2.0 + rich * rad * 0.30, 2.2, 9.0)
			var col: Color = Color(str(RESOURCE_COLORS.get(key, "#b0b7c3")))
			draw_circle(p + Vector2(1.0, 1.8), dot_r + 1.8, Color(0.02, 0.03, 0.05, 0.55))
			if key == "iron_ore" or key == "copper_ore":
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -dot_r), p + Vector2(dot_r * 0.8, 0), p + Vector2(0, dot_r), p + Vector2(-dot_r * 0.8, 0)]), col)
			else:
				draw_circle(p, dot_r, col)
			draw_circle(p + Vector2(-dot_r * 0.3, -dot_r * 0.3), maxf(0.8, dot_r * 0.28), _alpha(Color.WHITE, 0.45))


func _draw_anomalies(rad: float) -> void:
	for r: RegionState in world.regions:
		if r.anomaly == "":
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad or c.y < -rad or c.x > size.x + rad or c.y > size.y + rad:
			continue
		var col: Color = Color(str(ANOMALY_COLORS.get(r.anomaly, "#f0a03c")))
		draw_colored_polygon(_blob_points(r.id, c, rad * 1.02), _alpha(col, 0.25))
		draw_arc(c, rad * 0.58, 0.0, TAU, 22, col, maxf(2.0, rad * 0.12), true)
		draw_circle(c, maxf(2.0, rad * 0.12), col)


# ----------------------------- OUTLINES -----------------------------------

func _draw_outlines(rad: float) -> void:
	if layer in ["political", "culture", "religion", "society"]:
		var shown: Dictionary = {}
		for r: RegionState in world.regions:
			if not r.land or r.owner < 0:
				continue
			var tag: int = r.owner
			if tag <= 0 and r.owner >= 0:
				tag = r.owner * 4 + 1
			var my_val: int = _border_value(r)
			var boundary: bool = false
			for nid: int in r.neighbors:
				var n: RegionState = world.region(nid)
				if n == null or not n.land:
					boundary = true
					break
				if _border_value(n) != my_val:
					boundary = true
					break
			if boundary:
				var c: Vector2 = _screen_center(r)
				if c.x < -rad * 2.0 or c.y < -rad * 2.0 or c.x > size.x + rad * 2.0 or c.y > size.y + rad * 2.0:
					continue
				var col: Color = _border_color(r)
				draw_polyline(_blob_loop(r.id, c, rad * 0.94), _alpha(Color(0.04, 0.07, 0.09), 0.28), maxf(2.0, rad * 0.12), true)
				draw_polyline(_blob_loop(r.id, c, rad * 0.93), _alpha(col, 0.8), maxf(1.6, rad * 0.085), true)
		return
	# Coast ink lines on natural layers.
	var coast: Color = _alpha(Color(0.09, 0.17, 0.18), 0.5 if not UITheme.high_contrast else 0.8)
	for r2: RegionState in world.regions:
		if not r2.land:
			continue
		var c2: Vector2 = _screen_center(r2)
		if c2.x < -rad * 2.0 or c2.y < -rad * 2.0 or c2.x > size.x + rad * 2.0 or c2.y > size.y + rad * 2.0:
			continue
		if _has_water_neighbor(r2):
			draw_polyline(_blob_loop(r2.id, c2, rad * 1.14), coast, maxf(1.2, rad * 0.075), true)


func _border_value(r: RegionState) -> int:
	if layer == "political":
		return r.owner
	if layer == "culture":
		var c: CivilizationState = world.civ(r.owner) if r.owner >= 0 else null
		return absi(hash(c.culture_id)) % 997 if c != null else -1
	if layer == "religion":
		var c2: CivilizationState = world.civ(r.owner) if r.owner >= 0 else null
		return (c2.religion_id * 2 + c2.denomination_id) if c2 != null else -1
	if layer == "society":
		var c3: CivilizationState = world.civ(r.owner) if r.owner >= 0 else null
		return absi(hash(c3.society_type)) % 997 if c3 != null else -1
	return r.owner


func _border_color(r: RegionState) -> Color:
	var c: CivilizationState = world.civ(r.owner) if r.owner >= 0 else null
	if c == null:
		return Color("#9faab5")
	if layer == "political":
		return UITheme.civ_color(c).lightened(0.28)
	if layer == "culture":
		return UITheme.culture_color(c.culture_id, c.id).lightened(0.2)
	if layer == "religion":
		return _religion_color(c).lightened(0.2)
	if layer == "society":
		return Color(str(SOCIETY_COLORS.get(c.society_type, "#b98255"))).lightened(0.2)
	return UITheme.accent()


# ----------------------------- SELECTION ----------------------------------

func _draw_selection(rad: float) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_select_pulse * TAU) if not reduced_motion else 0.6
	if _hover_monument_sid >= 0 and _hover_monument_wid != "":
		var hms: SettlementState = world.settlement(_hover_monument_sid)
		if hms != null:
			var hmsr: RegionState = world.region(hms.region_id)
			if hmsr != null:
				var hc: Vector2 = _screen_center(hmsr)
				var hsr: float = _settle_radius(hms, rad)
				for he: Dictionary in _monument_positions(hms, hc, hsr):
					if str(he["wid"]) == _hover_monument_wid:
						var hp: Vector2 = he["pos"]
						var hsz: float = float(he["size"])
						draw_circle(hp + Vector2(0.0, -hsz * 0.35), hsz * 1.25, _alpha(Color("#ffe7a3"), 0.28))
						break
	if _hover_region >= 0:
		var hr: RegionState = world.region(_hover_region)
		if hr != null:
			draw_polyline(_blob_loop(hr.id, _screen_center(hr), rad * 1.04), Color(1, 1, 1, 0.5), maxf(1.6, rad * 0.085), true)
	var st: String = str(selected.get("type", ""))
	if st == "region":
		var rr: RegionState = world.region(int(selected.get("id", -1)))
		if rr != null:
			var c: Vector2 = _screen_center(rr)
			draw_polyline(_blob_loop(rr.id, c, rad * 1.06), Color(0, 0, 0, 0.65), maxf(4.8, rad * 0.25), true)
			draw_polyline(_blob_loop(rr.id, c, rad * (1.03 + 0.025 * pulse)), UITheme.accent(), maxf(2.4, rad * 0.13), true)
	elif st == "settlement":
		var s: SettlementState = world.settlement(int(selected.get("id", -1)))
		if s != null:
			var rs: RegionState = world.region(s.region_id)
			if rs != null:
				var cs: Vector2 = _screen_center(rs)
				var sr: float = _settle_radius(s, rad)
				draw_polyline(_blob_loop(rs.id, cs, rad * 1.02), _alpha(UITheme.accent(), 0.7), maxf(1.8, rad * 0.08), true)
				if not _use_3d_active():
					draw_arc(cs + Vector2(0, rad * 0.06), sr * 1.42 + pulse * 2.0, 0.0, TAU, 32, Color(0, 0, 0, 0.55), maxf(5.0, rad * 0.18), true)
					draw_arc(cs + Vector2(0, rad * 0.06), sr * 1.42 + pulse * 2.0, 0.0, TAU, 32, UITheme.accent(), maxf(2.2, rad * 0.09), true)
	elif st == "civ":
		var cid: int = int(selected.get("id", -1))
		for r2: RegionState in world.regions:
			if r2.owner == cid and r2.land:
				var c2: Vector2 = _screen_center(r2)
				if c2.x < -rad * 2.0 or c2.y < -rad * 2.0 or c2.x > size.x + rad * 2.0 or c2.y > size.y + rad * 2.0:
					continue
				draw_polyline(_blob_loop(r2.id, c2, rad * 1.0), _alpha(UITheme.accent(), 0.55 + 0.25 * pulse), maxf(1.6, rad * 0.075), true)
	elif st == "citizen":
		var cs2: SettlementState = world.settlement(int(selected.get("sid", -1)))
		if cs2 != null:
			var rcit: RegionState = world.region(cs2.region_id)
			if rcit != null:
				var c_screen: Vector2 = _screen_center(rcit)
				var sel_roster: Array = _citizen_list(cs2)
				for i: int in range(sel_roster.size()):
					if typeof(sel_roster[i]) != TYPE_DICTIONARY:
						continue
					var cd: Dictionary = sel_roster[i]
					if int(cd.get("id", -1)) == int(selected.get("id", -2)):
						if not _use_3d_active():
							var cp: Vector2 = _citizen_screen_pos(cs2, cd, i, c_screen, rad)
							draw_arc(cp, maxf(7.0, rad * 0.22) + pulse * 1.5, 0.0, TAU, 20, Color(0, 0, 0, 0.7), 4.0, true)
							draw_arc(cp, maxf(7.0, rad * 0.22) + pulse * 1.5, 0.0, TAU, 20, UITheme.accent(), 2.2, true)
						break
	elif st == "building":
		var bs: SettlementState = world.settlement(int(selected.get("sid", -1)))
		if bs != null:
			var rb: RegionState = world.region(bs.region_id)
			if rb != null:
				var c_bs: Vector2 = _screen_center(rb)
				var sr_b: float = _settle_radius(bs, rad)
				for st_v: Variant in _settle_feat.get(bs.id, {}).get("structures", []):
					var sd: Dictionary = st_v
					if str(sd["bid"]) == str(selected.get("id", "")):
						if not _use_3d_active():
							var p: Vector2 = c_bs + _polar(float(sd["a"]), float(sd["d"]) * sr_b * 0.92)
							draw_arc(p, maxf(10.0, sr_b * 0.32), 0.0, TAU, 22, Color(0, 0, 0, 0.7), 4.0, true)
							draw_arc(p, maxf(10.0, sr_b * 0.32), 0.0, TAU, 22, UITheme.accent(), 2.2, true)
						break
	elif st == "religion":
		var rid_rel: int = int(selected.get("id", -1))
		var rel_col: Color = Color("#e7ce8a")
		for c_def: Variant in world.religions:
			if typeof(c_def) == TYPE_DICTIONARY and int((c_def as Dictionary).get("id", -1)) == rid_rel:
				var col_v: Variant = (c_def as Dictionary).get("color", "#e7ce8a")
				if typeof(col_v) == TYPE_STRING and str(col_v) != "":
					rel_col = Color(str(col_v))
				break
		for r3: RegionState in world.regions:
			if r3.owner >= 0 and r3.land:
				var c3: CivilizationState = world.civ(r3.owner)
				if c3 != null and (c3.religion_id == rid_rel or float(c3.religion_mix.get(str(rid_rel), 0.0)) > 0.2):
					var c3s: Vector2 = _screen_center(r3)
					if c3s.x > -rad * 2.0 and c3s.y > -rad * 2.0 and c3s.x < size.x + rad * 2.0 and c3s.y < size.y + rad * 2.0:
						draw_polyline(_blob_loop(r3.id, c3s, rad * 1.0), _alpha(rel_col.lightened(0.2), 0.7 + 0.2 * pulse), maxf(1.8, rad * 0.08), true)
	elif st == "war":
		var war: WarState = null
		for w: WarState in world.wars:
			if w.id == int(selected.get("id", -1)):
				war = w
				break
		if war != null:
			for ccid: int in [war.attacker, war.defender]:
				var wc: CivilizationState = world.civ(ccid)
				if wc == null or not wc.alive:
					continue
				var cap: SettlementState = world.settlement(wc.capital_id)
				if cap != null:
					var rc: RegionState = world.region(cap.region_id)
					if rc != null:
						draw_polyline(_blob_loop(rc.id, _screen_center(rc), rad * 1.02), _alpha(UITheme.bad(), 0.85), maxf(2.0, rad * 0.09), true)
	elif st == "route":
		for rt: TradeRouteState in world.trade_routes:
			if rt.id == int(selected.get("id", -1)):
				var g: Dictionary = _draw_route_geometry(rt, rad)
				if not g.is_empty():
					var pts: PackedVector2Array = _bezier_pts(g["a"], g["mid"], g["b"], 16)
					draw_polyline(pts, Color(0, 0, 0, 0.6), maxf(5.0, rad * 0.24), true)
					draw_polyline(pts, UITheme.accent(), maxf(2.2, rad * 0.11), true)
				break


# ----------------------------- SETTLEMENTS --------------------------------

func _tier_rank(tier: String) -> int:
	match tier:
		"Village": return 1
		"Large Village": return 2
		"Town": return 3
		"City": return 4
		"Metropolis": return 5
	return 1


func _settle_radius(s: SettlementState, rad: float) -> float:
	var rank: int = _tier_rank(s.tier)
	var base: float = rad * (0.34 + 0.085 * float(rank))
	base *= clampf(0.82 + log(maxf(1.0, s.population)) * 0.045, 0.8, 1.32)
	return clampf(base, 6.0, rad * 1.04)


# ---------------------------- MONUMENTS -----------------------------------
# Completed Great Works stand as monuments above their settlement: an arc of
# small marble-and-gold structures at detail zoom, and category-coloured
# diamond markers at far zoom. Monuments belong to the settlement, so they
# remain after conquest or the fall of the realm that raised them.
func _monument_positions(s: SettlementState, c: Vector2, sr: float) -> Array:
	var out: Array = []
	if s == null or s.monuments.is_empty():
		return out
	var n: int = mini(s.monuments.size(), 13)
	# One to three monuments sit in a tight crown; larger collections fan out
	# into a wider arc and lift slightly so every structure stays legible.
	var spread: float = 108.0 if n <= 3 else 108.0 + clampf(float(n - 3) * 12.0, 0.0, 96.0)
	var spread_rad: float = deg_to_rad(spread)
	var size_scale: float = 1.0 if n <= 7 else lerpf(1.0, 0.72, float(n - 7) / 6.0)
	var center_ang: float = -PI * 0.5
	var rad: float = R * zoom
	var base_size: float = clampf(sr * 0.72 * size_scale, 10.5, 24.0)
	var orbit: float = sr * 1.62 + clampf(rad * 0.2, 0.0, 16.0) + clampf(float(n - 1) * base_size * 0.22, 0.0, 30.0)
	for i: int in range(n):
		var slot: float = 0.5 if n == 1 else float(i) / float(n - 1)
		var ang: float = center_ang - spread_rad * 0.5 + spread_rad * slot
		var pos: Vector2 = c + Vector2(cos(ang), sin(ang)) * orbit
		out.append({"wid": s.monuments[i], "pos": pos, "size": base_size, "index": i})
	return out


func _monument_at(pos: Vector2) -> Dictionary:
	if world == null:
		return {}
	var rad: float = R * zoom
	for s: SettlementState in world.settlements:
		if s.monuments.is_empty():
			continue
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var c: Vector2 = _screen_center(r)
		var sr: float = _settle_radius(s, rad)
		for e: Dictionary in _monument_positions(s, c, sr):
			var mp: Vector2 = e["pos"]
			var sz: float = float(e["size"])
			if pos.distance_to(mp) <= maxf(6.5, sz * 1.02):
				return {"sid": s.id, "wid": str(e["wid"])}
	return {}


func _draw_monuments(rad: float) -> void:
	if world == null:
		return
	var detail: bool = _detail_zoom() and quality != "low" and rad >= 8.0
	for s: SettlementState in world.settlements:
		if s.monuments.is_empty():
			continue
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var c: Vector2 = _screen_center(r)
		var sr: float = _settle_radius(s, rad)
		var margin: float = sr * 2.8 + 34.0
		if c.x < -margin or c.y < -margin or c.x > size.x + margin or c.y > size.y + margin:
			continue
		for e: Dictionary in _monument_positions(s, c, sr):
			var p: Vector2 = e["pos"]
			var sz: float = float(e["size"])
			var wid: String = str(e["wid"])
			# Soft ink disc under the marble keeps it readable over forests,
			# roads and army banners at every zoom level.
			draw_circle(p + Vector2(0.0, -sz * 0.28), sz * 0.95, Color(0.05, 0.06, 0.06, 0.22))
			if s.id == _hover_monument_sid and wid == _hover_monument_wid:
				draw_circle(p + Vector2(0.0, -sz * 0.35), sz * 1.25, _alpha(Color("#ffe7a3"), 0.28))
			if detail:
				_draw_monument(p, sz, wid)
			else:
				_draw_monument_marker(p, sz, wid)


func _monument_color(cat: String) -> Color:
	var c: String = cat.to_lower()
	if c.contains("infra"):
		return Color("#c9b18a")
	if c.contains("agri"):
		return Color("#9fc27a")
	if c.contains("health"):
		return Color("#e6a7a0")
	if c.contains("science"):
		return Color("#9fc3d9")
	if c.contains("industry"):
		return Color("#d09a6a")
	if c.contains("state"):
		return Color("#b3a7d9")
	if c.contains("culture"):
		return Color("#e0a3c2")
	return Color("#e8c25c")


func _draw_monument_marker(p: Vector2, sz: float, wid: String) -> void:
	var def: Dictionary = GameData.great_works.get(wid, {})
	var col: Color = _monument_color(str(def.get("category", "")))
	var r: float = maxf(4.2, sz * 0.72)
	draw_circle(p + Vector2(0.0, 0.8), r + 1.6, Color(0.04, 0.05, 0.05, 0.55))
	draw_colored_polygon(PackedVector2Array([p + Vector2(0.0, -r * 1.25), p + Vector2(r, 0.0), p + Vector2(0.0, r * 1.25), p + Vector2(-r, 0.0)]), col)
	draw_polyline(PackedVector2Array([p + Vector2(0.0, -r * 1.25), p + Vector2(r, 0.0), p + Vector2(0.0, r * 1.25), p + Vector2(-r, 0.0), p + Vector2(0.0, -r * 1.25)]), Color("#3b2f1d"), 1.2, true)
	draw_circle(p, r * 0.34, Color("#fff4d0"))


func _draw_monument(p: Vector2, sz: float, wid: String) -> void:
	var def: Dictionary = GameData.great_works.get(wid, {})
	var cat: String = str(def.get("category", "")).to_lower()
	var kind: String = "hall"
	if cat.contains("infra"):
		kind = "arch"
	elif cat.contains("agri"):
		kind = "dome"
	elif cat.contains("science"):
		kind = "observatory"
	elif cat.contains("industry"):
		kind = "factory"
	elif cat.contains("state"):
		kind = "tower"
	elif cat.contains("culture"):
		kind = "amphitheatre"
	elif cat.contains("commerce"):
		kind = "exchange"
	var stone: Color = Color("#efe4c7")
	var shade: Color = Color("#b7a683")
	var gold: Color = Color("#e8bf57")
	var dark: Color = Color("#4a3f30")
	# Ground shadow, stepped plinth and base course.
	draw_circle(p + Vector2(0.0, sz * 0.42), sz * 0.86, Color(0.05, 0.06, 0.05, 0.28))
	draw_rect(Rect2(p.x - sz * 0.72, p.y + sz * 0.22, sz * 1.44, sz * 0.14), shade.darkened(0.18))
	draw_rect(Rect2(p.x - sz * 0.62, p.y + sz * 0.08, sz * 1.24, sz * 0.16), stone.darkened(0.08))
	var base_y: float = p.y + sz * 0.08
	var hole: Color = Color(0.1, 0.1, 0.1, 0.38)
	match kind:
		"arch":
			# Viaduct gate: two piers, a golden deck and an open arch.
			draw_rect(Rect2(p.x - sz * 0.58, base_y - sz * 0.86, sz * 0.24, sz * 0.86), stone)
			draw_rect(Rect2(p.x + sz * 0.34, base_y - sz * 0.86, sz * 0.24, sz * 0.86), stone)
			draw_rect(Rect2(p.x - sz * 0.72, base_y - sz * 1.04, sz * 1.44, sz * 0.2), shade.darkened(0.08))
			draw_rect(Rect2(p.x - sz * 0.72, base_y - sz * 1.1, sz * 1.44, sz * 0.07), gold)
			draw_rect(Rect2(p.x - sz * 0.34, base_y - sz * 0.74, sz * 0.68, sz * 0.5), hole)
			draw_circle(p + Vector2(0.0, base_y - sz * 0.74), sz * 0.34, hole)
			draw_circle(p + Vector2(0.0, base_y - sz * 1.06), sz * 0.11, gold)
		"dome":
			# Agricultural hall with a green dome and gilded finial.
			draw_rect(Rect2(p.x - sz * 0.58, base_y - sz * 0.42, sz * 1.16, sz * 0.42), stone)
			draw_rect(Rect2(p.x - sz * 0.08, base_y - sz * 0.34, sz * 0.16, sz * 0.34), shade)
			draw_circle(p + Vector2(0.0, base_y - sz * 0.42), sz * 0.46, Color("#8fae7a"))
			draw_arc(p + Vector2(0.0, base_y - sz * 0.42), sz * 0.46, PI, TAU, 18, gold, maxf(1.2, sz * 0.07), true)
			draw_line(p + Vector2(0.0, base_y - sz * 0.88), p + Vector2(0.0, base_y - sz * 1.12), gold, maxf(1.4, sz * 0.08), true)
			draw_circle(p + Vector2(0.0, base_y - sz * 1.15), sz * 0.1, gold)
		"observatory":
			draw_rect(Rect2(p.x - sz * 0.56, base_y - sz * 0.48, sz * 1.12, sz * 0.48), stone)
			draw_circle(p + Vector2(0.0, base_y - sz * 0.48), sz * 0.44, Color("#9fb7c7"))
			draw_rect(Rect2(p.x - sz * 0.08, base_y - sz * 0.42, sz * 0.16, sz * 0.42), shade)
			draw_line(p + Vector2(sz * 0.12, base_y - sz * 0.66), p + Vector2(sz * 0.66, base_y - sz * 1.16), dark, maxf(1.6, sz * 0.12), true)
			draw_circle(p + Vector2(sz * 0.68, base_y - sz * 1.18), sz * 0.1, gold)
			draw_circle(p + Vector2(0.0, base_y - sz * 0.96), sz * 0.09, gold)
		"factory":
			# Ironworks: sawtooth shed, chimney and cog wheel.
			draw_rect(Rect2(p.x - sz * 0.64, base_y - sz * 0.56, sz * 1.28, sz * 0.56), Color("#c9a988"))
			draw_rect(Rect2(p.x - sz * 0.54, base_y - sz * 0.76, sz * 0.36, sz * 0.22), Color("#b98f6c"))
			draw_rect(Rect2(p.x - sz * 0.1, base_y - sz * 0.76, sz * 0.36, sz * 0.22), Color("#b98f6c"))
			draw_rect(Rect2(p.x - sz * 0.5, base_y - sz * 1.12, sz * 0.16, sz * 0.42), shade)
			draw_rect(Rect2(p.x - sz * 0.5, base_y - sz * 1.18, sz * 0.16, sz * 0.08), gold)
			draw_circle(p + Vector2(sz * 0.38, base_y - sz * 0.3), sz * 0.22, gold)
			draw_circle(p + Vector2(sz * 0.38, base_y - sz * 0.3), sz * 0.09, dark)
		"tower":
			# Civic tower: broad hall, tapering shaft and golden orb.
			draw_rect(Rect2(p.x - sz * 0.42, base_y - sz * 0.5, sz * 0.84, sz * 0.5), stone)
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - sz * 0.3, base_y - sz * 0.5), Vector2(p.x + sz * 0.3, base_y - sz * 0.5), Vector2(p.x + sz * 0.16, base_y - sz * 1.22), Vector2(p.x - sz * 0.16, base_y - sz * 1.22)]), stone.lightened(0.06))
			draw_rect(Rect2(p.x - sz * 0.34, base_y - sz * 0.58, sz * 0.68, sz * 0.12), shade)
			draw_line(p + Vector2(0.0, base_y - sz * 1.22), p + Vector2(0.0, base_y - sz * 1.4), gold, maxf(1.4, sz * 0.08), true)
			draw_circle(p + Vector2(0.0, base_y - sz * 1.44), sz * 0.1, gold)
			draw_rect(Rect2(p.x - sz * 0.08, base_y - sz * 0.32, sz * 0.16, sz * 0.32), hole)
		"amphitheatre":
			# Stepped museum / amphitheatre tiers with a gilded crown.
			draw_rect(Rect2(p.x - sz * 0.66, base_y - sz * 0.34, sz * 1.32, sz * 0.34), stone)
			draw_rect(Rect2(p.x - sz * 0.52, base_y - sz * 0.58, sz * 1.04, sz * 0.24), stone.darkened(0.05))
			draw_rect(Rect2(p.x - sz * 0.38, base_y - sz * 0.8, sz * 0.76, sz * 0.22), stone.darkened(0.1))
			draw_rect(Rect2(p.x - sz * 0.2, base_y - sz * 0.98, sz * 0.4, sz * 0.18), stone)
			draw_circle(p + Vector2(0.0, base_y - sz * 1.12), sz * 0.14, gold)
			draw_line(p + Vector2(-sz * 0.44, base_y - sz * 0.46), p + Vector2(sz * 0.44, base_y - sz * 0.46), gold, maxf(1.0, sz * 0.06), true)
		"exchange":
			# Bourse: columned hall with a pediment and golden bar.
			draw_rect(Rect2(p.x - sz * 0.66, base_y - sz * 0.5, sz * 1.32, sz * 0.5), stone)
			for ci: int in range(4):
				var cx: float = p.x - sz * 0.42 + float(ci) * sz * 0.28
				draw_rect(Rect2(cx - sz * 0.06, base_y - sz * 0.48, sz * 0.12, sz * 0.44), shade)
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - sz * 0.72, base_y - sz * 0.5), Vector2(p.x + sz * 0.72, base_y - sz * 0.5), Vector2(p.x, base_y - sz * 0.94)]), stone.lightened(0.05))
			draw_circle(p + Vector2(0.0, base_y - sz * 0.66), sz * 0.12, gold)
			draw_line(p + Vector2(-sz * 0.6, base_y - sz * 0.94), p + Vector2(sz * 0.6, base_y - sz * 0.94), gold, maxf(1.2, sz * 0.06), true)
		_:
			# Columned hall for health, finance and other civic institutes.
			draw_rect(Rect2(p.x - sz * 0.64, base_y - sz * 0.16, sz * 1.28, sz * 0.16), shade)
			for ci2: int in range(4):
				var cx2: float = p.x - sz * 0.48 + float(ci2) * sz * 0.32
				draw_rect(Rect2(cx2 - sz * 0.075, base_y - sz * 0.88, sz * 0.15, sz * 0.74), stone)
			draw_rect(Rect2(p.x - sz * 0.68, base_y - sz * 0.98, sz * 1.36, sz * 0.14), stone.darkened(0.05))
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - sz * 0.72, base_y - sz * 0.98), Vector2(p.x + sz * 0.72, base_y - sz * 0.98), Vector2(p.x, base_y - sz * 1.34)]), stone.lightened(0.04))
			draw_circle(p + Vector2(0.0, base_y - sz * 1.04), sz * 0.11, gold)


func _clip_text(t: String, limit: int) -> String:
	if t.length() <= limit:
		return t
	return t.left(limit - 1).strip_edges() + "…"


func _civ_roof_palette(civ: CivilizationState) -> Array:
	# Derived from culture architecture name so each culture looks distinct.
	var cult_id: String = civ.culture_id if civ != null else ""
	var arch: String = civ.culture_architecture.to_lower() if civ != null else ""
	var palette: Array = [Color("#b8653f"), Color("#8e4b38"), Color("#c58a4a")] # warm terracotta default
	if arch.contains("tier") or arch.contains("pagoda") or arch.contains("silk") or arch.contains("east"):
		palette = [Color("#a94f38"), Color("#c7773c"), Color("#7e3b2e")]
	elif arch.contains("marble") or arch.contains("column") or arch.contains("dome") or arch.contains("classical") or arch.contains("citadel"):
		palette = [Color("#b8a98a"), Color("#c47a55"), Color("#8d988f")]
	elif arch.contains("tent") or arch.contains("tribal") or arch.contains("thatch") or arch.contains("wood"):
		palette = [Color("#b99a63"), Color("#9e7a4b"), Color("#7f6a4c")]
	elif arch.contains("mud") or arch.contains("sand") or arch.contains("desert") or arch.contains("adobe"):
		palette = [Color("#c9a06f"), Color("#b88a5c"), Color("#a77a52")]
	elif arch.contains("steppe") or arch.contains("yurt") or arch.contains("nomad"):
		palette = [Color("#c4b28a"), Color("#a88e5f"), Color("#8d7555")]
	elif arch.contains("stone") or arch.contains("slate") or arch.contains("gothic") or arch.contains("north"):
		palette = [Color("#6e7f8a"), Color("#8c6b58"), Color("#58646e")]
	elif arch.contains("coral") or arch.contains("tropical") or arch.contains("bamboo") or arch.contains("stilt"):
		palette = [Color("#c98b54"), Color("#a86b42"), Color("#d4b071")]
	return palette


func _draw_settlements_baked(rad: float) -> void:
	var detail: bool = _detail_zoom() and quality != "low" and rad >= 8.0
	for s: SettlementState in world.settlements:
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad * 3.0 or c.y < -rad * 3.0 or c.x > size.x + rad * 3.0 or c.y > size.y + rad * 3.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		var sr: float = _settle_radius(s, rad)
		if detail:
			_draw_settlement_cluster(s, c, rad, sr, civ)
		else:
			_draw_settlement_icon(s, c, rad, sr, civ)


func _draw_settlements(rad: float) -> void:
	# Dynamic settlement overlay: citizens, war and famine markers. Labels are
	# drawn in a later pass above army plates and battles.
	var war_civs: Dictionary = {}
	for w: WarState in world.wars:
		if w.active:
			war_civs[w.attacker] = true
			war_civs[w.defender] = true
	var detail: bool = _detail_zoom() and quality != "low" and rad >= 8.0
	for s: SettlementState in world.settlements:
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad * 3.0 or c.y < -rad * 3.0 or c.x > size.x + rad * 3.0 or c.y > size.y + rad * 3.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		var sr: float = _settle_radius(s, rad)
		# Animated citizens wandering the settlement. The 3D view renders real
		# people instead, so this 2D layer is skipped in 3D mode.
		if not _use_3d_active() and _citizens_visible(rad) and (detail or zoom >= fit_zoom * 0.9):
			_draw_citizens(s, c, rad, sr, civ)
		# War indicator.
		var is_cap: bool = civ != null and civ.capital_id == s.id
		if is_cap and war_civs.has(s.civ_id) and civ != null:
			draw_arc(c, sr * 1.34 + 4.0, 0.0, TAU, 28, _alpha(UITheme.bad(), 0.85), maxf(2.0, rad * 0.075), true)
		if s.last_food_ratio < 0.8 or s.epidemic_months > 0:
			var warn_p: Vector2 = c + Vector2(sr * 1.1 + 3.0, -sr * 0.95 - 2.0)
			draw_circle(warn_p, maxf(3.4, sr * 0.16), Color(0.1, 0.04, 0.04, 0.85))
			draw_circle(warn_p, maxf(2.4, sr * 0.11), UITheme.bad() if s.epidemic_months > 0 else UITheme.warn())


func _draw_settlement_labels(rad: float) -> void:
	# Name pills are drawn above army plates and battles so settlement names stay
	# readable even when forces are stationed in the district.
	var zoom_ratio: float = zoom / maxf(fit_zoom, 0.001)
	var fs: int = clampi(int(round(11.0 * pow(zoom_ratio, 0.32) * UITheme.font_scale)), 9, 17)
	var font: Font = UITheme.body_font()
	var show_all: bool = world.settlements.size() <= 30 or zoom >= fit_zoom * 1.22
	var sel_sid: int = int(selected.get("id", -1)) if str(selected.get("type", "")) == "settlement" else -1
	if str(selected.get("type", "")) == "building":
		sel_sid = int(selected.get("sid", -1))
	if _label_sb_shadow == null or _label_sb_hc != UITheme.high_contrast:
		_label_sb_hc = UITheme.high_contrast
		_label_sb_shadow = UIKit.sb(Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 6, 0)
		_label_sb_normal = UIKit.sb(Color(0.045, 0.07, 0.09, 0.86) if not UITheme.high_contrast else Color(0.0, 0.0, 0.0, 0.95), Color(1, 1, 1, 0.14), 6, 1)
		_label_sb_sel = UIKit.sb(Color(UITheme.accent().r * 0.22, UITheme.accent().g * 0.2, UITheme.accent().b * 0.15, 0.95), UITheme.accent(), 6, 1)
	var sb_shadow: StyleBoxFlat = _label_sb_shadow
	var sb_normal: StyleBoxFlat = _label_sb_normal
	var sb_sel: StyleBoxFlat = _label_sb_sel
	var label_key: String = "%d|%s|%d" % [world.tick_count, layer, fs]
	for s: SettlementState in world.settlements:
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad * 3.0 or c.y < -rad * 3.0 or c.x > size.x + rad * 3.0 or c.y > size.y + rad * 3.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		var sr: float = _settle_radius(s, rad)
		var is_cap: bool = civ != null and civ.capital_id == s.id
		var show_label: bool = show_all or is_cap or _label_ids.has(s.id) or s.id == sel_sid or s.id == _hover_settlement
		if not show_label:
			continue
		var cached: Dictionary = _label_cache.get(s.id, {})
		var txt: String = ""
		var tsize: Vector2 = Vector2.ZERO
		if not cached.is_empty() and str(cached["key"]) == label_key:
			txt = str(cached["txt"])
			tsize = cached["size"]
		else:
			txt = s.name
			match layer:
				"population":
					txt = "%s · %s" % [s.name, UIKit.fmt_int(s.population)]
				"economy":
					txt = "%s · %s/mo" % [s.name, UIKit.fmt_int(s.production_value)]
				"infrastructure":
					txt = "%s · %d%%" % [s.name, int(round(s.infrastructure))]
				"trade":
					txt = "%s · %s/mo" % [s.name, UIKit.fmt_int(s.trade_volume)]
				"environment":
					if r.anomaly != "":
						txt = "%s · %s" % [s.name, r.anomaly_display()]
				"religion":
					if civ != null:
						txt = "%s · %s" % [s.name, ReligionSim.religion_name(world, civ.religion_id)]
				"society":
					if civ != null:
						txt = "%s · %s" % [s.name, SocietySim.society_name(civ.society_type)]
			tsize = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			_label_cache[s.id] = {"key": label_key, "txt": txt, "size": tsize}
		var star_pad: float = 10.0 if is_cap else 0.0
		var label_y: float = (c.y - sr * 1.15 - 26.0) if _use_3d_active() else (c.y + sr * 1.08 + 7.0)
		var lx: float = c.x - (tsize.x + star_pad) * 0.5 + star_pad
		var ly: float = label_y + float(fs)
		var pill: Rect2 = Rect2(lx - 6.0 - star_pad, label_y, tsize.x + 12.0 + star_pad, float(fs) + 7.0)
		var is_sel: bool = s.id == sel_sid
		# Soft label shadow then pill.
		draw_style_box(sb_shadow, Rect2(pill.position + Vector2(1.5, 2.0), pill.size))
		draw_style_box(sb_sel if is_sel else sb_normal, pill)
		if is_cap:
			# Tiny star before capital names.
			draw_circle(Vector2(pill.position.x + 8.0, label_y + 4.0), 2.6, UITheme.accent() if not is_sel else UITheme.text())
		draw_string(font, Vector2(lx, ly - 1.2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.accent() if is_sel else UITheme.text())


func _draw_settlement_icon(s: SettlementState, c: Vector2, rad: float, sr: float, civ: CivilizationState) -> void:
	var col: Color = UITheme.civ_color(civ)
	var is_cap: bool = civ != null and civ.capital_id == s.id
	draw_circle(c + Vector2(1.5, 3.0), sr * 0.95 + 2.0, Color(0.04, 0.07, 0.08, 0.35))
	var roof: Color = _civ_roof_palette(civ)[0]
	var wall: Color = Color("#e7d7b6")
	# Clearing.
	draw_circle(c, sr * 1.05, _alpha(Color("#c9b586"), 0.7))
	# A few little roofs.
	var count: int = clampi(1 + _tier_rank(s.tier), 2, 5)
	for i: int in range(count):
		var ang: float = -PI * 0.9 + float(i) * 1.2
		var p: Vector2 = c + _polar(ang, sr * 0.42)
		var bw: float = sr * 0.34
		var bh: float = sr * 0.3
		draw_rect(Rect2(p.x - bw * 0.5, p.y - bh * 0.2, bw, bh), wall)
		draw_colored_polygon(PackedVector2Array([Vector2(p.x - bw * 0.62, p.y - bh * 0.2), Vector2(p.x, p.y - bh * 0.95), Vector2(p.x + bw * 0.62, p.y - bh * 0.2)]), roof.lerp(col, 0.2))
	if is_cap:
		var d: float = sr * 0.62
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), col)
		draw_polyline(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0), c + Vector2(0, -d)]), Color(1.0, 0.96, 0.86, 0.95), 1.6, true)
		draw_circle(c, d * 0.32, Color(0.05, 0.06, 0.08, 0.95))
	else:
		draw_circle(c, sr * 0.22, Color(1, 0.95, 0.82, 0.9))
		draw_circle(c, sr * 0.12, col.darkened(0.15))


func _draw_settlement_cluster(s: SettlementState, c: Vector2, rad: float, sr: float, civ: CivilizationState) -> void:
	var feat: Dictionary = _settle_feat.get(s.id, {})
	if feat.is_empty():
		_draw_settlement_icon(s, c, rad, sr, civ)
		return
	var col: Color = UITheme.civ_color(civ)
	var palette: Array = _civ_roof_palette(civ)
	var roof_col: Color = palette[0]
	var roof_col2: Color = palette[1]
	var wall_col: Color = Color("#ead9b8")
	var is_cap: bool = civ != null and civ.capital_id == s.id
	var rank: int = _tier_rank(s.tier)
	var tribal: bool = civ != null and (civ.society_type in ["tribal", "clan", "chiefdom", "nomadic"] or civ.government in ["tribal_confederation", "clan_chiefdom"])
	var fortified: bool = rank >= 4 or s.infrastructure >= 68.0 or (civ != null and civ.society_type in ["feudal", "monarchy"] and rank >= 3)
	var religious_center: bool = civ != null and (civ.government == "theocracy" or civ.clergy_power > 0.48) or s.buildings.has("temple") or s.buildings.has("cathedral") or s.buildings.has("church") or s.buildings.has("shrine")
	var industrial: bool = civ != null and (civ.society_type == "industrial" or s.buildings.has("workshop") and s.buildings.has("smelter") or s.buildings.has("factory") or s.buildings.has("foundry"))
	# Clearing and soft shadow.
	draw_circle(c + Vector2(rad * 0.08, rad * 0.16), sr * 1.2, Color(0.05, 0.09, 0.09, 0.22))
	draw_colored_polygon(_hex_points(c + Vector2(0, rad * 0.08), sr * 1.14), Color("#c8b17d"))
	draw_colored_polygon(_hex_points(c + Vector2(0, rad * 0.08) + Vector2(rad * 0.08, rad * 0.13), sr * 1.04), Color(0.1, 0.08, 0.04, 0.18))
	draw_colored_polygon(_hex_points(c + Vector2(0, rad * 0.06), sr), Color("#d6c08b"))
	draw_circle(c + Vector2(-sr * 0.1, -sr * 0.06), sr * 0.72, _alpha(Color("#e1cc98"), 0.5))
	# Fortification walls behind buildings.
	if fortified and not tribal:
		var wall_r: float = sr * 1.04
		draw_arc(c + Vector2(0, rad * 0.05), wall_r, 0.0, TAU, 30, Color("#7f7463"), maxf(2.4, sr * 0.1), true)
		draw_arc(c + Vector2(0, rad * 0.05), wall_r, PI * 0.85, PI * 2.15, 26, Color("#a99c84"), maxf(1.5, sr * 0.045), true)
		var towers: int = 8 if rank >= 4 else 6
		for i: int in range(towers):
			var ang: float = float(i) * TAU / float(towers) + 0.2
			if absf(ang - PI * 0.5) < 0.5:
				continue
			var tp: Vector2 = c + Vector2(cos(ang), sin(ang)) * wall_r + Vector2(0, rad * 0.05)
			draw_rect(Rect2(tp.x - sr * 0.07, tp.y - sr * 0.11, sr * 0.14, sr * 0.16), Color("#958873"))
			draw_circle(tp + Vector2(0, -sr * 0.1), sr * 0.085, Color("#b3a58c"))
		# Gatehouse at the south.
		var gate: Vector2 = c + Vector2(0, rad * 0.05 + wall_r)
		draw_rect(Rect2(gate.x - sr * 0.16, gate.y - sr * 0.15, sr * 0.32, sr * 0.2), Color("#a3947d"))
		draw_rect(Rect2(gate.x - sr * 0.07, gate.y - sr * 0.09, sr * 0.14, sr * 0.14), Color("#4d3b2a"))
	# Fields inside the clearing ring (cropland color patches).
	var fields: Array = feat.get("fields", [])
	if int(s.buildings.get("cropland", 0)) + int(s.buildings.get("orchard", 0)) + int(s.buildings.get("market_garden", 0)) > 0:
		for i2: int in range(mini(3, fields.size())):
			var f: Dictionary = fields[i2]
			var fp: Vector2 = c + _polar(float(f["a"]) + 0.9, sr * 0.86)
			draw_circle(fp, sr * 0.16, _alpha(Color("#d6b65e") if float(f["c"]) > 0.4 else Color("#91b253"), 0.55))
	# Houses count grows with tier and housing level.
	var house_count: int = clampi(3 + rank * 3 + int(s.buildings.get("house", 0)), 3, 20)
	if s.population < 150.0:
		house_count = mini(house_count, 3)
	if tribal:
		house_count = clampi(2 + rank * 2, 2, 12)
	var houses: Array = feat.get("houses", [])
	for i3: int in range(mini(house_count, houses.size())):
		var h: Dictionary = houses[i3]
		var hp: Vector2 = c + _polar(float(h["a"]), float(h["d"]) * sr * 0.82) + Vector2(0, rad * 0.04)
		var hsize: float = sr * 0.23 * float(h["s"])
		if tribal:
			_draw_tent(hp, hsize * 1.25, roof_col.lerp(wall_col, 0.35), float(h["tone"]), col)
		else:
			_draw_house(hp, hsize, roof_col if float(h["roof"]) > 0.45 else roof_col2, wall_col, float(h["tone"]), float(h["floor"]) > 0.7, col)
	# Market stalls around the plaza.
	var stalls: Array = feat.get("stalls", [])
	if s.buildings.has("market") or s.population >= 500.0:
		for i4: int in range(mini(3, stalls.size())):
			var stl: Dictionary = stalls[i4]
			var sp: Vector2 = c + _polar(float(stl["a"]) + 0.6, sr * 0.44) + Vector2(0, rad * 0.04)
			_draw_stall(sp, sr * 0.14, col, float(stl["c"]))
	# Signature buildings from real owned buildings.
	for sv: Variant in feat.get("structures", []):
		var sd: Dictionary = sv
		var bid: String = str(sd["bid"])
		var kind: String = str(sd["kind"])
		if kind == "farm" or kind == "house":
			continue
		var bp: Vector2 = c + _polar(float(sd["a"]), float(sd["d"]) * sr * 0.9) + Vector2(0, rad * 0.03)
		var bscale: float = sr * 0.28 * float(sd["s"]) * (1.0 + 0.08 * float(int(sd["level"]) - 1))
		_draw_structure(bp, bscale, kind, int(sd["level"]), roof_col, roof_col2, wall_col, col, is_cap and kind == "civic", float(sd["tone"]))
	# Capital keep / council hall at the heart.
	if is_cap or s.buildings.has("council_hall") or rank >= 3:
		var keep_size: float = sr * (0.34 if is_cap else 0.27)
		_draw_structure(c + Vector2(0, -sr * 0.02), keep_size, "civic", int(s.buildings.get("council_hall", 1)) + (1 if is_cap else 0), roof_col, roof_col2, Color("#eadfca"), col, true, 0.5)
		# Banner flying from the keep.
		var banner_x: float = c.x + keep_size * 0.2
		var top_y: float = c.y - sr * 0.02 - keep_size * 1.75
		var wave: float = 0.0 if reduced_motion else sin(_time * 2.2 + float(s.id)) * keep_size * 0.12
		draw_line(Vector2(banner_x, top_y + keep_size * 0.5), Vector2(banner_x, top_y - keep_size * 0.42), Color("#5d4a36"), maxf(1.2, sr * 0.045), true)
		draw_colored_polygon(PackedVector2Array([Vector2(banner_x, top_y - keep_size * 0.42), Vector2(banner_x + keep_size * 0.5 + wave, top_y - keep_size * 0.27), Vector2(banner_x, top_y - keep_size * 0.08)]), col.lightened(0.18))
	# Port docks extending toward the water.
	if bool(feat.get("coastal", false)) and (s.population >= 360.0 or s.buildings.has("dock") or s.buildings.has("harbor") or s.buildings.has("port")):
		var dir: Vector2 = _water_dirs.get(r_id_from_settlement(s), Vector2.ZERO)
		if dir == Vector2.ZERO:
			dir = Vector2(0.7, 0.7).normalized()
		var dock_start: Vector2 = c + dir * sr * 0.78
		var dock_end: Vector2 = c + dir * sr * 1.55
		var side_d: Vector2 = dir.orthogonal()
		var dock_pts: PackedVector2Array = PackedVector2Array([dock_start - side_d * sr * 0.13, dock_end - side_d * sr * 0.1, dock_end + side_d * sr * 0.1, dock_start + side_d * sr * 0.13])
		draw_colored_polygon(dock_pts, Color("#9c764c"))
		for pi: int in range(4):
			var t: float = float(pi) / 3.0
			var p_a: Vector2 = dock_start.lerp(dock_end, t) - side_d * sr * 0.12
			var p_b: Vector2 = dock_start.lerp(dock_end, t) + side_d * sr * 0.12
			draw_line(p_a, p_b, Color("#6e5234"), maxf(1.0, sr * 0.035), true)
		# Bobbing boat at the dock.
		var bob: float = 0.0 if reduced_motion else sin(_time * 1.8 + float(s.id)) * sr * 0.045
		var boat_p: Vector2 = dock_end + dir * sr * 0.16 + Vector2(0, bob)
		var hull: PackedVector2Array = PackedVector2Array([boat_p - side_d * sr * 0.2, boat_p + side_d * sr * 0.16 - dir * sr * 0.05, boat_p + side_d * sr * 0.2 + dir * sr * 0.05, boat_p - side_d * sr * 0.14 + dir * sr * 0.13])
		draw_colored_polygon(hull, Color("#7b5637"))
		draw_colored_polygon(PackedVector2Array([boat_p - side_d * sr * 0.03, boat_p + Vector2(0, -sr * 0.34), boat_p + side_d * sr * 0.18 - Vector2(0, sr * 0.08)]), Color("#f3ead4"))
	# Industrial smoke plumes.
	if industrial and not reduced_motion:
		for k: int in range(3):
			var smoke_ph: float = fmod(_time * 0.42 + float(k) * 0.33 + float(s.id) * 0.17, 1.0)
			var sp2: Vector2 = c + Vector2(sr * (0.3 + 0.12 * float(k)), -sr * (0.34 + 0.25 * smoke_ph))
			draw_circle(sp2, sr * (0.08 + 0.11 * smoke_ph), Color(0.86, 0.84, 0.8, 0.28 * (1.0 - smoke_ph)))
	# Religious glow for holy cities.
	if religious_center:
		var r_pulse: float = 0.0 if reduced_motion else sin(_time * 1.2 + float(s.id)) * 0.04
		draw_arc(c + Vector2(0, rad * 0.04), sr * (1.13 + r_pulse), 0.0, TAU, 28, _alpha(Color("#f4df9a"), 0.3), maxf(1.6, sr * 0.05), true)


func r_id_from_settlement(s: SettlementState) -> int:
	return s.region_id


func _draw_house(p: Vector2, sz: float, roof: Color, wall: Color, tone: float, two_floor: bool, accent: Color) -> void:
	var w: float = sz * 1.35
	var h: float = sz * (1.08 if two_floor else 0.78)
	# Shadow.
	draw_colored_polygon(PackedVector2Array([Vector2(p.x - w * 0.55, p.y + sz * 0.3), Vector2(p.x + w * 0.75, p.y + sz * 0.3), Vector2(p.x + w * 0.55, p.y + sz * 0.58), Vector2(p.x - w * 0.35, p.y + sz * 0.55)]), Color(0.04, 0.08, 0.08, 0.25))
	# Side wall for a little depth.
	draw_rect(Rect2(p.x + w * 0.32, p.y - h, w * 0.24, h + sz * 0.2), wall.darkened(0.18))
	# Front wall.
	draw_rect(Rect2(p.x - w * 0.45, p.y - h, w * 0.8, h + sz * 0.2), wall.lerp(Color("#d4c4a4"), tone * 0.4))
	# Timber framing lines for temperate / northern styles.
	draw_line(Vector2(p.x - w * 0.45, p.y - h * 0.45), Vector2(p.x + w * 0.35, p.y - h * 0.45), wall.darkened(0.25), maxf(1.0, sz * 0.055), true)
	# Door and window.
	draw_rect(Rect2(p.x - w * 0.1, p.y - h * 0.32, w * 0.22, h * 0.32 + sz * 0.18), Color("#5e4630"))
	if two_floor:
		draw_rect(Rect2(p.x - w * 0.28, p.y - h * 0.86, w * 0.16, sz * 0.22), Color("#f4d985"))
		draw_rect(Rect2(p.x + w * 0.13, p.y - h * 0.86, w * 0.16, sz * 0.22), Color("#f4d985"))
	else:
		draw_rect(Rect2(p.x + w * 0.12, p.y - h * 0.66, w * 0.15, sz * 0.2), Color("#f4d985") if tone > 0.35 else Color("#4e5c63"))
	# Roof: warm gabled roof with highlight edge.
	var roof_top: Vector2 = Vector2(p.x - w * 0.02, p.y - h - sz * 0.66)
	draw_colored_polygon(PackedVector2Array([Vector2(p.x - w * 0.58, p.y - h), roof_top, Vector2(p.x + w * 0.5, p.y - h)]), roof)
	draw_colored_polygon(PackedVector2Array([Vector2(p.x + w * 0.32, p.y - h), roof_top, Vector2(p.x + w * 0.5, p.y - h)]), roof.darkened(0.18))
	draw_polyline(PackedVector2Array([Vector2(p.x - w * 0.58, p.y - h), roof_top, Vector2(p.x + w * 0.5, p.y - h)]), Color(0.1, 0.07, 0.05, 0.45), maxf(1.0, sz * 0.055), true)
	# Tiny chimney with hearth smoke.
	draw_rect(Rect2(p.x + w * 0.18, roof_top.y + sz * 0.2, sz * 0.12, sz * 0.36), roof.darkened(0.28))
	if not reduced_motion and tone > 0.45:
		var t: float = fmod(_time * 0.35 + float(p.x + p.y) * 0.011, 1.0)
		draw_circle(Vector2(p.x + w * 0.24 + t * sz * 0.25, roof_top.y + sz * 0.12 - t * sz * 0.65), sz * (0.07 + t * 0.09), Color(0.95, 0.93, 0.88, 0.2 * (1.0 - t)))
	if accent.a > 0.0 and roof_top != Vector2.ZERO:
		pass


func _draw_tent(p: Vector2, sz: float, cloth: Color, tone: float, accent: Color) -> void:
	var w: float = sz * 1.3
	draw_circle(p + Vector2(sz * 0.25, sz * 0.42), sz * 0.8, Color(0.04, 0.08, 0.08, 0.22))
	var tip: Vector2 = p + Vector2(0, -sz * 1.35)
	draw_colored_polygon(PackedVector2Array([Vector2(p.x - w * 0.55, p.y + sz * 0.35), tip, Vector2(p.x + w * 0.55, p.y + sz * 0.35)]), cloth.lerp(Color("#d6b98c"), tone * 0.35))
	draw_colored_polygon(PackedVector2Array([tip, Vector2(p.x + w * 0.2, p.y + sz * 0.35), Vector2(p.x + w * 0.55, p.y + sz * 0.35)]), cloth.darkened(0.18))
	draw_line(tip, tip + Vector2(-w * 0.12, -sz * 0.18), Color("#69513a"), maxf(1.0, sz * 0.05), true)
	draw_line(tip, tip + Vector2(w * 0.12, -sz * 0.16), Color("#69513a"), maxf(1.0, sz * 0.05), true)
	# Painted band.
	draw_line(Vector2(p.x - w * 0.30, p.y + sz * 0.02), Vector2(p.x + w * 0.30, p.y + sz * 0.02), _alpha(accent.lightened(0.2), 0.85), maxf(1.2, sz * 0.07), true)
	draw_colored_polygon(PackedVector2Array([Vector2(p.x - w * 0.12, p.y + sz * 0.35), Vector2(p.x, p.y - sz * 0.08), Vector2(p.x + w * 0.12, p.y + sz * 0.35)]), Color("#4d3928"))


func _draw_stall(p: Vector2, sz: float, accent: Color, tone: float) -> void:
	draw_rect(Rect2(p.x - sz, p.y - sz * 0.2, sz * 2.0, sz * 0.8), Color("#7c5d3e"))
	draw_line(Vector2(p.x - sz * 0.8, p.y - sz * 0.2), Vector2(p.x - sz * 0.8, p.y - sz * 1.1), Color("#5c432c"), maxf(1.0, sz * 0.15), true)
	draw_line(Vector2(p.x + sz * 0.8, p.y - sz * 0.2), Vector2(p.x + sz * 0.8, p.y - sz * 1.1), Color("#5c432c"), maxf(1.0, sz * 0.15), true)
	var c1: Color = accent.lightened(0.22)
	var c2: Color = Color("#efe1c2")
	var n: int = 4
	for i: int in range(n):
		var x0: float = p.x - sz * 1.05 + float(i) * sz * 2.1 / float(n)
		var x1: float = x0 + sz * 2.1 / float(n)
		var top_y: float = p.y - sz * 1.45
		draw_colored_polygon(PackedVector2Array([Vector2(x0, p.y - sz * 0.85), Vector2(x1, p.y - sz * 0.85), Vector2(x1 + sz * 0.08, top_y), Vector2(x0 + sz * 0.08, top_y)]), c1 if i % 2 == 0 else c2)
	# Tiny goods on the counter.
	draw_circle(Vector2(p.x - sz * 0.4, p.y - sz * 0.1), sz * 0.16, Color("#d8a24b") if tone > 0.5 else Color("#84a957"))
	draw_circle(Vector2(p.x + sz * 0.1, p.y - sz * 0.08), sz * 0.14, Color("#b65b42"))
	draw_circle(Vector2(p.x + sz * 0.48, p.y - sz * 0.1), sz * 0.13, Color("#6b93b0"))


func _draw_structure(p: Vector2, sz: float, kind: String, level: int, roof: Color, roof2: Color, wall: Color, accent: Color, grand: bool, tone: float) -> void:
	match kind:
		"temple":
			var w: float = sz * 1.9
			var h: float = sz * 1.1
			draw_circle(p + Vector2(sz * 0.3, sz * 0.5), sz * 1.1, Color(0.04, 0.08, 0.08, 0.22))
			# Stepped plinth.
			draw_rect(Rect2(p.x - w * 0.62, p.y + sz * 0.22, w * 1.24, sz * 0.22), Color("#c8bda6"))
			draw_rect(Rect2(p.x - w * 0.55, p.y - h * 0.05, w * 1.1, sz * 0.3), Color("#ddd2bc"))
			# Columns.
			draw_rect(Rect2(p.x - w * 0.42, p.y - h * 0.8, w * 0.84, h * 0.78), Color("#e8dfcc"))
			for i: int in range(4):
				var cx: float = p.x - w * 0.42 + float(i) * w * 0.28
				draw_line(Vector2(cx, p.y - h * 0.78), Vector2(cx, p.y - h * 0.05), Color("#b8aa90"), maxf(1.2, sz * 0.09), true)
			# Roof / dome / spire.
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - w * 0.62, p.y - h * 0.78), Vector2(p.x, p.y - h * 1.28), Vector2(p.x + w * 0.62, p.y - h * 0.78)]), roof2.lerp(Color("#e8d6a2"), 0.4))
			if level >= 2 or grand:
				draw_circle(Vector2(p.x, p.y - h * 1.2), w * 0.2, Color("#ecd58e"))
				draw_line(Vector2(p.x, p.y - h * 1.2), Vector2(p.x, p.y - h * 1.75), Color("#d5b25e"), maxf(1.4, sz * 0.08), true)
				draw_circle(Vector2(p.x, p.y - h * 1.78), sz * 0.14, Color("#f3df9a"))
			else:
				draw_line(Vector2(p.x, p.y - h * 1.28), Vector2(p.x, p.y - h * 1.55), Color("#d5b25e"), maxf(1.2, sz * 0.07), true)
			draw_rect(Rect2(p.x - sz * 0.16, p.y - h * 0.3, sz * 0.32, h * 0.3), Color("#4f3c2a"))
		"market":
			_draw_stall(p, sz * 0.85, accent, tone)
			_draw_stall(p + Vector2(sz * 1.15, sz * 0.28), sz * 0.62, roof2, 1.0 - tone)
		"civic":
			var w2: float = sz * (2.1 if grand else 1.65)
			var h2: float = sz * (1.35 if grand else 1.0)
			draw_circle(p + Vector2(sz * 0.3, sz * 0.55), sz * 1.15, Color(0.04, 0.08, 0.08, 0.24))
			# Main hall.
			draw_rect(Rect2(p.x - w2 * 0.5, p.y - h2 * 0.7, w2, h2 * 0.7 + sz * 0.3), wall)
			draw_rect(Rect2(p.x + w2 * 0.22, p.y - h2 * 0.7, w2 * 0.28, h2 * 0.7 + sz * 0.3), wall.darkened(0.16))
			# Roof.
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - w2 * 0.58, p.y - h2 * 0.7), Vector2(p.x, p.y - h2 * 1.15), Vector2(p.x + w2 * 0.58, p.y - h2 * 0.7)]), roof)
			draw_colored_polygon(PackedVector2Array([Vector2(p.x + w2 * 0.12, p.y - h2 * 0.7), Vector2(p.x, p.y - h2 * 1.15), Vector2(p.x + w2 * 0.58, p.y - h2 * 0.7)]), roof.darkened(0.16))
			# Tower.
			var tw: float = sz * 0.55
			var th: float = sz * (1.75 if grand else 1.3)
			draw_rect(Rect2(p.x - tw * 0.5, p.y - th, tw, th + sz * 0.2), wall.lightened(0.05))
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - tw * 0.62, p.y - th), Vector2(p.x, p.y - th - sz * 0.62), Vector2(p.x + tw * 0.62, p.y - th)]), roof2)
			# Windows and door.
			draw_rect(Rect2(p.x - tw * 0.14, p.y - th * 0.74, tw * 0.28, tw * 0.44), Color("#f4d985"))
			draw_rect(Rect2(p.x - w2 * 0.26, p.y - h2 * 0.12, w2 * 0.16, h2 * 0.42), Color("#5a422c"))
			draw_rect(Rect2(p.x - w2 * 0.02, p.y - h2 * 0.46, w2 * 0.12, h2 * 0.16), Color("#f4d985"))
		"military":
			var w3: float = sz * 1.75
			var h3: float = sz * 1.0
			draw_circle(p + Vector2(sz * 0.25, sz * 0.5), sz, Color(0.04, 0.08, 0.08, 0.22))
			draw_rect(Rect2(p.x - w3 * 0.5, p.y - h3 * 0.7, w3, h3 * 0.7 + sz * 0.28), Color("#8f8a80"))
			# Crenellations.
			for i: int in range(4):
				var bx: float = p.x - w3 * 0.5 + float(i) * w3 * 0.27
				draw_rect(Rect2(bx, p.y - h3 * 0.9, w3 * 0.16, h3 * 0.24), Color("#9f998d"))
			# Corner tower.
			draw_rect(Rect2(p.x + w3 * 0.25, p.y - h3 * 1.25, w3 * 0.32, h3 * 1.25 + sz * 0.3), Color("#a39d91"))
			draw_colored_polygon(PackedVector2Array([Vector2(p.x + w3 * 0.2, p.y - h3 * 1.25), Vector2(p.x + w3 * 0.41, p.y - h3 * 1.72), Vector2(p.x + w3 * 0.62, p.y - h3 * 1.25)]), roof.darkened(0.1))
			draw_rect(Rect2(p.x - w3 * 0.14, p.y - h3 * 0.22, w3 * 0.22, h3 * 0.24), Color("#4c3b2c"))
			# Spear / banner.
			draw_line(Vector2(p.x - w3 * 0.3, p.y - h3 * 0.7), Vector2(p.x - w3 * 0.3, p.y - h3 * 1.55), Color("#5d4a36"), maxf(1.2, sz * 0.06), true)
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - w3 * 0.3, p.y - h3 * 1.55), Vector2(p.x - w3 * 0.05, p.y - h3 * 1.38), Vector2(p.x - w3 * 0.3, p.y - h3 * 1.22)]), accent)
		"port":
			# Boathouse with painted roof and mast.
			var w4: float = sz * 1.55
			var h4: float = sz * 0.85
			draw_rect(Rect2(p.x - w4 * 0.5, p.y - h4 * 0.55, w4, h4 * 0.55 + sz * 0.24), wall.darkened(0.06))
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - w4 * 0.6, p.y - h4 * 0.55), Vector2(p.x, p.y - h4 * 0.98), Vector2(p.x + w4 * 0.6, p.y - h4 * 0.55)]), roof2)
			draw_line(Vector2(p.x + w4 * 0.28, p.y - h4 * 0.6), Vector2(p.x + w4 * 0.28, p.y - h4 * 1.55), Color("#5d4631"), maxf(1.2, sz * 0.06), true)
			draw_colored_polygon(PackedVector2Array([Vector2(p.x + w4 * 0.3, p.y - h4 * 1.5), Vector2(p.x + w4 * 0.72, p.y - h4 * 1.05), Vector2(p.x + w4 * 0.3, p.y - h4 * 0.9)]), Color("#f1e6cf"))
			draw_circle(Vector2(p.x - w4 * 0.2, p.y - h4 * 0.2), maxf(1.4, sz * 0.14), Color("#7da1b5"))
		"industry":
			var w5: float = sz * 1.7
			var h5: float = sz * 0.9
			draw_rect(Rect2(p.x - w5 * 0.5, p.y - h5 * 0.5, w5, h5 * 0.5 + sz * 0.24), Color("#8b867c"))
			# Saw-tooth roof.
			for i: int in range(3):
				var rx: float = p.x - w5 * 0.5 + float(i) * w5 / 3.0
				draw_colored_polygon(PackedVector2Array([Vector2(rx, p.y - h5 * 0.5), Vector2(rx + w5 / 6.0, p.y - h5 * 0.98), Vector2(rx + w5 / 3.0, p.y - h5 * 0.5)]), roof.darkened(0.15))
			# Chimneys.
			for ci: int in range(2):
				var chx: float = p.x - w5 * 0.24 + float(ci) * w5 * 0.44
				draw_rect(Rect2(chx, p.y - h5 * 1.7, sz * 0.2, h5 * 1.2), Color("#6e655a"))
				draw_rect(Rect2(chx - sz * 0.03, p.y - h5 * 1.76, sz * 0.26, sz * 0.12), Color("#5a5249"))
			draw_rect(Rect2(p.x - w5 * 0.12, p.y - h5 * 0.1, w5 * 0.2, h5 * 0.32), Color("#f1a94e"))
		"scholar":
			var w6: float = sz * 1.55
			var h6: float = sz * 0.95
			draw_rect(Rect2(p.x - w6 * 0.5, p.y - h6 * 0.55, w6, h6 * 0.55 + sz * 0.24), wall.lightened(0.04))
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - w6 * 0.58, p.y - h6 * 0.55), Vector2(p.x, p.y - h6 * 1.08), Vector2(p.x + w6 * 0.58, p.y - h6 * 0.55)]), roof2.lerp(Color("#5f8796"), 0.25))
			# Arched window and small hanging sign.
			draw_circle(Vector2(p.x, p.y - h6 * 0.3), sz * 0.2, Color("#f4e4a8"))
			draw_rect(Rect2(p.x - sz * 0.12, p.y - h6 * 0.3, sz * 0.24, sz * 0.32), Color("#e7d69d"))
			draw_line(Vector2(p.x - w6 * 0.48, p.y - h6 * 0.42), Vector2(p.x + w6 * 0.48, p.y - h6 * 0.42), Color("#b8a98e"), maxf(1.0, sz * 0.06), true)
		"well":
			draw_circle(p, sz * 0.32, Color("#b5a88f"))
			draw_circle(p, sz * 0.2, Color("#4e8da3"))
			draw_circle(p + Vector2(-sz * 0.05, -sz * 0.05), sz * 0.07, Color(0.85, 0.96, 1.0, 0.65))
			draw_line(Vector2(p.x - sz * 0.38, p.y), Vector2(p.x - sz * 0.38, p.y - sz * 0.7), Color("#6b5035"), maxf(1.0, sz * 0.08), true)
			draw_line(Vector2(p.x + sz * 0.38, p.y), Vector2(p.x + sz * 0.38, p.y - sz * 0.7), Color("#6b5035"), maxf(1.0, sz * 0.08), true)
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - sz * 0.52, p.y - sz * 0.7), Vector2(p.x, p.y - sz * 1.1), Vector2(p.x + sz * 0.52, p.y - sz * 0.7)]), roof)
		_:
			_draw_house(p, sz * 0.8, roof, wall, tone, level >= 2, accent)


func _citizen_list(s: SettlementState) -> Array:
	if s.household_members.is_empty():
		return s.citizens
	return s.citizens + s.household_members


func _draw_citizens(s: SettlementState, c: Vector2, rad: float, sr: float, civ: CivilizationState) -> void:
	var roster: Array = _citizen_list(s)
	var col_base: Color = UITheme.civ_color(civ)
	var sel_cit: int = int(selected.get("id", -1)) if str(selected.get("type", "")) == "citizen" else -1
	for i: int in range(roster.size()):
		if typeof(roster[i]) != TYPE_DICTIONARY:
			continue
		var cd: Dictionary = roster[i]
		if not bool(cd.get("alive", true)):
			continue
		var p: Vector2 = _citizen_screen_pos(s, cd, i, c, rad)
		var cid: int = int(cd.get("id", -1))
		_draw_person(p, clampf(sr * 0.10, 1.4, 3.4), col_base, str(cd.get("class_id", "farmers")), cid == sel_cit or cid == _hover_citizen_id)
	# Ambient villagers for large populations.
	var ambient: int = 0
	if s.population > 400.0:
		ambient = clampi(int(s.population / 700.0), 1, 5 if quality == "high" else 2)
	for a: int in range(ambient):
		var look: float = float(a + 1) * 53.0 + float(s.id) * 7.0
		var dir: float = 1.0 if a % 2 == 0 else -1.0
		var ang: float = look * 0.9 + _time * (0.2 + 0.03 * float(a % 3)) * dir
		var orb: float = sr * (0.26 + 0.08 * float(a % 3))
		var p2: Vector2 = c + Vector2(cos(ang) * orb, sin(ang) * orb * 0.55) + Vector2(0, rad * 0.04)
		_draw_person(p2, clampf(sr * 0.085, 1.2, 2.8), col_base.lerp(Color("#d9c7a0"), 0.35), "laborers", false)


func _draw_person(p: Vector2, sz: float, base_col: Color, class_id: String, highlight: bool) -> void:
	var tunic: Color = base_col.lightened(0.12)
	match class_id:
		"farmers": tunic = Color("#9c8a56")
		"laborers": tunic = Color("#8a7d6b")
		"artisans": tunic = Color("#b0744f")
		"merchants": tunic = base_col.lightened(0.2)
		"scholars": tunic = Color("#6f89b0")
		"officials": tunic = Color("#8f6aa8")
		"landowners": tunic = Color("#c7a14b")
	# Shadow, tunic, head.
	draw_circle(p + Vector2(sz * 0.5, sz * 1.15), sz * 0.85, Color(0.05, 0.08, 0.08, 0.28))
	draw_line(p + Vector2(-sz * 0.28, sz * 0.55), p + Vector2(-sz * 0.28, sz * 1.1), Color("#4a3a2c"), maxf(1.0, sz * 0.34), true)
	draw_line(p + Vector2(sz * 0.28, sz * 0.55), p + Vector2(sz * 0.28, sz * 1.1), Color("#4a3a2c"), maxf(1.0, sz * 0.34), true)
	draw_circle(p, sz * 0.72, tunic)
	draw_circle(p + Vector2(0, -sz * 1.02), sz * 0.48, Color("#e6c7a2"))
	draw_circle(p + Vector2(0, -sz * 1.22), sz * 0.45, Color("#4a3628") if class_id != "landowners" else Color("#d9b75d"))
	if highlight:
		draw_arc(p + Vector2(0, -sz * 0.3), sz * 1.9, 0.0, TAU, 16, UITheme.accent(), maxf(1.4, sz * 0.35), true)


# ----------------------------- ATMOSPHERE --------------------------------

func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color, points: int = 18) -> void:
	if points != 18:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(points):
			var ang: float = TAU * float(i) / float(points)
			pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
		draw_colored_polygon(pts, col)
		return
	if _ellipse_unit.is_empty():
		for i: int in range(18):
			var ang: float = TAU * float(i) / 18.0
			_ellipse_unit.append(Vector2(cos(ang), sin(ang)))
	draw_set_transform(center, 0.0, Vector2(rx, ry))
	draw_colored_polygon(_ellipse_unit, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_atmosphere(rad: float) -> void:
	# Soft vignette.
	if quality != "low":
		var edge: Color = Color(0.02, 0.05, 0.07, 0.22)
		draw_rect(Rect2(0, 0, size.x, 26), _alpha(edge, 0.5))
		draw_rect(Rect2(0, size.y - 24, size.x, 24), _alpha(edge, 0.5))
	# Drifting cloud shadows and mist.
	if show_weather and not reduced_motion and quality != "low":
		var n: int = 5 if quality == "high" else 3
		for i: int in range(n):
			var cx: float = fmod(float(i) * 340.0 + _time * (5.0 + float(i) * 1.4), size.x + 420.0) - 210.0
			var cy: float = 80.0 + float(i) * 137.0 + sin(_time * 0.16 + float(i)) * 26.0
			var cw: float = 110.0 + float(i % 3) * 42.0
			# Drifting mist: soft elongated veils instead of disc-shaped clouds.
			var sh_col: Color = Color(0.03, 0.08, 0.1, 0.045)
			_draw_ellipse(Vector2(cx + 34.0, cy + 26.0), cw * 0.72, cw * 0.2, sh_col)
			_draw_ellipse(Vector2(cx + cw * 0.5, cy + 32.0), cw * 0.46, cw * 0.13, Color(0.03, 0.08, 0.1, 0.035))
			var cloud_col: Color = Color(0.92, 0.96, 0.97, 0.05 if not UITheme.high_contrast else 0.025)
			_draw_ellipse(Vector2(cx, cy), cw * 0.62, cw * 0.13, cloud_col)
			_draw_ellipse(Vector2(cx + cw * 0.34, cy + 6.0), cw * 0.42, cw * 0.1, cloud_col)
			_draw_ellipse(Vector2(cx - cw * 0.3, cy + 8.0), cw * 0.36, cw * 0.09, cloud_col)
	if UITheme.high_contrast:
		draw_rect(Rect2(0, 0, size.x, size.y), Color(0, 0, 0, 0.0))


# ----------------------------- TOOLTIP ------------------------------------

func _region_title(r: RegionState) -> String:
	if not r.land:
		return "Lake" if r.lake else "Open Sea"
	var s: SettlementState = world.settlement(r.settlement_id) if r.settlement_id >= 0 else null
	if s != null:
		return s.name
	return "%s District %d,%d" % [r.biome_display(), r.x + 1, r.y + 1]


func _draw_tooltip() -> void:
	var lines: Array = []
	# A hovered monument explains the Great Work that raised it.
	if _hover_monument_sid >= 0 and _hover_monument_wid != "":
		var mdef: Dictionary = GameData.great_works.get(_hover_monument_wid, {})
		var ms: SettlementState = world.settlement(_hover_monument_sid)
		var ms_name: String = ms.name if ms != null else "a lost city"
		lines.append({"text": str(mdef.get("name", _hover_monument_wid.capitalize())), "size": 15, "display": true, "color": UITheme.accent().lightened(0.15)})
		lines.append({"text": "Great Work monument · %s · stands in %s" % [str(mdef.get("category", "Wonder")), ms_name], "size": 11, "display": false, "color": UITheme.dim()})
		var mdesc: String = _clip_text(str(mdef.get("description", "")), 92)
		if mdesc != "":
			lines.append({"text": mdesc, "size": 11, "display": false, "color": UITheme.text()})
		lines.append({"text": "Click to inspect %s" % ms_name, "size": 11, "display": false, "color": UITheme.teal()})
	# Armies and battles take priority over the district under them.
	elif _hover_army >= 0:
		var ta: ArmyState = world.army(_hover_army)
		if ta != null and ta.active:
			var tc: CivilizationState = world.civ(ta.civ_id)
			var tcmd: NotablePerson = ArmySim.commander_of(world, ta)
			lines.append({"text": ta.display_name(), "size": 15, "display": true, "color": UITheme.civ_color(tc) if tc != null else UITheme.text()})
			lines.append({"text": "%s · %s" % [tc.name if tc != null else "Unknown", ta.status_label()], "size": 11, "display": false, "color": UITheme.dim()})
			lines.append({"text": "Strength %d · morale %d%% · supply %d%%" % [int(round(ta.strength)), int(round(ta.morale * 100.0)), int(round(ta.supply * 100.0))], "size": 11, "display": false, "color": UITheme.accent()})
			lines.append({"text": "Commander: %s · click to inspect" % (tcmd.name if tcmd != null else "none"), "size": 11, "display": false, "color": UITheme.teal()})
	elif _hover_revolt >= 0:
		var trv: RevoltState = world.revolt(_hover_revolt)
		if trv != null and trv.status == "active":
			var trc: CivilizationState = world.civ(trv.rebel_civ)
			var trp: CivilizationState = world.civ(trv.parent_civ)
			lines.append({"text": "Rebel faction: %s" % (trc.name if trc != null else "Rebels"), "size": 15, "display": true, "color": UITheme.civ_color(trc).lightened(0.15) if trc != null else UITheme.bad()})
			lines.append({"text": "Civil war vs %s · %s" % [trp.name if trp != null else "parent realm", trv.cause_text()], "size": 11, "display": false, "color": UITheme.dim()})
			lines.append({"text": "%d district(s) held · %s · click to inspect" % [trv.region_ids.size(), trv.outcome_label()], "size": 11, "display": false, "color": UITheme.accent()})
	elif _hover_battle >= 0:
		var tb: BattleState = world.battle(_hover_battle)
		if tb != null:
			lines.append({"text": tb.title(world), "size": 15, "display": true, "color": UITheme.text()})
			var tac: CivilizationState = world.civ(tb.attacker_civ)
			var tdc: CivilizationState = world.civ(tb.defender_civ)
			lines.append({"text": "%s vs %s · %s" % [tac.name if tac != null else "?", tdc.name if tdc != null else "?", "active clash" if tb.is_active() else "battle ended"], "size": 11, "display": false, "color": UITheme.dim()})
			lines.append({"text": "%s · losses %d vs %d · click to inspect" % [tb.terrain, tb.losses_att, tb.losses_def], "size": 11, "display": false, "color": UITheme.accent()})
	elif _hover_citizen_id >= 0:
		var cz: Dictionary = {}
		for s_c: SettlementState in world.settlements:
			for cv: Variant in _citizen_list(s_c):
				if typeof(cv) == TYPE_DICTIONARY and int((cv as Dictionary).get("id", -1)) == _hover_citizen_id:
					cz = cv
					break
			if not cz.is_empty():
				break
		if not cz.is_empty():
			lines.append({"text": str(cz.get("name", "Citizen")), "size": 15, "display": true, "color": UITheme.text()})
			lines.append({"text": SocietySim.describe_citizen(world, cz), "size": 11, "display": false, "color": UITheme.dim()})
			if typeof(cz.get("routine")) == TYPE_DICTIONARY:
				lines.append({"text": CitizenLife.describe_life(cz), "size": 11, "display": false, "color": UITheme.dim()})
				lines.append({"text": "This season: %s · Mood %d%%" % [str(cz.get("current_activity", "At daily work")), int(round(float(cz.get("mood", 0.5)) * 100.0))], "size": 11, "display": false, "color": UITheme.dim()})
				lines.append({"text": "Needs: %s" % CitizenLife.needs_summary(cz), "size": 11, "display": false, "color": UITheme.dim()})
			lines.append({"text": "Aims to %s · click to inspect" % SocietySim.aspiration_name(str(cz.get("aspiration", "community"))).to_lower(), "size": 11, "display": false, "color": UITheme.accent()})
	elif _hover_building_sid >= 0:
		lines.append({"text": GameData.building_name(_hover_building_id), "size": 15, "display": true, "color": UITheme.text()})
		var bs: SettlementState = world.settlement(_hover_building_sid)
		if bs != null:
			lines.append({"text": "%s · level %d · click to inspect" % [bs.name, int(bs.buildings.get(_hover_building_id, 0))], "size": 11, "display": false, "color": UITheme.dim()})
	else:
		var r: RegionState = null
		var s: SettlementState = null
		if _hover_settlement >= 0:
			s = world.settlement(_hover_settlement)
			if s != null:
				r = world.region(s.region_id)
		if r == null and _hover_region >= 0:
			r = world.region(_hover_region)
			if r != null and r.settlement_id >= 0:
				s = world.settlement(r.settlement_id)
		if r == null:
			return
		lines.append({"text": _region_title(r), "size": 15, "display": true, "color": UITheme.text()})
		if not r.land:
			lines.append({"text": "Lake" if r.lake else "Open sea", "size": 11, "display": false, "color": UITheme.dim()})
			if r.pollution > 0.15:
				lines.append({"text": "Pollution %d%%" % int(round(r.pollution * 100.0)), "size": 11, "display": false, "color": UITheme.warn()})
		else:
			if r.owner >= 0:
				var civ: CivilizationState = world.civ(r.owner)
				if civ != null:
					lines.append({"text": "%s · %s" % [civ.name, civ.culture_name], "size": 11, "display": false, "color": UITheme.civ_color(civ).lightened(0.2)})
			else:
				lines.append({"text": "Unclaimed land", "size": 11, "display": false, "color": UITheme.faint()})
			var sub: String = r.biome_display()
			if s != null:
				sub += " · %s people" % UIKit.fmt_int(s.population)
			lines.append({"text": sub, "size": 11, "display": false, "color": UITheme.dim()})
			match layer:
				"political":
					if r.owner >= 0:
						var c2: CivilizationState = world.civ(r.owner)
						lines.append({"text": "%s · %d districts · stability %d%%" % [GameData.government_name(c2.government), world.region_count(c2.id), int(round(c2.stability * 100.0))], "size": 11, "display": false, "color": UITheme.dim()})
				"climate":
					lines.append({"text": "%d°C · %d mm rain per year · %s" % [int(round(r.temperature)), int(round(r.rainfall)), PlanetSim.weather_label(r.weather)], "size": 11, "display": false, "color": UITheme.info()})
					lines.append({"text": "Snow %d%% · wind %d%% · %s" % [int(round(r.snow * 100.0)), int(round(r.wind * 100.0)), PlanetSim.season_label(world)], "size": 11, "display": false, "color": UITheme.info()})
				"environment":
					lines.append({"text": "Soil %d%% · Forest %d%% · Pollution %d%%" % [int(round(r.soil_health * 100.0)), int(round(r.forest * 100.0)), int(round(r.pollution * 100.0))], "size": 11, "display": false, "color": UITheme.good()})
					lines.append({"text": "Ground moisture %d%% · fire danger %d%%" % [int(round(r.moisture * 100.0)), int(round(EnvironmentSim.wildfire_danger_for(r.moisture) * 100.0))], "size": 11, "display": false, "color": UITheme.info()})
					lines.append({"text": "Plant cover %d%% · erosion %d%% · water table %d%%" % [int(round(r.vegetation * 100.0)), int(round(r.erosion * 100.0)), int(round(r.water_table * 100.0))], "size": 11, "display": false, "color": UITheme.good()})
					lines.append({"text": "Wildlife: " + PlanetSim.wildlife_summary(r), "size": 11, "display": false, "color": UITheme.accent()})
					if r.anomaly != "":
						lines.append({"text": "%s (%d months left)" % [r.anomaly_display(), r.anomaly_months], "size": 11, "display": false, "color": UITheme.bad()})
				"resources":
					var parts: Array[String] = []
					for k: Variant in r.deposits:
						if float(r.deposits[k]) >= 0.05:
							parts.append("%s %d%%" % [GameData.resource_name(str(k)), int(round(float(r.deposits[k]) * 100.0))])
					lines.append({"text": "Deposits: " + (", ".join(parts) if not parts.is_empty() else "none worth mining"), "size": 11, "display": false, "color": UITheme.accent()})
				"population":
					if s != null:
						lines.append({"text": "Satisfaction %d%% · housing %d%% full" % [int(round(s.satisfaction * 100.0)), int(round(s.housing_use_ratio() * 100.0))], "size": 11, "display": false, "color": UITheme.dim()})
				"economy":
					if s != null:
						lines.append({"text": "Produces %s gold/mo · wealth %s" % [UIKit.fmt_int(s.production_value), UIKit.fmt_int(s.wealth)], "size": 11, "display": false, "color": UITheme.accent()})
						lines.append({"text": "Grain price %.2f · food coverage %d%%" % [float(world.prices.get("grain", 2.0)), int(round(s.last_food_ratio * 100.0))], "size": 11, "display": false, "color": UITheme.dim()})
				"infrastructure":
					if s != null:
						lines.append({"text": "Roads and public works %d%%" % int(round(s.infrastructure)), "size": 11, "display": false, "color": UITheme.teal()})
				"trade":
					if s != null:
						lines.append({"text": "Trade volume %s units/mo · exports %s · imports %s" % [UIKit.fmt_int(s.trade_volume), UIKit.fmt_int(s.export_value), UIKit.fmt_int(s.import_value)], "size": 11, "display": false, "color": UITheme.accent()})
				"culture":
					if r.owner >= 0:
						var c3: CivilizationState = world.civ(r.owner)
						lines.append({"text": "%s traditions · influence %d" % [c3.culture_name, int(round(c3.culture_influence))], "size": 11, "display": false, "color": UITheme.dim()})
				"religion":
					if r.owner >= 0:
						var c4: CivilizationState = world.civ(r.owner)
						lines.append({"text": "%s · tolerance %d%% · diversity %d faith(s)" % [ReligionSim.religion_name(world, c4.religion_id), int(round(c4.religious_tolerance * 100.0)), c4.religion_mix.size()], "size": 11, "display": false, "color": UITheme.accent()})
				"society":
					if r.owner >= 0:
						var c5: CivilizationState = world.civ(r.owner)
						lines.append({"text": "%s · mobility %d%%" % [SocietySim.society_name(c5.society_type), int(round(c5.social_mobility * 100.0))], "size": 11, "display": false, "color": UITheme.teal()})
				"terrain":
					lines.append({"text": "Fertility %d%% · forest %d%%%s" % [int(round(r.base_fertility * 100.0)), int(round(r.forest * 100.0)), " · river" if r.river else ""], "size": 11, "display": false, "color": UITheme.good()})
	if lines.is_empty():
		return
	var font: Font = UITheme.body_font()
	var pad_x: float = 12.0
	var pad_y: float = 9.0
	var w: float = 0.0
	var h: float = pad_y * 2.0
	for ln: Dictionary in lines:
		var fsize: int = UITheme.fs(int(ln["size"]))
		var tw: float = font.get_string_size(str(ln["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		w = maxf(w, tw)
		h += float(fsize) + 5.0
	w += pad_x * 2.0
	var box: Rect2 = Rect2(_mouse_pos + Vector2(18.0, 20.0), Vector2(w, h))
	# Keep tooltips over the map itself: the right chrome margin holds the HUD
	# inspector and rail, so flip left and clamp before that edge.
	var map_right: float = size.x - (chrome.size.x if chrome.size.x > 0.0 else 0.0) - 8.0
	if box.position.x + box.size.x > map_right:
		box.position.x = _mouse_pos.x - w - 14.0
	if box.position.y + box.size.y > size.y - 8.0:
		box.position.y = size.y - h - 8.0
	box.position.x = clampf(box.position.x, 8.0, maxf(8.0, map_right - w))
	box.position.y = clampf(box.position.y, 8.0, maxf(8.0, size.y - h - 8.0))
	draw_style_box(UIKit.sb(Color(0.04, 0.065, 0.08, 0.95), UITheme.border(), 8, 1), box)
	draw_rect(Rect2(box.position + Vector2(0.0, 4.0), Vector2(3.0, maxf(0.0, h - 8.0))), UITheme.accent())
	var ty: float = box.position.y + pad_y
	for ln: Dictionary in lines:
		var fsize2: int = UITheme.fs(int(ln["size"]))
		ty += float(fsize2)
		var fnt: Font = UITheme.display_font() if bool(ln["display"]) else font
		draw_string(fnt, Vector2(box.position.x + pad_x, ty), str(ln["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize2, ln["color"])
		ty += 5.0
