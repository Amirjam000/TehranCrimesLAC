class_name PbrMaterials
extends RefCounted

# ==============================================================================
# High-Graphics PBR Material Library + Procedural Sky / Bloom / ACES Lighting
# ==============================================================================

static var _cache: Dictionary = {}

static func _load_tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D = load(path)
	_cache[path] = tex
	return tex

static func make_textured_mat(albedo_path: String, normal_path: String = "", rough_path: String = "", uv_scale := Vector3(1, 1, 1), roughness := 0.78, metallic := 0.05) -> StandardMaterial3D:
	var key := albedo_path + "|" + str(uv_scale) + "|" + str(roughness)
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _load_tex(albedo_path)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_scale = uv_scale
	m.roughness = roughness
	m.metallic = metallic
	if normal_path != "":
		m.normal_enabled = true
		m.normal_texture = _load_tex(normal_path)
		m.normal_scale = 0.30
	if rough_path != "":
		m.roughness_texture = _load_tex(rough_path)
	_cache[key] = m
	return m

static func make_car_paint(hex_color: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex_color)
	m.metallic = 0.68
	m.roughness = 0.20
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.08
	return m

static func make_emissive(color: Color, energy := 2.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.2
	return m

static func configure_environment(world_env: WorldEnvironment, sun: DirectionalLight3D, tod: String) -> void:
	var env := world_env.environment
	if env == null:
		env = Environment.new()
		world_env.environment = env

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	# ACES Filmic Tonemapping + Crisp Controlled HDR Bloom (no blown-out marble!)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.glow_enabled = true
	env.glow_intensity = 0.52
	env.glow_strength = 0.72
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.38
	env.fog_enabled = true
	env.fog_density = 0.00048

	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0

	if tod == "day":
		sky_mat.sky_top_color = Color(0.18, 0.48, 0.88)
		sky_mat.sky_horizon_color = Color(0.62, 0.82, 0.98)
		sky_mat.ground_bottom_color = Color(0.24, 0.25, 0.28)
		sky_mat.ground_horizon_color = Color(0.58, 0.72, 0.85)
		sky_mat.sun_curve = 0.06
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.65
		env.fog_light_color = Color(0.68, 0.82, 0.96)
		sun.light_color = Color(1.0, 0.97, 0.90)
		sun.light_energy = 1.65
		sun.rotation_degrees = Vector3(-52, 35, 0)
	elif tod == "night":
		sky_mat.sky_top_color = Color(0.02, 0.03, 0.09)
		sky_mat.sky_horizon_color = Color(0.07, 0.11, 0.24)
		sky_mat.ground_bottom_color = Color(0.03, 0.04, 0.07)
		sky_mat.ground_horizon_color = Color(0.06, 0.09, 0.18)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.18, 0.24, 0.42)
		env.ambient_light_energy = 0.65
		env.fog_light_color = Color(0.06, 0.09, 0.19)
		env.fog_density = 0.00075
		sun.light_color = Color(0.50, 0.68, 1.0)
		sun.light_energy = 0.65
		sun.rotation_degrees = Vector3(-38, -45, 0)
	else:
		# Iconic Golden Tehran Sunset!
		sky_mat.sky_top_color = Color(0.12, 0.15, 0.34)
		sky_mat.sky_horizon_color = Color(0.95, 0.44, 0.28)
		sky_mat.ground_bottom_color = Color(0.16, 0.14, 0.20)
		sky_mat.ground_horizon_color = Color(0.75, 0.38, 0.32)
		sky_mat.sun_curve = 0.08
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.72
		env.fog_light_color = Color(0.65, 0.36, 0.38)
		sun.light_color = Color(1.0, 0.76, 0.52)
		sun.light_energy = 1.18
		sun.rotation_degrees = Vector3(-24, 42, 0)
