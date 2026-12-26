class_name TouchControls
extends Control

## Ergonomic multi-touch mobile control overlay (GTA-style):
## - Left side: Virtual Joystick (on foot) OR Left/Right Steering pads (in vehicle)
## - Right side: Look drag pad + context-aware Action buttons (Jump/Fire/Sprint/Car/Gas/Brake/Nitro/Horn)

var _joy_touch_id: int = -1
var _look_touch_id: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_radius: float = 72.0

var _on_foot_group: Control
var _in_car_group: Control
var _car_enter_btn: Button
var _car_enter_label: String = "CAR"

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_buttons()
	GameState.touch_visibility_changed.connect(_sync_visibility)
	GameState.vehicle_prompt_changed.connect(_on_vehicle_prompt)
	GameState.state_changed.connect(func(_s): _sync_visibility(GameState.show_touch_controls))
	_sync_visibility(GameState.show_touch_controls)

func _sync_visibility(enabled: bool) -> void:
	visible = enabled and GameState.game_mode == "playing"
	if not visible:
		_reset_all_touches()

func _reset_all_touches() -> void:
	_joy_touch_id = -1
	_look_touch_id = -1
	GameState.touch_move = Vector2.ZERO
	GameState.touch_look_delta = Vector2.ZERO
	GameState.touch_sprint = false
	GameState.touch_action_held = false
	GameState.touch_gas_held = false
	GameState.touch_brake_held = false
	GameState.touch_nitro_held = false
	GameState.touch_steer_axis = 0.0
	queue_redraw()

func _on_vehicle_prompt(vis: bool, label: String) -> void:
	_car_enter_label = label if vis else ""
	if _car_enter_btn != null:
		_car_enter_btn.visible = vis or GameState.in_vehicle
		_car_enter_btn.text = "EXIT" if GameState.in_vehicle else "DRIVE"
		var style := _car_enter_btn.get_theme_stylebox("normal") as StyleBoxFlat
		if style != null:
			style.bg_color = Color(0.95, 0.62, 0.10, 0.85) if not GameState.in_vehicle else Color(0.88, 0.24, 0.24, 0.82)

func _process(_delta: float) -> void:
	if not visible:
		return
	var driving := GameState.in_vehicle
	_on_foot_group.visible = not driving
	_in_car_group.visible = driving
	if _car_enter_btn != null:
		_car_enter_btn.visible = driving or (_car_enter_label != "")
		_car_enter_btn.text = "EXIT" if driving else "DRIVE"
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var vp_size := get_viewport_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			# Left half -> virtual joystick (when on foot)
			if not GameState.in_vehicle and event.position.x < vp_size.x * 0.42 and event.position.y > vp_size.y * 0.30:
				if _joy_touch_id == -1:
					_joy_touch_id = event.index
					_joy_center = event.position
					_joy_knob = event.position
			# Right/upper half -> camera look drag
			elif event.position.x >= vp_size.x * 0.42 and event.position.x <= vp_size.x * 0.80 and event.position.y < vp_size.y * 0.72:
				if _look_touch_id == -1:
					_look_touch_id = event.index
		else:
			if event.index == _joy_touch_id:
				_joy_touch_id = -1
				GameState.touch_move = Vector2.ZERO
			elif event.index == _look_touch_id:
				_look_touch_id = -1
	elif event is InputEventScreenDrag:
		if event.index == _joy_touch_id:
			var delta_v: Vector2 = event.position - _joy_center
			if delta_v.length() > _joy_radius:
				delta_v = delta_v.normalized() * _joy_radius
			_joy_knob = _joy_center + delta_v
			GameState.touch_move = delta_v / _joy_radius
		elif event.index == _look_touch_id:
			GameState.touch_look_delta += event.relative

func _draw() -> void:
	if not visible or GameState.in_vehicle:
		return
	var vp := get_viewport_rect().size
	var base := _joy_center if _joy_touch_id != -1 else Vector2(128.0, vp.y - 130.0)
	var knob := _joy_knob if _joy_touch_id != -1 else base
	draw_circle(base, _joy_radius, Color(0.06, 0.10, 0.16, 0.42))
	draw_arc(base, _joy_radius, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.45), 3.0)
	draw_circle(knob, 28.0, Color(1.0, 1.0, 1.0, 0.65))
	draw_arc(knob, 28.0, 0.0, TAU, 24, Color(0.98, 0.76, 0.18, 0.9), 2.5)

func _build_buttons() -> void:
	# Shared Enter/Exit Car button
	_car_enter_btn = _make_touch_btn("DRIVE", Color(0.96, 0.64, 0.10, 0.85), Vector2(92, 60))
	_car_enter_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_car_enter_btn.position = Vector2(-235, -245)
	_car_enter_btn.pressed.connect(func(): GameState.touch_interact_pressed = true)
	_car_enter_btn.visible = false
	add_child(_car_enter_btn)

	# --- ON FOOT BUTTONS ---
	_on_foot_group = Control.new()
	_on_foot_group.set_anchors_preset(Control.PRESET_FULL_RECT)
	_on_foot_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_on_foot_group)

	var btn_fire := _make_touch_btn("FIRE", Color(0.92, 0.25, 0.22, 0.80), Vector2(88, 88))
	btn_fire.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_fire.position = Vector2(-120, -140)
	btn_fire.button_down.connect(func(): GameState.touch_action_held = true)
	btn_fire.button_up.connect(func(): GameState.touch_action_held = false)
	_on_foot_group.add_child(btn_fire)

	var btn_jump := _make_touch_btn("JUMP", Color(0.14, 0.62, 0.94, 0.78), Vector2(76, 76))
	btn_jump.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_jump.position = Vector2(-218, -110)
	btn_jump.button_down.connect(func(): GameState.touch_jump_pressed = true)
	_on_foot_group.add_child(btn_jump)

	var btn_sprint := _make_touch_btn("RUN", Color(0.18, 0.76, 0.45, 0.78), Vector2(72, 72))
	btn_sprint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_sprint.position = Vector2(-114, -242)
	btn_sprint.button_down.connect(func(): GameState.touch_sprint = true)
	btn_sprint.button_up.connect(func(): GameState.touch_sprint = false)
	_on_foot_group.add_child(btn_sprint)

	var btn_swap := _make_touch_btn("GUN", Color(0.28, 0.34, 0.46, 0.78), Vector2(68, 52))
	btn_swap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_swap.position = Vector2(-212, -182)
	btn_swap.pressed.connect(func(): GameState.touch_weapon_swap_pressed = true)
	_on_foot_group.add_child(btn_swap)

	# --- IN VEHICLE BUTTONS ---
	_in_car_group = Control.new()
	_in_car_group.set_anchors_preset(Control.PRESET_FULL_RECT)
	_in_car_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_in_car_group.visible = false
	add_child(_in_car_group)

	var btn_left := _make_touch_btn("◀", Color(0.12, 0.16, 0.24, 0.78), Vector2(88, 84))
	btn_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_left.position = Vector2(30, -124)
	btn_left.button_down.connect(func(): GameState.touch_steer_axis = -1.0)
	btn_left.button_up.connect(func(): GameState.touch_steer_axis = 0.0)
	_in_car_group.add_child(btn_left)

	var btn_right := _make_touch_btn("▶", Color(0.12, 0.16, 0.24, 0.78), Vector2(88, 84))
	btn_right.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_right.position = Vector2(134, -124)
	btn_right.button_down.connect(func(): GameState.touch_steer_axis = 1.0)
	btn_right.button_up.connect(func(): GameState.touch_steer_axis = 0.0)
	_in_car_group.add_child(btn_right)

	var btn_gas := _make_touch_btn("GAS", Color(0.14, 0.78, 0.42, 0.84), Vector2(92, 108))
	btn_gas.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_gas.position = Vector2(-120, -142)
	btn_gas.button_down.connect(func(): GameState.touch_gas_held = true)
	btn_gas.button_up.connect(func(): GameState.touch_gas_held = false)
	_in_car_group.add_child(btn_gas)

	var btn_brake := _make_touch_btn("BRK", Color(0.92, 0.25, 0.22, 0.80), Vector2(82, 82))
	btn_brake.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_brake.position = Vector2(-218, -118)
	btn_brake.button_down.connect(func(): GameState.touch_brake_held = true)
	btn_brake.button_up.connect(func(): GameState.touch_brake_held = false)
	_in_car_group.add_child(btn_brake)

	var btn_nitro := _make_touch_btn("NOS", Color(0.10, 0.72, 0.96, 0.84), Vector2(78, 66))
	btn_nitro.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_nitro.position = Vector2(-116, -228)
	btn_nitro.button_down.connect(func(): GameState.touch_nitro_held = true)
	btn_nitro.button_up.connect(func(): GameState.touch_nitro_held = false)
	_in_car_group.add_child(btn_nitro)

	var btn_horn := _make_touch_btn("HORN", Color(0.96, 0.78, 0.16, 0.78), Vector2(74, 52))
	btn_horn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_horn.position = Vector2(30, -196)
	btn_horn.pressed.connect(func(): GameState.touch_horn_pressed = true)
	_in_car_group.add_child(btn_horn)

func _make_touch_btn(text_label: String, bg: Color, sz: Vector2) -> Button:
	var b := Button.new()
	b.text = text_label
	b.custom_minimum_size = sz
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color.WHITE)
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.corner_radius_top_left = int(min(sz.x, sz.y) * 0.45)
	st.corner_radius_top_right = int(min(sz.x, sz.y) * 0.45)
	st.corner_radius_bottom_left = int(min(sz.x, sz.y) * 0.45)
	st.corner_radius_bottom_right = int(min(sz.x, sz.y) * 0.45)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = Color(1.0, 1.0, 1.0, 0.45)
	b.add_theme_stylebox_override("normal", st)
	var st_press := st.duplicate()
	st_press.bg_color = bg.lightened(0.22)
	b.add_theme_stylebox_override("pressed", st_press)
	b.add_theme_stylebox_override("hover", st)
	return b
