class_name CityPickup
extends Node3D

## Rotating glowing city pickup (Cash, Medkit, Armor, Nitro).

@export var kind: String = "cash" # "cash", "medkit", "armor", "nitro"

var _base_y: float = 1.0
var _phase: float = 0.0
var _respawn_timer: float = 0.0
var _active: bool = true
var _mesh: MeshInstance3D

func _ready() -> void:
	_base_y = global_position.y
	_phase = randf() * TAU
	GameState.pickups.append(self)
	_build_visual()

func _exit_tree() -> void:
	GameState.pickups.erase(self)

func _build_visual() -> void:
	var col := Color(0.22, 0.94, 0.42)
	var mesh_shape: Mesh = BoxMesh.new()
	match kind:
		"cash":
			col = Color(0.22, 0.94, 0.42)
			var b := BoxMesh.new()
			b.size = Vector3(0.85, 0.42, 0.50)
			mesh_shape = b
		"medkit":
			col = Color(0.96, 0.24, 0.28)
			var b := BoxMesh.new()
			b.size = Vector3(0.75, 0.65, 0.38)
			mesh_shape = b
		"armor":
			col = Color(0.18, 0.78, 0.98)
			var b := BoxMesh.new()
			b.size = Vector3(0.70, 0.75, 0.36)
			mesh_shape = b
		"nitro":
			col = Color(0.98, 0.76, 0.14)
			var c := CylinderMesh.new()
			c.top_radius = 0.28
			c.bottom_radius = 0.28
			c.height = 0.95
			mesh_shape = c

	_mesh = MeshInstance3D.new()
	_mesh.mesh = mesh_shape
	_mesh.material_override = CityTextures.get_solid_mat(col, 0.25, 0.2, 1.35)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)

	# Ground glow disc
	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.95
	rm.bottom_radius = 0.95
	rm.height = 0.05
	ring.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(col.r, col.g, col.b, 0.42)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.emission_enabled = true
	rmat.emission = col
	rmat.emission_energy_multiplier = 1.2
	ring.material_override = rmat
	ring.position = Vector3(0.0, -0.82, 0.0)
	add_child(ring)

func _process(delta: float) -> void:
	if not _active:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_active = true
			visible = true
		return

	_phase += delta * 2.6
	_mesh.rotation.y += delta * 2.1
	position.y = _base_y + sin(_phase) * 0.22

	if GameState.game_mode == "playing" and GameState.player != null:
		var reach := 3.6 if GameState.in_vehicle else 2.2
		if global_position.distance_to(GameState.player.global_position) < reach:
			_collect()

func _collect() -> void:
	_active = false
	visible = false
	_respawn_timer = 28.0
	match kind:
		"cash":
			GameState.add_cash(250, "CASH PICKUP")
			AudioManager.play_sfx("cash", -2.0)
		"medkit":
			GameState.heal(45.0)
			GameState.toast_message.emit("+45 HEALTH", Color(1.0, 0.42, 0.42))
			AudioManager.play_sfx("heal", -2.0)
		"armor":
			GameState.add_armor(60.0)
			GameState.toast_message.emit("+60 ARMOR", Color(0.28, 0.85, 1.0))
			AudioManager.play_sfx("heal", -2.0, 1.15)
		"nitro":
			GameState.nitro_level = 100.0
			GameState.ammo += 18
			GameState.toast_message.emit("NITRO & AMMO FULL!", Color(1.0, 0.84, 0.20))
			AudioManager.play_sfx("cash", -2.0, 1.2)
			GameState.stats_changed.emit()
