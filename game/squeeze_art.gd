extends Node2D

const Course = preload("res://squeeze_course.gd")
const Style = preload("res://squeeze_style.gd")
const Preferences = preload("res://squeeze_preferences.gd")
const BOARD := Vector2(360, 640)
const PLAYER := Vector2(180, 412)
const BALLOON_TEXTURE_SIZE := 144
static var _latex_edge := PackedVector2Array([
	Vector2(-15, 1), Vector2(-10, -4), Vector2(-2, -5), Vector2(5, -2), Vector2(14, -5),
	Vector2(10, 1), Vector2(7, 5), Vector2(0, 3), Vector2(-8, 6), Vector2(-9, 2),
])
static var _latex_fold := PackedVector2Array([Vector2(-11, -1), Vector2(-5, -2), Vector2(2, 1), Vector2(8, 0)])

var gates: Array[Course.Gate] = []
var _palette: Dictionary
var _sticker := true
var _balloons: Dictionary[String, Texture2D] = {}
var _background: GradientTexture2D
var _balloon: Texture2D
var _dots: ImageTexture
var _gate_box: StyleBoxFlat
var _cleared_box: StyleBoxFlat
var _age := 0.0
var _radius := Course.START_RADIUS
var _blend := 1.0
var _home := true
var _burst := 0.0
var _popped := false
var _spark := 0.0
var _spark_position := Vector2.ZERO


func set_look(theme_id: String) -> void:
	_palette = Style.PALETTES[theme_id]
	_sticker = theme_id == Preferences.STICKER
	if not _balloons.has(theme_id):
		_balloons[theme_id] = _paint_balloon()
	_balloon = _balloons[theme_id]
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([_palette.sky, _palette.horizon])
	_background = GradientTexture2D.new()
	_background.width = 2
	_background.height = 256
	_background.fill_from = Vector2.ZERO
	_background.fill_to = Vector2.DOWN
	_background.gradient = gradient
	_gate_box = _gate_style(_palette.gate)
	_cleared_box = _gate_style(_palette.cleared)
	if _dots == null and _sticker:
		var dots := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
		for y in range(2, 6):
			for x in range(2, 6):
				var distance := Vector2(x, y).distance_to(Vector2(3.5, 3.5))
				dots.set_pixel(x, y, Color(0.18, 0.32, 0.10, clampf(2.1 - distance, 0.0, 1.0) * 0.23))
		_dots = ImageTexture.create_from_image(dots)
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	queue_redraw()


func update_frame(radius: float, blend: float, home: bool, popped: bool, burst: float, delta: float) -> void:
	_radius = radius
	_blend = blend
	_home = home
	_popped = popped
	_burst = burst
	_age = fmod(_age + delta, 120.0)
	_spark = maxf(0.0, _spark - delta * 2.8)
	queue_redraw()


func sparkle(at: Vector2) -> void:
	_spark_position = at
	_spark = 1.0


func clear_sparkle() -> void:
	_spark = 0.0


func gate_y(gate: Course.Gate) -> float:
	return lerpf(gate.previous_y, gate.y, _blend)


func _draw() -> void:
	if _background == null:
		return
	draw_texture_rect(_background, Rect2(Vector2.ZERO, BOARD), false)
	if _sticker:
		_draw_sticker_field()
	else:
		_draw_cloud_field()
	if _home:
		_draw_hero()
	else:
		_draw_course()


func _draw_sticker_field() -> void:
	draw_texture_rect(_dots, Rect2(0, 0, 60, BOARD.y), true)
	draw_texture_rect(_dots, Rect2(300, 0, 60, BOARD.y), true)
	draw_set_transform(Vector2(85, -26), -0.16)
	draw_rect(Rect2(0, 0, 201, 720), Color(_palette.track, 0.45))
	draw_set_transform(Vector2.ZERO)


func _draw_cloud_field() -> void:
	var drift := sin(_age * 0.34) * 14.0
	_draw_cloud(Vector2(11 + drift, 182), 1.1, 0.59)
	_draw_cloud(Vector2(331 - drift * 0.7, 283), 1.22, 0.53)
	_draw_cloud(Vector2(31 + drift * 0.6, 490), 0.84, 0.55)
	_draw_cloud(Vector2(336 + drift, 551), 1.35, 0.49)


func _draw_cloud(center: Vector2, scale_value: float, opacity: float) -> void:
	var color := Color(_palette.panel, opacity)
	draw_circle(center + Vector2(-25, 2) * scale_value, 19 * scale_value, color)
	draw_circle(center + Vector2(10, 2) * scale_value, 23 * scale_value, color)
	draw_circle(center + Vector2(33, 8) * scale_value, 16 * scale_value, color)
	draw_circle(center + Vector2(-4, -15) * scale_value, 24 * scale_value, color)


func _draw_hero() -> void:
	var center := Vector2(180, 175)
	draw_circle(center, 106.0, Color(_palette.panel, 0.37), true, -1.0, true)
	var lift := sin(_age * (2.45 if _sticker else 1.7)) * (5.0 if _sticker else 7.0)
	_draw_balloon(center + Vector2(0, lift), 68.0, sin(_age * 1.6) * 0.08)
	_draw_coin(Vector2(83, 201), 12.0)
	_draw_coin(Vector2(278, 141), 10.0)
	_draw_star(Vector2(88, 118), 10.0, _palette.panel)
	_draw_star(Vector2(272, 220), 8.0, _palette.panel)


func _draw_course() -> void:
	var next_gate: Course.Gate
	for gate in gates:
		var y := gate_y(gate)
		if not gate.passed and next_gate == null:
			next_gate = gate
		if y > -Course.WALL_HALF_HEIGHT and y < BOARD.y + Course.WALL_HALF_HEIGHT:
			_draw_gate(gate, y, gate == next_gate)
		if not gate.passed:
			for coin in gate.coins:
				var position_of_coin := coin.position_on(PLAYER.x, y)
				if not coin.collected and position_of_coin.y > -Course.COIN_RADIUS and position_of_coin.y < BOARD.y + Course.COIN_RADIUS:
					_draw_coin(position_of_coin, Course.COIN_RADIUS)

	if _popped:
		if _burst > 0.0:
			_draw_balloon_pop(1.0 - _burst)
	else:
		_draw_balloon(PLAYER, _radius, 0.0)
	if _spark > 0.0:
		_draw_burst(_spark_position, 1.0 - _spark, 7, 30.0, _palette.coin_edge)


func _gate_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = _palette.edge
	style.set_border_width_all(2 if _sticker else 1)
	style.set_corner_radius_all(3 if _sticker else 8)
	style.shadow_color = Color(_palette.shadow, 0.56 if _sticker else 0.31)
	style.shadow_size = 2
	style.shadow_offset = Vector2(0, 3)
	return style


func _draw_gate(gate: Course.Gate, y: float, upcoming: bool) -> void:
	var left := PLAYER.x - gate.half_gap
	var right := PLAYER.x + gate.half_gap
	var wall_top := y - Course.WALL_HALF_HEIGHT
	var wall_height := Course.WALL_HALF_HEIGHT * 2.0
	var style := _cleared_box if gate.passed else _gate_box
	draw_style_box(style, Rect2(-11, wall_top, left + 11, wall_height))
	draw_style_box(style, Rect2(right, wall_top, BOARD.x - right + 11, wall_height))
	if not gate.passed:
		var lip: Color = _palette.gate_lip
		var trim := lip
		if upcoming and not _popped and y < PLAYER.y + Course.WALL_HALF_HEIGHT:
			var closeness := smoothstep(PLAYER.y - 155.0, PLAYER.y - 55.0, y)
			var oversize := smoothstep(0.0, 9.0, _radius - gate.half_gap)
			trim = lip.lerp(_palette.danger, closeness * oversize)
		draw_line(Vector2(left - 4, y - 5), Vector2(left - 4, y + 5), trim, 3.0, true)
		draw_line(Vector2(right + 4, y - 5), Vector2(right + 4, y + 5), trim, 3.0, true)
		if _sticker:
			for x in range(12, int(left) - 13, 17):
				draw_line(Vector2(x, y + 4), Vector2(x + 4, y - 4), lip, 1.5, true)
			for x in range(int(right) + 13, int(BOARD.x), 17):
				draw_line(Vector2(x, y + 4), Vector2(x + 4, y - 4), lip, 1.5, true)


func _draw_coin(center: Vector2, radius: float) -> void:
	draw_circle(center + Vector2(0, 2), radius + 1.0, _palette.coin_edge, true, -1.0, true)
	draw_circle(center, radius, _palette.coin, true, -1.0, true)
	draw_arc(center, radius * 0.64, 0.0, TAU, 18, _palette.coin_edge, 1.0, true)
	_draw_star(center, radius * 0.36, Color(_palette.coin_edge, 0.78))


func _draw_star(center: Vector2, size: float, color: Color) -> void:
	draw_line(center - Vector2(size, 0), center + Vector2(size, 0), color, 1.7, true)
	draw_line(center - Vector2(0, size), center + Vector2(0, size), color, 1.7, true)


func _draw_balloon(center: Vector2, radius: float, rotation: float) -> void:
	draw_set_transform(center, rotation)
	var knot := Vector2(0, radius - 1.0)
	var width := 1.7 if _sticker else 1.25
	draw_line(knot, knot + Vector2(6, 15), _palette.edge, width, true)
	draw_line(knot + Vector2(6, 15), knot + Vector2(1, 32), _palette.edge, width, true)
	draw_circle(knot + Vector2(0, 2.0), 3.5, _palette.shade, true, -1.0, true)
	var box := Rect2(Vector2(-radius, -radius), Vector2(radius, radius) * 2.0)
	draw_texture_rect(_balloon, box, false)
	draw_set_transform(Vector2.ZERO)


func _draw_balloon_pop(progress: float) -> void:
	const SNAP := 0.09
	if progress < SNAP:
		var recoil := progress / SNAP
		_draw_balloon(PLAYER + Vector2(0, recoil * 3.0), _radius * lerpf(1.0, 0.86, recoil), recoil * 0.13)
		return

	var time := (progress - SNAP) / (1.0 - SNAP)
	var travel := 1.0 - pow(1.0 - time, 2.6)
	var opacity := 1.0 - smoothstep(0.72, 1.0, time)
	var size := clampf(_radius / 57.0, 0.55, 1.24)
	var body: Color = _palette.balloon
	for index in range(11):
		var angle := TAU * index / 11.0 + sin(float(index) * 3.0) * 0.17
		var direction := Vector2.from_angle(angle)
		var piece_size := size * (0.48 + float(index % 4) * 0.15)
		var release_distance := _radius * 0.70 + (47.0 + float(index % 5) * 11.0) * travel
		var position_of_piece := PLAYER + direction * release_distance + Vector2(0, 47.0 * time * time)
		var spin := (1.0 if index % 2 == 0 else -1.0) * time * (2.5 + index % 5)
		var curl := lerpf(1.0, 0.36, smoothstep(0.0, 0.74, time))
		draw_set_transform(position_of_piece, angle + PI * 0.5 + spin, Vector2(piece_size * curl, piece_size))
		var outside := body.lerp(_palette.shade, 0.18 + float(index % 4) * 0.18)
		draw_colored_polygon(_latex_edge, Color(outside, opacity))
		draw_polyline(_latex_fold, Color(_palette.shine, opacity * 0.72), 1.2, true)

	# The heavier knot and attached string drop beneath the torn pieces.
	var knot := PLAYER + Vector2(3.0 * travel, _radius * 0.82 + 22.0 * travel + 32.0 * time * time)
	draw_set_transform(knot, time * 0.95)
	draw_circle(Vector2.ZERO, 3.6 * size, Color(_palette.shade, opacity), true, -1.0, true)
	var string_color := Color(_palette.edge, opacity * 0.74)
	draw_line(Vector2.ZERO, Vector2(6, 11), string_color, 1.25, true)
	draw_line(Vector2(6, 11), Vector2(1, 24), string_color, 1.25, true)
	draw_set_transform(Vector2.ZERO)


func _draw_burst(center: Vector2, progress: float, rays: int, reach: float, color: Color) -> void:
	var distance := lerpf(10.0, reach, 1.0 - pow(1.0 - progress, 2.0))
	var fade := 1.0 - progress
	for index in range(rays):
		var axis := Vector2.from_angle(TAU * float(index) / rays + 0.11)
		var point := center + axis * (distance + float(index % 3) * 5.0)
		if _sticker:
			draw_line(point, point + axis * (4.0 + 9.0 * fade), Color(color, fade), 2.5, true)
		else:
			draw_circle(point, 1.0 + 3.5 * fade, Color(color, fade), true, -1.0, true)


func _paint_balloon() -> ImageTexture:
	var size := BALLOON_TEXTURE_SIZE
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var light: Color = _palette.shine
	var body: Color = _palette.balloon
	var shade: Color = _palette.shade
	var edge: Color = _palette.edge
	for y in range(size):
		for x in range(size):
			var point := Vector2(x + 0.5, y + 0.5) * (2.0 / size) - Vector2.ONE
			var radius := point.length()
			if radius > 1.0:
				continue
			var light_distance := point.distance_to(Vector2(-0.38, -0.44))
			var color := light.lerp(body, smoothstep(0.0, 0.84, light_distance))
			color = color.lerp(shade, smoothstep(0.60, 1.64, light_distance) * 0.91)
			var reflection := (point - Vector2(-0.32, -0.44)).rotated(0.54) / Vector2(0.20, 0.11)
			color = color.lerp(Color.WHITE, (1.0 - smoothstep(0.48, 1.18, reflection.length())) * 0.72)
			if _sticker:
				color = color.lerp(edge, smoothstep(0.946, 0.969, radius) * 0.94)
			color.a = clampf((1.0 - radius) * size * 0.50, 0.0, 1.0)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)
