class_name HudLayer
extends Control
## In-game chrome: top bar, map layer rail, inspector host, and chronicle ticker.

var app: Node = null
var inspector: InspectorPanel = null
var _topbar: PanelContainer = null
var _lbl_world: Label = null
var _lbl_date: Label = null
var _pause_btn: Button = null
var _speed_buttons: Dictionary = {}
var _rail: PanelContainer = null
var _layer_buttons: Dictionary = {}
var _ticker: PanelContainer = null
var _ticker_btn: Button = null
var _ticker_event_id: int = 0
var _topbar_buttons: Array[Button] = []
var _god_btn: Button = null
var _built: bool = false


func setup_ui(app_ref: Node) -> void:
	app = app_ref
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func rebuild_ui() -> void:
	_build()


func _build() -> void:
	UIKit.clear(self)
	_layer_buttons.clear()
	_speed_buttons.clear()
	_topbar_buttons.clear()
	_build_topbar()
	_build_rail()
	_build_ticker()
	inspector = InspectorPanel.new()
	inspector.app = app
	add_child(inspector)
	_built = true
	if app != null and app.world != null:
		refresh_all()


func _style_panel_box(p: PanelContainer, bg: Color, border: Color, radius: int, left_border: int = 0) -> void:
	var s: StyleBoxFlat = UIKit.sb(bg, border, radius, 1)
	if left_border > 0:
		s.border_width_left = left_border
	p.add_theme_stylebox_override("panel", s)


# ------------------------------ TOP BAR -----------------------------------

func _build_topbar() -> void:
	_topbar = PanelContainer.new()
	_topbar.anchor_left = 0.0
	_topbar.anchor_top = 0.0
	_topbar.anchor_right = 1.0
	_topbar.anchor_bottom = 0.0
	_topbar.offset_left = 0.0
	_topbar.offset_top = 0.0
	_topbar.offset_right = 0.0
	_topbar.offset_bottom = 64.0
	var sbx: StyleBoxFlat = UIKit.sb(UITheme.panel_solid(), UITheme.border_soft(), 0, 0)
	sbx.border_width_bottom = 1
	_topbar.add_theme_stylebox_override("panel", sbx)
	add_child(_topbar)
	var row: HBoxContainer = UIKit.hbox(14)
	_topbar.add_child(UIKit.margin(row, 18, 8, 14, 8))
	# Left: identity and date.
	var left: VBoxContainer = UIKit.vbox(1)
	left.custom_minimum_size = Vector2(372, 0)
	_lbl_world = UIKit.label("World", 24, UITheme.text(), true)
	_lbl_world.clip_text = true
	_lbl_date = UIKit.label("Year 1", 11, UITheme.dim())
	_lbl_date.clip_text = true
	left.add_child(_lbl_world)
	left.add_child(_lbl_date)
	row.add_child(left)
	row.add_child(UIKit.spacer(false, Vector2(4, 0)))
	# Center: time controls.
	var center: HBoxContainer = UIKit.hbox(5)
	center.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pause_btn = UIKit.small_button("Pause", "secondary", 12)
	_pause_btn.custom_minimum_size = Vector2(66, 30)
	_pause_btn.pressed.connect(func() -> void: app.toggle_pause())
	center.add_child(_pause_btn)
	for sp: int in [1, 2, 3]:
		var b: Button = UIKit.small_button("%dx" % sp, "secondary", 12)
		b.custom_minimum_size = Vector2(38, 30)
		b.tooltip_text = ["", "Slow: about one month per 1.6 seconds", "Normal: about one month per 0.6 seconds", "Fast: about one month per 0.2 seconds"][sp]
		b.pressed.connect(func() -> void: app.set_speed(sp))
		_speed_buttons[sp] = b
		center.add_child(b)
	var step_m: Button = UIKit.small_button("+ Month", "ghost", 12)
	step_m.custom_minimum_size = Vector2(62, 30)
	step_m.tooltip_text = "Advance one month while paused"
	step_m.pressed.connect(func() -> void: app.request_months(1))
	center.add_child(step_m)
	var step_y: Button = UIKit.small_button("+ Year", "ghost", 12)
	step_y.custom_minimum_size = Vector2(54, 30)
	step_y.tooltip_text = "Advance twelve months"
	step_y.pressed.connect(func() -> void: app.request_months(12))
	center.add_child(step_y)
	var step_10y: Button = UIKit.small_button("+10 Years", "ghost", 12)
	step_10y.custom_minimum_size = Vector2(72, 30)
	step_10y.tooltip_text = "Advance history ten years at once (pauses live play)"
	step_10y.pressed.connect(func() -> void: app.request_simulate_years(10))
	center.add_child(step_10y)
	row.add_child(center)
	row.add_child(UIKit.spacer(true))
	# Right: modal buttons.
	var right: HBoxContainer = UIKit.hbox(6)
	_god_btn = UIKit.small_button("God Tools", "primary", 12)
	_god_btn.custom_minimum_size = Vector2(84, 30)
	_god_btn.tooltip_text = "Open God Mode tools: shape lands, faiths, cultures, rulers, wars and events"
	_god_btn.pressed.connect(func() -> void: app.open_modal("god"))
	_god_btn.visible = false
	right.add_child(_god_btn)
	var defs: Array = [
		["Powers", "powers", "World powers (Steward role only)"],
		["Atlas", "overview", "World atlas: ranks, wars, treaties, and trends"],
		["Save", "save", "Save or load this world"],
		["Settings", "settings", "Display and accessibility settings"],
		["Help", "help", "How to play and controls"],
		["Menu", "pause", "Game menu"]
	]
	for d: Array in defs:
		var b: Button = UIKit.small_button(str(d[0]), "ghost", 12)
		b.custom_minimum_size = Vector2(56, 30)
		b.tooltip_text = str(d[2])
		var modal_name: String = str(d[1])
		b.pressed.connect(func() -> void: app.open_modal(modal_name))
		_topbar_buttons.append(b)
		right.add_child(b)
	row.add_child(right)


func _update_topbar() -> void:
	if app == null or app.world == null:
		return
	var w: WorldState = app.world
	var mode: String = str(w.settings.get("mode", "steward"))
	var role_text: String = mode.capitalize()
	if mode == "manage":
		var pc: CivilizationState = app.player_civ()
		if pc != null:
			role_text = "Manage · " + pc.name
	elif mode == "god":
		role_text = "God Mode"
	if _god_btn != null and is_instance_valid(_god_btn):
		_god_btn.visible = app.is_god()
	if _lbl_world.text != w.world_name:
		_lbl_world.text = w.world_name
	var date_text: String = _step_progress_text
	if date_text == "":
		date_text = "%s %d · Year %d  |  %s  |  %s  |  %s people" % [
			WorldState.MONTH_NAMES[clampi(w.month, 0, 11)], 15, w.year, w.era_name,
			role_text, UIKit.fmt_int(_total_pop())]
	if _last_date_text != date_text:
		_last_date_text = date_text
		_lbl_date.text = date_text
	var pause_text: String = "Resume" if app.speed == 0 else "Pause"
	if _last_pause_text != pause_text:
		_last_pause_text = pause_text
		_pause_btn.text = pause_text
	_style_button_cached(_pause_btn, "active" if app.speed == 0 else "secondary")
	for sp: int in _speed_buttons:
		_style_button_cached(_speed_buttons[sp], "active" if app.speed == sp else "secondary")
	if _topbar != null and is_instance_valid(_topbar):
		_topbar.visible = true


func _total_pop() -> float:
	if app == null or app.world == null:
		return 0.0
	var w: WorldState = app.world
	if _pop_world == w and _pop_tick == w.tick_count:
		return _pop_value
	var p: float = 0.0
	for s: SettlementState in w.settlements:
		p += s.population
	_pop_world = w
	_pop_tick = w.tick_count
	_pop_value = p
	return p


func _style_button_cached(b: Button, variant: String) -> void:
	if b == null or not is_instance_valid(b):
		return
	if str(b.get_meta("ui_style_key", "")) == variant:
		return
	b.set_meta("ui_style_key", variant)
	UIKit.style_button(b, variant, 12)


# ------------------------------ LEFT RAIL ---------------------------------

func _layer_button_style(b: Button, swatch: Color, active: bool) -> void:
	var bg: Color = Color(UITheme.accent().r, UITheme.accent().g, UITheme.accent().b, 0.15) if active else Color(0, 0, 0, 0)
	var bg_hover: Color = Color(UITheme.accent().r, UITheme.accent().g, UITheme.accent().b, 0.2) if active else UITheme.panel_alt()
	var s_n: StyleBoxFlat = UIKit.sb(bg, UITheme.border_soft(), 6, 0, 8, 5)
	var s_h: StyleBoxFlat = UIKit.sb(bg_hover, UITheme.border_soft(), 6, 0, 8, 5)
	var s_p: StyleBoxFlat = UIKit.sb(UITheme.panel_hi(), UITheme.accent(), 6, 0, 8, 5)
	for s: StyleBoxFlat in [s_n, s_h, s_p]:
		s.border_width_left = 3
		s.border_color = swatch if not active else UITheme.accent()
	b.add_theme_stylebox_override("normal", s_n)
	b.add_theme_stylebox_override("hover", s_h)
	b.add_theme_stylebox_override("pressed", s_p)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", UITheme.accent() if active else UITheme.text())
	b.add_theme_color_override("font_hover_color", UITheme.accent() if active else UITheme.text())
	b.add_theme_color_override("font_pressed_color", UITheme.accent())


func _build_rail() -> void:
	_rail = PanelContainer.new()
	_rail.anchor_left = 0.0
	_rail.anchor_top = 0.0
	_rail.anchor_right = 0.0
	_rail.anchor_bottom = 1.0
	_rail.offset_left = 10.0
	_rail.offset_top = 76.0
	_rail.offset_right = 150.0
	_rail.offset_bottom = -46.0
	_style_panel_box(_rail, UITheme.panel() if not UITheme.high_contrast else Color(UITheme.panel(), 0.98), UITheme.border_soft(), 10)
	add_child(_rail)
	var col: VBoxContainer = UIKit.vbox(3)
	_rail.add_child(UIKit.margin(col, 8, 10, 8, 8))
	col.add_child(UIKit.margin(UIKit.section("Map layers"), 4, 0, 0, 2))
	var order: Array[String] = ["terrain", "political", "population", "climate", "resources", "economy", "infrastructure", "trade", "culture", "religion", "society", "environment"]
	for lid: String in order:
		var sw: Color = UITheme.layer_swatch(lid)
		var b: Button = Button.new()
		b.text = str(UITheme.LAYER_NAMES.get(lid, lid.capitalize()))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.custom_minimum_size = Vector2(0, 28)
		b.tooltip_text = str(UITheme.LAYER_DESCRIPTIONS.get(lid, ""))
		b.add_theme_font_override("font", UITheme.body_font())
		b.add_theme_font_size_override("font_size", UITheme.fs(12))
		_layer_button_style(b, sw, false)
		b.pressed.connect(func() -> void: app.set_layer(lid))
		_layer_buttons[lid] = b
		col.add_child(b)
	col.add_child(UIKit.spacer(true))
	var hint: Label = UIKit.label("Scroll to zoom\nDrag to pan\nClick to inspect\nDouble-click to focus\nQ / E rotate · PgUp / PgDn tilt\nPress / to find\nZoom in for citizens", 10, UITheme.faint())
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(UIKit.margin(hint, 4, 4, 2, 4))
	var find_btn: Button = UIKit.small_button("Find…", "ghost", 11)
	find_btn.tooltip_text = "Find a realm, settlement, ruler, or culture on the map ( / )"
	find_btn.pressed.connect(func() -> void: app.open_modal("find"))
	col.add_child(find_btn)
	var rot_row: HBoxContainer = UIKit.hbox(4)
	var rot_l: Button = UIKit.small_button("⟲", "ghost", 12)
	rot_l.tooltip_text = "Rotate the camera left ( Q )"
	rot_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rot_l.pressed.connect(func() -> void: app.world_map.rotate_view(deg_to_rad(-22.0)))
	rot_row.add_child(rot_l)
	var rot_r: Button = UIKit.small_button("⟳", "ghost", 12)
	rot_r.tooltip_text = "Rotate the camera right ( E )"
	rot_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rot_r.pressed.connect(func() -> void: app.world_map.rotate_view(deg_to_rad(22.0)))
	rot_row.add_child(rot_r)
	col.add_child(rot_row)
	var fit_btn: Button = UIKit.small_button("Fit Map", "ghost", 11)
	fit_btn.pressed.connect(func() -> void: app.fit_map())
	col.add_child(fit_btn)


func update_layer_buttons() -> void:
	if app == null:
		return
	for lid: String in _layer_buttons:
		_layer_button_style(_layer_buttons[lid], UITheme.layer_swatch(lid), lid == app.layer)


# ------------------------------ TICKER ------------------------------------

func _build_ticker() -> void:
	_ticker = PanelContainer.new()
	_ticker.anchor_left = 0.0
	_ticker.anchor_top = 1.0
	_ticker.anchor_right = 1.0
	_ticker.anchor_bottom = 1.0
	_ticker.offset_left = 160.0
	_ticker.offset_right = -412.0
	_ticker.offset_top = -40.0
	_ticker.offset_bottom = -8.0
	_style_panel_box(_ticker, UITheme.panel(), UITheme.border_soft(), 8)
	add_child(_ticker)
	var row: HBoxContainer = UIKit.hbox(8)
	_ticker.add_child(UIKit.margin(row, 10, 3, 6, 3))
	var tag: Label = UIKit.label("CHRONICLE", 10, UITheme.accent())
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	_ticker_btn = Button.new()
	_ticker_btn.flat = true
	_ticker_btn.focus_mode = Control.FOCUS_NONE
	_ticker_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ticker_btn.clip_text = true
	_ticker_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ticker_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ticker_btn.add_theme_font_override("font", UITheme.body_font())
	_ticker_btn.add_theme_font_size_override("font_size", UITheme.fs(12))
	_ticker_btn.add_theme_color_override("font_color", UITheme.text())
	_ticker_btn.add_theme_color_override("font_hover_color", UITheme.accent())
	_ticker_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_ticker_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	_ticker_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	_ticker_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_ticker_btn.pressed.connect(func() -> void: app.open_chronicle(_ticker_event_id))
	row.add_child(_ticker_btn)
	var open_btn: Button = UIKit.small_button("Timeline", "ghost", 11)
	open_btn.custom_minimum_size = Vector2(62, 26)
	open_btn.pressed.connect(func() -> void: app.open_modal("chronicle"))
	row.add_child(open_btn)


func _update_ticker() -> void:
	if app == null or app.world == null:
		return
	var w: WorldState = app.world
	_ticker_event_id = 0
	var text: String = "No events yet. Let the months pass."
	if not w.events.is_empty():
		var e: Dictionary = w.events[w.events.size() - 1]
		_ticker_event_id = int(e.get("id", 0))
		text = "Year %d — %s" % [int(e.get("year", w.year)), str(e.get("title", ""))]
	if _last_ticker_text != text:
		_last_ticker_text = text
		_ticker_btn.text = text


# ------------------------------ REFRESH -----------------------------------

func refresh_speed() -> void:
	_update_topbar()


const INSPECTOR_MIN_INTERVAL_MS: int = 350
var _last_inspector_ms: int = -100000
var _step_progress_text: String = ""
var _last_world_text: String = ""
var _last_date_text: String = ""
var _last_pause_text: String = ""
var _last_ticker_text: String = ""
var _pop_world: WorldState = null
var _pop_tick: int = -1
var _pop_value: float = 0.0


func refresh_all() -> void:
	if not _built:
		return
	_pop_world = null
	_last_world_text = ""
	_last_date_text = ""
	_last_pause_text = ""
	_last_ticker_text = ""
	for b: Button in [_pause_btn]:
		if b != null and is_instance_valid(b):
			b.set_meta("ui_style_key", "")
	update_layer_buttons()
	_update_topbar()
	_update_ticker()
	if inspector != null:
		inspector.refresh()
		note_inspector_refresh()


func note_inspector_refresh() -> void:
	_last_inspector_ms = Time.get_ticks_msec()


func refresh_step_progress(done: int, total: int) -> void:
	if total <= 0 or done <= 0:
		_step_progress_text = ""
	else:
		_step_progress_text = "Advancing history… %d / %d months" % [done, total]
	_update_topbar()


func refresh_live(force_inspector: bool = false, throttled_inspector: bool = true) -> void:
	if not _built:
		return
	if force_inspector:
		# Immediate refreshes follow actions such as God Mode population edits
		# that can change population without advancing the tick counter.
		_pop_world = null
	_update_topbar()
	_update_ticker()
	if inspector == null:
		return
	if force_inspector:
		_last_inspector_ms = Time.get_ticks_msec()
		inspector.refresh()
	elif throttled_inspector:
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_inspector_ms >= INSPECTOR_MIN_INTERVAL_MS:
			_last_inspector_ms = now_ms
			inspector.refresh()
