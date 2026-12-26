class_name PedestrianNPC
extends CharacterBody3D

## Lightweight articulated walking NPC with sidewalk strolling, flee AI, and ragdoll-lite knockback.

var hp: float = 60.0
var speed: float = 2.4
var _walk_dir: Vector3 = Vector3(1.0, 0.0, 0.0)
var _dir_timer: float = 2.0
var _flee_timer: float = 0.0
var _anim_phase: float = 0.0
var _respawn_timer: float = 0.0
var _alive: bool = true

var visual_root: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_arm: Node3D
var right_arm: Node3D
var _home_pos: Vector3

func _ready() -> void:
	GameState.npcs.append(self)
	_home_pos = global_position
	_pick_random_dir()
	_build_collision()
	_build_mesh()

func _exit_tree() -> void:
	GameState.npcs.erase(self)

func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.72
	col.shape = cap
	col.position = Vector3(0.0, 0.86, 0.0)
	add_child(col)

func _build_mesh() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)

	var shirt_palette := [
		Color(0.18, 0.72, 0.68),
		Color(0.95, 0.76, 0.20),
		Color(0.86, 0.30, 0.45),
		Color(0.28, 0.56, 0.90),
		Color(0.92, 0.92, 0.94),
		Color(0.55, 0.36, 0.82),
	]
	var skin_palette := [
		Color(0.82, 0.60, 0.42),
		Color(0.68, 0.46, 0.32),
		Color(0.90, 0.72, 0.56),
	]
	var shirt_mat := CityTextures.get_solid_mat(shirt_palette[randi() % shirt_palette.size()], 0.8)
	var pants_mat := CityTextures.get_solid_mat(Color(0.20, 0.24, 0.32), 0.88)
	var skin_mat := CityTextures.get_solid_mat(skin_palette[randi() % skin_palette.size()], 0.75)

	visual_root.add_child(_mk_box(Vector3(0.46, 0.60, 0.26), shirt_mat, Vector3(0.0, 1.12, 0.0)))
	visual_root.add_child(_mk_box(Vector3(0.32, 0.32, 0.32), skin_mat, Vector3(0.0, 1.62, 0.0)))

	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.30, 1.36, 0.0)
	left_arm.add_child(_mk_box(Vector3(0.14, 0.50, 0.14), shirt_mat, Vector3(0.0, -0.22, 0.0)))
	visual_root.add_child(left_arm)

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.30, 1.36, 0.0)
	right_arm.add_child(_mk_box(Vector3(0.14, 0.50, 0.14), shirt_mat, Vector3(0.0, -0.22, 0.0)))
	visual_root.add_child(right_arm)

	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.12, 0.80, 0.0)
	left_leg.add_child(_mk_box(Vector3(0.18, 0.72, 0.18), pants_mat, Vector3(0.0, -0.36, 0.0)))
	visual_root.add_child(left_leg)

	right_leg = Node3D.new()
	right_leg.position = Vector3(0.12, 0.80, 0.0)
	right_leg.add_child(_mk_box(Vector3(0.18, 0.72, 0.18), pants_mat, Vector3(0.0, -0.36, 0.0)))
	visual_root.add_child(right_leg)

func _mk_box(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

func _pick_random_dir() -> void:
	var dirs := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	_walk_dir = dirs[randi() % dirs.size()]
	_dir_timer = randf_range(3.5, 8.5)

func _physics_process(delta: float) -> void:
	if not _alive:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_alive = true
			visible = true
			hp = 60.0
			visual_root.rotation = Vector3.ZERO
			global_position = _home_pos
		return

	if not is_on_floor():
		velocity.y -= 20.0 * delta

	var active_speed := speed
	if _flee_timer > 0.0 and GameState.player != null:
		_flee_timer -= delta
		var away := global_position - GameState.player.global_position
		away.y = 0.0
		if away.length_squared() > 0.01:
			_walk_dir = away.normalized()
		active_speed = 5.4
	else:
		_dir_timer -= delta
		if _dir_timer <= 0.0 or abs(global_position.x) > 128.0 or abs(global_position.z) > 122.0:
			_pick_random_dir()
			if abs(global_position.x) > 124.0 or abs(global_position.z) > 118.0:
				_walk_dir = (_home_pos - global_position).normalized()
				_walk_dir.y = 0.0

	velocity.x = lerp(velocity.x, _walk_dir.x * active_speed, min(1.0, 6.0 * delta))
	velocity.z = lerp(velocity.z, _walk_dir.z * active_speed, min(1.0, 6.0 * delta))
	move_and_slide()

	if _walk_dir.length_squared() > 0.01:
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-_walk_dir.x, -_walk_dir.z), 8.0 * delta)
	_anim_phase += delta * active_speed * 2.1
	var sw := sin(_anim_phase) * 0.55
	left_leg.rotation.x = sw
	right_leg.rotation.x = -sw
	left_arm.rotation.x = -sw * 0.8
	right_arm.rotation.x = sw * 0.8

func take_hit(damage: float, impulse: Vector3) -> void:
	if not _alive:
		return
	hp -= damage
	_flee_timer = 7.0
	velocity += impulse * 0.6 + Vector3(0.0, 3.5, 0.0)
	if hp <= 0.0:
		_alive = false
		visible = false
		_respawn_timer = 18.0
		GameState.add_cash(45, "")
