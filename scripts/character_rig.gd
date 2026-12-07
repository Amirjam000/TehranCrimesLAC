class_name CharacterRig
extends Node3D

# ==============================================================================
# Smooth Sculpted Articulated 3D Character & 9 Detailed Held 3D Weapons
# ==============================================================================

var body_pivot: Node3D
var head_node: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var weapon_mount: Node3D
var _weapon_node: Node3D
var _current_weapon := ""
var _name_label: Label3D

func build_character(char_spec: Dictionary, is_zombie := false, nametag := "", tag_color := Color("#00f5d4")) -> void:
	for c in get_children():
		c.queue_free()

	body_pivot = Node3D.new()
	add_child(body_pivot)

	var skin_col: Color = Color("#6b9e59") if is_zombie else char_spec.get("skin", Color("#e7b999"))
	var jacket_col: Color = Color("#364234") if is_zombie else char_spec.get("jacket", Color("#d90429"))
	var pants_col: Color = Color("#202422") if is_zombie else char_spec.get("pants", Color("#1e293b"))
	var hair_col: Color = Color("#181e18") if is_zombie else char_spec.get("hair", Color("#111111"))

	var skin_m := StandardMaterial3D.new(); skin_m.albedo_color = skin_col; skin_m.roughness = 0.65
	var jack_m := StandardMaterial3D.new(); jack_m.albedo_color = jacket_col; jack_m.roughness = 0.52; jack_m.metallic = 0.12
	var pant_m := StandardMaterial3D.new(); pant_m.albedo_color = pants_col; pant_m.roughness = 0.72
	var shoe_m := StandardMaterial3D.new(); shoe_m.albedo_color = Color("#12151c"); shoe_m.roughness = 0.6

	# Athletic GTA/LAC Proportioned Torso & Tactical Collar/Vest
	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new(); tm.radius = 0.21; tm.height = 0.84
	torso.mesh = tm; torso.material_override = jack_m
	torso.scale = Vector3(1.18, 1.0, 0.72)
	torso.position = Vector3(0, 1.24, 0)
	body_pivot.add_child(torso)

	if not is_zombie and char_spec.has("accent"):
		var vest := MeshInstance3D.new()
		var vm := CylinderMesh.new(); vm.top_radius = 0.23; vm.bottom_radius = 0.21; vm.height = 0.26; vm.radial_segments = 12
		vest.mesh = vm
		vest.scale = Vector3(1.12, 1.0, 0.76)
		vest.material_override = PbrMaterials.make_emissive(char_spec["accent"], 0.8) if char_spec.get("visor", false) else StandardMaterial3D.new()
		if not char_spec.get("visor", false):
			(vest.material_override as StandardMaterial3D).albedo_color = char_spec["accent"]
		vest.position = Vector3(0, 1.32, 0)
		body_pivot.add_child(vest)

	# Smooth Athletic Articulated Legs
	left_leg = _make_limb(-0.14, 0.86, 0.105, 0.82, pant_m, shoe_m, true)
	right_leg = _make_limb(0.14, 0.86, 0.105, 0.82, pant_m, shoe_m, true)
	body_pivot.add_child(left_leg)
	body_pivot.add_child(right_leg)

	# Smooth Athletic Articulated Arms
	left_arm = _make_limb(-0.34, 1.52, 0.085, 0.66, jack_m, skin_m, false)
	right_arm = _make_limb(0.34, 1.52, 0.085, 0.66, jack_m, skin_m, false)
	body_pivot.add_child(left_arm)
	body_pivot.add_child(right_arm)

	weapon_mount = Node3D.new()
	weapon_mount.position = Vector3(0, -0.58, 0.12)
	right_arm.add_child(weapon_mount)

	# Sculpted Head + Hair + Sunglasses / Cyber Visor / Zombie Eyes
	head_node = Node3D.new()
	head_node.position = Vector3(0, 1.84, 0)
	var skull := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.23; sm.height = 0.48
	skull.mesh = sm; skull.material_override = skin_m
	head_node.add_child(skull)

	var hair := MeshInstance3D.new()
	var hm := SphereMesh.new(); hm.radius = 0.245; hm.height = 0.30
	hair.mesh = hm
	var hmat := StandardMaterial3D.new(); hmat.albedo_color = hair_col; hmat.roughness = 0.55
	hair.material_override = hmat
	hair.position = Vector3(0, 0.12, -0.02)
	head_node.add_child(hair)

	if is_zombie:
		var emat := PbrMaterials.make_emissive(Color(1.0, 0.10, 0.14), 3.2)
		for ex in [-0.08, 0.08]:
			var eye := MeshInstance3D.new()
			var esm := SphereMesh.new(); esm.radius = 0.04; esm.height = 0.08
			eye.mesh = esm; eye.material_override = emat
			eye.position = Vector3(ex, 0.02, 0.21)
			head_node.add_child(eye)
	elif char_spec.get("visor", false):
		var visor := MeshInstance3D.new()
		var vbm := BoxMesh.new(); vbm.size = Vector3(0.36, 0.10, 0.08)
		visor.mesh = vbm
		visor.material_override = PbrMaterials.make_emissive(char_spec.get("accent", Color("#00e5ff")), 1.4)
		visor.position = Vector3(0, 0.03, 0.21)
		head_node.add_child(visor)

	body_pivot.add_child(head_node)

	if nametag != "":
		_name_label = Label3D.new()
		_name_label.text = nametag
		_name_label.position = Vector3(0, 2.45, 0)
		_name_label.font_size = 44
		_name_label.pixel_size = 0.012
		_name_label.modulate = tag_color
		_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(_name_label)

func _make_limb(px: float, py: float, radius: float, length: float, main_m: Material, tip_m: Material, is_leg: bool) -> Node3D:
	var piv := Node3D.new()
	piv.position = Vector3(px, py, 0)
	var limb := MeshInstance3D.new()
	var cm := CapsuleMesh.new(); cm.radius = radius; cm.height = length
	limb.mesh = cm; limb.material_override = main_m
	limb.position.y = -length * 0.45
	piv.add_child(limb)

	var tip := MeshInstance3D.new()
	if is_leg:
		var bm := BoxMesh.new(); bm.size = Vector3(0.22, 0.14, 0.34)
		tip.mesh = bm; tip.position = Vector3(0, -length * 0.94, 0.06)
	else:
		var sm := SphereMesh.new(); sm.radius = 0.10; sm.height = 0.20
		tip.mesh = sm; tip.position = Vector3(0, -length * 0.88, 0)
	tip.material_override = tip_m
	piv.add_child(tip)
	return piv

func set_weapon(weapon_id: String) -> void:
	if _current_weapon == weapon_id:
		return
	_current_weapon = weapon_id
	if _weapon_node:
		_weapon_node.queue_free()
		_weapon_node = null
	if weapon_id == "" or weapon_id == "fist":
		return

	_weapon_node = Node3D.new()
	var metal := StandardMaterial3D.new(); metal.albedo_color = Color("#1f242d"); metal.metallic = 0.85; metal.roughness = 0.28
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color("#8d5524"); wood.roughness = 0.65
	var olive := StandardMaterial3D.new(); olive.albedo_color = Color("#3f6212"); olive.roughness = 0.55

	match weapon_id:
		"bat":
			_add_part(_weapon_node, CylinderMesh.new(), Vector3(0.05, 0.95, 0.05), Vector3(0, 0.35, 0.15), wood, Vector3(0.55, 0, 0))
		"pistol":
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.07, 0.10, 0.34), Vector3(0, 0.05, 0.18), metal)
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.06, 0.16, 0.09), Vector3(0, -0.05, 0.06), metal)
		"smg":
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.09, 0.12, 0.48), Vector3(0, 0.05, 0.22), metal)
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.05, 0.26, 0.07), Vector3(0, -0.10, 0.24), metal)
		"ak47":
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.08, 0.12, 0.78), Vector3(0, 0.06, 0.32), metal)
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.07, 0.12, 0.28), Vector3(0, 0.02, -0.14), wood)
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.09, 0.10, 0.26), Vector3(0, 0.04, 0.38), wood)
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.05, 0.26, 0.09), Vector3(0, -0.12, 0.30), metal, Vector3(0.28, 0, 0))
		"shotgun":
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.08, 0.10, 0.85), Vector3(0, 0.06, 0.36), metal)
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.10, 0.10, 0.28), Vector3(0, 0.02, 0.42), wood)
		"sniper":
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.07, 0.10, 1.15), Vector3(0, 0.06, 0.48), metal)
			_add_part(_weapon_node, BoxMesh.new(), Vector3(0.07, 0.09, 0.34), Vector3(0, 0.16, 0.22), metal)
		"rpg":
			_add_part(_weapon_node, CylinderMesh.new(), Vector3(0.12, 1.15, 0.12), Vector3(0, 0.12, 0.26), olive, Vector3(PI * 0.5, 0, 0))
			_add_part(_weapon_node, SphereMesh.new(), Vector3(0.16, 0.24, 0.16), Vector3(0, 0.12, 0.88), PbrMaterials.make_emissive(Color("#dc2626"), 0.5))
		"grenade":
			_add_part(_weapon_node, SphereMesh.new(), Vector3(0.13, 0.15, 0.13), Vector3(0, 0, 0.10), olive)

	weapon_mount.add_child(_weapon_node)

func _add_part(parent: Node3D, mesh_res: Mesh, sc: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	mi.scale = sc
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)

func animate(walk_phase: float, moving: bool, holding_gun: bool, melee_timer: float, melee_type: int, is_zombie := false) -> void:
	var sw := sin(walk_phase) * 0.72 if moving else 0.0
	left_leg.rotation.x = sw
	right_leg.rotation.x = -sw
	if is_zombie:
		left_arm.rotation.x = -1.45
		right_arm.rotation.x = -1.45
		return
	left_arm.rotation.x = -sw * 0.65
	right_arm.rotation.x = -1.38 if holding_gun else sw * 0.65
	right_arm.rotation.z = 0.0
	body_pivot.rotation.y = 0.0

	if melee_timer > 0.0:
		var p := sin(clampf(melee_timer / 0.28, 0.0, 1.0) * PI)
		if melee_type == 0:
			left_arm.rotation.x = -1.95 * p
		elif melee_type == 1:
			right_arm.rotation.x = -2.05 * p
		elif melee_type == 2:
			# Spinning High Kick!
			right_leg.rotation.x = -1.85 * p
			body_pivot.rotation.y = p * 0.9
		else:
			# Baseball Bat Smash!
			right_arm.rotation.x = -2.1 * p
			right_arm.rotation.z = -1.1 * p
