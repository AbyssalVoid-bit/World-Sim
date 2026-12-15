class_name WorldseedApp
extends Control
## Application shell: owns the world, simulation clock, save operations, and
## coordinates the map, HUD, inspector, and overlays.

const SHOWCASE_SEED: int = 20260715
const SPEED_INTERVALS: Dictionary = {1: 1.6, 2: 0.6, 3: 0.2}

var world: WorldState = null
var showcase: WorldState = null
var layer: String = "political"
var selection: Dictionary = {"type": "world", "id": -1}
var speed: int = 1
var last_speed: int = 1
var state: String = "menu" # "menu" or "game"
var modal: String = "" # "" or modal name
var modal_arg: Variant = null
var settings: Dictionary = {}
var world_map: WorldMap = null
var hud: HudLayer = null
var overlays: OverlayLayer = null
var _toast_box: VBoxContainer = null
var _accum: float = 0.0
var _ready_done: bool = false


func _ready() -> void:
	GameData.load_all(true)
	settings = SaveManager.load_settings()
	_apply_theme_from_settings()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Map.
	world_map = WorldMap.new()
	world_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_map.interactive = false
	add_child(world_map)
	world_map.region_clicked.connect(_on_region_clicked)
	world_map.settlement_clicked.connect(_on_settlement_clicked)
	# HUD (hidden in the main menu).
	hud = HudLayer.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(hud)
	hud.setup_ui(self)
	hud.visible = false
	# Overlays: main menu and modal dialogs.
	overlays = OverlayLayer.new()
	overlays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlays)
	overlays.app = self
	# Toast layer on top of everything.
	var toast_root: Control = Control.new()
	toast_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	toast_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_root)
	_toast_box = VBoxContainer.new()
	_toast_box.anchor_left = 0.5
	_toast_box.anchor_right = 0.5
	_toast_box.anchor_top = 0.0
	_toast_box.anchor_bottom = 0.0
	_toast_box.offset_left = -280.0
	_toast_box.offset_right = 280.0
	_toast_box.offset_top = 76.0
	_toast_box.offset_bottom = 320.0
	_toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toast_box.add_theme_constant_override("separation", 6)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_root.add_child(_toast_box)
	# Showcase backdrop for the title screen.
	var gen_start: int = Time.get_ticks_msec()
	showcase = WorldGen.generate(SHOWCASE_SEED, {"size": "standard", "mode": "observer"})
	world_map.set_world(showcase)
	layer = "terrain"
	world_map.set_layer("terrain")
	world_map.set_chrome(false)
	world_map.interactive = false
	overlays.show_menu()
	state = "menu"
	_ready_done = true
	# Keep the title screen light while the backdrop is static.
	set_process(true)


func _apply_theme_from_settings() -> void:
	UITheme.high_contrast = bool(settings.get("high_contrast", false))
	UITheme.colorblind = bool(settings.get("colorblind", false))
	UITheme.font_scale = clampf(float(settings.get("font_scale", 1.0)), 0.85, 1.3)


func save_settings(new_settings: Dictionary) -> void:
	settings = new_settings.duplicate(true)
	SaveManager.save_settings(settings)
	_apply_theme_from_settings()
	if world_map != null:
		world_map.queue_redraw()
	if hud != null:
		hud.rebuild_ui()
	if overlays != null:
		overlays.refresh_theme()


# ----------------------------- MESSAGES -----------------------------------

func toast(text: String, kind: String = "info") -> void:
	if _toast_box == null or text == "":
		return
	var col: Color = UITheme.border()
	var fg: Color = UITheme.text()
	match kind:
		"good":
			col = UITheme.good()
		"bad":
			col = UITheme.bad()
		"warn":
			col = UITheme.warn()
		"gold":
			col = UITheme.accent()
			fg = UITheme.accent()
	var p: PanelContainer = UIKit.panel(Color(UITheme.panel_solid().r, UITheme.panel_solid().g, UITheme.panel_solid().b, 0.97), col, 8, 1, 14, 9)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = UIKit.label(text, 12, fg)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	_toast_box.add_child(p)
	while _toast_box.get_child_count() > 4:
		var old: Node = _toast_box.get_child(0)
		_toast_box.remove_child(old)
		old.queue_free()
	var tw: Tween = create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func() -> void:
		if is_instance_valid(p):
			p.queue_free())


# ----------------------------- GAME FLOW ----------------------------------

func show_main_menu() -> void:
	state = "menu"
	modal = ""
	modal_arg = null
	_accum = 0.0
	layer = "terrain"
	world_map.set_chrome(false)
	world_map.interactive = false
	world_map.set_world(showcase)
	world_map.set_selection({"type": "world", "id": -1})
	world_map.set_layer("terrain")
	if hud != null:
		hud.visible = false
	if overlays != null:
		overlays.show_menu()


func return_to_menu() -> void:
	if world != null:
		SaveManager.autosave(world)
	show_main_menu()


func _selection_default() -> Dictionary:
	if world == null:
		return {"type": "world", "id": -1}
	if is_manage():
		var pc: CivilizationState = player_civ()
		if pc != null and pc.alive:
			return {"type": "civ", "id": pc.id}
	for c: CivilizationState in world.alive_civs():
		if c.capital_id >= 0 and world.settlement(c.capital_id) != null:
			return {"type": "settlement", "id": c.capital_id}
	return {"type": "world", "id": -1}


func _enter_game(new_world: WorldState) -> void:
	world = new_world
	state = "game"
	modal = ""
	modal_arg = null
	_accum = 0.0
	speed = 1
	last_speed = 1
	layer = "political"
	selection = _selection_default()
	world_map.interactive = true
	world_map.set_chrome(true)
	world_map.set_layer(layer)
	world_map.set_world(world)
	world_map.set_selection(selection)
	overlays.hide_all()
	hud.visible = true
	hud.refresh_all()
	toast("The chronicle of %s begins. Year %d." % [world.world_name, world.year], "gold")


func start_new_world(seed_value: int, override: Dictionary) -> void:
	var opts: Dictionary = override.duplicate(true)
	var t0: int = Time.get_ticks_msec()
	var generated: WorldState = WorldGen.generate(seed_value, opts)
	if generated == null or generated.regions.is_empty():
		toast("The world could not be generated. Try another seed.", "bad")
		return
	_enter_game(generated)
	SaveManager.autosave(world)
	var ms: int = Time.get_ticks_msec() - t0


func load_game_key(key: String) -> bool:
	var res: Dictionary = SaveManager.load_slot(key)
	if not bool(res.get("ok", false)):
		toast(str(res.get("message", "Save could not be loaded.")), "bad")
		return false
	var loaded_world: WorldState = res.get("world")
	if loaded_world == null:
		toast("Save could not be loaded.", "bad")
		return false
	_enter_game(loaded_world)
	if bool(res.get("recovered", false)):
		toast(str(res.get("message", "The backup save was restored.")), "warn")
	else:
		toast("Loaded %s — Year %d." % [world.world_name, world.year], "gold")
	overlays.hide_all()
	return true


func continue_latest() -> void:
	var key: String = SaveManager.latest_key()
	if key == "":
		toast("There is no saved world yet. Start a new one.", "warn")
		return
	load_game_key(key)


func save_game_key(key: String) -> Dictionary:
	if world == null:
		return {"ok": false, "message": "There is no world to save."}
	var res: Dictionary = SaveManager.save_game(world, key, "Manual save" if key != SaveManager.AUTO_KEY else "Autosave")
	toast(str(res.get("message", "Saved.")), "good" if bool(res.get("ok", false)) else "bad")
	if overlays != null:
		overlays.refresh_current()
	return res


func delete_save_key(key: String) -> void:
	SaveManager.delete_slot(key)
	toast("Save slot deleted.")
	if overlays != null:
		overlays.refresh_current()


func open_modal(modal_name: String, arg: Variant = null) -> void:
	modal = modal_name
	modal_arg = arg
	if state == "game":
		_accum = 0.0
	overlays.show_modal(modal_name, arg)


func open_chronicle(event_id: int = 0) -> void:
	open_modal("chronicle", event_id if event_id > 0 else null)


func close_modal() -> void:
	modal = ""
	modal_arg = null
	if overlays != null:
		overlays.clear_modal()
	if state == "game" and world != null:
		_refresh_ui()


# ----------------------------- SIMULATION ---------------------------------

func _process(delta: float) -> void:
	if state != "game" or world == null or modal != "":
		return
	if speed <= 0:
		return
	var interval: float = float(SPEED_INTERVALS.get(speed, 1.6))
	_accum += delta
	var guard: int = 0
	while _accum >= interval and guard < 4:
		_accum -= interval
		guard += 1
		_advance_one_month()
		if state != "game" or modal != "" or speed <= 0:
			break


func _advance_one_month() -> void:
	var prev_year: int = world.year
	Simulation.advance_month(world)
	if world.year != prev_year:
		SaveManager.autosave(world)
	_validate_selection()
	_refresh_ui()


func step_months(count: int) -> void:
	if state != "game" or world == null or modal != "":
		return
	if speed != 0:
		last_speed = speed
		speed = 0
	for _i: int in range(count):
		_advance_one_month()
	_refresh_ui()


func set_speed(new_speed: int) -> void:
	speed = clampi(new_speed, 0, 3)
	if speed > 0:
		last_speed = speed
	_accum = 0.0
	if hud != null:
		hud.refresh_speed()


func toggle_pause() -> void:
	if speed == 0:
		set_speed(last_speed if last_speed > 0 else 1)
	else:
		set_speed(0)


func fit_map() -> void:
	if world_map != null:
		world_map.fit_view()
		world_map.queue_redraw()


func _refresh_ui() -> void:
	if world_map != null:
		world_map.set_selection(selection)
		world_map.refresh()
	if hud != null:
		hud.refresh_live()


# ----------------------------- SELECTION ----------------------------------

func _on_region_clicked(rid: int) -> void:
	if state != "game" or modal != "":
		return
	var r: RegionState = world.region(rid)
	if r == null:
		return
	set_selection({"type": "region", "id": rid})


func _on_settlement_clicked(sid: int) -> void:
	if state != "game" or modal != "":
		return
	if world.settlement(sid) == null:
		return
	set_selection({"type": "settlement", "id": sid})


func set_selection(sel: Dictionary) -> void:
	selection = sel.duplicate(true)
	if not _selection_valid(selection):
		selection = {"type": "world", "id": -1}
	if world_map != null:
		world_map.set_selection(selection)
	if hud != null and hud.inspector != null:
		hud.inspector.refresh()


func _validate_selection() -> void:
	if not _selection_valid(selection):
		selection = {"type": "world", "id": -1}


func _selection_valid(sel: Dictionary) -> bool:
	if world == null:
		return false
	var t: String = str(sel.get("type", "world"))
	var id: int = int(sel.get("id", -1))
	match t:
		"world":
			return true
		"region":
			var r: RegionState = world.region(id)
			return r != null and r.land
		"settlement":
			return world.settlement(id) != null
		"civ":
			var c: CivilizationState = world.civ(id)
			return c != null and c.alive
		"war":
			for w: WarState in world.wars:
				if w.id == id:
					return true
			return false
		"route":
			for rt: TradeRouteState in world.trade_routes:
				if rt.id == id:
					return rt.active
			return false
		"notable":
			return find_notable(sel) != null
	return false


func find_notable(sel: Dictionary) -> NotablePerson:
	if world == null:
		return null
	var c: CivilizationState = world.civ(int(sel.get("civ_id", -1)))
	if c == null:
		return null
	var nid: int = int(sel.get("id", -1))
	if c.ruler != null and c.ruler.id == nid:
		return c.ruler
	for n: NotablePerson in c.notables:
		if n.id == nid:
			return n
	for s: SettlementState in world.settlements:
		if s.civ_id == c.id and s.governor != null and s.governor.id == nid:
			return s.governor
	return null


# ----------------------------- HELPERS ------------------------------------

func player_civ() -> CivilizationState:
	if world == null:
		return null
	var cid: int = int(world.settings.get("player_civ_id", -1))
	var c: CivilizationState = world.civ(cid)
	if c == null or not c.alive:
		return null
	return c


func role() -> String:
	if world == null:
		return "observer"
	return str(world.settings.get("mode", "observer"))


func is_observer() -> bool:
	return role() == "observer"


func is_steward() -> bool:
	return role() == "steward"


func is_manage() -> bool:
	return role() == "manage"


func set_layer(new_layer: String) -> void:
	if world == null or modal != "":
		return
	layer = new_layer
	world_map.set_layer(layer)
	if hud != null:
		hud.update_layer_buttons()
		hud.inspector.refresh()


func use_power(power_id: String) -> void:
	if state != "game" or world == null:
		return
	var sel: Dictionary = selection.duplicate(true)
	if str(sel.get("type", "")) == "route":
		for rt: TradeRouteState in world.trade_routes:
			if rt.id == int(sel.get("id", -1)):
				sel = {"type": "settlement", "id": rt.a_settlement}
				break
	if str(sel.get("type", "")) == "war":
		for w: WarState in world.wars:
			if w.id == int(sel.get("id", -1)):
				sel["civ_id"] = w.attacker
				break
	var res: Dictionary = Simulation.apply_power(world, power_id, sel)
	toast(str(res.get("message", "")), "good" if bool(res.get("ok", false)) else "warn")
	if bool(res.get("ok", false)):
		_validate_selection()
		_refresh_ui()
		if overlays != null:
			overlays.refresh_current()


# ----------------------------- INPUT --------------------------------------

func _input(event: InputEvent) -> void:
	if not _ready_done:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if not ke.pressed or ke.echo:
			return
		var focus: Control = get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			if ke.keycode == KEY_ESCAPE:
				focus.release_focus()
			return
		if ke.keycode == KEY_ESCAPE:
			if modal != "":
				if modal == "pause" or modal == "new_world" or modal == "load":
					close_modal()
				else:
					close_modal()
				get_viewport().set_input_as_handled()
			elif state == "game":
				if str(selection.get("type", "world")) != "world":
					set_selection({"type": "world", "id": -1})
				else:
					toggle_pause()
				get_viewport().set_input_as_handled()
		elif state == "game" and modal == "":
			if ke.keycode == KEY_SPACE:
				toggle_pause()
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_1:
				set_speed(1)
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_2:
				set_speed(2)
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_3:
				set_speed(3)
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_0:
				set_speed(0)
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_F:
				fit_map()
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_T:
				open_modal("chronicle")
				get_viewport().set_input_as_handled()
