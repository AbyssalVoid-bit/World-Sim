class_name WorldView3D
extends SubViewportContainer
## Real 3D renderer for WORLDSEED. Owns a SubViewport shown behind the WorldMap
## overlay: a lit terrain mesh built from region data, animated water, instanced
## forests and ground cover, merged architecture per settlement, animated crowds
## with individual clothing, Great Work monuments, a perspective orbit camera
## driven by WorldMap's pan / zoom contract, screen picking and adaptive quality.
##
## World coordinates: 1 map pixel = 1 metre. X = map x - map_w/2, Z = map y -
## map_h/2, Y = height. Camera projection is computed with plain math so the
## overlay, picking and headless tests all share the same camera.

const SHADER_LIT: String = "res://scripts/world3d/shaders/world_lit.gdshader"
const SHADER_TERRAIN: String = "res://scripts/world3d/shaders/terrain.gdshader"
const SHADER_WATER: String = "res://scripts/world3d/shaders/water.gdshader"
const SHADER_CHAR: String = "res://scripts/world3d/shaders/character.gdshader"

const FOV_DEG: float = 36.0
const NEAR_PLANE: float = 1.0
const FAR_PLANE: float = 3600.0
const CHUNK_PX: float = 200.0
## Trees closer than this to the camera use the full mesh; farther trees swap
## to the low-detail tree mesh (NatureKit3D.tree_lod_mesh) in the same chunk.
const TREE_LOD_DIST: float = 320.0

var host_map: WorldMap = null
var world: WorldState = null

var viewport: SubViewport = null
var camera: Camera3D = null
var world_root: Node3D = null
var terrain_node: MeshInstance3D = null
var water_node: MeshInstance3D = null
var river_node: MeshInstance3D = null
var veg_root: Node3D = null
var settle_root: Node3D = null
var char_root: Node3D = null
var fx_root: Node3D = null
var marker_node: MeshInstance3D = null
var marker_mat: StandardMaterial3D = null

var sun: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var env_node: WorldEnvironment = null
var environment: Environment = null
var sky_mat: ProceduralSkyMaterial = null

var terrain: TerrainKit3D = null
var terrain_ready: bool = false
var noise_tex: ImageTexture = null
var soft_dot_tex: ImageTexture = null

# Settings.
var quality: String = "high"
var shadows_enabled: bool = true
var foliage_density: float = 1.0
var render_scale: float = 1.0
var rich_people: bool = true
var auto_performance: bool = true
var show_citizens: bool = true
var show_weather: bool = true
var reduced_motion: bool = false
var _preset_low: bool = false

# Materials.
var mat_terrain: ShaderMaterial = null
var mat_water: ShaderMaterial = null
var mat_river: ShaderMaterial = null
var mat_world: ShaderMaterial = null
var mat_veg: ShaderMaterial = null
var mat_grass: ShaderMaterial = null
var mat_char_base: ShaderMaterial = null
var _char_mats: Dictionary = {}
var _char_meshes: Dictionary = {}

# Camera state.
var yaw: float = 0.0
var pitch_bias: float = 0.0
var map_w: float = 1.0
var map_h: float = 1.0
var _cam_xf: Transform3D = Transform3D.IDENTITY
var _proj: Projection = Projection.IDENTITY
var _view_sz: Vector2 = Vector2(1440, 900)
var _c_pan: Vector2 = Vector2(99999, 99999)
var _c_zoom: float = -1.0
var _c_vc: Vector2 = Vector2(-9999, -9999)
var _c_size: Vector2 = Vector2.ZERO
var _c_fit: float = -1.0
var _c_terrain_id: int = 0
var _c_yaw: float = 999.0
var _c_pb: float = 999.0
var _cam_dist: float = 500.0
var _cam_pitch: float = 0.9
var _cam_t_map: Vector2 = Vector2.ZERO

# Build / runtime state.
var _active: bool = false
var _built: bool = false
var _build_token: int = 0
var _cleanup_pending: bool = false
var _settle_nodes: Dictionary = {}
var _settle_anchors: Dictionary = {}
var _settle_dirty: Array[int] = []
var _settle_sigs: Dictionary = {}
var _char_sig: String = ""
var _chars: Array[Dictionary] = []
var _char_day_phase: float = 0.0
var _char_period_idx: int = -1
## One MultiMesh per (body shape, head preset) bucket; states keep the bucket
## index in "mm_bucket". _char_variant_counts always counts the 8 body shapes.
var _char_mms: Array[MultiMesh] = []
var _char_variant_counts: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
var _char_nodes: Array[MultiMeshInstance3D] = []
var _palette_tex: ImageTexture = null
var _flags: Array = []
var _time: float = 0.0
var _anim_speed: float = 1.0
var _sel_pulse: float = 0.0
var _pending_char_rebuild: bool = false
var _last_char_quality_low: bool = false
var _layer: String = "terrain"

# In-place terrain refresh for God Mode edits (staged from _process).
var _terrain_rev_seen: int = -1
var _disaster_fx_timer: float = 0.0
var _disaster_fx_sig: String = ""
var _terrain_patch_active: bool = false
var _terrain_dirty_pending: Array[int] = []
var _terrain_dirty_all_pending: bool = false
var _terrain_touched_settle: Array[int] = []
var _terrain_patch_count: int = 0

# Staged vegetation refresh (terrain edit or foliage density change).
var _veg_refresh_active: bool = false
var _veg_ref_token: int = 0
var _veg_ref_stage: int = 0
var _veg_ref_i: int = 0
var _veg_ref_build_i: int = 0
var _veg_ref_density: float = 1.0
var _veg_ref_zones: Array = []
var _veg_tree_buckets: Dictionary = {}
var _veg_tree_lod_buckets: Dictionary = {}
var _veg_bush_buckets: Dictionary = {}
var _veg_rock_buckets: Dictionary = {}
var _veg_grass_buckets: Dictionary = {}
var _veg_flower_buckets: Dictionary = {}
var _veg_ref_build_list: Array = []
var _veg_ref_tree_cache: Dictionary = {}
var _veg_ref_lod_cache: Dictionary = {}
var _veg_ref_grass_mesh: ArrayMesh = null
var _veg_ref_flower_meshes: Array = []

# Adaptive performance.
var _gov_accum: float = 0.0
var _gov_frames: int = 0
var _gov_slow_streak: int = 0
var _gov_fast_streak: int = 0
var _dyn_scale: float = 1.0
var _dyn_shadows_off: bool = false


func _ready() -> void:
	stretch = true
	stretch_shrink = 1
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	_setup_viewport()
	noise_tex = TerrainKit3D.make_noise_texture(128)
	soft_dot_tex = _make_soft_dot_texture()
	_setup_materials()


func _exit_tree() -> void:
	# Do not leave a stale camera behind when the overlay is rebuilt.
	_build_token += 1


func _setup_viewport() -> void:
	viewport = SubViewport.new()
	viewport.name = "View"
	viewport.size = Vector2i(1440, 900)
	viewport.own_world_3d = true
	viewport.transparent_bg = false
	viewport.handle_input_locally = false
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.scaling_3d_scale = 1.0
	add_child(viewport)
	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	viewport.add_child(world_root)
	# Camera.
	camera = Camera3D.new()
	camera.name = "WorldCamera"
	camera.fov = FOV_DEG
	camera.near = NEAR_PLANE
	camera.far = FAR_PLANE
	camera.current = true
	viewport.add_child(camera)
	# Lighting.
	_setup_environment()
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-47.0, -36.0, 0.0)
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 1.22
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 380.0
	sun.directional_shadow_split_1 = 0.28
	sun.shadow_bias = 0.07
	sun.shadow_normal_bias = 1.4
	sun.shadow_blur = 1.3
	sun.shadow_opacity = 0.86
	sun.directional_shadow_fade_start = 0.82
	viewport.add_child(sun)
	fill_light = DirectionalLight3D.new()
	fill_light.name = "SkyFill"
	fill_light.rotation_degrees = Vector3(-32.0, 142.0, 0.0)
	fill_light.light_color = Color(0.6, 0.71, 0.88)
	fill_light.light_energy = 0.34
	fill_light.shadow_enabled = false
	viewport.add_child(fill_light)
	# Groups for dynamic content.
	veg_root = Node3D.new()
	veg_root.name = "Vegetation"
	world_root.add_child(veg_root)
	settle_root = Node3D.new()
	settle_root.name = "Settlements"
	world_root.add_child(settle_root)
	char_root = Node3D.new()
	char_root.name = "People"
	world_root.add_child(char_root)
	fx_root = Node3D.new()
	fx_root.name = "Effects"
	world_root.add_child(fx_root)
	# Selection marker ring.
	marker_mat = StandardMaterial3D.new()
	marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker_mat.albedo_color = Color(1.0, 0.84, 0.48, 0.92)
	marker_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	marker_mat.no_depth_test = false
	marker_node = MeshInstance3D.new()
	marker_node.name = "SelectionRing"
	marker_node.mesh = _make_ring_mesh(1.0, 0.82, 36)
	marker_node.material_override = marker_mat
	marker_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker_node.visible = false
	world_root.add_child(marker_node)


func _setup_environment() -> void:
	environment = Environment.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.30, 0.50, 0.72)
	sky_mat.sky_horizon_color = Color(0.80, 0.82, 0.78)
	sky_mat.sky_curve = 0.14
	sky_mat.sky_energy_multiplier = 1.0
	sky_mat.ground_bottom_color = Color(0.2, 0.24, 0.25)
	sky_mat.ground_horizon_color = Color(0.72, 0.74, 0.7)
	sky_mat.ground_curve = 0.06
	sky_mat.sun_angle_max = 14.0
	sky_mat.sun_curve = 0.18
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.9
	environment.ambient_light_sky_contribution = 1.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.02
	environment.tonemap_white = 1.25
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color(0.72, 0.79, 0.84)
	environment.fog_light_energy = 0.9
	environment.fog_density = 0.85
	environment.fog_depth_begin = 360.0
	environment.fog_depth_end = 1650.0
	environment.fog_depth_curve = 1.25
	environment.fog_aerial_perspective = 0.3
	environment.fog_sky_affect = 0.2
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 1.15
	environment.glow_strength = 0.85
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.0
	environment.adjustment_contrast = 1.05
	environment.adjustment_saturation = 1.08
	env_node = WorldEnvironment.new()
	env_node.name = "Environment"
	env_node.environment = environment
	viewport.add_child(env_node)


## Shared setup for the sea and river water materials so both follow the
## same motion and sparkle state.
func _make_water_material(is_river: bool) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(SHADER_WATER)
	m.set_shader_parameter("noise_tex", noise_tex)
	m.set_shader_parameter("time_scale", 1.0)
	if is_river:
		m.set_shader_parameter("wave_height", 0.035)
		m.set_shader_parameter("alpha", 0.9)
		m.set_shader_parameter("sparkle", 0.3)
		m.set_shader_parameter("deep_color", Color(0.05, 0.23, 0.30))
		m.set_shader_parameter("shallow_color", Color(0.20, 0.53, 0.57))
	else:
		m.set_shader_parameter("wave_height", 0.3)
		m.set_shader_parameter("alpha", 0.86)
		m.set_shader_parameter("sparkle", 0.55)
	return m


func _set_water_time(scale_v: float) -> void:
	if mat_water != null:
		mat_water.set_shader_parameter("time_scale", scale_v)
	if mat_river != null:
		mat_river.set_shader_parameter("time_scale", scale_v)


func _set_water_sparkle(layer: String) -> void:
	var dim: float = 1.0 if layer == "terrain" or layer == "political" else 0.545
	if mat_water != null:
		mat_water.set_shader_parameter("sparkle", 0.55 * dim)
	if mat_river != null:
		mat_river.set_shader_parameter("sparkle", 0.3 * dim)


func _setup_materials() -> void:
	mat_terrain = ShaderMaterial.new()
	mat_terrain.shader = load(SHADER_TERRAIN)
	mat_terrain.set_shader_parameter("detail_tex", noise_tex)
	mat_terrain.set_shader_parameter("detail_strength", 0.6)
	mat_terrain.set_shader_parameter("snow_line", 0.0)
	mat_water = _make_water_material(false)
	mat_river = _make_water_material(true)
	mat_world = ShaderMaterial.new()
	mat_world.shader = load(SHADER_LIT)
	mat_world.set_shader_parameter("wind_strength", 0.0)
	mat_world.set_shader_parameter("glow_strength", 1.2)
	mat_world.set_shader_parameter("roughness", 0.84)
	mat_world.set_shader_parameter("specular_amt", 0.22)
	mat_world.set_shader_parameter("tint_variation", 0.0)
	mat_veg = ShaderMaterial.new()
	mat_veg.shader = load(SHADER_LIT)
	mat_veg.set_shader_parameter("wind_strength", 0.075)
	mat_veg.set_shader_parameter("wind_speed", 1.0)
	mat_veg.set_shader_parameter("glow_strength", 0.0)
	mat_veg.set_shader_parameter("roughness", 0.9)
	mat_veg.set_shader_parameter("specular_amt", 0.12)
	mat_veg.set_shader_parameter("tint_variation", 0.85)
	mat_grass = ShaderMaterial.new()
	mat_grass.shader = load(SHADER_LIT)
	mat_grass.set_shader_parameter("wind_strength", 0.11)
	mat_grass.set_shader_parameter("wind_speed", 1.5)
	mat_grass.set_shader_parameter("glow_strength", 0.0)
	mat_grass.set_shader_parameter("roughness", 0.92)
	mat_grass.set_shader_parameter("specular_amt", 0.06)
	mat_grass.set_shader_parameter("tint_variation", 0.8)
	mat_char_base = ShaderMaterial.new()
	mat_char_base.shader = load(SHADER_CHAR)


func _make_soft_dot_texture() -> ImageTexture:
	var n: int = 32
	var img: Image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var dx: float = (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var dy: float = (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var r: float = clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, r * r))
	return ImageTexture.create_from_image(img)


func _make_ring_mesh(outer: float, inner: float, segs: int) -> ArrayMesh:
	var k: MeshKit3D = MeshKit3D.new(false)
	for i: int in range(segs):
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var p0o: Vector3 = Vector3(cos(a0) * outer, 0.0, sin(a0) * outer)
		var p1o: Vector3 = Vector3(cos(a1) * outer, 0.0, sin(a1) * outer)
		var p0i: Vector3 = Vector3(cos(a0) * inner, 0.0, sin(a0) * inner)
		var p1i: Vector3 = Vector3(cos(a1) * inner, 0.0, sin(a1) * inner)
		# Top face (+Y) winding.
		k.quad(p0o, p1o, p1i, p0i, Color(1, 1, 1), 0.0)
		k.quad(p0i, p1i, p1o, p0o, Color(1, 1, 1), 0.0)
	return k.commit()


# --------------------------------------------------------------- SETTINGS --

func apply_settings(settings: Dictionary) -> void:
	show_citizens = bool(settings.get("show_citizens", true))
	show_weather = bool(settings.get("show_weather", true))
	reduced_motion = bool(settings.get("reduced_motion", false))
	var q: String = str(settings.get("graphics_quality", "high"))
	if not q in ["low", "medium", "high", "custom"]:
		q = "high"
	if q == "custom":
		quality = "custom"
		shadows_enabled = bool(settings.get("shadows", true))
		foliage_density = clampf(float(settings.get("foliage_density", 1.0)), 0.2, 1.0)
		render_scale = clampf(float(settings.get("render_scale", 1.0)), 0.55, 1.0)
		rich_people = bool(settings.get("rich_people", true))
		auto_performance = bool(settings.get("auto_performance", true))
		_preset_low = false
	else:
		quality = q
		_preset_low = q == "low"
		shadows_enabled = q != "low"
		foliage_density = 1.0 if q == "high" else (0.72 if q == "medium" else 0.42)
		render_scale = 1.0 if q == "high" else (0.9 if q == "medium" else 0.78)
		rich_people = q != "low"
		auto_performance = bool(settings.get("auto_performance", true))
	_dyn_scale = 1.0
	_dyn_shadows_off = false
	_apply_quality_now()
	if _active and _built:
		# Foliage density and character extras depend on quality: rebuild lazily.
		if veg_root != null and int(veg_root.get_meta("density_key", -1)) != int(round(foliage_density * 100.0)):
			_start_vegetation_refresh()
		if _last_char_quality_low != (quality == "low" or not rich_people):
			_pending_char_rebuild = true


func _apply_quality_now() -> void:
	if viewport == null:
		return
	var low: bool = quality == "low"
	# FXAA is not available in the Compatibility renderer, so edges stay crisp and
	# quality comes from MSAA-free render scale and resolution instead.
	# Directional sun shadows use the directional shadow atlas, sized per preset.
	var sh_size: int = 2048 if (quality == "high" or (quality == "custom" and shadows_enabled)) else (1024 if quality == "medium" else 512)
	RenderingServer.directional_shadow_atlas_set_size(sh_size, false)
	if char_root != null:
		char_root.visible = show_citizens
	if environment != null:
		environment.fog_enabled = not low
		environment.glow_enabled = quality == "high" and not low
		environment.fog_depth_end = 1650.0 if not low else 1200.0
	if sun != null:
		sun.shadow_enabled = shadows_enabled and not _dyn_shadows_off
		sun.directional_shadow_max_distance = 420.0 if quality == "high" else 260.0
	var scale_f: float = render_scale * _dyn_scale
	viewport.scaling_3d_scale = clampf(scale_f, 0.5, 1.0)
	_set_water_time(0.0 if reduced_motion else 1.0 * _anim_speed)
	if mat_veg != null:
		mat_veg.set_shader_parameter("wind_speed", 0.0 if reduced_motion else 1.0)
		mat_veg.set_shader_parameter("wind_strength", 0.0 if reduced_motion else 0.075)
	if mat_grass != null:
		mat_grass.set_shader_parameter("wind_speed", 0.0 if reduced_motion else 1.5)
		mat_grass.set_shader_parameter("wind_strength", 0.0 if reduced_motion else 0.11)
	_apply_veg_quality()
	_apply_smoke_flags()


## Turns chimney and forge smoke on or off at once (Reduced motion, Low).
func _apply_smoke_flags() -> void:
	if fx_root == null:
		return
	var on: bool = not reduced_motion and quality != "low"
	for n: Node in fx_root.get_children():
		var p: CPUParticles3D = n as CPUParticles3D
		if p != null:
			p.emitting = on
			p.visible = on


func _tree_lod_end() -> float:
	return 1500.0 if quality in ["high", "custom"] else (1100.0 if quality == "medium" else 750.0)


func _small_end() -> float:
	return 360.0 if quality in ["high", "custom"] else (300.0 if quality == "medium" else 230.0)


func _apply_veg_quality() -> void:
	if veg_root == null:
		return
	var q_high: bool = quality in ["high", "custom"]
	var sh_on: bool = shadows_enabled and not _dyn_shadows_off
	for n: Node in veg_root.get_children():
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi == null:
			continue
		var is_grass: bool = bool(mmi.get_meta("grass", false))
		var is_tree: bool = bool(mmi.get_meta("tree", false))
		var is_lod: bool = bool(mmi.get_meta("tree_lod", false))
		var is_small: bool = bool(mmi.get_meta("small", false))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (sh_on and is_tree) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_grass:
			mmi.visibility_range_end = 150.0 if q_high else (110.0 if quality == "medium" else 70.0)
		elif is_tree:
			mmi.visibility_range_end = TREE_LOD_DIST
		elif is_lod:
			mmi.visibility_range_end = _tree_lod_end()
		elif is_small:
			mmi.visibility_range_end = _small_end()


func rotate_yaw(delta: float) -> void:
	yaw = wrapf(yaw + delta, -PI, PI)


func tilt_pitch(delta: float) -> void:
	pitch_bias = clampf(pitch_bias + delta, deg_to_rad(-16.0), deg_to_rad(20.0))


# ----------------------------------------------------------------- CAMERA --

func is_active() -> bool:
	return _active and world != null and terrain != null


func is_terrain_ready() -> bool:
	return terrain_ready


func _map_origin() -> Vector3:
	return Vector3(-map_w * 0.5, 0.0, -map_h * 0.5)


func map_to_world(mx: float, my: float, y_off: float = 0.0) -> Vector3:
	var o: Vector3 = _map_origin()
	var h: float = 0.0
	if terrain != null and terrain_ready:
		h = terrain.height_at(clampf(mx, 0.0, map_w), clampf(my, 0.0, map_h))
	return Vector3(o.x + mx, h + y_off, o.z + my)


func _cam_state_for(pan: Vector2, zoom_v: float, vc: Vector2, vsz: Vector2, fit_z: float) -> Dictionary:
	var safe_zoom: float = maxf(zoom_v, 0.0001)
	var t_map: Vector2 = (vc - pan) / safe_zoom
	var th: float = 0.0
	if terrain != null and terrain_ready:
		th = maxf(0.0, terrain.height_at(clampf(t_map.x, 0.0, map_w), clampf(t_map.y, 0.0, map_h)))
	var o: Vector3 = _map_origin()
	var target: Vector3 = Vector3(o.x + t_map.x, th, o.z + t_map.y)
	var zr: float = clampf(log(maxf(safe_zoom / maxf(fit_z, 0.0001), 0.02)) / log(14.0), 0.0, 1.0)
	var pitch: float = lerpf(deg_to_rad(56.0), deg_to_rad(41.0), zr) + pitch_bias
	pitch = clampf(pitch, deg_to_rad(24.0), deg_to_rad(80.0))
	var vsz_y: float = maxf(vsz.y, 1.0)
	var vsz_x: float = maxf(vsz.x, 1.0)
	var tan_half: float = tan(deg_to_rad(FOV_DEG) * 0.5)
	var vspan: float = vsz_y / safe_zoom
	var dist: float = clampf(vspan * sin(pitch) / (2.0 * tan_half), 7.0, 4600.0)
	var dir: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var basis: Basis = Basis.looking_at(-dir, Vector3.UP)
	var aspect: float = vsz_x / vsz_y
	var dx: float = vc.x - vsz_x * 0.5
	var dy: float = vc.y - vsz_y * 0.5
	var ox: float = -dx * (2.0 * dist * tan_half * aspect / vsz_x)
	var oy: float = dy * (2.0 * dist * tan_half / vsz_y)
	var pos: Vector3 = target + dir * dist + basis.x * ox + basis.y * oy
	# Never let the camera sink into a hill when rotated or tilted low.
	if terrain != null and terrain_ready:
		var cam_mx: float = clampf(pos.x - o.x, 0.0, map_w)
		var cam_my: float = clampf(pos.z - o.z, 0.0, map_h)
		var floor_y: float = terrain.height_at(cam_mx, cam_my) + 2.2
		if pos.y < floor_y:
			pos.y = floor_y
	var xf: Transform3D = Transform3D(basis, pos)
	# Godot's create_perspective takes the vertical FOV in degrees.
	var proj: Projection = Projection.create_perspective(FOV_DEG, aspect, NEAR_PLANE, FAR_PLANE)
	return {"xf": xf, "proj": proj, "dist": dist, "pitch": pitch, "t_map": t_map}


func _ensure_cam() -> void:
	if host_map == null or viewport == null:
		return
	var vc: Vector2 = host_map._view_center()
	var pan: Vector2 = host_map.pan
	var zoom_v: float = host_map.zoom
	var vsz: Vector2 = host_map.size
	var fit_z: float = host_map.fit_zoom
	var tid: int = terrain.get_instance_id() if terrain != null else 0
	if pan == _c_pan and zoom_v == _c_zoom and vc == _c_vc and vsz == _c_size and fit_z == _c_fit and tid == _c_terrain_id and yaw == _c_yaw and pitch_bias == _c_pb:
		return
	_c_pan = pan
	_c_zoom = zoom_v
	_c_vc = vc
	_c_size = vsz
	_c_fit = fit_z
	_c_terrain_id = tid
	_c_yaw = yaw
	_c_pb = pitch_bias
	_view_sz = vsz
	var st: Dictionary = _cam_state_for(pan, zoom_v, vc, vsz, fit_z)
	_cam_xf = st["xf"]
	_proj = st["proj"]
	_cam_dist = float(st["dist"])
	_cam_pitch = float(st["pitch"])
	_cam_t_map = st["t_map"]
	if camera != null:
		camera.fov = FOV_DEG
		camera.near = NEAR_PLANE
		camera.far = FAR_PLANE
		camera.global_transform = _cam_xf
		if not camera.current:
			camera.current = true


func _project_with(xf: Transform3D, proj: Projection, vsz: Vector2, wp: Vector3) -> Vector2:
	var local: Vector3 = xf.affine_inverse() * wp
	if local.z > -NEAR_PLANE:
		return Vector2(-99999.0, -99999.0)
	var clip: Vector4 = proj * Vector4(local.x, local.y, local.z, 1.0)
	if clip.w <= 0.00001:
		return Vector2(-99999.0, -99999.0)
	return Vector2((clip.x / clip.w * 0.5 + 0.5) * vsz.x, (0.5 - clip.y / clip.w * 0.5) * vsz.y)


func project_world(wp: Vector3) -> Vector2:
	_ensure_cam()
	return _project_with(_cam_xf, _proj, _view_sz, wp)


func project_map(mx: float, my: float, y_off: float = 0.0) -> Vector2:
	if not is_active():
		return Vector2(-99999.0, -99999.0)
	_ensure_cam()
	var h: float = 0.0
	if terrain_ready:
		h = terrain.height_at(clampf(mx, 0.0, map_w), clampf(my, 0.0, map_h))
	var o: Vector3 = _map_origin()
	return _project_with(_cam_xf, _proj, _view_sz, Vector3(o.x + mx, h + y_off, o.z + my))


func _ray_with(xf: Transform3D, proj: Projection, vsz: Vector2, sp: Vector2) -> Array:
	var ndc_x: float = (sp.x / maxf(vsz.x, 1.0)) * 2.0 - 1.0
	var ndc_y: float = 1.0 - (sp.y / maxf(vsz.y, 1.0)) * 2.0
	var inv: Projection = proj.inverse()
	var a: Vector4 = inv * Vector4(ndc_x, ndc_y, -1.0, 1.0)
	var b: Vector4 = inv * Vector4(ndc_x, ndc_y, 1.0, 1.0)
	if absf(a.w) < 1e-6 or absf(b.w) < 1e-6:
		return [xf.origin, Vector3(0.0, -1.0, 0.0)]
	var pa: Vector3 = xf * Vector3(a.x / a.w, a.y / a.w, a.z / a.w)
	var pb: Vector3 = xf * Vector3(b.x / b.w, b.y / b.w, b.z / b.w)
	var dir: Vector3 = pb - pa
	if dir.length_squared() < 1e-9:
		return [xf.origin, Vector3(0.0, -1.0, 0.0)]
	return [pa, dir.normalized()]


func _ground_map_from_state(sp: Vector2, st: Dictionary) -> Vector2:
	var ray: Array = _ray_with(st["xf"], st["proj"], _view_sz, sp)
	var o: Vector3 = ray[0]
	var d: Vector3 = ray[1]
	var o_map: Vector3 = _map_origin()
	if d.y > -0.0004:
		return st["t_map"]
	var guess: float = 0.0
	var hit: Vector3 = o
	for i: int in range(5):
		var t: float = (guess - o.y) / d.y
		if t < 0.0:
			t = 0.0
		hit = o + d * t
		var mx: float = clampf(hit.x - o_map.x, 0.0, map_w)
		var my: float = clampf(hit.z - o_map.z, 0.0, map_h)
		var h: float = 0.0
		if terrain != null and terrain_ready:
			h = terrain.height_at(mx, my)
		if i == 0 and absf(h - guess) < 0.15:
			break
		guess = h
		if i >= 2:
			# Final pass: keep the height from the previous sample and stop.
			var t2: float = (guess - o.y) / d.y
			hit = o + d * maxf(t2, 0.0)
			break
	return Vector2(hit.x - o_map.x, hit.z - o_map.z)


func ground_map_at(sp: Vector2) -> Vector2:
	_ensure_cam()
	var st: Dictionary = {"xf": _cam_xf, "proj": _proj, "t_map": _cam_t_map}
	return _ground_map_from_state(sp, st)


## Ground point under a screen point for an arbitrary pan/zoom state (used to
## anchor wheel zoom while the camera is still easing).
func ground_map_for(sp: Vector2, pan_v: Vector2, zoom_v: float) -> Vector2:
	if host_map == null or terrain == null:
		return Vector2.ZERO
	_view_sz = host_map.size
	var st: Dictionary = _cam_state_for(pan_v, zoom_v, host_map._view_center(), host_map.size, host_map.fit_zoom)
	return _ground_map_from_state(sp, st)


## Returns the pan that puts anchor_map under screen point sp after zooming to
## zoom_v. Iterates because the camera is perspective and the ground has height.
func solve_pan_for_anchor(sp: Vector2, anchor_map: Vector2, zoom_v: float, vc: Vector2, vsz: Vector2) -> Vector2:
	var fit_z: float = host_map.fit_zoom if host_map != null else zoom_v
	_view_sz = vsz
	var pan_g: Vector2 = vc - anchor_map * zoom_v
	for _it: int in range(5):
		var st: Dictionary = _cam_state_for(pan_g, zoom_v, vc, vsz, fit_z)
		var g: Vector2 = _ground_map_from_state(sp, st)
		pan_g -= (anchor_map - g) * zoom_v * 0.92
	return pan_g


# ------------------------------------------------------------------ WORLD --

func clear_world() -> void:
	_build_token += 1
	_active = false
	_built = false
	terrain_ready = false
	_terrain_patch_active = false
	_terrain_dirty_pending.clear()
	_terrain_dirty_all_pending = false
	_terrain_touched_settle.clear()
	_terrain_patch_count = 0
	_terrain_rev_seen = -1
	_stop_vegetation_refresh()
	world = null
	_chars.clear()
	_char_mms.clear()
	_char_nodes.clear()
	_char_variant_counts = [0, 0, 0, 0, 0, 0, 0, 0]
	_settle_nodes.clear()
	_settle_anchors.clear()
	_settle_sigs.clear()
	_settle_dirty.clear()
	_flags.clear()
	_disaster_fx_sig = ""
	_disaster_fx_timer = 0.0
	_palette_tex = null
	_free_children(veg_root)
	_free_children(settle_root)
	_free_children(char_root)
	_free_children(fx_root)
	if terrain_node != null:
		terrain_node.queue_free()
		terrain_node = null
	if water_node != null:
		water_node.queue_free()
		water_node = null
	if river_node != null:
		river_node.queue_free()
		river_node = null
	terrain = null
	marker_node.visible = false
	_c_terrain_id = 0


func _free_children(node: Node) -> void:
	if node == null:
		return
	for c: Node in node.get_children():
		node.remove_child(c)
		c.queue_free()


func set_world(new_world: WorldState) -> void:
	clear_world()
	if new_world == null:
		return
	world = new_world
	_terrain_rev_seen = world._terrain_rev
	_build_token += 1
	var token: int = _build_token
	_active = true
	var ms: Vector2 = TerrainKit3D.map_size_for(world)
	map_w = ms.x
	map_h = ms.y
	_layer = host_map.layer if host_map != null else "terrain"
	_build_world_async(token)


func _build_world_async(token: int) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if token != _build_token or world == null or not is_inside_tree():
		return
	# --- Terrain: time-sliced so no single frame stalls while it is generated. ---
	terrain = TerrainKit3D.new()
	terrain.begin_build(world, quality)
	while not terrain.step_heights(6000):
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if token != _build_token or not is_inside_tree():
			return
	while not terrain.step_flatten(6000):
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if token != _build_token or not is_inside_tree():
			return
	while not terrain.step_rivers(6000):
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if token != _build_token or not is_inside_tree():
			return
	# Heights are final now: the camera and picking can use real terrain while
	# the vertex colours and mesh surface are still being finished.
	terrain_ready = true
	_c_terrain_id = 0
	_ensure_cam()
	while not terrain.step_vertices(7000):
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if token != _build_token or not is_inside_tree():
			return
	terrain.finish_mesh()
	if token != _build_token:
		return
	terrain_node = MeshInstance3D.new()
	terrain_node.name = "Terrain"
	terrain_node.mesh = terrain.mesh
	terrain_node.material_override = mat_terrain
	terrain_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	world_root.add_child(terrain_node)
	world_root.move_child(terrain_node, 0)
	_build_water()
	_build_river_node()
	_apply_layer_internal(_layer)
	_c_terrain_id = 0
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if token != _build_token:
		return
	# --- Vegetation ---
	_build_vegetation(token)
	if token != _build_token or not is_inside_tree():
		return
	await get_tree().process_frame
	if token != _build_token:
		return
	# --- Settlements (spread over frames to keep the UI responsive) ---
	var built_count: int = 0
	for s: SettlementState in world.settlements:
		_rebuild_settlement(s)
		built_count += 1
		if built_count % 2 == 0:
			if not is_inside_tree():
				return
			await get_tree().process_frame
			if token != _build_token:
				return
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if token != _build_token:
		return
	# --- People ---
	for s2: SettlementState in world.settlements:
		_settle_sigs[s2.id] = _settlement_signature(s2)
	_build_characters()
	_built = true
	_char_sig = _compute_char_sig()
	# Pick up any terrain edit that landed while the world was building.
	_poll_terrain_edits()
	if host_map != null:
		host_map.queue_redraw()


func _build_water() -> void:
	if water_node != null:
		water_node.queue_free()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(map_w + 520.0, map_h + 520.0)
	pm.subdivide_width = 56
	pm.subdivide_depth = 36
	water_node = MeshInstance3D.new()
	water_node.name = "Water"
	water_node.mesh = pm
	water_node.material_override = mat_water
	water_node.position = Vector3(0.0, 0.0, 0.0)
	water_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_node.extra_cull_margin = 80.0
	world_root.add_child(water_node)
	world_root.move_child(water_node, 1)


func _build_river_node() -> void:
	if river_node != null:
		river_node.queue_free()
		river_node = null
	if terrain == null or terrain.river_mesh == null or mat_river == null:
		return
	river_node = MeshInstance3D.new()
	river_node.name = "Rivers"
	river_node.mesh = terrain.river_mesh
	river_node.material_override = mat_river
	river_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	river_node.extra_cull_margin = 24.0
	world_root.add_child(river_node)
	world_root.move_child(river_node, 2)


func _sync_river_node() -> void:
	if terrain == null:
		return
	if terrain.river_mesh != null:
		if river_node == null or not is_instance_valid(river_node):
			_build_river_node()
		else:
			river_node.mesh = terrain.river_mesh
	elif river_node != null and is_instance_valid(river_node):
		river_node.mesh = null


func set_layer(layer: String) -> void:
	_layer = layer
	if not _active or terrain == null:
		return
	_apply_layer_internal(layer)


func _apply_layer_internal(layer: String) -> void:
	if terrain == null or world == null:
		return
	var mix_amount: float = 0.0
	if layer != "terrain":
		if layer == "political":
			mix_amount = 0.5
		elif layer in ["culture", "religion", "society"]:
			mix_amount = 0.6
		else:
			mix_amount = 0.68
	var cols: PackedColorArray = PackedColorArray()
	if mix_amount > 0.0 and host_map != null:
		host_map._prepare_stats()
		cols.resize(world.regions.size())
		for r: RegionState in world.regions:
			if r.id >= 0 and r.id < cols.size():
				cols[r.id] = host_map._fill_color(r)
	if terrain.mesh != null and is_instance_valid(terrain_node):
		terrain_node.mesh = terrain.mesh
		terrain.apply_layer_colors(layer, cols, mix_amount)
		terrain_node.mesh = terrain.mesh
	# Data layers dim the sea and river sparkle so tinted land reads clearly.
	_set_water_sparkle(layer)


# ------------------------------------------------------------ VEGETATION --

func _chunk_key(mx: float, my: float) -> Vector2i:
	return Vector2i(int(floor(mx / CHUNK_PX)), int(floor(my / CHUNK_PX)))


func _in_settlement_zone(mx: float, my: float, zones: Array, margin: float = 1.0) -> bool:
	for z: Array in zones:
		var c: Vector2 = z[0]
		var rr: float = float(z[1]) * margin
		if absf(mx - c.x) < rr and absf(my - c.y) < rr:
			if Vector2(mx, my).distance_to(c) < rr:
				return true
	return false


func _veg_zones() -> Array:
	# Settlement keep-out zones (town footprint plus its fields).
	var zones: Array = []
	if world == null:
		return zones
	for s: SettlementState in world.settlements:
		var r_s: RegionState = world.region(s.region_id)
		if r_s != null:
			zones.append([TerrainKit3D.base_center(r_s), TerrainKit3D.settle_radius_px(s) * 1.5 + 3.0])
	return zones


## Time-sliced vegetation rebuild used after a terrain edit or a foliage
## density change. Scatter runs through the regions in slices, then the new
## MultiMesh nodes are created one bucket at a time, so no single frame does
## the whole pass. _process steps it, also while a dialog pauses time.
func _start_vegetation_refresh() -> void:
	if not _active or not _built or world == null or terrain == null or _build_token <= 0:
		return
	_veg_refresh_active = true
	_veg_ref_token = _build_token
	_veg_ref_stage = 0
	_veg_ref_i = 0
	_veg_ref_build_i = 0
	_veg_ref_density = foliage_density
	if quality == "low":
		_veg_ref_density *= 0.9
	_veg_ref_zones = _veg_zones()
	_veg_tree_buckets = {}
	_veg_tree_lod_buckets = {}
	_veg_bush_buckets = {}
	_veg_rock_buckets = {}
	_veg_grass_buckets = {}
	_veg_flower_buckets = {}
	_veg_ref_build_list.clear()
	_veg_ref_tree_cache = {}
	_veg_ref_lod_cache = {}
	_veg_ref_grass_mesh = null
	_veg_ref_flower_meshes.clear()


func _stop_vegetation_refresh() -> void:
	_veg_refresh_active = false
	_veg_ref_stage = 0
	_veg_ref_i = 0
	_veg_ref_build_i = 0
	_veg_ref_zones.clear()
	_veg_tree_buckets.clear()
	_veg_tree_lod_buckets.clear()
	_veg_bush_buckets.clear()
	_veg_rock_buckets.clear()
	_veg_grass_buckets.clear()
	_veg_flower_buckets.clear()
	_veg_ref_build_list.clear()
	_veg_ref_tree_cache.clear()
	_veg_ref_lod_cache.clear()
	_veg_ref_grass_mesh = null
	_veg_ref_flower_meshes.clear()


func _step_vegetation(budget_usec: int) -> bool:
	if not _veg_refresh_active:
		return true
	if _veg_ref_token != _build_token or not _active or world == null or terrain == null:
		_stop_vegetation_refresh()
		return true
	var t0: int = Time.get_ticks_usec()
	while _veg_refresh_active:
		if _veg_ref_stage == 0:
			while _veg_ref_i < world.regions.size():
				var r: RegionState = world.regions[_veg_ref_i]
				_veg_ref_i += 1
				_veg_scatter_region(r, _veg_ref_zones, _veg_ref_density, _veg_tree_buckets, _veg_tree_lod_buckets, _veg_bush_buckets, _veg_rock_buckets, _veg_grass_buckets, _veg_flower_buckets)
				if Time.get_ticks_usec() - t0 >= budget_usec:
					return false
			_veg_begin_nodes()
			if _veg_ref_build_list.is_empty():
				_stop_vegetation_refresh()
				return true
		else:
			while _veg_ref_build_i < _veg_ref_build_list.size():
				_veg_build_bucket(_veg_ref_build_i)
				_veg_ref_build_i += 1
				if Time.get_ticks_usec() - t0 >= budget_usec:
					return false
			_stop_vegetation_refresh()
			return true
	return true


func _veg_begin_nodes() -> void:
	_veg_ref_stage = 1
	_veg_ref_build_i = 0
	_veg_ref_build_list.clear()
	if veg_root == null:
		return
	_free_children(veg_root)
	veg_root.set_meta("density_key", int(round(foliage_density * 100.0)))
	for key_v: Variant in _veg_tree_buckets:
		_veg_ref_build_list.append(["tree", str(key_v), _veg_tree_buckets[key_v]])
	for lkey_v: Variant in _veg_tree_lod_buckets:
		_veg_ref_build_list.append(["tree_lod", str(lkey_v), _veg_tree_lod_buckets[lkey_v]])
	for key_v2: Variant in _veg_bush_buckets:
		_veg_ref_build_list.append(["bush", str(key_v2), _veg_bush_buckets[key_v2]])
	for key_v3: Variant in _veg_rock_buckets:
		_veg_ref_build_list.append(["rock", str(key_v3), _veg_rock_buckets[key_v3]])
	for key_v4: Variant in _veg_grass_buckets:
		_veg_ref_build_list.append(["grass", str(key_v4), _veg_grass_buckets[key_v4]])
	for key_v5: Variant in _veg_flower_buckets:
		_veg_ref_build_list.append(["flower", str(key_v5), _veg_flower_buckets[key_v5]])


func _veg_build_bucket(idx: int) -> void:
	var entry: Array = _veg_ref_build_list[idx]
	var tag: String = str(entry[0])
	var key: String = str(entry[1])
	var items: Array = entry[2]
	var parts: PackedStringArray = key.split("|")
	match tag:
		"tree":
			var kind: String = parts[0]
			var variant: int = int(parts[1])
			var mk: String = kind + "|" + str(variant)
			if not _veg_ref_tree_cache.has(mk):
				_veg_ref_tree_cache[mk] = NatureKit3D.tree_mesh(kind, variant)
			_add_chunk_multimesh(items, _veg_ref_tree_cache[mk], mat_veg, true, 0.0, "tree")
		"tree_lod":
			var lkind: String = parts[0]
			if not _veg_ref_lod_cache.has(lkind):
				_veg_ref_lod_cache[lkind] = NatureKit3D.tree_lod_mesh(lkind)
			_add_chunk_multimesh(items, _veg_ref_lod_cache[lkind], mat_veg, false, 0.0, "tree_lod")
		"bush":
			_add_chunk_multimesh(items, NatureKit3D.bush_mesh(int(parts[1])), mat_veg, false, 0.0, "bush")
		"rock":
			_add_chunk_multimesh(items, NatureKit3D.rock_mesh(int(parts[1])), mat_world, false, 0.0, "rock")
		"grass":
			if _veg_ref_grass_mesh == null:
				_veg_ref_grass_mesh = NatureKit3D.grass_mesh()
			_add_chunk_multimesh(items, _veg_ref_grass_mesh, mat_grass, false, 0.0, "grass")
		"flower":
			if _veg_ref_flower_meshes.is_empty():
				var petals: Array = [Color(0.95, 0.93, 0.86), Color(0.96, 0.80, 0.32), Color(0.80, 0.58, 0.88)]
				for petal: Color in petals:
					_veg_ref_flower_meshes.append(NatureKit3D.flower_mesh(petal))
			var variant5: int = clampi(int(parts[1]), 0, 2)
			_add_chunk_multimesh(items, _veg_ref_flower_meshes[variant5], mat_grass, false, 0.0, "grass")


## Full synchronous vegetation build for a fresh world (the first build).
func _build_vegetation(token: int) -> void:
	if veg_root == null or world == null or terrain == null:
		return
	_stop_vegetation_refresh()
	_free_children(veg_root)
	veg_root.set_meta("density_key", int(round(foliage_density * 100.0)))
	var density: float = foliage_density
	if quality == "low":
		density *= 0.9
	var zones: Array = _veg_zones()
	var tree_buckets: Dictionary = {}   # "kind|variant|chunk" -> Array of [pos, rot, scale, tint, phase]
	var tree_lod_buckets: Dictionary = {}   # "kind|chunk" -> same entries, for the distant low-detail trees
	var bush_buckets: Dictionary = {}
	var rock_buckets: Dictionary = {}
	var grass_buckets: Dictionary = {}
	var flower_buckets: Dictionary = {}
	for r: RegionState in world.regions:
		_veg_scatter_region(r, zones, density, tree_buckets, tree_lod_buckets, bush_buckets, rock_buckets, grass_buckets, flower_buckets)
	_veg_build_nodes(tree_buckets, tree_lod_buckets, bush_buckets, rock_buckets, grass_buckets, flower_buckets)


func _veg_scatter_region(r: RegionState, zones: Array, density: float, tree_buckets: Dictionary, tree_lod_buckets: Dictionary, bush_buckets: Dictionary, rock_buckets: Dictionary, grass_buckets: Dictionary, flower_buckets: Dictionary) -> void:
	if r.land:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash("wveg:%d:%d:%d" % [world.seed_value, r.x, r.y])
		var c_map: Vector2 = TerrainKit3D.base_center(r)
		var biome: String = r.biome
		# Tree kind weights per biome.
		var kinds: Array = ["broad", "conifer", "palm", "acacia"]
		var weights: Array = [0.35, 0.35, 0.08, 0.22]
		match biome:
			"taiga", "tundra", "mountains":
				weights = [0.05, 0.85, 0.0, 0.10]
			"tropical_rainforest", "wetland":
				weights = [0.42, 0.08, 0.50, 0.0]
			"desert":
				weights = [0.0, 0.0, 0.72, 0.28]
			"savanna", "mediterranean":
				weights = [0.3, 0.15, 0.2, 0.35]
		var forest: float = clampf(r.forest, 0.0, 1.0)
		var n_trees: int = int(round(forest * 19.0 * density))
		if biome == "mountains":
			n_trees = int(round(n_trees * 0.35))
		if biome == "desert":
			n_trees = int(round(forest * 6.0 * density))
		for _i: int in range(n_trees):
			var ang: float = rng.randf_range(0.0, TAU)
			var dist: float = sqrt(rng.randf()) * 22.0
			var mx: float = c_map.x + cos(ang) * dist
			var my: float = c_map.y + sin(ang) * dist * 0.9
			var pick: float = rng.randf()
			var kind: String = "broad"
			var acc: float = 0.0
			for ki: int in range(kinds.size()):
				acc += float(weights[ki])
				if pick <= acc:
					kind = str(kinds[ki])
					break
			var variant: int = rng.randi_range(0, 1)
			var sc: float = rng.randf_range(0.8, 1.45) * (0.72 if kind == "palm" else 1.0) * (0.8 if kind == "acacia" else 1.0)
			var rot: float = rng.randf_range(0.0, TAU)
			var tint: float = rng.randf()
			var ph: float = rng.randf()
			if terrain.height_at(clampf(mx, 0.0, map_w), clampf(my, 0.0, map_h)) < 1.0:
				continue
			if terrain.river_strength_at(clampf(mx, 0.0, map_w), clampf(my, 0.0, map_h)) > 0.15:
				continue
			if _in_settlement_zone(mx, my, zones):
				continue
			var ck: Vector2i = _chunk_key(mx, my)
			var key: String = "%s|%d|%d|%d" % [kind, variant, ck.x, ck.y]
			if not tree_buckets.has(key):
				tree_buckets[key] = []
			(tree_buckets[key] as Array).append([mx, my, rot, sc, tint, ph, kind])
			var lkey: String = "%s|%d|%d" % [kind, ck.x, ck.y]
			if not tree_lod_buckets.has(lkey):
				tree_lod_buckets[lkey] = []
			(tree_lod_buckets[lkey] as Array).append([mx, my, rot, sc, tint, ph, kind])
		# Bushes and rocks.
		var n_bush: int = int(round((forest * 5.0 + (1.5 if biome in ["grassland", "savanna", "mediterranean", "tundra"] else 0.0)) * density))
		for _i: int in range(n_bush):
			var ang2: float = rng.randf_range(0.0, TAU)
			var dist2: float = sqrt(rng.randf()) * 21.0
			var mx2: float = c_map.x + cos(ang2) * dist2
			var my2: float = c_map.y + sin(ang2) * dist2
			if _in_settlement_zone(mx2, my2, zones, 1.1):
				continue
			if terrain.height_at(clampf(mx2, 0.0, map_w), clampf(my2, 0.0, map_h)) < 0.9:
				continue
			if terrain.river_strength_at(clampf(mx2, 0.0, map_w), clampf(my2, 0.0, map_h)) > 0.15:
				continue
			var ck2: Vector2i = _chunk_key(mx2, my2)
			var k2: String = "bush|%d|%d|%d" % [rng.randi_range(0, 2), ck2.x, ck2.y]
			if not bush_buckets.has(k2):
				bush_buckets[k2] = []
			(bush_buckets[k2] as Array).append([mx2, my2, rng.randf_range(0.0, TAU), rng.randf_range(0.65, 1.35), rng.randf(), rng.randf()])
		var n_rock: int = int(round((1.0 + (2.5 if biome in ["mountains", "desert", "tundra", "taiga"] else 0.0)) * density))
		for _i: int in range(n_rock):
			var ang3: float = rng.randf_range(0.0, TAU)
			var dist3: float = sqrt(rng.randf()) * 21.0
			var mx3: float = c_map.x + cos(ang3) * dist3
			var my3: float = c_map.y + sin(ang3) * dist3
			if _in_settlement_zone(mx3, my3, zones, 0.9):
				continue
			if terrain.height_at(clampf(mx3, 0.0, map_w), clampf(my3, 0.0, map_h)) < 0.5:
				continue
			if terrain.river_strength_at(clampf(mx3, 0.0, map_w), clampf(my3, 0.0, map_h)) > 0.15:
				continue
			var ck3: Vector2i = _chunk_key(mx3, my3)
			var k3: String = "rock|%d|%d|%d" % [rng.randi_range(0, 2), ck3.x, ck3.y]
			if not rock_buckets.has(k3):
				rock_buckets[k3] = []
			(rock_buckets[k3] as Array).append([mx3, my3, rng.randf_range(0.0, TAU), rng.randf_range(0.7, 1.9), rng.randf(), rng.randf()])
		# Grass and flowers on fertile ground (kept near the ground, no shadows).
		if not _preset_low and biome not in ["desert", "mountains"]:
			var n_grass: int = int(round((3.0 + clampf(r.fertility, 0.0, 1.0) * 5.0) * density))
			for _i: int in range(n_grass):
				var ang4: float = rng.randf_range(0.0, TAU)
				var dist4: float = sqrt(rng.randf()) * 21.5
				var mx4: float = c_map.x + cos(ang4) * dist4
				var my4: float = c_map.y + sin(ang4) * dist4
				if _in_settlement_zone(mx4, my4, zones, 1.02):
					continue
				if terrain.height_at(clampf(mx4, 0.0, map_w), clampf(my4, 0.0, map_h)) < 1.1:
					continue
				if terrain.river_strength_at(clampf(mx4, 0.0, map_w), clampf(my4, 0.0, map_h)) > 0.15:
					continue
				var ck4: Vector2i = _chunk_key(mx4, my4)
				if rng.randf() < 0.16:
					var fk: String = "flower|%d|%d|%d" % [rng.randi_range(0, 2), ck4.x, ck4.y]
					if not flower_buckets.has(fk):
						flower_buckets[fk] = []
					(flower_buckets[fk] as Array).append([mx4, my4, rng.randf_range(0.0, TAU), rng.randf_range(0.85, 1.3), rng.randf(), rng.randf()])
				else:
					var gk: String = "grass|%d|%d" % [ck4.x, ck4.y]
					if not grass_buckets.has(gk):
						grass_buckets[gk] = []
					(grass_buckets[gk] as Array).append([mx4, my4, rng.randf_range(0.0, TAU), rng.randf_range(0.7, 1.45), rng.randf(), rng.randf()])


func _veg_build_nodes(tree_buckets: Dictionary, tree_lod_buckets: Dictionary, bush_buckets: Dictionary, rock_buckets: Dictionary, grass_buckets: Dictionary, flower_buckets: Dictionary) -> void:
	var tree_cache: Dictionary = {}
	for key_v: Variant in tree_buckets:
		var key: String = str(key_v)
		var parts: PackedStringArray = key.split("|")
		var kind: String = parts[0]
		var variant: int = int(parts[1])
		var mk: String = kind + "|" + str(variant)
		if not tree_cache.has(mk):
			tree_cache[mk] = NatureKit3D.tree_mesh(kind, variant)
		_add_chunk_multimesh(tree_buckets[key_v], tree_cache[mk], mat_veg, true, 0.0, "tree")
	# Distant trees: one low-detail mesh per kind and chunk, shown beyond TREE_LOD_DIST.
	var lod_cache: Dictionary = {}
	for lkey_v: Variant in tree_lod_buckets:
		var lkey_s: String = str(lkey_v)
		var lkind: String = lkey_s.split("|")[0]
		if not lod_cache.has(lkind):
			lod_cache[lkind] = NatureKit3D.tree_lod_mesh(lkind)
		_add_chunk_multimesh(tree_lod_buckets[lkey_v], lod_cache[lkind], mat_veg, false, 0.0, "tree_lod")
	for key_v2: Variant in bush_buckets:
		var key2: String = str(key_v2)
		var parts2: PackedStringArray = key2.split("|")
		var variant2: int = int(parts2[1])
		_add_chunk_multimesh(bush_buckets[key_v2], NatureKit3D.bush_mesh(variant2), mat_veg, false, 0.0, "bush")
	for key_v3: Variant in rock_buckets:
		var key3: String = str(key_v3)
		var parts3: PackedStringArray = key3.split("|")
		var variant3: int = int(parts3[1])
		_add_chunk_multimesh(rock_buckets[key_v3], NatureKit3D.rock_mesh(variant3), mat_world, false, 0.0, "rock")
	if not grass_buckets.is_empty():
		var gm: ArrayMesh = NatureKit3D.grass_mesh()
		for key_v4: Variant in grass_buckets:
			_add_chunk_multimesh(grass_buckets[key_v4], gm, mat_grass, false, 0.0, "grass")
	if not flower_buckets.is_empty():
		var petals: Array = [Color(0.95, 0.93, 0.86), Color(0.96, 0.80, 0.32), Color(0.80, 0.58, 0.88)]
		var fm: Array = []
		for i: int in range(3):
			fm.append(NatureKit3D.flower_mesh(petals[i]))
		for key_v5: Variant in flower_buckets:
			var key5: String = str(key_v5)
			var parts5: PackedStringArray = key5.split("|")
			var variant5: int = clampi(int(parts5[1]), 0, 2)
			_add_chunk_multimesh(flower_buckets[key_v5], fm[variant5], mat_grass, false, 0.0, "grass")


func _add_chunk_multimesh(items: Array, mesh: ArrayMesh, material: Material, is_tree: bool, _unused: float, kind_tag: String) -> void:
	if items.is_empty() or mesh == null:
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	# Godot 4.8 Compatibility renders mesh vertex colours black on a MultiMesh
	# that uses custom data without instance colours (issue #125906). White
	# instance colours avoid that and leave the vertex colours unchanged.
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	var o: Vector3 = _map_origin()
	var min_y: float = 9999.0
	var max_y: float = -9999.0
	var min_x: float = 99999.0
	var max_x: float = -99999.0
	var min_z: float = 99999.0
	var max_z: float = -99999.0
	for i: int in range(items.size()):
		var it: Array = items[i]
		var mx: float = float(it[0])
		var my: float = float(it[1])
		var rot: float = float(it[2])
		var sc: float = float(it[3])
		var h: float = terrain.height_at(clampf(mx, 0.0, map_w), clampf(my, 0.0, map_h))
		var y_off: float = -0.08 if kind_tag == "grass" else (-0.12 if kind_tag in ["bush", "rock"] else -0.2)
		var wp: Vector3 = Vector3(o.x + mx, h + y_off, o.z + my)
		var basis: Basis = Basis(Vector3.UP, rot).scaled(Vector3(sc, sc, sc))
		mm.set_instance_transform(i, Transform3D(basis, wp))
		mm.set_instance_color(i, Color(1.0, 1.0, 1.0))
		mm.set_instance_custom_data(i, Color(float(it[4]), float(it[5]), 0.0, 1.0))
		min_x = minf(min_x, wp.x)
		max_x = maxf(max_x, wp.x)
		min_z = minf(min_z, wp.z)
		max_z = maxf(max_z, wp.z)
		min_y = minf(min_y, wp.y)
		max_y = maxf(max_y, wp.y)
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.custom_aabb = AABB(Vector3(min_x - 8.0, min_y - 3.0, min_z - 8.0), Vector3(max_x - min_x + 16.0, max_y - min_y + 30.0, max_z - min_z + 16.0))
	var is_grass: bool = kind_tag == "grass"
	var is_lod: bool = kind_tag == "tree_lod"
	var is_small: bool = kind_tag == "bush" or kind_tag == "rock"
	mmi.set_meta("tree", is_tree)
	mmi.set_meta("tree_lod", is_lod)
	mmi.set_meta("grass", is_grass)
	mmi.set_meta("small", is_small)
	# Level of detail: full trees near the camera, low-detail trees farther out,
	# small props and grass only near the viewer.
	if is_lod:
		mmi.visibility_range_begin = TREE_LOD_DIST
		mmi.visibility_range_end = _tree_lod_end()
		mmi.visibility_range_end_margin = 0.0
	elif is_tree:
		mmi.visibility_range_end = TREE_LOD_DIST
		mmi.visibility_range_end_margin = 0.0
	elif is_grass:
		mmi.visibility_range_end = 150.0 if quality in ["high", "custom"] else (110.0 if quality == "medium" else 70.0)
		mmi.visibility_range_end_margin = 20.0
	else:
		mmi.visibility_range_end = _small_end()
		mmi.visibility_range_end_margin = 20.0
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (is_tree and shadows_enabled and not _dyn_shadows_off) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 24.0
	veg_root.add_child(mmi)


# ------------------------------------------------------------ SETTLEMENTS --

func _settlement_signature(s: SettlementState) -> String:
	var bh: int = 0
	if s.buildings is Dictionary:
		for bid: Variant in s.buildings:
			var lvl: int = int(s.buildings[bid])
			if lvl > 0:
				bh += (absi(str(bid).hash()) % 1000003 + 1) * lvl
	var mh: int = 0
	for wid: String in s.monuments:
		mh += absi(wid.hash()) % 99991
	return "%d:%d:%d:%s:%d:%d:%d:%d" % [s.civ_id, int(round(s.population / 30.0)), bh, s.tier, mh, int(round(s.infrastructure / 12.0)), int(round(s.wealth / 250.0)), s.specialization.hash() % 9973]


func _poll_terrain_edits() -> void:
	# God Mode terraforming bumps WorldState._terrain_rev and lists the
	# districts it changed. Refresh only those patches instead of waiting for
	# a save and load.
	if not _active or world == null or not _built or terrain == null:
		return
	if world._terrain_rev == _terrain_rev_seen:
		return
	var edits: Dictionary = world.take_terrain_edits()
	_terrain_rev_seen = world._terrain_rev
	if bool(edits.get("all", false)):
		_terrain_dirty_all_pending = true
	for rid_v: Variant in edits.get("regions", []):
		var rid_i: int = int(rid_v)
		if not _terrain_dirty_pending.has(rid_i):
			_terrain_dirty_pending.append(rid_i)
	if not _terrain_patch_active:
		_start_terrain_patch()


func _start_terrain_patch() -> void:
	if _terrain_patch_active or terrain == null or world == null or not _built:
		return
	var rids: Array[int] = []
	if _terrain_dirty_all_pending:
		_terrain_dirty_all_pending = false
		_terrain_dirty_pending.clear()
		for r: RegionState in world.regions:
			rids.append(r.id)
	else:
		rids = _terrain_dirty_pending.duplicate()
		_terrain_dirty_pending.clear()
	if rids.is_empty():
		return
	if terrain.begin_patch(rids):
		_terrain_patch_active = true


func _step_terrain_patch() -> void:
	if not _terrain_patch_active or terrain == null or world == null:
		return
	if terrain.step_patch(4200):
		_finish_terrain_patch()


func _finish_terrain_patch() -> void:
	_terrain_patch_active = false
	if terrain == null or world == null:
		return
	_terrain_patch_count += 1
	if is_instance_valid(terrain_node):
		terrain_node.mesh = terrain.mesh
		if _layer != "terrain":
			_apply_layer_internal(_layer)
	_sync_river_node()
	# New heights: drop the cached camera target, and rebuild touched towns
	# and vegetation on the new ground.
	_c_terrain_id = 0
	_c_pan = Vector2(99999.0, 99999.0)
	for sid: int in terrain.patch_settlement_ids():
		if not _terrain_touched_settle.has(sid):
			_terrain_touched_settle.append(sid)
	if not _terrain_dirty_pending.is_empty() or _terrain_dirty_all_pending:
		_start_terrain_patch()
	else:
		for sid2: int in _terrain_touched_settle:
			if _settle_nodes.has(sid2) and not _settle_dirty.has(sid2):
				_settle_dirty.append(sid2)
		_terrain_touched_settle.clear()
		_start_vegetation_refresh()
	_update_marker()


func sync_world() -> void:
	_poll_terrain_edits()
	if not _active or world == null or not _built:
		return
	# New or removed settlements.
	var ids: Dictionary = {}
	for s: SettlementState in world.settlements:
		ids[s.id] = true
		var sig: String = _settlement_signature(s)
		if str(_settle_sigs.get(s.id, "")) != sig:
			_settle_sigs[s.id] = sig
			if not _settle_dirty.has(s.id):
				_settle_dirty.append(s.id)
	for sid_v: Variant in _settle_nodes.keys():
		if not ids.has(int(sid_v)):
			_remove_settlement(int(sid_v))
	var csig: String = _compute_char_sig()
	if csig != _char_sig:
		_char_sig = csig
		_pending_char_rebuild = true


func _compute_char_sig() -> String:
	if world == null:
		return ""
	var parts: PackedStringArray = []
	for s: SettlementState in world.settlements:
		var roster: PackedStringArray = []
		var living_n: int = 0
		var roster_all: Array = []
		if s.citizens is Array:
			roster_all.append_array(s.citizens)
		if s.household_members is Array:
			roster_all.append_array(s.household_members)
		for cv: Variant in roster_all:
			if typeof(cv) != TYPE_DICTIONARY:
				continue
			var cd: Dictionary = cv
			if not bool(cd.get("alive", true)):
				continue
			living_n += 1
			var age: int = int(cd.get("age", 30))
			var age_bucket: int = 0 if age < 16 else (1 if age < 60 else 2)
			var rt: Dictionary = cd.get("routine", {}) if typeof(cd.get("routine")) == TYPE_DICTIONARY else {}
			var rplaces: PackedStringArray = []
			for per: String in CitizenLife.PERIODS:
				var pe: Dictionary = rt.get(per, {}) if typeof(rt.get(per)) == TYPE_DICTIONARY else {}
				rplaces.append("%s/%s" % [str(pe.get("place", "")), str(pe.get("activity", ""))])
			roster.append("%d:%d:%d:%s:%s:%s:%s" % [int(cd.get("id", -1)), int(cd.get("look", 0)), age_bucket, str(cd.get("occupation", "")), str(cd.get("class_id", "")), str(cd.get("workplace", "")), "|".join(rplaces)])
		parts.append("%d:%d:%d:%s:%s" % [s.id, living_n, s.civ_id, s.tier, ";".join(roster)])
	return ",".join(parts)


func _remove_settlement(sid: int) -> void:
	var rec: Dictionary = _settle_nodes.get(sid, {})
	if rec.is_empty():
		return
	var node: Node = rec.get("node")
	if node != null and is_instance_valid(node):
		node.queue_free()
	for f: Dictionary in rec.get("flags", []):
		var fn: Node = f.get("node")
		if fn != null and is_instance_valid(fn):
			fn.queue_free()
	for p: Node in rec.get("particles", []):
		if p != null and is_instance_valid(p):
			p.queue_free()
	_settle_nodes.erase(sid)


func _rebuild_settlement(s: SettlementState) -> void:
	if world == null or terrain == null or host_map == null:
		return
	var feat: Dictionary = host_map._settle_feat.get(s.id, {})
	if feat.is_empty():
		return
	_remove_settlement(s.id)
	var res: Dictionary = BuildingKit3D.build_settlement(world, s, feat, terrain, quality)
	var rec: Dictionary = {"node": null, "flags": [], "particles": [], "footprints": [], "center": Vector2.ZERO, "sr": 10.0}
	var r_s: RegionState = world.region(s.region_id)
	if r_s == null:
		_settle_nodes[s.id] = rec
		return
	var c_map: Vector2 = TerrainKit3D.base_center(r_s)
	var sr: float = TerrainKit3D.settle_radius_px(s)
	var o: Vector3 = _map_origin()
	rec["center"] = c_map
	rec["sr"] = sr
	var cy: float = maxf(0.85, terrain.height_at(c_map.x, c_map.y))
	# --- Merged town mesh ---
	var mesh: ArrayMesh = res.get("mesh")
	if mesh != null:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Settlement_%d" % s.id
		mi.mesh = mesh
		mi.material_override = mat_world
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (shadows_enabled and not _dyn_shadows_off) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 2200.0
		settle_root.add_child(mi)
		rec["node"] = mi
	# --- Windmill sails ---
	for f_v: Variant in res.get("flags", []):
		var f: Dictionary = f_v
		if str(f.get("type", "")) == "mill":
			var radius: float = float(f.get("radius", 2.6))
			var sm: MeshInstance3D = MeshInstance3D.new()
			sm.name = "MillSails"
			sm.mesh = _make_sail_mesh(radius)
			sm.material_override = mat_world
			sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows_enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var hub: Vector3 = f.get("hub", Vector3.ZERO)
			var fyaw: float = float(f.get("yaw", 0.0))
			sm.transform = Transform3D(Basis(Vector3.UP, fyaw), hub)
			settle_root.add_child(sm)
			rec["flags"].append({"node": sm, "hub": hub, "yaw": fyaw, "speed": float(f.get("speed", 0.6)), "angle": float(s.id) * 0.7, "type": "mill"})
	# --- Chimney smoke ---
	var vents: Array = res.get("smoke", [])
	if not reduced_motion and quality != "low" and not vents.is_empty():
		var max_vents: int = 2 if quality == "high" else 1
		for vi: int in range(mini(max_vents, vents.size())):
			var p: CPUParticles3D = _make_smoke_particles(vents[vi])
			if p != null:
				fx_root.add_child(p)
				rec["particles"].append(p)
	# --- Footprints for picking ---
	for fp_v: Variant in res.get("footprints", []):
		var fp: Dictionary = fp_v
		(fp as Dictionary)["sid"] = s.id
		rec["footprints"].append(fp)
	_settle_nodes[s.id] = rec
	# Anchors for people (map coordinates).
	var anchors: Dictionary = {"home": [], "work": [], "field": [], "plaza": c_map + Vector2(cos(1.1), sin(1.1)) * sr * 0.1, "sr": sr, "center": c_map}
	for fp2_v: Variant in rec["footprints"]:
		var fp2: Dictionary = fp2_v
		var wpos: Vector3 = fp2.get("pos", Vector3.ZERO)
		var mp: Vector2 = Vector2(wpos.x - o.x, wpos.z - o.z)
		var bid: String = str(fp2.get("bid", ""))
		if bid == "house":
			(anchors["home"] as Array).append(mp)
		elif bid.begins_with("monument:"):
			continue
		elif bid in ["cropland", "market_garden", "orchard", "pasture"]:
			(anchors["field"] as Array).append(mp)
		else:
			(anchors["work"] as Array).append(mp)
	_settle_anchors[s.id] = anchors


func _make_sail_mesh(radius: float) -> ArrayMesh:
	var k: MeshKit3D = MeshKit3D.new(false)
	var wood: Color = Color(0.36, 0.26, 0.17)
	var cloth: Color = Color(0.88, 0.83, 0.72)
	k.tube(Vector3(0.0, 0.0, 0.0), 0.16, Vector3(0.0, 0.0, 0.42), 0.12, 8, wood.darkened(0.1))
	for i: int in range(4):
		var ang: float = float(i) * PI * 0.5 + 0.35
		var dir: Vector3 = Vector3(sin(ang), cos(ang), 0.0)
		var side: Vector3 = Vector3(dir.y, -dir.x, 0.0)
		var inner: float = radius * 0.24
		var outer: float = radius * 0.96
		var w: float = radius * 0.17
		var z0: float = 0.14
		# Spar.
		k.tube(dir * inner + Vector3(0.0, 0.0, z0), 0.045, dir * outer + Vector3(0.0, 0.0, z0), 0.036, 5, wood)
		# Frame rails.
		var p_in_l: Vector3 = dir * inner - side * w + Vector3(0.0, 0.0, z0)
		var p_in_r: Vector3 = dir * inner + side * w + Vector3(0.0, 0.0, z0)
		var p_out_l: Vector3 = dir * outer - side * w + Vector3(0.0, 0.0, z0)
		var p_out_r: Vector3 = dir * outer + side * w + Vector3(0.0, 0.0, z0)
		k.tube(p_in_l, 0.03, p_out_l, 0.03, 4, wood.lightened(0.08))
		k.tube(p_in_r, 0.03, p_out_r, 0.03, 4, wood.lightened(0.08))
		k.tube(p_out_l, 0.03, p_out_r, 0.03, 4, wood.lightened(0.08))
		# Sail cloth: check winding against +Z and add both sides.
		var a: Vector3 = p_in_l + Vector3(0.0, 0.0, 0.02)
		var b: Vector3 = p_out_l + Vector3(0.0, 0.0, 0.02)
		var c: Vector3 = p_out_r + Vector3(0.0, 0.0, 0.02)
		var e: Vector3 = p_in_r + Vector3(0.0, 0.0, 0.02)
		var n: Vector3 = (c - a).cross(b - a)
		if n.z >= 0.0:
			k.quad(a, b, c, e, cloth)
			k.quad(e, c, b, a, cloth.darkened(0.12))
		else:
			k.quad(e, c, b, a, cloth)
			k.quad(a, b, c, e, cloth.darkened(0.12))
	return k.commit()


## CPU particles keep chimney smoke working on every renderer, including
## GL Compatibility on Windows and WebGL 2 where GPU particles are limited.
func _disaster_fx_signature() -> String:
	if world == null:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for r: RegionState in world.regions:
		if r.anomaly == "wildfire":
			parts.append("%d:%d" % [r.id, int(round(r.anomaly_severity * 10.0))])
	return ",".join(parts)


## Rebuilds simple fire and smoke columns when burning districts change.
func _refresh_disaster_fx() -> void:
	if fx_root == null or world == null or terrain == null:
		return
	var sig: String = _disaster_fx_signature()
	if sig == _disaster_fx_sig:
		return
	_disaster_fx_sig = sig
	for n: Node in fx_root.get_children():
		if str(n.name).begins_with("Disaster_"):
			fx_root.remove_child(n)
			n.queue_free()
	if sig == "":
		return
	var fx_on: bool = not reduced_motion and quality != "low"
	var origin: Vector3 = _map_origin()
	for r: RegionState in world.regions:
		if r.anomaly != "wildfire":
			continue
		var c_map: Vector2 = TerrainKit3D.base_center(r)
		var base_pos: Vector3 = Vector3(origin.x + c_map.x, maxf(0.85, terrain.height_at(c_map.x, c_map.y)), origin.z + c_map.y)
		var smoke: CPUParticles3D = _make_wildfire_smoke_particles(base_pos + Vector3(0.0, 2.4, 0.0))
		smoke.name = "Disaster_Smoke_%d" % r.id
		smoke.emitting = fx_on
		smoke.visible = fx_on
		fx_root.add_child(smoke)
		var flame: CPUParticles3D = _make_wildfire_flame_particles(base_pos + Vector3(0.0, 1.0, 0.0))
		flame.name = "Disaster_Flame_%d" % r.id
		flame.emitting = fx_on
		flame.visible = fx_on
		fx_root.add_child(flame)


func _make_wildfire_flame_particles(pos: Vector3) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.amount = 26
	p.lifetime = 1.6
	p.preprocess = 1.0
	p.randomness = 0.5
	p.explosiveness = 0.0
	p.fixed_fps = 30
	p.position = pos
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-20.0, -2.0, -20.0), Vector3(40.0, 30.0, 40.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 5.5
	p.direction = Vector3(0.1, 1.0, 0.05)
	p.spread = 24.0
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0.35, 0.8, 0.2)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.6
	p.angle_min = -180.0
	p.angle_max = 180.0
	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0.0, 0.55))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1.0, 0.15))
	p.scale_amount_curve = curve
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(1.0, 0.86, 0.36, 0.95))
	grad.set_color(1, Color(0.7, 0.12, 0.03, 0.0))
	p.color_ramp = grad
	p.color = Color(1.0, 1.0, 1.0, 1.0)
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(2.4, 2.4)
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.vertex_color_use_as_albedo = true
	fm.albedo_texture = soft_dot_tex
	fm.albedo_color = Color(1.0, 0.6, 0.22, 0.9)
	fm.disable_receive_shadows = true
	qm.material = fm
	p.mesh = qm
	return p


func _make_wildfire_smoke_particles(pos: Vector3) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.amount = 28
	p.lifetime = 7.5
	p.preprocess = 3.0
	p.randomness = 0.7
	p.explosiveness = 0.0
	p.fixed_fps = 24
	p.position = pos
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-26.0, -2.0, -26.0), Vector3(52.0, 60.0, 52.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 5.0
	p.direction = Vector3(0.24, 1.0, 0.12)
	p.spread = 10.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 2.8
	p.gravity = Vector3(0.35, 0.22, 0.15)
	p.scale_amount_min = 1.3
	p.scale_amount_max = 2.4
	p.angle_min = -180.0
	p.angle_max = 180.0
	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0.0, 0.35))
	curve.add_point(Vector2(0.35, 1.0))
	curve.add_point(Vector2(1.0, 2.6))
	p.scale_amount_curve = curve
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.85))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	p.color_ramp = grad
	p.color = Color(0.22, 0.19, 0.17, 0.95)
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(4.0, 4.0)
	var sm: StandardMaterial3D = StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = soft_dot_tex
	sm.albedo_color = Color(0.85, 0.82, 0.78, 0.8)
	sm.disable_receive_shadows = true
	qm.material = sm
	p.mesh = qm
	return p


func _make_smoke_particles(pos: Vector3) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = 9
	p.lifetime = 4.5
	p.preprocess = 2.5
	p.randomness = 0.6
	p.explosiveness = 0.0
	p.fixed_fps = 30
	p.emitting = true
	p.position = pos
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-5.0, -1.0, -5.0), Vector3(10.0, 16.0, 10.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.direction = Vector3(0.25, 1.0, 0.1)
	p.spread = 14.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0.32, 0.22, 0.12)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	p.angle_min = -180.0
	p.angle_max = 180.0
	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0.0, 0.35))
	curve.add_point(Vector2(0.35, 1.0))
	curve.add_point(Vector2(1.0, 2.0))
	p.scale_amount_curve = curve
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.55))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	p.color_ramp = grad
	p.color = Color(1.0, 1.0, 1.0, 1.0)
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(1.25, 1.25)
	var sm: StandardMaterial3D = StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = soft_dot_tex
	sm.albedo_color = Color(0.9, 0.88, 0.84, 0.42)
	sm.disable_receive_shadows = true
	qm.material = sm
	p.mesh = qm
	return p


# -------------------------------------------------------------- CHARACTERS --

func _get_char_mesh(variant: String, head_idx: int = 0) -> ArrayMesh:
	var key: String = "%s|%d" % [variant, head_idx]
	if not _char_meshes.has(key):
		_char_meshes[key] = CharacterKit3D.build_variant(variant, head_idx)
	return _char_meshes[key]


func _get_char_material(variant: String) -> ShaderMaterial:
	if _char_mats.has(variant):
		return _char_mats[variant]
	var m: ShaderMaterial = mat_char_base.duplicate() as ShaderMaterial
	m.set_shader_parameter("palette_tex", _palette_tex)
	m.set_shader_parameter("palette_pixels", 4096.0)
	if variant == "child":
		m.set_shader_parameter("hip_y", 0.58)
		m.set_shader_parameter("shoulder_y", 0.95)
	else:
		m.set_shader_parameter("hip_y", 0.9)
		m.set_shader_parameter("shoulder_y", 1.385)
	_char_mats[variant] = m
	return m


func _build_characters() -> void:
	_free_children(char_root)
	_chars.clear()
	_char_mms.clear()
	_char_nodes.clear()
	_char_variant_counts = [0, 0, 0, 0, 0, 0, 0, 0]
	_char_mats.clear()
	if world == null or terrain == null:
		return
	var low_q: bool = quality == "low" or not rich_people
	_last_char_quality_low = low_q
	var o: Vector3 = _map_origin()
	var palettes: Array = []
	var buckets: Dictionary = {}       # "variant|head" -> Array of state dicts
	var bucket_order: Array[String] = []
	for s: SettlementState in world.settlements:
		var r_s: RegionState = world.region(s.region_id)
		if r_s == null:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		var anchors: Dictionary = _settle_anchors.get(s.id, {})
		if anchors.is_empty():
			var c_fb: Vector2 = TerrainKit3D.base_center(r_s)
			anchors = {"home": [], "work": [], "field": [], "plaza": c_fb, "sr": TerrainKit3D.settle_radius_px(s), "center": c_fb}
			_settle_anchors[s.id] = anchors
		var center: Vector2 = anchors["center"]
		var sr: float = float(anchors.get("sr", 12.0))
		var homes: Array = anchors.get("home", [])
		var works: Array = anchors.get("work", [])
		var fields: Array = anchors.get("field", [])
		var plaza: Vector2 = anchors.get("plaza", center)
		# Real, selectable citizens.
		var real_count: int = 0
		var people_all: Array = []
		if s.citizens is Array:
			people_all.append_array(s.citizens)
		if s.household_members is Array:
			people_all.append_array(s.household_members)
		for c_v: Variant in people_all:
			if typeof(c_v) != TYPE_DICTIONARY:
				continue
			var cit: Dictionary = c_v
			if not bool(cit.get("alive", true)):
				continue
			real_count += 1
			var look: int = int(cit.get("look", 1))
			var app: Dictionary = CharacterKit3D.appearance(cit, civ, r_s)
			var vname: String = str(app["variant"])
			var vi: int = CharacterKit3D.variant_index(vname)
			var head_i: int = int(app.get("head", 0)) % CharacterKit3D.head_count(vname)
			var palette_index: int = mini(palettes.size(), 511)
			palettes.append(app["colors"])
			var rngc: RandomNumberGenerator = RandomNumberGenerator.new()
			rngc.seed = look * 31 + s.id * 7
			var pos: Vector2 = _spot_near(center, sr, rngc, homes, look)
			var scale_y: float = rngc.randf_range(0.94, 1.04)
			if str(app["variant"]) == "child":
				scale_y = rngc.randf_range(0.95, 1.05)
			elif str(app["variant"]) == "elder":
				scale_y = rngc.randf_range(0.9, 0.97)
			var scale_x: float = rngc.randf_range(0.92, 1.06)
			var state: Dictionary = _make_char_state(s.id, int(cit.get("id", -1)), vi, palette_index, bucket_order, pos, center, sr, homes, works, fields, plaza, Vector3(scale_x, scale_y, scale_x), rngc, str(cit.get("occupation", "")).to_lower())
			state["variant_name"] = vname
			state["head"] = head_i
			state["routine"] = cit.get("routine", {}) if typeof(cit.get("routine")) == TYPE_DICTIONARY else {}
			state["life_stage"] = str(cit.get("life_stage", "Adult"))
			var cid_i: int = int(cit.get("id", 0))
			state["home_spot"] = (homes[absi(cid_i) % homes.size()] + Vector2(rngc.randf_range(-0.5, 0.5), rngc.randf_range(1.0, 1.8))) if not homes.is_empty() else center + Vector2(0.4, 0.4)
			state["work_spot"] = (works[absi(cid_i * 3 + 1) % works.size()] + Vector2(rngc.randf_range(1.4, 2.6), rngc.randf_range(1.0, 2.0))) if not works.is_empty() else center + Vector2(-0.6, 0.6)
			state["field_spot"] = (fields[absi(cid_i * 5 + 2) % fields.size()] + Vector2(rngc.randf_range(-1.2, 1.2), rngc.randf_range(-1.2, 1.2))) if not fields.is_empty() else state["work_spot"]
			var bkey: String = "%s|%d" % [vname, head_i]
			if not buckets.has(bkey):
				buckets[bkey] = []
				bucket_order.append(bkey)
			_char_variant_counts[vi] += 1
			(buckets[bkey] as Array).append(state)
		# Extra townsfolk make the streets feel alive (not selectable).
		if not low_q and show_citizens:
			var rank: int = BuildingKit3D._tier_rank(s.tier)
			var extra_n: int = clampi(rank + int(s.population / 150.0), 0, 5 if quality == "high" else 3)
			var jobs: Array = ["Farmer", "Laborer", "Artisan", "Merchant", "Herder", "Carpenter", "Baker", "Weaver", "Scholar", "Healer", "Porter", "Guard"]
			var classes: Array = ["farmers", "laborers", "artisans", "merchants", "farmers", "artisans", "farmers"]
			for ex: int in range(extra_n):
				var rngx: RandomNumberGenerator = RandomNumberGenerator.new()
				rngx.seed = hash("wextra:%d:%d:%d:%d" % [world.seed_value, s.id, ex, s.civ_id])
				var look_x: int = rngx.randi_range(1, 9999)
				var fake: Dictionary = {"look": look_x, "age": rngx.randi_range(17, 64), "occupation": str(jobs[rngx.randi_range(0, jobs.size() - 1)]), "class_id": str(classes[rngx.randi_range(0, classes.size() - 1)])}
				var appx: Dictionary = CharacterKit3D.appearance(fake, civ, r_s)
				var vnamex: String = str(appx["variant"])
				if vnamex == "armor" and rngx.randf() < 0.6:
					vnamex = "tunic"
				var vix: int = CharacterKit3D.variant_index(vnamex)
				var headx: int = int(appx.get("head", 0)) % CharacterKit3D.head_count(vnamex)
				var palette_index_x: int = mini(palettes.size(), 511)
				palettes.append(appx["colors"])
				var posx: Vector2 = _spot_near(center, sr, rngx, homes, look_x)
				var sx: float = rngx.randf_range(0.92, 1.05)
				var statex: Dictionary = _make_char_state(s.id, -1, vix, palette_index_x, bucket_order, posx, center, sr, homes, works, fields, plaza, Vector3(sx, rngx.randf_range(0.94, 1.04), sx), rngx, str(fake["occupation"]).to_lower())
				statex["variant_name"] = vnamex
				statex["head"] = headx
				var bkeyx: String = "%s|%d" % [vnamex, headx]
				if not buckets.has(bkeyx):
					buckets[bkeyx] = []
					bucket_order.append(bkeyx)
				_char_variant_counts[vix] += 1
				(buckets[bkeyx] as Array).append(statex)
	if palettes.is_empty():
		_palette_tex = CharacterKit3D.build_palette_texture([[
			Color(0.9, 0.74, 0.6), Color(0.5, 0.42, 0.3), Color(0.3, 0.28, 0.25), Color(0.2, 0.14, 0.09),
			Color(0.5, 0.38, 0.24), Color(0.16, 0.12, 0.1), Color(0.88, 0.85, 0.78), Color(0.8, 0.7, 0.45)]])
	else:
		_palette_tex = CharacterKit3D.build_palette_texture(palettes)
	for bkey2: String in bucket_order:
		var states: Array = buckets[bkey2]
		if states.is_empty():
			continue
		var bparts: PackedStringArray = bkey2.split("|")
		var variant: String = bparts[0]
		var head_i2: int = int(bparts[1])
		var vi_b: int = CharacterKit3D.variant_index(variant)
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		# See _add_chunk_multimesh: white instance colours keep vertex colours
		# correct in the Compatibility renderer when custom data is enabled.
		mm.use_colors = true
		mm.mesh = _get_char_mesh(variant, head_i2)
		mm.instance_count = states.size()
		for ci0: int in range(states.size()):
			mm.set_instance_color(ci0, Color(1.0, 1.0, 1.0))
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "People_%s_%d" % [variant, head_i2]
		mmi.multimesh = mm
		mmi.material_override = _get_char_material(variant)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (shadows_enabled and not _dyn_shadows_off) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-map_w * 0.5 - 20.0, -6.0, -map_h * 0.5 - 20.0), Vector3(map_w + 40.0, 70.0, map_h + 40.0))
		mmi.visibility_range_end = 2200.0
		char_root.add_child(mmi)
		var bucket_index: int = _char_mms.size()
		_char_mms.append(mm)
		_char_nodes.append(mmi)
		for ci: int in range(states.size()):
			var st: Dictionary = states[ci]
			st["mm_index"] = ci
			st["variant_index"] = vi_b
			st["mm_bucket"] = bucket_index
			_chars.append(st)
	char_root.visible = show_citizens
	# First placement.
	# (states were appended to _chars in variant order, matching mm_index.)
	_update_characters(0.0, true)


func _spot_near(center: Vector2, sr: float, rng: RandomNumberGenerator, homes: Array, look: int) -> Vector2:
	if not homes.is_empty() and look % 3 != 0:
		var hpos: Vector2 = homes[abs(look) % homes.size()]
		var off: Vector2 = Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(1.5, 3.2))
		return hpos + off
	var a: float = rng.randf_range(0.0, TAU)
	var d: float = sqrt(rng.randf()) * sr * 0.62
	return center + Vector2(cos(a), sin(a)) * d


func _make_char_state(sid: int, cid: int, vi: int, palette_index: int, _buckets: Array, pos: Vector2, center: Vector2, sr: float, homes: Array, works: Array, fields: Array, plaza: Vector2, scale_v: Vector3, rng: RandomNumberGenerator, occupation: String) -> Dictionary:
	var speed: float = rng.randf_range(1.05, 1.45)
	if vi == CharacterKit3D.variant_index("elder"):
		speed *= 0.72
	elif vi == CharacterKit3D.variant_index("child"):
		speed *= 0.95
	elif vi == CharacterKit3D.variant_index("armor"):
		speed *= 0.95
	return {
		"sid": sid, "cid": cid, "palette": palette_index, "variant": vi, "mm_index": 0, "variant_index": vi, "mm_bucket": 0,
		"pos": pos, "target": pos, "yaw": rng.randf_range(0.0, TAU), "speed": speed, "phase": rng.randf_range(0.0, TAU),
		"walk": 0.0, "work": 0.0, "mode": "idle", "timer": rng.randf_range(0.3, 5.0), "next_work": false,
		"scale": scale_v, "rng": rng, "center": center, "sr": sr, "homes": homes, "works": works, "fields": fields,
		"plaza": plaza, "occupation": occupation, "last_step_work": 0.0,
		"routine": {}, "life_stage": "", "home_spot": pos, "work_spot": pos, "field_spot": pos,
	}


func _update_characters(delta: float, force_place: bool = false) -> void:
	if _chars.is_empty() or terrain == null:
		return
	if not force_place and not show_citizens:
		return
	var o: Vector3 = _map_origin()
	var anim: float = 0.0 if reduced_motion else 1.0
	var delta_anim: float = delta * anim
	if not force_place and delta_anim > 0.0:
		_char_day_phase = fmod(_char_day_phase + delta_anim / 32.0, 1.0)
		var new_period: int = int(_char_day_phase * 6.0) % 6
		if new_period != _char_period_idx:
			_char_period_idx = new_period
			for st_p: Dictionary in _chars:
				if int(st_p.get("cid", -1)) >= 0:
					st_p["timer"] = 0.0
	# Advance behaviour only when animating; force_place writes the first pose.
	for st: Dictionary in _chars:
		if not force_place and delta_anim > 0.0:
			var rng: RandomNumberGenerator = st["rng"]
			st["timer"] = float(st["timer"]) - delta_anim
			if str(st["mode"]) == "walk":
				var pos: Vector2 = st["pos"]
				var target: Vector2 = st["target"]
				var to: Vector2 = target - pos
				var dist: float = to.length()
				if dist <= 0.22:
					st["pos"] = target
					st["mode"] = "work" if bool(st["next_work"]) else "idle"
					st["work"] = 1.0 if bool(st["next_work"]) else 0.0
					st["timer"] = rng.randf_range(3.0, 7.5) if bool(st["next_work"]) else rng.randf_range(1.2, 4.5)
				else:
					var dir: Vector2 = to / dist
					var step: float = minf(dist, float(st["speed"]) * delta_anim)
					st["pos"] = pos + dir * step
					st["yaw"] = atan2(dir.x, dir.y)
					st["phase"] = fmod(float(st["phase"]) + step * 4.4, TAU)
					st["walk"] = minf(1.0, float(st["walk"]) + delta_anim * 6.0)
					st["work"] = maxf(0.0, float(st["work"]) - delta_anim * 4.0)
			else:
				var is_work: bool = str(st["mode"]) == "work"
				st["walk"] = maxf(0.0, float(st["walk"]) - delta_anim * 5.0)
				st["work"] = minf(1.0, float(st["work"]) + delta_anim * 4.0) if is_work else maxf(0.0, float(st["work"]) - delta_anim * 4.0)
				st["phase"] = fmod(float(st["phase"]) + delta_anim * (2.3 if is_work else 0.85), TAU)
				if float(st["timer"]) <= 0.0:
					_pick_char_target(st, rng)
		# Write transform + custom data.
		var p: Vector2 = st["pos"]
		var h: float = terrain.height_at(clampf(p.x, 0.0, map_w), clampf(p.y, 0.0, map_h))
		var wp: Vector3 = Vector3(o.x + p.x, h + 0.02, o.z + p.y)
		var sc: Vector3 = st["scale"]
		var bs: Basis = Basis(Vector3.UP, float(st["yaw"])).scaled(sc)
		var mb: int = int(st.get("mm_bucket", -1))
		if mb >= 0 and mb < _char_mms.size() and _char_mms[mb] != null:
			var mm: MultiMesh = _char_mms[mb]
			var idx: int = int(st["mm_index"])
			if idx < mm.instance_count:
				mm.set_instance_transform(idx, Transform3D(bs, wp))
				mm.set_instance_custom_data(idx, Color(float(st["phase"]), float(st["walk"]), float(st["palette"]), float(st["work"])))


func _pick_char_target(st: Dictionary, rng: RandomNumberGenerator) -> void:
	var center: Vector2 = st["center"]
	var sr: float = st["sr"]
	var pos: Vector2 = st["pos"]
	var homes: Array = st["homes"]
	var works: Array = st["works"]
	var fields: Array = st["fields"]
	# Real citizens follow their own daily routine and season of life.
	var routine: Dictionary = st.get("routine", {}) if typeof(st.get("routine")) == TYPE_DICTIONARY else {}
	if int(st.get("cid", -1)) >= 0 and not routine.is_empty():
		var period_key: String = CitizenLife.PERIODS[clampi(_char_period_idx, 0, 5)]
		var entry: Dictionary = routine.get(period_key, {}) if typeof(routine.get(period_key)) == TYPE_DICTIONARY else {}
		var place: String = str(entry.get("place", "home"))
		var target_r: Vector2 = st.get("home_spot", center)
		var is_work_r: bool = bool(entry.get("work", false))
		match place:
			"field":
				target_r = st.get("field_spot", center)
				if not fields.is_empty() and int(st.get("cid", 0)) % 2 == 0:
					target_r = fields[absi(int(st.get("cid", 0))) % fields.size()] + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
			"work", "quarry":
				target_r = st.get("work_spot", center)
				if not works.is_empty() and int(st.get("cid", 0)) % 3 == 0:
					target_r = works[absi(int(st.get("cid", 0)) * 3 + 1) % works.size()] + Vector2(rng.randf_range(1.2, 2.4), rng.randf_range(0.8, 1.8))
			"market", "plaza":
				target_r = Vector2(st.get("plaza", center)) + Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.4, 1.4))
			"school", "library", "hospital", "council":
				target_r = st.get("work_spot", center) if not works.is_empty() else Vector2(st.get("plaza", center)) + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
			_:
				target_r = st.get("home_spot", center) + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.5))
		var from_c2: Vector2 = target_r - center
		if from_c2.length() > sr * 0.95:
			target_r = center + from_c2.normalized() * sr * 0.95
		if target_r.distance_to(pos) < 0.6:
			target_r += Vector2(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.9, 0.9))
		st["target"] = target_r
		st["mode"] = "walk"
		st["next_work"] = is_work_r
		st["walk"] = 0.0
		st["work"] = 0.0
		st["timer"] = 30.0
		return
	var roll: float = rng.randf()
	var home_pos: Vector2 = center + Vector2(cos(1.1), sin(1.1)) * sr * 0.2
	if not homes.is_empty():
		home_pos = homes[rng.randi_range(0, homes.size() - 1)]
	var target: Vector2 = home_pos
	var is_work: bool = false
	var job: String = str(st["occupation"])
	var field_job: bool = job.contains("farm") or job.contains("herd") or job.contains("plough") or job.contains("grower") or job.contains("shepherd")
	var work_job: bool = job.contains("smith") or job.contains("baker") or job.contains("carpenter") or job.contains("weaver") or job.contains("mason") or job.contains("tailor") or job.contains("artisan") or job.contains("potter") or job.contains("brewer") or job.contains("merchant") or job.contains("trade")
	if roll < 0.36 and (field_job or work_job):
		if field_job and not fields.is_empty():
			target = fields[rng.randi_range(0, fields.size() - 1)] + Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.4, 1.4))
			is_work = true
		elif not works.is_empty():
			target = works[rng.randi_range(0, works.size() - 1)] + Vector2(rng.randf_range(1.4, 2.8), rng.randf_range(1.0, 2.2))
			is_work = true
	elif roll < 0.58:
		target = st["plaza"] + Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.6, 1.6))
		is_work = false
	elif roll < 0.8:
		target = home_pos + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(1.2, 1.9))
		is_work = false
	else:
		# Stroll toward another building or the edge of town.
		if not works.is_empty() and rng.randf() < 0.5:
			target = works[rng.randi_range(0, works.size() - 1)] + Vector2(rng.randf_range(1.6, 3.0), rng.randf_range(1.2, 2.6))
		else:
			var a: float = rng.randf_range(0.0, TAU)
			target = center + Vector2(cos(a), sin(a)) * sr * rng.randf_range(0.45, 0.78)
		is_work = false
	# Keep targets inside the settlement clearing.
	var from_c: Vector2 = target - center
	if from_c.length() > sr * 0.95:
		target = center + from_c.normalized() * sr * 0.95
	if target.distance_to(pos) < 1.2:
		var a2: float = rng.randf_range(0.0, TAU)
		target = center + Vector2(cos(a2), sin(a2)) * sr * 0.45
	st["target"] = target
	st["mode"] = "walk"
	st["next_work"] = is_work
	st["walk"] = 0.0
	st["work"] = 0.0
	st["timer"] = 30.0


func citizen_map_pos(_sid: int, cid: int) -> Vector2:
	for st: Dictionary in _chars:
		if int(st["cid"]) == cid:
			return st["pos"]
	return Vector2(-1.0, -1.0)


func _char_screen_pos(st: Dictionary) -> Vector2:
	var p: Vector2 = st["pos"]
	var h: float = terrain.height_at(clampf(p.x, 0.0, map_w), clampf(p.y, 0.0, map_h))
	var o: Vector3 = _map_origin()
	var feet: Vector3 = Vector3(o.x + p.x, h, o.z + p.y)
	var head: Vector3 = feet + Vector3(0.0, 1.7 * float((st["scale"] as Vector3).y), 0.0)
	return project_world(feet.lerp(head, 0.55))


func citizen_at_screen(pos: Vector2) -> int:
	if world == null or chars_empty() or not show_citizens or not _built:
		return -1
	var best: int = -1
	var best_d: float = 1e9
	for st: Dictionary in _chars:
		if int(st["cid"]) < 0:
			continue
		var p: Vector2 = st["pos"]
		var h: float = terrain.height_at(clampf(p.x, 0.0, map_w), clampf(p.y, 0.0, map_h))
		var o: Vector3 = _map_origin()
		var feet: Vector3 = Vector3(o.x + p.x, h, o.z + p.y)
		var head: Vector3 = feet + Vector3(0.0, 1.75 * float((st["scale"] as Vector3).y), 0.0)
		var sp_f: Vector2 = project_world(feet)
		if sp_f.x < -9000.0:
			continue
		var sp_h: Vector2 = project_world(head)
		var px_h: float = sp_f.distance_to(sp_h)
		if px_h < 5.0:
			continue
		var thr: float = clampf(px_h * 0.7, 7.0, 42.0)
		var d: float = sp_f.lerp(sp_h, 0.55).distance_to(pos)
		if d < thr and d < best_d:
			best_d = d
			best = int(st["cid"])
	return best


func chars_empty() -> bool:
	return _chars.is_empty()


func building_at_screen(pos: Vector2) -> Array:
	if not _built or world == null:
		return []
	var best: Array = []
	var best_d: float = 1e9
	for sid_v: Variant in _settle_nodes:
		var rec: Dictionary = _settle_nodes[sid_v]
		var sr: float = float(rec.get("sr", 10.0))
		var c_map: Vector2 = rec.get("center", Vector2.ZERO)
		var cs: Vector2 = project_map(c_map.x, c_map.y, 0.0)
		if cs.x < -9000.0:
			continue
		if cs.distance_to(pos) > sr * 3.2 * maxf(1.0, host_map.zoom / maxf(host_map.fit_zoom, 0.001)):
			# Cheap reject; generous because perspective compresses far towns.
			if cs.distance_to(pos) > 520.0:
				continue
		for fp_v: Variant in rec.get("footprints", []):
			var fp: Dictionary = fp_v
			var wp: Vector3 = fp.get("pos", Vector3.ZERO)
			var p1: Vector2 = project_world(wp)
			if p1.x < -9000.0:
				continue
			if absf(p1.x - pos.x) > 90.0 or absf(p1.y - pos.y) > 90.0:
				continue
			var rad_w: float = float(fp.get("radius", 2.2))
			var p2: Vector2 = project_world(wp + Vector3(rad_w, 0.0, 0.0))
			var rad_px: float = maxf(9.0, p1.distance_to(p2) * 1.15)
			var d: float = p1.distance_to(pos)
			if d < rad_px and d < best_d:
				# Prefer smaller footprints over the whole-settlement fallback marker.
				var score: float = d - rad_px * 0.15
				if score < best_d:
					best_d = score
					best = [int(fp.get("sid", sid_v)), str(fp.get("bid", ""))]
	return best


# ----------------------------------------------------------------- UPDATE --

func _process(delta: float) -> void:
	if host_map == null or viewport == null:
		return
	_ensure_cam()
	if not _active or world == null:
		return
	# Keep the 3D layer aligned with the overlay when the window resizes.
	if size != host_map.size:
		position = Vector2.ZERO
		size = host_map.size
	var paused: bool = host_map.live_paused
	if not _built:
		return
	# Wildfire smoke and flames follow the districts that are burning now.
	_disaster_fx_timer -= delta
	if _disaster_fx_timer <= 0.0:
		_refresh_disaster_fx()
		_disaster_fx_timer = 0.5
	# God Mode terrain edits refresh in slices, also while a dialog pauses time.
	_poll_terrain_edits()
	if _terrain_patch_active:
		_step_terrain_patch()
	if _veg_refresh_active:
		_step_vegetation(3500)
	if paused:
		# While a dialog pauses the simulation, still finish pending town and
		# crowd rebuilds and keep the selection ring in step with the panel.
		if not _settle_dirty.is_empty():
			var sid_p: int = _settle_dirty.pop_front()
			var s_p: SettlementState = world.settlement(sid_p)
			if s_p != null:
				_rebuild_settlement(s_p)
			if _settle_dirty.is_empty():
				_pending_char_rebuild = true
		if _pending_char_rebuild and _settle_dirty.is_empty():
			_pending_char_rebuild = false
			_build_characters()
		_update_marker()
		return
	var dt: float = clampf(delta, 0.0, 0.05)
	_time += dt
	_sel_pulse = 0.5 + 0.5 * sin(_time * 3.0)
	# Pending settlement rebuilds (at most one per frame).
	if not _settle_dirty.is_empty():
		var sid: int = _settle_dirty.pop_front()
		var s: SettlementState = world.settlement(sid)
		if s != null:
			_rebuild_settlement(s)
		if _settle_dirty.is_empty():
			# Rebuild crowds only once every town has its new anchors.
			_pending_char_rebuild = true
	if _pending_char_rebuild and _settle_dirty.is_empty():
		_pending_char_rebuild = false
		_build_characters()
	# Windmill sails.
	if _anim_speed > 0.0 and not reduced_motion:
		for f_v: Variant in _settle_nodes.values():
			var rec: Dictionary = f_v
			for fl_v: Variant in rec.get("flags", []):
				var fl: Dictionary = fl_v
				var node: MeshInstance3D = fl.get("node")
				if node == null or not is_instance_valid(node):
					continue
				fl["angle"] = float(fl.get("angle", 0.0)) + dt * float(fl.get("speed", 0.6))
				var fyaw: float = float(fl.get("yaw", 0.0))
				node.transform = Transform3D(Basis(Vector3.UP, fyaw) * Basis(Vector3(0, 0, 1), float(fl["angle"])), fl.get("hub", Vector3.ZERO))
	_update_characters(dt)
	_update_marker()
	_update_governor(delta)


func _update_marker() -> void:
	if marker_node == null or host_map == null or world == null or not _built:
		return
	var sel: Dictionary = host_map.selected
	var t: String = str(sel.get("type", ""))
	var target_wp: Vector3 = Vector3.ZERO
	var radius: float = 4.0
	var col: Color = Color(1.0, 0.84, 0.48, 0.92)
	var found: bool = false
	match t:
		"settlement":
			var s: SettlementState = world.settlement(int(sel.get("id", -1)))
			if s != null:
				var r_s: RegionState = world.region(s.region_id)
				if r_s != null:
					var c: Vector2 = TerrainKit3D.base_center(r_s)
					target_wp = map_to_world(c.x, c.y, 0.28)
					radius = TerrainKit3D.settle_radius_px(s) * 1.04
					found = true
		"building":
			var sid_b: int = int(sel.get("sid", -1))
			var bid_b: String = str(sel.get("id", ""))
			var rec: Dictionary = _settle_nodes.get(sid_b, {})
			for fp_v: Variant in rec.get("footprints", []):
				var fp: Dictionary = fp_v
				if str(fp.get("bid", "")) == bid_b:
					var wp: Vector3 = fp.get("pos", Vector3.ZERO)
					target_wp = Vector3(wp.x, terrain.height_at(clampf(wp.x - _map_origin().x, 0.0, map_w), clampf(wp.z - _map_origin().z, 0.0, map_h)) + 0.3, wp.z)
					radius = float(fp.get("radius", 2.2)) * 1.12
					found = true
					break
		"citizen":
			var cp: Vector2 = citizen_map_pos(int(sel.get("sid", -1)), int(sel.get("id", -1)))
			if cp.x > -0.5:
				target_wp = map_to_world(cp.x, cp.y, 0.22)
				radius = 0.85
				found = true
		"region":
			var r2: RegionState = world.region(int(sel.get("id", -1)))
			if r2 != null:
				var c2: Vector2 = TerrainKit3D.base_center(r2)
				target_wp = map_to_world(c2.x, c2.y, 0.35)
				radius = 21.0
				col = Color(1.0, 0.84, 0.48, 0.8)
				found = true
		"civ", "religion":
			found = false
		"army":
			var a: ArmyState = world.army(int(sel.get("id", -1)))
			if a != null:
				var ra: RegionState = world.region(a.region_id)
				if ra != null:
					var ca: Vector2 = TerrainKit3D.base_center(ra)
					target_wp = map_to_world(ca.x, ca.y, 0.35)
					radius = 12.0
					col = Color(1.0, 0.45, 0.35, 0.9)
					found = true
		"battle":
			var b: BattleState = world.battle(int(sel.get("id", -1)))
			if b != null:
				var rb: RegionState = world.region(b.region_id)
				if rb != null:
					var cb: Vector2 = TerrainKit3D.base_center(rb)
					target_wp = map_to_world(cb.x, cb.y, 0.35)
					radius = 12.0
					col = Color(1.0, 0.36, 0.3, 0.92)
					found = true
		"revolt":
			var rv: RevoltState = world.revolt(int(sel.get("id", -1)))
			if rv != null:
				var cap: SettlementState = world.settlement(rv.capital_settlement_id)
				if cap != null:
					var rrv: RegionState = world.region(cap.region_id)
					if rrv != null:
						var crv: Vector2 = TerrainKit3D.base_center(rrv)
						target_wp = map_to_world(crv.x, crv.y, 0.35)
						radius = 12.0
						col = Color(1.0, 0.5, 0.3, 0.9)
						found = true
	if not found:
		marker_node.visible = false
		return
	marker_node.visible = true
	marker_node.position = target_wp
	var pulse: float = 1.0 + (0.025 * _sel_pulse if not reduced_motion else 0.0)
	marker_node.scale = Vector3(radius * pulse, 1.0, radius * pulse)
	marker_mat.albedo_color = col


func _update_governor(delta: float) -> void:
	if not auto_performance or DisplayServer.get_name() == "headless":
		return
	if _preset_low:
		return
	_gov_accum += delta
	_gov_frames += 1
	if _gov_accum < 1.0:
		return
	var avg_ms: float = _gov_accum / float(maxi(1, _gov_frames)) * 1000.0
	_gov_accum = 0.0
	_gov_frames = 0
	if avg_ms > 20.5:
		_gov_slow_streak += 1
		_gov_fast_streak = 0
		if _gov_slow_streak >= 2:
			_gov_slow_streak = 0
			_shed_load()
	else:
		_gov_slow_streak = 0
		if avg_ms < 12.5:
			_gov_fast_streak += 1
		else:
			_gov_fast_streak = 0
		if _gov_fast_streak >= 3:
			_gov_fast_streak = 0
			_restore_load()


func _shed_load() -> void:
	if _dyn_scale > 0.56:
		_dyn_scale = maxf(0.55, _dyn_scale - 0.08)
		_apply_quality_now()
		return
	if shadows_enabled and not _dyn_shadows_off:
		_dyn_shadows_off = true
		_apply_shadow_flags()


func _restore_load() -> void:
	if _dyn_scale < 1.0:
		_dyn_scale = minf(1.0, _dyn_scale + 0.05)
		_apply_quality_now()
	elif _dyn_shadows_off:
		_dyn_shadows_off = false
		_apply_shadow_flags()


func _apply_shadow_flags() -> void:
	if sun != null:
		sun.shadow_enabled = shadows_enabled and not _dyn_shadows_off
	if settle_root != null:
		for c: Node in settle_root.get_children():
			var gi: GeometryInstance3D = c as GeometryInstance3D
			if gi != null:
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (shadows_enabled and not _dyn_shadows_off) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if char_root != null:
		for c2: Node in char_root.get_children():
			var gi2: GeometryInstance3D = c2 as GeometryInstance3D
			if gi2 != null:
				gi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (shadows_enabled and not _dyn_shadows_off) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_apply_quality_now()


## Short diagnostic line for tests and the perf probe.
func stats() -> Dictionary:
	var tri: int = 0
	if terrain != null:
		tri += terrain.triangle_count()
	var mm_count: int = 0
	if veg_root != null:
		for c: Node in veg_root.get_children():
			var mmi: MultiMeshInstance3D = c as MultiMeshInstance3D
			if mmi != null and mmi.multimesh != null:
				mm_count += mmi.multimesh.instance_count
	return {
		"terrain_ready": terrain_ready, "built": _built, "terrain_tris": tri, "terrain_verts": terrain.surface_vertex_count() if terrain != null else 0,
		"vegetation_instances": mm_count, "settlements": _settle_nodes.size(), "characters": _chars.size(),
		"character_nodes": _char_nodes.size(), "char_variant_counts": _char_variant_counts.duplicate(), "quality": quality, "shadows": sun.shadow_enabled if sun != null else false,
		"render_scale": viewport.scaling_3d_scale if viewport != null else 1.0, "dyn_scale": _dyn_scale,
		"map_w": map_w, "map_h": map_h, "flags": _settle_nodes.size(),
		"terrain_patch_active": _terrain_patch_active, "terrain_patches": _terrain_patch_count,
		"vegetation_refresh_active": _veg_refresh_active,
		"river_districts": terrain.river_path_count() if terrain != null else 0,
		"river_mesh_tris": terrain.river_triangle_count() if terrain != null else 0,
	}
