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
	# --- Disaster effects: a burning district gets smoke and flame nodes. -----
	var burn_r: RegionState = null
	for r_fx: RegionState in app.world.regions:
		if r_fx.land:
			burn_r = r_fx
			break
	if burn_r != null:
		burn_r.anomaly = "wildfire"
		burn_r.anomaly_severity = 0.6
		burn_r.anomaly_months = 1
		view._refresh_disaster_fx()
		var fx_n: int = 0
		for c_fx: Node in view.fx_root.get_children():
			if str(c_fx.name).begins_with("Disaster_"):
				fx_n += 1
		if fx_n != 2:
			_fail("burning district created %d disaster fx nodes, expected 2" % fx_n)
		burn_r.anomaly = ""
		burn_r.anomaly_months = 0
		view._refresh_disaster_fx()
		var fx_after: int = 0
		for c_fx2: Node in view.fx_root.get_children():
			if str(c_fx2.name).begins_with("Disaster_"):
				fx_after += 1
		if fx_after != 0:
			_fail("cleared wildfire left %d disaster fx nodes" % fx_after)
	else:
		_fail("no land district available for disaster fx check")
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
	# --- Rivers: river districts draw a carved water channel. ---------------
	var gm_world: WorldState = app.world
	if view.terrain.river_path_count() <= 0 or view.terrain.river_mesh == null or view.terrain.river_triangle_count() <= 0:
		_fail("initial terrain has no 3D river channel mesh")
	if view.river_node == null or view.river_node.mesh == null:
		_fail("3D view has no river water node")
	var rm_arr: Array = view.terrain.river_mesh.surface_get_arrays(0)
	var rm_idx: PackedInt32Array = rm_arr[Mesh.ARRAY_INDEX]
	var rm_vs: PackedVector3Array = rm_arr[Mesh.ARRAY_VERTEX]
	# Godot front faces are clockwise seen from the outside: looking down on an
	# up-facing ribbon, (b - a) x (c - a) must point down (-Y), while the
	# supplied vertex normals point up (+Y).
	var rm_front: bool = rm_idx.size() > 0 and rm_vs.size() > 0
	for ri: int in range(0, rm_idx.size(), 3):
		if (rm_vs[rm_idx[ri + 1]] - rm_vs[rm_idx[ri]]).cross(rm_vs[rm_idx[ri + 2]] - rm_vs[rm_idx[ri]]).y >= 0.0:
			rm_front = false
			break
	var rm_norms: PackedVector3Array = rm_arr[Mesh.ARRAY_NORMAL]
	for rn: Vector3 in rm_norms:
		if rn.y < 0.9:
			rm_front = false
			break
	if not rm_front:
		_fail("river ribbon triangles are not clockwise up-facing front faces with up normals")
	var river_probe_ok: bool = false
	var river_probe_info: String = ""
	for rv: RegionState in gm_world.regions:
		if not rv.river or rv.settlement_id >= 0:
			continue
		var rp: PackedVector2Array = view.terrain.river_path_points(rv.id)
		if rp.size() < 2:
			continue
		for pi: int in range(1, rp.size() - 1):
			var pr: Vector2 = rp[pi]
			var p_str: float = view.terrain.river_strength_at(pr.x, pr.y)
			if p_str > 0.5:
				var drop: float = view.terrain.flat_height_at(pr.x, pr.y) - view.terrain.height_at(pr.x, pr.y)
				if drop > 1.0:
					river_probe_ok = true
					river_probe_info = "rid=%d strength=%.2f drop=%.2f" % [rv.id, p_str, drop]
				break
		if river_probe_ok:
			break
	if not river_probe_ok:
		_fail("no river district has a carved 3D channel with a lowered bed")
	else:
		print("rivers: districts=", view.terrain.river_path_count(), " mesh_tris=", view.terrain.river_triangle_count(), " ", river_probe_info)
	# --- God Mode terrain edits refresh the 3D terrain in place. -------------
	var mode_before: String = str(gm_world.settings.get("mode", "observer"))
	gm_world.settings["mode"] = "god"
	var edit_r: RegionState = null
	var sea_r: RegionState = null
	for r: RegionState in gm_world.regions:
		if r.land and r.settlement_id < 0 and edit_r == null:
			edit_r = r
		if not r.land and not r.lake and r.settlement_id < 0 and sea_r == null:
			sea_r = r
	if edit_r == null:
		_fail("no free land district for the terrain refresh test")
	else:
		var edit_c: Vector2 = TerrainKit3D.base_center(edit_r)
		var before_h: float = view.terrain.height_at(edit_c.x, edit_c.y)
		var far_r: RegionState = null
		for r2: RegionState in gm_world.regions:
			if r2.id != edit_r.id and TerrainKit3D.base_center(r2).distance_to(edit_c) > 140.0:
				far_r = r2
				break
		var far_h_before: float = view.terrain.height_at(TerrainKit3D.base_center(far_r).x, TerrainKit3D.base_center(far_r).y) if far_r != null else 0.0
		var patch_n0: int = view._terrain_patch_count
		var veg_id0: int = view.veg_root.get_child(0).get_instance_id() if view.veg_root.get_child_count() > 0 else 0
		var t_res: Dictionary = GodMode.terraform(gm_world, edit_r.id, "make_bay")
		if not bool(t_res.get("ok", false)):
			_fail("terraform make_bay failed: " + str(t_res.get("message", "")))
		app.world_map.refresh()
		var wait_f: int = await _wait_terrain_patch(view)
		for _i_w: int in range(3):
			await process_frame
		var after_h: float = view.terrain.height_at(edit_c.x, edit_c.y)
		print("terrain refresh: rid=", edit_r.id, " h ", snappedf(before_h, 0.01), " -> ", snappedf(after_h, 0.01), " wait_frames=", wait_f, " patches=", view._terrain_patch_count)
		if before_h < 0.5:
			_fail("free land district was already low before the edit: %.2f" % before_h)
		if after_h > 0.0:
			_fail("sunk district is still above water in the 3D heightfield: %.2f" % after_h)
		if view._terrain_patch_count <= patch_n0:
			_fail("3D view did not run an in-place terrain patch")
		var gx_e: int = clampi(int(round(edit_c.x / view.terrain.step)), 0, view.terrain.cols - 1)
		var gy_e: int = clampi(int(round(edit_c.y / view.terrain.step)), 0, view.terrain.rows - 1)
		var vi_e: int = gy_e * view.terrain.cols + gx_e
		if absf(view.terrain.verts[vi_e].y - view.terrain.heights[vi_e]) > 0.001:
			_fail("terrain vertex was not rebuilt at the edited district")
		if absf(view.terrain.biome_cols[vi_e].b - view.terrain.biome_cols[vi_e].r) < 0.02:
			_fail("terrain colour was not rebuilt to sea colour at the edited district")
		if view.veg_root.get_child_count() > 0 and veg_id0 != 0 and view.veg_root.get_child(0).get_instance_id() == veg_id0:
			_fail("vegetation was not rebuilt after the terrain edit")
		if far_r != null:
			var far_after: float = view.terrain.height_at(TerrainKit3D.base_center(far_r).x, TerrainKit3D.base_center(far_r).y)
			if absf(far_after - far_h_before) > 0.0001:
				_fail("far terrain changed during a patch refresh (%.3f -> %.3f)" % [far_h_before, far_after])
		# A tinted layer must still blend correctly after the refresh.
		app.set_layer("political")
		await process_frame
		if view.terrain.current_layer != "political":
			_fail("layer tint lost after terrain refresh")
		app.set_layer("terrain")
		await process_frame
		# Picking and camera follow the new heights.
		_snap_camera_to(edit_c, app.world_map.fit_zoom * 5.0)
		var sp_e: Vector2 = view.project_map(edit_c.x, edit_c.y, 0.0)
		var back_e: Vector2 = view.ground_map_at(sp_e)
		if back_e.distance_to(edit_c) > 4.0:
			_fail("ground picking does not follow refreshed terrain: %.2f px" % back_e.distance_to(edit_c))
		app.world_map.fit_view()
	if sea_r != null:
		var sea_c: Vector2 = TerrainKit3D.base_center(sea_r)
		var sea_before: float = view.terrain.height_at(sea_c.x, sea_c.y)
		var t_res2: Dictionary = GodMode.terraform(gm_world, sea_r.id, "make_land")
		if bool(t_res2.get("ok", false)):
			var patches_before_sea: int = view._terrain_patch_count
			app.world_map.refresh()
			await _wait_terrain_patch(view)
			await process_frame
			var sea_after: float = view.terrain.height_at(sea_c.x, sea_c.y)
			print("terrain refresh (land rise): rid=", sea_r.id, " h ", snappedf(sea_before, 0.01), " -> ", snappedf(sea_after, 0.01))
			if sea_before > 0.0 or sea_after < 0.2:
				_fail("raised land did not appear in the 3D heightfield: %.2f -> %.2f" % [sea_before, sea_after])
			if view._terrain_patch_count <= patches_before_sea:
				_fail("no patch ran for the raised land edit")
	# Editing a district that holds a town: the site is re-flattened and the
	# town mesh is rebuilt on the new ground.
	if gm_world.settlements.size() > 0:
		var town_s: SettlementState = gm_world.settlements[0]
		var town_r: RegionState = gm_world.region(town_s.region_id)
		if town_r != null:
			var tc: Vector2 = TerrainKit3D.base_center(town_r)
			var th_before: float = view.terrain.height_at(tc.x, tc.y)
			var town_op: String = "level" if town_r.elevation > 0.55 else "mountain"
			var town_node_before: int = 0
			if view._settle_nodes.has(town_s.id):
				var tn0: Node = view._settle_nodes[town_s.id].get("node")
				if tn0 != null and is_instance_valid(tn0):
					town_node_before = tn0.get_instance_id()
			var t_res3: Dictionary = GodMode.terraform(gm_world, town_r.id, town_op)
			if not bool(t_res3.get("ok", false)):
				_fail("terraform on a settled district failed: " + str(t_res3.get("message", "")))
			else:
				app.world_map.refresh()
				await _wait_terrain_patch(view)
				await process_frame
				var th_after: float = view.terrain.height_at(tc.x, tc.y)
				var town_node_after: int = 0
				if view._settle_nodes.has(town_s.id):
					var tn1: Node = view._settle_nodes[town_s.id].get("node")
					if tn1 != null and is_instance_valid(tn1):
						town_node_after = tn1.get_instance_id()
				print("terrain refresh (town district, ", town_op, "): rid=", town_r.id, " h ", snappedf(th_before, 0.01), " -> ", snappedf(th_after, 0.01))
				if town_op == "level" and th_after >= th_before - 0.05:
					_fail("levelled town district did not drop in the 3D heightfield: %.2f -> %.2f" % [th_before, th_after])
				if town_op == "mountain" and th_after <= th_before + 0.05:
					_fail("raised town district did not lift in the 3D heightfield: %.2f -> %.2f" % [th_before, th_after])
				if town_node_before != 0 and town_node_after == town_node_before:
					_fail("town mesh was not rebuilt after its district terrain changed")
				if town_node_after == 0:
					_fail("settled district has no 3D town mesh after the terrain refresh")
	# Two chained edits while the political layer is active: both patches run,
	# one after the other, and the layer tint is re-applied in one upload.
	var skip_id: int = edit_r.id if edit_r != null else -1
	var chain_r: RegionState = null
	for r3: RegionState in gm_world.regions:
		if r3.land and r3.settlement_id < 0 and r3.id != skip_id:
			chain_r = r3
			break
	if chain_r != null:
		app.set_layer("political")
		await process_frame
		if view.terrain.current_layer != "political":
			_fail("political layer did not apply before the chained terrain edits")
		var cc: Vector2 = TerrainKit3D.base_center(chain_r)
		var ch_before: float = view.terrain.height_at(cc.x, cc.y)
		var ch_p0: int = view._terrain_patch_count
		var tr_a: Dictionary = GodMode.terraform(gm_world, chain_r.id, "hills")
		app.world_map.refresh()
		var tr_b: Dictionary = GodMode.terraform(gm_world, chain_r.id, "mountain")
		app.world_map.refresh()
		if bool(tr_a.get("ok", false)) and bool(tr_b.get("ok", false)):
			await _wait_terrain_patch(view)
			await process_frame
			var ch_after: float = view.terrain.height_at(cc.x, cc.y)
			print("terrain refresh (chained edits on political layer): rid=", chain_r.id, " h ", snappedf(ch_before, 0.01), " -> ", snappedf(ch_after, 0.01), " patches=", view._terrain_patch_count - ch_p0)
			if view._terrain_patch_count < ch_p0 + 2:
				_fail("two chained edits did not run two terrain patches (%d)" % (view._terrain_patch_count - ch_p0))
			if ch_after <= ch_before + 0.05:
				_fail("chained terrain edits did not raise the 3D heightfield: %.2f -> %.2f" % [ch_before, ch_after])
			if view.terrain.current_layer != "political" or view._layer != "political":
				_fail("political layer tint was lost during the terrain refresh")
		else:
			_fail("chained terraform edits failed")
		app.set_layer("terrain")
		await process_frame
		if view.terrain.current_layer != "terrain":
			_fail("terrain layer did not return after the chained edits")
	# Carve River on a dry free district: a curve, a carved channel and a wider
	# water mesh appear in place.
	var dry_r: RegionState = null
	for r4: RegionState in gm_world.regions:
		if r4.land and r4.settlement_id < 0 and not r4.river:
			dry_r = r4
			break
	if dry_r == null:
		_fail("no dry free land district for the river carve test")
	else:
		var paths0: int = view.terrain.river_path_count()
		var tris0: int = view.terrain.river_triangle_count()
		var t_res4: Dictionary = GodMode.terraform(gm_world, dry_r.id, "river")
		if not bool(t_res4.get("ok", false)) or not dry_r.river:
			_fail("terraform river failed: " + str(t_res4.get("message", "")))
		else:
			app.world_map.refresh()
			await _wait_terrain_patch(view)
			await process_frame
			var dpts: PackedVector2Array = view.terrain.river_path_points(dry_r.id)
			var best_str: float = 0.0
			var best_drop: float = 0.0
			for pi2: int in range(dpts.size()):
				var dp: Vector2 = dpts[pi2]
				var ps: float = view.terrain.river_strength_at(dp.x, dp.y)
				if ps > best_str:
					best_str = ps
					best_drop = view.terrain.flat_height_at(dp.x, dp.y) - view.terrain.height_at(dp.x, dp.y)
			if dpts.size() < 2:
				_fail("Carve River did not add a 3D river curve for the district")
			if best_str <= 0.5 or best_drop <= 1.0:
				_fail("Carve River did not carve the channel (strength %.2f, drop %.2f)" % [best_str, best_drop])
			if view.terrain.river_path_count() <= paths0 or view.terrain.river_triangle_count() <= tris0:
				_fail("river water mesh did not grow after Carve River")
			if view.river_node == null or view.river_node.mesh == null:
				_fail("river water node is missing after Carve River")
			if view.terrain.river_path_count() != paths0 + 1:
				_fail("Carve River added %d river curves instead of 1" % (view.terrain.river_path_count() - paths0))
			print("terrain refresh (Carve River): rid=", dry_r.id, " strength=", snappedf(best_str, 0.01), " drop=", snappedf(best_drop, 0.01), " paths=", view.terrain.river_path_count(), " mesh_tris=", view.terrain.river_triangle_count())
	# A river district that holds a town keeps the town centre dry.
	if gm_world.settlements.size() > 0:
		var town_r2: RegionState = gm_world.region(gm_world.settlements[0].region_id)
		if town_r2 != null:
			var tc2: Vector2 = TerrainKit3D.base_center(town_r2)
			var tw_h0: float = view.terrain.height_at(tc2.x, tc2.y)
			var t_res5: Dictionary = GodMode.terraform(gm_world, town_r2.id, "river")
			if bool(t_res5.get("ok", false)):
				app.world_map.refresh()
				await _wait_terrain_patch(view)
				await process_frame
				var tw_h1: float = view.terrain.height_at(tc2.x, tc2.y)
				if absf(tw_h1 - tw_h0) > 0.02:
					_fail("river carved through the town centre (%.2f -> %.2f)" % [tw_h0, tw_h1])
				if view.terrain.river_strength_at(tc2.x, tc2.y) > 0.05:
					_fail("river channel mask is active on the town centre")
				print("town river keeps centre dry: rid=", town_r2.id, " h=", snappedf(tw_h1, 0.01))
	# A river carve and a flood removal patch must match a fresh full rebuild
	# exactly (checked on a fresh world so grown town radii do not interfere).
	var pw: WorldState = WorldGen.generate(424242, {"size": "small", "mode": "god"})
	var pts_terrain: TerrainKit3D = TerrainKit3D.new()
	pts_terrain.build(pw, "high")
	var p_dry: int = -1
	var p_river_free: int = -1
	var p_town: int = -1
	for p_rid: RegionState in pw.regions:
		if p_rid.land and p_rid.settlement_id < 0 and not p_rid.river and p_dry < 0:
			p_dry = p_rid.id
		if p_rid.land and p_rid.settlement_id < 0 and p_rid.river and p_river_free < 0:
			p_river_free = p_rid.id
		if p_rid.land and p_rid.settlement_id >= 0 and not p_rid.river and p_town < 0:
			p_town = p_rid.id
	if p_dry >= 0 and p_river_free >= 0:
		var pf_ok: bool = bool(GodMode.terraform(pw, p_dry, "river").get("ok", false))
		if pf_ok and pts_terrain.begin_patch([p_dry]):
			while not pts_terrain.step_patch(1 << 30):
				pass
		var pf_ok2: bool = bool(GodMode.terraform(pw, p_river_free, "make_bay").get("ok", false))
		if pf_ok2 and pts_terrain.begin_patch([p_river_free]):
			while not pts_terrain.step_patch(1 << 30):
				pass
		var pf_ok3: bool = false
		if p_town >= 0:
			pf_ok3 = bool(GodMode.terraform(pw, p_town, "river").get("ok", false))
			if pf_ok3 and pts_terrain.begin_patch([p_town]):
				while not pts_terrain.step_patch(1 << 30):
					pass
		var fresh_t: TerrainKit3D = TerrainKit3D.new()
		fresh_t.build(pw, "high")
		var max_dh: float = 0.0
		var max_dv: float = 0.0
		var max_dc: float = 0.0
		var max_dm: float = 0.0
		if fresh_t.heights.size() == pts_terrain.heights.size() and pts_terrain.verts.size() == fresh_t.verts.size():
			for i_c: int in range(fresh_t.heights.size()):
				max_dh = maxf(max_dh, absf(fresh_t.heights[i_c] - pts_terrain.heights[i_c]))
				max_dv = maxf(max_dv, fresh_t.verts[i_c].distance_to(pts_terrain.verts[i_c]))
				max_dc = maxf(max_dc, maxf(absf(fresh_t.biome_cols[i_c].r - pts_terrain.biome_cols[i_c].r), maxf(absf(fresh_t.biome_cols[i_c].g - pts_terrain.biome_cols[i_c].g), absf(fresh_t.biome_cols[i_c].b - pts_terrain.biome_cols[i_c].b))))
				max_dm = maxf(max_dm, absf(fresh_t.river_mask[i_c] - pts_terrain.river_mask[i_c]))
		else:
			max_dh = 999.0
		var max_dr: float = 0.0
		if fresh_t.river_mesh != null and pts_terrain.river_mesh != null:
			var fva: PackedVector3Array = fresh_t.river_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var rva: PackedVector3Array = pts_terrain.river_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			if fva.size() != rva.size():
				max_dr = 999.0
			else:
				for i_r: int in range(fva.size()):
					max_dr = maxf(max_dr, fva[i_r].distance_to(rva[i_r]))
		elif fresh_t.river_mesh != null or pts_terrain.river_mesh != null:
			max_dr = 999.0
		print("river patch vs fresh rebuild: max_h=", max_dh, " max_v=", max_dv, " max_c=", max_dc, " max_mask=", max_dm, " max_river_mesh=", max_dr)
		if not pf_ok or not pf_ok2 or (p_town >= 0 and not pf_ok3):
			_fail("river patch equivalence edits failed")
		if max_dh > 0.001 or max_dv > 0.001 or max_dc > 0.001 or max_dm > 0.001 or max_dr > 0.001:
			_fail("river patch refresh differs from a fresh full rebuild")
	else:
		_fail("no dry and river free districts for the river patch equivalence test")
	gm_world.settings["mode"] = mode_before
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


func _wait_terrain_patch(v: WorldView3D, max_frames: int = 600) -> int:
	var f: int = 0
	while f < max_frames:
		await process_frame
		if not v._terrain_patch_active and v._terrain_dirty_pending.is_empty() and not v._terrain_dirty_all_pending and v._settle_dirty.is_empty() and not v._veg_refresh_active:
			break
		f += 1
	return f


func _text_present(node: Node, needle: String) -> bool:
	if node is Label and (node as Label).text.contains(needle):
		return true
	if node is Button and (node as Button).text.contains(needle):
		return true
	for child: Node in node.get_children():
		if _text_present(child, needle):
			return true
	return false
