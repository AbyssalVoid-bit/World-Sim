extends SceneTree
## UI smoke for God Mode, new panels, layers, follow camera and settings.
## Run: godot --headless --path . --script res://tests/ui_god_smoke.gd

const TEST_DIR: String = "user://test_god_ui_saves"
var errors: Array[String] = []
var app: WorldseedApp = null


func _initialize() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	errors.append(msg)
	print("  FAIL: " + msg)


func _find_button(node: Node, text: String) -> Button:
	if node is Button:
		var b: Button = node
		if b.text == text and not b.disabled:
			return b
	for child: Node in node.get_children():
		var found: Button = _find_button(child, text)
		if found != null:
			return found
	return null


func _text_contains(node: Node, needle: String) -> bool:
	if node is Label and (node as Label).text.contains(needle):
		return true
	for child: Node in node.get_children():
		if _text_contains(child, needle):
			return true
	return false


func _press(text: String) -> bool:
	var b: Button = _find_button(app.overlays, text)
	if b == null:
		_fail("button not found or disabled: " + text)
		return false
	b.pressed.emit()
	return true


func _run() -> void:
	GameData.load_all(true)
	var dir_g: String = ProjectSettings.globalize_path(TEST_DIR)
	DirAccess.make_dir_recursive_absolute(dir_g)
	for fn: String in DirAccess.get_files_at(dir_g):
		DirAccess.remove_absolute(dir_g.path_join(fn))
	SaveManager.configure_for_tests(TEST_DIR)
	var scene: PackedScene = load("res://scenes/main/Main.tscn")
	app = scene.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	# New world dialog includes God role.
	app.open_modal("new_world")
	await process_frame
	await process_frame
	if not app.overlays._nw_mode_btns.has("god"):
		_fail("new world dialog has no God role button")
	app.overlays._nw_set_mode("god")
	await process_frame
	if app.overlays._nw_mode_desc == null or not app.overlays._nw_mode_desc.text.contains("God Mode"):
		_fail("God role description missing")
	app.close_modal()
	await process_frame
	if app.overlays._menu_root == null or not app.overlays._menu_root.visible:
		_fail("closing New World from the title screen did not restore the main menu")
	# Start a God Mode world.
	app.start_new_world(4242, {"size": "small", "mode": "god", "player_civ_id": -1})
	await process_frame
	await process_frame
	if not app.is_god():
		_fail("app did not enter god role")
	var world: WorldState = app.world
	var civ: CivilizationState = world.alive_civs()[0]
	var cap: SettlementState = world.settlement(civ.capital_id)
	var region: RegionState = world.region(cap.region_id)
	app.set_selection({"type": "settlement", "id": cap.id})
	await process_frame
	# God modal builds and all cards exist.
	app.open_modal("god")
	await process_frame
	await process_frame
	if app.modal != "god":
		_fail("god modal did not open")
	if _find_button(app.overlays, "Create Realm") == null:
		_fail("God modal creation controls missing")
	if _find_button(app.overlays, "Raise Mountains") == null:
		_fail("God modal terrain controls missing")
	# Technology.
	app.overlays._god_draft["tech"] = "writing" if GameData.technologies.has("writing") else str(GameData.technologies.keys()[0])
	app.overlays.refresh_current()
	await process_frame
	var chosen_tech: String = str(app.overlays._god_draft.get("tech", ""))
	var knew: bool = civ.has_tech(chosen_tech)
	if _press("Grant Technology"):
		await process_frame
		if not civ.has_tech(chosen_tech):
			_fail("Grant Technology button did not grant %s" % chosen_tech)
	# Law.
	var law_pick: String = ""
	for lid: String in GameData.laws:
		if not civ.has_law(lid):
			law_pick = lid
			break
	if law_pick != "":
		app.overlays._god_draft["law"] = law_pick
		app.overlays.refresh_current()
		await process_frame
		_press("Enact Law")
		await process_frame
		if not civ.has_law(law_pick):
			_fail("Enact Law button did not enact %s" % law_pick)
	# Give resource & population.
	app.overlays._god_draft["resource"] = "grain"
	app.overlays._god_draft["amount"] = "250"
	app.overlays.refresh_current()
	await process_frame
	var grain_before: float = float(cap.inventory.get("grain", 0.0))
	var pop_before: float = cap.population
	_press("Give Resource")
	await process_frame
	if float(cap.inventory.get("grain", 0.0)) < grain_before + 249.0:
		_fail("Give Resource button did not add grain")
	app.overlays._god_draft["amount"] = "100"
	app.overlays.refresh_current()
	await process_frame
	_press("Add People")
	await process_frame
	if cap.population < pop_before + 99.0:
		_fail("Add People button did not add population")
	# Religion.
	app.overlays._god_draft["rel_name"] = "Order of the Lantern"
	app.overlays._god_draft["rel_deity"] = "the Lantern Bearer"
	app.overlays._god_draft["rel_doctrine"] = "Keep a light for travellers."
	app.overlays.refresh_current()
	await process_frame
	var rels_before: int = world.religions.size()
	_press("Plant Minority Faith (35%)")
	await process_frame
	if world.religions.size() <= rels_before:
		_fail("Plant faith button did not create a religion")
	# Culture.
	app.overlays._god_draft["cul_name"] = "Starborne"
	app.overlays._god_draft["cul_arch"] = "moonstone terraces"
	app.overlays._god_draft["cul_lang"] = "Starish"
	app.overlays.refresh_current()
	await process_frame
	_press("Transform Culture")
	await process_frame
	if str(civ.culture_identity.get("name", "")) != "Starborne":
		_fail("Transform Culture button did not rename culture")
	# Government and leader.
	var target_gov: String = "democratic_republic" if civ.government != "democratic_republic" else "merchant_republic"
	app.overlays._god_draft["gov"] = target_gov
	app.overlays.refresh_current()
	await process_frame
	_press("Reform")
	await process_frame
	if civ.government != target_gov:
		_fail("Government Reform button did not change government")
	var ruler_before: int = civ.ruler.id if civ.ruler != null else -1
	_press("Replace Ruler")
	await process_frame
	if civ.ruler == null or civ.ruler.id == ruler_before:
		_fail("Replace Ruler button did not replace ruler")
	_press("Charismatic Ruler")
	await process_frame
	if civ.ruler == null or not civ.ruler.traits.has("charismatic"):
		_fail("Charismatic Ruler button did not add trait")
	# Diplomacy and war.
	var other: CivilizationState = world.alive_civs()[1]
	app.overlays._god_draft["other_id"] = str(other.id)
	app.overlays.refresh_current()
	await process_frame
	_press("Sign Trade")
	await process_frame
	if not civ.treaty_with(other.id, "trade"):
		_fail("Sign Trade button did not create treaty")
	_press("Start War")
	await process_frame
	if not world.at_war(civ.id, other.id):
		_fail("Start War button did not start war")
	_press("Make Peace")
	await process_frame
	if world.at_war(civ.id, other.id):
		_fail("Make Peace button did not end war")
	# Events.
	var prestige_before: float = civ.prestige
	_press("Golden Age")
	await process_frame
	if civ.prestige <= prestige_before:
		_fail("Golden Age button did not raise prestige")
	# Great Works and monuments: raise one through the God card, then check the
	# map marker, hit test, hover, click and settlement panel.
	var gw_ids: Array = GameData.great_works.keys()
	gw_ids.sort()
	var gw_pick: String = ""
	for gwid: String in gw_ids:
		if not bool(civ.great_works.get(gwid, false)):
			gw_pick = gwid
			break
	if gw_pick == "":
		_fail("no uncompleted Great Work available for the God monument smoke")
	else:
		app.overlays._god_draft["great_work"] = gw_pick
		app.overlays.refresh_current()
		await process_frame
		var works_before: int = ProgressSim.completed_count(civ)
		if _press("Raise Great Work"):
			await process_frame
			await process_frame
			if ProgressSim.completed_count(civ) <= works_before:
				_fail("Raise Great Work button did not complete a Great Work")
			var gw_cap: SettlementState = world.settlement(civ.capital_id)
			if gw_cap == null or not gw_cap.monuments.has(gw_pick):
				_fail("raised Great Work did not get a monument in the capital")
			else:
				app.close_modal()
				await process_frame
				app.set_selection({"type": "civ", "id": other.id})
				await process_frame
				var gw_region: RegionState = world.region(gw_cap.region_id)
				var gw_rad: float = app.world_map.R * app.world_map.zoom
				var gw_c: Vector2 = app.world_map._screen_center(gw_region)
				var gw_sr: float = app.world_map._settle_radius(gw_cap, gw_rad)
				var gw_pos: Vector2 = Vector2(-1.0, -1.0)
				for gwp: Dictionary in app.world_map._monument_positions(gw_cap, gw_c, gw_sr):
					if str(gwp.get("wid", "")) == gw_pick:
						gw_pos = gwp["pos"]
				if gw_pos.x < 0.0:
					_fail("map produced no monument position for the raised work")
				else:
					var mhit: Dictionary = app.world_map._monument_at(gw_pos)
					if int(mhit.get("sid", -1)) != gw_cap.id or str(mhit.get("wid", "")) != gw_pick:
						_fail("monument hit test did not find the raised work")
					# Monuments draw above army markers and are checked before them, so
					# hovering and clicking the marker targets the monument while a
					# real army is mustered in the capital district.
					var gw_muster: Dictionary = GodMode.spawn_army(world, {"civ_id": other.id, "region_id": gw_cap.region_id, "strength": 20.0})
					var gw_army: ArmyState = world.army(int(gw_muster.get("army_id", -1)))
					if gw_army == null:
						_fail("could not muster an army in the monument district for the priority smoke")
					app.world_map._update_hover(gw_pos)
					if app.world_map._hover_monument_wid != gw_pick or app.world_map._hover_monument_sid != gw_cap.id:
						_fail("monument hover did not target the raised work")
					app.world_map._handle_click(gw_pos)
					await process_frame
					await process_frame
					if str(app.selection.get("type", "")) != "settlement" or int(app.selection.get("id", -1)) != gw_cap.id:
						_fail("clicking a monument did not open its settlement")
					if not _text_contains(app.hud.inspector, "GREAT WORKS"):
						_fail("settlement inspector has no Great Works section for a monument")
					if not _text_contains(app.hud.inspector, str(GameData.great_works[gw_pick].get("name", ""))):
						_fail("settlement inspector does not name the raised monument")
					if gw_army != null:
						world.armies.erase(gw_army)
				app.world_map._on_mouse_exited()
				app.open_modal("god")
				await process_frame
				await process_frame
	# Create realm.
	app.overlays._god_draft["new_civ_name"] = "Testland"
	app.overlays._god_draft["new_civ_pop"] = "260"
	app.overlays.refresh_current()
	await process_frame
	var civs_before: int = world.civs.size()
	_press("Create Realm")
	await process_frame
	if world.civs.size() <= civs_before:
		_fail("Create Realm button did not add a civilization")
	# Terrain: select a free land region and click mountain.
	app.close_modal()
	await process_frame
	var free_r: RegionState = null
	for r: RegionState in world.regions:
		if r.land and r.settlement_id < 0 and r.biome != "mountains" and not r.river:
			free_r = r
			break
	if free_r == null:
		_fail("no free land district to terraform")
	else:
		# Wait for the 3D view, then check the edit appears there while the God
		# modal still pauses the simulation (no save/load needed).
		var v3: WorldView3D = app.world_map.view3d
		var wf3: int = 0
		while v3 != null and not v3._built and wf3 < 900:
			await process_frame
			wf3 += 1
		var c3: Vector2 = TerrainKit3D.base_center(free_r)
		var h3_before: float = v3.terrain.height_at(c3.x, c3.y) if (v3 != null and v3.terrain != null) else 0.0
		var p3_before: int = v3._terrain_patch_count if v3 != null else 0
		# The political layer is active during the modal edits; it must stay
		# tinted after the patch refreshes the ground.
		app.set_layer("political")
		await process_frame
		if app.world_map.layer != "political":
			_fail("could not switch to the political layer before the modal terrain edits")
		var forest_before: float = free_r.forest
		var paths_before: int = v3.terrain.river_path_count() if (v3 != null and v3.terrain != null) else 0
		var tris_before: int = v3.terrain.river_triangle_count() if (v3 != null and v3.terrain != null) else 0
		app.set_selection({"type": "region", "id": free_r.id})
		app.open_modal("god")
		await process_frame
		if not app.world_map.live_paused:
			_fail("God modal did not pause the live map")
		_press("Raise Mountains")
		await process_frame
		if free_r.biome != "mountains":
			_fail("Raise Mountains button did not change biome")
		# Two more edits in the same modal; they may share one queued patch,
		# and the final 3D terrain must show both.
		_press("Grow Forest")
		_press("Carve River")
		var wf4: int = 0
		while wf4 < 900:
			await process_frame
			if v3 == null or (not v3._terrain_patch_active and v3._terrain_dirty_pending.is_empty() and not v3._terrain_dirty_all_pending and v3._settle_dirty.is_empty() and not v3._veg_refresh_active):
				break
			wf4 += 1
		if free_r.forest <= forest_before + 0.2:
			_fail("Grow Forest button did not raise forest after Raise Mountains")
		if not free_r.river:
			_fail("Carve River button did not mark the district as a river district")
		if v3 != null and v3.terrain != null:
			var h3_after: float = v3.terrain.height_at(c3.x, c3.y)
			if v3._terrain_patch_count <= p3_before:
				_fail("God modal terrain edits did not run a 3D terrain patch")
			if h3_after <= h3_before + 0.05:
				_fail("Raise Mountains did not lift 3D terrain while the modal was open (%.2f -> %.2f)" % [h3_before, h3_after])
			if v3.terrain.current_layer != "political" or v3._layer != "political":
				_fail("political layer tint was lost after the modal terrain edits")
			var rpts3: PackedVector2Array = v3.terrain.river_path_points(free_r.id)
			if v3.terrain.river_path_count() <= paths_before or rpts3.size() < 2:
				_fail("Carve River in the God modal did not add a 3D river curve")
			var r_str3: float = 0.0
			for rp3: Vector2 in rpts3:
				r_str3 = maxf(r_str3, v3.terrain.river_strength_at(rp3.x, rp3.y))
			if r_str3 < 0.5:
				_fail("Carve River in the God modal did not carve the 3D channel (strength %.2f)" % r_str3)
			if v3.terrain.river_triangle_count() <= tris_before:
				_fail("Carve River in the God modal did not grow the river water mesh")
			if v3.river_node == null or v3.river_node.mesh == null:
				_fail("river water node is missing after Carve River in the God modal")
			print("god modal 3D terrain refresh: h ", snappedf(h3_before, 0.01), " -> ", snappedf(h3_after, 0.01), " frames=", wf4, " patches=", v3._terrain_patch_count - p3_before, " rivers=", v3.terrain.river_path_count(), " strength=", snappedf(r_str3, 0.01), " tris=", v3.terrain.river_triangle_count())
		app.close_modal()
		await process_frame
		app.set_layer("terrain")
		await process_frame
		if app.world_map.layer != "terrain":
			_fail("could not restore the terrain layer after the modal terrain edits")
		if v3 != null and v3.terrain != null and v3.terrain.current_layer != "terrain":
			_fail("3D terrain layer did not return after the modal terrain edits")
	# Inspector panels: citizen, building, religion, civ deep data.
	var cz: Dictionary = cap.citizens[0]
	app.set_selection({"type": "citizen", "sid": cap.id, "id": int(cz.get("id", -1))})
	await process_frame
	await process_frame
	if app.hud.inspector._title.text != str(cz.get("name", "")):
		_fail("citizen panel did not open for " + str(cz.get("name", "")))
	app.set_selection({"type": "building", "sid": cap.id, "id": "council_hall"})
	await process_frame
	await process_frame
	if not app.hud.inspector._kicker.text.to_lower().contains("building"):
		_fail("building panel did not open")
	app.set_selection({"type": "religion", "id": civ.religion_id})
	await process_frame
	await process_frame
	if app.hud.inspector._kicker.text.to_lower() != "faith":
		_fail("religion panel did not open")
	app.set_selection({"type": "civ", "id": civ.id})
	await process_frame
	await process_frame
	if not app.hud.inspector._kicker.text.to_lower().contains("realm"):
		_fail("realm panel did not open")
	# Follow camera.
	var fsel: Dictionary = {"type": "citizen", "sid": cap.id, "id": int(cz.get("id", -1))}
	app.toggle_follow(fsel)
	await process_frame
	if str(app.follow_target.get("type", "")) != "citizen":
		_fail("follow citizen did not set follow target")
	await process_frame
	app.toggle_follow(fsel)
	await process_frame
	if not app.follow_target.is_empty():
		_fail("toggle follow did not clear target")
	# Zooming releases the follow camera and clears the shared follow state.
	app.toggle_follow(fsel)
	await process_frame
	app.world_map._zoom_at(Vector2(512, 329), 1.2)
	await process_frame
	if not app.follow_target.is_empty() or not app.world_map._follow_target.is_empty():
		_fail("zoom did not release camera follow cleanly")
	app.world_map.fit_view()
	await process_frame
	# Layers incl. religion and society.
	for lid: String in ["religion", "society", "terrain", "political"]:
		app.set_layer(lid)
		await process_frame
		if app.world_map.layer != lid:
			_fail("layer switch failed: " + lid)
	# God button in HUD visible.
	var god_btn_ok: bool = app.hud._god_btn != null and app.hud._god_btn.visible
	if not god_btn_ok:
		_fail("God Tools button not visible in God Mode")
	# Settings graphics & population limit.
	app.open_modal("settings")
	await process_frame
	await process_frame
	if _find_button(app.overlays, "Low") == null:
		_fail("graphics quality options missing in settings")
	var next: Dictionary = app.settings.duplicate(true)
	next["graphics_quality"] = "low"
	next["show_citizens"] = false
	next["population_limit"] = 5000
	next["reduced_motion"] = true
	app.save_settings(next)
	await process_frame
	if app.world_map.quality != "low" or app.world_map.show_citizens:
		_fail("graphics settings were not applied to the map")
	if int(app.settings.get("population_limit", 0)) != 5000:
		_fail("population limit setting was not stored")
	# Reduced motion must not stop the follow camera from moving.
	var cap_reg_f: RegionState = app.world.region(cap.region_id)
	var fsettle: Dictionary = {"type": "settlement", "id": cap.id}
	app.toggle_follow(fsettle)
	await process_frame
	await process_frame
	var want_pan: Vector2 = app.world_map._view_center() - app.world_map._base_center(cap_reg_f) * app.world_map.zoom
	if app.world_map.pan.distance_to(want_pan) > 3.0:
		_fail("reduced motion follow camera did not move to its target")
	app.toggle_follow(fsettle)
	await process_frame
	app.world_map.fit_view()
	await process_frame
	app.close_modal()
	await process_frame
	# Restore high and run a burst of history.
	var next2: Dictionary = app.settings.duplicate(true)
	next2["reduced_motion"] = false
	next2["show_citizens"] = true
	next2["graphics_quality"] = "high"
	next2["population_limit"] = 0
	app.save_settings(next2)
	await process_frame
	await process_frame
	app.simulate_years(2)
	await process_frame
	await process_frame
	if app.world.year < 3:
		_fail("simulate_years did not advance history")
	# Armies, battles and civil wars: selection, inspection, follow and God controls.
	app.close_modal()
	await process_frame
	var mworld: WorldState = app.world
	ArmySim.materialize_world(mworld)
	var mciv: CivilizationState = mworld.alive_civs()[0]
	var m_armies: Array[ArmyState] = ArmySim._civ_armies(mworld, mciv.id)
	if m_armies.is_empty():
		_fail("no army mustered for inspector smoke")
	else:
		var marmy: ArmyState = m_armies[0]
		app.set_selection({"type": "army", "id": marmy.id})
		await process_frame
		await process_frame
		if not app.hud.inspector._kicker.text.to_lower().contains("army"):
			_fail("army inspector did not open")
		if _find_button(app.hud.inspector, "Follow army with camera") == null:
			_fail("army inspector follow button missing")
		app.toggle_follow({"type": "army", "id": marmy.id})
		await process_frame
		if str(app.follow_target.get("type", "")) != "army":
			_fail("follow army did not set follow target")
		app.toggle_follow({"type": "army", "id": marmy.id})
		await process_frame
		if not app.follow_target.is_empty():
			_fail("toggle follow army did not clear target")
		# God Mode pins the selected army across destination selection and can
		# march it to the selected district.
		var dest_r: RegionState = null
		for r_c: RegionState in mworld.regions:
			if r_c.land and r_c.id != marmy.region_id and not ArmySim.find_path(mworld, marmy.region_id, r_c.id).is_empty():
				dest_r = r_c
				break
		if dest_r != null:
			app.set_selection({"type": "army", "id": marmy.id})
			await process_frame
			app.open_modal("god")
			await process_frame
			await process_frame
			if str(app.overlays._god_draft.get("pinned_army_id", "")) != str(marmy.id):
				_fail("God modal did not pin the selected army")
			if _find_button(app.overlays, "March to Destination") == null or _find_button(app.overlays, "Besiege Destination") == null:
				_fail("God army destination controls missing")
			if not str(app.overlays._god_draft.get("army_dest", "")).is_valid_int():
				_fail("God destination picker has no default destination")
			app.close_modal()
			await process_frame
			app.set_selection({"type": "region", "id": dest_r.id})
			await process_frame
			app.open_modal("god")
			await process_frame
			await process_frame
			if str(app.overlays._god_draft.get("army_dest", "")) != str(dest_r.id):
				_fail("God destination picker did not follow the selected district")
			_press("March to Destination")
			await process_frame
			await process_frame
			if marmy.target_region_id != dest_r.id or marmy.status != "march":
				_fail("March to Destination did not order the pinned army to the selected district")
			_press("Hold Position")
			await process_frame
			await process_frame
			if marmy.status != "idle" or marmy.target_region_id != marmy.region_id or marmy.besieging_settlement_id >= 0 or not marmy.manual_order:
				_fail("Hold Position did not keep the pinned army in its district")
			_press("Clear Pinned Army")
			await process_frame
			await process_frame
			if app.overlays._god_draft.has("pinned_army_id"):
				_fail("Clear Pinned Army did not release the pin")
			app.close_modal()
			await process_frame
			# Disband Army removes the selected disposable army.
			var dsp: Dictionary = GodMode.spawn_army(mworld, {"civ_id": mciv.id, "region_id": marmy.region_id, "strength": 50.0})
			var darmy: ArmyState = mworld.army(int(dsp.get("army_id", -1)))
			if darmy == null:
				_fail("could not spawn an army for the Disband Army smoke")
			else:
				app.set_selection({"type": "army", "id": darmy.id})
				await process_frame
				app.open_modal("god")
				await process_frame
				await process_frame
				_press("Disband Army")
				await process_frame
				await process_frame
				if darmy.active:
					_fail("Disband Army did not disband the selected army")
				app.close_modal()
				await process_frame
			# Switching to a different army must not keep the previous picked destination.
			var second_army: ArmyState = null
			for cand: ArmyState in m_armies:
				if cand.id != marmy.id and cand.active:
					second_army = cand
					break
			if second_army != null:
				app.set_selection({"type": "army", "id": marmy.id})
				await process_frame
				app.open_modal("god")
				await process_frame
				await process_frame
				var old_pick: String = str(dest_r.id)
				app.overlays._god_draft["army_dest"] = old_pick
				app.close_modal()
				await process_frame
				app.set_selection({"type": "army", "id": second_army.id})
				await process_frame
				app.open_modal("god")
				await process_frame
				await process_frame
				var sec_pref: int = second_army.target_region_id if second_army.target_region_id >= 0 else second_army.region_id
				if str(app.overlays._god_draft.get("pinned_army_id", "")) != str(second_army.id):
					_fail("God modal did not pin the second selected army")
				var sec_dest: String = str(app.overlays._god_draft.get("army_dest", ""))
				if not sec_dest.is_valid_int():
					_fail("second army has no destination after switching")
				elif sec_pref != dest_r.id and sec_dest == old_pick:
					_fail("switching pinned army kept the previous army's destination")
				app.close_modal()
				await process_frame
# Battle inspector from a real on-map battle.
	var other_c: CivilizationState = mworld.alive_civs()[1] if mworld.alive_civs().size() > 1 else null
	if other_c != null:
		var ocap: SettlementState = mworld.settlement(other_c.capital_id)
		mciv.truces.erase(str(other_c.id))
		other_c.truces.erase(str(mciv.id))
		mciv.war_cooldown = 0
		other_c.war_cooldown = 0
		var war_res_smoke: Dictionary = GodMode.set_war(mworld, mciv.id, other_c.id, true)
		if not bool(war_res_smoke.get("ok", false)):
			_fail("could not start war for battle smoke: " + str(war_res_smoke.get("message", "")))
		GodMode.spawn_army(mworld, {"civ_id": mciv.id, "region_id": ocap.region_id, "strength": 90.0})
		GodMode.spawn_army(mworld, {"civ_id": other_c.id, "region_id": ocap.region_id, "strength": 40.0})
		for _bt: int in range(3):
			ArmySim.monthly_step(mworld)
		if mworld.battles.is_empty():
			_fail("on-map battle did not start for inspector smoke")
		else:
			var mb: BattleState = mworld.battles[mworld.battles.size() - 1]
			app.set_selection({"type": "battle", "id": mb.id})
			await process_frame
			await process_frame
			if not app.hud.inspector._kicker.text.to_lower().contains("battle"):
				_fail("battle inspector did not open")
			var mb_pos: Vector2 = app.world_map._battle_screen_pos(mb)
			var mb_core: int = app.world_map._battle_core_at(mb_pos)
			if mb_core != mb.id:
				_fail("active battle clash core hit test did not find the battle")
			# Find a point in the clash core that also lies on an army hit area, then
			# check hover and click both choose the battle over the overlapping army.
			var core_r: float = maxf(11.0, clampf(app.world_map.R * app.world_map.zoom * 0.46, 16.0, 30.0) * 0.72)
			var overlap_pt: Vector2 = Vector2(-1.0, -1.0)
			var steps: int = int(core_r)
			for oy: int in range(-steps, steps + 1, 2):
				for ox: int in range(-steps, steps + 1, 2):
					var cand_pt: Vector2 = mb_pos + Vector2(float(ox), float(oy))
					if cand_pt.distance_to(mb_pos) <= core_r and app.world_map._army_at(cand_pt) >= 0 and app.world_map._battle_core_at(cand_pt) == mb.id:
						overlap_pt = cand_pt
						break
				if overlap_pt.x >= 0.0:
					break
			if overlap_pt.x < 0.0:
				_fail("no army overlapped the active battle clash core for the priority smoke")
			else:
				app.world_map._update_hover(overlap_pt)
				if app.world_map._hover_battle != mb.id or app.world_map._hover_army != -1:
					_fail("battle clash core hover did not beat the overlapping army")
				app.set_selection({"type": "civ", "id": mciv.id})
				await process_frame
				app.world_map._handle_click(overlap_pt)
				await process_frame
				if str(app.selection.get("type", "")) != "battle" or int(app.selection.get("id", -1)) != mb.id:
					_fail("battle clash core click did not beat the overlapping army")
			var occ_l: Array[Rect2] = [Rect2(0.0, 0.0, 120.0, 24.0)]
			var probe_l: Rect2 = Rect2(0.0, 0.0, 120.0, 24.0)
			var dy_l: float = app.world_map._claim_label_rect(probe_l, occ_l, 28.0)
			if absf(dy_l - 28.0) > 0.01:
				_fail("military label collision avoidance did not move an overlapping pill")
			var wider_l: Rect2 = Rect2(0.0, 0.0, 220.0, 24.0)
			var dy_w: float = app.world_map._claim_label_rect(wider_l, occ_l, 28.0)
			var moved_w: Rect2 = Rect2(wider_l.position + Vector2(0.0, dy_w), wider_l.size)
			if absf(dy_w - 56.0) > 0.01 or moved_w.intersects(occ_l[0].grow(2.0)) or moved_w.intersects(occ_l[1].grow(2.0)):
				_fail("military label collision avoidance let a wider overlapping pill cover an earlier label")
		GodMode.set_war(mworld, mciv.id, other_c.id, false)
	# Civil war inspector and God resolution controls.
	app.set_selection({"type": "civ", "id": mciv.id})
	await process_frame
	var cw_res: Dictionary = GodMode.trigger_civil_war(mworld, mciv.id, {"cause": "class"})
	if not bool(cw_res.get("ok", false)):
		_fail("God trigger_civil_war failed in UI smoke: " + str(cw_res.get("message", "")))
	else:
		var mrv: RevoltState = mworld.revolt(int(cw_res.get("revolt_id", -1)))
		app.set_selection({"type": "revolt", "id": mrv.id})
		await process_frame
		await process_frame
		if not app.hud.inspector._kicker.text.to_lower().contains("civil war"):
			_fail("revolt inspector did not open")
		var rv_hit: int = app.world_map._revolt_at(app.world_map._revolt_pos(mrv))
		if rv_hit != mrv.id:
			_fail("map hit test did not find the active rebel standard")
		app.open_modal("god")
		await process_frame
		await process_frame
		if _find_button(app.overlays, "Settle Autonomy") == null or _find_button(app.overlays, "Crush Revolt") == null:
			_fail("God civil war resolution controls missing")
		if _find_button(app.overlays, "Spawn Army Here") == null and _find_button(app.overlays, "Spawn Army") == null:
			_fail("God army controls missing")
		_press("Settle Reforms")
		await process_frame
		await process_frame
		if mrv.status != "reform" and mrv.outcome != "reform":
			_fail("Settle Reforms button did not resolve the civil war")
		app.close_modal()
		await process_frame
	# Settlement features refresh when buildings change.
	var civ_a: CivilizationState = app.world.alive_civs()[0]
	var cap_a: SettlementState = app.world.settlement(civ_a.capital_id)
	if cap_a != null:
		app.world_map._check_settlement_features(true)
		var sig_before: String = app.world_map._settle_sig
		var test_bid: String = "grand_test_market"
		cap_a.buildings[test_bid] = 9
		app.world_map.refresh()
		if app.world_map._settle_sig == sig_before:
			_fail("settlement feature signature did not change after a new building")
		var shown_bid: bool = false
		var feat: Dictionary = app.world_map._settle_feat.get(cap_a.id, {})
		for st: Variant in feat.get("structures", []):
			if typeof(st) == TYPE_DICTIONARY and str((st as Dictionary).get("bid", "")) == test_bid:
				shown_bid = true
		if not shown_bid:
			_fail("new building did not appear in refreshed settlement structures")
	print("UI GOD SMOKE DONE errors=", errors.size(), " year=", app.world.year, " civs=", app.world.civs.size())
	for fn2: String in DirAccess.get_files_at(dir_g):
		DirAccess.remove_absolute(dir_g.path_join(fn2))
	quit(0 if errors.is_empty() else 1)
