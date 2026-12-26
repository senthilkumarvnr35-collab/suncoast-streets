class_name MissionManager
extends Node3D

## Dynamic GTA-style open-world missions with a towering sky beacon pillar,
## checkpoints, timers, cash rewards, and distance-based police siren audio.

var beacon_root: Node3D
var beacon_ring: MeshInstance3D
var beacon_pillar: MeshInstance3D

var _mission_index: int = 0
var _step_index: int = 0
var _time_left: float = -1.0
var _active: bool = false
var _next_mission_delay: float = 2.0
var _current_waypoints: Array[Vector3] = []
var _current_title: String = ""
var _current_detail: String = ""
var _current_reward: int = 1000
var _triggers_wanted: bool = false
var _pulse_time: float = 0.0

var _mission_defs: Array[Dictionary] = [
	{
		"title": "MARINA DELIVERY",
		"detail": "Reach the Marina Pier!",
		"reward": 1000,
		"time": 75.0,
		"wanted": 0.0,
		"points": [Vector3(190.0, 0.5, 0.0)]
	},
	{
		"title": "CHECKPOINT RUSH",
		"detail": "Hit all 4 Downtown checkpoints!",
		"reward": 1400,
		"time": 95.0,
		"wanted": 0.0,
		"points": [
			Vector3(50.0, 0.2, -50.0),
			Vector3(-50.0, 0.2, -50.0),
			Vector3(-50.0, 0.2, 50.0),
			Vector3(0.0, 0.2, 100.0),
		]
	},
	{
		"title": "HARBOR STASH RUN",
		"detail": "Race to the Harbor Helipad!",
		"reward": 1250,
		"time": 80.0,
		"wanted": 14.0,
		"points": [Vector3(-65.5, 0.2, -82.0)]
	},
	{
		"title": "LIGHTHOUSE ESCAPE",
		"detail": "Reach Marina Lighthouse past the cops!",
		"reward": 1600,
		"time": 90.0,
		"wanted": 28.0,
		"points": [Vector3(150.0, 0.2, -45.0)]
	},
]

func _ready() -> void:
	_build_beacon()
	GameState.player_respawn_requested.connect(func():
		if not _active:
			_next_mission_delay = 1.5
	)

func _build_beacon() -> void:
	beacon_root = Node3D.new()
	beacon_root.visible = false
	add_child(beacon_root)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.84, 0.16, 0.30)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.84, 0.16)
	mat.emission_energy_multiplier = 2.0

	beacon_pillar = MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 2.2
	pm.bottom_radius = 2.2
	pm.height = 68.0
	beacon_pillar.mesh = pm
	beacon_pillar.material_override = mat
	beacon_pillar.position = Vector3(0.0, 34.0, 0.0)
	beacon_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon_root.add_child(beacon_pillar)

	var rmat := mat.duplicate()
	rmat.albedo_color = Color(1.0, 0.88, 0.20, 0.78)
	beacon_ring = MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 3.8
	rm.bottom_radius = 3.8
	rm.height = 0.25
	beacon_ring.mesh = rm
	beacon_ring.material_override = rmat
	beacon_ring.position = Vector3(0.0, 0.25, 0.0)
	beacon_root.add_child(beacon_ring)

func _process(delta: float) -> void:
	_pulse_time += delta
	_update_police_siren_audio(delta)

	if GameState.game_mode != "playing":
		return

	if not _active:
		_next_mission_delay -= delta
		if _next_mission_delay <= 0.0:
			_start_next_mission()
		return

	# Animate beacon ring
	var s := 1.0 + sin(_pulse_time * 4.5) * 0.14
	beacon_ring.scale = Vector3(s, 1.0, s)

	if _time_left > 0.0:
		_time_left -= delta
		if _time_left <= 0.0:
			_fail_mission("TIME'S UP!")
			return

	var target := _current_waypoints[_step_index]
	var ppos := GameState.player.global_position if GameState.player != null else Vector3.ZERO
	var horiz_dist := Vector2(ppos.x - target.x, ppos.z - target.z).length()

	var step_text := _current_detail
	if _current_waypoints.size() > 1:
		step_text = "%s (%d/%d)" % [_current_detail, _step_index + 1, _current_waypoints.size()]
	GameState.mission_target_pos = target
	GameState.mission_target_active = true
	GameState.mission_updated.emit(_current_title, step_text, int(horiz_dist), _time_left, true)

	var reach := 6.8 if GameState.in_vehicle else 4.6
	if horiz_dist < reach:
		_step_index += 1
		if _step_index >= _current_waypoints.size():
			_complete_mission()
		else:
			AudioManager.play_sfx("cash", -3.0, 1.1)
			beacon_root.global_position = _current_waypoints[_step_index]
			GameState.toast_message.emit("CHECKPOINT %d/%d!" % [_step_index, _current_waypoints.size()], Color(1.0, 0.86, 0.22))

func _start_next_mission() -> void:
	var def: Dictionary = _mission_defs[_mission_index % _mission_defs.size()]
	_mission_index += 1
	_current_title = str(def["title"])
	_current_detail = str(def["detail"])
	_current_reward = int(def["reward"])
	_time_left = float(def["time"])
	_current_waypoints.clear()
	for pt in def["points"]:
		_current_waypoints.append(pt)
	_step_index = 0
	_active = true
	beacon_root.visible = true
	beacon_root.global_position = _current_waypoints[0]
	GameState.mission_target_pos = _current_waypoints[0]
	GameState.mission_target_active = true
	GameState.toast_message.emit("MISSION: %s" % _current_title, Color(1.0, 0.86, 0.22))
	var wanted_bump := float(def["wanted"])
	if wanted_bump > 0.0:
		GameState.add_heat(wanted_bump)

func _complete_mission() -> void:
	_active = false
	beacon_root.visible = false
	GameState.mission_target_active = false
	GameState.missions_completed += 1
	GameState.add_cash(_current_reward, "MISSION COMPLETE!")
	AudioManager.play_sfx("mission_ok", -1.0)
	GameState.mission_updated.emit("", "", 0, -1.0, false)
	_next_mission_delay = 5.5

func _fail_mission(reason: String) -> void:
	_active = false
	beacon_root.visible = false
	GameState.mission_target_active = false
	GameState.toast_message.emit("MISSION FAILED: %s" % reason, Color(1.0, 0.35, 0.28))
	GameState.mission_updated.emit("", "", 0, -1.0, false)
	_next_mission_delay = 5.0

func _update_police_siren_audio(delta: float) -> void:
	if GameState.wanted_stars <= 0 or GameState.player == null:
		AudioManager.update_siren(false, 999.0, delta)
		return
	var closest := 999.0
	for pc in GameState.police_cars:
		if is_instance_valid(pc):
			closest = min(closest, pc.global_position.distance_to(GameState.player.global_position))
	AudioManager.update_siren(true, closest, delta)
