extends Node

## Global game state, signals, player stats, mobile input bus, and graphics settings.

signal state_changed(new_state: String)
signal stats_changed()
signal wanted_changed(stars: int)
signal mission_updated(title: String, detail: String, distance_m: int, time_left: float, active: bool)
signal toast_message(text: String, accent: Color)
signal vehicle_prompt_changed(visible: bool, label: String)
signal quality_changed(level: int)
signal touch_visibility_changed(enabled: bool)
signal camera_shake_requested(strength: float)
signal player_respawn_requested()

enum Quality { LOW = 0, MEDIUM = 1, HIGH = 2 }

var game_mode: String = "title" # "title", "playing", "paused", "wasted", "busted"

# Player stats
var max_health: float = 100.0
var health: float = 100.0
var max_armor: float = 100.0
var armor: float = 50.0
var cash: int = 500
var score: int = 0
var missions_completed: int = 0
var stunts_landed: int = 0

# Weapon: 0 = Fist, 1 = Blaster/Pistol
var weapon_index: int = 1
var ammo: int = 48

# Wanted system (0 to 5 stars)
var wanted_stars: int = 0
var heat_value: float = 0.0 # 0..100
var wanted_cooldown: float = 0.0
var police_saw_player_timer: float = 0.0

# Driving state
var in_vehicle: bool = false
var current_speed_kmh: float = 0.0
var nitro_level: float = 100.0
var vehicle_hp: float = 100.0
var vehicle_max_hp: float = 100.0
var vehicle_name: String = ""

# Active entities (registered at runtime by Main/Entities)
var player: Node3D = null
var current_vehicle: Node3D = null
var vehicles: Array[Node3D] = []
var police_cars: Array[Node3D] = []
var npcs: Array[Node3D] = []
var pickups: Array[Node3D] = []
var mission_target_pos: Vector3 = Vector3.ZERO
var mission_target_active: bool = false
var mission_marker_color: Color = Color(1.0, 0.84, 0.15)
var active_mission_title: String = ""
var active_mission_detail: String = ""
var active_mission_time: float = -1.0

# Mobile touch input bus (populated by TouchControls, read by Player & Vehicle)
var touch_move: Vector2 = Vector2.ZERO
var touch_look_delta: Vector2 = Vector2.ZERO
var touch_sprint: bool = false
var touch_jump_pressed: bool = false
var touch_action_held: bool = false
var touch_brake_held: bool = false
var touch_gas_held: bool = false
var touch_steer_axis: float = 0.0
var touch_nitro_held: bool = false
var touch_interact_pressed: bool = false
var touch_weapon_swap_pressed: bool = false
var touch_horn_pressed: bool = false

# Settings
var quality_level: int = Quality.MEDIUM
var audio_enabled: bool = true
var show_touch_controls: bool = false
var camera_sensitivity: float = 0.0045

# City geometry reference constants (shared with CityBuilder, Minimap, AI)
const BLOCK_SIZE: float = 36.0
const ROAD_WIDTH: float = 14.0
const GRID_COUNT: int = 5 # 5x5 city blocks
const CELL_STRIDE: float = BLOCK_SIZE + ROAD_WIDTH # 50m
const CITY_HALF_EXTENT: float = (GRID_COUNT * CELL_STRIDE) * 0.5 # 125m (-125..+125)
const BEACH_START_X: float = CITY_HALF_EXTENT + 6.0 # +131m
const WATER_START_X: float = CITY_HALF_EXTENT + 42.0 # +167m
const ROAD_CENTERS: Array[float] = [-100.0, -50.0, 0.0, 50.0, 100.0]

func _ready() -> void:
	# Auto-detect mobile / touchscreen devices
	var os_name := OS.get_name()
	if os_name == "Android" or os_name == "iOS" or DisplayServer.is_touchscreen_available():
		show_touch_controls = true
		quality_level = Quality.MEDIUM
	else:
		show_touch_controls = false
		quality_level = Quality.HIGH

func set_game_mode(new_mode: String) -> void:
	if game_mode == new_mode:
		return
	game_mode = new_mode
	get_tree().paused = (new_mode == "paused")
	if new_mode == "playing" and not show_touch_controls:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif new_mode != "playing":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state_changed.emit(new_mode)

func add_cash(amount: int, reason: String = "") -> void:
	cash = max(0, cash + amount)
	if amount > 0:
		score += amount
	stats_changed.emit()
	if reason != "":
		var prefix := "+" if amount >= 0 else "-"
		toast_message.emit("%s$%d  %s" % [prefix, abs(amount), reason], Color(0.25, 0.95, 0.45) if amount >= 0 else Color(1.0, 0.35, 0.3))

func heal(amount: float) -> void:
	health = min(max_health, health + amount)
	stats_changed.emit()

func add_armor(amount: float) -> void:
	armor = min(max_armor, armor + amount)
	stats_changed.emit()

func apply_damage(amount: float, source_label: String = "") -> void:
	if game_mode != "playing":
		return
	var remaining := amount
	if armor > 0.0:
		var absorbed: float = minf(armor, remaining * 0.65)
		armor -= absorbed
		remaining -= absorbed
	health = max(0.0, health - remaining)
	camera_shake_requested.emit(clamp(amount * 0.025, 0.08, 0.55))
	stats_changed.emit()
	if health <= 0.0:
		AudioManager.play_sfx("wasted")
		var fine: int = min(cash, 200)
		cash = max(0, cash - fine)
		stats_changed.emit()
		set_game_mode("busted" if source_label == "police" else "wasted")

func add_heat(amount: float) -> void:
	if game_mode != "playing":
		return
	heat_value = clamp(heat_value + amount, 0.0, 100.0)
	var new_stars := 0
	if heat_value >= 85.0:
		new_stars = 5
	elif heat_value >= 65.0:
		new_stars = 4
	elif heat_value >= 45.0:
		new_stars = 3
	elif heat_value >= 25.0:
		new_stars = 2
	elif heat_value >= 10.0:
		new_stars = 1
	police_saw_player_timer = 14.0
	if new_stars != wanted_stars:
		wanted_stars = new_stars
		wanted_changed.emit(wanted_stars)
		if wanted_stars > 0:
			toast_message.emit("WANTED %s" % "★".repeat(wanted_stars), Color(1.0, 0.35, 0.25))
		stats_changed.emit()

func clear_wanted() -> void:
	heat_value = 0.0
	police_saw_player_timer = 0.0
	if wanted_stars != 0:
		wanted_stars = 0
		wanted_changed.emit(0)
		toast_message.emit("HEAT CLEARED!", Color(0.35, 0.85, 1.0))
		stats_changed.emit()

func _process(delta: float) -> void:
	if game_mode != "playing":
		return
	if wanted_stars > 0:
		# Slowly cool down when out of immediate police contact
		police_saw_player_timer -= delta
		if police_saw_player_timer <= 0.0:
			heat_value = max(0.0, heat_value - delta * 4.5)
			var target_stars := 0
			if heat_value >= 85.0:
				target_stars = 5
			elif heat_value >= 65.0:
				target_stars = 4
			elif heat_value >= 45.0:
				target_stars = 3
			elif heat_value >= 25.0:
				target_stars = 2
			elif heat_value >= 10.0:
				target_stars = 1
			if target_stars < wanted_stars:
				wanted_stars = target_stars
				wanted_changed.emit(wanted_stars)
				if wanted_stars == 0:
					toast_message.emit("ESCAPED THE COPS!", Color(0.3, 0.9, 1.0))
				stats_changed.emit()

func cycle_quality() -> void:
	quality_level = (quality_level + 1) % 3
	quality_changed.emit(quality_level)
	var names := ["LOW (Fastest)", "MEDIUM (Balanced)", "HIGH (Best)"]
	toast_message.emit("Graphics: %s" % names[quality_level], Color(0.7, 0.9, 1.0))

func toggle_touch_controls() -> void:
	show_touch_controls = not show_touch_controls
	touch_visibility_changed.emit(show_touch_controls)
	if game_mode == "playing":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if show_touch_controls else Input.MOUSE_MODE_CAPTURED

func toggle_audio() -> void:
	audio_enabled = not audio_enabled
	AudioServer.set_bus_mute(0, not audio_enabled)

func reset_for_respawn() -> void:
	health = max_health
	armor = max(armor, 40.0)
	ammo = max(ammo, 48)
	clear_wanted()
	in_vehicle = false
	current_vehicle = null
	current_speed_kmh = 0.0
	stats_changed.emit()
	set_game_mode("playing")
	player_respawn_requested.emit()

func full_restart() -> void:
	cash = 500
	score = 0
	missions_completed = 0
	stunts_landed = 0
	health = max_health
	armor = 50.0
	ammo = 48
	clear_wanted()
	in_vehicle = false
	current_vehicle = null
	current_speed_kmh = 0.0
	nitro_level = 100.0
	stats_changed.emit()
	set_game_mode("playing")
	player_respawn_requested.emit()

func clear_one_shot_touch_flags() -> void:
	touch_jump_pressed = false
	touch_interact_pressed = false
	touch_weapon_swap_pressed = false
	touch_horn_pressed = false
