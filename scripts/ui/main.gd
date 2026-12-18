class_name WorldseedApp
extends Control
## Application shell: owns the world, simulation clock, save operations, and
## coordinates the map, HUD, inspector, and overlays.

const SHOWCASE_SEED: int = 20260715
const SPEED_INTERVALS: Dictionary = {1: 1.6, 2: 0.6, 3: 0.2}
const STEP_SLICE_BUDGET_USEC: int = 12000
const STEP_FIRST_SLICE_USEC: int = 7000

var world: WorldState = null
var showcase: WorldState = null
var layer: String = "political"
var selection: Dictionary = {"type": "world", "id": -1}
var follow_target: Dictionary = {}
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
# Chunked history stepping keeps the frame loop responsive during long jumps.
var _step_active: bool = false
var _step_months_left: int = 0
var _step_months_done: int = 0
var _step_months_total: int = 0
var _step_start_year: int = 0
var _step_report_years: bool = false
var _step_progress_ms: int = 0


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
	world_map.army_clicked.connect(_on_army_clicked)
	world_map.battle_clicked.connect(_on_battle_clicked)
	world_map.revolt_clicked.connect(_on_revolt_clicked)
	world_map.citizen_clicked.connect(_on_citizen_clicked)
	world_map.building_clicked.connect(_on_building_clicked)
	world_map.follow_cancelled.connect(_on_follow_cancelled)
	world_map.apply_settings(settings)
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
		world_map.apply_settings(settings)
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
		if old.has_meta("fade_tween"):
			var old_tw: Variant = old.get_meta("fade_tween")
			if old_tw is Tween and (old_tw as Tween).is_valid():
				(old_tw as Tween).kill()
		_toast_box.remove_child(old)
		old.queue_free()
	var tw: Tween = create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.45)
	var pid: int = p.get_instance_id()
	tw.tween_callback(func() -> void:
		var target: Node = instance_from_id(pid)
		if target != null and is_instance_valid(target):
			target.queue_free())
	p.set_meta("fade_tween", tw)


# ----------------------------- GAME FLOW ----------------------------------

func show_main_menu() -> void:
	_reset_step()
	state = "menu"
	modal = ""
	modal_arg = null
	_accum = 0.0
	follow_target = {}
	layer = "terrain"
	world_map.set_follow_target({})
	world_map.set_chrome(false)
	world_map.interactive = false
	world_map.set_world(showcase)
	world_map.set_selection({"type": "world", "id": -1})
	world_map.set_layer("terrain")
	if hud != null:
		hud.visible = false
	if overlays != null:
		overlays.reset_find()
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
	_reset_step()
	world = new_world
	state = "game"
	modal = ""
	modal_arg = null
	_accum = 0.0
	speed = 1
	last_speed = 1
	layer = "political"
	follow_target = {}
	selection = _selection_default()
	world_map.set_follow_target({})
	world_map.interactive = true
	world_map.set_chrome(true)
	world_map.set_layer(layer)
	world_map.set_world(world)
	world_map.set_selection(selection)
	overlays.reset_find()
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
	# Muster the opening armies so they are visible and commandable from turn one.
	ArmySim.materialize_world(generated)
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
	if state == "game" and _step_active:
		# Stop the batch at the current month instead of leaving a half-run
		# step alive behind the modal.
		_reset_step()
		_validate_selection()
		_refresh_ui(true, false)
	modal = modal_name
	modal_arg = arg
	if state == "game":
		_accum = 0.0
		if world_map != null:
			world_map.live_paused = true
	overlays.show_modal(modal_name, arg)


func open_chronicle(event_id: int = 0) -> void:
	open_modal("chronicle", event_id if event_id > 0 else null)


func close_modal() -> void:
	modal = ""
	modal_arg = null
	if world_map != null:
		world_map.live_paused = false
	if overlays != null:
		overlays.clear_modal()
	if state == "game" and world != null:
		_refresh_ui(true, false)
	elif state == "menu" and overlays != null:
		# Closing a dialog opened from the title screen (New World, Load,
		# Settings, Help) must put the main menu back instead of leaving the
		# player on a bare backdrop with no controls.
		overlays.show_menu()


# ----------------------------- SIMULATION ---------------------------------

func _process(delta: float) -> void:
	if state != "game" or world == null:
		return
	if _step_active:
		if modal == "":
			_run_step_slice(STEP_SLICE_BUDGET_USEC)
		return
	if modal != "":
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
	_refresh_ui(false, true)


func step_months(count: int) -> void:
	if state != "game" or world == null or modal != "" or _step_active:
		return
	if speed != 0:
		last_speed = speed
		speed = 0
		if hud != null:
			hud.refresh_speed()
	var prev_year: int = world.year
	var was_paused: bool = world_map != null and world_map.bake_paused
	if world_map != null:
		world_map.bake_paused = true
	for _i: int in range(maxi(0, count)):
		Simulation.advance_month(world)
	if world_map != null:
		world_map.bake_paused = was_paused
		world_map._bake_dirty = true
	# One autosave and one UI refresh per bulk step instead of one per month.
	if world.year != prev_year:
		SaveManager.autosave(world)
	_validate_selection()
	_refresh_ui(true, false)


func simulate_years(years: int) -> void:
	var count: int = clampi(years, 1, 200)
	var start_year: int = world.year if world != null else 0
	step_months(count * 12)
	if state == "game" and world != null:
		toast("History advanced %d years — now Year %d." % [world.year - start_year, world.year], "gold")
		if overlays != null:
			overlays.refresh_current()
	if hud != null:
		hud.refresh_speed()


func request_months(count: int) -> void:
	if state != "game" or world == null or modal != "":
		return
	count = maxi(1, count)
	if _step_active:
		_step_months_left += count
		_step_months_total += count
		return
	if count == 1:
		step_months(1)
		return
	_start_async_step(count, false)


func request_simulate_years(years: int) -> void:
	if state != "game" or world == null or modal != "":
		return
	var yrs: int = clampi(years, 1, 200)
	if _step_active:
		_step_months_left += yrs * 12
		_step_months_total += yrs * 12
		_step_report_years = true
		return
	_start_async_step(yrs * 12, true)


func is_stepping() -> bool:
	return _step_active


func _reset_step() -> void:
	# One owner for async-step cleanup: used on finish, cancel, new/load game
	# and return to the title screen. Also clears the map pause left by modals.
	_step_active = false
	_step_months_left = 0
	_step_months_done = 0
	_step_months_total = 0
	_step_report_years = false
	_step_progress_ms = 0
	if world_map != null:
		world_map.bake_paused = false
		world_map.live_paused = false
		world_map._bake_dirty = true
	if hud != null:
		hud.refresh_step_progress(0, 0)
		hud.refresh_speed()


func _start_async_step(count: int, report_years: bool) -> void:
	if speed != 0:
		last_speed = speed
		speed = 0
		if hud != null:
			hud.refresh_speed()
	_step_start_year = world.year
	_step_months_total = count
	_step_months_done = 0
	_step_months_left = count
	_step_report_years = report_years
	_step_progress_ms = 0
	_step_active = true
	if world_map != null:
		world_map.bake_paused = true
	_run_step_slice(STEP_FIRST_SLICE_USEC)


func _run_step_slice(budget_usec: int) -> void:
	if not _step_active or world == null:
		return
	var t0: int = Time.get_ticks_usec()
	while _step_months_left > 0:
		Simulation.advance_month(world)
		_step_months_left -= 1
		_step_months_done += 1
		if Time.get_ticks_usec() - t0 >= budget_usec:
			break
	_validate_selection()
	if _step_months_left <= 0:
		_finish_async_step()
		return
	var now_ms: int = Time.get_ticks_msec()
	if hud != null and now_ms - _step_progress_ms >= 120:
		_step_progress_ms = now_ms
		hud.refresh_step_progress(_step_months_done, _step_months_total)
		hud.refresh_live(false, false)


func _finish_async_step() -> void:
	var report_years: bool = _step_report_years
	var start_year: int = _step_start_year
	_reset_step()
	if world != null:
		SaveManager.autosave(world)
	_validate_selection()
	_refresh_ui(true, false)
	if report_years and state == "game" and world != null:
		toast("History advanced %d years — now Year %d." % [world.year - start_year, world.year], "gold")
		if overlays != null:
			overlays.refresh_current()


func set_speed(new_speed: int) -> void:
	var cancel_step: bool = _step_active
	if cancel_step:
		_reset_step()
		_validate_selection()
	speed = clampi(new_speed, 0, 3)
	if speed > 0:
		last_speed = speed
	_accum = 0.0
	if hud != null:
		hud.refresh_speed()
		if cancel_step and state == "game" and world != null and modal == "":
			hud.refresh_live(true, false)
		elif speed == 0 and state == "game" and world != null and modal == "":
			hud.refresh_live(true, false)


func toggle_pause() -> void:
	if speed == 0:
		set_speed(last_speed if last_speed > 0 else 1)
	else:
		set_speed(0)


func fit_map() -> void:
	if world_map != null:
		world_map.fit_view()
		world_map.queue_redraw()


func _refresh_ui(force_inspector: bool = true, throttled_inspector: bool = false) -> void:
	if world_map != null:
		world_map.set_selection(selection)
		world_map.refresh()
	if hud != null:
		hud.refresh_live(force_inspector, throttled_inspector)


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


func _on_army_clicked(aid: int) -> void:
	if state != "game" or modal != "":
		return
	if world == null or world.army(aid) == null:
		return
	set_selection({"type": "army", "id": aid})


func _on_battle_clicked(bid: int) -> void:
	if state != "game" or modal != "":
		return
	if world == null or world.battle(bid) == null:
		return
	set_selection({"type": "battle", "id": bid})


func _on_revolt_clicked(rvid: int) -> void:
	if state != "game" or modal != "":
		return
	if world == null or world.revolt(rvid) == null:
		return
	set_selection({"type": "revolt", "id": rvid})


func _on_citizen_clicked(sid: int, cid: int) -> void:
	if state != "game" or modal != "":
		return
	if world.settlement(sid) == null:
		return
	set_selection({"type": "citizen", "sid": sid, "id": cid})


func _on_building_clicked(sid: int, bid: String) -> void:
	if state != "game" or modal != "":
		return
	var s: SettlementState = world.settlement(sid)
	if s == null or not s.buildings.has(bid):
		return
	set_selection({"type": "building", "sid": sid, "id": bid})


func _normalize_selection(sel: Dictionary) -> Dictionary:
	if world != null and str(sel.get("type", "")) == "citizen":
		var s: SettlementState = SocietySim.citizen_settlement(world, int(sel.get("id", -1)))
		if s != null:
			sel["sid"] = s.id
	return sel


func set_selection(sel: Dictionary) -> void:
	selection = _normalize_selection(sel.duplicate(true))
	if not _selection_valid(selection):
		selection = {"type": "world", "id": -1}
	if world_map != null:
		world_map.set_selection(selection)
	if hud != null and hud.inspector != null:
		hud.inspector.refresh()
		hud.note_inspector_refresh()


func jump_to_selection(sel: Dictionary) -> void:
	# Select a search result and move the camera there, releasing any follow lock.
	if state != "game" or world == null:
		return
	if modal != "":
		close_modal()
	if not follow_target.is_empty():
		follow_target = {}
		if world_map != null:
			world_map.set_follow_target({})
	sel = _normalize_selection(sel.duplicate(true))
	set_selection(sel)
	if world_map == null:
		return
	var sid: int = -1
	var t: String = str(sel.get("type", ""))
	if t == "citizen":
		world_map.focus_on_citizen(int(sel.get("sid", -1)), int(sel.get("id", -1)))
		world_map.queue_redraw()
		return
	if t == "settlement":
		sid = int(sel.get("id", -1))
		if world.settlement(sid) == null:
			sid = -1
	elif t == "civ":
		var c: CivilizationState = world.civ(int(sel.get("id", -1)))
		if c != null:
			sid = c.capital_id
			if sid < 0 or world.settlement(sid) == null:
				# Fallback when a capital id is stale: focus the realm's first settlement.
				sid = -1
				for s: SettlementState in world.settlements:
					if s.civ_id == c.id:
						sid = s.id
						break
	if sid >= 0:
		world_map.focus_on_settlement(sid)
	world_map.queue_redraw()


func _validate_selection() -> void:
	if not selection.is_empty():
		_normalize_selection(selection)
	if not _selection_valid(selection):
		selection = {"type": "world", "id": -1}
	if not follow_target.is_empty():
		_normalize_selection(follow_target)
	if not follow_target.is_empty() and not _selection_valid(follow_target):
		follow_target = {}
		if world_map != null:
			world_map.set_follow_target({})
	if not follow_target.is_empty() and str(follow_target.get("type", "")) == "citizen":
		var fc: Dictionary = find_citizen(follow_target)
		if fc.is_empty() or not bool(fc.get("alive", true)):
			var dead_name: String = str(fc.get("name", "The followed citizen"))
			follow_target = {}
			if world_map != null:
				world_map.set_follow_target({})
			toast("%s has died. Follow stopped." % dead_name, "warn")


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
		"army":
			return world.army(id) != null and world.army(id).active
		"battle":
			var b: BattleState = world.battle(id)
			if b == null:
				return false
			if b.status == "active":
				return true
			return world.year * 12 + world.month - (b.end_year * 12 + b.end_month) <= 24
		"revolt":
			return world.revolt(id) != null
		"route":
			for rt: TradeRouteState in world.trade_routes:
				if rt.id == id:
					return rt.active
			return false
		"notable":
			return find_notable(sel) != null
		"citizen":
			return not find_citizen(sel).is_empty()
		"building":
			var bs: SettlementState = world.settlement(int(sel.get("sid", -1)))
			var bid: String = str(sel.get("id", ""))
			return bs != null and bs.buildings.has(bid) and int(bs.buildings.get(bid, 0)) > 0
		"religion":
			return not ReligionSim.religion_by_id(world, id).is_empty()
	return false


func find_citizen(sel: Dictionary) -> Dictionary:
	if world == null:
		return {}
	return SocietySim.find_citizen(world, int(sel.get("id", -1)))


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


func is_god() -> bool:
	return role() == "god"


func toggle_follow(sel: Dictionary) -> void:
	if state != "game" or world == null:
		return
	var t: String = str(sel.get("type", ""))
	if not t in ["settlement", "citizen", "civ", "notable", "army", "battle", "revolt"]:
		return
	sel = _normalize_selection(sel.duplicate(true))
	if t == "citizen":
		var fc: Dictionary = SocietySim.find_citizen(world, int(sel.get("id", -1)))
		if fc.is_empty() or not bool(fc.get("alive", true)):
			toast("This citizen is no longer living.")
			return
	var same: bool = str(follow_target.get("type", "")) == t and int(follow_target.get("id", -2)) == int(sel.get("id", -1)) and int(follow_target.get("sid", -2)) == int(sel.get("sid", -2))
	if same:
		follow_target = {}
		toast("Stopped following.")
	else:
		follow_target = sel.duplicate(true)
		if t == "citizen" and world_map != null:
			world_map.focus_on_citizen(int(sel.get("sid", -1)), int(sel.get("id", -1)))
		var who: String = str(sel.get("type", "target"))
		if t == "citizen":
			who = str(SocietySim.find_citizen(world, int(sel.get("id", -1))).get("name", "citizen"))
		toast("Following %s." % who)
	if world_map != null:
		world_map.set_follow_target(follow_target)
	if hud != null and hud.inspector != null:
		hud.inspector.refresh()


func _on_follow_cancelled() -> void:
	# The map releases camera follow when the player zooms. Keep the main state
	# and the inspector button in step so no stale "Stop following" is shown.
	if follow_target.is_empty():
		return
	follow_target = {}
	if hud != null and hud.inspector != null:
		hud.inspector.refresh()
	toast("Zoom released camera follow.")


func is_following(sel: Dictionary) -> bool:
	return str(follow_target.get("type", "")) == str(sel.get("type", "")) and int(follow_target.get("id", -2)) == int(sel.get("id", -1)) and int(follow_target.get("sid", -2)) == int(sel.get("sid", -2))


func god_result(res: Dictionary) -> void:
	if res.is_empty():
		return
	toast(str(res.get("message", "")), "good" if bool(res.get("ok", false)) else "warn")
	if bool(res.get("ok", false)) and world != null:
		_validate_selection()
		_refresh_ui()
	if overlays != null:
		overlays.refresh_current()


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
				if modal != "":
					# Escape closes the open dialog even while a search or seed field has focus.
					close_modal()
					get_viewport().set_input_as_handled()
				else:
					focus.release_focus()
			return
		if ke.keycode == KEY_ESCAPE:
			if modal != "":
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
			elif ke.keycode == KEY_Q:
				if world_map != null:
					world_map.rotate_view(deg_to_rad(-20.0))
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_E:
				if world_map != null:
					world_map.rotate_view(deg_to_rad(20.0))
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_PAGEUP:
				if world_map != null:
					world_map.tilt_view(deg_to_rad(5.0))
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_PAGEDOWN:
				if world_map != null:
					world_map.tilt_view(deg_to_rad(-5.0))
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_F:
				fit_map()
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_SLASH:
				open_modal("find")
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_T:
				open_modal("chronicle")
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_G and is_god():
				open_modal("god")
				get_viewport().set_input_as_handled()
