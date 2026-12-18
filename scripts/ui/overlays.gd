class_name OverlayLayer
extends Control
## Title screen and all modal windows: new world, saves, settings, help,
## world powers, the full chronicle, the atlas, and the game menu.

var app: Node = null
var _menu_root: Control = null
var _modal_root: Control = null

# New-world dialog state (kept across modal rebuilds).
var _nw_init: bool = false
var _nw_seed_text: String = "424242"
var _nw_size: String = "standard"
var _nw_mode: String = "steward"
var _nw_land: float = 0.44
var _nw_civs: int = 6
var _nw_vol: float = 1.0
var _nw_player: int = 0
var _nw_preview: WorldState = null
var _nw_preview_sig: String = ""
var _nw_mode_btns: Dictionary = {}
var _nw_size_btns: Dictionary = {}
var _nw_mode_desc: Label = null
var _nw_size_note: Label = null
var _nw_land_lbl: Label = null
var _nw_civ_lbl: Label = null
var _nw_vol_lbl: Label = null
var _nw_civ_slider: HSlider = null
var _nw_land_slider: HSlider = null
var _nw_vol_slider: HSlider = null
var _nw_preview_host: VBoxContainer = null
var _nw_seed_edit: LineEdit = null
var _nw_seed_token: int = 0

# Chronicle state.
var _chron_filter: String = "all"
var _chron_selected: int = 0

# God Mode tools keep their typed values across modal rebuilds.
var _god_draft: Dictionary = {}

# Find dialog state. The query lasts while a world is open; reset_find clears it between worlds.
var _find_query: String = ""
var _find_edit: LineEdit = null
var _find_list: VBoxContainer = null
var _find_status: Label = null
var _find_last_matches: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ensure_roots() -> void:
	if _menu_root == null:
		_menu_root = Control.new()
		_menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_menu_root.visible = false
		add_child(_menu_root)
	if _modal_root == null:
		_modal_root = Control.new()
		_modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_modal_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_modal_root.visible = false
		add_child(_modal_root)


func clear_modal() -> void:
	_find_edit = null
	_find_list = null
	_find_status = null
	_find_last_matches = {}
	if _modal_root != null:
		UIKit.clear(_modal_root)
		_modal_root.visible = false


func reset_find() -> void:
	# Clear the saved search when a world closes or a different world opens.
	_find_query = ""
	_find_edit = null
	_find_list = null
	_find_status = null
	_find_last_matches = {}


func hide_all() -> void:
	clear_modal()
	if _menu_root != null:
		UIKit.clear(_menu_root)
		_menu_root.visible = false


func refresh_current() -> void:
	if app == null:
		return
	if str(app.modal) != "":
		show_modal(str(app.modal), app.modal_arg)


func refresh_theme() -> void:
	if app == null:
		return
	if app.state == "menu" and str(app.modal) == "":
		show_menu()
	elif str(app.modal) != "":
		show_modal(str(app.modal), app.modal_arg)


func show_modal(modal_name: String, arg: Variant = null) -> void:
	_ensure_roots()
	if _menu_root != null:
		_menu_root.visible = false
	_modal_root.visible = true
	_goto_root = _modal_root
	match modal_name:
		"new_world":
			UIKit.clear(_modal_root)
			_build_new_world()
		"save":
			UIKit.clear(_modal_root)
			_build_save_load("save")
		"load":
			UIKit.clear(_modal_root)
			_build_save_load("load")
		"settings":
			UIKit.clear(_modal_root)
			_build_settings()
		"help":
			UIKit.clear(_modal_root)
			_build_help()
		"powers":
			UIKit.clear(_modal_root)
			_build_powers()
		"god":
			UIKit.clear(_modal_root)
			_build_god()
		"chronicle":
			if typeof(arg) == TYPE_INT:
				_chron_selected = int(arg)
			UIKit.clear(_modal_root)
			_build_chronicle()
		"overview":
			UIKit.clear(_modal_root)
			_build_overview()
		"pause":
			UIKit.clear(_modal_root)
			_build_pause()
		"find":
			UIKit.clear(_modal_root)
			_build_find()
		_:
			UIKit.clear(_modal_root)
			_build_help()


var _goto_root: Control = null


# ------------------------------ SHARED SHELL -------------------------------

func _modal_dim(root: Control) -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = UITheme.overlay_dim()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)


func _center_container(root: Control) -> CenterContainer:
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	return center


func _modal_shell(kicker: String, title: String, subtitle: String, width: float, height: float) -> Dictionary:
	_modal_dim(_goto_root)
	var center: CenterContainer = _center_container(_goto_root)
	var panel: PanelContainer = PanelContainer.new()
	var vw: float = size.x if size.x > 200.0 else 1280.0
	var vh: float = size.y if size.y > 200.0 else 800.0
	var w_eff: float = minf(width, vw - 40.0)
	panel.custom_minimum_size = Vector2(w_eff, 0.0)
	if height > 0.0:
		panel.custom_minimum_size.y = minf(height, vh - 36.0)
	panel.add_theme_stylebox_override("panel", UIKit.sb(UITheme.panel_solid(), UITheme.border(), 14, 1))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)
	var col: VBoxContainer = UIKit.vbox(10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(UIKit.margin(col, 24, 18, 24, 18))
	# Header.
	var head: HBoxContainer = UIKit.hbox(10)
	var hv: VBoxContainer = UIKit.vbox(2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if kicker != "":
		hv.add_child(UIKit.label(kicker.to_upper(), 10, UITheme.accent()))
	hv.add_child(UIKit.heading(title, 30))
	if subtitle != "":
		hv.add_child(UIKit.wrapped(subtitle, 12, UITheme.dim()))
	head.add_child(hv)
	var close_btn: Button = UIKit.small_button("Close", "ghost", 12)
	close_btn.custom_minimum_size = Vector2(64, 30)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_btn.pressed.connect(func() -> void: app.close_modal())
	head.add_child(close_btn)
	col.add_child(head)
	col.add_child(UIKit.hsep())
	return {"panel": panel, "v": col}


func _scroll_body(parent: Control) -> VBoxContainer:
	var sc: ScrollContainer = UIKit.make_scroll()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(sc)
	var body: VBoxContainer = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 9)
	var wrap: MarginContainer = UIKit.margin(body, 0, 2, 10, 4)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(wrap)
	return body


func _section_label(parent: Control, text: String) -> void:
	parent.add_child(UIKit.section(text))


func _kv(parent: Control, k: String, v: String, col: Variant = null) -> void:
	UIKit.stat_row(parent, k, v, col)


func _goto(type_name: String, id: int) -> void:
	app.close_modal()
	app.set_selection({"type": type_name, "id": id})


func _saved_time(ts: int) -> String:
	if ts <= 0:
		return "unknown time"
	var s: String = Time.get_datetime_string_from_unix_time(ts, true)
	return s.substr(0, 16)


func _role_label(mode: String) -> String:
	match mode:
		"steward": return "Steward"
		"manage": return "Manage"
		"god": return "God"
		_: return "Observer"


func _meta_line(meta: Dictionary) -> String:
	if meta.is_empty():
		return "No details recorded."
	return "Year %d · %s · %s people · %d realms · %s role" % [
		int(meta.get("year", 1)), str(meta.get("era_name", "Unknown age")),
		UIKit.fmt_int(float(meta.get("population", 0.0))), int(meta.get("civs_alive", 0)),
		_role_label(str(meta.get("mode", "observer")))]


# ------------------------------ MAIN MENU ----------------------------------

func show_menu() -> void:
	_ensure_roots()
	UIKit.clear(_modal_root)
	_modal_root.visible = false
	UIKit.clear(_menu_root)
	_menu_root.visible = true
	_goto_root = _menu_root
	_build_menu()


func _build_menu() -> void:
	var veil: ColorRect = ColorRect.new()
	veil.color = Color(0.02, 0.035, 0.055, 0.42 if not UITheme.high_contrast else 0.62)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_root.add_child(veil)
	# Left panel.
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 0.0
	panel.offset_top = 0.0
	var panel_w: float = 548.0
	panel.offset_right = panel_w
	panel.offset_bottom = 0.0
	var sbx: StyleBoxFlat = UIKit.sb(Color(UITheme.bg_deep().r, UITheme.bg_deep().g, UITheme.bg_deep().b, 0.95), UITheme.border_soft(), 0, 1)
	sbx.border_width_left = 0
	sbx.border_width_top = 0
	sbx.border_width_bottom = 0
	sbx.border_width_right = 1
	panel.add_theme_stylebox_override("panel", sbx)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_root.add_child(panel)
	var col: VBoxContainer = UIKit.vbox(0)
	panel.add_child(UIKit.margin(col, 44, 40, 40, 28))
	# Brand mark.
	var mark_row: HBoxContainer = UIKit.hbox(8)
	var mark: ColorRect = ColorRect.new()
	mark.color = UITheme.accent()
	mark.custom_minimum_size = Vector2(34, 3)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark_row.add_child(mark)
	mark_row.add_child(UIKit.label("A LIVING WORLD SIMULATION", 10, UITheme.accent()))
	col.add_child(mark_row)
	col.add_child(UIKit.spacer(false, Vector2(0, 10)))
	var title: Label = UIKit.label("WORLDSEED", 76, UITheme.text(), true)
	col.add_child(title)
	var tagline: Label = UIKit.label("A world that writes its own history.", 22, UITheme.dim(), true, true)
	col.add_child(tagline)
	col.add_child(UIKit.spacer(false, Vector2(0, 14)))
	var blurb: Label = UIKit.wrapped("Watch civilizations grow, trade, argue, and remember. Or step in: bring rain as a Steward, or govern a single realm as its ruler. Every people, price, field, and feud is simulated — nothing is staged.", 13, UITheme.dim())
	col.add_child(blurb)
	col.add_child(UIKit.spacer(true))
	# Continue / start buttons.
	var latest_key: String = SaveManager.latest_key()
	var btn_col: VBoxContainer = UIKit.vbox(9)
	btn_col.custom_minimum_size = Vector2(360, 0)
	btn_col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(btn_col)
	if latest_key != "":
		var info: Dictionary = SaveManager.slot_info(latest_key)
		var meta: Dictionary = info.get("meta", {})
		var cont: Button = UIKit.button("Continue — %s, Year %d" % [str(meta.get("world_name", "Saved world")), int(meta.get("year", 1))], "primary", 14, 46)
		cont.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cont.pressed.connect(func() -> void: app.continue_latest())
		cont.tooltip_text = _meta_line(meta)
		btn_col.add_child(cont)
	var nw_btn: Button = UIKit.button("New World", "secondary" if latest_key != "" else "primary", 14, 46)
	nw_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nw_btn.text = "New World  —  choose a seed and a role"
	nw_btn.pressed.connect(func() -> void: app.open_modal("new_world"))
	btn_col.add_child(nw_btn)
	var load_btn: Button = UIKit.button("Load World", "secondary", 14, 46)
	load_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	load_btn.text = "Load World  —  saved timelines"
	load_btn.pressed.connect(func() -> void: app.open_modal("load"))
	btn_col.add_child(load_btn)
	var help_btn: Button = UIKit.button("How to Play", "ghost", 14, 42)
	help_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	help_btn.pressed.connect(func() -> void: app.open_modal("help"))
	btn_col.add_child(help_btn)
	var set_btn: Button = UIKit.button("Settings", "ghost", 14, 42)
	set_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	set_btn.pressed.connect(func() -> void: app.open_modal("settings"))
	btn_col.add_child(set_btn)
	if not OS.has_feature("web"):
		var quit_btn: Button = UIKit.button("Quit", "ghost", 14, 42)
		quit_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		quit_btn.pressed.connect(func() -> void: app.quit_game())
		btn_col.add_child(quit_btn)
	if latest_key != "":
		var latest_info: Dictionary = SaveManager.slot_info(latest_key)
		var m: Label = UIKit.label("Autosaves every year · last saved %s" % _saved_time(int((latest_info.get("meta", {}) as Dictionary).get("saved_at", 0))), 10, UITheme.faint())
		btn_col.add_child(m)
	col.add_child(UIKit.spacer(true))
	col.add_child(UIKit.hsep())
	col.add_child(UIKit.spacer(false, Vector2(0, 6)))
	var foot_row: HBoxContainer = UIKit.hbox(8)
	var ver: Label = UIKit.label("Version 0.11.0  ·  Godot 4.8", 10, UITheme.faint())
	ver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_row.add_child(ver)
	foot_row.add_child(UIKit.label("Fonts: Cormorant Garamond & Manrope (OFL)", 10, UITheme.faint()))
	col.add_child(foot_row)
	# Backdrop caption, bottom right.
	if app != null and app.showcase != null:
		var cap: PanelContainer = UIKit.panel(Color(UITheme.panel_solid().r, UITheme.panel_solid().g, UITheme.panel_solid().b, 0.86), UITheme.border_soft(), 8, 1, 12, 8)
		cap.anchor_left = 1.0
		cap.anchor_right = 1.0
		cap.anchor_top = 1.0
		cap.anchor_bottom = 1.0
		cap.offset_left = -300.0
		cap.offset_right = -18.0
		cap.offset_top = -62.0
		cap.offset_bottom = -18.0
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cl: Label = UIKit.label("Backdrop: %s, a fresh world (seed %d)\nShown in the Terrain layer" % [app.showcase.world_name, app.showcase.seed_value], 10, UITheme.dim())
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cap.add_child(cl)
		_menu_root.add_child(cap)


# ------------------------------ NEW WORLD ----------------------------------

func _nw_parse_seed() -> int:
	var raw: String = _nw_seed_text.strip_edges()
	if raw.is_valid_int():
		return clampi(int(raw), 1, 2147483000)
	if raw == "":
		return 1
	return (absi(hash(raw)) % 2147483000) + 1


func _nw_size_preset() -> Dictionary:
	return WorldGen.SIZE_PRESETS.get(_nw_size, WorldGen.SIZE_PRESETS["standard"])


func _nw_opts(for_preview: bool = false) -> Dictionary:
	var preset: Dictionary = _nw_size_preset()
	var opts: Dictionary = {
		"size": _nw_size, "width": int(preset.get("width", 40)), "height": int(preset.get("height", 25)),
		"civ_count": _nw_civs, "land_fraction": _nw_land, "volatility": _nw_vol,
		"mode": "observer" if for_preview else _nw_mode,
		"player_civ_id": -1 if for_preview else (_nw_player if _nw_mode == "manage" else -1)
	}
	return opts


func _nw_ensure_preview(force: bool = false) -> void:
	var seed_v: int = _nw_parse_seed()
	var preset: Dictionary = _nw_size_preset()
	var sig: String = "%d|%s|%d|%d|%.2f" % [seed_v, _nw_size, _nw_civs, int(preset.get("width", 40)), _nw_land * 100.0]
	if not force and sig == _nw_preview_sig and _nw_preview != null:
		return
	_nw_preview = WorldGen.generate(seed_v, _nw_opts(true))
	_nw_preview_sig = sig


func _build_new_world() -> void:
	if not _nw_init:
		_nw_init = true
		_nw_seed_text = str(randi_range(100000, 999999))
		_nw_size = "standard"
		_nw_mode = "steward"
		_nw_land = 0.44
		_nw_civs = 6
		_nw_vol = 1.0
		_nw_player = 0
		_nw_preview_sig = ""
	_mode_reset_buttons()
	var shell: Dictionary = _modal_shell("New world", "Shape a World", "Same seed and options always create the same world. You can save at any time.", 940, 730)
	var v: VBoxContainer = shell["v"]
	var cols: HBoxContainer = UIKit.hbox(20)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	# Left: options in a scroll.
	var lscroll: ScrollContainer = UIKit.make_scroll()
	lscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(lscroll)
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	var lwrap: MarginContainer = UIKit.margin(left, 0, 2, 12, 4)
	lwrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lscroll.add_child(lwrap)
	# Seed.
	_section_label(left, "Seed")
	var seed_row: HBoxContainer = UIKit.hbox(8)
	_nw_seed_edit = LineEdit.new()
	_nw_seed_edit.text = _nw_seed_text
	_nw_seed_edit.placeholder_text = "A number, or any word to hash"
	_nw_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nw_seed_edit.custom_minimum_size = Vector2(0, 34)
	_nw_seed_edit.add_theme_font_override("font", UITheme.body_font())
	_nw_seed_edit.add_theme_font_size_override("font_size", UITheme.fs(13))
	_nw_seed_edit.add_theme_color_override("font_color", UITheme.text())
	_nw_seed_edit.add_theme_color_override("font_placeholder_color", UITheme.faint())
	_nw_seed_edit.add_theme_color_override("caret_color", UITheme.accent())
	_nw_seed_edit.add_theme_stylebox_override("normal", UIKit.sb(UITheme.inset(), UITheme.border(), 7, 1, 10, 7))
	_nw_seed_edit.add_theme_stylebox_override("focus", UIKit.sb(UITheme.inset(), UITheme.accent(), 7, 1, 10, 7))
	_nw_seed_edit.text_changed.connect(_nw_on_seed_changed)
	_nw_seed_edit.text_submitted.connect(func(_t: String) -> void: _nw_flush_seed_preview())
	_nw_seed_edit.focus_exited.connect(_nw_flush_seed_preview)
	seed_row.add_child(_nw_seed_edit)
	var rnd_btn: Button = UIKit.small_button("Random", "secondary", 12)
	rnd_btn.custom_minimum_size = Vector2(78, 34)
	rnd_btn.pressed.connect(func() -> void:
		_nw_seed_text = str(randi_range(100000, 1999999999))
		if _nw_seed_edit != null and is_instance_valid(_nw_seed_edit):
			_nw_seed_edit.text = _nw_seed_text
		_nw_flush_seed_preview())
	seed_row.add_child(rnd_btn)
	left.add_child(seed_row)
	# Size.
	_section_label(left, "World size")
	var size_row: HBoxContainer = UIKit.hbox(6)
	left.add_child(size_row)
	for sk: String in ["small", "standard", "large"]:
		var pre: Dictionary = WorldGen.SIZE_PRESETS[sk]
		var sb_btn: Button = UIKit.button("%s · %d×%d" % [str(pre.get("label", sk.capitalize())), int(pre.get("width", 0)), int(pre.get("height", 0))], "secondary", 12, 34)
		sb_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb_btn.set_meta("base_font_size", 12)
		var key_copy: String = sk
		sb_btn.pressed.connect(func() -> void: _nw_set_size(key_copy))
		_nw_size_btns[sk] = sb_btn
		size_row.add_child(sb_btn)
	_nw_size_note = UIKit.wrapped("", 11, UITheme.faint())
	left.add_child(_nw_size_note)
	# Land slider.
	_section_label(left, "Land and sea")
	var land_row: HBoxContainer = UIKit.hbox(8)
	var land_cap: Label = UIKit.label("Land share", 12, UITheme.dim())
	land_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nw_land_lbl = UIKit.label("", 12, UITheme.accent())
	land_row.add_child(land_cap)
	land_row.add_child(_nw_land_lbl)
	left.add_child(land_row)
	_nw_land_slider = HSlider.new()
	_nw_land_slider.min_value = 0.32
	_nw_land_slider.max_value = 0.58
	_nw_land_slider.step = 0.01
	_nw_land_slider.value = _nw_land
	_nw_land_slider.custom_minimum_size = Vector2(0, 22)
	_nw_land_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nw_land_slider.value_changed.connect(_nw_on_land_changed)
	_nw_land_slider.drag_ended.connect(func(_changed: bool) -> void:
		if not _nw_mode_btns.is_empty():
			_nw_ensure_preview()
			_nw_rebuild_preview())
	left.add_child(_nw_land_slider)
	# Civilizations slider.
	_section_label(left, "Civilizations at the dawn")
	var civ_row: HBoxContainer = UIKit.hbox(8)
	var civ_cap: Label = UIKit.label("Realms", 12, UITheme.dim())
	civ_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nw_civ_lbl = UIKit.label("", 12, UITheme.accent())
	civ_row.add_child(civ_cap)
	civ_row.add_child(_nw_civ_lbl)
	left.add_child(civ_row)
	_nw_civ_slider = HSlider.new()
	_nw_civ_slider.min_value = 2
	_nw_civ_slider.max_value = 9
	_nw_civ_slider.step = 1
	_nw_civ_slider.value = _nw_civs
	_nw_civ_slider.custom_minimum_size = Vector2(0, 22)
	_nw_civ_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nw_civ_slider.value_changed.connect(_nw_on_civs_changed)
	left.add_child(_nw_civ_slider)
	# Volatility slider.
	_section_label(left, "World volatility")
	var vol_row: HBoxContainer = UIKit.hbox(8)
	var vol_cap: Label = UIKit.label("Disasters, fevers, and crises", 12, UITheme.dim())
	vol_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nw_vol_lbl = UIKit.label("", 12, UITheme.accent())
	vol_row.add_child(vol_cap)
	vol_row.add_child(_nw_vol_lbl)
	left.add_child(vol_row)
	_nw_vol_slider = HSlider.new()
	_nw_vol_slider.min_value = 0.5
	_nw_vol_slider.max_value = 1.5
	_nw_vol_slider.step = 0.1
	_nw_vol_slider.value = _nw_vol
	_nw_vol_slider.custom_minimum_size = Vector2(0, 22)
	_nw_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nw_vol_slider.value_changed.connect(func(val: float) -> void:
		_nw_vol = val
		if _nw_vol_lbl != null and is_instance_valid(_nw_vol_lbl):
			_nw_vol_lbl.text = "%.1f×" % _nw_vol)
	left.add_child(_nw_vol_slider)
	# Role.
	_section_label(left, "Your role")
	var mode_row: HBoxContainer = UIKit.hbox(6)
	left.add_child(mode_row)
	for mk: String in ["observer", "steward", "manage", "god"]:
		var mb: Button = UIKit.button(mk.capitalize(), "secondary", 12, 34)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.set_meta("base_font_size", 12)
		var mode_copy: String = mk
		mb.pressed.connect(func() -> void: _nw_set_mode(mode_copy))
		_nw_mode_btns[mk] = mb
		mode_row.add_child(mb)
	_nw_mode_desc = UIKit.wrapped("", 11, UITheme.dim())
	left.add_child(_nw_mode_desc)
	# Right: preview.
	var right: VBoxContainer = UIKit.vbox(6)
	right.custom_minimum_size = Vector2(380, 0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	_section_label(right, "World preview")
	var preview_sc: ScrollContainer = UIKit.make_scroll()
	preview_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(preview_sc)
	_nw_preview_host = VBoxContainer.new()
	_nw_preview_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nw_preview_host.add_theme_constant_override("separation", 8)
	var pwrap: MarginContainer = UIKit.margin(_nw_preview_host, 0, 2, 8, 4)
	pwrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_sc.add_child(pwrap)
	# Footer.
	v.add_child(UIKit.hsep())
	var footer: HBoxContainer = UIKit.hbox(8)
	var hint: Label = UIKit.label("The preview is a real generated world, not a picture.", 11, UITheme.faint())
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(hint)
	var cancel: Button = UIKit.small_button("Cancel", "ghost", 12)
	cancel.custom_minimum_size = Vector2(72, 36)
	cancel.pressed.connect(func() -> void: app.close_modal())
	footer.add_child(cancel)
	var create: Button = UIKit.button("Create World", "primary", 14, 38)
	create.custom_minimum_size = Vector2(150, 38)
	create.pressed.connect(_nw_create_pressed)
	footer.add_child(create)
	v.add_child(footer)
	_nw_refresh_controls()
	_nw_ensure_preview()
	_nw_rebuild_preview()


func _mode_reset_buttons() -> void:
	_nw_mode_btns.clear()
	_nw_size_btns.clear()
	_nw_civ_slider = null
	_nw_land_slider = null
	_nw_vol_slider = null
	_nw_mode_desc = null
	_nw_size_note = null
	_nw_land_lbl = null
	_nw_civ_lbl = null
	_nw_vol_lbl = null
	_nw_preview_host = null
	_nw_seed_edit = null


func _nw_refresh_controls() -> void:
	var preset: Dictionary = _nw_size_preset()
	for sk: String in _nw_size_btns:
		UIKit.style_button(_nw_size_btns[sk], "active" if sk == _nw_size else "secondary", 12)
	for mk: String in _nw_mode_btns:
		UIKit.style_button(_nw_mode_btns[mk], "active" if mk == _nw_mode else "secondary", 12)
	if _nw_size_note != null and is_instance_valid(_nw_size_note):
		_nw_size_note.text = "%s map: %d × %d districts. Small worlds run faster; large worlds hold more realms and longer trade routes." % [str(preset.get("label", _nw_size.capitalize())), int(preset.get("width", 40)), int(preset.get("height", 25))]
	if _nw_land_lbl != null and is_instance_valid(_nw_land_lbl):
		_nw_land_lbl.text = "%d%% land" % int(round(_nw_land * 100.0))
	if _nw_civ_lbl != null and is_instance_valid(_nw_civ_lbl):
		_nw_civ_lbl.text = "%d realms" % _nw_civs
	if _nw_vol_lbl != null and is_instance_valid(_nw_vol_lbl):
		_nw_vol_lbl.text = "%.1f×" % _nw_vol
	if _nw_mode_desc != null and is_instance_valid(_nw_mode_desc):
		match _nw_mode:
			"observer":
				_nw_mode_desc.text = "Observer: you watch only. Civilizations rule themselves and history unfolds without your hand."
			"steward":
				_nw_mode_desc.text = "Steward: you cannot edit realms, but you may call gentle rains, bountiful harvests, sparks of insight, and aid caravans from a limited set of world powers."
			"god":
				_nw_mode_desc.text = "God Mode: full command of creation. Reshape terrain and climate, raise or destroy civilizations, found settlements, plant religions and cultures, rewrite laws and governments, command wars, and trigger great events — all without resetting the world."
			_:
				_nw_mode_desc.text = "Manage: you rule one realm. Build and upgrade, set taxes and research, pass laws, reform the government, and conduct diplomacy. Other realms remain autonomous."
	if _nw_civ_slider != null and is_instance_valid(_nw_civ_slider) and int(round(_nw_civ_slider.value)) != _nw_civs:
		_nw_civ_slider.set_value_no_signal(float(_nw_civs))
	if _nw_land_slider != null and is_instance_valid(_nw_land_slider) and absf(_nw_land_slider.value - _nw_land) > 0.001:
		_nw_land_slider.set_value_no_signal(_nw_land)
	if _nw_vol_slider != null and is_instance_valid(_nw_vol_slider) and absf(_nw_vol_slider.value - _nw_vol) > 0.001:
		_nw_vol_slider.set_value_no_signal(_nw_vol)


func _nw_flush_seed_preview() -> void:
	_nw_seed_token += 1
	if app == null or str(app.modal) != "new_world":
		return
	if _nw_seed_edit == null or not is_instance_valid(_nw_seed_edit):
		return
	_nw_ensure_preview()
	_nw_rebuild_preview()


func _nw_on_seed_changed(text: String) -> void:
	_nw_seed_text = text
	# Rebuilding a preview world generates terrain synchronously. Doing that on
	# every keystroke froze the web build while a seed was typed, so wait for a
	# short pause (or Enter / focus loss / Create World) before rebuilding.
	_nw_seed_token += 1
	var tok: int = _nw_seed_token
	if not is_inside_tree():
		return
	get_tree().create_timer(0.45).timeout.connect(func() -> void:
		if tok != _nw_seed_token:
			return
		_nw_flush_seed_preview())


func _nw_set_size(sk: String) -> void:
	_nw_size = sk
	var preset: Dictionary = WorldGen.SIZE_PRESETS.get(sk, WorldGen.SIZE_PRESETS["standard"])
	_nw_civs = clampi(int(preset.get("civ_count", 6)), 2, 9)
	_nw_ensure_preview()
	_nw_refresh_controls()
	_nw_rebuild_preview()


func _nw_on_land_changed(val: float) -> void:
	_nw_land = clampf(val, 0.32, 0.58)
	if _nw_land_lbl != null and is_instance_valid(_nw_land_lbl):
		_nw_land_lbl.text = "%d%% land" % int(round(_nw_land * 100.0))


func _nw_on_civs_changed(val: float) -> void:
	_nw_civs = clampi(int(round(val)), 2, 9)
	if _nw_civ_lbl != null and is_instance_valid(_nw_civ_lbl):
		_nw_civ_lbl.text = "%d realms" % _nw_civs
	_nw_ensure_preview()
	_nw_rebuild_preview()


func _nw_set_mode(mk: String) -> void:
	_nw_mode = mk
	_nw_ensure_preview()
	_nw_refresh_controls()
	_nw_rebuild_preview()


func _nw_rebuild_preview() -> void:
	if _nw_preview_host == null or not is_instance_valid(_nw_preview_host):
		return
	UIKit.clear(_nw_preview_host)
	var w: WorldState = _nw_preview
	if w == null:
		_nw_preview_host.add_child(UIKit.dim_label("The preview could not be generated."))
		return
	var alive: Array[CivilizationState] = w.alive_civs()
	# Summary card.
	var scard: VBoxContainer = UIKit.vbox(5)
	var card: PanelContainer = UIKit.card(12, 10)
	card.add_child(scard)
	_nw_preview_host.add_child(card)
	scard.add_child(UIKit.heading(w.world_name, 26))
	scard.add_child(UIKit.label("Seed %d · %d × %d districts" % [w.seed_value, w.width, w.height], 11, UITheme.dim()))
	UIKit.stat_row(scard, "Generated seed", str(_nw_parse_seed()), UITheme.accent())
	var land: int = 0
	var pop: float = 0.0
	for r: RegionState in w.regions:
		if r.land:
			land += 1
	for s: SettlementState in w.settlements:
		pop += s.population
	UIKit.stat_row(scard, "Land districts", "%d of %d (%d%%)" % [land, w.regions.size(), int(round(float(land) / float(maxi(1, w.regions.size())) * 100.0))])
	UIKit.stat_row(scard, "Realms founded", "%d of %d requested" % [alive.size(), _nw_civs])
	UIKit.stat_row(scard, "Starting people", UIKit.fmt_int(pop))
	# Biome chips.
	var biomes: Dictionary = {}
	for r2: RegionState in w.regions:
		if r2.land:
			biomes[r2.biome] = int(biomes.get(r2.biome, 0)) + 1
	var bnames: Array = []
	for bk: String in biomes:
		bnames.append([str(bk), int(biomes[bk])])
	bnames.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	var bflow: HFlowContainer = HFlowContainer.new()
	bflow.add_theme_constant_override("h_separation", 4)
	bflow.add_theme_constant_override("v_separation", 4)
	scard.add_child(bflow)
	for bi: int in range(mini(6, bnames.size())):
		var rdef: RegionState = RegionState.new()
		rdef.biome = str(bnames[bi][0])
		rdef.land = true
		rdef.lake = rdef.biome == "lake" or rdef.biome == "wetland_lake"
		bflow.add_child(UIKit.chip("%s %d" % [rdef.biome_display(), int(bnames[bi][1])], UITheme.inset(), UITheme.dim(), 9))
	# Realm list.
	if _nw_mode == "manage":
		_nw_preview_host.add_child(UIKit.section("Choose the realm you will govern"))
		# Keep the chosen realm valid for this preview.
		var valid_choice: bool = false
		for c: CivilizationState in alive:
			if c.id == _nw_player:
				valid_choice = true
				break
		if not valid_choice and not alive.is_empty():
			_nw_player = alive[0].id
		var notice: Label = UIKit.wrapped("You direct this realm's building, laws, taxes, research, and diplomacy. Its people still eat, work, trade, and complain on their own.", 11, UITheme.faint())
		_nw_preview_host.add_child(notice)
		for c2: CivilizationState in alive:
			_nw_civ_row(c2, true)
	else:
		_nw_preview_host.add_child(UIKit.section("Realms in this world"))
		for c3: CivilizationState in alive:
			_nw_civ_row(c3, false)


func _nw_civ_row(c: CivilizationState, selectable: bool) -> void:
	var p: PanelContainer = UIKit.card(10, 8)
	if selectable and c.id == _nw_player:
		p.add_theme_stylebox_override("panel", UIKit.sb(UITheme.accent_soft(), UITheme.accent(), 8, 1, 12, 10))
	_nw_preview_host.add_child(p)
	var h: HBoxContainer = UIKit.hbox(8)
	p.add_child(h)
	var dot: PanelContainer = PanelContainer.new()
	dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", UIKit.sb(UITheme.civ_color(c), Color(0, 0, 0, 0), 6, 0))
	h.add_child(dot)
	var v: VBoxContainer = UIKit.vbox(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nl: Label = UIKit.label(c.name, 14, UITheme.civ_color(c).lightened(0.3))
	v.add_child(nl)
	v.add_child(UIKit.label("%s · %s" % [c.culture_name, GameData.government_name(c.government)], 11, UITheme.dim()))
	var ruler_name: String = c.ruler.name if c.ruler != null else "no ruler"
	v.add_child(UIKit.label("%s · %s" % [ruler_name, c.ruler_title().to_lower() if c.ruler != null else ""], 10, UITheme.faint()))
	var spop: float = 0.0
	if _nw_preview != null:
		for s2: SettlementState in _nw_preview.settlements:
			if s2.civ_id == c.id:
				spop += s2.population
	v.add_child(UIKit.label("%s people · %s" % [UIKit.fmt_int(spop), "starts with one settlement"], 10, UITheme.faint()))
	h.add_child(v)
	if selectable:
		var chosen: bool = c.id == _nw_player
		var b: Button = UIKit.small_button("Chosen" if chosen else "Choose", "active" if chosen else "secondary", 11)
		b.custom_minimum_size = Vector2(68, 30)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not chosen:
			var cid: int = c.id
			b.pressed.connect(func() -> void:
				_nw_player = cid
				_nw_rebuild_preview())
		h.add_child(b)


func _nw_create_pressed() -> void:
	var seed_v: int = _nw_parse_seed()
	_nw_ensure_preview()
	var opts: Dictionary = _nw_opts(false)
	# Make sure the chosen realm exists in the generated world.
	if _nw_mode == "manage":
		var ok_choice: bool = false
		if _nw_preview != null:
			for c: CivilizationState in _nw_preview.civs:
				if c.id == _nw_player and c.alive:
					ok_choice = true
					break
		opts["player_civ_id"] = _nw_player if ok_choice else (0 if _nw_preview != null and not _nw_preview.civs.is_empty() else -1)
	app.start_new_world(seed_v, opts)


# ------------------------------ SAVE / LOAD --------------------------------

func _build_save_load(mode: String) -> void:
	var is_save: bool = mode == "save"
	var title: String = "Save World" if is_save else "Load World"
	var subtitle: String = "Choose a slot. Each overwrite keeps the previous save as a backup, and the game autosaves every year." if is_save else "Load a saved timeline, an autosave, or a recovered backup."
	var shell: Dictionary = _modal_shell("Saves" if is_save else "Load", title, subtitle, 760, 660)
	var v: VBoxContainer = shell["v"]
	var body: VBoxContainer = _scroll_body(v)
	# Autosave entry.
	var auto_info: Dictionary = SaveManager.slot_info(SaveManager.AUTO_KEY)
	var acard: PanelContainer = UIKit.card(12, 10)
	var ah: HBoxContainer = UIKit.hbox(10)
	acard.add_child(ah)
	var av: VBoxContainer = UIKit.vbox(2)
	av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	av.add_child(UIKit.label("Autosave", 14, UITheme.text()))
	_fill_slot_details(av, auto_info)
	ah.add_child(av)
	if bool(auto_info["valid"]):
		var al: Button = UIKit.small_button("Load Autosave", "secondary", 11)
		al.custom_minimum_size = Vector2(112, 30)
		al.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		al.pressed.connect(func() -> void: app.load_game_key(SaveManager.AUTO_KEY))
		ah.add_child(al)
	body.add_child(acard)
	# Numbered slots.
	for info: Dictionary in SaveManager.list_slots():
		var key: String = str(info.get("key", "1"))
		var card: PanelContainer = UIKit.card(12, 10)
		var h: HBoxContainer = UIKit.hbox(10)
		card.add_child(h)
		var col: VBoxContainer = UIKit.vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var m: Dictionary = info.get("meta", {})
		var head_txt: String = "Slot %s" % key
		if bool(info["valid"]) and not m.is_empty():
			head_txt += "  —  " + str(m.get("world_name", ""))
		col.add_child(UIKit.label(head_txt, 14, UITheme.text()))
		_fill_slot_details(col, info)
		h.add_child(col)
		var bcol: VBoxContainer = UIKit.vbox(5)
		bcol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(bcol)
		if is_save:
			var sb_btn: Button = UIKit.small_button("Save Here", "primary", 11)
			sb_btn.custom_minimum_size = Vector2(96, 30)
			sb_btn.tooltip_text = "Save the current world into Slot %s. The previous save in this slot is kept as a backup." % key
			var key_copy: String = key
			sb_btn.pressed.connect(func() -> void: app.save_game_key(key_copy))
			bcol.add_child(sb_btn)
		elif bool(info["valid"]):
			var lb: Button = UIKit.small_button("Restore Backup" if bool(info["corrupt"]) else "Load", "primary", 11)
			lb.custom_minimum_size = Vector2(96 if not bool(info["corrupt"]) else 118, 30)
			var key_copy2: String = key
			lb.pressed.connect(func() -> void: app.load_game_key(key_copy2))
			bcol.add_child(lb)
		if bool(info["exists"]):
			var db: Button = UIKit.small_button("Delete", "danger", 11)
			db.custom_minimum_size = Vector2(96, 28)
			db.tooltip_text = "Delete this slot and its backup."
			var key_copy3: String = key
			db.pressed.connect(func() -> void: app.delete_save_key(key_copy3))
			bcol.add_child(db)
		body.add_child(card)
	var foot: HBoxContainer = UIKit.hbox(8)
	var note: Label = UIKit.label("Saves are stored on this device. A damaged save falls back to its backup automatically.", 11, UITheme.faint())
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(note)
	var close_btn: Button = UIKit.small_button("Close", "secondary", 12)
	close_btn.custom_minimum_size = Vector2(80, 34)
	close_btn.pressed.connect(func() -> void: app.close_modal())
	foot.add_child(close_btn)
	v.add_child(UIKit.hsep())
	v.add_child(foot)


func _fill_slot_details(parent: Control, info: Dictionary) -> void:
	if bool(info.get("valid", false)):
		var m: Dictionary = info.get("meta", {})
		parent.add_child(UIKit.label(_meta_line(m), 11, UITheme.dim(), false, true))
		parent.add_child(UIKit.label("Saved %s" % _saved_time(int(m.get("saved_at", 0))), 10, UITheme.faint()))
		if bool(info.get("corrupt", false)):
			parent.add_child(UIKit.label("The main file is damaged. Loading will restore the previous backup.", 11, UITheme.warn(), false, true))
	elif bool(info.get("corrupt", false)):
		parent.add_child(UIKit.label("This save is damaged, and no valid backup exists. You can overwrite or delete it.", 11, UITheme.bad(), false, true))
	else:
		parent.add_child(UIKit.label("Empty slot.", 11, UITheme.faint()))


# ------------------------------ SETTINGS -----------------------------------

func _toggle_row(parent: Control, label_text: String, desc: String, key: String) -> void:
	var card: PanelContainer = UIKit.card(12, 9)
	var h: HBoxContainer = UIKit.hbox(10)
	card.add_child(h)
	var col: VBoxContainer = UIKit.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(UIKit.label(label_text, 13, UITheme.text()))
	var dl: Label = UIKit.wrapped(desc, 11, UITheme.faint())
	col.add_child(dl)
	h.add_child(col)
	var on: bool = bool(app.settings.get(key, false))
	var b: Button = UIKit.small_button("On" if on else "Off", "active" if on else "secondary", 12)
	b.custom_minimum_size = Vector2(64, 30)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void:
		var next: Dictionary = app.settings.duplicate(true)
		next[key] = not bool(next.get(key, false))
		app.save_settings(next))
	h.add_child(b)
	parent.add_child(card)


func _choice_row(parent: Control, label_text: String, desc: String, key: String, options: Array) -> void:
	var card: PanelContainer = UIKit.card(12, 9)
	var v: VBoxContainer = UIKit.vbox(5)
	card.add_child(v)
	v.add_child(UIKit.label(label_text, 13, UITheme.text()))
	v.add_child(UIKit.wrapped(desc, 11, UITheme.faint()))
	var row: HBoxContainer = UIKit.hbox(6)
	v.add_child(row)
	var cur: Variant = app.settings.get(key, null)
	for pair: Array in options:
		var val: Variant = pair[1]
		var active: bool = (cur == val) or (typeof(cur) == TYPE_FLOAT and typeof(val) == TYPE_FLOAT and absf(float(cur) - float(val)) < 0.001) or (typeof(cur) == TYPE_FLOAT and typeof(val) == TYPE_INT and absf(float(cur) - float(val)) < 0.001)
		var b: Button = UIKit.button(str(pair[0]), "active" if active else "secondary", 11, 32)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key_copy: String = key
		var val_copy: Variant = val
		b.pressed.connect(func() -> void:
			var next: Dictionary = app.settings.duplicate(true)
			next[key_copy] = val_copy
			app.save_settings(next))
		row.add_child(b)
	parent.add_child(card)


func _build_settings() -> void:
	var shell: Dictionary = _modal_shell("Display and simulation", "Settings", "Changes apply at once and are saved automatically on this device.", 760, 760)
	var v: VBoxContainer = shell["v"]
	var body: VBoxContainer = _scroll_body(v)
	_section_label(body, "Accessibility")
	_toggle_row(body, "High contrast", "Brighter text, stronger borders, clearer map outlines, and a darker backdrop.", "high_contrast")
	_toggle_row(body, "Colorblind-safe realm palette", "Use a palette that stays distinct for the most common forms of color blindness. Affects realm colors everywhere.", "colorblind")
	_toggle_row(body, "Reduced motion", "Stop map animation, drifting clouds, easing and toast fades for a calm, still view.", "reduced_motion")
	_section_label(body, "Text size")
	_choice_row(body, "Font scale", "Scales labels, buttons and inspector text across the interface.", "font_scale", [["Small · 90%", 0.9], ["Normal · 100%", 1.0], ["Large · 115%", 1.15]])
	_section_label(body, "Graphics")
	_choice_row(body, "Graphics quality", "Low: fastest, fewer trees, lower render scale, no shadows. Medium: balanced detail and shadows. High: full foliage, longest view distance, glow and fog. Custom: use the individual 3D options below.", "graphics_quality", [["Low", "low"], ["Medium", "medium"], ["High", "high"], ["Custom", "custom"]])
	_choice_row(body, "3D shadows", "Sunlight shadows under buildings, trees and people. Used with the Custom preset.", "shadows", [["On", true], ["Off", false]])
	_choice_row(body, "Foliage density", "How many instanced trees, bushes, grass tufts and flowers grow in the 3D world. Used with the Custom preset.", "foliage_density", [["Light", 0.42], ["Medium", 0.72], ["Full", 1.0]])
	_choice_row(body, "3D render scale", "Internal resolution of the 3D view, scaled up to the window. Lower is faster and softer. Used with the Custom preset.", "render_scale", [["Fast · 78%", 0.78], ["Balanced · 90%", 0.9], ["Full · 100%", 1.0]])
	_toggle_row(body, "Extra townsfolk", "Adds non-selectable residents so streets look busier. Real, selectable citizens are always shown.", "rich_people")
	_toggle_row(body, "Automatic performance scaling", "Temporarily lowers the 3D render scale and shadow distance when frame time rises, then restores quality when there is headroom.", "auto_performance")
	_toggle_row(body, "Animated citizens and traffic", "Show individual citizens walking, working and gathering in settlements, plus caravans and boats. Turn off on slow machines or for a calmer map.", "show_citizens")
	_toggle_row(body, "Clouds and drifting weather", "Draw slow cloud shadows and drifting sea mist across the world when motion is allowed.", "show_weather")
	_section_label(body, "Simulation population limit")
	_choice_row(body, "World population limit", "When total population rises above the limit, births slow sharply and growth eases toward it. Existing people are never removed. Applies to the living simulation immediately and is saved with display settings.", "population_limit", [["No limit", 0], ["5,000", 5000], ["20,000", 20000], ["60,000", 60000]])
	var note_card: PanelContainer = UIKit.card(12, 10)
	note_card.add_child(UIKit.wrapped("Graphics, animation and font settings change only how the world is drawn. Save files are unaffected by display settings. Population limits affect the current simulation and remain in settings for every world.", 11, UITheme.faint()))
	body.add_child(note_card)
	v.add_child(UIKit.hsep())
	var foot: HBoxContainer = UIKit.hbox(8)
	var reset: Button = UIKit.small_button("Restore Defaults", "ghost", 12)
	reset.custom_minimum_size = Vector2(130, 34)
	reset.pressed.connect(func() -> void: app.save_settings(SaveManager.DEFAULT_SETTINGS.duplicate(true)))
	foot.add_child(reset)
	foot.add_child(UIKit.spacer(true))
	var close_btn: Button = UIKit.small_button("Close", "secondary", 12)
	close_btn.custom_minimum_size = Vector2(80, 34)
	close_btn.pressed.connect(func() -> void: app.close_modal())
	foot.add_child(close_btn)
	v.add_child(foot)


# ------------------------------ HELP ---------------------------------------

func _help_block(body: VBoxContainer, heading: String, text: String) -> void:
	_section_label(body, heading)
	var card: PanelContainer = UIKit.card(14, 11)
	card.add_child(UIKit.wrapped(text, 12, UITheme.dim()))
	body.add_child(card)


func _build_help() -> void:
	var shell: Dictionary = _modal_shell("Guide", "How to Play", "Everything you need to read the world and act in it.", 800, 740)
	var v: VBoxContainer = shell["v"]
	var body: VBoxContainer = _scroll_body(v)
	_help_block(body, "The idea", "WORLDSEED simulates a living world from the ground up, inspired by the painted, breathing worlds of The Wandering Village. Every settlement grows food, makes goods, trades real stock, sets prices from supply and demand, collects taxes, and raises buildings. People are born, move, work, marry, sicken, recover, and die. Rulers age and are replaced. Cultures evolve across generations, religions are founded by prophets and split into denominations, and societies reshape themselves through elections, coups, reforms and revolutions. Your world is generated from a seed, and the same seed and options always produce the same world.")
	_help_block(body, "Observer Mode", "Choose Observer and press start. You do not need to act: the world runs on its own. Civilizations expand and collapse, economies cycle, faiths spread and divide, cultures drift, governments rise and fall, and wars begin and end. Real armies march, intercept each other, fight battles and besiege settlements; occupations change the map, and disaffected regions can break away in civil wars. Use Pause, 1x-3x speed, + Month, + Year and +10 Years to watch a single season, a decade, or many centuries. Click an army, battle or rebel standard to inspect it, or follow a selected army with the camera. The Chronicle records wars, battles, conquests and revolts with their causes and consequences; the Atlas ranks realms, charts long trends, and lists wars, battles, revolts and treaties.")
	_help_block(body, "God Mode", "Choose God when creating a world. Open God Tools in the top bar (or press G) to command creation directly without resetting the world. Select a realm, settlement, citizen, district or notable on the map first; the tool window shows your current target. From there you can create and destroy civilizations, found settlements, claim districts, move populations, edit gold and stores, reshape terrain, raise mountains and rivers, change climate, plant faiths and make state religions, reform faiths, transform cultures, change governments by decree, election, coup or revolution, replace or inspire rulers, grant technologies, enact or repeal laws, force treaties, start or end wars, and trigger golden ages, plagues, migrations, revivals and discoveries. The Armies and civil wars card can spawn, strengthen, disband and order armies, march a selected army to a district, trigger a real breakaway revolt from a chosen cause, bring another realm into a civil war, and end a revolt by independence, autonomy, reform or suppression without resetting the world. Every action is immediate and becomes a chronicle event with real consequences.")
	_help_block(body, "Steward and Manage", "Steward — you cannot edit realms, but you can use four world powers from the Powers window. Select a land district, settlement, realm, or war on the map first, then choose a power. Each power has a cooldown of several months.\n\nManage — you govern one realm. Open one of your settlements to build or upgrade buildings, improve roads, or send pioneers to found a new settlement. In your realm's panel you can set taxes, toggle laws when their requirements and cooldown allow, choose a research focus, and reform the government. In diplomacy you can send gifts, propose treaties, impose embargoes, or declare war. After all known sciences are mastered, the realm can begin Great Works, long national projects with lasting effects. Other realms remain fully autonomous.")
	_help_block(body, "Map controls and the living world", "Click a settlement to inspect it. Zoom in to see painted buildings, farms, walls, temples, docks, markets and individual citizens going about their day; click a citizen or a building to inspect it. Armies show as coloured standards and figures with a strength bar and morale bar; moving armies leave marching routes, battles clash over their district and besiegers draw a progress ring around the walls. Hover and click an army, an active battle, or the red rebel standard above a civil war capital to inspect it; click rebel-held land for the revolt panel. Occupied districts are hatched, and rebel realms have red borders. Use Follow in a citizen, settlement, realm, notable, army or battle panel to keep the camera on them as history moves.\n\nUse the left rail's Find button or press / to search for a realm, settlement, ruler or culture, then choose a result to select it and move the camera there.\n\nKeys: Space pauses or resumes; 0, 1, 2, 3 set speed; Q and E rotate the 3D camera; Page Up and Page Down tilt it; F fits the map; T opens the Chronicle; G opens God Tools in God Mode; / opens Find; Esc closes a window or returns to the world overview.\n\nThe left rail switches between twelve map layers: Terrain, Political, Population, Climate, Resources, Economy, Infrastructure, Trade, Culture, Religion, Society, and Environment. Hover any district for a layer-aware tooltip. Settings let you choose a graphics preset (Low, Medium, High, or Custom with separate shadows, foliage density, 3D render scale and automatic performance scaling), toggle animated citizens and clouds, reduce motion, and set a world population limit.")
	_help_block(body, "Reading an inspector", "Settlement panels show real numbers: population, satisfaction, food coverage, housing, workforce, trade, services, class contentment, stores, buildings, local culture and faith mix, citizens you can select, and local history. Bars are coloured green, amber, or red by how healthy the value is; charts use yearly snapshots.\n\nCitizen panels show a real individual: age, occupation, class, culture, faith, wealth, aspiration and progress, personality, fears, loyalties, beliefs, family, relationships and life history.\n\nRealm panels list the ruler, goals, government, society type, culture identity, faith and diversity, social classes, settlements, notables, active wars, laws, technology, Great Works, and diplomacy with the exact reasons behind each relation. Religion panels show founders, prophets, deities, doctrines, texts, rituals, festivals, holy sites, clergy, denominations and every realm that follows the faith.")
	_help_block(body, "Why events happen", "The chronicle records what happened, where, when, who was involved, why it happened (causes), what followed at once (immediate effects), and which later entries it led to. Events come from simulation conditions — harvests, prices, class moods, religious tension, succession, diplomacy and war — not random pop-ups. Use the type filters to trace politics, religion, culture, society, economy, wars and more.")
	_help_block(body, "Saving and performance", "The world autosaves once per year. You can save into six slots; each write keeps the previous save as a backup, and a damaged file falls back automatically. Display and simulation settings are saved separately. On slower machines choose Low or Medium graphics quality, disable animated citizens or clouds, or set a population limit in Settings.")
	v.add_child(UIKit.hsep())
	var foot: HBoxContainer = UIKit.hbox(8)
	var credit: Label = UIKit.label("Worldseed 0.11.0 · Godot 4.8 · Fonts: Cormorant Garamond and Manrope under the SIL Open Font License.", 10, UITheme.faint())
	credit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(credit)
	var close_btn: Button = UIKit.small_button("Close", "secondary", 12)
	close_btn.custom_minimum_size = Vector2(80, 34)
	close_btn.pressed.connect(func() -> void: app.close_modal())
	foot.add_child(close_btn)
	v.add_child(foot)


# ------------------------------ POWERS -------------------------------------

func _selection_summary() -> String:
	if app == null or app.world == null:
		return "Nothing selected."
	var world: WorldState = app.world
	var sel: Dictionary = app.selection
	match str(sel.get("type", "world")):
		"region":
			var r: RegionState = world.region(int(sel.get("id", -1)))
			if r != null:
				if not r.land:
					return ("Lake" if r.lake else "Open sea") + " — choose a land district"
				var s: SettlementState = world.settlement(r.settlement_id) if r.settlement_id >= 0 else null
				if s != null:
					return "%s (%s) — %s" % [s.name, s.biome_display(), _owner_text(r, world)]
				return "%s District %d,%d — %s" % [r.biome_display(), r.x + 1, r.y + 1, _owner_text(r, world)]
		"settlement":
			var s2: SettlementState = world.settlement(int(sel.get("id", -1)))
			if s2 != null:
				var c: CivilizationState = world.civ(s2.civ_id)
				return "%s — %s, %s people" % [s2.name, c.name if c != null else "no realm", UIKit.fmt_int(s2.population)]
		"civ":
			var c2: CivilizationState = world.civ(int(sel.get("id", -1)))
			if c2 != null and c2.alive:
				return "%s — %s" % [c2.name, GameData.government_name(c2.government)]
		"notable":
			var n: NotablePerson = app.find_notable(sel)
			var cn: CivilizationState = world.civ(int(sel.get("civ_id", -1)))
			if n != null:
				return "%s — %s of %s" % [n.name, n.role_display().to_lower(), cn.name if cn != null else "unknown realm"]
		"citizen":
			var cz: Dictionary = SocietySim.find_citizen(world, int(sel.get("id", -1)))
			if not cz.is_empty():
				return "%s — %s, age %d" % [str(cz.get("name", "Citizen")), str(cz.get("occupation", "resident")), int(cz.get("age", 0))]
		"building":
			var bs: SettlementState = world.settlement(int(sel.get("sid", -1)))
			if bs != null:
				return "%s — %s" % [GameData.building_name(str(sel.get("id", ""))), bs.name]
		"religion":
			var rel: Dictionary = ReligionSim.religion_by_id(world, int(sel.get("id", -1)))
			if not rel.is_empty():
				return "%s — %s" % [str(rel.get("name", "Faith")), str(rel.get("deity", "spiritual tradition"))]
		"war":
			for w: WarState in world.wars:
				if w.id == int(sel.get("id", -1)):
					return w.display_name(world)
		"army":
			var sa: ArmyState = world.army(int(sel.get("id", -1)))
			if sa != null:
				var sc: CivilizationState = world.civ(sa.civ_id)
				return "%s — %s, %d soldiers" % [sa.display_name(), sc.name if sc != null else "unknown realm", int(round(sa.strength))]
		"battle":
			var sb: BattleState = world.battle(int(sel.get("id", -1)))
			if sb != null:
				return "%s — %s" % [sb.title(world), "ongoing" if sb.is_active() else "ended"]
		"revolt":
			var sr: RevoltState = world.revolt(int(sel.get("id", -1)))
			if sr != null:
				var rc: CivilizationState = world.civ(sr.rebel_civ)
				return "%s — %s" % [rc.name if rc != null else "Revolt", sr.cause_text()]
		"route":
			for rt: TradeRouteState in world.trade_routes:
				if rt.id == int(sel.get("id", -1)):
					var a: SettlementState = world.settlement(rt.a_settlement)
					var b: SettlementState = world.settlement(rt.b_settlement)
					return "Trade route: %s – %s" % [a.name if a != null else "?", b.name if b != null else "?"]
	return "Whole world — choose a target on the map first"


func _owner_text(r: RegionState, world: WorldState) -> String:
	if r.owner >= 0:
		var c: CivilizationState = world.civ(r.owner)
		if c != null:
			return c.name
	return "unclaimed"


func _build_powers() -> void:
	var world: WorldState = app.world
	var is_steward: bool = app.is_steward()
	var shell: Dictionary = _modal_shell("World powers", "Powers of the Steward", "Gentle nudges, not commands. Each power has a cooldown measured in months, and the world still responds on its own.", 800, 750)
	var v: VBoxContainer = shell["v"]
	var sel_card: PanelContainer = UIKit.card(12, 10)
	var sel_v: VBoxContainer = UIKit.vbox(2)
	sel_v.add_child(UIKit.label("CURRENT SELECTION", 10, UITheme.faint()))
	sel_v.add_child(UIKit.wrapped(_selection_summary(), 12, UITheme.text()))
	sel_card.add_child(sel_v)
	v.add_child(sel_card)
	if not is_steward:
		var warn: PanelContainer = UIKit.card(12, 10)
		var wtxt: String = "This world is set to the %s role. World powers are available only to the Steward." % _role_label(app.role())
		if app.is_manage():
			wtxt = "This world is set to the Manage role. You govern your realm through its panels in the inspector. Start a new world as Steward to use world powers."
		warn.add_child(UIKit.wrapped(wtxt, 12, UITheme.warn()))
		v.add_child(warn)
	var body: VBoxContainer = _scroll_body(v)
	var order: Array[String] = ["rain", "harvest", "inspiration", "aid"]
	for pid: String in order:
		var pdef: Dictionary = Simulation.POWERS.get(pid, {})
		var target: String = str(pdef.get("target", "region"))
		var cd: int = Simulation.power_cooldown_months(world, pid)
		var target_status: Dictionary = Simulation.power_target_status(world, pid, app.selection)
		var target_ok: bool = bool(target_status.get("ok", false)) and is_steward
		var ready: bool = cd <= 0 and is_steward
		var card: PanelContainer = UIKit.card(14, 12)
		var col: VBoxContainer = UIKit.vbox(6)
		card.add_child(col)
		var top: HBoxContainer = UIKit.hbox(8)
		var name_l: Label = UIKit.label(str(pdef.get("name", pid.capitalize())), 20, UITheme.text(), true)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_l)
		if not is_steward:
			top.add_child(UIKit.chip("STEWARD ONLY", UITheme.inset(), UITheme.faint(), 10))
		elif cd > 0:
			top.add_child(UIKit.chip("READY IN %d MONTHS" % cd, Color(UITheme.warn().r, UITheme.warn().g, UITheme.warn().b, 0.16), UITheme.warn(), 10))
		elif target_ok:
			top.add_child(UIKit.chip("READY", Color(UITheme.good().r, UITheme.good().g, UITheme.good().b, 0.16), UITheme.good(), 10))
		else:
			top.add_child(UIKit.chip("SELECT A TARGET", UITheme.inset(), UITheme.dim(), 10))
		col.add_child(top)
		col.add_child(UIKit.wrapped(str(pdef.get("desc", "")), 12, UITheme.dim()))
		var info: Label = UIKit.label("Cooldown: %d months · Target: %s" % [int(pdef.get("cooldown_months", 24)), target], 10, UITheme.faint())
		col.add_child(info)
		var row: HBoxContainer = UIKit.hbox(8)
		var hint_text: String = ""
		if not is_steward:
			hint_text = ""
		elif cd > 0:
			hint_text = "Recovering: the world needs time before this power can be called again."
		elif target_ok:
			hint_text = "The current selection is a valid target."
		else:
			hint_text = str(target_status.get("hint", ""))
		var hint_l: Label = UIKit.wrapped(hint_text, 11, UITheme.good() if (target_ok and cd <= 0 and is_steward) else UITheme.faint())
		hint_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(hint_l)
		var use_btn: Button = UIKit.button("Use on Selection", "primary" if (ready and target_ok) else "secondary", 12, 34)
		use_btn.custom_minimum_size = Vector2(150, 34)
		use_btn.disabled = not (ready and target_ok)
		use_btn.tooltip_text = hint_text
		if not use_btn.disabled:
			var pid_copy: String = pid
			use_btn.pressed.connect(func() -> void: app.use_power(pid_copy))
		row.add_child(use_btn)
		col.add_child(row)
		body.add_child(card)
	v.add_child(UIKit.hsep())
	var foot: HBoxContainer = UIKit.hbox(8)
	var fn: Label = UIKit.label("Powers are recorded in the chronicle as events, with their effects shown the same way as natural ones.", 11, UITheme.faint())
	fn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(fn)
	var close_btn: Button = UIKit.small_button("Close", "secondary", 12)
	close_btn.custom_minimum_size = Vector2(80, 34)
	close_btn.pressed.connect(func() -> void: app.close_modal())
	foot.add_child(close_btn)
	v.add_child(foot)


# ------------------------------ GOD MODE -----------------------------------

func _build_god() -> void:
	var shell: Dictionary = _modal_shell("God Mode", "Tools of Creation", "Every action changes the living simulation at once and is recorded in the chronicle. Select a target on the map, or create and reshape directly.", 980, 790)
	var v: VBoxContainer = shell["v"]
	var body: VBoxContainer = _scroll_body(v)
	var panel: GodToolsPanel = GodToolsPanel.new()
	body.add_child(panel)
	panel.setup(app, self, _god_draft, body)
	v.add_child(UIKit.hsep())
	var foot: HBoxContainer = UIKit.hbox(8)
	var note: Label = UIKit.label("Time pauses while this window is open. Close it to let history run on, or use + Month / + Year / +10 Years in the top bar between acts of creation.", 11, UITheme.faint())
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(note)
	var close_btn: Button = UIKit.small_button("Close", "secondary", 12)
	close_btn.custom_minimum_size = Vector2(80, 34)
	close_btn.pressed.connect(func() -> void: app.close_modal())
	foot.add_child(close_btn)
	v.add_child(foot)


# ------------------------------ CHRONICLE ----------------------------------

func _chron_jump(eid: int) -> void:
	_chron_selected = eid
	show_modal("chronicle", eid)


func _build_chronicle() -> void:
	var world: WorldState = app.world
	var shell: Dictionary = _modal_shell("History", "Chronicle", "Every entry says what happened, where, and why. Select an entry to trace its causes and consequences.", 1020, 760)
	var v: VBoxContainer = shell["v"]
	var filters: Array = [["all", "All"], ["war", "Wars"], ["diplomacy", "Diplomacy"], ["politics", "Politics"], ["economy", "Economy"], ["tech", "Technology"], ["work", "Great Works"], ["settlement", "Settlement"], ["disaster", "Disaster"], ["environment", "Environment"], ["culture", "Culture"], ["religion", "Religion"], ["society", "Society"], ["migration", "Migration"], ["civ", "Founding"]]
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	v.add_child(flow)
	for fpair: Array in filters:
		var fid: String = str(fpair[0])
		var fb: Button = UIKit.small_button(str(fpair[1]), "active" if _chron_filter == fid else "secondary", 11)
		fb.pressed.connect(func() -> void:
			_chron_filter = fid
			_chron_selected = 0
			show_modal("chronicle", null))
		flow.add_child(fb)
	var cols: HBoxContainer = UIKit.hbox(14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	var events: Array[Dictionary] = Chronicle.filtered(world, _chron_filter, -1, 1, 260)
	if _chron_selected == 0 and not events.is_empty():
		_chron_selected = int(events[0].get("id", 0))
	if _chron_selected > 0 and Chronicle.event_by_id(world, _chron_selected).is_empty():
		_chron_selected = int(events[0].get("id", 0)) if not events.is_empty() else 0
	# Left: entry list.
	var lscroll: ScrollContainer = UIKit.make_scroll()
	lscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lscroll.custom_minimum_size = Vector2(460, 0)
	cols.add_child(lscroll)
	var list_col: VBoxContainer = VBoxContainer.new()
	list_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_col.add_theme_constant_override("separation", 3)
	var lwrap2: MarginContainer = UIKit.margin(list_col, 0, 2, 8, 4)
	lwrap2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lscroll.add_child(lwrap2)
	if events.is_empty():
		list_col.add_child(UIKit.wrapped("No entries of this kind yet. Let time pass, or choose another filter.", 12, UITheme.faint()))
	for e: Dictionary in events:
		var eid: int = int(e.get("id", 0))
		var eb: Button = UIKit.small_button("Year %d  ·  %s  —  %s" % [int(e.get("year", 0)), Chronicle.type_label(str(e.get("type", ""))), str(e.get("title", ""))], "active" if eid == _chron_selected else "secondary", 12)
		eb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		eb.clip_text = true
		eb.custom_minimum_size = Vector2(0, 30)
		eb.tooltip_text = str(e.get("title", ""))
		eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if eid != _chron_selected:
			var eid_copy: int = eid
			eb.pressed.connect(func() -> void: _chron_jump(eid_copy))
		list_col.add_child(eb)
	# Right: detail.
	var dscroll: ScrollContainer = UIKit.make_scroll()
	dscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dscroll.custom_minimum_size = Vector2(470, 0)
	cols.add_child(dscroll)
	var detail: VBoxContainer = VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 8)
	var dwrap: MarginContainer = UIKit.margin(detail, 4, 2, 10, 4)
	dwrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.add_child(dwrap)
	var selected: Dictionary = Chronicle.event_by_id(world, _chron_selected) if _chron_selected > 0 else {}
	_fill_event_detail(world, detail, selected)
	v.add_child(UIKit.hsep())
	var foot: HBoxContainer = UIKit.hbox(8)
	var count_l: Label = UIKit.label("%d entries shown (the chronicle keeps the full record and condenses the oldest first)." % events.size(), 10, UITheme.faint())
	count_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(count_l)
	var close_btn: Button = UIKit.small_button("Close", "secondary", 12)
	close_btn.custom_minimum_size = Vector2(80, 34)
	close_btn.pressed.connect(func() -> void: app.close_modal())
	foot.add_child(close_btn)
	v.add_child(foot)


func _detail_header(parent: Control, text: String) -> void:
	parent.add_child(UIKit.spacer(false, Vector2(0, 2)))
	parent.add_child(UIKit.section(text))


func _fill_event_detail(world: WorldState, detail: VBoxContainer, e: Dictionary) -> void:
	if e.is_empty():
		detail.add_child(UIKit.wrapped("Select an entry on the left to read its story, its causes, and what followed.", 13, UITheme.faint()))
		return
	var etype: String = str(e.get("type", "misc"))
	var tcol: Color = Chronicle.type_color(etype)
	var top: HBoxContainer = UIKit.hbox(6)
	top.add_child(UIKit.chip(Chronicle.type_label(etype).to_upper(), Color(tcol.r, tcol.g, tcol.b, 0.18), tcol, 10))
	top.add_child(UIKit.label("Year %d, %s" % [int(e.get("year", 0)), WorldState.MONTH_NAMES[clampi(int(e.get("month", 0)), 0, 11)]], 11, UITheme.dim()))
	detail.add_child(top)
	var title_l: Label = UIKit.label(str(e.get("title", "")), 26, UITheme.text(), true, true)
	detail.add_child(title_l)
	detail.add_child(UIKit.wrapped(str(e.get("text", "")), 13, UITheme.dim()))
	# Where.
	_detail_header(detail, "Where")
	var loc: String = str(e.get("location", ""))
	if loc != "":
		detail.add_child(UIKit.label(loc, 12, UITheme.text()))
	var where_row: HFlowContainer = HFlowContainer.new()
	where_row.add_theme_constant_override("h_separation", 5)
	where_row.add_theme_constant_override("v_separation", 5)
	detail.add_child(where_row)
	var sid: int = int(e.get("settlement_id", -1))
	if sid >= 0 and world.settlement(sid) != null:
		var sb: Button = UIKit.small_button("Settlement: " + world.settlement(sid).name, "secondary", 11)
		var sid_copy: int = sid
		sb.pressed.connect(func() -> void: _goto("settlement", sid_copy))
		where_row.add_child(sb)
	var rid: int = int(e.get("region_id", -1))
	if rid >= 0 and world.region(rid) != null:
		var rb: Button = UIKit.small_button("District: %d, %d" % [world.region(rid).x + 1, world.region(rid).y + 1], "secondary", 11)
		var rid_copy: int = rid
		rb.pressed.connect(func() -> void: _goto("region", rid_copy))
		where_row.add_child(rb)
	for cid_v: Variant in e.get("civ_ids", []):
		var cid: int = int(cid_v)
		var civ: CivilizationState = world.civ(cid)
		if civ == null:
			continue
		if civ.alive:
			var cb: Button = UIKit.small_button(civ.name, "secondary", 11)
			var cid_copy: int = cid
			cb.pressed.connect(func() -> void: _goto("civ", cid_copy))
			where_row.add_child(cb)
		else:
			where_row.add_child(UIKit.chip(civ.name + " (gone)", UITheme.inset(), UITheme.faint(), 11))
	# Why.
	_detail_header(detail, "Why it happened")
	var causes: Array = e.get("causes", [])
	var cause_ids: Array = e.get("cause_ids", [])
	if causes.is_empty() and cause_ids.is_empty():
		detail.add_child(UIKit.wrapped("No deeper cause was recorded for this entry.", 12, UITheme.faint()))
	for i: int in range(causes.size()):
		detail.add_child(UIKit.wrapped("%d. %s" % [i + 1, str(causes[i])], 12, UITheme.text()))
	if not cause_ids.is_empty():
		detail.add_child(UIKit.label("CAUSED BY EARLIER ENTRIES", 10, UITheme.faint()))
		for cid_e_v: Variant in cause_ids:
			var ceid: int = int(cid_e_v)
			var ce: Dictionary = Chronicle.event_by_id(world, ceid)
			if ce.is_empty():
				detail.add_child(UIKit.wrapped("Entry #%d is no longer in the condensed record." % ceid, 11, UITheme.faint()))
				continue
			var link: Button = UIKit.small_button("Year %d — %s" % [int(ce.get("year", 0)), str(ce.get("title", ""))], "ghost", 11)
			link.alignment = HORIZONTAL_ALIGNMENT_LEFT
			link.clip_text = true
			link.tooltip_text = "Jump to this earlier event"
			var ceid_copy: int = ceid
			link.pressed.connect(func() -> void: _chron_jump(ceid_copy))
			detail.add_child(link)
	# Immediate.
	_detail_header(detail, "What happened at once")
	var imm: String = str(e.get("immediate", ""))
	detail.add_child(UIKit.wrapped(imm if imm != "" else "No immediate effect was recorded.", 12, UITheme.dim()))
	# Followed by.
	_detail_header(detail, "What followed")
	var followed: Array = e.get("followed_by", [])
	if followed.is_empty():
		detail.add_child(UIKit.wrapped("No later entries are linked to this one yet.", 12, UITheme.faint()))
	for fe_v: Variant in followed:
		var feid: int = int(fe_v)
		var fe: Dictionary = Chronicle.event_by_id(world, feid)
		if fe.is_empty():
			continue
		var fl: Button = UIKit.small_button("Year %d — %s" % [int(fe.get("year", 0)), str(fe.get("title", ""))], "ghost", 11)
		fl.alignment = HORIZONTAL_ALIGNMENT_LEFT
		fl.clip_text = true
		fl.tooltip_text = "Jump to this later event"
		var feid_copy: int = feid
		fl.pressed.connect(func() -> void: _chron_jump(feid_copy))
		detail.add_child(fl)
	detail.add_child(UIKit.label("Entry #%d · importance %d of 3" % [int(e.get("id", 0)), int(e.get("importance", 1))], 10, UITheme.faint()))


# ------------------------------ ATLAS --------------------------------------

func _chart_cell(parent: Control, title_text: String, series: Array, suffix: String, y_format: String) -> void:
	var cell: VBoxContainer = UIKit.vbox(4)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(UIKit.label(title_text, 11, UITheme.dim()))
	var ch: LineChart = LineChart.new()
	cell.add_child(ch)
	ch.set_series(series, suffix, y_format)
	parent.add_child(cell)


func _hist_series(hist: Array, key: String, scale: float = 1.0) -> Array:
	var pts: Array = []
	for e: Variant in hist:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = e
		if not d.has(key):
			continue
		var y: float = float(d.get(key, 0.0)) * scale
		if is_nan(y) or is_inf(y):
			continue
		pts.append(Vector2(float(d.get("year", 0)), y))
	return pts


func _build_overview() -> void:
	var world: WorldState = app.world
	var shell: Dictionary = _modal_shell("Atlas", "World Atlas", "Realms, diplomacy, trade, and long trends — all read directly from the living simulation.", 960, 770)
	var v: VBoxContainer = shell["v"]
	var body: VBoxContainer = _scroll_body(v)
	var alive: Array[CivilizationState] = world.alive_civs()
	# Rankings.
	_section_label(body, "Great realms")
	var head: HBoxContainer = UIKit.hbox(8)
	var hcols: Array = [["Realm", 0], ["People", 58], ["Districts", 48], ["Towns", 40], ["Techs", 38], ["Works", 40], ["Stab.", 40], ["Treasury", 60], ["Army", 40]]
	for hc: Array in hcols:
		var hl: Label = UIKit.label(str(hc[0]), 10, UITheme.faint())
		if int(hc[1]) == 0:
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			hl.custom_minimum_size = Vector2(float(hc[1]), 0)
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.add_child(hl)
	body.add_child(head)
	var ranked: Array = []
	for c: CivilizationState in alive:
		var p: float = 0.0
		for s: SettlementState in world.settlements:
			if s.civ_id == c.id:
				p += s.population
		ranked.append([p, c])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for item: Array in ranked:
		var c2: CivilizationState = item[1]
		var row_panel: PanelContainer = UIKit.card(8, 6)
		var row: HBoxContainer = UIKit.hbox(8)
		row_panel.add_child(row)
		var dot: PanelContainer = PanelContainer.new()
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", UIKit.sb(UITheme.civ_color(c2), Color(0, 0, 0, 0), 5, 0))
		row.add_child(dot)
		var name_btn: Button = UIKit.small_button(c2.name + ("  · your realm" if app.is_manage() and app.player_civ() != null and app.player_civ().id == c2.id else ""), "ghost", 12)
		name_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_btn.clip_text = true
		name_btn.tooltip_text = "%s · %s · led by %s" % [GameData.government_name(c2.government), c2.culture_name, c2.ruler.name if c2.ruler != null else "no ruler"]
		var cid: int = c2.id
		name_btn.pressed.connect(func() -> void: _goto("civ", cid))
		row.add_child(name_btn)
		var tech_n: int = 0
		for tk: Variant in c2.techs:
			if bool(c2.techs[tk]):
				tech_n += 1
		var vals: Array = [
			UIKit.fmt_int(float(item[0])), str(world.region_count(c2.id)), str(c2.settlement_ids.size()), str(tech_n), str(ProgressSim.completed_count(c2)),
			"%d%%" % int(round(c2.stability * 100.0)), UIKit.fmt_int(c2.treasury), UIKit.fmt_int(c2.military)
		]
		var widths: Array = [58, 48, 40, 38, 40, 40, 60, 40]
		for i: int in range(vals.size()):
			var vl: Label = UIKit.label(str(vals[i]), 11, UITheme.text())
			vl.custom_minimum_size = Vector2(float(widths[i]), 0)
			vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(vl)
		body.add_child(row_panel)
	# Wars.
	_section_label(body, "Wars")
	var active_wars: Array[WarState] = []
	for w: WarState in world.wars:
		if w.active:
			active_wars.append(w)
	if active_wars.is_empty():
		body.add_child(UIKit.wrapped("No realms are at war right now. Truces, trade, and exhaustion keep the peace.", 12, UITheme.faint()))
	for w2: WarState in active_wars:
		var wc: PanelContainer = UIKit.card(10, 8)
		var wh: HBoxContainer = UIKit.hbox(8)
		wc.add_child(wh)
		var wv: VBoxContainer = UIKit.vbox(1)
		wv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wv.add_child(UIKit.label(w2.display_name(world), 13, UITheme.text()))
		wv.add_child(UIKit.label("Since Year %d · war score %s · %d battles · %s dead" % [w2.start_year, UIKit.signed_int(w2.warscore), w2.battles, UIKit.fmt_int(w2.casualties_att + w2.casualties_def)], 11, UITheme.dim()))
		wv.add_child(UIKit.wrapped(str(w2.cause[0]) if not w2.cause.is_empty() else "", 10, UITheme.faint()))
		wh.add_child(wv)
		var wb: Button = UIKit.small_button("View", "danger", 11)
		var wid: int = w2.id
		wb.pressed.connect(func() -> void: _goto("war", wid))
		wh.add_child(wb)
		body.add_child(wc)
	# Great Works.
	_section_label(body, "Great Works")
	var any_works_line: bool = false
	for cg: CivilizationState in alive:
		if not ProgressSim.is_mastered(cg) and ProgressSim.completed_count(cg) == 0:
			continue
		any_works_line = true
		var wline: String = "%s — %d of %d completed" % [cg.name, ProgressSim.completed_count(cg), ProgressSim.work_target_count(cg)]
		var ctradition: String = ProgressSim.reconcile_tradition(cg)
		if ctradition != "":
			wline += " · %s tradition" % ProgressSim.tradition_name(ctradition)
		if cg.active_great_work != "":
			var wdef: Dictionary = GameData.great_works.get(cg.active_great_work, {})
			var wpct: int = int(clampf(cg.great_work_progress / maxf(float(wdef.get("effort", 1.0)), 1.0), 0.0, 1.0) * 100.0)
			wline += " · building %s (%d%%)" % [str(wdef.get("name", cg.active_great_work)), wpct]
		body.add_child(UIKit.wrapped(wline, 12, UITheme.dim()))
	if not any_works_line:
		body.add_child(UIKit.wrapped("No realm has mastered all known sciences yet. Great Works open after full mastery.", 12, UITheme.faint()))
	# Diplomacy matrix.
	_section_label(body, "Diplomacy between realms")
	for i2: int in range(alive.size()):
		for j2: int in range(i2 + 1, alive.size()):
			var a: CivilizationState = alive[i2]
			var b: CivilizationState = alive[j2]
			var mutual: float = DiplomacySim.mutual_relation(a, b)
			var dc: PanelContainer = UIKit.card(8, 6)
			var dh: HBoxContainer = UIKit.hbox(6)
			dc.add_child(dh)
			var pair_l: Label = UIKit.label("%s – %s" % [a.name, b.name], 12, UITheme.text())
			pair_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pair_l.clip_text = true
			dh.add_child(pair_l)
			var rcol: Color = UITheme.good() if mutual >= 25.0 else (UITheme.warn() if mutual >= -10.0 else UITheme.bad())
			dh.add_child(UIKit.chip("%s%d" % ["+" if mutual >= 0.0 else "", int(round(mutual))], UITheme.inset(), rcol, 10))
			var st: String = ""
			if world.at_war(a.id, b.id):
				st = "At war"
			else:
				var bits: Array[String] = []
				for kind: String in DiplomacySim.TREATY_KINDS:
					if a.treaty_with(b.id, kind) and b.treaty_with(a.id, kind):
						bits.append(str(DiplomacySim.TREATY_NAMES.get(kind, kind)))
				if a.embargoes.has(b.id) or b.embargoes.has(a.id):
					bits.append("Embargo")
				st = ", ".join(bits) if not bits.is_empty() else "No agreements"
			var sl: Label = UIKit.label(st, 11, UITheme.bad() if world.at_war(a.id, b.id) else UITheme.dim())
			sl.custom_minimum_size = Vector2(190, 0)
			sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			dh.add_child(sl)
			body.add_child(dc)
	# Trade leaders.
	_section_label(body, "Busiest trade routes")
	var routes: Array = []
	for rt: TradeRouteState in world.trade_routes:
		if rt.active:
			routes.append(rt)
	routes.sort_custom(func(x: TradeRouteState, y: TradeRouteState) -> bool: return x.value > y.value)
	if routes.is_empty():
		body.add_child(UIKit.wrapped("No trade routes are active yet. Trade begins when nearby realms sign trade pacts.", 12, UITheme.faint()))
	var shown_routes: int = 0
	for rt2: TradeRouteState in routes:
		if shown_routes >= 8:
			break
		var sa: SettlementState = world.settlement(rt2.a_settlement)
		var sb: SettlementState = world.settlement(rt2.b_settlement)
		if sa == null or sb == null:
			continue
		shown_routes += 1
		var rc: PanelContainer = UIKit.card(8, 6)
		var rh: HBoxContainer = UIKit.hbox(8)
		rc.add_child(rh)
		var rv: VBoxContainer = UIKit.vbox(1)
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rv.add_child(UIKit.label("%s – %s%s" % [sa.name, sb.name, "  (between realms)" if rt2.a_civ != rt2.b_civ else ""], 12, UITheme.text()))
		var gparts: Array[String] = []
		for gk: String in rt2.goods:
			gparts.append("%s %.1f" % [GameData.resource_name(gk), float(rt2.goods[gk])])
		rv.add_child(UIKit.label("%s gold/mo · %s" % [UIKit.fmt_int(rt2.value), ", ".join(gparts)], 10, UITheme.faint()))
		rh.add_child(rv)
		var rb2: Button = UIKit.small_button("View", "secondary", 11)
		var rid2: int = rt2.id
		rb2.pressed.connect(func() -> void: _goto("route", rid2))
		rh.add_child(rb2)
		body.add_child(rc)
	# Charts.
	_section_label(body, "Long trends")
	var crow1: HBoxContainer = UIKit.hbox(12)
	body.add_child(crow1)
	_chart_cell(crow1, "People", [{"name": "People", "color": UITheme.accent(), "points": _hist_series(world.world_history, "population")}], "", "%.0f")
	_chart_cell(crow1, "Grain price", [{"name": "Grain", "color": UITheme.warn(), "points": _hist_series(world.world_history, "grain_price")}], " gold", "%.2f")
	var crow2: HBoxContainer = UIKit.hbox(12)
	body.add_child(crow2)
	_chart_cell(crow2, "Trade value", [{"name": "Trade", "color": UITheme.good(), "points": _hist_series(world.world_history, "trade")}], " gold", "%.0f")
	_chart_cell(crow2, "Food coverage", [{"name": "Coverage", "color": UITheme.info(), "points": _hist_series(world.world_history, "food_index", 100.0)}], "%", "%.0f")
	v.add_child(UIKit.hsep())
	var foot: HBoxContainer = UIKit.hbox(8)
	var fl: Button = UIKit.small_button("Open Full Chronicle", "secondary", 12)
	fl.pressed.connect(func() -> void: app.open_modal("chronicle"))
	foot.add_child(fl)
	foot.add_child(UIKit.spacer(true))
	var close_btn: Button = UIKit.small_button("Close", "secondary", 12)
	close_btn.custom_minimum_size = Vector2(80, 34)
	close_btn.pressed.connect(func() -> void: app.close_modal())
	foot.add_child(close_btn)
	v.add_child(foot)


# ------------------------------ GAME MENU ----------------------------------

func _build_pause() -> void:
	var world: WorldState = app.world
	var shell: Dictionary = _modal_shell("Paused", "Game Menu", "%s · %s %d, Year %d" % [world.world_name, WorldState.MONTH_NAMES[clampi(world.month, 0, 11)], 15, world.year], 460, 0)
	var v: VBoxContainer = shell["v"]
	var col: VBoxContainer = UIKit.vbox(7)
	v.add_child(col)
	var defs: Array = [
		["Resume", "primary", "resume"],
		["Save World", "secondary", "save"],
		["Load World", "secondary", "load"],
		["World Atlas", "secondary", "overview"],
		["Settings", "secondary", "settings"],
		["How to Play", "secondary", "help"],
		["Autosave and Return to Main Menu", "ghost", "menu"],
	]
	if not OS.has_feature("web"):
		defs.append(["Quit to Desktop", "danger", "quit"])
	for d: Array in defs:
		var b: Button = UIKit.button(str(d[0]), str(d[1]), 13, 40)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var action: String = str(d[2])
		b.pressed.connect(_pause_action.bind(action))
		col.add_child(b)
	var note: Label = UIKit.wrapped("The simulation is paused while this menu is open. Returning to the main menu autosaves your world.", 11, UITheme.faint())
	v.add_child(note)


func _pause_action(action: String) -> void:
	match action:
		"resume":
			app.close_modal()
		"menu":
			app.return_to_menu()
		"quit":
			app.quit_game()
		_:
			app.open_modal(action)

# ------------------------------ FIND ---------------------------------------

func _build_find() -> void:
	var world: WorldState = app.world if app != null else null
	var shell: Dictionary = _modal_shell("Directory", "Find realm or settlement", "Type part of a realm, settlement, ruler or culture name, then choose a result to select it and move the map there.", 640, 660)
	var v: VBoxContainer = shell["v"]
	if world == null:
		v.add_child(UIKit.wrapped("Start or load a world to search for realms and settlements.", 12, UITheme.faint()))
		var empty_foot: HBoxContainer = UIKit.hbox(8)
		empty_foot.alignment = BoxContainer.ALIGNMENT_END
		var empty_close: Button = UIKit.small_button("Close", "secondary", 12)
		empty_close.pressed.connect(func() -> void: app.close_modal())
		empty_foot.add_child(empty_close)
		v.add_child(empty_foot)
		return
	_find_last_matches = {}
	_find_edit = LineEdit.new()
	_find_edit.placeholder_text = "Search realms, settlements, rulers, cultures"
	_find_edit.text = _find_query
	_find_edit.clear_button_enabled = true
	_find_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_find_edit.custom_minimum_size = Vector2(0, 36)
	_find_edit.add_theme_font_override("font", UITheme.body_font())
	_find_edit.add_theme_font_size_override("font_size", UITheme.fs(14))
	_find_edit.add_theme_color_override("font_color", UITheme.text())
	_find_edit.add_theme_color_override("font_placeholder_color", UITheme.faint())
	_find_edit.add_theme_color_override("caret_color", UITheme.accent())
	_find_edit.add_theme_stylebox_override("normal", UIKit.sb(UITheme.inset(), UITheme.border(), 7, 1, 10, 7))
	_find_edit.add_theme_stylebox_override("focus", UIKit.sb(UITheme.inset(), UITheme.accent(), 7, 1, 10, 7))
	_find_edit.text_changed.connect(_on_find_changed)
	_find_edit.text_submitted.connect(_on_find_submitted)
	v.add_child(_find_edit)
	_find_status = UIKit.label("", 11, UITheme.faint())
	v.add_child(_find_status)
	_find_list = _scroll_body(v)
	v.add_child(UIKit.hsep())
	var foot: HBoxContainer = UIKit.hbox(8)
	var note: Label = UIKit.label("Choose Show to select a result and move the camera. Press / in the game to reopen this list.", 10, UITheme.faint())
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(note)
	var close_btn: Button = UIKit.small_button("Close", "secondary", 12)
	close_btn.custom_minimum_size = Vector2(80, 34)
	close_btn.pressed.connect(func() -> void: app.close_modal())
	foot.add_child(close_btn)
	v.add_child(foot)
	_find_rebuild_results()
	if _find_edit != null and is_instance_valid(_find_edit):
		_find_edit.call_deferred("grab_focus")
		_find_edit.call_deferred("select_all")


func _on_find_changed(text: String) -> void:
	_find_query = text
	_find_rebuild_results()


func _on_find_submitted(_text: String) -> void:
	var first: Array = _find_first_match()
	if not first.is_empty():
		_find_pick(str(first[0]), int(first[1]))


func _find_civ_matches(c: CivilizationState, q: String) -> bool:
	if q == "":
		return true
	if c.name.to_lower().contains(q) or c.culture_name.to_lower().contains(q):
		return true
	return c.ruler != null and c.ruler.name.to_lower().contains(q)


func _find_settlement_matches(s: SettlementState, q: String, realm_names: Dictionary) -> bool:
	if q == "":
		return true
	if s.name.to_lower().contains(q):
		return true
	return str(realm_names.get(s.civ_id, "")).to_lower().contains(q)


func _find_matches(world: WorldState) -> Dictionary:
	var q: String = _find_query.strip_edges().to_lower()
	var realms: Array[CivilizationState] = []
	for c: CivilizationState in world.alive_civs():
		if _find_civ_matches(c, q):
			realms.append(c)
	var realm_names: Dictionary = {}
	for c2: CivilizationState in world.civs:
		realm_names[c2.id] = c2.name
	var settlements: Array[SettlementState] = []
	for s: SettlementState in world.settlements:
		if s.population >= 1.0 and _find_settlement_matches(s, q, realm_names):
			settlements.append(s)
	return {"realms": realms, "settlements": settlements, "realm_names": realm_names}


func _find_first_match() -> Array:
	var found: Dictionary = _find_last_matches
	if found.is_empty():
		var world: WorldState = app.world if app != null else null
		if world == null:
			return []
		found = _find_matches(world)
	var realms: Array = found["realms"]
	if not realms.is_empty():
		return ["civ", (realms[0] as CivilizationState).id]
	var settlements: Array = found["settlements"]
	if not settlements.is_empty():
		return ["settlement", (settlements[0] as SettlementState).id]
	return []


func _find_rebuild_results() -> void:
	if _find_list == null or not is_instance_valid(_find_list):
		return
	UIKit.clear(_find_list)
	var world: WorldState = app.world if app != null else null
	if world == null:
		return
	var found: Dictionary = _find_matches(world)
	_find_last_matches = found
	var realms: Array = found["realms"]
	var settlements: Array = found["settlements"]
	var realm_names: Dictionary = found["realm_names"]
	var q: String = _find_query.strip_edges()
	var total: int = realms.size() + settlements.size()
	if q == "":
		_find_status.text = "%d realms · %d settlements" % [realms.size(), settlements.size()]
	else:
		_find_status.text = "%d %s for \"%s\"" % [total, "result" if total == 1 else "results", q]
	if total == 0:
		_find_list.add_child(UIKit.wrapped("No realm or settlement matches \"%s\". Check the spelling, or clear the field to list every realm and settlement." % q, 12, UITheme.faint()))
		return
	var max_rows: int = 50
	if not realms.is_empty():
		_section_label(_find_list, "Realms")
		var shown: int = mini(realms.size(), max_rows)
		for i: int in range(shown):
			var c: CivilizationState = realms[i]
			var pop: float = 0.0
			for sid: int in c.settlement_ids:
				var cs: SettlementState = world.settlement(sid)
				if cs != null and cs.civ_id == c.id:
					pop += cs.population
			_find_add_row(_find_list, "civ", c.id, c.name, "%s · led by %s · %s people" % [GameData.government_name(c.government), c.ruler.name if c.ruler != null else "no ruler", UIKit.fmt_int(pop)], UITheme.civ_color(c))
		if realms.size() > shown:
			_find_list.add_child(UIKit.wrapped("%d more realms match. Type more to narrow the list." % (realms.size() - shown), 11, UITheme.faint()))
	if not settlements.is_empty():
		_section_label(_find_list, "Settlements")
		var shown_s: int = mini(settlements.size(), max_rows)
		for j: int in range(shown_s):
			var s: SettlementState = settlements[j]
			var civ: CivilizationState = world.civ(s.civ_id)
			var rn: String = str(realm_names.get(s.civ_id, "unclaimed"))
			_find_add_row(_find_list, "settlement", s.id, s.name, "Settlement of %s · %s people" % [rn, UIKit.fmt_int(s.population)], UITheme.civ_color(civ) if civ != null else UITheme.dim())
		if settlements.size() > shown_s:
			_find_list.add_child(UIKit.wrapped("%d more settlements match. Type more to narrow the list." % (settlements.size() - shown_s), 11, UITheme.faint()))


func _find_add_row(parent: Control, type_name: String, id: int, title: String, detail: String, swatch: Color) -> void:
	var card: PanelContainer = UIKit.card(8, 6)
	var row: HBoxContainer = UIKit.hbox(8)
	card.add_child(row)
	var dot: PanelContainer = PanelContainer.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", UIKit.sb(swatch, Color(0, 0, 0, 0), 5, 0))
	row.add_child(dot)
	var tv: VBoxContainer = UIKit.vbox(1)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tl: Label = UIKit.label(title, 13, UITheme.text())
	tl.clip_text = true
	tl.tooltip_text = title
	tv.add_child(tl)
	var dl: Label = UIKit.label(detail, 10, UITheme.faint())
	dl.clip_text = true
	dl.tooltip_text = detail
	tv.add_child(dl)
	row.add_child(tv)
	var go: Button = UIKit.small_button("Show", "secondary", 11)
	go.custom_minimum_size = Vector2(58, 28)
	go.tooltip_text = "Select this %s and move the camera there" % ("realm" if type_name == "civ" else "settlement")
	var t_copy: String = type_name
	var i_copy: int = id
	go.pressed.connect(func() -> void: _find_pick(t_copy, i_copy))
	row.add_child(go)
	parent.add_child(card)


func _find_pick(type_name: String, id: int) -> void:
	if app == null or app.world == null:
		return
	if type_name == "civ":
		var c: CivilizationState = app.world.civ(id)
		if c != null and c.alive:
			app.jump_to_selection({"type": "civ", "id": id})
		return
	if app.world.settlement(id) != null:
		app.jump_to_selection({"type": "settlement", "id": id})
