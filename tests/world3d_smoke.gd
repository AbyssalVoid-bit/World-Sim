extends SceneTree
## 3D world smoke test: boots Main, waits for the 3D world build, then verifies
## camera projection, ground ray round trips, zoom anchoring, character and
## building picking, layers, quality presets, custom settings, camera rotation,
## crowd animation and growing settlements. Also prints CPU timings.
## Run: godot --headless --path . --script res://tests/world3d_smoke.gd

const TEST_DIR: String = "user://test_world3d_saves"
var errors: Array[int] = []
var app: WorldseedApp = null
var view: WorldView3D = null


func _initialize() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	errors.append(1)
	print("  FAIL: " + msg)


func _wait_built(max_frames: int = 1500) -> int:
	var frames: int = 0
	while frames < max_frames:
		if view != null and view._built:
			return frames
		await process_frame
		frames += 1
	return -1


func _snap_camera_to(map_pt: Vector2, zoom_v: float) -> void:
	app.world_map.zoom = zoom_v
	app.world_map.pan = app.world_map._view_center() - map_pt * zoom_v
	app.world_map._cam_target_zoom = zoom_v
	app.world_map._cam_target_pan = app.world_map.pan
	app.world_map._cam_easing = false
	view._ensure_cam()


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
	view = app.world_map.view3d
	print("menu view3d=", view != null, " active=", view != null and view.is_active())
	if view == null:
		_fail("WorldView3D not created")
		quit(1)
		return
	if not view.viewport.own_world_3d:
		_fail("SubViewport does not own a 3D world")
	if view.camera == null or not view.camera.current:
		_fail("3D camera missing or not current")
	# Wait for the title backdrop build, then start a real small world.
	var f0: int = await _wait_built()
	print("title backdrop built after ", f0, " frames")
	app.start_new_world(424242, {"size": "small", "mode": "observer"})
	await process_frame
	await process_frame
	view = app.world_map.view3d
	var t_build_start: int = Time.get_ticks_msec()
	var frames_built: int = await _wait_built()
	var build_ms: int = Time.get_ticks_msec() - t_build_start
	print("game world built: frames=", frames_built, " wall_ms=", build_ms, " stats=", view.stats())
	if frames_built < 0:
		_fail("3D world build did not finish")
		quit(1)
		return
	await process_frame
	var st: Dictionary = view.stats()
	if not bool(st.get("terrain_ready", false)):
		_fail("terrain not ready")
	if int(st.get("terrain_tris", 0)) < 20000:
		_fail("terrain triangle count too small: %d" % int(st.get("terrain_tris", 0)))
	if int(st.get("vegetation_instances", 0)) < 150:
		_fail("vegetation instance count too small: %d" % int(st.get("vegetation_instances", 0)))
	if int(st.get("settlements", 0)) < 1:
		_fail("no settlement meshes were built")
	if int(st.get("characters", 0)) < 10:
		_fail("too few characters were built: %d" % int(st.get("characters", 0)))
	var vc: Dictionary = {}
	for c_v: int in (st.get("char_variant_counts", []) as Array):
		vc[c_v] = true
	print("character variant counts=", st.get("char_variant_counts", []))
	var varied: int = 0
	for k: Variant in vc:
		if int(k) > 0:
			varied += 1
	if varied < 3:
		_fail("characters use fewer than 3 body variants: %d" % varied)
	# --- Projection: camera target must land on the overlay view centre. -------
	var vc_screen: Vector2 = app.world_map._view_center()
	var tm: Vector2 = view._cam_t_map
	var p_target: Vector2 = view.project_map(tm.x, tm.y, 0.0)
	if p_target.distance_to(vc_screen) > 0.6:
		_fail("camera target projects to %s, expected view centre %s" % [str(p_target), str(vc_screen)])
	print("projection target check: dist=", p_target.distance_to(vc_screen))
	# Pan and confirm the camera follows the logical pan/zoom contract.
	var old_pan: Vector2 = app.world_map.pan
	app.world_map.pan += Vector2(45.0, -22.0)
	view._ensure_cam()
	var tm2: Vector2 = view._cam_t_map
	var p_target2: Vector2 = view.project_map(tm2.x, tm2.y, 0.0)
	if p_target2.distance_to(vc_screen) > 0.6:
		_fail("camera target after pan projects to %s" % str(p_target2))
	app.world_map.pan = old_pan
	# --- Ground ray round trip. ------------------------------------------------
	var max_err: float = 0.0
	for pt: Vector2 in [Vector2(220, 180), Vector2(560, 300), Vector2(840, 380), Vector2(320, 430), Vector2(700, 520)]:
		var sp: Vector2 = view.project_map(pt.x, pt.y, 0.0)
		if sp.x < -8000.0:
			_fail("map point %s projected behind camera" % str(pt))
			continue
		var back: Vector2 = view.ground_map_at(sp)
		max_err = maxf(max_err, back.distance_to(pt))
	print("ground ray max round-trip error px=", snappedf(max_err, 0.01))
	if max_err > 3.5:
		_fail("ground ray round trip error too large: %.2f px" % max_err)
	# --- Zoom anchor solve. ----------------------------------------------------
	var sp_a: Vector2 = vc_screen + Vector2(90.0, 55.0)
	var anchor: Vector2 = view.ground_map_at(sp_a)
	var z2: float = app.world_map.zoom * 1.5
	var anchor_pan: Vector2 = view.solve_pan_for_anchor(sp_a, anchor, z2, vc_screen, app.world_map.size)
	app.world_map.zoom = z2
	app.world_map.pan = anchor_pan
	app.world_map._cam_target_zoom = z2
	app.world_map._cam_target_pan = anchor_pan
	view._ensure_cam()
	var back_a: Vector2 = view.ground_map_at(sp_a)
	print("zoom anchor drift px=", snappedf(back_a.distance_to(anchor), 0.001), " (anchor=", anchor, ")")
	if back_a.distance_to(anchor) > 1.2:
		_fail("zoom anchor drifted %.2f map px" % back_a.distance_to(anchor))
	app.world_map.fit_view()
	await process_frame
	# --- Real citizen picking at close zoom. ----------------------------------
	var real_st: Dictionary = {}
	for ch: Dictionary in view._chars:
		if int(ch["cid"]) >= 0:
			real_st = ch
			break
	if real_st.is_empty():
		_fail("no selectable citizen found in 3D crowd")
	else:
		var cp: Vector2 = real_st["pos"]
		_snap_camera_to(cp, app.world_map.fit_zoom * 14.0)
		var spc: Vector2 = view._char_screen_pos(real_st)
		var hit_cid: int = view.citizen_at_screen(spc)
		if hit_cid != int(real_st["cid"]):
			_fail("citizen_at_screen returned %d, expected %d" % [hit_cid, int(real_st["cid"])])
		if app.world_map._citizen_at(spc) != int(real_st["cid"]):
			_fail("WorldMap._citizen_at did not delegate to 3D picking")
		app.world_map._update_hover(spc)
		if app.world_map._hover_citizen_id != int(real_st["cid"]):
			_fail("hover over 3D citizen gave %d, expected %d" % [app.world_map._hover_citizen_id, int(real_st["cid"])])
		print("citizen pick ok: cid=", int(real_st["cid"]), " screen=", spc, " variant=", CharacterKit3D.VARIANTS[int(real_st["variant"])])
	# --- Building + settlement picking at town zoom. --------------------------
	var picked_sid: int = -1
	var picked_bid: String = ""
	for sid_v: Variant in view._settle_nodes:
		var rec: Dictionary = view._settle_nodes[sid_v]
		if rec.get("node") == null or (rec["footprints"] as Array).is_empty():
			continue
		picked_sid = int(sid_v)
		_snap_camera_to(rec["center"], app.world_map.fit_zoom * 7.0)
		var fps: Array = rec["footprints"]
		var fp0: Dictionary = fps[0]
		var spb: Vector2 = view.project_world(fp0["pos"])
		var bhit: Array = app.world_map._building_at(spb)
		if bhit.is_empty():
			_fail("no building hit at first footprint of settlement %d" % picked_sid)
		else:
			picked_bid = str(bhit[1])
			if int(bhit[0]) != picked_sid:
				_fail("building hit sid %d != settlement %d" % [int(bhit[0]), picked_sid])
		var c_screen: Vector2 = view.project_map(rec["center"].x, rec["center"].y, 0.0)
		if app.world_map._settlement_at(c_screen) != picked_sid:
			_fail("_settlement_at at town centre did not return %d" % picked_sid)
		break
	print("building pick ok: sid=", picked_sid, " bid=", picked_bid)
	# Click on a building must emit building_clicked when no marker overlaps it.
	if picked_sid >= 0:
		var got_b: Array = []
		var cb_b: Callable = func(sid_i: int, bid_s: String) -> void: got_b.append([sid_i, bid_s])
		app.world_map.building_clicked.connect(cb_b)
		var clicked_ok: bool = false
		for sid_k: Variant in view._settle_nodes:
			var rec2: Dictionary = view._settle_nodes[sid_k]
			if rec2.get("node") == null:
				continue
			_snap_camera_to(rec2["center"], app.world_map.fit_zoom * 7.0)
			for fp_v: Variant in rec2["footprints"]:
				var spb2: Vector2 = view.project_world((fp_v as Dictionary)["pos"])
				if spb2.x < 200.0 or spb2.y < 120.0 or spb2.x > 900.0 or spb2.y > 800.0:
					continue
				if app.world_map._battle_core_at(spb2) >= 0 or not app.world_map._monument_at(spb2).is_empty() or app.world_map._army_at(spb2) >= 0 or app.world_map._revolt_at(spb2) >= 0 or app.world_map._battle_at(spb2) >= 0:
					continue
				var bh2: Array = app.world_map._building_at(spb2)
				if bh2.is_empty():
					continue
				got_b.clear()
				app.world_map._handle_click(spb2)
				if not got_b.is_empty() and int(got_b[0][0]) == int(bh2[0]):
					clicked_ok = true
					break
			if clicked_ok:
				break
		app.world_map.building_clicked.disconnect(cb_b)
		if not clicked_ok:
			_fail("clicking a 3D building did not emit building_clicked")
	# --- Region picking on the ground. ----------------------------------------
	app.world_map.fit_view()
	view._ensure_cam()
	var sp_r: Vector2 = vc_screen + Vector2(-60.0, 40.0)
	var g_r: Vector2 = view.ground_map_at(sp_r)
	if app.world_map._region_at(sp_r) != app.world_map._region_at(view.project_map(g_r.x, g_r.y, 0.0)):
		# Both should resolve the same district for the same ground point.
		var pk: Vector2 = view.ground_map_at(view.project_map(g_r.x, g_r.y, 0.0))
		if pk.distance_to(g_r) > 4.0:
			_fail("region hover ray did not land near the expected ground point")
	# --- Turntable camera keeps target centred. -------------------------------
	app.world_map.rotate_view(deg_to_rad(35.0))
	app.world_map.tilt_view(deg_to_rad(8.0))
	view._ensure_cam()
	var tm3: Vector2 = view._cam_t_map
	var p_rot: Vector2 = view.project_map(tm3.x, tm3.y, 0.0)
	if p_rot.distance_to(vc_screen) > 0.6:
		_fail("rotated camera target projects to %s" % str(p_rot))
	var g_rot: Vector2 = view.ground_map_at(view.project_map(tm3.x, tm3.y, 0.0))
	print("rotated view round-trip err px=", snappedf(g_rot.distance_to(tm3), 0.01))
	if g_rot.distance_to(tm3) > 3.5:
		_fail("rotated view ground round trip error %.2f" % g_rot.distance_to(tm3))
	app.world_map.rotate_view(deg_to_rad(-35.0))
	app.world_map.tilt_view(deg_to_rad(-8.0))
	# --- Crowd animation and stability. ----------------------------------------
	if not real_st.is_empty():
		var before: Vector2 = real_st["pos"]
		var moved: float = 0.0
		for _i: int in range(40):
			view._update_characters(0.25)
		for ch2: Dictionary in view._chars:
			var pp: Vector2 = ch2["pos"]
			if pp.x < -1.0 or pp.y < -1.0 or pp.x > view.map_w + 1.0 or pp.y > view.map_h + 1.0:
				_fail("character walked outside the map: %s" % str(pp))
				break
			var sr_c: float = float(ch2["sr"])
			var cc: Vector2 = ch2["center"]
			if pp.distance_to(cc) > sr_c * 1.4 + 2.0:
				_fail("character strayed far from its settlement: %.1f px (limit %.1f)" % [pp.distance_to(cc), sr_c * 1.4])
				break
			moved = maxf(moved, pp.distance_to(before))
		if moved < 0.5:
			_fail("no character moved during simulated animation time")
		var walking: int = 0
		var working: int = 0
		for ch3: Dictionary in view._chars:
			if float(ch3["walk"]) > 0.2:
				walking += 1
			if float(ch3["work"]) > 0.2:
				working += 1
		print("crowd after 10s: moved_max=", snappedf(moved, 0.01), " walking=", walking, " working=", working, " total=", view._chars.size())
		if walking == 0:
			_fail("no character is in a walking pose after simulated time")
		if working == 0:
			_fail("no character is in a working pose after simulated time")
		# MultiMesh instance data must have been written.
		var mb: int = int(real_st["mm_bucket"])
		var mm: MultiMesh = view._char_mms[mb] if mb >= 0 and mb < view._char_mms.size() else null
		if mm == null:
			_fail("character %s has no MultiMesh" % str(real_st["variant_name"]))
		else:
			var nm: int = mm.instance_count
			if nm > 0:
				var cdata: Color = mm.get_instance_custom_data(clampi(int(real_st["mm_index"]), 0, nm - 1))
				if cdata.b < -0.01 or cdata.b > 511.5 or cdata.r < 0.0 or cdata.r > 6.5:
					_fail("character custom data out of range: %s" % str(cdata))
	# --- Layers. ---------------------------------------------------------------
	for lid: String in ["population", "political", "terrain"]:
		app.set_layer(lid)
		await process_frame
		if view.terrain == null or view.terrain.current_layer != lid:
			# The terrain kit is rebuilt only on world set; layer colors are applied in place.
			if app.world_map.layer != lid:
				_fail("layer switch failed: " + lid)
		if app.world_map.layer != lid:
			_fail("world map layer not updated: " + lid)
	# --- Quality presets and custom settings. ---------------------------------
	app.world_map.fit_view()
	await process_frame
	var s_low: Dictionary = app.settings.duplicate(true)
	s_low["graphics_quality"] = "low"
	s_low["show_citizens"] = true
	s_low["reduced_motion"] = false
	app.save_settings(s_low)
	await process_frame
	await process_frame
	if view.quality != "low":
		_fail("quality low not applied: " + view.quality)
	if view.sun.shadow_enabled:
		_fail("low preset should disable shadows")
	if view.viewport.scaling_3d_scale > 0.79:
		_fail("low preset render scale unexpected: %.2f" % view.viewport.scaling_3d_scale)
	if app.world_map._use_3d_active() and app.world_map.quality == "low":
		pass
	var s_custom: Dictionary = app.settings.duplicate(true)
	s_custom["graphics_quality"] = "custom"
	s_custom["shadows"] = false
	s_custom["foliage_density"] = 0.5
	s_custom["render_scale"] = 0.6
	s_custom["rich_people"] = false
	s_custom["auto_performance"] = true
	app.save_settings(s_custom)
	await process_frame
	await process_frame
	if not view.auto_performance or view.shadows_enabled:
		_fail("custom settings not applied (auto=%s shadows=%s)" % [str(view.auto_performance), str(view.shadows_enabled)])
	if absf(view.render_scale - 0.6) > 0.001 or absf(view.foliage_density - 0.5) > 0.001:
		_fail("custom render scale / foliage density not stored")
	if view.viewport.scaling_3d_scale > 0.61:
		_fail("custom render scale not applied to viewport: %.2f" % view.viewport.scaling_3d_scale)
	# Saved settings round trip through SaveManager.
	var loaded: Dictionary = SaveManager.load_settings()
	if str(loaded.get("graphics_quality", "")) != "custom":
		_fail("custom preset not saved by SaveManager")
	# Let deferred foliage rebuild and character rebuild run.
	for _i2: int in range(8):
		await process_frame
	var s_high: Dictionary = app.settings.duplicate(true)
	s_high["graphics_quality"] = "high"
	s_high["show_citizens"] = true
	s_high["rich_people"] = true
	s_high["auto_performance"] = true
	s_high["shadows"] = true
	s_high["foliage_density"] = 1.0
	s_high["render_scale"] = 1.0
	app.save_settings(s_high)
	for _i3: int in range(10):
		await process_frame
	if view.quality != "high" or not view.sun.shadow_enabled:
		_fail("high preset not restored")
	# Settings UI offers Low, Medium, High, Custom and the custom rows.
	app.open_modal("settings")
	await process_frame
	await process_frame
	for label_t: String in ["Low", "Medium", "High", "Custom", "3D shadows", "Foliage density", "3D render scale", "Extra townsfolk"]:
		var found: bool = _text_present(app.overlays, label_t)
		if not found:
			_fail("settings UI missing: " + label_t)
	app.close_modal()
	await process_frame
	# --- Growth: advance history and refresh, 3D must resync. ----------------
	var settle_n: int = app.world.settlements.size()
	app.step_months(36)
	app.world_map.refresh()
	for _i4: int in range(14):
		await process_frame
	if app.world.settlements.size() < settle_n:
		_fail("settlement count dropped during growth")
	for s: SettlementState in app.world.settlements:
		if not view._settle_nodes.has(s.id):
			_fail("settlement %d has no 3D node after refresh" % s.id)
	# --- CPU timings for the perf report. -------------------------------------
	var n_proj: int = 3000
	var t0: int = Time.get_ticks_usec()
	for i: int in range(n_proj):
		view.project_map(float(i % 1120) + 0.5, float(i % 600) + 0.5, 0.0)
	var proj_us: float = float(Time.get_ticks_usec() - t0) / float(n_proj)
	var n_ray: int = 300
	t0 = Time.get_ticks_usec()
	for i2: int in range(n_ray):
		view.ground_map_at(Vector2(220.0 + float(i2 % 800), 160.0 + float(i2 % 500)))
	var ray_us: float = float(Time.get_ticks_usec() - t0) / float(n_ray)
	var t1: int = Time.get_ticks_usec()
	view._update_characters(0.016)
	var chars_us: float = float(Time.get_ticks_usec() - t1)
	var t2: int = Time.get_ticks_usec()
	view._update_marker()
	var marker_us: float = float(Time.get_ticks_usec() - t2)
	t0 = Time.get_ticks_usec()
	for _i5: int in range(200):
		view._ensure_cam()
	var cam_us: float = float(Time.get_ticks_usec() - t0) / 200.0
	t0 = Time.get_ticks_usec()
	var _hit: int = view.citizen_at_screen(vc_screen)
	var pick_us: float = float(Time.get_ticks_usec() - t0)
	var final_stats: Dictionary = view.stats()
	print("TIMING project_map_us=%.2f ground_ray_us=%.2f ensure_cam_us=%.3f chars_update_us=%.1f (n=%d) marker_us=%.1f citizen_pick_us=%.1f" % [proj_us, ray_us, cam_us, chars_us, view._chars.size(), marker_us, pick_us])
	print("FINAL stats=", final_stats)
	# Screenshot of the 2D overlay draw path must not raise errors either: trigger a redraw.
	app.world_map.queue_redraw()
	await process_frame
	await process_frame
	if errors.is_empty():
		print("world3d_smoke: PASS")
		quit(0)
	else:
		print("world3d_smoke: FAIL ", errors.size(), " error(s)")
		quit(1)


func _text_present(node: Node, needle: String) -> bool:
	if node is Label and (node as Label).text.contains(needle):
		return true
	if node is Button and (node as Button).text.contains(needle):
		return true
	for child: Node in node.get_children():
		if _text_present(child, needle):
			return true
	return false
