extends Node3D

# ==============================================================================
# TEHRAN CRIMES LAC — Master 3D Game Orchestrator (Native Godot 4.3 Android)
# ==============================================================================

var world_env: WorldEnvironment
var sun: DirectionalLight3D
var camera: Camera3D
var world: WorldBuilder
var audio: AudioSynth
var player: PlayerController
var npc_mgr: NpcManager
var hud: HudUi

var vehicles: Array[Node3D] = []
var rockets: Array[Dictionary] = []
var grenades: Array[Dictionary] = []
var explosions: Array[Dictionary] = []
var tracers: Array[Dictionary] = []
var remote_players: Dictionary = {}

var running := false
var current_mode := "freeroam"
var wanted_level := 0
var wanted_timer := 0.0
var zombie_wave := 1
var zombie_kills := 0
var zombie_wait := 0.0
var tdm_score := {"azadi": 0, "milad": 0}
var race_idx := 0
var race_lap := 1
var race_time := 0.0
var soccer_score := {"blue": 0, "red": 0}
var _net_sync_acc := 0.0
var _time_acc := 0.0

func _ready() -> void:
	world_env = WorldEnvironment.new()
	add_child(world_env)
	sun = DirectionalLight3D.new()
	add_child(sun)
	PbrMaterials.configure_environment(world_env, sun, "sunset")

	camera = Camera3D.new()
	camera.far = 2200.0
	camera.fov = 68.0
	add_child(camera)

	audio = AudioSynth.new()
	add_child(audio)

	world = WorldBuilder.new()
	add_child(world)
	world.build_tehran()

	player = PlayerController.new()
	add_child(player)
	player.setup(camera, audio)

	npc_mgr = NpcManager.new()
	add_child(npc_mgr)
	npc_mgr.spawn_initial_civilians()

	_spawn_initial_vehicles()

	hud = HudUi.new()
	add_child(hud)
	hud.setup(self, player)

	player.toast_requested.connect(hud.show_toast)
	player.damage_flashed.connect(hud.flash_damage)
	LanManager.message_received.connect(_on_lan_message)

func set_time_of_day(tod: String) -> void:
	PbrMaterials.configure_environment(world_env, sun, tod)

func _spawn_vehicle(veh_id: String, pos: Vector3, yaw: float, use_saved := true) -> Node3D:
	var spec := GameData.get_vehicle_spec(veh_id)
	var v: Node3D
	if spec["category"] == "car":
		var cv := CarVehicle.new()
		add_child(cv)
		cv.setup(spec, pos, yaw, use_saved)
		v = cv
	else:
		var sv := SpecialVehicle.new()
		add_child(sv)
		sv.setup(spec, pos, yaw)
		v = sv
	vehicles.append(v)
	return v

func spawn_vehicle_in_front(veh_id: String) -> Node3D:
	var dist := 18.0 if veh_id in ["helicopter", "airplane"] else 8.5
	var pos := player.global_position + Vector3(sin(player.cam_yaw) * dist, 0.5, cos(player.cam_yaw) * dist)
	var v := _spawn_vehicle(veh_id, pos, player.cam_yaw, true)
	audio.play_upgrade()
	hud.show_toast("🚗 اسپاون شد: " + str(v.get("spec")["name"]))
	return v

func _spawn_initial_vehicles() -> void:
	var spawns := [
		# Spawn 1: Azadi Square (Iranian Cars & Honda 125)
		["pars_elx", Vector3(22, 0, 140), PI * 0.5],
		["pride131", Vector3(-24, 0, 140), -PI * 0.5],
		["nissan_blue", Vector3(52, 0, 122), 0.4],
		["honda125", Vector3(-12, 0, 128), 0.0],
		["taxi", Vector3(122, 0, 18), 0.0],
		["peykan", Vector3(-126, 0, -22), PI],
		["police", Vector3(116, 0, -70), -0.5],

		# Spawn 2: Milad Tower (Sport Cars + Bikes + Helicopter on Helipad!)
		["dena_turbo", Vector3(-496, 0, -636), -PI * 0.5],
		["superbike", Vector3(-542, 0, -640), PI * 0.5],
		["samand", Vector3(-488, 0, -668), 0.3],
		["dirtbike", Vector3(-552, 0, -668), -0.4],
		["helicopter", GameData.MILAD_POS + Vector3(54, 0.7, 36), 0.0],

		# Mehrabad Airport (Cessna Airplanes on Runway + Helicopter on Helipad!)
		["airplane", GameData.AIRPORT_POS + Vector3(0, 0.4, 175), PI],
		["airplane", GameData.AIRPORT_POS + Vector3(0, 0.4, -155), 0.0],
		["helicopter", GameData.AIRPORT_POS + Vector3(-62, 0.5, 118), PI * 0.5],

		# Azadi Soccer Stadium (Car Soccer!)
		["pride131", GameData.STADIUM_POS + Vector3(0, 0, 62), PI],
		["peykan", GameData.STADIUM_POS + Vector3(0, 0, -62), 0.0],

		# Near Tuning Garages
		["samand", Vector3(235, 0, 92), PI],
		["nissan_blue", Vector3(-280, 0, -520), 0.0]
	]
	for sp in spawns:
		_spawn_vehicle(sp[0], sp[1], sp[2], true)

	# 8 AI Traffic Iranian Cars Cruising Tehran Highways
	var t_types := ["pride131", "peykan", "samand", "pars_elx", "taxi", "nissan_blue", "dena_turbo", "police"]
	for i in range(8):
		var on_x := (i % 2 == 0)
		var lane := GameData.ROAD_Z[i % GameData.ROAD_Z.size()] if on_x else GameData.ROAD_X[i % GameData.ROAD_X.size()]
		var along := -860.0 + i * 240.0
		var p := Vector3(along, 0, lane + 7.5) if on_x else Vector3(lane + 7.5, 0, along)
		var v := _spawn_vehicle(t_types[i], p, PI * 0.5 if on_x else 0.0, false)
		v.set("is_ai_traffic", true)

func teleport_to_spawn(spawn_id: String) -> void:
	var sp := GameData.get_spawn_spec(spawn_id)
	if player.active_vehicle != null:
		player.exit_vehicle()
	player.global_position = sp["pos"]
	player.velocity = Vector3.ZERO
	player.rotation.y = float(sp["yaw"])
	player.cam_yaw = float(sp["yaw"])
	player.ragdoll = false
	hud.show_toast("📍 اسپاون شدی: " + str(sp["short"]), Color("#38f289"))

func start_mode(mode_id: String, spawn_id: String) -> void:
	current_mode = mode_id
	running = true
	wanted_level = 0
	world.race_ring.visible = false
	npc_mgr.clear_non_civilians()

	if mode_id == "freeroam":
		teleport_to_spawn(spawn_id)
		hud.show_toast("🌆 مود آزاد تهران شروع شد!")
	elif mode_id == "tdm":
		player.team = "milad" if spawn_id == "milad" else "azadi"
		tdm_score = {"azadi": 0, "milad": 0}
		teleport_to_spawn(player.team)
		player.select_weapon(4) # AK-47
		for i in range(5):
			npc_mgr.spawn_npc(Vector3(-32 + i * 16, 0.5, 148), "tdm_bot", "azadi")
			npc_mgr.spawn_npc(Vector3(-552 + i * 16, 0.5, -620), "tdm_bot", "milad")
		hud.show_toast("⚔️ تیم دث‌مچ! میدان آزادی vs برج میلاد", Color("#ff4d6d"))
	elif mode_id == "zombie":
		zombie_wave = 1; zombie_kills = 0; zombie_wait = 0.0
		teleport_to_spawn(spawn_id)
		player.select_weapon(5) # Shotgun
		set_time_of_day("night")
		_spawn_zombie_wave(6)
		hud.show_toast("🧟 موج ۱ زامبی‌ها در شب تهران!", Color("#22c55e"))
	elif mode_id == "race":
		race_idx = 0; race_lap = 1; race_time = 0.0
		teleport_to_spawn("azadi")
		var car := _spawn_vehicle("pars_elx", Vector3(0, 0.5, 138), 0.0, true)
		player.enter_vehicle(car)
		_position_race_ring()
		hud.show_toast("🏁 مسابقه خیابانی تهران! از حلقه‌های طلایی عبور کن", Color("#facc15"))
	elif mode_id == "soccer":
		soccer_score = {"blue": 0, "red": 0}
		_reset_soccer_ball()
		teleport_to_spawn("stadium")
		hud.show_toast("⚽ فوتبال LAC! با پا یا ماشین گل بزن!", Color("#38f289"))

func _spawn_zombie_wave(cnt: int) -> void:
	for _i in range(cnt):
		var a := randf() * TAU
		var d := randf_range(34.0, 58.0)
		npc_mgr.spawn_npc(player.global_position + Vector3(cos(a) * d, 0.5, sin(a) * d), "zombie", "", zombie_wave)

func _position_race_ring() -> void:
	var cp := GameData.RACE_CHECKPOINTS[race_idx % GameData.RACE_CHECKPOINTS.size()]
	world.race_ring.position = cp + Vector3(0, 6.0, 0)
	world.race_ring.visible = true

func _reset_soccer_ball() -> void:
	if world.soccer_ball:
		world.soccer_ball.global_position = GameData.STADIUM_POS + Vector3(0, 4.0, 0)
		world.soccer_ball.linear_velocity = Vector3.ZERO
		world.soccer_ball.angular_velocity = Vector3.ZERO

func toggle_enter_exit_vehicle() -> void:
	if player.active_vehicle != null:
		player.exit_vehicle()
		return
	var best: Node3D = null
	var best_d := 9.5
	for v in vehicles:
		if not is_instance_valid(v): continue
		var d := v.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = v
	if best != null:
		player.enter_vehicle(best)
	else:
		hud.show_toast("وسیله نقلیه‌ای نزدیک نیست!", Color("#fbbf24"))

func get_active_or_nearby_vehicle() -> Node3D:
	if player.active_vehicle != null:
		return player.active_vehicle
	var best: Node3D = null; var bd := 14.0
	for v in vehicles:
		if not is_instance_valid(v): continue
		var d := v.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d; best = v
	return best

func upgrade_vehicle_part(veh: Node3D, part_key: String) -> void:
	var spec: Dictionary = veh.get("spec")
	var tun := GameData.get_tuning(spec["id"])
	var cur: int = int(tun.get(part_key, 1))
	if cur >= 5:
		return
	var cost := cur * 15000
	if int(GameData.save_data["cash"]) < cost:
		hud.show_toast("پول کافی نیست! در گوشی پول رایگان بگیر", Color("#ff4d6d"))
		return
	GameData.save_data["cash"] = int(GameData.save_data["cash"]) - cost
	tun[part_key] = cur + 1
	GameData.persist_save()
	veh.call("apply_tuning", tun)
	audio.play_upgrade()
	hud.show_toast("⚡ قطعه تقویت شد به لول %d!" % (cur + 1), Color("#38f289"))

func spawn_sandbox_prop(prop_type: String) -> void:
	var pos := player.global_position + Vector3(sin(player.cam_yaw) * 14.0, 0.0, cos(player.cam_yaw) * 14.0)
	_place_prop_internal(prop_type, pos, player.cam_yaw, true)

func _place_prop_internal(prop_type: String, pos: Vector3, yaw: float, broadcast: bool) -> void:
	if prop_type == "ramp":
		world.spawn_ramp(pos, yaw, Color("#00f5d4"))
	elif prop_type == "barrel":
		world.spawn_explosive_barrel(pos)
	elif prop_type == "ball" and world.soccer_ball:
		world.soccer_ball.global_position = pos + Vector3(0, 4.0, 0)
		world.soccer_ball.linear_velocity = Vector3.ZERO
	audio.play_upgrade()
	hud.show_toast("🏗️ آیتم در نقشه قرار گرفت!")
	if broadcast:
		LanManager.send_action("prop", {"prop": prop_type, "x": pos.x, "z": pos.z, "yaw": yaw})

# ==============================================================================
# COMBAT: MELEE, HITSCAN, TRACERS, RPG ROCKETS, GRENADES & EXPLOSIONS
# ==============================================================================
func resolve_melee_hit(origin: Vector3, fwd: Vector3, max_range: float, dmg: float, kb: float) -> bool:
	var hit_any := false
	for n in npc_mgr.npcs:
		if not n["alive"]: continue
		var b: CharacterBody3D = n["body"]
		var to := b.global_position - origin
		to.y = 0.0
		if to.length() < max_range and to.normalized().dot(fwd) > 0.15:
			npc_mgr.damage_npc(n, dmg, fwd * kb + Vector3(0, 8.0, 0), self)
			hit_any = true
	if world.soccer_ball and world.soccer_ball.global_position.distance_to(origin) < 6.0:
		world.soccer_ball.apply_central_impulse(fwd * 420.0 + Vector3(0, 180.0, 0))
		hit_any = true
	for br in world.barrels:
		if is_instance_valid(br) and br.global_position.distance_to(origin) < max_range:
			explode_at(br.global_position, 18.0, 160.0)
			br.queue_free()
			hit_any = true
	return hit_any

func fire_hitscan(origin: Vector3, dir: Vector3, max_range: float, dmg: float) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_range)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	var end_pt := origin + dir * max_range
	var hit_target := false
	if not hit.is_empty():
		end_pt = hit["position"]
		var col: Object = hit["collider"]
		if col is Node and (col as Node).has_meta("npc_entry"):
			npc_mgr.damage_npc((col as Node).get_meta("npc_entry"), dmg, dir * 10.0 + Vector3(0, 4.0, 0), self)
			hit_target = true
		elif col is Node and (col as Node).has_meta("explosive_barrel"):
			explode_at((col as Node3D).global_position, 18.0, 160.0)
			(col as Node).queue_free()
			hit_target = true
		elif col == world.soccer_ball:
			world.soccer_ball.apply_central_impulse(dir * 260.0)
			hit_target = true
	spawn_tracer(origin, end_pt)
	return hit_target

func spawn_tracer(a: Vector3, b: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var d := a.distance_to(b)
	if d < 0.2:
		return
	var bm := BoxMesh.new(); bm.size = Vector3(0.06, 0.06, minf(d, 160.0))
	mi.mesh = bm
	mi.material_override = PbrMaterials.make_emissive(Color(1.0, 0.88, 0.35), 4.0)
	add_child(mi)
	mi.global_position = a.lerp(b, 0.5)
	mi.look_at(b, Vector3.UP)
	tracers.append({"mesh": mi, "t": 0.07})

func spawn_rocket(origin: Vector3, dir: Vector3, dmg: float, blast: float) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.08; cm.bottom_radius = 0.14; cm.height = 1.1
	mi.mesh = cm
	mi.material_override = PbrMaterials.make_emissive(Color(1.0, 0.45, 0.05), 4.5)
	add_child(mi)
	mi.global_position = origin
	rockets.append({"mesh": mi, "vel": dir * 72.0, "life": 3.5, "dmg": dmg, "blast": blast})

func throw_grenade(origin: Vector3, vel: Vector3, dmg: float, blast: float) -> void:
	var rb := RigidBody3D.new()
	rb.position = origin
	rb.linear_velocity = vel
	var mi := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.25; sp.height = 0.5
	mi.mesh = sp; mi.material_override = PbrMaterials.make_emissive(Color(0.25, 0.72, 0.14), 1.2)
	rb.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = 0.25; cs.shape = sh
	rb.add_child(cs)
	add_child(rb)
	grenades.append({"body": rb, "fuse": 1.85, "dmg": dmg, "blast": blast})

func explode_at(pos: Vector3, radius: float, max_dmg: float) -> void:
	audio.play_explosion()
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 1.5; sm.height = 3.0
	orb.mesh = sm
	orb.material_override = PbrMaterials.make_emissive(Color(1.0, 0.44, 0.04), 6.0)
	add_child(orb)
	orb.global_position = pos
	var lt := OmniLight3D.new(); lt.light_color = Color(1.0, 0.55, 0.12); lt.light_energy = 12.0; lt.omni_range = radius * 2.5
	orb.add_child(lt)
	explosions.append({"mesh": orb, "t": 0.0, "max_s": radius * 0.55})

	for n in npc_mgr.npcs:
		if not n["alive"]: continue
		var b: CharacterBody3D = n["body"]
		var d := b.global_position.distance_to(pos)
		if d < radius:
			var f := 1.0 - d / radius
			var push := (b.global_position - pos).normalized() * (28.0 * f) + Vector3(0, 14.0 * f, 0)
			npc_mgr.damage_npc(n, max_dmg * f, push, self)

	for v in vehicles:
		if not is_instance_valid(v): continue
		var d := v.global_position.distance_to(pos)
		if d < radius and v is RigidBody3D:
			var f := 1.0 - d / radius
			(v as RigidBody3D).apply_central_impulse(((v.global_position - pos).normalized() + Vector3(0, 0.6, 0)) * (14000.0 * f))

	var pd := player.global_position.distance_to(pos)
	if pd < radius and not player.cheats["god"]:
		player.take_damage(max_dmg * 0.4 * (1.0 - pd / radius))
	if current_mode == "freeroam":
		wanted_level = mini(5, wanted_level + 1)
		wanted_timer = 26.0

func on_npc_killed(entry: Dictionary) -> void:
	var reward := 4500 if entry["role"] == "zombie" else 3000
	GameData.save_data["cash"] = int(GameData.save_data["cash"]) + reward
	GameData.persist_save()
	if entry["role"] == "zombie":
		zombie_kills += 1
	elif entry["role"] == "tdm_bot":
		if entry["team"] == "milad": tdm_score["azadi"] += 1
		else: tdm_score["milad"] += 1
	elif entry["role"] == "civilian" and current_mode == "freeroam":
		wanted_level = mini(5, wanted_level + 1)
		wanted_timer = 26.0

# ==============================================================================
# MAIN PHYSICS & FRAME LOOP + LAN MULTIPLAYER SYNC (PORT 7000)
# ==============================================================================
func _physics_process(dt: float) -> void:
	_time_acc += dt
	world.animate_world(dt, _time_acc)

	if not running:
		# Scenic orbiting Tehran Azadi & Milad sunset preview behind Main Menu!
		var ang := _time_acc * 0.20
		camera.global_position = Vector3(sin(ang) * 165.0, 62.0, cos(ang) * 165.0)
		camera.look_at(Vector3(0, 26, 0), Vector3.UP)
		return

	player.tick_player(dt, self)
	for v in vehicles:
		if not is_instance_valid(v): continue
		if v is CarVehicle and (v as CarVehicle).is_ai_traffic:
			(v as CarVehicle).ai_cruise_step(player.global_position, dt)
		elif v is SpecialVehicle:
			(v as SpecialVehicle).idle_settle(dt)

	npc_mgr.tick_npcs(dt, player, self)
	_tick_projectiles_and_fx(dt)
	_tick_modes(dt)
	_tick_lan_sync(dt)
	hud.tick_ui(dt, _build_hud_snap())

func _tick_projectiles_and_fx(dt: float) -> void:
	for i in range(tracers.size() - 1, -1, -1):
		tracers[i]["t"] -= dt
		if tracers[i]["t"] <= 0.0:
			tracers[i]["mesh"].queue_free()
			tracers.remove_at(i)

	var space := get_world_3d().direct_space_state
	for i in range(rockets.size() - 1, -1, -1):
		var r: Dictionary = rockets[i]
		r["life"] = float(r["life"]) - dt
		var m: MeshInstance3D = r["mesh"]
		var rvel: Vector3 = r["vel"]
		var nxt: Vector3 = m.global_position + rvel * dt
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(m.global_position, nxt))
		m.global_position = nxt
		if r["life"] <= 0.0 or not hit.is_empty() or nxt.y <= 0.2:
			explode_at(hit["position"] if not hit.is_empty() else nxt, r["blast"], r["dmg"])
			m.queue_free()
			rockets.remove_at(i)

	for i in range(grenades.size() - 1, -1, -1):
		grenades[i]["fuse"] -= dt
		if grenades[i]["fuse"] <= 0.0:
			var gb: RigidBody3D = grenades[i]["body"]
			explode_at(gb.global_position, grenades[i]["blast"], grenades[i]["dmg"])
			gb.queue_free()
			grenades.remove_at(i)

	for i in range(explosions.size() - 1, -1, -1):
		var ex: Dictionary = explosions[i]
		ex["t"] += dt
		var p: float = ex["t"] / 0.55
		if p >= 1.0:
			ex["mesh"].queue_free()
			explosions.remove_at(i)
		else:
			var s := 1.0 + p * float(ex["max_s"])
			ex["mesh"].scale = Vector3(s, s, s)

func _tick_modes(dt: float) -> void:
	if wanted_level > 0:
		wanted_timer -= dt
		if wanted_timer <= 0.0:
			wanted_level = maxi(0, wanted_level - 1)
			wanted_timer = 18.0

	if current_mode == "zombie":
		var alive_z := 0
		for n in npc_mgr.npcs:
			if n["role"] == "zombie" and n["alive"]:
				alive_z += 1
		if alive_z == 0:
			zombie_wait += dt
			if zombie_wait >= 2.8:
				zombie_wait = 0.0
				zombie_wave += 1
				GameData.save_data["cash"] = int(GameData.save_data["cash"]) + zombie_wave * 8000
				_spawn_zombie_wave(5 + zombie_wave * 2)
				hud.show_toast("🧟 موج %d زامبی‌ها رسید!" % zombie_wave, Color("#22c55e"))

	elif current_mode == "race":
		race_time += dt
		var cp := GameData.RACE_CHECKPOINTS[race_idx % GameData.RACE_CHECKPOINTS.size()]
		if Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(cp.x, cp.z)) < 22.0:
			race_idx += 1
			audio.play_upgrade()
			if race_idx >= GameData.RACE_CHECKPOINTS.size():
				race_idx = 0; race_lap += 1
				GameData.save_data["cash"] = int(GameData.save_data["cash"]) + 35000
				audio.play_goal()
				hud.show_toast("🏁 دور تمام شد! +35,000 تومان", Color("#facc15"))
			_position_race_ring()

	# Soccer Goals Check (always live in Azadi Stadium!)
	if world.soccer_ball:
		var bp := world.soccer_ball.global_position - GameData.STADIUM_POS
		if absf(bp.x) < 16.0:
			if bp.z < -86.0 and bp.z > -104.0:
				soccer_score["blue"] += 1
				GameData.save_data["cash"] = int(GameData.save_data["cash"]) + 10000
				audio.play_goal()
				hud.show_toast("⚽ گــــل تیم آبی! (%d - %d)" % [soccer_score["blue"], soccer_score["red"]], Color("#38bdf8"))
				_reset_soccer_ball()
			elif bp.z > 86.0 and bp.z < 104.0:
				soccer_score["red"] += 1
				GameData.save_data["cash"] = int(GameData.save_data["cash"]) + 10000
				audio.play_goal()
				hud.show_toast("⚽ گــــل تیم قرمز! (%d - %d)" % [soccer_score["blue"], soccer_score["red"]], Color("#ff4d6d"))
				_reset_soccer_ball()

func _tick_lan_sync(dt: float) -> void:
	for rid in remote_players.keys():
		var rp: Dictionary = remote_players[rid]
		var node: Node3D = rp["node"]
		node.global_position = node.global_position.lerp(rp["target_pos"], minf(1.0, dt * 14.0))
		node.rotation.y = lerp_angle(node.rotation.y, rp["target_yaw"], minf(1.0, dt * 14.0))

	if LanManager.mode == "offline":
		return
	_net_sync_acc += dt
	if _net_sync_acc < 0.065:
		return
	_net_sync_acc = 0.0
	var v := player.active_vehicle
	LanManager.send_packet({
		"type": "STATE",
		"name": str(GameData.save_data["player_name"]),
		"char": str(GameData.save_data["character_id"]),
		"x": snappedf(player.global_position.x, 0.05),
		"y": snappedf(player.global_position.y, 0.05),
		"z": snappedf(player.global_position.z, 0.05),
		"yaw": snappedf(player.rotation.y, 0.02),
		"w": GameData.WEAPONS[player.weapon_idx]["id"],
		"veh": str(v.get("spec")["id"]) if v != null else ""
	})

func _on_lan_message(msg: Dictionary) -> void:
	var t: String = str(msg.get("type", ""))
	if t == "PLAYER_JOIN":
		hud.show_toast("🎮 %s وارد سرور تهران شد!" % str(msg.get("name", "بازیکن")))
	elif t == "PLAYER_LEAVE":
		var lid := str(msg.get("id", ""))
		if remote_players.has(lid):
			remote_players[lid]["node"].queue_free()
			remote_players.erase(lid)
	elif t == "STATE":
		var pid := str(msg.get("from", ""))
		if pid == "" or pid == LanManager.my_id:
			return
		if not remote_players.has(pid):
			var rig := CharacterRig.new()
			rig.build_character(GameData.get_character_spec(str(msg.get("char", "sara"))), false, str(msg.get("name", "Player")))
			add_child(rig)
			remote_players[pid] = {"node": rig, "target_pos": Vector3.ZERO, "target_yaw": 0.0}
		remote_players[pid]["target_pos"] = Vector3(float(msg.get("x", 0)), float(msg.get("y", 0)), float(msg.get("z", 0)))
		remote_players[pid]["target_yaw"] = float(msg.get("yaw", 0))
		(remote_players[pid]["node"] as CharacterRig).set_weapon(str(msg.get("w", "fist")))
	elif t == "ACTION":
		if msg.get("action", "") == "prop":
			_place_prop_internal(str(msg.get("prop", "ramp")), Vector3(float(msg.get("x", 0)), 0, float(msg.get("z", 0))), float(msg.get("yaw", 0)), false)
	elif t == "CHAT":
		hud.append_chat(str(msg.get("name", "Player")), str(msg.get("text", "")))

func _get_district() -> String:
	var p := player.global_position
	if Vector2(p.x, p.z).distance_to(Vector2(GameData.AZADI_POS.x, GameData.AZADI_POS.z)) < 180.0:
		return "میدان آزادی"
	if Vector2(p.x, p.z).distance_to(Vector2(GameData.MILAD_POS.x, GameData.MILAD_POS.z)) < 200.0:
		return "برج میلاد • شمال تهران"
	if absf(p.x - GameData.AIRPORT_POS.x) < 150.0 and absf(p.z - GameData.AIRPORT_POS.z) < 300.0:
		return "فرودگاه مهرآباد"
	if absf(p.x - GameData.STADIUM_POS.x) < 120.0 and absf(p.z - GameData.STADIUM_POS.z) < 140.0:
		return "استادیوم آزادی"
	return "تهران بزرگ"

func _build_hud_snap() -> Dictionary:
	var w: Dictionary = GameData.WEAPONS[player.weapon_idx]
	var spd := 0.0
	if player.active_vehicle is CarVehicle:
		spd = (player.active_vehicle as CarVehicle).linear_velocity.length() * 3.6
	elif player.active_vehicle is SpecialVehicle:
		spd = absf((player.active_vehicle as SpecialVehicle).speed) * 3.6

	var near_v := ""
	if player.active_vehicle == null:
		for v in vehicles:
			if is_instance_valid(v) and v.global_position.distance_to(player.global_position) < 9.5:
				near_v = str(v.get("spec")["name"])
				break
	var near_g := ""
	for g in GameData.GARAGES:
		if player.global_position.distance_to(g["pos"]) < 24.0:
			near_g = str(g["name"])
			break

	var m_info := ""
	if current_mode == "zombie": m_info = "🧟 موج %d • کشته: %d" % [zombie_wave, zombie_kills]
	elif current_mode == "tdm": m_info = "⚔️ آزادی %d - %d میلاد" % [tdm_score["azadi"], tdm_score["milad"]]
	elif current_mode == "race": m_info = "🏁 دور %d • چک‌پوینت %d/%d • %.1fs" % [race_lap, race_idx + 1, GameData.RACE_CHECKPOINTS.size(), race_time]
	elif current_mode == "soccer": m_info = "⚽ آبی %d - %d قرمز" % [soccer_score["blue"], soccer_score["red"]]

	return {
		"district": _get_district(),
		"cash": GameData.save_data["cash"],
		"wanted": wanted_level,
		"w_icon": w["icon"],
		"w_name": w["name"],
		"ammo": "∞" if (w["melee"] or player.cheats["inf_ammo"]) else str(player.ammo.get(w["id"], 0)),
		"speed_kmh": spd,
		"near_vehicle": near_v,
		"near_garage": near_g,
		"mode_info": m_info,
		"net_players": remote_players.size() + 1
	}
