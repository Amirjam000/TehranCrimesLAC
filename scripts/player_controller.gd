class_name PlayerController
extends CharacterBody3D

# ==============================================================================
# Player On-Foot Movement, 3-Hit Melee Combo, LAC Active Ragdoll, 9 Weapons,
# Sniper Zoom, FPS/TPS Camera, Vehicle Enter/Exit & Explosions
# ==============================================================================

signal toast_requested(msg: String, color: Color)
signal hitmarker_triggered
signal damage_flashed

var rig: CharacterRig
var camera: Camera3D
var audio: AudioSynth

var hp := 100.0
var max_hp := 100.0
var armor := 50.0
var nitro := 100.0
var weapon_idx := 0
var ammo: Dictionary = {}

var cam_yaw := PI
var cam_pitch := 0.22
var camera_mode := 0 # 0 = TPS, 1 = FPS
var sniper_zoom := false
var slow_mo := false

var cheats := {
	"god": false,
	"moon": false,
	"inf_ammo": false,
	"super_jump": false
}

# Active Vehicle (either CarVehicle or SpecialVehicle)
var active_vehicle: Node3D = null

# Combat / Melee / Active Ragdoll State
var fire_cd := 0.0
var combo_step := 0
var combo_reset := 0.0
var melee_anim := 0.0
var melee_type := 0
var walk_phase := 0.0
var ragdoll := false
var ragdoll_timer := 0.0
var ragdoll_spin := Vector3.ZERO
var alive := true
var respawn_timer := 0.0
var team := "azadi"

# Unified Touch + Keyboard Input State
var move_vec := Vector2.ZERO
var btn_fire := false
var btn_jump := false
var btn_boost := false
var btn_handbrake := false
var btn_alt_up := false
var btn_alt_down := false
var _fire_was_held := false

func setup(cam: Camera3D, audio_ref: AudioSynth) -> void:
	camera = cam
	audio = audio_ref
	refill_ammo()

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.95
	cs.shape = cap
	cs.position = Vector3(0, 1.0, 0)
	add_child(cs)

	rig = CharacterRig.new()
	add_child(rig)
	rebuild_character(str(GameData.save_data["character_id"]))

func refill_ammo() -> void:
	for w in GameData.WEAPONS:
		ammo[w["id"]] = int(w["ammo"])

func rebuild_character(char_id: String) -> void:
	GameData.save_data["character_id"] = char_id
	GameData.persist_save()
	var spec := GameData.get_character_spec(char_id)
	max_hp = 100.0 + float(spec.get("hp", 0))
	hp = minf(hp, max_hp)
	rig.build_character(spec, false)
	rig.set_weapon(GameData.WEAPONS[weapon_idx]["id"])

func select_weapon(idx: int) -> void:
	weapon_idx = posmod(idx, GameData.WEAPONS.size())
	var w: Dictionary = GameData.WEAPONS[weapon_idx]
	rig.set_weapon(w["id"])
	if not w.get("zoom", false):
		sniper_zoom = false
		if camera:
			camera.fov = 68.0

func toggle_sniper_zoom() -> void:
	var w: Dictionary = GameData.WEAPONS[weapon_idx]
	if not w.get("zoom", false) or active_vehicle != null:
		return
	sniper_zoom = not sniper_zoom
	if camera:
		camera.fov = 20.0 if sniper_zoom else 68.0

func toggle_camera_mode() -> void:
	camera_mode = (camera_mode + 1) % 2
	toast_requested.emit("👁️ دوربین اول‌شخص (FPS)" if camera_mode == 1 else "🎥 دوربین سوم‌شخص (TPS)", Color("#00e5ff"))

func toggle_slow_mo() -> bool:
	slow_mo = not slow_mo
	Engine.time_scale = 0.34 if slow_mo else 1.0
	toast_requested.emit("⏱️ اسلوموشن فعال!" if slow_mo else "⏱️ سرعت عادی", Color("#a855f7"))
	return slow_mo

func trigger_ragdoll(impulse := Vector3(0, 7.5, 0)) -> void:
	if active_vehicle != null:
		exit_vehicle()
	ragdoll = not ragdoll or impulse.length() > 8.0
	if ragdoll:
		ragdoll_timer = 1.65
		velocity += impulse + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		ragdoll_spin = Vector3(randf_range(-7, 7), randf_range(-6, 6), randf_range(-7, 7))
		if audio:
			audio.play_hit()

func enter_vehicle(veh: Node3D) -> void:
	if veh == null:
		return
	active_vehicle = veh
	veh.set("is_player_driving", true)
	veh.set("is_ai_traffic", false)
	ragdoll = false
	collision_layer = 0
	collision_mask = 0
	var is_bike: bool = veh.get("spec")["category"] == "bike"
	rig.visible = is_bike
	cam_yaw = veh.rotation.y
	if audio:
		audio.play_horn()
	toast_requested.emit("🚗 سوار شدی: " + str(veh.get("spec")["name"]), Color("#00f5d4"))

func exit_vehicle() -> void:
	if active_vehicle == null:
		return
	var v := active_vehicle
	var v_spd := 0.0
	if v is CarVehicle:
		v_spd = (v as CarVehicle).linear_velocity.length()
	elif v is SpecialVehicle:
		v_spd = absf((v as SpecialVehicle).speed)
	v.set("is_player_driving", false)
	active_vehicle = null
	collision_layer = 1
	collision_mask = 1
	rig.visible = true
	global_position = v.global_position + v.global_transform.basis.x * 2.8 + Vector3(0, 0.8, 0)
	velocity = Vector3.ZERO
	if v_spd > 24.0 or v.global_position.y > 8.0:
		trigger_ragdoll(v.global_transform.basis.z * (v_spd * 0.35) + Vector3(0, 6.0, 0))
	if audio:
		audio.update_engine("", 0.0, false)

func take_damage(amount: float) -> void:
	if cheats["god"] or not alive:
		return
	var rem := amount
	if armor > 0.0:
		var ab := minf(armor, rem * 0.6)
		armor -= ab
		rem -= ab
	hp -= rem
	damage_flashed.emit()
	if hp <= 0.0:
		hp = 0.0
		alive = false
		respawn_timer = 2.6
		if active_vehicle != null:
			exit_vehicle()
		ragdoll = true
		toast_requested.emit("💀 ناک‌اوت شدی! اسپاون مجدد...", Color("#ff4d6d"))

func tick_player(dt: float, main_ref: Node) -> void:
	if not alive:
		respawn_timer -= dt
		if respawn_timer <= 0.0:
			alive = true
			hp = max_hp
			ragdoll = false
			rig.body_pivot.rotation = Vector3.ZERO
			main_ref.call("teleport_to_spawn", GameData.save_data["spawn_id"])
		return

	if fire_cd > 0.0:
		fire_cd -= dt
	if combo_reset > 0.0:
		combo_reset -= dt
		if combo_reset <= 0.0:
			combo_step = 0
	if melee_anim > 0.0:
		melee_anim -= dt

	# Keyboard input fallback merged with Android multi-touch controls
	var kb_move := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): kb_move.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): kb_move.y -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): kb_move.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): kb_move.x -= 1.0
	var mv := (move_vec + kb_move).limit_length(1.0)
	var jump_now := btn_jump or Input.is_key_pressed(KEY_SPACE)
	var boost_now := btn_boost or Input.is_key_pressed(KEY_SHIFT)
	var hb_now := btn_handbrake or Input.is_key_pressed(KEY_SPACE)
	var alt_now := (1.0 if (btn_alt_up or Input.is_key_pressed(KEY_SPACE)) else 0.0) - (1.0 if (btn_alt_down or Input.is_key_pressed(KEY_CTRL)) else 0.0)

	# Firing / Punching
	var w: Dictionary = GameData.WEAPONS[weapon_idx]
	if btn_fire:
		if w.get("auto", false) or not _fire_was_held:
			perform_attack(main_ref)
		_fire_was_held = true
	else:
		_fire_was_held = false

	# DRIVING OR FLYING ACTIVE VEHICLE
	if active_vehicle != null:
		var use_boost := boost_now and nitro > 4.0
		var spd := 0.0
		var cat: String = active_vehicle.get("spec")["category"]
		if active_vehicle is CarVehicle:
			spd = (active_vehicle as CarVehicle).drive_step(mv.y, -mv.x, hb_now, use_boost, dt)
		elif active_vehicle is SpecialVehicle:
			spd = (active_vehicle as SpecialVehicle).drive_step(mv.y, -mv.x, alt_now, use_boost, hb_now, dt)

		var turbo_lvl: int = int(active_vehicle.get("tuning").get("turbo", 1))
		if use_boost and (absf(mv.y) > 0.1 or cat == "helicopter" or cat == "plane"):
			nitro = maxf(0.0, nitro - dt * 26.0)
		else:
			nitro = minf(100.0, nitro + dt * (11.0 + turbo_lvl * 2.5))

		global_position = active_vehicle.global_position
		rotation.y = active_vehicle.rotation.y
		if cat == "bike":
			rig.position = Vector3(0, 0.35, -0.25)
			rig.rotation = Vector3.ZERO
		if audio:
			audio.update_engine(cat, spd / float(active_vehicle.get("spec")["max_speed"]), use_boost)
		_update_camera(dt, true, cat)
		return

	# ON-FOOT PHYSICS & LAC ACTIVE RAGDOLL
	var grav := -9.5 if cheats["moon"] else -26.0
	if ragdoll:
		ragdoll_timer -= dt
		velocity.y += grav * dt
		move_and_slide()
		if is_on_floor():
			velocity.x *= 0.88
			velocity.z *= 0.88
		rig.body_pivot.rotation += ragdoll_spin * dt
		if ragdoll_timer <= 0.0 and Vector2(velocity.x, velocity.z).length() < 3.0:
			ragdoll = false
			rig.body_pivot.rotation = Vector3.ZERO
		_update_camera(dt, false, "")
		return

	var cspec := GameData.get_character_spec(str(GameData.save_data["character_id"]))
	var run_spd: float = (16.5 if boost_now else 10.5) * float(cspec.get("speed", 1.0))

	if mv.length() > 0.08:
		var fwd := Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))
		var right := Vector3(-cos(cam_yaw), 0.0, sin(cam_yaw))
		var dir := (fwd * mv.y + right * mv.x).normalized()
		velocity.x = dir.x * run_spd
		velocity.z = dir.z * run_spd
		rotation.y = atan2(dir.x, dir.z)
		walk_phase += dt * (14.0 if boost_now else 9.5)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 42.0 * dt)
		velocity.z = move_toward(velocity.z, 0.0, 42.0 * dt)

	if jump_now and is_on_floor():
		velocity.y = 22.0 if cheats["super_jump"] else 10.5
		if audio:
			audio.play_weapon("grenade")

	velocity.y += grav * dt
	move_and_slide()
	global_position.x = clampf(global_position.x, -GameData.WORLD_HALF + 20.0, GameData.WORLD_HALF - 20.0)
	global_position.z = clampf(global_position.z, -GameData.WORLD_HALF + 20.0, GameData.WORLD_HALF - 20.0)

	rig.position = Vector3.ZERO
	rig.animate(walk_phase, mv.length() > 0.08, not w["melee"], melee_anim, melee_type, false)
	nitro = minf(100.0, nitro + dt * 12.0)
	_update_camera(dt, false, "")

func perform_attack(main_ref: Node) -> void:
	if not alive or ragdoll or fire_cd > 0.0:
		return
	if active_vehicle != null:
		var cat: String = active_vehicle.get("spec")["category"]
		if cat == "helicopter" or cat == "plane":
			fire_cd = 0.55
			if audio: audio.play_weapon("rpg")
			var dir := active_vehicle.global_transform.basis.z + Vector3(0, -0.18, 0)
			main_ref.call("spawn_rocket", active_vehicle.global_position + dir.normalized() * 6.0, dir.normalized(), 220.0, 22.0)
		else:
			fire_cd = 0.45
			if audio: audio.play_horn()
		return

	var w: Dictionary = GameData.WEAPONS[weapon_idx]
	var wid: String = w["id"]
	if not w["melee"] and not cheats["inf_ammo"] and int(ammo.get(wid, 0)) <= 0:
		toast_requested.emit("تیر تمام شد! از گوشی خشاب بی‌نهایت بزن", Color("#ff4d6d"))
		fire_cd = 0.35
		return
	if not w["melee"] and not cheats["inf_ammo"]:
		ammo[wid] = int(ammo.get(wid, 0)) - 1
	fire_cd = float(w["rate"])
	rotation.y = cam_yaw
	if audio:
		audio.play_weapon(wid)

	if w["melee"]:
		combo_step = (combo_step + 1) % 3
		combo_reset = 1.15
		melee_anim = 0.28
		melee_type = 3 if wid == "bat" else combo_step
		var is_kick := wid == "fist" and combo_step == 2
		var dmg: float = float(w["damage"]) * (1.55 if is_kick else 1.0)
		var kb: float = float(w["kb"]) * (1.65 if is_kick else 1.0)
		var fwd := Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))
		velocity += fwd * 6.5
		if main_ref.call("resolve_melee_hit", global_position + Vector3(0, 1.2, 0), fwd, float(w["range"]), dmg, kb):
			if audio: audio.play_hit()
			hitmarker_triggered.emit()
		LanManager.send_action("melee", {"x": global_position.x, "y": global_position.y, "z": global_position.z, "w": wid})
		return

	var aim_dir := -camera.global_transform.basis.z.normalized()
	var origin := camera.global_position + aim_dir * 1.6

	if w.get("grenade", false):
		main_ref.call("throw_grenade", global_position + Vector3(0, 1.8, 0), aim_dir * 28.0 + Vector3(0, 9.0, 0), float(w["damage"]), float(w["blast"]))
		return
	if w.get("explosive", false):
		main_ref.call("spawn_rocket", origin, aim_dir, float(w["damage"]), float(w["blast"]))
		LanManager.send_action("shoot", {"x": origin.x, "y": origin.y, "z": origin.z, "dx": aim_dir.x, "dy": aim_dir.y, "dz": aim_dir.z, "w": wid})
		return

	var pellets: int = int(w.get("pellets", 1))
	var spread: float = float(w.get("spread", 0.02))
	for _p in range(pellets):
		var d := (aim_dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
		if main_ref.call("fire_hitscan", origin, d, float(w["range"]), float(w["damage"])):
			hitmarker_triggered.emit()
	LanManager.send_action("shoot", {"x": origin.x, "y": origin.y, "z": origin.z, "dx": aim_dir.x, "dy": aim_dir.y, "dz": aim_dir.z, "w": wid})

func _update_camera(dt: float, in_veh: bool, cat: String) -> void:
	if camera == null:
		return
	var is_air := in_veh and (cat == "helicopter" or cat == "plane")
	if camera_mode == 1 and not sniper_zoom:
		var eye_y := (2.2 if is_air else 1.45) if in_veh else 1.82
		var yaw := active_vehicle.rotation.y if in_veh else cam_yaw
		var pos := global_position + Vector3(sin(yaw) * 0.25, eye_y, cos(yaw) * 0.25)
		camera.global_position = pos
		camera.look_at(pos + Vector3(sin(yaw), -sin(cam_pitch), cos(yaw)) * 30.0, Vector3.UP)
		rig.visible = false
		return

	if not in_veh:
		rig.visible = true
	else:
		# Smoothly align camera behind moving vehicle
		var diff := wrapf(active_vehicle.rotation.y - cam_yaw, -PI, PI)
		cam_yaw += diff * minf(1.0, dt * 2.8)

	var dist := 1.8 if sniper_zoom else (17.5 if is_air else (8.8 if in_veh else 5.8))
	var height := 2.0 if sniper_zoom else (6.5 if is_air else (3.4 if in_veh else 2.6))
	var target := global_position + Vector3(0, 2.2 if is_air else 1.6, 0)
	var desired := global_position + Vector3(
		-sin(cam_yaw) * dist,
		height + sin(cam_pitch) * dist * 0.55,
		-cos(cam_yaw) * dist
	)
	desired.y = maxf(1.0, desired.y)
	camera.global_position = camera.global_position.lerp(desired, minf(1.0, dt * 12.0))
	var look_pt := target + Vector3(sin(cam_yaw), -sin(cam_pitch) * 0.85, cos(cam_yaw)) * (40.0 if sniper_zoom else 6.0)
	camera.look_at(look_pt, Vector3.UP)
