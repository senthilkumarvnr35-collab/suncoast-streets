class_name VehicleController
extends CharacterBody3D

## Arcade GTA-style 3D vehicle controller supporting 3 modes:
## - Parked (wait for player)
## - Player-driven (gas/brake/steer/nitro/horn/stunt air-time!)
## - AI Traffic (smooth road-grid cruising) OR AI Police (siren chase!)

@export var display_name: String = "SPORTS GT"
@export var body_color: Color = Color(0.92, 0.18, 0.22)
@export var is_police: bool = false
@export var is_suv: bool = false
@export var ai_mode: String = "parked" # "parked", "traffic", "police"
@export var max_speed: float = 34.0
@export var accel_rate: float = 24.0
@export var steer_rate: float = 2.2

var fx_pool: FxPool
var player_driven: bool = false
var was_traffic: bool = false
var hp: float = 100.0
var max_hp: float = 100.0

var _speed: float = 0.0
var _gravity: float = 21.0
var _air_time: float = 0.0
var _crash_cooldown: float = 0.0
var _siren_timer: float = 0.0

# AI traffic state
var _traffic_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _turn_cooldown: float = 0.0
var _police_ram_cooldown: float = 0.0

# Visual nodes
var chassis: Node3D
var wheels: Array[Node3D] = []
var front_wheel_pivots: Array[Node3D] = []
var brake_light_mat: StandardMaterial3D
var siren_red_mat: StandardMaterial3D
var siren_blue_mat: StandardMaterial3D
var nitro_flame: MeshInstance3D

func _ready() -> void:
	floor_max_angle = deg_to_rad(46.0)
	was_traffic = (ai_mode == "traffic")
	if is_police:
		display_name = "POLICE CRUISER"
		body_color = Color(0.12, 0.16, 0.24)
		max_speed = 32.0
		max_hp = 130.0
		hp = 130.0
		GameState.police_cars.append(self)
	elif is_suv:
		max_speed = 26.0
		max_hp = 140.0
		hp = 140.0
	GameState.vehicles.append(self)
	_build_collision()
	_build_car_mesh()

	# Align facing to initial traffic direction
	if ai_mode == "traffic":
		rotation.y = atan2(-_traffic_dir.x, -_traffic_dir.z)

func _exit_tree() -> void:
	GameState.vehicles.erase(self)
	GameState.police_cars.erase(self)

func set_traffic_direction(dir: Vector3) -> void:
	_traffic_dir = dir.normalized()
	if is_inside_tree():
		rotation.y = atan2(-_traffic_dir.x, -_traffic_dir.z)

func set_player_driven(active: bool) -> void:
	player_driven = active
	if active:
		ai_mode = "player"
		GameState.vehicle_hp = hp
		GameState.vehicle_max_hp = max_hp
	else:
		ai_mode = "parked"
		_speed *= 0.35

func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 1.5, 4.4) if not is_suv else Vector3(2.35, 1.9, 4.7)
	col.shape = box
	col.position = Vector3(0.0, 0.95, 0.0)
	add_child(col)

func _build_car_mesh() -> void:
	chassis = Node3D.new()
	add_child(chassis)

	var paint_mat := CityTextures.get_solid_mat(body_color, 0.28, 0.55)
	var trim_mat := CityTextures.get_solid_mat(Color(0.10, 0.12, 0.15), 0.7)
	var glass_mat := CityTextures.get_solid_mat(Color(0.12, 0.22, 0.32), 0.12, 0.65)
	var head_mat := CityTextures.get_solid_mat(Color(1.0, 0.97, 0.80), 0.2, 0.0, 1.8)
	var tire_mat := CityTextures.get_solid_mat(Color(0.08, 0.08, 0.09), 0.92)
	var rim_mat := CityTextures.get_solid_mat(Color(0.82, 0.84, 0.88), 0.28, 0.85)
	brake_light_mat = StandardMaterial3D.new()
	brake_light_mat.albedo_color = Color(0.9, 0.12, 0.12)
	brake_light_mat.emission_enabled = true
	brake_light_mat.emission = Color(1.0, 0.12, 0.12)
	brake_light_mat.emission_energy_multiplier = 0.5

	var body_h := 0.72 if not is_suv else 0.92
	var body_len := 4.4 if not is_suv else 4.7
	var cabin_len := 2.0 if not is_suv else 2.85
	var cabin_h := 0.58 if not is_suv else 0.78

	# Lower body
	chassis.add_child(_mk_box(Vector3(2.15, body_h, body_len), paint_mat, Vector3(0.0, 0.72, 0.0)))
	# Cabin (white doors on police!)
	var roof_mat := CityTextures.get_solid_mat(Color(0.95, 0.96, 0.98), 0.32, 0.4) if is_police else paint_mat
	chassis.add_child(_mk_box(Vector3(1.88, cabin_h, cabin_len), roof_mat, Vector3(0.0, 0.72 + body_h * 0.5 + cabin_h * 0.5 - 0.06, 0.15)))
	# Windshield & rear glass
	chassis.add_child(_mk_box(Vector3(1.76, cabin_h * 0.78, cabin_len + 0.06), glass_mat, Vector3(0.0, 0.72 + body_h * 0.5 + cabin_h * 0.46 - 0.06, 0.15)))
	# Bumpers
	chassis.add_child(_mk_box(Vector3(2.22, 0.24, 0.26), trim_mat, Vector3(0.0, 0.45, -body_len * 0.5 - 0.02)))
	chassis.add_child(_mk_box(Vector3(2.22, 0.24, 0.26), trim_mat, Vector3(0.0, 0.45, body_len * 0.5 + 0.02)))

	# Headlights (front = -Z)
	for sx in [-0.74, 0.74]:
		chassis.add_child(_mk_box(Vector3(0.42, 0.18, 0.10), head_mat, Vector3(sx, 0.78, -body_len * 0.5 - 0.02)))
		chassis.add_child(_mk_box(Vector3(0.46, 0.18, 0.10), brake_light_mat, Vector3(sx, 0.78, body_len * 0.5 + 0.02)))

	# Police white doors stripe & flashing roof lightbar
	if is_police:
		chassis.add_child(_mk_box(Vector3(2.19, 0.46, 1.85), CityTextures.get_solid_mat(Color(0.95, 0.96, 0.98), 0.35), Vector3(0.0, 0.74, 0.05)))
		siren_red_mat = StandardMaterial3D.new()
		siren_red_mat.albedo_color = Color(1.0, 0.12, 0.12)
		siren_red_mat.emission_enabled = true
		siren_red_mat.emission = Color(1.0, 0.12, 0.12)
		siren_red_mat.emission_energy_multiplier = 2.6
		siren_blue_mat = StandardMaterial3D.new()
		siren_blue_mat.albedo_color = Color(0.12, 0.48, 1.0)
		siren_blue_mat.emission_enabled = true
		siren_blue_mat.emission = Color(0.12, 0.48, 1.0)
		siren_blue_mat.emission_energy_multiplier = 0.4
		var bar_y := 0.72 + body_h * 0.5 + cabin_h + 0.06
		chassis.add_child(_mk_box(Vector3(0.55, 0.22, 0.28), siren_red_mat, Vector3(-0.34, bar_y, 0.05)))
		chassis.add_child(_mk_box(Vector3(0.55, 0.22, 0.28), siren_blue_mat, Vector3(0.34, bar_y, 0.05)))
	elif not is_suv:
		# Sporty rear spoiler
		chassis.add_child(_mk_box(Vector3(1.92, 0.10, 0.38), trim_mat, Vector3(0.0, 1.24, body_len * 0.5 - 0.32)))

	# Nitro exhaust flame
	var flame_mat := CityTextures.get_solid_mat(Color(0.22, 0.85, 1.0), 0.1, 0.0, 3.0)
	nitro_flame = _mk_box(Vector3(0.65, 0.28, 1.35), flame_mat, Vector3(0.0, 0.48, body_len * 0.5 + 0.72))
	nitro_flame.visible = false
	chassis.add_child(nitro_flame)

	# 4 rotating wheels
	var wheel_coords := [
		[Vector3(-1.05, 0.38, -1.35), true],
		[Vector3(1.05, 0.38, -1.35), true],
		[Vector3(-1.05, 0.38, 1.35), false],
		[Vector3(1.05, 0.38, 1.35), false],
	]
	for wc in wheel_coords:
		var pivot := Node3D.new()
		pivot.position = wc[0]
		add_child(pivot)
		var wheel := Node3D.new()
		pivot.add_child(wheel)
		var tire := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.38
		cm.bottom_radius = 0.38
		cm.height = 0.32
		tire.mesh = cm
		tire.material_override = tire_mat
		tire.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		wheel.add_child(tire)
		var hub := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.21
		hm.bottom_radius = 0.21
		hm.height = 0.34
		hub.mesh = hm
		hub.material_override = rim_mat
		hub.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		wheel.add_child(hub)
		wheels.append(wheel)
		if bool(wc[1]):
			front_wheel_pivots.append(pivot)

func _mk_box(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.material_override = mat
	m.position = pos
	return m

func _physics_process(delta: float) -> void:
	if GameState.game_mode != "playing" and GameState.game_mode != "title":
		return

	_crash_cooldown = max(0.0, _crash_cooldown - delta)
	_police_ram_cooldown = max(0.0, _police_ram_cooldown - delta)
	_update_police_siren(delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta
		_air_time += delta
	else:
		# Award thrilling stunt air-time bonus!
		if player_driven and _air_time > 0.85:
			var bonus: int = int(_air_time * 320.0)
			GameState.stunts_landed += 1
			GameState.add_cash(bonus, "STUNT JUMP %.1fs!" % _air_time)
			AudioManager.play_sfx("stunt", -1.0)
		_air_time = 0.0

	var throttle := 0.0
	var steer := 0.0
	var nitro := false
	var braking := false

	if player_driven and GameState.game_mode == "playing":
		var kb_t := Input.get_action_strength("move_forward") - Input.get_action_strength("move_backward")
		var kb_s := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
		if abs(kb_t) > 0.05:
			throttle = kb_t
		else:
			if GameState.touch_gas_held:
				throttle += 1.0
			if GameState.touch_brake_held:
				throttle -= 1.0
		steer = kb_s if abs(kb_s) > 0.05 else GameState.touch_steer_axis
		nitro = (Input.is_action_pressed("sprint") or GameState.touch_nitro_held) and GameState.nitro_level > 2.0 and throttle > 0.0
		braking = (throttle < 0.0 and _speed > 1.0) or Input.is_action_pressed("jump")

		if Input.is_action_just_pressed("horn") or GameState.touch_horn_pressed:
			AudioManager.play_sfx("horn", -2.0)

		if nitro:
			GameState.nitro_level = max(0.0, GameState.nitro_level - delta * 26.0)
		else:
			GameState.nitro_level = min(100.0, GameState.nitro_level + delta * 11.0)
	elif ai_mode == "traffic":
		var res := _compute_traffic_ai(delta)
		throttle = res.x
		steer = res.y
	elif ai_mode == "police" and GameState.game_mode == "playing":
		var res := _compute_police_ai(delta)
		throttle = res.x
		steer = res.y
	else:
		throttle = 0.0
		steer = 0.0
		_speed = lerp(_speed, 0.0, min(1.0, 5.0 * delta))

	# Speed integration
	var eff_max := max_speed * (1.42 if nitro else 1.0)
	if throttle > 0.0:
		_speed = move_toward(_speed, eff_max * throttle, accel_rate * (1.5 if nitro else 1.0) * delta)
	elif throttle < 0.0:
		if _speed > 1.5:
			_speed = move_toward(_speed, 0.0, accel_rate * 2.1 * delta)
		else:
			_speed = move_toward(_speed, -max_speed * 0.36, accel_rate * 0.85 * delta)
	else:
		_speed = move_toward(_speed, 0.0, 9.5 * delta)

	if braking and player_driven:
		_speed = move_toward(_speed, 0.0, 28.0 * delta)

	# Steering (scales smoothly with speed)
	var speed_factor: float = clampf(absf(_speed) / 8.0, 0.0, 1.0)
	var rev_sign: float = 1.0 if _speed >= -0.1 else -1.0
	rotation.y -= steer * steer_rate * speed_factor * rev_sign * delta

	var forward := -global_transform.basis.z
	velocity.x = forward.x * _speed
	velocity.z = forward.z * _speed

	var prev_speed: float = absf(_speed)
	move_and_slide()

	# Check collisions for crash sparks/damage/police ramming
	if get_slide_collision_count() > 0:
		for i in get_slide_collision_count():
			var col := get_slide_collision(i)
			var normal := col.get_normal()
			# Ramp launch detection (upward-sloped floor normal!)
			if normal.y > 0.55 and normal.y < 0.96 and _speed > 14.0 and is_on_floor():
				velocity.y = max(velocity.y, clampf(_speed * 0.34, 6.0, 13.5))
			elif abs(normal.y) < 0.45 and prev_speed > 9.0 and _crash_cooldown <= 0.0:
				_handle_wall_or_entity_hit(col, prev_speed)

	# Visual wheels, brake lights, nitro flame
	for p in front_wheel_pivots:
		p.rotation.y = lerp(p.rotation.y, -steer * 0.42, 10.0 * delta)
	for w in wheels:
		w.rotation.x -= (_speed / 0.38) * delta
	if brake_light_mat != null:
		brake_light_mat.emission_energy_multiplier = 2.6 if (braking or throttle < 0.0) else 0.45
	if nitro_flame != null:
		nitro_flame.visible = nitro
		if nitro:
			nitro_flame.scale = Vector3(1.0, 1.0, randf_range(0.85, 1.35))

	# Update HUD & Audio for player car
	if player_driven:
		GameState.current_speed_kmh = abs(_speed) * 3.6
		GameState.vehicle_hp = hp
		AudioManager.update_engine(true, abs(_speed) / (max_speed * 1.35), nitro)

func _handle_wall_or_entity_hit(col: KinematicCollision3D, impact_speed: float) -> void:
	_crash_cooldown = 0.45
	var collider: Object = col.get_collider()
	if collider != null and collider.has_method("take_hit"):
		collider.take_hit(85.0, -global_transform.basis.z * 14.0)
		if player_driven:
			GameState.add_heat(14.0)
	if is_police and ai_mode == "police" and GameState.player != null and collider == GameState.player:
		if _police_ram_cooldown <= 0.0:
			_police_ram_cooldown = 1.2
			GameState.apply_damage(12.0, "police")
	if player_driven and impact_speed > 13.0:
		AudioManager.play_sfx("crash", -5.0, randf_range(0.85, 1.15))
		GameState.camera_shake_requested.emit(clampf(impact_speed * 0.012, 0.08, 0.38))
		hp = max(10.0, hp - impact_speed * 0.25)
		if fx_pool != null:
			fx_pool.spawn_burst(col.get_position(), Color(1.0, 0.78, 0.25), 5, 5.0, 0.28)
		_speed *= 0.45
	elif not player_driven:
		_speed *= 0.35

func _compute_traffic_ai(delta: float) -> Vector2:
	_turn_cooldown = max(0.0, _turn_cooldown - delta)
	# Keep traffic inside city road grid
	if abs(global_position.x) > 118.0 or abs(global_position.z) > 118.0:
		var to_center := (Vector3.ZERO - global_position)
		to_center.y = 0.0
		_traffic_dir = to_center.normalized()
	elif _turn_cooldown <= 0.0:
		# Snap turns at intersections
		for rx in GameState.ROAD_CENTERS:
			for rz in GameState.ROAD_CENTERS:
				if abs(global_position.x - rx) < 2.5 and abs(global_position.z - rz) < 2.5:
					if randf() < 0.38:
						var rot_angle := PI * 0.5 if randf() < 0.5 else -PI * 0.5
						_traffic_dir = _traffic_dir.rotated(Vector3.UP, rot_angle).normalized()
						_turn_cooldown = 3.2
					else:
						_turn_cooldown = 1.8
					break

	# Brake softly if player or another car is directly ahead
	var fwd := -global_transform.basis.z
	if GameState.player != null and GameState.player.global_position.distance_to(global_position) < 9.0:
		var to_p := (GameState.player.global_position - global_position).normalized()
		if fwd.dot(to_p) > 0.75:
			return Vector2(-0.4, 0.0)

	var desired_yaw := atan2(-_traffic_dir.x, -_traffic_dir.z)
	var angle_diff := wrapf(desired_yaw - rotation.y, -PI, PI)
	return Vector2(0.45, clampf(-angle_diff * 1.8, -1.0, 1.0))

func _compute_police_ai(_delta: float) -> Vector2:
	if GameState.wanted_stars <= 0 or GameState.player == null:
		return _compute_traffic_ai(_delta)
	var target_pos := GameState.player.global_position
	var to_target := target_pos - global_position
	to_target.y = 0.0
	var dist := to_target.length()
	if dist < 48.0:
		GameState.police_saw_player_timer = 14.0
	if dist < 4.5 and not GameState.in_vehicle and _police_ram_cooldown <= 0.0:
		_police_ram_cooldown = 1.35
		GameState.apply_damage(10.0, "police")
	var desired_yaw := atan2(-to_target.x, -to_target.z)
	var angle_diff := wrapf(desired_yaw - rotation.y, -PI, PI)
	return Vector2(0.86 if dist > 7.0 else 0.45, clampf(-angle_diff * 2.2, -1.0, 1.0))

func _update_police_siren(delta: float) -> void:
	if not is_police or siren_red_mat == null or siren_blue_mat == null:
		return
	var chasing := (GameState.wanted_stars > 0 and ai_mode == "police")
	if chasing:
		_siren_timer += delta * 8.0
		var flip := sin(_siren_timer) > 0.0
		siren_red_mat.emission_energy_multiplier = 3.2 if flip else 0.25
		siren_blue_mat.emission_energy_multiplier = 0.25 if flip else 3.2
	else:
		siren_red_mat.emission_energy_multiplier = 0.4
		siren_blue_mat.emission_energy_multiplier = 0.4

func take_hit(damage: float, _impulse: Vector3) -> void:
	if player_driven:
		return
	hp = max(0.0, hp - damage * 0.22)
	if fx_pool != null:
		fx_pool.spawn_burst(global_position + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.65, 0.15), 5, 4.5, 0.3)
	if is_police:
		GameState.add_heat(10.0)
