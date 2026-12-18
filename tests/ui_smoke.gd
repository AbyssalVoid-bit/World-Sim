extends SceneTree
## UI smoke test: boots the real Main scene and exercises every screen and role.
## Uses an isolated test save directory so real player saves are never touched.

const TEST_DIR: String = "user://test_ui_saves"
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _clean_test_dir() -> void:
	var dir_g: String = ProjectSettings.globalize_path(TEST_DIR)
	DirAccess.make_dir_recursive_absolute(dir_g)
	for fn: String in DirAccess.get_files_at(dir_g):
		DirAccess.remove_absolute(dir_g.path_join(fn))


func _fail(msg: String) -> void:
	errors.append(msg)
	print("  FAIL: " + msg)


func _run() -> void:
	GameData.load_all(true)
	_clean_test_dir()
	SaveManager.configure_for_tests(TEST_DIR)
	var scene: PackedScene = load("res://scenes/main/Main.tscn")
	if scene == null:
		_fail("Main.tscn failed to load")
		quit(1)
		return
	var app: WorldseedApp = scene.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	print("boot state=", app.state, " modal=", app.modal, " overlay children=", app.overlays.get_child_count() if app.overlays != null else -1)
	if app.showcase == null:
		_fail("showcase not generated")
	# Main menu + modals from the menu.
	for m: String in ["new_world", "load", "settings", "help"]:
		app.open_modal(m)
		await process_frame
		await process_frame
		print("menu modal ", m, " -> ", app.modal)
	app.close_modal()
	await process_frame
	# Start a steward world.
	app.start_new_world(12345, {"size": "small", "mode": "steward", "player_civ_id": -1})
	await process_frame
	await process_frame
	print("steward world: ", app.world.world_name, " settlements=", app.world.settlements.size(), " layer=", app.layer, " state=", app.state)
	app.step_months(24)
	await process_frame
	print("after 24 months: year=", app.world.year, " settlements=", app.world.settlements.size(), " events=", app.world.events.size())
	await _check_find(app)
	# Every game modal.
	for m2: String in ["powers", "overview", "chronicle", "pause", "save", "load", "settings", "help", "find"]:
		app.open_modal(m2)
		await process_frame
		await process_frame
		app.close_modal()
		await process_frame
	# Selection variants + inspector rebuilds.
	var world: WorldState = app.world
	var land_rid: int = -1
	for r: RegionState in world.regions:
		if r.land and r.settlement_id >= 0:
			land_rid = r.id
			break
	var types: Array = [
		{"type": "world", "id": -1},
		{"type": "region", "id": land_rid},
		{"type": "settlement", "id": world.settlements[0].id},
		{"type": "civ", "id": world.civs[0].id},
	]
	if not world.civs[0].notables.is_empty():
		types.append({"type": "notable", "civ_id": 0, "id": world.civs[0].notables[0].id})
	for t: Dictionary in types:
		app.set_selection(t)
		await process_frame
		await process_frame
	for m3: String in ["overview", "chronicle"]:
		app.open_modal(m3)
		await process_frame
		await process_frame
		app.close_modal()
	await process_frame
	# Save / load round trip through the app.
	app.save_game_key("1")
	await process_frame
	app.save_game_key("1")
	await process_frame
	var saved_year: int = world.year
	app.step_months(6)
	await process_frame
	app.load_game_key("1")
	await process_frame
	await process_frame
	print("after load: year=", app.world.year, " (saved ", saved_year, ") state=", app.state)
	if app.world.year != saved_year:
		_fail("load did not restore saved year")
	app.delete_save_key("1")
	await process_frame
	# Back to menu.
	app.return_to_menu()
	await process_frame
	await process_frame
	print("after return_to_menu: state=", app.state, " modal=", app.modal)
	# Manage mode world.
	app.open_modal("new_world")
	await process_frame
	await process_frame
	app.start_new_world(777, {"size": "small", "mode": "manage", "player_civ_id": 0})
	await process_frame
	await process_frame
	print("manage world: ", app.world.world_name, " player=", app.role(), " pc=", app.player_civ().name if app.player_civ() != null else "none")
	app.step_months(12)
	await process_frame
	var pc: CivilizationState = app.player_civ()
	app.set_selection({"type": "civ", "id": pc.id})
	await process_frame
	await process_frame
	app.set_selection({"type": "settlement", "id": pc.capital_id})
	await process_frame
	await process_frame
	for m4: String in ["powers", "overview", "chronicle", "pause"]:
		app.open_modal(m4)
		await process_frame
		await process_frame
		app.close_modal()
		await process_frame
	# Manage action handlers through the real inspector panel.
	await _check_manage_actions(app, pc)
	app.toggle_pause()
	app.set_speed(3)
	app.toggle_pause()
	app.set_layer("trade")
	app.fit_map()
	await process_frame
	print("UI SMOKE DONE errors=", errors.size())
	_clean_test_dir()
	quit(0 if errors.is_empty() else 1)


func _check_find(app: WorldseedApp) -> void:
	var world: WorldState = app.world
	if world == null or app.overlays == null:
		_fail("find check has no world or overlays")
		return
	var target: SettlementState = world.settlements[0]
	var query: String = target.name.substr(0, maxi(3, target.name.length() / 2)).to_lower()
	app.open_modal("find")
	await process_frame
	await process_frame
	if app.overlays._find_edit == null or app.overlays._find_status == null or app.overlays._find_list == null:
		_fail("find dialog controls missing")
		return
	if str(app.modal) != "find":
		_fail("find dialog did not open")
	app.overlays._find_edit.text = query
	app.overlays._find_edit.text_changed.emit(query)
	await process_frame
	var status: String = app.overlays._find_status.text
	if not status.contains("result") and not status.contains("results"):
		_fail("find status did not report results for query %s: %s" % [query, status])
	app.overlays._on_find_changed("zzzz-no-such-place")
	await process_frame
	if not app.overlays._find_status.text.begins_with("0 results"):
		_fail("find no-match status wrong: " + app.overlays._find_status.text)
	app.overlays._on_find_changed("")
	await process_frame
	if not app.overlays._find_status.text.contains("realms") or not app.overlays._find_status.text.contains("settlements"):
		_fail("find empty-query status wrong: " + app.overlays._find_status.text)
	var all_status: String = app.overlays._find_status.text
	app.toggle_follow({"type": "settlement", "id": target.id})
	app.overlays._find_pick("settlement", target.id)
	await process_frame
	await process_frame
	if str(app.modal) != "":
		_fail("find pick did not close the dialog")
	if str(app.selection.get("type", "")) != "settlement" or int(app.selection.get("id", -1)) != target.id:
		_fail("find pick did not select settlement %s" % target.name)
	if not app.follow_target.is_empty():
		_fail("find jump did not release camera follow")
	if app.world_map._cam_target_zoom < app.world_map.fit_zoom * 2.2 - 0.01:
		_fail("find jump did not move the camera target to the settlement")
	var realm: CivilizationState = world.alive_civs()[0]
	app.open_modal("find")
	await process_frame
	app.overlays._on_find_changed(realm.name)
	await process_frame
	app.overlays._find_pick("civ", realm.id)
	await process_frame
	await process_frame
	if str(app.selection.get("type", "")) != "civ" or int(app.selection.get("id", -1)) != realm.id:
		_fail("find pick did not select realm %s" % realm.name)
	if app.world_map._cam_target_zoom < app.world_map.fit_zoom * 2.2 - 0.01:
		_fail("find realm jump did not move the camera target")
	print("find dialog checked: settlement=", target.name, " realm=", realm.name, " all=", all_status)


func _check_manage_actions(app: WorldseedApp, pc: CivilizationState) -> void:
	var world: WorldState = app.world
	var insp: InspectorPanel = app.hud.inspector
	var cap: SettlementState = world.settlement(pc.capital_id)
	if cap == null:
		_fail("manage capital missing")
		return
	# Stock the treasury and capital so every action can afford its cost.
	var actions_done: Array[String] = []
	pc.treasury = 800.0
	for rid: String in ["timber", "stone", "tools", "clay", "iron", "lumber", "building_materials", "pottery", "furniture", "clothing", "bread", "grain", "vegetables", "livestock"]:
		cap.inventory[rid] = float(cap.inventory.get(rid, 0.0)) + 400.0
	app.set_selection({"type": "settlement", "id": cap.id})
	await process_frame
	# Tax rate.
	var tax0: float = pc.tax_rate
	insp._do_tax(0.02)
	if absf(pc.tax_rate - clampf(tax0 + 0.02, 0.05, 0.40)) > 0.0001:
		_fail("tax handler did not change tax rate")
	else:
		actions_done.append("tax")
	# Research focus.
	var focus_tid: String = ""
	for tid: String in GameData.technologies.keys():
		if not pc.has_tech(tid) and tid != pc.research_focus:
			focus_tid = tid
			break
	if focus_tid != "":
		insp._do_focus(focus_tid)
		if pc.research_focus != focus_tid:
			_fail("research focus handler did not set focus")
		else:
			actions_done.append("focus")
	# Build / upgrade a house.
	var house_before: int = cap.building_level("house")
	insp._do_build(cap.id, "house")
	if cap.building_level("house") <= house_before:
		_fail("build handler did not raise house level (%d -> %d)" % [house_before, cap.building_level("house")])
	else:
		actions_done.append("build")
	# Infrastructure.
	var infra_before: float = cap.infrastructure
	insp._do_infra(cap.id)
	if cap.infrastructure <= infra_before:
		_fail("infrastructure handler did not raise infrastructure")
	else:
		actions_done.append("infra")
	# Toggle the first law the council can currently change.
	for lid: String in GameData.laws.keys():
		if bool(PoliticsSim.can_change_law(world, pc, lid).get("ok", false)):
			var law_before: bool = pc.has_law(lid)
			insp._do_toggle_law(lid)
			if pc.has_law(lid) == law_before:
				_fail("law handler did not change law %s" % lid)
			else:
				actions_done.append("law:" + lid)
			break
	# Government reform.
	var target_gov: String = ""
	for gid: String in GameData.governments.keys():
		if gid != pc.government:
			target_gov = gid
			break
	pc.stability = maxf(pc.stability, 0.6)
	pc.reform_cooldown = 0
	if target_gov != "" and bool(PoliticsSim.can_reform_government(world, pc).get("ok", false)):
		insp._do_reform(target_gov)
		if pc.government != target_gov:
			_fail("reform handler did not change government to %s" % target_gov)
		else:
			actions_done.append("reform:" + target_gov)
	else:
		_fail("reform preconditions were not met in the UI smoke test")
	# Gift to another living realm.
	for other: CivilizationState in world.alive_civs():
		if other.id != pc.id:
			var goodwill_before: float = float(other.goodwill.get(str(pc.id), 0.0))
			insp._do_diplomacy("gift", other.id)
			if float(other.goodwill.get(str(pc.id), 0.0)) <= goodwill_before:
				_fail("gift handler did not raise goodwill")
			else:
				actions_done.append("gift")
			break
	# Found a settlement at a valid site (re-stock in case reform and gifts spent gold).
	pc.treasury = maxf(pc.treasury, 400.0)
	var settlements_before: int = world.settlements.size()
	var sites: Array[Dictionary] = ConstructionSim.valid_found_sites(world, pc, 3)
	if not sites.is_empty():
		var site: Dictionary = sites[0]
		var origin_sid: int = int(site.get("origin_id", cap.id))
		var os: SettlementState = world.settlement(origin_sid)
		if os != null:
			os.inventory["timber"] = float(os.inventory.get("timber", 0.0)) + 200.0
			os.inventory["tools"] = float(os.inventory.get("tools", 0.0)) + 50.0
			os.inventory["grain"] = float(os.inventory.get("grain", 0.0)) + 200.0
			os.inventory["vegetables"] = float(os.inventory.get("vegetables", 0.0)) + 100.0
		insp._do_found(origin_sid, int(site["region_id"]))
		if world.settlements.size() <= settlements_before:
			_fail("found handler did not create a settlement")
		else:
			actions_done.append("found")
	else:
		_fail("no valid founding site was available in the UI smoke test")
	# Great Works after mastering every science.
	for tid2: String in GameData.technologies.keys():
		pc.techs[tid2] = true
	pc.research_focus = ""
	pc.active_great_work = ""
	pc.great_work_progress = 0.0
	pc.treasury = maxf(pc.treasury, 4000.0)
	for rid2: String in ["timber", "stone", "lumber", "building_materials", "tools"]:
		cap.inventory[rid2] = float(cap.inventory.get(rid2, 0.0)) + 400.0
	app.set_selection({"type": "civ", "id": pc.id})
	await process_frame
	await process_frame
	insp._do_start_work("grand_trunk_rail")
	if pc.active_great_work != "grand_trunk_rail":
		_fail("Great Work start handler did not set active work")
	else:
		actions_done.append("great_work")
	app.set_selection({"type": "civ", "id": pc.id})
	await process_frame
	await process_frame
	print("manage actions checked (", actions_done.size(), "): ", ", ".join(actions_done), " | tax=", snappedf(pc.tax_rate, 0.01), " gov=", pc.government, " settlements=", world.settlements.size(), " active_work=", pc.active_great_work, " errors=", errors.size())
