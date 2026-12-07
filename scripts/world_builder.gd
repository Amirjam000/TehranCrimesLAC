class_name WorldBuilder
extends Node3D

# ==============================================================================
# Greater Tehran Open-World 3D Builder (Milad Tower, Azadi Square, Mehrabad Airport,
# Azadi Soccer Stadium, 2 Tuning Garages, Alborz Mountains, Highways, Stunt Ramps)
# ==============================================================================

var milad_beacon_light: OmniLight3D
var garage_rings: Array[MeshInstance3D] = []
var soccer_ball: RigidBody3D
var race_ring: MeshInstance3D
var barrels: Array[RigidBody3D] = []
var city_buildings: Array[Dictionary] = []

func build_tehran() -> void:
	_build_ground_and_highways()
	_build_azadi_square()
	_build_milad_tower()
	_build_mehrabad_airport()
	_build_soccer_stadium()
	_build_tuning_garages()
	_build_alborz_mountains()
	_build_city_skyline_and_trees()
	_build_stunt_ramps()
	_build_explosive_barrels()
	_build_race_ring()

func _add_static_box(pos: Vector3, size: Vector3, mat: Material, rot_y := 0.0, rot_x := 0.0, parent: Node3D = self) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation = Vector3(rot_x, rot_y, 0.0)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	parent.add_child(sb)
	return sb

func _build_ground_and_highways() -> void:
	# Vast Tehran Ground Plane with StaticBody3D collider
	var ground_mat := PbrMaterials.make_textured_mat(
		"res://assets/textures/grass_albedo.png",
		"res://assets/textures/grass_normal.png",
		"", Vector3(120, 120, 1), 0.92, 0.02
	)
	ground_mat.albedo_color = Color(0.55, 0.58, 0.56) # Urban Tehran concrete-earth tint
	_add_static_box(Vector3(0, -0.5, 0), Vector3(GameData.WORLD_HALF * 2.4, 1.0, GameData.WORLD_HALF * 2.4), ground_mat)

	# Normal-Mapped Multi-Lane Tehran Highways (Hemmat, Modares, Azadi Blvd)
	var road_mat_ns := PbrMaterials.make_textured_mat(
		"res://assets/textures/asphalt_albedo.png",
		"res://assets/textures/asphalt_normal.png",
		"res://assets/textures/asphalt_roughness.png",
		Vector3(1, 75, 1), 0.85, 0.05
	)
	var road_mat_ew := PbrMaterials.make_textured_mat(
		"res://assets/textures/asphalt_albedo.png",
		"res://assets/textures/asphalt_normal.png",
		"res://assets/textures/asphalt_roughness.png",
		Vector3(1, 75, 1), 0.85, 0.05
	)

	var span := GameData.WORLD_HALF * 2.0
	for rx in GameData.ROAD_X:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(GameData.ROAD_W, span)
		mi.mesh = pm
		mi.material_override = road_mat_ns
		mi.position = Vector3(rx, 0.06, 0)
		add_child(mi)

	for rz in GameData.ROAD_Z:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(GameData.ROAD_W, span)
		mi.mesh = pm
		mi.material_override = road_mat_ew
		mi.rotation.y = PI * 0.5
		mi.position = Vector3(0, 0.08, rz)
		add_child(mi)

	# Streetlamps along central Azadi & Milad avenues
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.28, 0.32, 0.38)
	pole_mat.metallic = 0.7
	var bulb_mat := PbrMaterials.make_emissive(Color(1.0, 0.88, 0.62), 2.8)
	for i in range(-960, 961, 120):
		if abs(i) < 150:
			continue
		for sx in [-21.0, 21.0]:
			var pole := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.16; cm.bottom_radius = 0.24; cm.height = 11.0
			pole.mesh = cm
			pole.material_override = pole_mat
			pole.position = Vector3(sx, 5.5, float(i))
			add_child(pole)
			var lamp := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.6, 0.35, 0.65)
			lamp.mesh = bm
			lamp.material_override = bulb_mat
			lamp.position = Vector3(sx - signf(sx) * 0.9, 10.9, float(i))
			add_child(lamp)

func _build_azadi_square() -> void:
	var root := Node3D.new()
	root.position = GameData.AZADI_POS
	add_child(root)

	# Circular Asphalt Roundabout Road Ring (seamless clean asphalt)
	var ring := MeshInstance3D.new()
	var rmesh := CylinderMesh.new()
	rmesh.top_radius = 136.0; rmesh.bottom_radius = 136.0; rmesh.height = 0.14; rmesh.radial_segments = 44
	ring.mesh = rmesh
	ring.material_override = PbrMaterials.make_textured_mat("res://assets/textures/asphalt_clean.png", "res://assets/textures/asphalt_normal.png", "", Vector3(18, 18, 1), 0.84)
	ring.position.y = 0.10
	root.add_child(ring)

	# Lush Green Roundabout Lawn
	var lawn := MeshInstance3D.new()
	var lmesh := CylinderMesh.new()
	lmesh.top_radius = 102.0; lmesh.bottom_radius = 102.0; lmesh.height = 0.28; lmesh.radial_segments = 36
	lawn.mesh = lmesh
	lawn.material_override = PbrMaterials.make_textured_mat("res://assets/textures/grass_albedo.png", "res://assets/textures/grass_normal.png", "", Vector3(14, 14, 1), 0.92)
	lawn.position.y = 0.18
	root.add_child(lawn)

	# Turquoise Persian Geometric Tile Inner Plaza
	var plaza := MeshInstance3D.new()
	var pmesh := CylinderMesh.new()
	pmesh.top_radius = 62.0; pmesh.bottom_radius = 63.0; pmesh.height = 0.45; pmesh.radial_segments = 32
	plaza.mesh = pmesh
	plaza.material_override = PbrMaterials.make_textured_mat("res://assets/textures/persian_tile_albedo.png", "res://assets/textures/persian_tile_normal.png", "", Vector3(16, 16, 1), 0.55)
	plaza.position.y = 0.30
	root.add_child(plaza)

	# 4 Glowing Turquoise Reflecting Fountains
	var water_mat := PbrMaterials.make_emissive(Color(0.08, 0.78, 0.95), 0.85)
	water_mat.roughness = 0.12
	for i in range(4):
		var ang := i * PI * 0.5 + PI * 0.25
		var pool := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 12.0; pm.bottom_radius = 12.5; pm.height = 0.8; pm.radial_segments = 20
		pool.mesh = pm
		pool.material_override = water_mat
		pool.position = Vector3(cos(ang) * 42.0, 0.55, sin(ang) * 42.0)
		root.add_child(pool)

	# Sculpted GLB Azadi Tower Monument (برج آزادی)
	var azadi_scene: PackedScene = load("res://assets/models/landmark_azadi.glb")
	if azadi_scene:
		var inst := azadi_scene.instantiate()
		inst.position.y = 0.4
		root.add_child(inst)
	# Pier colliders (leaving central arch passable to walk/drive under!)
	var invisible := StandardMaterial3D.new()
	invisible.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	invisible.albedo_color = Color(1, 1, 1, 0)
	for sx in [-22.0, 22.0]:
		var sb := StaticBody3D.new()
		sb.position = Vector3(sx, 12.0, 0.0)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(12.0, 24.0, 22.0)
		cs.shape = bs
		sb.add_child(cs)
		root.add_child(sb)

	# Monument architectural uplight
	var glow_light := OmniLight3D.new()
	glow_light.position = Vector3(0, 22, 0)
	glow_light.light_color = Color(0.15, 0.88, 1.0)
	glow_light.light_energy = 5.0
	glow_light.omni_range = 65.0
	root.add_child(glow_light)

func _build_milad_tower() -> void:
	var root := Node3D.new()
	root.position = GameData.MILAD_POS
	add_child(root)

	# Grand Octagonal Marble Plaza
	var plaza := MeshInstance3D.new()
	var pmesh := CylinderMesh.new()
	pmesh.top_radius = 84.0; pmesh.bottom_radius = 86.0; pmesh.height = 0.55; pmesh.radial_segments = 24
	plaza.mesh = pmesh
	plaza.material_override = PbrMaterials.make_textured_mat("res://assets/textures/azadi_marble_albedo.png", "res://assets/textures/azadi_marble_normal.png", "", Vector3(14, 14, 1), 0.55)
	plaza.position.y = 0.28
	root.add_child(plaza)

	# Sculpted GLB Milad Tower (برج میلاد — 336m tall!)
	var milad_scene: PackedScene = load("res://assets/models/landmark_milad.glb")
	if milad_scene:
		var inst := milad_scene.instantiate()
		inst.position.y = 0.5
		root.add_child(inst)

	# Solid cylinder tower collider
	var sb := StaticBody3D.new()
	sb.position = Vector3(0, 120.0, 0)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 22.0; sh.height = 240.0
	cs.shape = sh
	sb.add_child(cs)
	root.add_child(sb)

	# Pulsing Red Aviation Beacon at Top Spire!
	var beacon_mesh := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 3.2; sp.height = 6.4
	beacon_mesh.mesh = sp
	beacon_mesh.material_override = PbrMaterials.make_emissive(Color(1.0, 0.12, 0.14), 5.0)
	beacon_mesh.position = Vector3(0, 338.0, 0)
	root.add_child(beacon_mesh)

	milad_beacon_light = OmniLight3D.new()
	milad_beacon_light.position = Vector3(0, 338.0, 0)
	milad_beacon_light.light_color = Color(1.0, 0.12, 0.16)
	milad_beacon_light.light_energy = 8.0
	milad_beacon_light.omni_range = 120.0
	root.add_child(milad_beacon_light)

	# Plaza Helipad beside Milad Tower
	var pad := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 15.0; pm.bottom_radius = 15.0; pm.height = 0.35; pm.radial_segments = 24
	pad.mesh = pm
	pad.material_override = PbrMaterials.make_textured_mat("res://assets/textures/asphalt_albedo.png", "", "", Vector3(2, 2, 1), 0.85)
	pad.position = Vector3(54.0, 0.55, 36.0)
	root.add_child(pad)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 12.2; tm.outer_radius = 13.4
	ring.mesh = tm
	ring.material_override = PbrMaterials.make_emissive(Color(1.0, 0.78, 0.12), 2.2)
	ring.position = Vector3(54.0, 0.82, 36.0)
	root.add_child(ring)

func _build_mehrabad_airport() -> void:
	var root := Node3D.new()
	root.position = GameData.AIRPORT_POS
	add_child(root)

	# Long Runway Tarmac Strip
	var rw := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(64.0, 520.0)
	rw.mesh = pm
	rw.material_override = PbrMaterials.make_textured_mat("res://assets/textures/runway_albedo.png", "res://assets/textures/asphalt_normal.png", "", Vector3(1, 5, 1), 0.82)
	rw.position.y = 0.12
	root.add_child(rw)

	# Glowing Green Runway Edge Beacons
	var green_glow := PbrMaterials.make_emissive(Color(0.18, 0.96, 0.52), 3.0)
	for z in range(-240, 241, 48):
		for sx in [-34.0, 34.0]:
			var b := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.65; sm.height = 1.3
			b.mesh = sm
			b.material_override = green_glow
			b.position = Vector3(sx, 0.75, float(z))
			root.add_child(b)

	# Steel Hangar & ATC Control Tower
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.32, 0.36, 0.42)
	steel.metallic = 0.55; steel.roughness = 0.45
	_add_static_box(Vector3(-62, 7.0, -45), Vector3(36, 14, 3), steel, 0, 0, root)
	_add_static_box(Vector3(-62, 7.0, -5), Vector3(36, 14, 3), steel, 0, 0, root)
	_add_static_box(Vector3(-62, 14.5, -25), Vector3(38, 2.2, 44), steel, 0, 0, root)

	# Control Tower
	var conc := StandardMaterial3D.new()
	conc.albedo_color = Color(0.84, 0.87, 0.90)
	_add_static_box(Vector3(-62, 19.0, 55), Vector3(9, 38, 9), conc, 0, 0, root)
	var cab := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 9.5; cm.bottom_radius = 6.8; cm.height = 7.0; cm.radial_segments = 8
	cab.mesh = cm
	cab.material_override = PbrMaterials.make_emissive(Color(0.08, 0.62, 0.92), 0.75)
	cab.position = Vector3(-62, 41.5, 55)
	root.add_child(cab)

	# Airport Helipad
	var hring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 12.5; tm.outer_radius = 13.8
	hring.mesh = tm
	hring.material_override = PbrMaterials.make_emissive(Color(1.0, 0.82, 0.14), 2.2)
	hring.position = Vector3(-62, 0.35, 118)
	root.add_child(hring)

func _build_soccer_stadium() -> void:
	var root := Node3D.new()
	root.position = GameData.STADIUM_POS
	add_child(root)

	var pitch := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(130.0, 185.0)
	pitch.mesh = pm
	pitch.material_override = PbrMaterials.make_textured_mat("res://assets/textures/soccer_pitch.png", "res://assets/textures/grass_normal.png", "", Vector3(1, 1, 1), 0.86)
	pitch.position.y = 0.12
	root.add_child(pitch)

	# Goal Frames (North Blue & South Red)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color.WHITE
	for gz in [-86.0, 86.0]:
		_add_static_box(Vector3(-15, 5.5, gz), Vector3(0.9, 11.0, 0.9), white, 0, 0, root)
		_add_static_box(Vector3(15, 5.5, gz), Vector3(0.9, 11.0, 0.9), white, 0, 0, root)
		_add_static_box(Vector3(0, 11.0, gz), Vector3(31.0, 0.9, 0.9), white, 0, 0, root)

	# Low perimeter walls
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.14, 0.18, 0.26)
	_add_static_box(Vector3(-67, 2.0, 0), Vector3(2.4, 4.0, 188), wall, 0, 0, root)
	_add_static_box(Vector3(67, 2.0, 0), Vector3(2.4, 4.0, 188), wall, 0, 0, root)

	# Real Physics Giant Soccer Ball (RigidBody3D!)
	soccer_ball = RigidBody3D.new()
	soccer_ball.position = GameData.STADIUM_POS + Vector3(0, 3.6, 0)
	soccer_ball.mass = 18.0
	var pmat := PhysicsMaterial.new()
	pmat.bounce = 0.68
	pmat.friction = 0.45
	soccer_ball.physics_material_override = pmat
	var bmi := MeshInstance3D.new()
	var bsm := SphereMesh.new()
	bsm.radius = 3.2; bsm.height = 6.4
	bmi.mesh = bsm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.98, 0.98, 0.99)
	bm.roughness = 0.35
	bmi.material_override = bm
	soccer_ball.add_child(bmi)
	var bcs := CollisionShape3D.new()
	var bsh := SphereShape3D.new()
	bsh.radius = 3.2
	bcs.shape = bsh
	soccer_ball.add_child(bcs)
	add_child(soccer_ball)

func _build_tuning_garages() -> void:
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.13, 0.16, 0.24)
	wall_mat.metallic = 0.4; wall_mat.roughness = 0.5
	var cyan_neon := PbrMaterials.make_emissive(Color(0.0, 0.96, 0.84), 3.0)
	var orange_neon := PbrMaterials.make_emissive(Color(1.0, 0.48, 0.0), 2.8)

	for g in GameData.GARAGES:
		var root := Node3D.new()
		root.position = g["pos"]
		add_child(root)
		_add_static_box(Vector3(0, 11.5, 0), Vector3(36, 2.2, 28), wall_mat, 0, 0, root)
		_add_static_box(Vector3(0, 5.5, -13), Vector3(36, 11, 2.2), wall_mat, 0, 0, root)
		_add_static_box(Vector3(-17, 5.5, 0), Vector3(2.2, 11, 28), wall_mat, 0, 0, root)
		_add_static_box(Vector3(17, 5.5, 0), Vector3(2.2, 11, 28), wall_mat, 0, 0, root)

		var bar1 := MeshInstance3D.new()
		var bm1 := BoxMesh.new(); bm1.size = Vector3(36.6, 0.7, 0.7)
		bar1.mesh = bm1; bar1.material_override = cyan_neon; bar1.position = Vector3(0, 12.6, 14.2)
		root.add_child(bar1)

		var bar2 := MeshInstance3D.new()
		var bm2 := BoxMesh.new(); bm2.size = Vector3(36.6, 0.45, 0.45)
		bar2.mesh = bm2; bar2.material_override = orange_neon; bar2.position = Vector3(0, 10.6, 14.2)
		root.add_child(bar2)

		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new(); tm.inner_radius = 8.4; tm.outer_radius = 9.4
		ring.mesh = tm; ring.material_override = cyan_neon; ring.position = Vector3(0, 0.35, 3.0)
		root.add_child(ring)
		garage_rings.append(ring)

		var lbl := Label3D.new()
		lbl.text = "🔧 " + g["name"]
		lbl.position = Vector3(0, 15.8, 14.2)
		lbl.font_size = 72
		lbl.pixel_size = 0.045
		lbl.modulate = Color(0.0, 0.96, 0.84)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		root.add_child(lbl)

func _build_alborz_mountains() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.32, 0.36, 0.46)
	rock.roughness = 0.95
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color(0.94, 0.96, 0.99)
	snow.roughness = 0.65

	for i in range(16):
		var x := -1900.0 + i * 250.0 + rng.randf_range(-40, 40)
		var z := -1780.0 + rng.randf_range(-120, 80)
		var h := rng.randf_range(260.0, 520.0)
		var r := rng.randf_range(190.0, 320.0)
		var peak := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.0; cm.bottom_radius = r; cm.height = h; cm.radial_segments = 6
		peak.mesh = cm; peak.material_override = rock
		peak.position = Vector3(x, h * 0.5 - 10.0, z)
		peak.rotation.y = rng.randf_range(0, PI)
		add_child(peak)

		var cap := MeshInstance3D.new()
		var scm := CylinderMesh.new()
		scm.top_radius = 2.0; scm.bottom_radius = r * 0.35; scm.height = h * 0.35; scm.radial_segments = 6
		cap.mesh = scm; cap.material_override = snow
		cap.position = Vector3(x, h * 0.82 - 10.0, z)
		cap.rotation.y = peak.rotation.y
		add_child(cap)

func _is_reserved(x: float, z: float, pad: float) -> bool:
	for rx in GameData.ROAD_X:
		if absf(x - rx) < GameData.ROAD_W * 0.5 + pad + 8.0:
			return true
	for rz in GameData.ROAD_Z:
		if absf(z - rz) < GameData.ROAD_W * 0.5 + pad + 8.0:
			return true
	if Vector2(x, z).distance_to(Vector2(GameData.AZADI_POS.x, GameData.AZADI_POS.z)) < 162.0 + pad:
		return true
	if Vector2(x, z).distance_to(Vector2(GameData.MILAD_POS.x, GameData.MILAD_POS.z)) < 138.0 + pad:
		return true
	if absf(x - GameData.AIRPORT_POS.x) < 125.0 + pad and absf(z - GameData.AIRPORT_POS.z) < 290.0 + pad:
		return true
	if absf(x - GameData.STADIUM_POS.x) < 95.0 + pad and absf(z - GameData.STADIUM_POS.z) < 125.0 + pad:
		return true
	for g in GameData.GARAGES:
		var gp: Vector3 = g["pos"]
		if Vector2(x, z).distance_to(Vector2(gp.x, gp.z)) < 48.0 + pad:
			return true
	return false

func _build_city_skyline_and_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 14052026

	var trav_mat := PbrMaterials.make_textured_mat("res://assets/textures/travertine_albedo.png", "res://assets/textures/travertine_normal.png", "", Vector3(2, 4, 1), 0.65, 0.08)
	var glass_mat := PbrMaterials.make_textured_mat("res://assets/textures/glass_tower_albedo.png", "res://assets/textures/glass_tower_normal.png", "", Vector3(2, 5, 1), 0.22, 0.68)
	var neon_colors := [Color(0.0, 0.92, 1.0), Color(1.0, 0.18, 0.56), Color(1.0, 0.78, 0.14), Color(0.22, 0.96, 0.54)]

	var block_starts := [-1360.0, -960.0, -440.0, 80.0, 600.0, 1120.0]
	var block_widths := [240.0, 360.0, 360.0, 360.0, 360.0, 240.0]

	for bx in range(block_starts.size()):
		for bz in range(block_starts.size()):
			var cols := 2
			var cw: float = block_widths[bx] / float(cols)
			var cd: float = block_widths[bz] / float(cols)
			for cx in range(cols):
				for cz in range(cols):
					var x: float = block_starts[bx] + (cx + 0.5) * cw
					var z: float = block_starts[bz] + (cz + 0.5) * cd
					var w := cw * rng.randf_range(0.55, 0.78)
					var d := cd * rng.randf_range(0.55, 0.78)
					if _is_reserved(x, z, maxf(w, d) * 0.55):
						continue
					var north_mult := 1.55 if z < -280.0 else 1.0
					var h := rng.randf_range(22.0, 66.0) * north_mult
					var is_glass := (z < -260.0) or (rng.randf() > 0.52)
					var mat := glass_mat if is_glass else trav_mat
					_add_static_box(Vector3(x, h * 0.5, z), Vector3(w, h, d), mat)
					city_buildings.append({"x": x, "z": z, "w": w, "d": d, "h": h})

					# Glowing Rooftop Neon Trim on Tall Towers!
					if h > 58.0:
						var nbar := MeshInstance3D.new()
						var nbm := BoxMesh.new(); nbm.size = Vector3(w + 1.2, 1.0, d + 1.2)
						nbar.mesh = nbm
						nbar.material_override = PbrMaterials.make_emissive(neon_colors[rng.randi() % neon_colors.size()], 2.2)
						nbar.position = Vector3(x, h + 0.6, z)
						add_child(nbar)

	# Tehran Valiasr Plane Trees (چنار)
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.36, 0.24, 0.16)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.18, 0.48, 0.22)
	leaf_mat.roughness = 0.85
	for z in range(-1200, 1201, 130):
		for rx in [-520.0, 0.0, 520.0]:
			for sx in [-26.0, 26.0]:
				var tx: float = float(rx) + float(sx)
				var tz: float = float(z)
				if _is_reserved(tx, tz, 4.0):
					continue
				var tr := MeshInstance3D.new()
				var tcm := CylinderMesh.new(); tcm.top_radius = 0.45; tcm.bottom_radius = 0.72; tcm.height = 6.0; tcm.radial_segments = 6
				tr.mesh = tcm; tr.material_override = trunk_mat
				tr.position = Vector3(tx, 3.0, tz)
				add_child(tr)
				var cr := MeshInstance3D.new()
				var sm := SphereMesh.new(); sm.radius = 3.8; sm.height = 7.2; sm.radial_segments = 8; sm.rings = 5
				cr.mesh = sm; cr.material_override = leaf_mat
				cr.position = Vector3(tx, 7.8, tz)
				add_child(cr)

func spawn_ramp(pos: Vector3, yaw: float, color := Color(1.0, 0.48, 0.0)) -> StaticBody3D:
	# Smooth angled stunt ramp with real BoxShape3D slope collider!
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.45; mat.metallic = 0.25
	var sb := _add_static_box(pos + Vector3(0, 1.8, 0), Vector3(14.0, 0.7, 22.0), mat, yaw, -0.26)
	var stripe := MeshInstance3D.new()
	var sm := BoxMesh.new(); sm.size = Vector3(4.2, 0.15, 20.5)
	stripe.mesh = sm
	stripe.material_override = PbrMaterials.make_emissive(Color(1.0, 0.90, 0.10), 2.0)
	stripe.position = Vector3(0, 0.42, 0)
	sb.add_child(stripe)
	return sb

func _build_stunt_ramps() -> void:
	var specs := [
		[Vector3(0, 0, 280), 0.0],
		[Vector3(0, 0, -250), PI],
		[Vector3(-520, 0, -440), PI],
		[Vector3(-520, 0, 210), 0.0],
		[Vector3(280, 0, 0), PI * 0.5],
		[Vector3(-290, 0, 0), -PI * 0.5],
		[Vector3(520, 0, -240), PI],
		[Vector3(-780, 0, 520), -PI * 0.5]
	]
	for sp in specs:
		spawn_ramp(sp[0], sp[1])

func spawn_explosive_barrel(pos: Vector3) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.position = pos + Vector3(0, 1.1, 0)
	rb.mass = 25.0
	rb.set_meta("explosive_barrel", true)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.72; cm.bottom_radius = 0.72; cm.height = 2.0; cm.radial_segments = 10
	mi.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.86, 0.12, 0.14)
	bm.metallic = 0.4; bm.roughness = 0.35
	mi.material_override = bm
	rb.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new(); sh.radius = 0.72; sh.height = 2.0
	cs.shape = sh
	rb.add_child(cs)
	add_child(rb)
	barrels.append(rb)
	return rb

func _build_explosive_barrels() -> void:
	var clusters := [
		Vector3(92, 0, 92), Vector3(-92, 0, 92),
		Vector3(-455, 0, -610), Vector3(440, 0, 140)
	]
	for c in clusters:
		spawn_explosive_barrel(c)
		spawn_explosive_barrel(c + Vector3(2.2, 0, 1.2))
		spawn_explosive_barrel(c + Vector3(-1.8, 0, 2.0))

func _build_race_ring() -> void:
	race_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 12.0; tm.outer_radius = 13.8
	race_ring.mesh = tm
	race_ring.material_override = PbrMaterials.make_emissive(Color(1.0, 0.84, 0.08), 3.4)
	race_ring.rotation.x = PI * 0.5
	race_ring.visible = false
	add_child(race_ring)

func animate_world(dt: float, now_s: float) -> void:
	if milad_beacon_light:
		milad_beacon_light.light_energy = 4.0 + 6.0 * absf(sin(now_s * 3.0))
	for r in garage_rings:
		r.rotation.y += dt * 1.6
	if race_ring and race_ring.visible:
		race_ring.rotation.y += dt * 2.2
