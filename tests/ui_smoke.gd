extends SceneTree
## Development probe: boots the real Main scene and exercises every screen.

var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	errors.append(msg)
	print("  FAIL: " + msg)


func _run() -> void:
	GameData.load_all(true)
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
	# Every game modal.
	for m2: String in ["powers", "overview", "chronicle", "pause", "save", "load", "settings", "help"]:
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
	app.toggle_pause()
	app.set_speed(3)
	app.toggle_pause()
	app.set_layer("trade")
	app.fit_map()
	await process_frame
	print("UI SMOKE DONE errors=", errors.size())
	quit(0 if errors.is_empty() else 1)
