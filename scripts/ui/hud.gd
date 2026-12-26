class_name HudController
extends CanvasLayer

## Sleek mobile-first GTA-style HUD, live 3D Title Overlay, Pause Menu,
## Wasted/Busted Screen, Toast notifications, and Speedometer.

var minimap: MinimapWidget
var touch_controls: TouchControls

# Panels
var title_overlay: Control
var gameplay_hud: Control
var pause_overlay: Control
var end_overlay: Control

# Gameplay labels/bars
var cash_label: Label
var stars_label: Label
var health_bar: ProgressBar
var armor_bar: ProgressBar
var weapon_label: Label
var mission_panel: PanelContainer
var mission_title_lbl: Label
var mission_detail_lbl: Label
var mission_meta_lbl: Label
var toast_label: Label
var toast_timer: float = 0.0
var car_prompt_panel: PanelContainer
var car_prompt_lbl: Label
var speed_panel: PanelContainer
var speed_lbl: Label
var car_name_lbl: Label
var nitro_bar: ProgressBar
var crosshair_dot: Control

# End screen labels
var end_title_lbl: Label
var end_sub_lbl: Label

# Settings buttons
var title_quality_btn: Button
var title_touch_btn: Button
var title_sound_btn: Button

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_gameplay_hud()
	touch_controls = TouchControls.new()
	add_child(touch_controls)
	_build_title_overlay()
	_build_pause_overlay()
	_build_end_overlay()

	GameState.state_changed.connect(_on_state_changed)
	GameState.stats_changed.connect(_refresh_stats)
	GameState.wanted_changed.connect(func(_s): _refresh_stats())
	GameState.mission_updated.connect(_on_mission_updated)
	GameState.toast_message.connect(_show_toast)
	GameState.vehicle_prompt_changed.connect(_on_vehicle_prompt)
	GameState.quality_changed.connect(func(_q): _refresh_settings_buttons())
	GameState.touch_visibility_changed.connect(func(_t): _refresh_settings_buttons())

	_refresh_stats()
	_refresh_settings_buttons()
	_on_state_changed(GameState.game_mode)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		if GameState.game_mode == "playing":
			GameState.set_game_mode("paused")
		elif GameState.game_mode == "paused":
			GameState.set_game_mode("playing")

	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_label.visible = false

	if GameState.game_mode == "playing":
		speed_panel.visible = GameState.in_vehicle
		crosshair_dot.visible = (not GameState.in_vehicle and GameState.weapon_index == 1)
		if GameState.in_vehicle:
			speed_lbl.text = "%d" % int(round(GameState.current_speed_kmh))
			car_name_lbl.text = GameState.vehicle_name
			nitro_bar.value = GameState.nitro_level

func _on_state_changed(mode: String) -> void:
	title_overlay.visible = (mode == "title")
	gameplay_hud.visible = (mode == "playing")
	pause_overlay.visible = (mode == "paused")
	end_overlay.visible = (mode == "wasted" or mode == "busted")
	if mode == "wasted":
		end_title_lbl.text = "WASTED"
		end_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.28, 0.28))
		end_sub_lbl.text = "Hospital fee paid  •  Ready to jump back in?"
	elif mode == "busted":
		end_title_lbl.text = "BUSTED"
		end_title_lbl.add_theme_color_override("font_color", Color(0.32, 0.72, 1.0))
		end_sub_lbl.text = "The cops caught you  •  Bail paid!"

func _refresh_stats() -> void:
	cash_label.text = "$%d" % GameState.cash
	if GameState.wanted_stars > 0:
		stars_label.text = "★".repeat(GameState.wanted_stars) + "☆".repeat(5 - GameState.wanted_stars)
		stars_label.add_theme_color_override("font_color", Color(1.0, 0.32, 0.24))
	else:
		stars_label.text = "☆☆☆☆☆"
		stars_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.35))
	health_bar.value = GameState.health
	armor_bar.value = GameState.armor
	weapon_label.text = "FIST" if GameState.weapon_index == 0 else "BLASTER  %d" % GameState.ammo

func _refresh_settings_buttons() -> void:
	var qnames := ["LOW", "MED", "HIGH"]
	if title_quality_btn != null:
		title_quality_btn.text = "GFX: %s" % qnames[GameState.quality_level]
	if title_touch_btn != null:
		title_touch_btn.text = "TOUCH: %s" % ("ON" if GameState.show_touch_controls else "OFF")
	if title_sound_btn != null:
		title_sound_btn.text = "SFX: %s" % ("ON" if GameState.audio_enabled else "OFF")

func _on_mission_updated(title: String, detail: String, dist_m: int, time_left: float, active: bool) -> void:
	mission_panel.visible = active
	if not active:
		return
	mission_title_lbl.text = title
	mission_detail_lbl.text = detail
	var t_int: int = maxi(0, int(ceil(time_left)))
	mission_meta_lbl.text = "%dm  •  %02d:%02d" % [dist_m, t_int / 60, t_int % 60]

func _show_toast(msg: String, col: Color) -> void:
	toast_label.text = msg
	toast_label.add_theme_color_override("font_color", col)
	toast_label.visible = true
	toast_timer = 2.8

func _on_vehicle_prompt(vis: bool, label: String) -> void:
	car_prompt_panel.visible = vis and not GameState.show_touch_controls
	if vis:
		car_prompt_lbl.text = "[E]  %s" % label

# --- Builders ---

func _make_panel_style(bg: Color, radius: int = 12, border: Color = Color(1, 1, 1, 0.16)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.border_width_left = 1
	s.border_width_top = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.border_color = border
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _make_btn(text_val: String, bg: Color, sz: Vector2, font_sz: int = 18) -> Button:
	var b := Button.new()
	b.text = text_val
	b.custom_minimum_size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color.WHITE)
	var st := _make_panel_style(bg, 14, Color(1, 1, 1, 0.35))
	b.add_theme_stylebox_override("normal", st)
	var st_h := st.duplicate()
	st_h.bg_color = bg.lightened(0.14)
	b.add_theme_stylebox_override("hover", st_h)
	b.add_theme_stylebox_override("pressed", st_h)
	return b

func _make_bar(col: Color, height: float = 12.0) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.max_value = 100.0
	pb.value = 100.0
	pb.custom_minimum_size = Vector2(158, height)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.08, 0.14, 0.78)
	bg.corner_radius_top_left = 6
	bg.corner_radius_top_right = 6
	bg.corner_radius_bottom_left = 6
	bg.corner_radius_bottom_right = 6
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.corner_radius_top_left = 6
	fg.corner_radius_top_right = 6
	fg.corner_radius_bottom_left = 6
	fg.corner_radius_bottom_right = 6
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	return pb

func _build_gameplay_hud() -> void:
	gameplay_hud = Control.new()
	gameplay_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	gameplay_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gameplay_hud)

	# Minimap (Top-Left)
	minimap = MinimapWidget.new()
	minimap.position = Vector2(18, 16)
	gameplay_hud.add_child(minimap)

	# Top-Center Mission Objective Pill
	mission_panel = PanelContainer.new()
	mission_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.08, 0.15, 0.78), 14, Color(1.0, 0.84, 0.18, 0.65)))
	mission_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	mission_panel.position = Vector2(-145, 16)
	mission_panel.custom_minimum_size = Vector2(290, 62)
	mission_panel.visible = false
	gameplay_hud.add_child(mission_panel)

	var mvb := VBoxContainer.new()
	mvb.alignment = BoxContainer.ALIGNMENT_CENTER
	mission_panel.add_child(mvb)
	mission_title_lbl = Label.new()
	mission_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mission_title_lbl.add_theme_font_size_override("font_size", 14)
	mission_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.22))
	mvb.add_child(mission_title_lbl)
	mission_detail_lbl = Label.new()
	mission_detail_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mission_detail_lbl.add_theme_font_size_override("font_size", 13)
	mvb.add_child(mission_detail_lbl)
	mission_meta_lbl = Label.new()
	mission_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mission_meta_lbl.add_theme_font_size_override("font_size", 12)
	mission_meta_lbl.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0))
	mvb.add_child(mission_meta_lbl)

	# Toast Banner below mission panel
	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.position = Vector2(-210, 92)
	toast_label.custom_minimum_size = Vector2(420, 34)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 20)
	toast_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	toast_label.add_theme_constant_override("outline_size", 5)
	toast_label.visible = false
	gameplay_hud.add_child(toast_label)

	# Top-Right Stats Cluster
	var stats_box := PanelContainer.new()
	stats_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.08, 0.14, 0.72), 14))
	stats_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stats_box.position = Vector2(-248, 16)
	gameplay_hud.add_child(stats_box)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 4)
	stats_box.add_child(svb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	svb.add_child(top_row)

	cash_label = Label.new()
	cash_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cash_label.add_theme_font_size_override("font_size", 22)
	cash_label.add_theme_color_override("font_color", Color(0.28, 0.96, 0.48))
	top_row.add_child(cash_label)

	var pause_btn := _make_btn("II", Color(0.18, 0.24, 0.34, 0.88), Vector2(36, 32), 14)
	pause_btn.pressed.connect(func(): GameState.set_game_mode("paused"))
	top_row.add_child(pause_btn)

	stars_label = Label.new()
	stars_label.add_theme_font_size_override("font_size", 18)
	svb.add_child(stars_label)

	health_bar = _make_bar(Color(0.95, 0.26, 0.28), 11.0)
	svb.add_child(health_bar)
	armor_bar = _make_bar(Color(0.18, 0.76, 0.98), 8.0)
	svb.add_child(armor_bar)

	weapon_label = Label.new()
	weapon_label.add_theme_font_size_override("font_size", 12)
	weapon_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98, 0.85))
	svb.add_child(weapon_label)

	# Crosshair Dot
	crosshair_dot = Control.new()
	crosshair_dot.set_anchors_preset(Control.PRESET_CENTER)
	crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := ColorRect.new()
	dot.color = Color(1.0, 1.0, 1.0, 0.85)
	dot.size = Vector2(5, 5)
	dot.position = Vector2(-2.5, -2.5)
	crosshair_dot.add_child(dot)
	gameplay_hud.add_child(crosshair_dot)

	# PC Vehicle Prompt
	car_prompt_panel = PanelContainer.new()
	car_prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.10, 0.16, 0.82), 12, Color(1.0, 0.78, 0.18, 0.85)))
	car_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	car_prompt_panel.position = Vector2(-115, -135)
	car_prompt_panel.custom_minimum_size = Vector2(230, 38)
	car_prompt_panel.visible = false
	gameplay_hud.add_child(car_prompt_panel)
	car_prompt_lbl = Label.new()
	car_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	car_prompt_lbl.add_theme_font_size_override("font_size", 15)
	car_prompt_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25))
	car_prompt_panel.add_child(car_prompt_lbl)

	# Driving Speedometer (Bottom-Center)
	speed_panel = PanelContainer.new()
	speed_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.08, 0.14, 0.78), 14, Color(0.20, 0.78, 1.0, 0.55)))
	speed_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	speed_panel.position = Vector2(-95, -92)
	speed_panel.custom_minimum_size = Vector2(190, 74)
	speed_panel.visible = false
	gameplay_hud.add_child(speed_panel)

	var spvb := VBoxContainer.new()
	spvb.alignment = BoxContainer.ALIGNMENT_CENTER
	speed_panel.add_child(spvb)
	var sp_row := HBoxContainer.new()
	sp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	spvb.add_child(sp_row)
	speed_lbl = Label.new()
	speed_lbl.text = "0"
	speed_lbl.add_theme_font_size_override("font_size", 28)
	sp_row.add_child(speed_lbl)
	var unit := Label.new()
	unit.text = " KM/H"
	unit.add_theme_font_size_override("font_size", 12)
	unit.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
	sp_row.add_child(unit)
	car_name_lbl = Label.new()
	car_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	car_name_lbl.add_theme_font_size_override("font_size", 11)
	car_name_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.24))
	spvb.add_child(car_name_lbl)
	nitro_bar = _make_bar(Color(0.14, 0.84, 1.0), 7.0)
	spvb.add_child(nitro_bar)

func _build_title_overlay() -> void:
	title_overlay = Control.new()
	title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(title_overlay)

	# Subtle warm vignette backdrop at bottom
	var grad := ColorRect.new()
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.color = Color(0.03, 0.06, 0.14, 0.34)
	title_overlay.add_child(grad)

	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.position = Vector2(-230, -145)
	center.custom_minimum_size = Vector2(460, 290)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	title_overlay.add_child(center)

	var badge := Label.new()
	badge.text = "3D OPEN-WORLD ACTION"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 14)
	badge.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	center.add_child(badge)

	var title := Label.new()
	title.text = "SUNCOAST STREETS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.09, 0.18, 0.92))
	title.add_theme_constant_override("outline_size", 10)
	center.add_child(title)

	var play_btn := _make_btn("PLAY NOW", Color(0.96, 0.42, 0.12, 0.96), Vector2(240, 62), 24)
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play_btn.pressed.connect(func():
		AudioManager.play_sfx("click", -2.0)
		GameState.set_game_mode("playing")
	)
	center.add_child(play_btn)

	var opts := HBoxContainer.new()
	opts.alignment = BoxContainer.ALIGNMENT_CENTER
	opts.add_theme_constant_override("separation", 10)
	center.add_child(opts)

	title_quality_btn = _make_btn("GFX: MED", Color(0.10, 0.16, 0.28, 0.85), Vector2(126, 40), 13)
	title_quality_btn.pressed.connect(func(): GameState.cycle_quality())
	opts.add_child(title_quality_btn)

	title_touch_btn = _make_btn("TOUCH: ON", Color(0.10, 0.16, 0.28, 0.85), Vector2(126, 40), 13)
	title_touch_btn.pressed.connect(func(): GameState.toggle_touch_controls())
	opts.add_child(title_touch_btn)

	title_sound_btn = _make_btn("SFX: ON", Color(0.10, 0.16, 0.28, 0.85), Vector2(104, 40), 13)
	title_sound_btn.pressed.connect(func():
		GameState.toggle_audio()
		_refresh_settings_buttons()
	)
	opts.add_child(title_sound_btn)

	var hint := Label.new()
	hint.text = "PC: WASD Move/Drive • Mouse Look • E Car • Shift Sprint/Nitro • Click Shoot • P Pause"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.82))
	center.add_child(hint)

func _build_pause_overlay() -> void:
	pause_overlay = Control.new()
	pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.visible = false
	add_child(pause_overlay)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.06, 0.12, 0.72)
	pause_overlay.add_child(bg)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.20, 0.94), 18))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-150, -170)
	panel.custom_minimum_size = Vector2(300, 340)
	pause_overlay.add_child(panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var heading := Label.new()
	heading.text = "PAUSED"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 28)
	vb.add_child(heading)

	var resume_btn := _make_btn("RESUME", Color(0.16, 0.72, 0.38, 0.95), Vector2(230, 46), 17)
	resume_btn.pressed.connect(func(): GameState.set_game_mode("playing"))
	vb.add_child(resume_btn)

	var gfx_btn := _make_btn("CYCLE GRAPHICS", Color(0.18, 0.32, 0.56, 0.92), Vector2(230, 42), 15)
	gfx_btn.pressed.connect(func(): GameState.cycle_quality())
	vb.add_child(gfx_btn)

	var touch_btn := _make_btn("TOGGLE TOUCH UI", Color(0.18, 0.32, 0.56, 0.92), Vector2(230, 42), 15)
	touch_btn.pressed.connect(func(): GameState.toggle_touch_controls())
	vb.add_child(touch_btn)

	var sfx_btn := _make_btn("TOGGLE SOUND", Color(0.18, 0.32, 0.56, 0.92), Vector2(230, 42), 15)
	sfx_btn.pressed.connect(func():
		GameState.toggle_audio()
		_refresh_settings_buttons()
	)
	vb.add_child(sfx_btn)

	var restart_btn := _make_btn("RESTART GAME", Color(0.84, 0.24, 0.22, 0.92), Vector2(230, 42), 15)
	restart_btn.pressed.connect(func(): GameState.full_restart())
	vb.add_child(restart_btn)

func _build_end_overlay() -> void:
	end_overlay = Control.new()
	end_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_overlay.visible = false
	add_child(end_overlay)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.02, 0.04, 0.72)
	end_overlay.add_child(bg)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.position = Vector2(-200, -110)
	vb.custom_minimum_size = Vector2(400, 220)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	end_overlay.add_child(vb)

	end_title_lbl = Label.new()
	end_title_lbl.text = "WASTED"
	end_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_title_lbl.add_theme_font_size_override("font_size", 52)
	vb.add_child(end_title_lbl)

	end_sub_lbl = Label.new()
	end_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_sub_lbl.add_theme_font_size_override("font_size", 16)
	vb.add_child(end_sub_lbl)

	var respawn_btn := _make_btn("RESPAWN", Color(0.96, 0.44, 0.14, 0.96), Vector2(200, 52), 20)
	respawn_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	respawn_btn.pressed.connect(func(): GameState.reset_for_respawn())
	vb.add_child(respawn_btn)
