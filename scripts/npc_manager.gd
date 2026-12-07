class_name NpcManager
extends Node3D

# ==============================================================================
# Tehran Civilians, Zombie Survival Waves, Team Deathmatch Bots & Police AI
# ==============================================================================

var npcs: Array[Dictionary] = []

func clear_non_civilians() -> void:
	for i in range(npcs.size() - 1, -1, -1):
		if npcs[i]["role"] != "civilian":
			var b: CharacterBody3D = npcs[i]["body"]
			if is_instance_valid(b):
				b.queue_free()
			npcs.remove_at(i)

func spawn_initial_civilians() -> void:
	for i in range(14):
		var near_milad := i >= 8
		var center := GameData.MILAD_POS + Vector3(0, 0, 118) if near_milad else GameData.AZADI_POS + Vector3(0, 0, 128)
		var ang := randf() * TAU
		var r := randf_range(18.0, 68.0)
		spawn_npc(center + Vector3(cos(ang) * r, 0.4, sin(ang) * r), "civilian", "")

func spawn_npc(pos: Vector3, role: String, team: String, wave := 1) -> void:
	var body := CharacterBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.44; cap.height = 1.9
	cs.shape = cap; cs.position.y = 0.95
	body.add_child(cs)

	var is_z := role == "zombie"
	var cspec: Dictionary = GameData.CHARACTERS[randi() % GameData.CHARACTERS.size()]
	var tag := ""
	var tcol := Color("#38bdf8")
	if role == "tdm_bot":
		tag = "تیم آزادی" if team == "azadi" else "تیم میلاد"
		tcol = Color("#38bdf8") if team == "azadi" else Color("#ff4d6d")
	var rig := CharacterRig.new()
	rig.build_character(cspec, is_z, tag, tcol)
	if role == "tdm_bot":
		rig.set_weapon("ak47")
	body.add_child(rig)
	add_child(body)

	var entry := {
		"body": body,
		"rig": rig,
		"role": role,
		"team": team,
		"hp": (70.0 + wave * 16.0) if is_z else (110.0 if role == "tdm_bot" else 65.0),
		"speed": (8.5 + minf(5.5, wave * 0.6)) if is_z else (10.0 if role == "tdm_bot" else 5.2),
		"yaw": randf() * TAU,
		"walk": randf() * 6.0,
		"wander": randf_range(1.5, 4.5),
		"attack_cd": 0.0,
		"ragdoll": false,
		"ragdoll_t": 0.0,
		"alive": true
	}
	body.set_meta("npc_entry", entry)
	npcs.append(entry)

func damage_npc(entry: Dictionary, dmg: float, impulse: Vector3, main_ref: Node) -> void:
	if not entry["alive"]:
		return
	entry["hp"] -= dmg
	var b: CharacterBody3D = entry["body"]
	b.velocity += impulse
	if impulse.length() > 8.0 or entry["hp"] <= 0.0:
		entry["ragdoll"] = true
		entry["ragdoll_t"] = 3.2 if entry["hp"] <= 0.0 else 1.4
	if entry["hp"] <= 0.0:
		entry["alive"] = false
		main_ref.call("on_npc_killed", entry)

func tick_npcs(dt: float, player: PlayerController, main_ref: Node) -> void:
	for i in range(npcs.size() - 1, -1, -1):
		var n: Dictionary = npcs[i]
		var b: CharacterBody3D = n["body"]
		var r: CharacterRig = n["rig"]
		if not is_instance_valid(b):
			npcs.remove_at(i)
			continue

		if n["ragdoll"]:
			n["ragdoll_t"] -= dt
			b.velocity.y -= 24.0 * dt
			b.move_and_slide()
			if b.is_on_floor():
				b.velocity.x *= 0.84; b.velocity.z *= 0.84
			r.body_pivot.rotation.x = PI * 0.5
			if not n["alive"] and n["ragdoll_t"] <= 0.0:
				b.queue_free()
				npcs.remove_at(i)
				continue
			elif n["alive"] and n["ragdoll_t"] <= 0.0:
				n["ragdoll"] = false
				r.body_pivot.rotation = Vector3.ZERO
			continue

		if not n["alive"]:
			continue
		if n["attack_cd"] > 0.0:
			n["attack_cd"] -= dt

		var role: String = n["role"]
		var moving := false
		if role == "zombie":
			var to_p := player.global_position - b.global_position
			to_p.y = 0.0
			var dist := to_p.length()
			n["yaw"] = atan2(to_p.x, to_p.z)
			if dist > 2.4:
				var dir := to_p.normalized()
				b.velocity.x = dir.x * n["speed"]
				b.velocity.z = dir.z * n["speed"]
				moving = true
			else:
				b.velocity.x = 0.0; b.velocity.z = 0.0
				if n["attack_cd"] <= 0.0:
					n["attack_cd"] = 1.05
					player.take_damage(12.0)
		elif role == "tdm_bot":
			var is_enemy: bool = n["team"] != player.team
			var to_p := player.global_position - b.global_position
			to_p.y = 0.0
			var dist := to_p.length()
			if is_enemy and dist < 240.0:
				n["yaw"] = atan2(to_p.x, to_p.z)
				if dist > 28.0:
					var dir := to_p.normalized()
					b.velocity.x = dir.x * n["speed"]
					b.velocity.z = dir.z * n["speed"]
					moving = true
				else:
					b.velocity.x = 0.0; b.velocity.z = 0.0
					if n["attack_cd"] <= 0.0:
						n["attack_cd"] = randf_range(0.75, 1.35)
						if randf() < 0.35:
							player.take_damage(9.0)
						main_ref.call("spawn_tracer", b.global_position + Vector3(0, 1.5, 0), player.global_position + Vector3(0, 1.3, 0))
		else:
			n["wander"] -= dt
			if n["wander"] <= 0.0:
				n["wander"] = randf_range(2.5, 5.0)
				n["yaw"] += randf_range(-2.2, 2.2)
			b.velocity.x = sin(n["yaw"]) * n["speed"]
			b.velocity.z = cos(n["yaw"]) * n["speed"]
			moving = true

		b.velocity.y -= 24.0 * dt
		b.move_and_slide()
		b.rotation.y = n["yaw"]
		if moving:
			n["walk"] += dt * 8.0
		r.animate(n["walk"], moving, role == "tdm_bot", 0.0, 0, role == "zombie")
