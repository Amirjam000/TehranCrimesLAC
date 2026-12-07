class_name SpecialVehicle
extends CharacterBody3D

# ==============================================================================
# Sculpted Motorcycles (Honda 125, R1000, Dirt Cross), Bell-412 Helicopter &
# Cessna 172 Small Airplane with Full 3D Flight & Leaning Physics
# ==============================================================================

var spec: Dictionary = {}
var tuning: Dictionary = {}
var is_player_driving := false
var hp := 180.0
var max_hp := 180.0
var speed := 0.0
var nitro_active := false

var _model_root: Node3D
var _visual_pivot: Node3D
var _main_rotor: Node3D
var _tail_rotor: Node3D
var _propeller: Node3D
var _wheels: Array[Node3D] = []
var _neon_light: OmniLight3D
var _nitro_flame: MeshInstance3D
var _rotor_rpm := 0.0
var _pitch_ang := 0.0
var _roll_ang := 0.0

func setup(veh_spec: Dictionary, spawn_pos: Vector3, yaw: float) -> void:
	spec = veh_spec
	tuning = GameData.get_tuning(spec["id"]).duplicate(true)
	position = spawn_pos + Vector3(0, 0.25, 0)
	rotation.y = yaw

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var cat: String = spec["category"]
	if cat == "bike":
		bs.size = Vector3(0.95, 1.35, 2.3)
		cs.position = Vector3(0, 0.72, 0)
	elif cat == "helicopter":
		bs.size = Vector3(3.2, 2.8, 8.2)
		cs.position = Vector3(0, 1.45, 0)
	else:
		bs.size = Vector3(9.5, 2.4, 8.2)
		cs.position = Vector3(0, 1.25, 0)
	cs.shape = bs
	add_child(cs)

	_visual_pivot = Node3D.new()
	add_child(_visual_pivot)

	var scene_res: PackedScene = load(spec["model"])
	if scene_res:
		_model_root = scene_res.instantiate()
		_visual_pivot.add_child(_model_root)

	if cat == "bike":
		var w_glb: PackedScene = load("res://assets/models/wheel_alloy.glb")
		for wz in [0.95, -0.92]:
			var wp := Node3D.new()
			wp.position = Vector3(0, 0.42, wz)
			if w_glb:
				var wm := w_glb.instantiate()
				wm.scale = Vector3(0.55, 1.05, 1.05)
				wp.add_child(wm)
			_visual_pivot.add_child(wp)
			_wheels.append(wp)
		var hl := SpotLight3D.new()
		hl.position = Vector3(0, 1.02, 1.15)
		hl.rotation_degrees = Vector3(-10, 180, 0)
		hl.light_energy = 2.8
		hl.spot_range = 32.0
		_visual_pivot.add_child(hl)

	elif cat == "helicopter":
		# Spinning 4-blade Main Rotor & Tail Rotor!
		var dark_mat := StandardMaterial3D.new()
		dark_mat.albedo_color = Color(0.12, 0.13, 0.16)
		dark_mat.metallic = 0.6; dark_mat.roughness = 0.35
		_main_rotor = Node3D.new()
		_main_rotor.position = Vector3(0, 2.82, 0.45)
		var hub := MeshInstance3D.new()
		var hcm := CylinderMesh.new(); hcm.top_radius = 0.28; hcm.bottom_radius = 0.34; hcm.height = 0.65
		hub.mesh = hcm; hub.material_override = dark_mat
		_main_rotor.add_child(hub)
		for i in range(4):
			var bl := MeshInstance3D.new()
			var bm := BoxMesh.new(); bm.size = Vector3(0.32, 0.06, 9.8)
			bl.mesh = bm; bl.material_override = dark_mat
			bl.rotation.y = i * PI * 0.5
			bl.position.y = 0.22
			_main_rotor.add_child(bl)
		_visual_pivot.add_child(_main_rotor)

		_tail_rotor = Node3D.new()
		_tail_rotor.position = Vector3(0.36, 2.72, -6.5)
		var ymat := PbrMaterials.make_emissive(Color(1.0, 0.85, 0.15), 1.4)
		for i in range(2):
			var tb := MeshInstance3D.new()
			var tbm := BoxMesh.new(); tbm.size = Vector3(0.08, 1.8, 0.22)
			tb.mesh = tbm; tb.material_override = ymat
			tb.rotation.x = i * PI * 0.5
			_tail_rotor.add_child(tb)
		_visual_pivot.add_child(_tail_rotor)

		# Searchlight under nose
		var sl := SpotLight3D.new()
		sl.position = Vector3(0, 0.8, 3.2)
		sl.rotation_degrees = Vector3(-32, 180, 0)
		sl.light_energy = 5.0; sl.spot_range = 80.0
		_visual_pivot.add_child(sl)

	elif cat == "plane":
		# Spinning Nose Propeller + Wingtip Navigation Lights!
		_propeller = Node3D.new()
		_propeller.position = Vector3(0, 1.24, 3.98)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.14, 0.15, 0.18); pmat.metallic = 0.7
		var blade := MeshInstance3D.new()
		var pbm := BoxMesh.new(); pbm.size = Vector3(0.18, 2.35, 0.07)
		blade.mesh = pbm; blade.material_override = pmat
		_propeller.add_child(blade)
		_visual_pivot.add_child(_propeller)

		# Red Left / Green Right Wingtip Beacons
		var rnav := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.22; sp.height = 0.44
		rnav.mesh = sp; rnav.material_override = PbrMaterials.make_emissive(Color(1.0, 0.12, 0.14), 3.0)
		rnav.position = Vector3(-6.15, 2.18, 0.65); _visual_pivot.add_child(rnav)
		var gnav := MeshInstance3D.new(); gnav.mesh = sp
		gnav.material_override = PbrMaterials.make_emissive(Color(0.14, 1.0, 0.35), 3.0)
		gnav.position = Vector3(6.15, 2.18, 0.65); _visual_pivot.add_child(gnav)

	# Underbody Neon + Exhaust Flame
	_neon_light = OmniLight3D.new()
	_neon_light.position = Vector3(0, 0.35, 0)
	_neon_light.omni_range = 6.5
	_neon_light.visible = false
	_visual_pivot.add_child(_neon_light)

	_nitro_flame = MeshInstance3D.new()
	var fcm := CylinderMesh.new(); fcm.top_radius = 0.02; fcm.bottom_radius = 0.18; fcm.height = 1.4
	_nitro_flame.mesh = fcm
	_nitro_flame.material_override = PbrMaterials.make_emissive(Color(0.0, 0.90, 1.0), 4.5)
	_nitro_flame.rotation.x = -PI * 0.5
	_nitro_flame.position = Vector3(0, 0.55, -1.65 if cat == "bike" else -3.8)
	_nitro_flame.visible = false
	_visual_pivot.add_child(_nitro_flame)

	apply_tuning(tuning)

func apply_tuning(new_tun: Dictionary) -> void:
	tuning = new_tun.duplicate(true)
	var armor_lvl: int = int(tuning.get("armor", 1))
	max_hp = float(spec["hp"]) * (1.0 + (armor_lvl - 1) * 0.28)
	if hp <= 0.0:
		hp = max_hp
	if _model_root:
		var paint_mat := PbrMaterials.make_car_paint(str(tuning.get("color", spec["color"])))
		_apply_paint_rec(_model_root, paint_mat)
	var neon_hex: String = str(tuning.get("neon", "none"))
	if neon_hex != "none" and neon_hex != "":
		_neon_light.light_color = Color(neon_hex)
		_neon_light.visible = true
	else:
		_neon_light.visible = false

func _apply_paint_rec(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var sm := mi.mesh.surface_get_material(s)
				if sm and sm.resource_name == "Paint":
					mi.set_surface_override_material(s, mat)
	for c in node.get_children():
		_apply_paint_rec(c, mat)

func drive_step(throttle: float, steer_in: float, alt_in: float, boost: bool, handbrake: bool, dt: float) -> float:
	var cat: String = spec["category"]
	var eng_mult := 1.0 + (int(tuning.get("engine", 1)) - 1) * 0.16
	var max_spd: float = float(spec["max_speed"]) * eng_mult * (1.35 if boost else 1.0)
	nitro_active = boost and (absf(throttle) > 0.1 or cat != "bike")

	if cat == "bike":
		var accel: float = float(spec["engine_force"]) * eng_mult * (1.6 if boost else 1.0)
		if absf(throttle) > 0.06:
			speed = clampf(speed + throttle * accel * dt, -max_spd * 0.35, max_spd)
		else:
			speed = move_toward(speed, 0.0, 22.0 * dt)
		if handbrake:
			speed = move_toward(speed, 0.0, 52.0 * dt)
		var sf := clampf(absf(speed) / 8.0, 0.0, 1.0) * (1.0 if speed >= -0.2 else -1.0)
		rotation.y += steer_in * 2.85 * sf * dt
		var fwd := global_transform.basis.z
		velocity.x = fwd.x * speed
		velocity.z = fwd.z * speed
		if not is_on_floor():
			velocity.y -= 26.0 * dt
		else:
			velocity.y = -0.5
		move_and_slide()
		# Authentic Motorcycle Banking Lean & Wheelie!
		_roll_ang = lerpf(_roll_ang, -steer_in * sf * 0.48, dt * 9.0)
		_pitch_ang = lerpf(_pitch_ang, -0.24 if (nitro_active and speed > 15.0) else 0.0, dt * 8.0)
		_visual_pivot.rotation = Vector3(_pitch_ang, 0.0, _roll_ang)
		for w in _wheels:
			w.rotation.x += speed * dt * 2.1

	elif cat == "helicopter":
		_rotor_rpm = minf(26.0, _rotor_rpm + dt * 16.0)
		if _main_rotor: _main_rotor.rotation.y += _rotor_rpm * dt
		if _tail_rotor: _tail_rotor.rotation.x += _rotor_rpm * 1.7 * dt
		rotation.y += steer_in * 2.1 * dt
		var fwd := global_transform.basis.z
		var target_v := fwd * (throttle * max_spd)
		velocity.x = lerpf(velocity.x, target_v.x, dt * 3.0)
		velocity.z = lerpf(velocity.z, target_v.z, dt * 3.0)
		velocity.y = lerpf(velocity.y, alt_in * 26.0 * eng_mult, dt * 4.5)
		move_and_slide()
		global_position.y = clampf(global_position.y, 0.0, 390.0)
		_pitch_ang = lerpf(_pitch_ang, throttle * 0.25, dt * 5.0)
		_roll_ang = lerpf(_roll_ang, steer_in * 0.28, dt * 5.0)
		_visual_pivot.rotation = Vector3(_pitch_ang, 0.0, _roll_ang)
		speed = Vector2(velocity.x, velocity.z).length()

	elif cat == "plane":
		if throttle > 0.05:
			speed = minf(max_spd, speed + 38.0 * eng_mult * throttle * dt)
		elif throttle < -0.05:
			speed = maxf(22.0 if global_position.y > 2.0 else -10.0, speed + 44.0 * throttle * dt)
		elif global_position.y <= 0.5:
			speed = move_toward(speed, 0.0, 12.0 * dt)
		else:
			speed = maxf(24.0, speed - 4.0 * dt)

		if _propeller:
			_propeller.rotation.z += (8.0 + absf(speed) * 0.65) * dt

		var airborne := global_position.y > 0.6 or speed > 26.0
		rotation.y += steer_in * (1.55 if airborne else 0.9) * dt
		var fwd := global_transform.basis.z
		velocity.x = fwd.x * speed
		velocity.z = fwd.z * speed

		if airborne:
			_pitch_ang = lerpf(_pitch_ang, alt_in * 0.42, dt * 4.0)
			_roll_ang = lerpf(_roll_ang, steer_in * 0.58, dt * 4.5)
			var lift := sin(_pitch_ang) * speed + (2.4 if speed > 28.0 else -12.0)
			velocity.y = lerpf(velocity.y, lift, dt * 3.8)
		else:
			_pitch_ang = lerpf(_pitch_ang, 0.0, dt * 5.0)
			_roll_ang = lerpf(_roll_ang, 0.0, dt * 5.0)
			velocity.y = -2.0
		move_and_slide()
		global_position.y = clampf(global_position.y, 0.0, 440.0)
		_visual_pivot.rotation = Vector3(-_pitch_ang, 0.0, _roll_ang)

	if _nitro_flame:
		_nitro_flame.visible = nitro_active
		if nitro_active:
			_nitro_flame.scale.y = randf_range(0.75, 1.35)

	return absf(speed)

func idle_settle(dt: float) -> void:
	if is_player_driving:
		return
	if _rotor_rpm > 0.0:
		_rotor_rpm = maxf(0.0, _rotor_rpm - dt * 6.0)
		if _main_rotor: _main_rotor.rotation.y += _rotor_rpm * dt
		if _tail_rotor: _tail_rotor.rotation.x += _rotor_rpm * 1.6 * dt
	if not is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * dt)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * dt)
		velocity.y -= 24.0 * dt
		move_and_slide()
	if _nitro_flame:
		_nitro_flame.visible = false
