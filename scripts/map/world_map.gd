class_name WorldMap
extends Control
## Hand-drawn hexagonal map with ten thematic layers, pan and zoom, hover
## tooltips, settlement markers, and selection highlighting.

signal region_clicked(rid: int)
signal settlement_clicked(sid: int)

const R: float = 16.0
const SQ3: float = 1.7320508
const BIOME_COLORS: Dictionary = {
	"grassland": "#6f8f50", "temperate_forest": "#3e6a45", "taiga": "#47665b",
	"tundra": "#8b9489", "desert": "#c2a468", "savanna": "#a79a54",
	"mediterranean": "#8b9a55", "tropical_rainforest": "#2e6e4f",
	"wetland": "#4e7a74", "mountains": "#7c7f86"
}
const RESOURCE_COLORS: Dictionary = {
	"stone": "#bcc4cc", "clay": "#c97f58", "iron_ore": "#8297c2",
	"copper_ore": "#dc8650", "coal": "#454b55"
}
const ANOMALY_COLORS: Dictionary = {
	"drought": "#f0a03c", "flood": "#4aa3d9", "storm": "#a4b2d4", "wildfire": "#e4572e", "blight": "#b58cd9"
}
const OCEAN_DEEP: Color = Color("#0e2131")
const OCEAN_SHALLOW: Color = Color("#1c4058")
const LAKE_COLOR: Color = Color("#2a6680")

var world: WorldState = null
var layer: String = "political"
var selected: Dictionary = {"type": "world", "id": -1}
var interactive: bool = true
var zoom: float = 1.0
var fit_zoom: float = 1.0
var pan: Vector2 = Vector2.ZERO
var chrome: Rect2 = Rect2(156, 74, 404, 42) # left, top, right, bottom covered by HUD
var _pressing: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _last_mouse: Vector2 = Vector2.ZERO
var _drag_total: float = 0.0
var _mouse_pos: Vector2 = Vector2.ZERO
var _mouse_inside: bool = false
var _hover_region: int = -1
var _hover_settlement: int = -1
var _max_pop: float = 1.0
var _max_prod: float = 1.0
var _label_ids: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(_on_resized)
	mouse_exited.connect(_on_mouse_exited)


func _on_resized() -> void:
	if world != null and size.x > 40.0 and size.y > 40.0:
		fit_view()
		queue_redraw()


func set_chrome(visible_hud: bool) -> void:
	chrome = Rect2(156, 74, 404, 42) if visible_hud else Rect2(0, 0, 0, 0)
	fit_view()
	queue_redraw()


func set_world(new_world: WorldState) -> void:
	world = new_world
	_hover_region = -1
	_hover_settlement = -1
	call_deferred("_deferred_fit")


func _deferred_fit() -> void:
	if world != null and size.x > 40.0:
		fit_view()
		queue_redraw()


func set_layer(new_layer: String) -> void:
	layer = new_layer
	queue_redraw()


func set_selection(sel: Dictionary) -> void:
	selected = sel.duplicate()
	queue_redraw()


func refresh() -> void:
	queue_redraw()


func _map_base_size() -> Vector2:
	if world == null:
		return Vector2.ONE
	return Vector2((float(world.width) + 0.5) * SQ3 * R, (float(world.height) * 1.5 + 0.7) * R)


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


func _base_center(r: RegionState) -> Vector2:
	return Vector2((float(r.x) + 0.5 * float(r.y & 1)) * SQ3 * R + SQ3 * R * 0.5, float(r.y) * 1.5 * R + R * 1.15)


func _screen_center(r: RegionState) -> Vector2:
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


# ----------------------------- INPUT --------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not interactive or world == null:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at(mb.position, 1.12)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at(mb.position, 1.0 / 1.12)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pressing = true
				_press_pos = mb.position
				_last_mouse = mb.position
				_drag_total = 0.0
				_hover_settlement = -1
			else:
				if _pressing and _drag_total < 6.0:
					_handle_click(mb.position)
				_pressing = false
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and mb.pressed:
			_pressing = true
			_press_pos = mb.position
			_last_mouse = mb.position
			_drag_total = 99.0
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and not mb.pressed:
			_pressing = false
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		_mouse_pos = mm.position
		_mouse_inside = true
		if _pressing:
			pan += mm.relative
			_drag_total += mm.relative.length()
			queue_redraw()
		else:
			var sid: int = _settlement_at(mm.position)
			var rid: int = -1 if sid >= 0 else _region_at(mm.position)
			if sid != _hover_settlement or rid != _hover_region:
				_hover_settlement = sid
				_hover_region = rid
			queue_redraw()


func _on_mouse_exited() -> void:
	_mouse_inside = false
	if not _pressing:
		_hover_region = -1
		_hover_settlement = -1
		queue_redraw()


func _zoom_at(pos: Vector2, factor: float) -> void:
	var old_zoom: float = zoom
	var min_zoom: float = fit_zoom * 0.72
	var max_zoom: float = fit_zoom * 5.0
	var new_zoom: float = clampf(zoom * factor, min_zoom, max_zoom)
	if absf(new_zoom - old_zoom) < 0.0001:
		return
	# Keep the world point under the cursor fixed while zooming.
	var world_pt: Vector2 = (pos - pan) / old_zoom
	zoom = new_zoom
	pan = pos - world_pt * zoom
	queue_redraw()


func _handle_click(pos: Vector2) -> void:
	var sid: int = _settlement_at(pos)
	if sid >= 0:
		settlement_clicked.emit(sid)
		return
	var rid: int = _region_at(pos)
	if rid >= 0:
		region_clicked.emit(rid)


func _settlement_at(pos: Vector2) -> int:
	if world == null:
		return -1
	var best: int = -1
	var best_d: float = maxf(13.0, R * zoom * 0.85)
	for s: SettlementState in world.settlements:
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var d: float = pos.distance_to(_screen_center(r))
		if d < best_d:
			best_d = d
			best = s.id
	return best


func _region_at(pos: Vector2) -> int:
	if world == null:
		return -1
	var p: Vector2 = (pos - pan) / zoom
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


# ----------------------------- DRAWING ------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.bg_deep())
	if world == null:
		return
	var rad: float = R * zoom
	_prepare_stats()
	# Soft drop shadow under the whole board.
	var base_size: Vector2 = _map_base_size() * zoom
	draw_rect(Rect2(pan + Vector2(10, 12), base_size), Color(0, 0, 0, 0.25))
	# 1. Hex fills.
	for r: RegionState in world.regions:
		var c: Vector2 = _screen_center(r)
		if c.x < -rad * 2.0 or c.y < -rad * 2.0 or c.x > size.x + rad * 2.0 or c.y > size.y + rad * 2.0:
			continue
		draw_colored_polygon(_hex_points(c, rad + 0.4), _fill_color(r))
	# 2. Layer-specific marks below settlements.
	_draw_layer_marks(rad)
	# 3. Coast and border outlines.
	_draw_outlines(rad)
	# 4. Selection and hover outlines.
	_draw_selection(rad)
	# 5. Settlement markers and labels.
	_draw_settlements(rad)
	# 6. Hover tooltip.
	if _mouse_inside and not _pressing and (_hover_region >= 0 or _hover_settlement >= 0):
		_draw_tooltip()


func _prepare_stats() -> void:
	_max_pop = 1.0
	_max_prod = 1.0
	_label_ids.clear()
	var ranked: Array = []
	for s: SettlementState in world.settlements:
		_max_pop = maxf(_max_pop, s.population)
		_max_prod = maxf(_max_prod, s.production_value)
		ranked.append([s.population, s.id])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var keep_n: int = 18
	for i: int in range(mini(keep_n, ranked.size())):
		_label_ids[int(ranked[i][1])] = true


func _biome_col(r: RegionState) -> Color:
	if not r.land:
		var depth: float = clampf(1.0 - r.elevation * 2.4, 0.0, 1.0)
		var oc: Color = OCEAN_SHALLOW.lerp(OCEAN_DEEP, depth)
		return oc.lightened(0.12) if UITheme.high_contrast else oc
	if r.lake:
		return LAKE_COLOR.lightened(0.08) if UITheme.high_contrast else LAKE_COLOR
	var col: Color = Color(str(BIOME_COLORS.get(r.biome, "#667a5a")))
	# Forest cover and relief add texture.
	col = col.lerp(Color("#285936"), clampf(r.forest * 0.42, 0.0, 0.42))
	if r.biome == "mountains" or r.elevation > 0.66:
		col = col.lightened(clampf((r.elevation - 0.66) * 0.8, 0.0, 0.22))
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
				return _biome_col(r).lerp(Color("#0d1a26"), 0.35)
			if r.owner >= 0:
				var civ: CivilizationState = world.civ(r.owner)
				var col: Color = UITheme.civ_color(civ)
				return col.lerp(_biome_col(r), 0.24).darkened(0.06)
			return _biome_col(r).lerp(Color("#2e3c49"), 0.62).darkened(0.12)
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
			# Spread settlement population across owned neighboring districts a little.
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
				return _biome_col(r).lerp(Color("#091420"), 0.55)
			if r.owner >= 0:
				var civ3: CivilizationState = world.civ(r.owner)
				return _biome_col(r).lerp(Color("#0f1a25"), 0.55).lerp(UITheme.civ_color(civ3), 0.16)
			return _biome_col(r).lerp(Color("#0d1620"), 0.68)
		"culture":
			if water:
				return _biome_col(r).lerp(Color("#0b141d"), 0.55)
			if r.owner >= 0:
				var civ4: CivilizationState = world.civ(r.owner)
				if civ4 != null:
					return UITheme.culture_color(civ4.culture_id, civ4.id).lerp(_biome_col(r), 0.22).darkened(0.05)
			return _biome_col(r).lerp(Color("#2c3945"), 0.6).darkened(0.15)
		"environment":
			if water:
				var wcol: Color = _biome_col(r)
				if r.pollution > 0.12:
					wcol = wcol.lerp(Color("#5b4c70"), clampf(r.pollution * 0.8, 0.0, 0.45))
				return wcol
			var soil: Color = Color("#b08a4a").lerp(Color("#4f7f4a"), clampf((r.soil_health - 0.35) / 0.8, 0.0, 1.0))
			soil = soil.lerp(Color("#1f5a38"), clampf(r.forest, 0.0, 1.0) * 0.5)
			soil = soil.lerp(Color("#7a5f8f"), clampf(r.pollution * 1.8, 0.0, 0.65))
			return soil
	# Fallback
	return _biome_col(r)


func _draw_layer_marks(rad: float) -> void:
	if layer in ["terrain", "climate", "environment", "political"]:
		_draw_rivers(rad, 0.55 if layer == "political" else 0.85)
	if layer == "resources":
		_draw_deposits(rad)
	elif layer == "environment":
		_draw_anomalies(rad)
	elif layer == "infrastructure":
		_draw_roads(rad)
	elif layer == "trade":
		_draw_trade_routes(rad)
	elif layer == "economy":
		_draw_market_links(rad)


func _draw_rivers(rad: float, opacity: float) -> void:
	var river_col: Color = _alpha(Color("#57b0e2"), opacity)
	var w: float = maxf(1.2, rad * 0.11)
	for r: RegionState in world.regions:
		if not r.river:
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -rad or c.y < -rad or c.x > size.x + rad or c.y > size.y + rad:
			continue
		var target: Vector2 = c
		if r.flow_to >= 0:
			var n: RegionState = world.region(r.flow_to)
			if n != null:
				target = _screen_center(n)
		else:
			for nid: int in r.neighbors:
				var n2: RegionState = world.region(nid)
				if n2 != null and not n2.land:
					target = _screen_center(n2)
					break
		if target != c:
			# Slightly curve the river so it does not look like a road.
			var mid: Vector2 = (c + target) * 0.5 + (target - c).orthogonal() * 0.12
			draw_polyline(PackedVector2Array([c, mid, target]), river_col, w, true)
		else:
			draw_circle(c, w * 0.9, river_col)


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
			var dot_r: float = clampf(2.0 + rich * rad * 0.32, 2.2, 9.0)
			var col: Color = Color(str(RESOURCE_COLORS.get(key, "#b0b7c3")))
			draw_circle(p, dot_r + 1.6, Color(0.02, 0.03, 0.05, 0.9))
			draw_circle(p, dot_r, col)
			draw_circle(p + Vector2(-dot_r * 0.3, -dot_r * 0.3), maxf(0.8, dot_r * 0.3), _alpha(Color.WHITE, 0.4))


func _draw_anomalies(rad: float) -> void:
	for r: RegionState in world.regions:
		if r.anomaly == "":
			continue
		var c: Vector2 = _screen_center(r)
		var col: Color = Color(str(ANOMALY_COLORS.get(r.anomaly, "#f0a03c")))
		draw_arc(c, rad * 0.56, 0.0, TAU, 22, col, maxf(2.0, rad * 0.13), true)
		draw_circle(c, maxf(2.0, rad * 0.12), col)


func _draw_roads(rad: float) -> void:
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		var pts: Array = []
		for sid: int in civ.settlement_ids:
			var s: SettlementState = world.settlement(sid)
			if s != null and s.civ_id == civ.id:
				var r: RegionState = world.region(s.region_id)
				if r != null:
					pts.append({"c": _screen_center(r), "infra": s.infrastructure})
		var col: Color = Color(0.98, 0.9, 0.72, 0.5) if not UITheme.high_contrast else Color(1.0, 0.95, 0.75, 0.75)
		for i: int in range(pts.size()):
			var a: Dictionary = pts[i]
			var best_d: float = 1e9
			var best_j: int = -1
			var second_d: float = 1e9
			var second_j: int = -1
			for j: int in range(pts.size()):
				if i == j:
					continue
				var d: float = (a["c"] as Vector2).distance_to((pts[j] as Dictionary)["c"] as Vector2)
				if d < best_d:
					second_d = best_d
					second_j = best_j
					best_d = d
					best_j = j
				elif d < second_d:
					second_d = d
					second_j = j
			for jj: int in [best_j, second_j]:
				if jj < 0 or jj < i:
					continue
				var b: Dictionary = pts[jj]
				var infra: float = clampf((float(a["infra"]) + float(b["infra"])) / 200.0, 0.0, 1.0)
				var width: float = (1.0 + infra * 2.2) * clampf(rad / (R * maxf(fit_zoom, 0.01)), 0.7, 2.2)
				draw_line(a["c"], b["c"], col, width, true)


func _draw_market_links(rad: float) -> void:
	# On the economy layer, draw faint links between trading partners with value colour.
	var active: Array = []
	for rt: TradeRouteState in world.trade_routes:
		if rt.active and rt.value > 0.8:
			active.append(rt)
	active.sort_custom(func(a: TradeRouteState, b: TradeRouteState) -> bool: return a.value < b.value)
	for rt2: TradeRouteState in active:
		_draw_route_curve(rt2, rad, 0.35, false)


func _draw_trade_routes(rad: float) -> void:
	var active: Array = []
	for rt: TradeRouteState in world.trade_routes:
		if rt.active and (rt.a_civ != rt.b_civ or rt.value >= 0.8):
			active.append(rt)
	active.sort_custom(func(a: TradeRouteState, b: TradeRouteState) -> bool: return a.value < b.value)
	for rt2: TradeRouteState in active:
		_draw_route_curve(rt2, rad, 0.82, true)


func _draw_route_curve(rt: TradeRouteState, rad: float, alpha: float, strong: bool) -> void:
	var sa: SettlementState = world.settlement(rt.a_settlement)
	var sb: SettlementState = world.settlement(rt.b_settlement)
	if sa == null or sb == null:
		return
	var ra: RegionState = world.region(sa.region_id)
	var rb: RegionState = world.region(sb.region_id)
	if ra == null or rb == null:
		return
	var a: Vector2 = _screen_center(ra)
	var b: Vector2 = _screen_center(rb)
	var col: Color = Color("#f0b45a") if rt.a_civ != rt.b_civ else Color("#8fd0c8")
	if rt.a_civ != rt.b_civ:
		var ca: CivilizationState = world.civ(rt.a_civ)
		if ca != null:
			col = col.lerp(UITheme.civ_color(ca), 0.28)
	col = _alpha(col, alpha if strong else alpha * 0.7)
	var dist: float = a.distance_to(b)
	if dist < 1.0:
		return
	var bend: float = minf(rad * 3.6, dist * 0.16) * (1.0 if rt.a_settlement < rt.b_settlement else -1.0)
	var mid: Vector2 = (a + b) * 0.5 + (b - a).orthogonal().normalized() * bend
	var width: float = 1.1
	if strong:
		width = clampf(0.9 + sqrt(maxf(rt.value, 0.0)) * 0.32, 1.1, 5.2) * clampf(rad / (R * maxf(fit_zoom, 0.01)), 0.75, 1.7)
	var pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 12
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var p: Vector2 = a.lerp(mid, t).lerp(mid.lerp(b, t), t)
		pts.append(p)
	draw_polyline(pts, col, width, true)
	# Small arrowhead at the destination end for the strongest routes.
	if strong and rt.value >= 6.0:
		var prev: Vector2 = pts[pts.size() - 2]
		var dir: Vector2 = (pts[pts.size() - 1] - prev).normalized()
		var side: Vector2 = dir.orthogonal()
		var tip: Vector2 = pts[pts.size() - 1]
		var sz: float = clampf(3.0 + width * 1.4, 4.0, 9.0)
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * sz + side * sz * 0.6, tip - dir * sz - side * sz * 0.6]), col)


func _draw_outlines(rad: float) -> void:
	var dark_line: Color = Color(0.02, 0.03, 0.05, 0.32 if not UITheme.high_contrast else 0.6)
	var light_border: Color = Color(1, 1, 1, 0.55) if UITheme.high_contrast else Color(0.96, 0.9, 0.78, 0.4)
	for r: RegionState in world.regions:
		var c: Vector2 = _screen_center(r)
		if c.x < -rad * 1.5 or c.y < -rad * 1.5 or c.x > size.x + rad * 1.5 or c.y > size.y + rad * 1.5:
			continue
		if not r.land:
			continue
		if layer in ["political", "culture"] and r.owner >= 0:
			var boundary: bool = false
			for nid: int in r.neighbors:
				var n: RegionState = world.region(nid)
				if n != null and n.land and n.owner != r.owner:
					boundary = true
					break
			if boundary:
				var col_b: Color = light_border
				if layer == "political":
					var civ: CivilizationState = world.civ(r.owner)
					col_b = _alpha(UITheme.civ_color(civ).lightened(0.35), 0.9)
				draw_polyline(_hex_loop(c, rad), col_b, maxf(1.6, rad * 0.09), true)
			else:
				draw_polyline(_hex_loop(c, rad), dark_line, 1.0, true)
		else:
			draw_polyline(_hex_loop(c, rad), dark_line, 1.0, true)


func _draw_selection(rad: float) -> void:
	if _hover_region >= 0 and layer != "political":
		var hr: RegionState = world.region(_hover_region)
		if hr != null:
			draw_polyline(_hex_loop(_screen_center(hr), rad * 0.98), Color(1, 1, 1, 0.38), maxf(1.5, rad * 0.08), true)
	var st: String = str(selected.get("type", ""))
	if st == "region":
		var rr: RegionState = world.region(int(selected.get("id", -1)))
		if rr != null:
			var c: Vector2 = _screen_center(rr)
			draw_polyline(_hex_loop(c, rad * 1.0), Color(0, 0, 0, 0.7), maxf(4.5, rad * 0.24), true)
			draw_polyline(_hex_loop(c, rad * 1.0), UITheme.accent(), maxf(2.4, rad * 0.12), true)
	elif st == "settlement":
		var s: SettlementState = world.settlement(int(selected.get("id", -1)))
		if s != null:
			var rs: RegionState = world.region(s.region_id)
			if rs != null:
				var cs: Vector2 = _screen_center(rs)
				draw_polyline(_hex_loop(cs, rad), _alpha(UITheme.accent(), 0.75), maxf(1.8, rad * 0.08), true)
				draw_arc(cs, maxf(9.0, rad * 0.62), 0.0, TAU, 30, Color(0, 0, 0, 0.7), maxf(5.0, rad * 0.2), true)
				draw_arc(cs, maxf(9.0, rad * 0.62), 0.0, TAU, 30, UITheme.accent(), maxf(2.4, rad * 0.1), true)
	elif st == "civ":
		var cid: int = int(selected.get("id", -1))
		for r2: RegionState in world.regions:
			if r2.owner == cid and r2.land:
				draw_polyline(_hex_loop(_screen_center(r2), rad * 0.97), _alpha(UITheme.accent(), 0.66), maxf(1.4, rad * 0.07), true)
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
						draw_polyline(_hex_loop(_screen_center(rc), rad), _alpha(UITheme.bad(), 0.85), maxf(2.0, rad * 0.09), true)
	elif st == "route":
		for rt: TradeRouteState in world.trade_routes:
			if rt.id == int(selected.get("id", -1)):
				var sa: SettlementState = world.settlement(rt.a_settlement)
				var sb: SettlementState = world.settlement(rt.b_settlement)
				if sa != null and sb != null:
					var ra: RegionState = world.region(sa.region_id)
					var rb: RegionState = world.region(sb.region_id)
					if ra != null and rb != null:
						var a: Vector2 = _screen_center(ra)
						var b: Vector2 = _screen_center(rb)
						var mid: Vector2 = (a + b) * 0.5 + (b - a).orthogonal().normalized() * minf(rad * 3.6, a.distance_to(b) * 0.16)
						var pts: PackedVector2Array = PackedVector2Array()
						for i: int in range(17):
							var t: float = float(i) / 16.0
							pts.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
						draw_polyline(pts, Color(0, 0, 0, 0.7), maxf(5.0, rad * 0.24), true)
						draw_polyline(pts, UITheme.accent(), maxf(2.2, rad * 0.11), true)
				break


func _draw_settlements(rad: float) -> void:
	var zoom_ratio: float = clampf(zoom / maxf(fit_zoom, 0.001), 0.8, 1.9)
	var fs: int = clampi(int(round(10.5 * pow(zoom_ratio, 0.35) * UITheme.font_scale)), 9, 16)
	var font: Font = UITheme.body_font()
	var show_all: bool = world.settlements.size() <= 30 or zoom >= fit_zoom * 1.22
	var war_civs: Dictionary = {}
	for w: WarState in world.wars:
		if w.active:
			war_civs[w.attacker] = true
			war_civs[w.defender] = true
	var sel_sid: int = int(selected.get("id", -1)) if str(selected.get("type", "")) == "settlement" else -1
	for s: SettlementState in world.settlements:
		var r: RegionState = world.region(s.region_id)
		if r == null:
			continue
		var c: Vector2 = _screen_center(r)
		if c.x < -40.0 or c.y < -40.0 or c.x > size.x + 40.0 or c.y > size.y + 40.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		var col: Color = UITheme.civ_color(civ)
		var is_cap: bool = civ != null and civ.capital_id == s.id
		var mr: float = clampf(rad * (0.34 if is_cap else 0.27), 3.4, 9.0)
		# Halo and marker.
		draw_circle(c, mr + 2.6, Color(0.02, 0.03, 0.05, 0.88))
		if is_cap:
			var d: float = mr * 1.55
			var diamond: PackedVector2Array = PackedVector2Array([
				c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0), c + Vector2(0, -d)
			])
			draw_colored_polygon(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3]]), col)
			draw_polyline(diamond, Color(1.0, 0.96, 0.86, 0.95), 1.6, true)
			draw_circle(c, mr * 0.42, Color(0.05, 0.06, 0.08, 0.95))
		else:
			draw_circle(c, mr + 1.0, Color(0.96, 0.93, 0.86, 0.92))
			draw_circle(c, mr, col)
			draw_circle(c + Vector2(-mr * 0.28, -mr * 0.28), maxf(0.8, mr * 0.26), Color(1, 1, 1, 0.38))
		# Distress or war indicators.
		var starving: bool = s.last_food_ratio < 0.8 or s.epidemic_months > 0
		if starving:
			draw_circle(c + Vector2(mr + 2.6, -mr - 1.8), 3.0, UITheme.bad())
			draw_circle(c + Vector2(mr + 2.6, -mr - 1.8), 1.2, Color(1, 1, 1, 0.85))
		if is_cap and war_civs.has(s.civ_id) and civ != null:
			draw_arc(c, mr + 6.5, 0.0, TAU, 26, UITheme.bad(), 2.0, true)
		# Label.
		var show_label: bool = show_all or is_cap or _label_ids.has(s.id) or s.id == sel_sid or s.id == _hover_settlement
		if not show_label:
			continue
		var txt: String = s.name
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
		var tsize: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var label_y: float = c.y + mr + 6.0 + float(fs)
		var lx: float = c.x - tsize.x * 0.5
		var ly: float = c.y + mr + 6.0
		var pill: Rect2 = Rect2(lx - 5.0, ly, tsize.x + 10.0, float(fs) + 6.0)
		var is_sel: bool = s.id == sel_sid
		var pill_bg: Color = Color(0.04, 0.06, 0.09, 0.9) if not UITheme.high_contrast else Color(0.0, 0.0, 0.0, 0.95)
		if is_sel:
			pill_bg = Color(UITheme.accent().r * 0.22, UITheme.accent().g * 0.2, UITheme.accent().b * 0.15, 0.95)
		draw_style_box(UIKit.sb(pill_bg, UITheme.accent() if is_sel else Color(1, 1, 1, 0.12), 5, 1), pill)
		draw_string(font, Vector2(lx, label_y - 2.0 + float(fs) * 0.1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.accent() if is_sel else UITheme.text())


func _region_title(r: RegionState) -> String:
	if not r.land:
		return "Lake" if r.lake else "Open Sea"
	var s: SettlementState = world.settlement(r.settlement_id) if r.settlement_id >= 0 else null
	if s != null:
		return s.name
	return "%s District %d,%d" % [r.biome_display(), r.x + 1, r.y + 1]


func _draw_tooltip() -> void:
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
	var lines: Array = []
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
				lines.append({"text": "%d°C · %d mm rain per year" % [int(round(r.temperature)), int(round(r.rainfall))], "size": 11, "display": false, "color": UITheme.info()})
			"environment":
				lines.append({"text": "Soil %d%% · Forest %d%% · Pollution %d%%" % [int(round(r.soil_health * 100.0)), int(round(r.forest * 100.0)), int(round(r.pollution * 100.0))], "size": 11, "display": false, "color": UITheme.good()})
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
			"terrain":
				lines.append({"text": "Fertility %d%% · forest %d%%%s" % [int(round(r.base_fertility * 100.0)), int(round(r.forest * 100.0)), " · river" if r.river else ""], "size": 11, "display": false, "color": UITheme.good()})
	# Layout.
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
	if box.position.x + box.size.x > size.x - 8.0:
		box.position.x = _mouse_pos.x - w - 14.0
	if box.position.y + box.size.y > size.y - 8.0:
		box.position.y = size.y - h - 8.0
	box.position.x = clampf(box.position.x, 8.0, maxf(8.0, size.x - w - 8.0))
	box.position.y = clampf(box.position.y, 8.0, maxf(8.0, size.y - h - 8.0))
	draw_style_box(UIKit.sb(Color(0.04, 0.06, 0.09, 0.95), UITheme.border(), 8, 1), box)
	draw_rect(Rect2(box.position + Vector2(0.0, 4.0), Vector2(3.0, maxf(0.0, h - 8.0))), UITheme.accent())
	var ty: float = box.position.y + pad_y
	for ln: Dictionary in lines:
		var fsize2: int = UITheme.fs(int(ln["size"]))
		ty += float(fsize2)
		var fnt: Font = UITheme.display_font() if bool(ln["display"]) else font
		draw_string(fnt, Vector2(box.position.x + pad_x, ty), str(ln["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize2, ln["color"])
		ty += 5.0
