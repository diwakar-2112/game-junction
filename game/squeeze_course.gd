extends RefCounted

class Coin:
	var offset: float
	var lead: float
	var sway: float
	var phase: float
	var collected := false

	func _init(lane_offset: float, distance: float, drift: float, drift_phase: float) -> void:
		offset = lane_offset
		lead = distance
		sway = drift
		phase = drift_phase

	func position_on(center_x: float, wall_y: float) -> Vector2:
		var coin_y := wall_y + lead
		return Vector2(center_x + offset + sin(coin_y * 0.023 + phase) * sway, coin_y)

class Gate:
	var y := 0.0
	var previous_y := 0.0
	var half_gap: float
	var spacing: float
	var coins: Array[Coin] = []
	var passed := false
	var tightness := 0.0

	func _init(opening: float, distance: float) -> void:
		half_gap = opening
		spacing = distance

	func place(at_y: float) -> void:
		y = at_y
		previous_y = y

const START_RADIUS := 25.0
const MIN_RADIUS := 12.0
const MAX_RADIUS := 74.0
const GROW_SPEED := 94.0
const SHRINK_SPEED := 112.0
const RADIUS_ACCELERATION := 2600.0
const START_SPEED := 126.0
const MAX_SPEED := 198.0
const SPEED_ACCELERATION := 24.0
const WALL_HALF_HEIGHT := 8.0
const COIN_RADIUS := 11.0
const STAGE_NAMES := ["Warm-up", "Flow", "Precision", "Fast lane"]

# Half gap, base spacing from the previous wall, and the nominal coin lane.
const OPENING := [Vector3(69, 250, 40), Vector3(65, 246, 47), Vector3(56, 246, 54), Vector3(52, 236, 49)]
const OPENING_COIN_COUNTS := [1, 2, 3, 1]
const FLOW := [Vector3(63, 232, 59), Vector3(55, 235, 50), Vector3(58, 232, 46), Vector3(52, 228, 53)]
const PRECISION := [Vector3(59, 230, 61), Vector3(49, 224, 55), Vector3(54, 228, 47), Vector3(46, 224, 57)]
const FAST := [Vector3(56, 222, 64), Vector3(49, 219, 58), Vector3(51, 222, 46), Vector3(42, 217, 55), Vector3(53, 226, 62)]

var _random := RandomNumberGenerator.new()
var _wall_index := 0
var _previous_gap := MAX_RADIUS
var _bag: Array[Vector3] = []
var _bag_stage := -1
var _last_pattern := Vector3.ZERO
var _previous_count := 0


func _init() -> void:
	_random.randomize()


func reset() -> void:
	_wall_index = 0
	_previous_gap = MAX_RADIUS
	_bag.clear()
	_bag_stage = -1
	_last_pattern = Vector3.ZERO
	_previous_count = 0


static func stage_for_wall(wall: int) -> int:
	if wall <= 4:
		return 0
	if wall <= 10:
		return 1
	if wall <= 20:
		return 2
	return 3


static func target_speed(walls_cleared: int) -> float:
	if walls_cleared <= 4:
		return START_SPEED + walls_cleared * 1.5
	return minf(132.0 + (walls_cleared - 4) * 3.25, MAX_SPEED)


func next_gate() -> Gate:
	var stage := stage_for_wall(_wall_index + 1)
	var pattern := _next_pattern(stage)
	var gate := Gate.new(pattern.x, pattern.y)
	_add_coin_group(gate, pattern.z)
	_previous_gap = gate.half_gap
	_wall_index += 1
	return gate


func _add_coin_group(gate: Gate, lane: float) -> void:
	var count: int = OPENING_COIN_COUNTS[_wall_index] if _wall_index < 4 else (_previous_count + _random.randi_range(0, 1)) % 3 + 1
	_previous_count = count
	var side := -1.0 if _random.randf() < 0.5 else 1.0
	var zigzag := _random.randf() < 0.5
	var speed := target_speed(_wall_index)
	var shrink_time := (MAX_RADIUS - gate.half_gap + 2.0) / SHRINK_SPEED + SHRINK_SPEED / RADIUS_ACCELERATION
	# Even the last coin of a group leaves a full release window.
	var lead := maxf(108.0, speed * (shrink_time + 0.12) + gate.half_gap + WALL_HALF_HEIGHT + 4.0)
	for index in range(count):
		var offset := clampf(lane + _random.randf_range(-12.0, 10.0), 32.0, 71.0)
		var sway := _random.randf_range(3.0, 7.0)
		gate.coins.append(Coin.new(side * offset, lead, sway, _random.randf_range(0.0, TAU)))
		# Check the outer edge of the moving lane when budgeting room to grow.
		var reach := offset + sway - COIN_RADIUS + 3.0
		var growth_time := maxf(0.0, reach - (_previous_gap - 3.0)) / GROW_SPEED + GROW_SPEED / RADIUS_ACCELERATION
		gate.spacing = maxf(gate.spacing, lead + _previous_gap + WALL_HALF_HEIGHT + speed * growth_time + 11.0)
		if index + 1 < count:
			lead += _random.randf_range(29.0, 40.0)
			if zigzag:
				side = -side


func _next_pattern(stage: int) -> Vector3:
	if stage == 0:
		return OPENING[_wall_index]
	if _bag.is_empty() or stage != _bag_stage:
		_refill(stage)
	_last_pattern = _bag.pop_back()
	return _last_pattern


func _refill(stage: int) -> void:
	_bag_stage = stage
	var pools := [FLOW, PRECISION, FAST]
	_bag.assign(pools[stage - 1])
	for index in range(_bag.size() - 1, 0, -1):
		var pick := _random.randi_range(0, index)
		var pattern := _bag[index]
		_bag[index] = _bag[pick]
		_bag[pick] = pattern
	if _bag.back() == _last_pattern:
		var first := _bag[0]
		_bag[0] = _last_pattern
		_bag[_bag.size() - 1] = first
