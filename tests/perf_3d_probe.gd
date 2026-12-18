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
	var t_t: int = Time.get_ticks_usec()
	tk_hi.build(world, "high")
	_p("terrain_large_high_ms", snappedf(float(Time.get_ticks_usec() - t_t) / 1000.0, 0.1))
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
	quit(0)
