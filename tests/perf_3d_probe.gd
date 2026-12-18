extends SceneTree
## CPU benchmark for the 3D world pipeline. There is no GPU in the headless test
## environment, so this probe measures everything that runs on the CPU: terrain
## generation, merged settlement meshes, character kit builds, crowd updates,
## camera math, ground picking and overlay projection, plus scene complexity.
## Run: godot --headless --path . --script res://tests/perf_3d_probe.gd

const TEST_DIR: String = "user://test_perf3d_saves"
var app: WorldseedApp = null


func _initialize() -> void:
	_run.call_deferred()


func _p(key: String, value: Variant) -> void:
	print("PERF ", key, "=", value)


func _wait_built(max_frames: int = 3000) -> int:
	var f: int = 0
	var v: WorldView3D = app.world_map.view3d
	while f < max_frames:
		if v != null and v._built:
			return f
		await process_frame
		f += 1
	return -1


func _run() -> void:
	GameData.load_all(true)
	var dir_g: String = ProjectSettings.globalize_path(TEST_DIR)
	DirAccess.make_dir_recursive_absolute(dir_g)
	for fn: String in DirAccess.get_files_at(dir_g):
		DirAccess.remove_absolute(dir_g.path_join(fn))
	SaveManager.configure_for_tests(TEST_DIR)
	app = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	var view: WorldView3D = app.world_map.view3d
	var f_title: int = await _wait_built()
	_p("title_build_frames", f_title)
	# Terrain kit timings per quality on the standard showcase world.
	for q: String in ["high", "medium", "low"]:
		var t0: int = Time.get_ticks_usec()
		var tk: TerrainKit3D = TerrainKit3D.new()
		tk.build(app.showcase, q)
		var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		_p("terrain_standard_" + q + "_ms", snappedf(ms, 0.1))
		_p("terrain_standard_" + q + "_tris", tk.triangle_count())
		_p("terrain_standard_" + q + "_verts", tk.surface_vertex_count())
	# Start a large world.
	app.speed = 0
	var t_start: int = Time.get_ticks_msec()
	app.start_new_world(777001, {"size": "large", "mode": "observer"})
	_p("generate_large_ms", Time.get_ticks_msec() - t_start)
	await process_frame
	await process_frame
	view = app.world_map.view3d
	var t_b0: int = Time.get_ticks_msec()
	var fb: int = await _wait_built()
	_p("large_build_wall_ms", Time.get_ticks_msec() - t_b0)
	_p("large_build_frames", fb)
	_p("large_build_stats", view.stats())
	var world: WorldState = app.world
	# Advance 60 years of real simulation.
	var t_sim: int = Time.get_ticks_usec()
	for _m: int in range(60 * 12):
		Simulation.advance_month(world)
	_p("sim_60y_large_ms", snappedf(float(Time.get_ticks_usec() - t_sim) / 1000.0, 0.1))
	var pop: float = 0.0
	for s: SettlementState in world.settlements:
		pop += s.population
	_p("after_60y_year", world.year)
	_p("after_60y_settlements", world.settlements.size())
	_p("after_60y_population", int(round(pop)))
	_p("after_60y_armies", world.armies.size())
	# Let the 3D view catch up with the grown world.
	var t_sync: int = Time.get_ticks_usec()
	app.world_map.refresh()
	var wf: int = 0
	while wf < 400:
		await process_frame
		if view._settle_dirty.is_empty() and not view._pending_char_rebuild:
			break
		wf += 1
	_p("resync_after_60y_wall_ms", snappedf(float(Time.get_ticks_usec() - t_sync) / 1000.0, 0.1))
	_p("resync_frames", wf)
	_p("grown_stats", view.stats())
	# Direct component timings on the grown world.
	var tk_hi: TerrainKit3D = TerrainKit3D.new()
	tk_hi.begin_build(world, "high")
	var t_t: int = Time.get_ticks_usec()
	while not tk_hi.step_heights(1 << 30):
		pass
	var t_lh2: int = Time.get_ticks_usec()
	while not tk_hi.step_flatten(1 << 30):
		pass
	var t_lf2: int = Time.get_ticks_usec()
	while not tk_hi.step_rivers(1 << 30):
		pass
	var t_lr2: int = Time.get_ticks_usec()
	while not tk_hi.step_vertices(1 << 30):
		pass
	var t_lv2: int = Time.get_ticks_usec()
	tk_hi.finish_mesh()
	_p("terrain_large_high_ms", snappedf(float(Time.get_ticks_usec() - t_t) / 1000.0, 0.1))
	_p("terrain_large_high_heights_ms", snappedf(float(t_lh2 - t_t) / 1000.0, 0.1))
	_p("terrain_large_high_flatten_ms", snappedf(float(t_lf2 - t_lh2) / 1000.0, 0.1))
	_p("terrain_large_high_rivers_ms", snappedf(float(t_lr2 - t_lf2) / 1000.0, 0.1))
	_p("terrain_large_high_vertices_ms", snappedf(float(t_lv2 - t_lr2) / 1000.0, 0.1))
	_p("terrain_large_high_finish_ms", snappedf(float(Time.get_ticks_usec() - t_lv2) / 1000.0, 0.1))
	_p("terrain_large_high_tris", tk_hi.triangle_count())
	_p("terrain_large_high_verts", tk_hi.surface_vertex_count())
	for q2: String in ["medium", "low"]:
		var tk_x: TerrainKit3D = TerrainKit3D.new()
		t_t = Time.get_ticks_usec()
		tk_x.build(world, q2)
		_p("terrain_large_" + q2 + "_ms", snappedf(float(Time.get_ticks_usec() - t_t) / 1000.0, 0.1))
		_p("terrain_large_" + q2 + "_tris", tk_x.triangle_count())
	# Settlement mesh build costs.
	var total_ms: float = 0.0
	var max_ms: float = 0.0
	var total_tris: int = 0
	var total_fp: int = 0
	var built_n: int = 0
	app.world_map._prepare_stats()
	for s2: SettlementState in world.settlements:
		var feat: Dictionary = app.world_map._settle_feat.get(s2.id, {})
		if feat.is_empty():
			continue
		var t_s: int = Time.get_ticks_usec()
		var res: Dictionary = BuildingKit3D.build_settlement(world, s2, feat, tk_hi, "high")
		var ms_s: float = float(Time.get_ticks_usec() - t_s) / 1000.0
		total_ms += ms_s
		max_ms = maxf(max_ms, ms_s)
		total_tris += int(res.get("triangles", 0))
		total_fp += (res.get("footprints", []) as Array).size()
		built_n += 1
	_p("settlements_built", built_n)
	_p("settlement_build_total_ms", snappedf(total_ms, 0.1))
	_p("settlement_build_max_ms", snappedf(max_ms, 0.1))
	_p("settlement_tris_total", total_tris)
	_p("settlement_footprints_total", total_fp)
	# God Mode terrain edit: one district refreshed in place (4.2 ms slices).
	var mode_was: String = str(world.settings.get("mode", "observer"))
	world.settings["mode"] = "god"
	var patch_rid: int = -1
	var patch_any: int = -1
	var patch_near_town: int = -1
	for pr: RegionState in world.regions:
		if pr.land and pr.settlement_id < 0:
			if patch_any < 0:
				patch_any = pr.id
			for nid: int in pr.neighbors:
				var pn: RegionState = world.region(nid)
				if pn != null and pn.settlement_id >= 0:
					patch_near_town = pr.id
					break
			if patch_near_town >= 0:
				break
	patch_rid = patch_near_town if patch_near_town >= 0 else patch_any
	if patch_rid >= 0:
		var p_edit: Dictionary = GodMode.terraform(world, patch_rid, "make_bay")
		var t_pb: int = Time.get_ticks_usec()
		var p_begin_ok: bool = bool(p_edit.get("ok", false)) and tk_hi.begin_patch([patch_rid])
		_p("terrain_patch_begin_ms", snappedf(float(Time.get_ticks_usec() - t_pb) / 1000.0, 0.1))
		if p_begin_ok:
			var t_patch: int = Time.get_ticks_usec()
			var patch_slices: int = 0
			var patch_max_slice: float = 0.0
			while true:
				var ts: int = Time.get_ticks_usec()
				var p_done: bool = tk_hi.step_patch(4200)
				patch_max_slice = maxf(patch_max_slice, float(Time.get_ticks_usec() - ts) / 1000.0)
				patch_slices += 1
				if p_done:
					break
			_p("terrain_patch_total_ms", snappedf(float(Time.get_ticks_usec() - t_patch) / 1000.0, 1))
			_p("terrain_patch_slices", patch_slices)
			_p("terrain_patch_max_slice_ms", snappedf(patch_max_slice, 2))
			_p("terrain_patch_vertex_cells", (tk_hi._p_gx1 - tk_hi._p_gx0 + 1) * (tk_hi._p_gy1 - tk_hi._p_gy0 + 1))
			_p("terrain_patch_height_cells", (tk_hi._p_hgx1 - tk_hi._p_hgx0 + 1) * (tk_hi._p_hgy1 - tk_hi._p_hgy0 + 1))
			_p("terrain_patch_touched_settlements", tk_hi.patch_settlement_ids().size())
			_p("terrain_patch_total_cells", tk_hi.cols * tk_hi.rows)
	# Carve River edit: adds one river curve and carves its channel in place.
	var riv_rid: int = -1
	for rv: RegionState in world.regions:
		if rv.land and rv.settlement_id < 0 and not rv.river:
			riv_rid = rv.id
			break
	if riv_rid >= 0:
		var r_edit: Dictionary = GodMode.terraform(world, riv_rid, "river")
		var t_rb: int = Time.get_ticks_usec()
		var r_begin_ok: bool = bool(r_edit.get("ok", false)) and tk_hi.begin_patch([riv_rid])
		_p("river_patch_begin_ms", snappedf(float(Time.get_ticks_usec() - t_rb) / 1000.0, 0.1))
		if r_begin_ok:
			var t_rp: int = Time.get_ticks_usec()
			var r_slices: int = 0
			var r_max_slice: float = 0.0
			while true:
				var trs: int = Time.get_ticks_usec()
				var r_done: bool = tk_hi.step_patch(4200)
				r_max_slice = maxf(r_max_slice, float(Time.get_ticks_usec() - trs) / 1000.0)
				r_slices += 1
				if r_done:
					break
			_p("river_patch_total_ms", snappedf(float(Time.get_ticks_usec() - t_rp) / 1000.0, 1))
			_p("river_patch_slices", r_slices)
			_p("river_patch_max_slice_ms", snappedf(r_max_slice, 2))
			_p("river_districts_after_edit", tk_hi.river_path_count())
			_p("river_mesh_tris_after_edit", tk_hi.river_triangle_count())
	var river_cells: int = 0
	for rm_v: float in tk_hi.river_mask:
		if rm_v > 0.01:
			river_cells += 1
	_p("river_districts", tk_hi.river_path_count())
	_p("river_mesh_tris", tk_hi.river_triangle_count())
	_p("river_carve_cells", river_cells)
	_p("river_total_cells", tk_hi.cols * tk_hi.rows)
	world.settings["mode"] = mode_was
	world.take_terrain_edits()
	# Character kit build costs.
	var t_ck: int = Time.get_ticks_usec()
	var char_tris: int = 0
	for variant: String in CharacterKit3D.VARIANTS:
		var mesh: ArrayMesh = CharacterKit3D.build_variant(variant)
		if mesh != null and mesh.get_surface_count() > 0:
			var arr: Array = mesh.surface_get_arrays(0)
			var idx_v: Variant = arr[Mesh.ARRAY_INDEX]
			if idx_v == null:
				var v_arr: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				char_tris += v_arr.size() / 3
			else:
				var idx_arr: PackedInt32Array = idx_v
				char_tris += idx_arr.size() / 3
	_p("character_kit_8_variants_ms", snappedf(float(Time.get_ticks_usec() - t_ck) / 1000.0, 0.1))
	_p("character_kit_tris_per_crowd_copy", char_tris)
	var fake_palettes: Array = []
	for i: int in range(512):
		fake_palettes.append([Color(0.9, 0.75, 0.6), Color(0.4, 0.5, 0.3), Color(0.3, 0.3, 0.25), Color(0.2, 0.14, 0.1), Color(0.6, 0.5, 0.3), Color(0.15, 0.12, 0.1), Color(0.9, 0.88, 0.8), Color(0.8, 0.7, 0.4)])
	var t_pal: int = Time.get_ticks_usec()
	var _ptex: ImageTexture = CharacterKit3D.build_palette_texture(fake_palettes)
	_p("palette_texture_512_ms", snappedf(float(Time.get_ticks_usec() - t_pal) / 1000.0, 0.2))
	var t_app: int = Time.get_ticks_usec()
	var cit_n: int = 0
	for s3: SettlementState in world.settlements:
		var r_s: RegionState = world.region(s3.region_id)
		var civ: CivilizationState = world.civ(s3.civ_id)
		if s3.citizens is Array:
			for c_v: Variant in s3.citizens:
				if typeof(c_v) == TYPE_DICTIONARY:
					CharacterKit3D.appearance(c_v as Dictionary, civ, r_s)
					cit_n += 1
	_p("citizens_appearance_n", cit_n)
	_p("citizens_appearance_ms", snappedf(float(Time.get_ticks_usec() - t_app) / 1000.0, 0.1))
	# Per-frame CPU cost on the live grown view.
	view._ensure_cam()
	var n_iters: int = 200
	var t_u: int = Time.get_ticks_usec()
	for _i: int in range(n_iters):
		view._update_characters(1.0 / 60.0)
	var chars_ms: float = float(Time.get_ticks_usec() - t_u) / 1000.0 / float(n_iters)
	_p("frame_chars_update_ms", snappedf(chars_ms, 0.004))
	_p("frame_chars_count", view._chars.size())
	t_u = Time.get_ticks_usec()
	for _i2: int in range(n_iters):
		view._ensure_cam()
	_p("frame_ensure_cam_ms", snappedf(float(Time.get_ticks_usec() - t_u) / 1000.0 / float(n_iters), 0.004))
	t_u = Time.get_ticks_usec()
	for _i3: int in range(n_iters):
		view._update_marker()
	_p("frame_marker_ms", snappedf(float(Time.get_ticks_usec() - t_u) / 1000.0 / float(n_iters), 0.004))
	# Overlay projection load: one region projection per region (labels/military/selection passes).
	t_u = Time.get_ticks_usec()
	for r: RegionState in world.regions:
		var bc: Vector2 = app.world_map._base_center(r)
		view.project_map(bc.x, bc.y, 0.0)
	_p("overlay_all_regions_project_ms", snappedf(float(Time.get_ticks_usec() - t_u) / 1000.0, 0.02))
	t_u = Time.get_ticks_usec()
	for _i4: int in range(50):
		view.citizen_at_screen(Vector2(600.0, 500.0))
	_p("citizen_pick_ms", snappedf(float(Time.get_ticks_usec() - t_u) / 1000.0 / 50.0, 0.004))
	t_u = Time.get_ticks_usec()
	for _i5: int in range(50):
		view.building_at_screen(Vector2(600.0, 500.0))
	_p("building_pick_ms", snappedf(float(Time.get_ticks_usec() - t_u) / 1000.0 / 50.0, 0.004))
	# Scene complexity (draw batch estimate).
	var veg_batches: int = view.veg_root.get_child_count()
	var settle_nodes: int = view.settle_root.get_child_count()
	var char_nodes: int = 0
	for cn: Node in view.char_root.get_children():
		if cn is MultiMeshInstance3D:
			char_nodes += 1
	var fx_n: int = view.fx_root.get_child_count()
	_p("batches_terrain", 1)
	_p("batches_water", 1)
	_p("batches_vegetation_multimesh_chunks", veg_batches)
	_p("batches_settlement_meshes_and_mills", settle_nodes)
	_p("batches_character_variants", char_nodes)
	_p("batches_smoke_particles", fx_n)
	_p("batches_estimated_total", 1 + 1 + veg_batches + settle_nodes + char_nodes + fx_n + 1)
	_p("stats_grown", view.stats())
	# Staged vegetation refresh, as run after a terrain edit refreshes ground
	# (3.5 ms budget per frame, stepped from _process).
	view._start_vegetation_refresh()
	if view._veg_refresh_active:
		var t_v: int = Time.get_ticks_usec()
		var veg_slices: int = 0
		var veg_max_slice: float = 0.0
		while view._veg_refresh_active:
			var tv0: int = Time.get_ticks_usec()
			var v_done: bool = view._step_vegetation(3500)
			veg_max_slice = maxf(veg_max_slice, float(Time.get_ticks_usec() - tv0) / 1000.0)
			veg_slices += 1
			if v_done:
				break
		_p("vegetation_refresh_total_ms", snappedf(float(Time.get_ticks_usec() - t_v) / 1000.0, 1))
		_p("vegetation_refresh_slices", veg_slices)
		_p("vegetation_refresh_max_slice_ms", snappedf(veg_max_slice, 2))
		_p("vegetation_refresh_instances", int(view.stats().get("vegetation_instances", 0)))
	quit(0)
