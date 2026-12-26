class_name FxPool
extends Node3D

## Lightweight mobile-friendly burst particle helper using simple pooled meshes.
## Zero shader compilation stalls on low-end Android GPUs!

var _bursts: Array[Dictionary] = []
var _sphere_mesh: SphereMesh
var _box_mesh: BoxMesh

func _ready() -> void:
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 0.14
	_sphere_mesh.height = 0.28
	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3(0.16, 0.16, 0.16)

func spawn_burst(pos: Vector3, color: Color, count: int = 8, speed: float = 5.5, life: float = 0.45, gravity: float = 12.0, use_sphere: bool = true) -> void:
	var mat := CityTextures.get_solid_mat(color, 0.35, 0.1, 0.8)
	for i in count:
		var m := MeshInstance3D.new()
		m.mesh = _sphere_mesh if use_sphere else _box_mesh
		m.material_override = mat
		m.position = pos
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		var vel := Vector3(randf_range(-1.0, 1.0), randf_range(0.35, 1.3), randf_range(-1.0, 1.0)).normalized() * randf_range(speed * 0.45, speed)
		_bursts.append({
			"node": m,
			"vel": vel,
			"life": life * randf_range(0.7, 1.25),
			"max_life": life,
			"gravity": gravity
		})

func spawn_tracer(from_pos: Vector3, to_pos: Vector3, color: Color = Color(1.0, 0.92, 0.35)) -> void:
	var diff := to_pos - from_pos
	var dist := diff.length()
	if dist < 0.2:
		return
	var mat := CityTextures.get_solid_mat(color, 0.2, 0.0, 2.2)
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.06, 0.06, dist)
	m.mesh = box
	m.material_override = mat
	m.position = (from_pos + to_pos) * 0.5
	m.look_at_from_position(m.position, to_pos, Vector3.UP)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	_bursts.append({
		"node": m,
		"vel": Vector3.ZERO,
		"life": 0.07,
		"max_life": 0.07,
		"gravity": 0.0
	})

func _process(delta: float) -> void:
	for i in range(_bursts.size() - 1, -1, -1):
		var b: Dictionary = _bursts[i]
		b["life"] = float(b["life"]) - delta
		var node: MeshInstance3D = b["node"]
		if float(b["life"]) <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_bursts.remove_at(i)
			continue
		var vel: Vector3 = b["vel"]
		vel.y -= float(b["gravity"]) * delta
		b["vel"] = vel
		node.position += vel * delta
		var s: float = clampf(float(b["life"]) / maxf(0.01, float(b["max_life"])), 0.1, 1.0)
		if b["gravity"] > 0.0:
			node.scale = Vector3.ONE * s
