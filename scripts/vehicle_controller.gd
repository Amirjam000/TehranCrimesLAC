class_name CarVehicle
extends VehicleBody3D

# ==============================================================================
# REAL NATIVE GODOT 4 VehicleBody3D + 4 VehicleWheel3D SUSPENSION PHYSICS!
# Supports all 8 Sculpted Iranian Cars + Live Parts Upgrade Tuning + Drift + NOS
# ==============================================================================

var spec: Dictionary = {}
var tuning: Dictionary = {}
var is_player_driving := false
var is_ai_traffic := false
var ai_axis := "z"
var hp := 180.0
var max_hp := 180.0
var nitro_active := false

var _model_root: Node3D
var _spoiler_node: Node3D
var _neon_light: OmniLight3D
var _neon_strip: MeshInstance3D
var _nitro_flames: Array[MeshInstance3D] = []
var _rear_wheels: Array[VehicleWheel3D] = []
var _all_wheels: Array[VehicleWheel3D] = []
var _headlights: Array[SpotLight3D] = []

func setup(veh_spec: Dictionary, spawn_pos: Vector3, yaw: float, use_saved_tuning := true) -> void:
	spec = veh_spec
	tuning = GameData.get_tuning(spec["id"]).duplicate(true) if use_saved_tuning else {
		"engine": 1, "turbo": 1, "brakes": 1, "armor": 1, "suspension": 2,
		"color": spec["color"], "neon": "none", "spoiler": false
	}

	position = spawn_pos + Vector3(0, 0.9, 0)
	rotation.y = yaw
	mass = 1350.0 if spec["id"] != "nissan_blue" else 1950.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.35, 0)

	# Physics Collision Hull
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.88, 1.15, 4.2)
	cs.shape = bs
	cs.position = Vector3(0, 0.85, 0)
	add_child(cs)

	# Load Sculpted Multi-Material GLB Iranian Car Mesh!
	var scene_res: PackedScene = load(spec["model"])
	if scene_res:
		_model_root = scene_res.instantiate()
		add_child(_model_root)

	# Attach 4 REAL VehicleWheel3D Suspension Nodes with Sculpted Alloy Wheels!
	var wheel_glb: PackedScene = load("res://assets/models/wheel_alloy.glb")
	var wx: float = spec.get("wheel_x", 0.92)
	var wf: float = spec.get("wheel_f", 1.38)
	var wr: float = spec.get("wheel_r", -1.36)
	var wheel_defs := [
		{"pos": Vector3(-wx, 0.44, wf), "steer": true, "drive": false},
		{"pos": Vector3(wx, 0.44, wf), "steer": true, "drive": false},
		{"pos": Vector3(-wx, 0.44, wr), "steer": false, "drive": true},
		{"pos": Vector3(wx, 0.44, wr), "steer": false, "drive": true}
	]
	for wd in wheel_defs:
		var vw := VehicleWheel3D.new()
		vw.position = wd["pos"]
		vw.use_as_steering = wd["steer"]
		vw.use_as_traction = wd["drive"]
		vw.wheel_radius = 0.40
		vw.wheel_rest_length = 0.24
		vw.suspension_travel = 0.32
		vw.suspension_stiffness = 42.0
		vw.damping_compression = 0.85
		vw.damping_relaxation = 0.92
		vw.wheel_friction_slip = 3.6
		vw.wheel_roll_influence = 0.14
		if wheel_glb:
			var wm := wheel_glb.instantiate()
			if wd["pos"].x < 0:
				wm.rotation.y = PI
			vw.add_child(wm)
		add_child(vw)
		_all_wheels.append(vw)
		if not wd["steer"]:
			_rear_wheels.append(vw)

	# Real 3D Headlight SpotLights (casts real light cones at night!)
	for sx in [-0.62, 0.62]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(sx, 0.78, 2.25)
		sp.rotation_degrees = Vector3(-8, 180, 0)
		sp.light_color = Color(1.0, 0.96, 0.82)
		sp.light_energy = 3.2
		sp.spot_range = 36.0
		sp.spot_angle = 36.0
		add_child(sp)
		_headlights.append(sp)

	# Underbody Neon Glow + Light (controlled by Tuning!)
	_neon_light = OmniLight3D.new()
	_neon_light.position = Vector3(0, 0.22, 0)
	_neon_light.omni_range = 7.5
	_neon_light.light_energy = 2.6
	_neon_light.visible = false
	add_child(_neon_light)

	_neon_strip = MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(1.9, 3.8)
	_neon_strip.mesh = pm
	_neon_strip.position = Vector3(0, 0.18, 0)
	_neon_strip.visible = false
	add_child(_neon_strip)

	# Carbon GT Spoiler (toggled by Tuning!)
	var sp_glb: PackedScene = load("res://assets/models/tuning_spoiler.glb")
	if sp_glb:
		_spoiler_node = sp_glb.instantiate()
		_spoiler_node.position = Vector3(0, 0.96, -1.92)
		_spoiler_node.visible = false
		add_child(_spoiler_node)

	# Dual Nitro Exhaust Flames
	var fmat := PbrMaterials.make_emissive(Color(0.0, 0.88, 1.0), 4.5)
	for sx in [-0.45, 0.45]:
		var fl := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.02; cm.bottom_radius = 0.15; cm.height = 1.25
		fl.mesh = cm; fl.material_override = fmat
		fl.rotation.x = -PI * 0.5
		fl.position = Vector3(sx, 0.36, -2.75)
		fl.visible = false
		add_child(fl)
		_nitro_flames.append(fl)

	apply_tuning(tuning)

func apply_tuning(new_tun: Dictionary) -> void:
	tuning = new_tun.duplicate(true)
	var armor_lvl: int = int(tuning.get("armor", 1))
	max_hp = float(spec["hp"]) * (1.0 + (armor_lvl - 1) * 0.28)
	hp = minf(hp, max_hp)
	if hp <= 0.0:
		hp = max_hp

	# Repaint glossy clearcoat metallic car paint across all Paint primitives
	if _model_root:
		var paint_mat := PbrMaterials.make_car_paint(str(tuning.get("color", spec["color"])))
		_apply_paint_recursive(_model_root, paint_mat)

	# Underbody Neon
	var neon_hex: String = str(tuning.get("neon", "none"))
	if neon_hex != "none" and neon_hex != "":
		var nc := Color(neon_hex)
		_neon_light.light_color = nc
		_neon_light.visible = true
		_neon_strip.material_override = PbrMaterials.make_emissive(nc, 2.8)
		_neon_strip.visible = true
	else:
		_neon_light.visible = false
		_neon_strip.visible = false

	# Spoiler
	if _spoiler_node:
		_spoiler_node.visible = bool(tuning.get("spoiler", false))

	# Suspension stance height & Grip upgrade!
	var susp_lvl: int = int(tuning.get("suspension", 2))
	var brake_lvl: int = int(tuning.get("brakes", 1))
	for vw in _all_wheels:
		vw.wheel_rest_length = 0.16 + float(susp_lvl) * 0.045
		vw.wheel_friction_slip = 3.2 + float(brake_lvl) * 0.35

func _apply_paint_recursive(node: Node, paint_mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var smat := mi.mesh.surface_get_material(s)
				if smat and smat.resource_name == "Paint":
					mi.set_surface_override_material(s, paint_mat)
	for c in node.get_children():
		_apply_paint_recursive(c, paint_mat)

func drive_step(throttle: float, steer_in: float, handbrake: bool, boost: bool, dt: float) -> float:
	var eng_lvl: int = int(tuning.get("engine", 1))
	var turbo_lvl: int = int(tuning.get("turbo", 1))
	var brake_lvl: int = int(tuning.get("brakes", 1))

	var eng_mult := 1.0 + (eng_lvl - 1) * 0.16
	var max_spd: float = float(spec["max_speed"]) * eng_mult * (1.35 if boost else 1.0)
	var cur_spd := linear_velocity.length()

	# Speed-sensitive steering
	var max_steer := lerpf(0.46, 0.22, clampf(cur_spd / 55.0, 0.0, 1.0))
	steering = move_toward(steering, steer_in * max_steer, dt * 3.8)

	var base_force: float = float(spec["engine_force"]) * eng_mult
	if cur_spd < max_spd:
		engine_force = throttle * base_force * (1.65 if boost else 1.0)
	else:
		engine_force = 0.0

	if handbrake:
		brake = 14.0 * (1.0 + (brake_lvl - 1) * 0.15)
		for rw in _rear_wheels:
			rw.wheel_friction_slip = 1.15 # Juicy Tehran drift!
	else:
		brake = 0.0 if absf(throttle) > 0.05 else 3.5
		for rw in _rear_wheels:
			rw.wheel_friction_slip = 3.2 + float(brake_lvl) * 0.35

	# Nitro Jet Thrust & Glowing Flames!
	nitro_active = boost and throttle > 0.1
	if nitro_active:
		var fwd := global_transform.basis.z
		apply_central_force(fwd * mass * (11.0 + turbo_lvl * 2.8))
	for fl in _nitro_flames:
		fl.visible = nitro_active
		if nitro_active:
			fl.scale.y = randf_range(0.75, 1.35)

	# Auto-upright if car flips upside down!
	if global_transform.basis.y.y < 0.2 and cur_spd < 4.0:
		rotation.z = move_toward(rotation.z, 0.0, dt * 3.0)
		rotation.x = move_toward(rotation.x, 0.0, dt * 3.0)

	return cur_spd

func ai_cruise_step(player_pos: Vector3, _dt: float) -> void:
	if is_player_driving:
		return
	var near_p := global_position.distance_to(player_pos) < 14.0
	steering = 0.0
	if near_p:
		engine_force = 0.0
		brake = 18.0
	else:
		brake = 0.0
		engine_force = 240.0 if linear_velocity.length() < 18.0 else 0.0
	# Keep on map
	if absf(global_position.x) > GameData.WORLD_HALF - 80.0:
		global_position.x = -signf(global_position.x) * (GameData.WORLD_HALF - 120.0)
	if absf(global_position.z) > GameData.WORLD_HALF - 80.0:
		global_position.z = -signf(global_position.z) * (GameData.WORLD_HALF - 120.0)
