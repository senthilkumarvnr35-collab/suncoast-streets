class_name PlayerController
extends CharacterBody3D

## Articulated 3D Third-Person GTA-style Player Controller.
## Supports both Mobile Multi-Touch (via GameState bus) and PC Keyboard/Mouse.

const WALK_SPEED: float = 7.2
const SPRINT_SPEED: float = 12.2
const JUMP_VELOCITY: float = 7.8
const GRAVITY: float = 21.0

var fx_pool: FxPool
var spawn_pos: Vector3 = Vector3(48.0, 1.0, 26.0)

# Visual articulated character parts
var visual_root: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_arm: Node3D
var right_arm: Node3D
var gun_mesh: MeshInstance3D
var _anim_phase: float = 0.0
var _step_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _attack_anim: float = 0.0

# Camera rig
var cam_yaw: float = -1.57
var cam_pitch: float = -0.24
var cam_pivot: Node3D
var camera: Camera3D
var _shake_amount: float = 0.0

# Vehicle interaction
var nearest_vehicle: Node3D = null
var _last_prompt_vis: bool = false
var _last_prompt_label: String = ""

func _ready() -> void:
	GameState.player = self
	floor_max_angle = deg_to_rad(46.0)
	_build_collision()
	_build_character_mesh()
	_build_camera_rig()
	global_position = spawn_pos
	GameState.camera_shake_requested.connect(_on_shake)
	GameState.player_respawn_requested.connect(_on_respawn)

func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.85
	col.shape = cap
	col.position = Vector3(0.0, 0.92, 0.0)
	add_child(col)

func _build_character_mesh() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)

	var skin_mat := CityTextures.get_solid_mat(Color(0.84, 0.62, 0.45), 0.72)
	var hair_mat := CityTextures.get_solid_mat(Color(0.10, 0.09, 0.10), 0.8)
	var shades_mat := CityTextures.get_solid_mat(Color(0.05, 0.05, 0.07), 0.2, 0.6)
	var jacket_mat := CityTextures.get_solid_mat(Color(0.95, 0.34, 0.18), 0.65) # Bold sunset orange jacket
	var shirt_mat := CityTextures.get_solid_mat(Color(0.96, 0.96, 0.98), 0.8)
	var pants_mat := CityTextures.get_solid_mat(Color(0.16, 0.26, 0.44), 0.85)
	var shoe_mat := CityTextures.get_solid_mat(Color(0.92, 0.92, 0.92), 0.7)
	var gun_mat := CityTextures.get_solid_mat(Color(0.15, 0.17, 0.20), 0.35, 0.8)

	# Torso
	var torso := _make_box(Vector3(0.56, 0.66, 0.32), jacket_mat, Vector3(0.0, 1.18, 0.0))
	visual_root.add_child(torso)
	var tee := _make_box(Vector3(0.24, 0.62, 0.34), shirt_mat, Vector3(0.0, 1.18, -0.01))
	visual_root.add_child(tee)

	# Head + hair + sunglasses
	var head := _make_box(Vector3(0.38, 0.38, 0.38), skin_mat, Vector3(0.0, 1.72, 0.0))
	visual_root.add_child(head)
	var hair := _make_box(Vector3(0.41, 0.15, 0.41), hair_mat, Vector3(0.0, 1.88, 0.01))
	visual_root.add_child(hair)
	var shades := _make_box(Vector3(0.36, 0.10, 0.10), shades_mat, Vector3(0.0, 1.73, -0.18))
	visual_root.add_child(shades)

	# Arms
	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.37, 1.44, 0.0)
	left_arm.add_child(_make_box(Vector3(0.18, 0.56, 0.18), jacket_mat, Vector3(0.0, -0.24, 0.0)))
	left_arm.add_child(_make_box(Vector3(0.15, 0.15, 0.15), skin_mat, Vector3(0.0, -0.56, 0.0)))
	visual_root.add_child(left_arm)

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.37, 1.44, 0.0)
	right_arm.add_child(_make_box(Vector3(0.18, 0.56, 0.18), jacket_mat, Vector3(0.0, -0.24, 0.0)))
	right_arm.add_child(_make_box(Vector3(0.15, 0.15, 0.15), skin_mat, Vector3(0.0, -0.56, 0.0)))
	gun_mesh = _make_box(Vector3(0.08, 0.14, 0.34), gun_mat, Vector3(0.0, -0.56, -0.20))
	right_arm.add_child(gun_mesh)
	visual_root.add_child(right_arm)

	# Legs
	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.15, 0.85, 0.0)
	left_leg.add_child(_make_box(Vector3(0.22, 0.68, 0.24), pants_mat, Vector3(0.0, -0.34, 0.0)))
	left_leg.add_child(_make_box(Vector3(0.23, 0.15, 0.34), shoe_mat, Vector3(0.0, -0.75, -0.05)))
	visual_root.add_child(left_leg)

	right_leg = Node3D.new()
	right_leg.position = Vector3(0.15, 0.85, 0.0)
	right_leg.add_child(_make_box(Vector3(0.22, 0.68, 0.24), pants_mat, Vector3(0.0, -0.34, 0.0)))
	right_leg.add_child(_make_box(Vector3(0.23, 0.15, 0.34), shoe_mat, Vector3(0.0, -0.75, -0.05)))
	visual_root.add_child(right_leg)

func _build_camera_rig() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.top_level = true
	add_child(cam_pivot)

	camera = Camera3D.new()
	camera.fov = 66.0
	camera.far = 420.0
	camera.near = 0.25
	cam_pivot.add_child(camera)

func _make_box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = pos
	return m

func _input(event: InputEvent) -> void:
	if GameState.game_mode != "playing":
		return
	if event is InputEventMouseMotion and not GameState.show_touch_controls:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			cam_yaw -= event.relative.x * GameState.camera_sensitivity
			cam_pitch = clamp(cam_pitch - event.relative.y * GameState.camera_sensitivity, -0.82, 0.35)
	if event.is_action_pressed("weapon_swap"):
		_swap_weapon()

func _physics_process(delta: float) -> void:
	# Apply mobile touch look delta
	if GameState.touch_look_delta.length_squared() > 0.0001:
		cam_yaw -= GameState.touch_look_delta.x * GameState.camera_sensitivity * 1.15
		cam_pitch = clamp(cam_pitch - GameState.touch_look_delta.y * GameState.camera_sensitivity * 1.0, -0.82, 0.35)
		GameState.touch_look_delta = Vector2.ZERO

	if GameState.game_mode == "title":
		_update_title_camera(delta)
		return

	if GameState.game_mode != "playing":
		AudioManager.update_engine(false, 0.0, false)
		return

	if GameState.touch_weapon_swap_pressed:
		_swap_weapon()

	if GameState.in_vehicle and is_instance_valid(GameState.current_vehicle):
		visible = false
		global_position = GameState.current_vehicle.global_position
		_update_vehicle_camera(delta, GameState.current_vehicle)
		_set_vehicle_prompt(true, "EXIT CAR")
		if Input.is_action_just_pressed("interact") or GameState.touch_interact_pressed:
			_exit_vehicle()
		GameState.clear_one_shot_touch_flags()
		return

	visible = true
	AudioManager.update_engine(false, 0.0, false)
	_process_on_foot(delta)
	_update_foot_camera(delta)
	_update_nearest_vehicle()
	GameState.clear_one_shot_touch_flags()

func _process_on_foot(delta: float) -> void:
	# Gravity
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	# Jump
	if (Input.is_action_just_pressed("jump") or GameState.touch_jump_pressed) and is_on_floor():
		velocity.y = JUMP_VELOCITY
		AudioManager.play_sfx("jump", -4.0, randf_range(0.95, 1.08))

	# Movement input (Keyboard + Touch Joystick)
	var kb_dir := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_backward") - Input.get_action_strength("move_forward")
	)
	var move_input := kb_dir if kb_dir.length_squared() > 0.01 else GameState.touch_move
	if move_input.length() > 1.0:
		move_input = move_input.normalized()

	var is_sprinting := Input.is_action_pressed("sprint") or GameState.touch_sprint
	var target_speed := SPRINT_SPEED if is_sprinting else WALK_SPEED

	var cam_basis := Basis(Vector3.UP, cam_yaw)
	var forward := -cam_basis.z
	var right := cam_basis.x
	var move_dir := (right * move_input.x - forward * move_input.y)
	move_dir.y = 0.0
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()

	var target_vx := move_dir.x * target_speed * move_input.length()
	var target_vz := move_dir.z * target_speed * move_input.length()
	var accel := 14.0 if is_on_floor() else 4.5
	velocity.x = lerp(velocity.x, target_vx, min(1.0, accel * delta))
	velocity.z = lerp(velocity.z, target_vz, min(1.0, accel * delta))

	move_and_slide()

	# Character rotation
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.4:
		var target_yaw := atan2(-velocity.x, -velocity.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, min(1.0, 12.0 * delta))

	# Combat / Primary Action
	_attack_cooldown = max(0.0, _attack_cooldown - delta)
	_attack_anim = max(0.0, _attack_anim - delta * 5.0)
	gun_mesh.visible = (GameState.weapon_index == 1)

	var wants_action := Input.is_action_pressed("action_primary") or GameState.touch_action_held
	if wants_action and _attack_cooldown <= 0.0:
		_perform_attack()

	# Limb animations
	if horiz_speed > 0.35 and is_on_floor():
		_anim_phase += delta * horiz_speed * 1.45
		var swing: float = sin(_anim_phase) * clampf(horiz_speed / SPRINT_SPEED, 0.25, 1.0) * 0.72
		left_leg.rotation.x = swing
		right_leg.rotation.x = -swing
		left_arm.rotation.x = -swing * 0.8
		right_arm.rotation.x = swing * 0.8 if _attack_anim <= 0.01 else -1.35
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.28 if is_sprinting else 0.42
			AudioManager.play_sfx("step", -14.0, randf_range(0.85, 1.15))
	else:
		left_leg.rotation.x = lerp(left_leg.rotation.x, 0.0, 10.0 * delta)
		right_leg.rotation.x = lerp(right_leg.rotation.x, 0.0, 10.0 * delta)
		left_arm.rotation.x = lerp(left_arm.rotation.x, 0.0, 10.0 * delta)
		if _attack_anim > 0.01:
			right_arm.rotation.x = -1.45
		elif GameState.weapon_index == 1:
			right_arm.rotation.x = lerp(right_arm.rotation.x, -0.55, 8.0 * delta)
		else:
			right_arm.rotation.x = lerp(right_arm.rotation.x, 0.0, 10.0 * delta)

	# Keep above beach ocean floor
	if global_position.y < -5.0:
		global_position = spawn_pos
		velocity = Vector3.ZERO

	# Enter vehicle check
	if nearest_vehicle != null and (Input.is_action_just_pressed("interact") or GameState.touch_interact_pressed):
		_enter_vehicle(nearest_vehicle)

func _swap_weapon() -> void:
	GameState.weapon_index = (GameState.weapon_index + 1) % 2
	var label := "FIST" if GameState.weapon_index == 0 else "BLASTER (%d)" % GameState.ammo
	GameState.toast_message.emit(label, Color(0.95, 0.85, 0.35))
	AudioManager.play_sfx("click", -4.0)

func _perform_attack() -> void:
	_attack_anim = 1.0
	if GameState.weapon_index == 0:
		# Melee punch
		_attack_cooldown = 0.34
		AudioManager.play_sfx("punch", -2.0, randf_range(0.9, 1.1))
		var fwd := -visual_root.global_transform.basis.z
		var hit_pos := global_position + Vector3(0.0, 1.1, 0.0) + fwd * 1.4
		for npc in GameState.npcs:
			if is_instance_valid(npc) and npc.global_position.distance_to(hit_pos) < 2.2:
				if npc.has_method("take_hit"):
					npc.take_hit(45.0, fwd * 8.0)
				if fx_pool != null:
					fx_pool.spawn_burst(npc.global_position + Vector3(0.0, 1.1, 0.0), Color(1.0, 0.82, 0.25), 6, 4.0, 0.3)
				GameState.add_heat(8.0)
				GameState.add_cash(20, "KO!")
				return
		if fx_pool != null:
			fx_pool.spawn_burst(hit_pos, Color(0.95, 0.95, 0.95), 4, 2.5, 0.2)
	else:
		# Blaster / Pistol shot
		if GameState.ammo <= 0:
			_swap_weapon()
			return
		GameState.ammo -= 1
		_attack_cooldown = 0.22
		AudioManager.play_sfx("shot", -3.0, randf_range(0.92, 1.08))
		_on_shake(0.07)

		var from_pos := gun_mesh.global_position
		var cam_fwd := -camera.global_transform.basis.z
		var aim_origin := camera.global_position
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(aim_origin, aim_origin + cam_fwd * 85.0)
		query.exclude = [get_rid()]
		var result := space.intersect_ray(query)
		var to_pos := aim_origin + cam_fwd * 70.0
		if result.size() > 0:
			to_pos = result["position"]
			var collider: Object = result["collider"]
			if collider != null and collider.has_method("take_hit"):
				collider.take_hit(55.0, cam_fwd * 10.0)
				GameState.add_heat(11.0)
			if fx_pool != null:
				fx_pool.spawn_burst(to_pos, Color(1.0, 0.8, 0.2), 7, 5.0, 0.28)
		else:
			GameState.add_heat(2.5)
		if fx_pool != null:
			fx_pool.spawn_tracer(from_pos, to_pos)
		GameState.stats_changed.emit()

func _update_nearest_vehicle() -> void:
	nearest_vehicle = null
	var best_dist := 4.4
	for v in GameState.vehicles:
		if not is_instance_valid(v):
			continue
		var d := global_position.distance_to(v.global_position)
		if d < best_dist:
			best_dist = d
			nearest_vehicle = v
	if nearest_vehicle != null:
		var vname: String = nearest_vehicle.get("display_name") if nearest_vehicle.get("display_name") != null else "CAR"
		_set_vehicle_prompt(true, "DRIVE %s" % vname)
	else:
		_set_vehicle_prompt(false, "")

func _set_vehicle_prompt(vis: bool, label: String) -> void:
	if vis != _last_prompt_vis or label != _last_prompt_label:
		_last_prompt_vis = vis
		_last_prompt_label = label
		GameState.vehicle_prompt_changed.emit(vis, label)

func _enter_vehicle(veh: Node3D) -> void:
	if veh == null or not is_instance_valid(veh):
		return
	if veh.has_method("set_player_driven"):
		var was_police: bool = bool(veh.get("is_police"))
		veh.set_player_driven(true)
		if was_police:
			GameState.add_heat(28.0)
			GameState.toast_message.emit("POLICE CRUISER HIJACKED!", Color(1.0, 0.35, 0.3))
		elif bool(veh.get("was_traffic")):
			GameState.add_heat(14.0)
	GameState.in_vehicle = true
	GameState.current_vehicle = veh
	GameState.vehicle_name = str(veh.get("display_name"))
	AudioManager.play_sfx("door", -2.0)
	GameState.stats_changed.emit()

func _exit_vehicle() -> void:
	var veh := GameState.current_vehicle
	if veh != null and is_instance_valid(veh):
		if veh.has_method("set_player_driven"):
			veh.set_player_driven(false)
		var side_offset := veh.global_transform.basis.x * -2.6
		global_position = veh.global_position + side_offset + Vector3(0.0, 0.6, 0.0)
		velocity = Vector3.ZERO
	GameState.in_vehicle = false
	GameState.current_vehicle = null
	GameState.current_speed_kmh = 0.0
	AudioManager.play_sfx("door", -2.0, 1.1)
	GameState.stats_changed.emit()

func _update_title_camera(delta: float) -> void:
	cam_yaw += delta * 0.14
	var focus := Vector3(58.0, 8.0, 8.0)
	var dist := 96.0
	var pos := focus + Vector3(cos(cam_yaw) * dist, 42.0, sin(cam_yaw) * dist)
	cam_pivot.global_position = pos
	camera.position = Vector3.ZERO
	camera.look_at(focus, Vector3.UP)
	camera.fov = 58.0

func _update_foot_camera(delta: float) -> void:
	var target_pivot := global_position + Vector3(0.0, 1.75, 0.0)
	cam_pivot.global_position = cam_pivot.global_position.lerp(target_pivot, min(1.0, 14.0 * delta))
	var dist := 6.8
	var offset := Vector3(
		sin(cam_yaw) * cos(cam_pitch) * dist,
		-sin(cam_pitch) * dist + 0.6,
		cos(cam_yaw) * cos(cam_pitch) * dist
	)
	_apply_camera_offset(offset, target_pivot, 66.0, delta)

func _update_vehicle_camera(delta: float, veh: Node3D) -> void:
	var speed_ratio: float = clampf(GameState.current_speed_kmh / 130.0, 0.0, 1.0)
	# Softly follow behind vehicle heading if not manually dragging look
	if GameState.touch_look_delta.length_squared() < 0.01 and abs(GameState.current_speed_kmh) > 6.0:
		var veh_yaw := veh.global_rotation.y
		cam_yaw = lerp_angle(cam_yaw, veh_yaw, min(1.0, 2.2 * delta))
	var target_pivot := veh.global_position + Vector3(0.0, 2.2, 0.0)
	cam_pivot.global_position = cam_pivot.global_position.lerp(target_pivot, min(1.0, 12.0 * delta))
	var dist: float = lerp(8.8, 11.4, speed_ratio)
	var offset := Vector3(
		sin(cam_yaw) * cos(cam_pitch) * dist,
		-sin(cam_pitch) * dist + 2.1,
		cos(cam_yaw) * cos(cam_pitch) * dist
	)
	var target_fov: float = lerp(66.0, 82.0, speed_ratio)
	_apply_camera_offset(offset, target_pivot, target_fov, delta)

func _apply_camera_offset(offset: Vector3, look_target: Vector3, target_fov: float, delta: float) -> void:
	_shake_amount = max(0.0, _shake_amount - delta * 1.9)
	var shake := Vector3(
		randf_range(-_shake_amount, _shake_amount),
		randf_range(-_shake_amount, _shake_amount),
		0.0
	)
	# Keep camera above ground
	var desired_global := cam_pivot.global_position + offset
	if desired_global.y < 1.2:
		offset.y += (1.2 - desired_global.y)
	camera.global_position = cam_pivot.global_position + offset + shake
	camera.look_at(look_target + Vector3(0.0, 0.35, 0.0), Vector3.UP)
	camera.fov = lerp(camera.fov, target_fov, min(1.0, 5.0 * delta))

func _on_shake(strength: float) -> void:
	_shake_amount = max(_shake_amount, strength)

func _on_respawn() -> void:
	global_position = spawn_pos
	velocity = Vector3.ZERO
	cam_yaw = -1.57
	cam_pitch = -0.24
