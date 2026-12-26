class_name CityBuilder
extends Node3D

## Builds the vibrant coastal 3D open-world city ("Suncoast Streets"):
## - 5x5 city road grid with lane markings & crosswalks
## - Downtown skyscrapers, Central Plaza fountain, Bazaar colorful blocks, Harbor containers
## - Marina Beach boulevard with golden sand, palm trees, pier, lighthouse & animated ocean
## - Stunt jump ramps, street lamps, benches, traffic poles & world boundary walls

var water_mesh: MeshInstance3D
var water_mat: StandardMaterial3D
var lighthouse_beam: MeshInstance3D
var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var _water_time: float = 0.0
var ramp_positions: Array[Vector3] = []

func _ready() -> void:
	_setup_sky_and_lighting()
	_build_ground_and_ocean()
	_build_road_markings()
	_build_city_blocks()
	_build_marina_beach()
	_build_stunt_ramps()
	_build_world_boundaries()
	GameState.quality_changed.connect(_apply_quality)
	_apply_quality(GameState.quality_level)

func _process(delta: float) -> void:
	_water_time += delta
	if water_mat != null:
		water_mat.uv1_offset = Vector3(_water_time * 0.035, _water_time * 0.018, 0.0)
	if water_mesh != null:
		water_mesh.position.y = -0.75 + sin(_water_time * 1.4) * 0.14
	if lighthouse_beam != null:
		lighthouse_beam.rotate_y(delta * 1.1)

func _setup_sky_and_lighting() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.14, 0.48, 0.88)
	sky_mat.sky_horizon_color = Color(0.76, 0.88, 0.98)
	sky_mat.ground_bottom_color = Color(0.28, 0.44, 0.54)
	sky_mat.ground_horizon_color = Color(0.78, 0.86, 0.92)
	sky_mat.sun_angle_max = 28.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.87, 0.96)
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.15

	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(1.0, 0.96, 0.88)
	sun_light.light_energy = 1.35
	sun_light.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun_light.directional_shadow_max_distance = 140.0
	add_child(sun_light)

func _apply_quality(level: int) -> void:
	if sun_light == null or world_env == null:
		return
	match level:
		GameState.Quality.LOW:
			sun_light.shadow_enabled = false
			world_env.environment.fog_density = 0.0038
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		GameState.Quality.MEDIUM:
			sun_light.shadow_enabled = true
			sun_light.directional_shadow_max_distance = 95.0
			world_env.environment.fog_density = 0.0025
			get_viewport().msaa_3d = Viewport.MSAA_2X
		GameState.Quality.HIGH:
			sun_light.shadow_enabled = true
			sun_light.directional_shadow_max_distance = 160.0
			world_env.environment.fog_density = 0.0018
			get_viewport().msaa_3d = Viewport.MSAA_4X

func _add_static_box(parent: Node, pos: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	if not cast_shadow:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body

func _add_visual_box(parent: Node, pos: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	mesh_inst.position = pos
	mesh_inst.rotation_degrees = rot_deg
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_inst)
	return mesh_inst

func _build_ground_and_ocean() -> void:
	# City asphalt base slab (-132..+132 in X, -135..+135 in Z)
	_add_static_box(self, Vector3(0.0, -0.5, 0.0), Vector3(264.0, 1.0, 270.0), CityTextures.get_asphalt_mat(), Vector3.ZERO, false)

	# Coastal green grass verge on West, North, South edges
	var grass_mat := CityTextures.get_solid_mat(Color(0.24, 0.56, 0.28), 0.95)
	_add_static_box(self, Vector3(-156.0, -0.52, 0.0), Vector3(50.0, 1.0, 340.0), grass_mat, Vector3.ZERO, false)
	_add_static_box(self, Vector3(0.0, -0.52, -160.0), Vector3(340.0, 1.0, 50.0), grass_mat, Vector3.ZERO, false)
	_add_static_box(self, Vector3(0.0, -0.52, 160.0), Vector3(340.0, 1.0, 50.0), grass_mat, Vector3.ZERO, false)

	# Marina golden sand beach (X: 131..175)
	_add_static_box(self, Vector3(153.0, -0.60, 0.0), Vector3(44.0, 1.0, 340.0), CityTextures.get_sand_mat(), Vector3.ZERO, false)

	# Gentle beach boardwalk along X = 132
	var board_mat := CityTextures.get_solid_mat(Color(0.68, 0.50, 0.30), 0.88)
	_add_static_box(self, Vector3(132.0, 0.04, 0.0), Vector3(6.5, 0.16, 260.0), board_mat, Vector3.ZERO, false)

	# Ocean water plane (X > 165)
	water_mat = CityTextures.get_water_mat()
	water_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(260.0, 520.0)
	water_mesh.mesh = plane
	water_mesh.material_override = water_mat
	water_mesh.position = Vector3(292.0, -0.75, 0.0)
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_mesh)

func _build_road_markings() -> void:
	var yellow_mat := CityTextures.get_solid_mat(Color(0.96, 0.78, 0.16), 0.75)
	var white_mat := CityTextures.get_solid_mat(Color(0.92, 0.94, 0.96), 0.75)
	var markings := Node3D.new()
	markings.name = "RoadMarkings"
	add_child(markings)

	# Dashed yellow centerlines along X and Z roads
	for r in GameState.ROAD_CENTERS:
		for i in range(-124, 125, 10):
			if abs(i) % 50 < 9:
				continue
			# North-South road centerlines (constant X = r)
			_add_visual_box(markings, Vector3(r, 0.015, float(i)), Vector3(0.28, 0.02, 4.4), yellow_mat)
			# East-West road centerlines (constant Z = r)
			_add_visual_box(markings, Vector3(float(i), 0.015, r), Vector3(4.4, 0.02, 0.28), yellow_mat)

	# Zebra crosswalks at inner intersections
	for rx in GameState.ROAD_CENTERS:
		for rz in GameState.ROAD_CENTERS:
			for s in range(-4, 5, 2):
				_add_visual_box(markings, Vector3(rx + s * 1.1, 0.016, rz + 8.5), Vector3(0.75, 0.02, 2.6), white_mat)
				_add_visual_box(markings, Vector3(rx + s * 1.1, 0.016, rz - 8.5), Vector3(0.75, 0.02, 2.6), white_mat)
				_add_visual_box(markings, Vector3(rx + 8.5, 0.016, rz + s * 1.1), Vector3(2.6, 0.02, 0.75), white_mat)
				_add_visual_box(markings, Vector3(rx - 8.5, 0.016, rz + s * 1.1), Vector3(2.6, 0.02, 0.75), white_mat)

func _build_city_blocks() -> void:
	var blocks_root := Node3D.new()
	blocks_root.name = "CityBlocks"
	add_child(blocks_root)

	var block_centers: Array[float] = [-125.0, -75.0, -25.0, 25.0, 75.0, 125.0]
	var sidewalk_mat := CityTextures.get_sidewalk_mat()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	var bazaar_colors: Array[Color] = [
		Color(0.92, 0.45, 0.30), # Terracotta
		Color(0.95, 0.76, 0.28), # Marigold yellow
		Color(0.18, 0.65, 0.68), # Coastal teal
		Color(0.90, 0.86, 0.78), # Warm cream
		Color(0.84, 0.36, 0.50), # Coral rose
		Color(0.32, 0.54, 0.78), # Azure stucco
	]
	var awning_colors: Array[Color] = [
		Color(0.88, 0.16, 0.28),
		Color(0.96, 0.62, 0.08),
		Color(0.05, 0.58, 0.53),
		Color(0.15, 0.39, 0.92),
	]

	# Build inner 4x4 full blocks at [-75, -25, 25, 75]
	for bx in [-75.0, -25.0, 25.0, 75.0]:
		for bz in [-75.0, -25.0, 25.0, 75.0]:
			var block_node := Node3D.new()
			block_node.position = Vector3(bx, 0.0, bz)
			blocks_root.add_child(block_node)

			# Raised sidewalk slab (36x36m)
			_add_static_box(block_node, Vector3(0.0, 0.08, 0.0), Vector3(36.0, 0.16, 36.0), sidewalk_mat, Vector3.ZERO, false)

			# Corner street lamps & palm trees
			for sx in [-16.2, 16.2]:
				for sz in [-16.2, 16.2]:
					_build_street_lamp(block_node, Vector3(sx, 0.16, sz))

			# Central Landmark Plaza (25, 25) -> grand fountain park right near player spawn!
			if bx == 25.0 and bz == 25.0:
				_build_central_plaza(block_node)
				continue

			# Harbor / Industrial block (-75, -75) -> shipping containers & warehouse
			if bx == -75.0 and bz == -75.0:
				_build_industrial_block(block_node, rng)
				continue

			# Downtown skyscrapers near center (bx in [-25, 25], bz in [-25, 25])
			var is_downtown: bool = (absf(bx) <= 26.0 and absf(bz) <= 26.0)
			if is_downtown:
				_build_downtown_block(block_node, rng)
			else:
				_build_bazaar_block(block_node, rng, bazaar_colors, awning_colors)

	# Add outer rim low buildings & palms along west/north/south edges for skyline depth
	for edge_pos in block_centers:
		if abs(edge_pos) > 100.0:
			continue
		_build_palm_tree(blocks_root, Vector3(edge_pos, 0.0, -118.0), rng.randf_range(6.5, 9.0))
		_build_palm_tree(blocks_root, Vector3(edge_pos, 0.0, 118.0), rng.randf_range(6.5, 9.0))
		_build_palm_tree(blocks_root, Vector3(-118.0, 0.0, edge_pos), rng.randf_range(6.5, 9.0))

func _build_central_plaza(parent: Node3D) -> void:
	var stone_mat := CityTextures.get_solid_mat(Color(0.84, 0.80, 0.72), 0.85)
	var water_ring_mat := CityTextures.get_solid_mat(Color(0.14, 0.72, 0.90), 0.15, 0.1, 0.15)
	var gold_mat := CityTextures.get_solid_mat(Color(0.95, 0.78, 0.24), 0.35, 0.8)
	var grass_mat := CityTextures.get_solid_mat(Color(0.24, 0.62, 0.30), 0.9)

	# Lawn patches
	for sx in [-9.0, 9.0]:
		for sz in [-9.0, 9.0]:
			_add_visual_box(parent, Vector3(sx, 0.19, sz), Vector3(11.0, 0.06, 11.0), grass_mat)
			_build_palm_tree(parent, Vector3(sx, 0.16, sz), 7.8)

	# Center Fountain
	var basin := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 5.4
	cyl.bottom_radius = 5.8
	cyl.height = 0.9
	basin.mesh = cyl
	basin.material_override = stone_mat
	basin.position = Vector3(0.0, 0.61, 0.0)
	parent.add_child(basin)

	var body := StaticBody3D.new()
	body.position = Vector3(0.0, 0.61, 0.0)
	var cshape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 5.6
	cs.height = 0.9
	cshape.shape = cs
	body.add_child(cshape)
	parent.add_child(body)

	var pool := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 4.6
	pcyl.bottom_radius = 4.6
	pcyl.height = 0.15
	pool.mesh = pcyl
	pool.material_override = water_ring_mat
	pool.position = Vector3(0.0, 1.02, 0.0)
	parent.add_child(pool)

	# Golden spire sculpture
	var spire := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.15
	scyl.bottom_radius = 0.9
	scyl.height = 4.5
	spire.mesh = scyl
	spire.material_override = gold_mat
	spire.position = Vector3(0.0, 3.1, 0.0)
	parent.add_child(spire)

func _build_downtown_block(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var glass_palettes := [
		[Color(0.24, 0.34, 0.48), Color(0.45, 0.72, 0.92)],
		[Color(0.18, 0.28, 0.36), Color(0.32, 0.78, 0.80)],
		[Color(0.38, 0.36, 0.42), Color(0.92, 0.78, 0.56)],
		[Color(0.22, 0.26, 0.34), Color(0.60, 0.78, 0.95)],
	]
	var roof_mat := CityTextures.get_solid_mat(Color(0.30, 0.32, 0.36), 0.9)
	var accent_mat := CityTextures.get_solid_mat(Color(0.98, 0.72, 0.22), 0.4, 0.2, 0.6)

	var slots := [Vector2(-7.5, -7.5), Vector2(7.5, -7.5), Vector2(-7.5, 7.5), Vector2(7.5, 7.5)]
	for s in slots:
		var pal: Array = glass_palettes[rng.randi() % glass_palettes.size()]
		var w := rng.randf_range(11.0, 13.5)
		var d := rng.randf_range(11.0, 13.5)
		var h := rng.randf_range(22.0, 48.0)
		var mat := CityTextures.get_facade_mat("glass", pal[0], pal[1])
		_add_static_box(parent, Vector3(s.x, h * 0.5 + 0.16, s.y), Vector3(w, h, d), mat)
		_add_visual_box(parent, Vector3(s.x, h + 0.5, s.y), Vector3(w + 0.6, 0.8, d + 0.6), roof_mat)
		# Spire/neon cap on taller towers
		if h > 34.0:
			_add_visual_box(parent, Vector3(s.x, h + 1.1, s.y), Vector3(w * 0.6, 0.35, d * 0.6), accent_mat)
			_add_visual_box(parent, Vector3(s.x, h + 4.5, s.y), Vector3(0.35, 7.0, 0.35), roof_mat)

func _build_bazaar_block(parent: Node3D, rng: RandomNumberGenerator, colors: Array[Color], awnings: Array[Color]) -> void:
	var slots := [Vector2(-8.0, -8.0), Vector2(8.0, -8.0), Vector2(-8.0, 8.0), Vector2(8.0, 8.0)]
	var trim_mat := CityTextures.get_solid_mat(Color(0.92, 0.90, 0.84), 0.85)

	for s in slots:
		var base_c: Color = colors[rng.randi() % colors.size()]
		var win_c := Color(0.16, 0.24, 0.32)
		var w := rng.randf_range(11.0, 13.2)
		var d := rng.randf_range(11.0, 13.2)
		var h := rng.randf_range(8.5, 19.0)
		var style := "apartment" if h > 11.5 else "shop"
		var mat := CityTextures.get_facade_mat(style, base_c, win_c)
		_add_static_box(parent, Vector3(s.x, h * 0.5 + 0.16, s.y), Vector3(w, h, d), mat)
		_add_visual_box(parent, Vector3(s.x, h + 0.4, s.y), Vector3(w + 0.5, 0.55, d + 0.5), trim_mat)

		# Vibrant shopfront awning facing the closest street
		var awn_mat := CityTextures.get_solid_mat(awnings[rng.randi() % awnings.size()], 0.7)
		var face_z := -d * 0.5 - 0.9 if s.y < 0.0 else d * 0.5 + 0.9
		_add_visual_box(parent, Vector3(s.x, 3.2, s.y + face_z), Vector3(w * 0.82, 0.28, 2.0), awn_mat, Vector3(18.0 if s.y > 0.0 else -18.0, 0.0, 0.0))

func _build_industrial_block(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var wh_mat := CityTextures.get_facade_mat("shop", Color(0.55, 0.58, 0.62), Color(0.22, 0.28, 0.34))
	_add_static_box(parent, Vector3(-6.0, 4.5, -7.0), Vector3(18.0, 9.0, 14.0), wh_mat)

	var cont_colors := [Color(0.82, 0.18, 0.18), Color(0.14, 0.42, 0.78), Color(0.92, 0.52, 0.10), Color(0.12, 0.58, 0.38)]
	for i in 5:
		var cmat := CityTextures.get_solid_mat(cont_colors[i % cont_colors.size()], 0.65, 0.25)
		var pos := Vector3(-10.0 + i * 5.2, 1.6, 8.5 + (1.5 if i % 2 == 0 else -1.5))
		_add_static_box(parent, pos, Vector3(3.2, 3.0, 8.0), cmat)
		if rng.randf() < 0.55:
			var cmat2 := CityTextures.get_solid_mat(cont_colors[(i + 2) % cont_colors.size()], 0.65, 0.25)
			_add_static_box(parent, pos + Vector3(0.0, 3.0, 0.0), Vector3(3.2, 3.0, 8.0), cmat2)

	# Helipad ring on open corner
	var pad_mat := CityTextures.get_solid_mat(Color(0.22, 0.24, 0.27), 0.9)
	var yellow_mat := CityTextures.get_solid_mat(Color(0.98, 0.80, 0.14), 0.7)
	_add_visual_box(parent, Vector3(9.5, 0.20, -7.0), Vector3(11.0, 0.08, 11.0), pad_mat)
	_add_visual_box(parent, Vector3(7.5, 0.25, -7.0), Vector3(0.9, 0.04, 5.2), yellow_mat)
	_add_visual_box(parent, Vector3(11.5, 0.25, -7.0), Vector3(0.9, 0.04, 5.2), yellow_mat)
	_add_visual_box(parent, Vector3(9.5, 0.25, -7.0), Vector3(4.5, 0.04, 0.9), yellow_mat)

func _build_marina_beach() -> void:
	var beach := Node3D.new()
	beach.name = "MarinaBeach"
	add_child(beach)

	# Palm avenue along Marina Beach boardwalk
	for z in range(-110, 115, 22):
		_build_palm_tree(beach, Vector3(135.5, 0.0, float(z)), 8.2 + float(abs(z) % 3) * 0.8)
		_build_street_lamp(beach, Vector3(129.0, 0.1, float(z) + 11.0))

	# Colorful beach umbrellas on the golden sand
	var umb_colors := [Color(0.94, 0.24, 0.30), Color(0.08, 0.72, 0.88), Color(0.98, 0.72, 0.14), Color(0.18, 0.78, 0.48)]
	var pole_mat := CityTextures.get_solid_mat(Color(0.92, 0.92, 0.92), 0.6)
	var idx := 0
	for z in range(-95, 100, 26):
		var ux := 148.0 + float((idx % 2) * 8)
		var pos := Vector3(ux, 0.0, float(z))
		var pole := MeshInstance3D.new()
		var pmesh := CylinderMesh.new()
		pmesh.top_radius = 0.08
		pmesh.bottom_radius = 0.08
		pmesh.height = 3.2
		pole.mesh = pmesh
		pole.material_override = pole_mat
		pole.position = pos + Vector3(0.0, 1.5, 0.0)
		beach.add_child(pole)

		var canopy := MeshInstance3D.new()
		var cmesh := CylinderMesh.new()
		cmesh.top_radius = 0.1
		cmesh.bottom_radius = 2.6
		cmesh.height = 0.95
		canopy.mesh = cmesh
		canopy.material_override = CityTextures.get_solid_mat(umb_colors[idx % umb_colors.size()], 0.85)
		canopy.position = pos + Vector3(0.0, 3.0, 0.0)
		beach.add_child(canopy)
		idx += 1

	# Marina Wooden Pier extending into ocean at Z = 0
	var pier_mat := CityTextures.get_solid_mat(Color(0.56, 0.38, 0.22), 0.9)
	_add_static_box(beach, Vector3(172.0, 0.25, 0.0), Vector3(68.0, 0.45, 10.0), pier_mat)
	# Pier railings / bollards
	for px in range(145, 206, 12):
		_add_static_box(beach, Vector3(float(px), 0.95, 4.7), Vector3(0.45, 1.1, 0.45), pier_mat)
		_add_static_box(beach, Vector3(float(px), 0.95, -4.7), Vector3(0.45, 1.1, 0.45), pier_mat)

	# Iconic Marina Lighthouse at (156, 0, -56)
	var red_mat := CityTextures.get_solid_mat(Color(0.88, 0.18, 0.18), 0.65)
	var white_mat := CityTextures.get_solid_mat(Color(0.95, 0.95, 0.95), 0.65)
	var glow_mat := CityTextures.get_solid_mat(Color(1.0, 0.95, 0.6), 0.2, 0.0, 2.2)
	var lh_pos := Vector3(152.0, 0.0, -56.0)
	for band in 5:
		var seg := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.bottom_radius = 3.2 - band * 0.35
		sm.top_radius = 2.85 - band * 0.35
		sm.height = 4.2
		seg.mesh = sm
		seg.material_override = red_mat if band % 2 == 0 else white_mat
		seg.position = lh_pos + Vector3(0.0, 2.1 + band * 4.2, 0.0)
		beach.add_child(seg)

	var lh_col := StaticBody3D.new()
	lh_col.position = lh_pos + Vector3(0.0, 10.5, 0.0)
	var lcs := CollisionShape3D.new()
	var lsh := CylinderShape3D.new()
	lsh.radius = 2.8
	lsh.height = 21.0
	lcs.shape = lsh
	lh_col.add_child(lcs)
	beach.add_child(lh_col)

	var lantern := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 1.6
	lm.bottom_radius = 1.6
	lm.height = 2.2
	lantern.mesh = lm
	lantern.material_override = glow_mat
	lantern.position = lh_pos + Vector3(0.0, 22.0, 0.0)
	beach.add_child(lantern)

	lighthouse_beam = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(26.0, 0.8, 2.4)
	lighthouse_beam.mesh = bm
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.96, 0.65, 0.28)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.emission_enabled = true
	beam_mat.emission = Color(1.0, 0.95, 0.6)
	beam_mat.emission_energy_multiplier = 1.6
	lighthouse_beam.material_override = beam_mat
	lighthouse_beam.position = lh_pos + Vector3(0.0, 22.0, 0.0)
	beach.add_child(lighthouse_beam)

func _build_palm_tree(parent: Node3D, pos: Vector3, height: float) -> void:
	var trunk_mat := CityTextures.get_solid_mat(Color(0.50, 0.34, 0.20), 0.9)
	var leaf_mat := CityTextures.get_solid_mat(Color(0.14, 0.62, 0.26), 0.8)

	var tree := Node3D.new()
	tree.position = pos
	parent.add_child(tree)

	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.bottom_radius = 0.36
	tm.top_radius = 0.20
	tm.height = height
	trunk.mesh = tm
	trunk.material_override = trunk_mat
	trunk.position = Vector3(0.0, height * 0.5, 0.0)
	trunk.rotation_degrees = Vector3(4.0, 0.0, -3.0)
	tree.add_child(trunk)

	var col := StaticBody3D.new()
	col.position = Vector3(0.0, 2.0, 0.0)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.35
	sh.height = 4.0
	cs.shape = sh
	col.add_child(cs)
	tree.add_child(col)

	var crown_pos := Vector3(0.2, height, 0.2)
	for i in 6:
		var frond := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.85, 0.14, 3.8)
		frond.mesh = fm
		frond.material_override = leaf_mat
		var angle := float(i) * 60.0
		frond.rotation_degrees = Vector3(-22.0, angle, 0.0)
		var rad := deg_to_rad(angle)
		frond.position = crown_pos + Vector3(sin(rad) * 1.5, -0.35, cos(rad) * 1.5)
		frond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tree.add_child(frond)

func _build_street_lamp(parent: Node3D, pos: Vector3) -> void:
	var pole_mat := CityTextures.get_solid_mat(Color(0.22, 0.26, 0.30), 0.55, 0.5)
	var bulb_mat := CityTextures.get_solid_mat(Color(1.0, 0.92, 0.65), 0.2, 0.0, 1.4)

	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.09
	pm.bottom_radius = 0.13
	pm.height = 6.2
	pole.mesh = pm
	pole.material_override = pole_mat
	pole.position = pos + Vector3(0.0, 3.1, 0.0)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pole)

	var arm := _add_visual_box(parent, pos + Vector3(0.0, 6.2, 0.55), Vector3(0.14, 0.14, 1.3), pole_mat)
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_visual_box(parent, pos + Vector3(0.0, 6.08, 1.05), Vector3(0.35, 0.18, 0.45), bulb_mat)

func _build_stunt_ramps() -> void:
	var ramps := Node3D.new()
	ramps.name = "StuntRamps"
	add_child(ramps)

	var ramp_mat := CityTextures.get_solid_mat(Color(0.98, 0.68, 0.10), 0.6, 0.2)
	var stripe_mat := CityTextures.get_solid_mat(Color(0.12, 0.14, 0.18), 0.8)

	var configs := [
		[Vector3(100.0, 0.0, 42.0), Vector3(-16.0, 0.0, 0.0)],   # Marina straightaway north
		[Vector3(-50.0, 0.0, -35.0), Vector3(-16.0, 0.0, 0.0)], # Harbor avenue
		[Vector3(35.0, 0.0, -100.0), Vector3(-16.0, 90.0, 0.0)],# North highway eastbound
		[Vector3(145.0, 0.0, 26.0), Vector3(-18.0, 0.0, 0.0)],  # Beach sand jump!
	]
	for cfg in configs:
		var pos: Vector3 = cfg[0]
		var rot: Vector3 = cfg[1]
		ramp_positions.append(pos)
		_add_static_box(ramps, pos + Vector3(0.0, 0.85, 0.0), Vector3(5.6, 0.4, 9.5), ramp_mat, rot)
		_add_visual_box(ramps, pos + Vector3(0.0, 1.08, 0.0), Vector3(1.2, 0.12, 9.4), stripe_mat, rot)

func _build_world_boundaries() -> void:
	# Invisible soft boundary barriers at edges so cars/player never leave the map
	var wall_data := [
		[Vector3(-135.0, 5.0, 0.0), Vector3(2.0, 12.0, 290.0)],
		[Vector3(204.0, 5.0, 0.0), Vector3(2.0, 12.0, 290.0)],
		[Vector3(30.0, 5.0, -135.0), Vector3(340.0, 12.0, 2.0)],
		[Vector3(30.0, 5.0, 135.0), Vector3(340.0, 12.0, 2.0)],
	]
	for wd in wall_data:
		var body := StaticBody3D.new()
		body.position = wd[0]
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = wd[1]
		cs.shape = sh
		body.add_child(cs)
		add_child(body)
