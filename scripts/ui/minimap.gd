class_name MinimapWidget
extends Control

## Ultra-fast 2D radar minimap drawn with CanvasItem primitives.
## Shows city roads, Marina Beach, Ocean, Vehicles, Police (flashing), Pickups, Mission Beacon, and Player heading.

const RADAR_RADIUS: float = 68.0
const WORLD_RANGE: float = 95.0 # meters shown from center to edge

var _blink: float = 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(148.0, 148.0)
	size = Vector2(148.0, 148.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	_blink += delta * 6.0
	if visible:
		queue_redraw()

func _world_to_radar(world_pos: Vector3, center_world: Vector3) -> Vector2:
	var dx := (world_pos.x - center_world.x) / WORLD_RANGE * RADAR_RADIUS
	var dz := (world_pos.z - center_world.z) / WORLD_RANGE * RADAR_RADIUS
	return Vector2(dx, dz)

func _draw() -> void:
	if GameState.player == null:
		return
	var c := size * 0.5
	var ppos := GameState.player.global_position

	# Outer shadow & dark backing disc
	draw_circle(c, RADAR_RADIUS + 4.0, Color(0.02, 0.04, 0.08, 0.85))
	draw_circle(c, RADAR_RADIUS, Color(0.18, 0.28, 0.22, 0.92))

	# Draw simplified city world clipped smoothly inside radius
	# Marina Beach sand & Ocean water strips
	var sand_x := c.x + (GameState.BEACH_START_X - ppos.x) / WORLD_RANGE * RADAR_RADIUS
	var water_x := c.x + (GameState.WATER_START_X - ppos.x) / WORLD_RANGE * RADAR_RADIUS
	if sand_x < c.x + RADAR_RADIUS:
		var sx: float = maxf(c.x - RADAR_RADIUS, sand_x)
		var w := (c.x + RADAR_RADIUS) - sx
		if w > 0.0:
			_draw_clipped_rect(c, Rect2(sx, c.y - RADAR_RADIUS, w, RADAR_RADIUS * 2.0), Color(0.88, 0.78, 0.52, 0.88))
	if water_x < c.x + RADAR_RADIUS:
		var wx: float = maxf(c.x - RADAR_RADIUS, water_x)
		var ww := (c.x + RADAR_RADIUS) - wx
		if ww > 0.0:
			_draw_clipped_rect(c, Rect2(wx, c.y - RADAR_RADIUS, ww, RADAR_RADIUS * 2.0), Color(0.08, 0.56, 0.82, 0.92))

	# City road grid lines
	for r in GameState.ROAD_CENTERS:
		var rx := c.x + (r - ppos.x) / WORLD_RANGE * RADAR_RADIUS
		if absf(rx - c.x) < RADAR_RADIUS - 2.0:
			var half_h: float = sqrt(maxf(0.0, RADAR_RADIUS * RADAR_RADIUS - (rx - c.x) * (rx - c.x)))
			draw_line(Vector2(rx, c.y - half_h), Vector2(rx, c.y + half_h), Color(0.28, 0.30, 0.34, 0.92), 5.0)
		var rz := c.y + (r - ppos.z) / WORLD_RANGE * RADAR_RADIUS
		if absf(rz - c.y) < RADAR_RADIUS - 2.0:
			var half_w: float = sqrt(maxf(0.0, RADAR_RADIUS * RADAR_RADIUS - (rz - c.y) * (rz - c.y)))
			draw_line(Vector2(c.x - half_w, rz), Vector2(c.x + half_w, rz), Color(0.28, 0.30, 0.34, 0.92), 5.0)

	# Pickups (green dots)
	for pk in GameState.pickups:
		if is_instance_valid(pk) and pk.visible:
			var off := _world_to_radar(pk.global_position, ppos)
			if off.length() < RADAR_RADIUS - 4.0:
				draw_circle(c + off, 2.8, Color(0.24, 0.95, 0.45))

	# Vehicles & Police
	var police_flip := sin(_blink) > 0.0
	for v in GameState.vehicles:
		if not is_instance_valid(v) or v == GameState.current_vehicle:
			continue
		var off := _world_to_radar(v.global_position, ppos)
		if off.length() < RADAR_RADIUS - 4.0:
			if bool(v.get("is_police")) and GameState.wanted_stars > 0:
				draw_circle(c + off, 4.2, Color(1.0, 0.16, 0.16) if police_flip else Color(0.16, 0.56, 1.0))
			else:
				draw_circle(c + off, 2.6, Color(0.86, 0.88, 0.92, 0.78))

	# Mission target (pulsing gold ring, clamped to edge if distant!)
	if GameState.mission_target_active:
		var moff := _world_to_radar(GameState.mission_target_pos, ppos)
		var clamped := moff
		if clamped.length() > RADAR_RADIUS - 7.0:
			clamped = clamped.normalized() * (RADAR_RADIUS - 7.0)
		var pulse := 5.5 + sin(_blink * 1.4) * 1.8
		draw_circle(c + clamped, pulse, Color(1.0, 0.84, 0.14, 0.35))
		draw_circle(c + clamped, 4.2, Color(1.0, 0.88, 0.16))

	# Player directional chevron
	var yaw: float = float(GameState.player.get("cam_yaw"))
	if GameState.in_vehicle and is_instance_valid(GameState.current_vehicle):
		yaw = GameState.current_vehicle.global_rotation.y
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(-fwd.y, fwd.x)
	var pts := PackedVector2Array([
		c + fwd * 8.0,
		c - fwd * 5.0 + right * 5.2,
		c - fwd * 2.4,
		c - fwd * 5.0 - right * 5.2,
	])
	draw_colored_polygon(pts, Color(1.0, 1.0, 1.0))
	draw_polyline(pts, Color(0.08, 0.12, 0.18), 1.5)

	# Radar bezel ring + North badge
	draw_arc(c, RADAR_RADIUS, 0.0, TAU, 48, Color(0.95, 0.96, 0.98, 0.85), 2.5)
	draw_circle(c + Vector2(0.0, -RADAR_RADIUS), 9.0, Color(0.06, 0.09, 0.14, 0.95))
	draw_string(ThemeDB.fallback_font, c + Vector2(-4.0, -RADAR_RADIUS + 4.5), "N", HORIZONTAL_ALIGNMENT_CENTER, -1, 12, Color(1.0, 0.82, 0.22))

func _draw_clipped_rect(center: Vector2, rect: Rect2, col: Color) -> void:
	# Simple horizontal strip approximation bounded by radar circle
	var step := 6.0
	var x := rect.position.x
	while x < rect.position.x + rect.size.x:
		var xm := clampf(x + step * 0.5, rect.position.x, rect.position.x + rect.size.x)
		var dx := xm - center.x
		if abs(dx) < RADAR_RADIUS:
			var h: float = sqrt(maxf(0.0, RADAR_RADIUS * RADAR_RADIUS - dx * dx))
			var sw: float = minf(step, (rect.position.x + rect.size.x) - x)
			draw_rect(Rect2(x, center.y - h, sw + 1.0, h * 2.0), col)
		x += step
