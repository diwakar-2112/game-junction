extends Node2D

const Course = preload("res://squeeze_course.gd")
const Preferences = preload("res://squeeze_preferences.gd")
const Style = preload("res://squeeze_style.gd")
const Art = preload("res://squeeze_art.gd")
const UI = preload("res://squeeze_ui.gd")
const Sound = preload("res://squeeze_sound.gd")
const POP_DURATION := 0.34
const HINT_SECONDS := 5.0
const HINT_FADE_SECONDS := 0.50

enum State { HOME, RUNNING, PAUSED, SETTINGS, POPPED }

@onready var _art: Art = $Art
@onready var _ui: UI = $HUD/Interface
@onready var _sound: Sound = $Sound

var _state := State.HOME
var _settings_return := State.HOME
var _preferences := Preferences.new()
var _course := Course.new()
var _music_save_timer := Timer.new()
var _gates: Array[Course.Gate] = []
var _radius := Course.START_RADIUS
var _previous_radius := Course.START_RADIUS
var _radius_velocity := 0.0
var _speed := Course.START_SPEED
var _score := 0
var _walls_cleared := 0
var _pointer_held := false
var _space_held := false
var _pop_left := 0.0
var _hint_time := 0.0


func _ready() -> void:
	get_tree().quit_on_go_back = false
	_preferences.load_settings()
	_music_save_timer.one_shot = true
	_music_save_timer.wait_time = 0.25
	add_child(_music_save_timer)
	_music_save_timer.timeout.connect(_save_preferences)
	_art.gates = _gates
	_ui.action_requested.connect(_handle_action)
	_ui.theme_requested.connect(_choose_theme)
	_ui.music_volume_changed.connect(_set_music_volume)
	_apply_theme()
	_show_home(false)


func _apply_theme() -> void:
	_art.set_look(_preferences.theme_id)
	_ui.apply_look(_preferences.theme_id)
	_sound.music_volume = _preferences.music_volume
	_sound.effects_enabled = _preferences.effects_enabled
	_refresh_audio_settings()


func _show_home(animate: bool = true) -> void:
	_state = State.HOME
	_clear_input()
	_ui.clear_feedback()
	_ui.update_best(_preferences.best)
	_ui.show_view(UI.View.HOME, animate)
	_art.update_frame(_radius, 1.0, true, false, 0.0, 0.0)


func _start_run() -> void:
	_state = State.RUNNING
	_score = 0
	_walls_cleared = 0
	_radius = Course.START_RADIUS
	_previous_radius = _radius
	_radius_velocity = 0.0
	_speed = Course.START_SPEED
	_pop_left = 0.0
	_hint_time = 0.0
	_clear_input()
	_course.reset()
	_gates.clear()
	var first := _course.next_gate()
	first.place(185.0)
	_gates.append(first)
	_append_gate()
	_art.clear_sparkle()
	_ui.clear_feedback()
	_ui.show_view(UI.View.RUN)
	_refresh_scoreboard()
	_ui.set_hint_opacity(1.0)
	_refresh_hint()


func _input(event: InputEvent) -> void:
	if _state != State.RUNNING:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_pointer_held = false
		_refresh_hint()
	elif event is InputEventKey and event.physical_keycode == KEY_SPACE and not event.pressed:
		_space_held = false
		_refresh_hint()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_handle_back()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_SPACE:
			match _state:
				State.HOME, State.POPPED:
					_handle_action(&"play")
				State.PAUSED:
					_handle_action(&"resume")
				State.RUNNING:
					_space_held = true
					_refresh_hint()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _state == State.RUNNING:
			_pointer_held = true
			_refresh_hint()
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_pending_music()
		if _state == State.RUNNING:
			_pause()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_pending_music()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _state == State.HOME:
			get_tree().quit()
		else:
			_handle_back()


func _handle_back() -> void:
	match _state:
		State.RUNNING: _pause()
		State.PAUSED: _resume()
		State.SETTINGS: _close_settings()
		State.POPPED: _show_home()


func _handle_action(action: StringName) -> void:
	match action:
		&"play":
			_sound.play(Sound.Cue.TAP)
			_start_run()
		&"pause":
			if _state == State.RUNNING:
				_sound.play(Sound.Cue.TAP)
				_pause()
		&"resume":
			if _state == State.PAUSED:
				_sound.play(Sound.Cue.TAP)
				_resume()
		&"settings":
			if _state == State.HOME or _state == State.PAUSED:
				_sound.play(Sound.Cue.TAP)
				_settings_return = _state
				_state = State.SETTINGS
				_ui.show_view(UI.View.SETTINGS)
		&"done":
			if _state == State.SETTINGS:
				_sound.play(Sound.Cue.TAP)
				_close_settings()
		&"home":
			_sound.play(Sound.Cue.TAP)
			_show_home()
		&"effects":
			_preferences.effects_enabled = not _preferences.effects_enabled
			_sound.effects_enabled = _preferences.effects_enabled
			_sound.play(Sound.Cue.TAP)
			_save_preferences()
			_refresh_audio_settings()
		&"haptics":
			_preferences.haptics_enabled = not _preferences.haptics_enabled
			_tactile(16, 0.42)
			_save_preferences()
			_refresh_audio_settings()


func _choose_theme(theme_id: String) -> void:
	if not Style.PALETTES.has(theme_id):
		return
	_preferences.theme_id = theme_id
	_save_preferences()
	_apply_theme()
	_sound.play(Sound.Cue.TAP)


func _set_music_volume(volume: float) -> void:
	_preferences.music_volume = volume
	_sound.music_volume = volume
	_music_save_timer.start()


func _refresh_audio_settings() -> void:
	_ui.update_settings(_preferences.music_volume, _preferences.effects_enabled, _preferences.haptics_enabled)


func _save_preferences() -> void:
	_music_save_timer.stop()
	_preferences.save_settings()


func _save_pending_music() -> void:
	if not _music_save_timer.is_stopped():
		_save_preferences()


func _pause() -> void:
	_state = State.PAUSED
	_clear_input()
	_refresh_hint()
	_ui.clear_feedback()
	_ui.show_view(UI.View.PAUSE)
	_art.update_frame(_radius, 1.0, false, false, 0.0, 0.0)


func _resume() -> void:
	_state = State.RUNNING
	_ui.show_view(UI.View.RUN)
	_refresh_hint()
	_previous_radius = _radius
	for gate in _gates:
		gate.previous_y = gate.y


func _close_settings() -> void:
	_save_pending_music()
	if _settings_return == State.PAUSED:
		_pause()
	else:
		_show_home()


func _clear_input() -> void:
	_pointer_held = false
	_space_held = false
	_radius_velocity = 0.0


func _physics_process(delta: float) -> void:
	if _state != State.RUNNING:
		return
	_previous_radius = _radius
	_update_radius(delta)
	_speed = move_toward(_speed, Course.target_speed(_walls_cleared), Course.SPEED_ACCELERATION * delta)
	_move_course(_speed * delta)
	var hint_end := HINT_SECONDS + HINT_FADE_SECONDS
	if _hint_time < hint_end:
		_hint_time = minf(_hint_time + delta, hint_end)
		_ui.set_hint_opacity(1.0 - smoothstep(HINT_SECONDS, hint_end, _hint_time))


func _update_radius(delta: float) -> void:
	var growing := _pointer_held or _space_held
	var bound := Course.MAX_RADIUS if growing else Course.MIN_RADIUS
	var rate := Course.GROW_SPEED if growing else Course.SHRINK_SPEED
	var braking_rate := sqrt(2.0 * Course.RADIUS_ACCELERATION * absf(bound - _radius))
	var target := minf(rate, braking_rate) * (1.0 if growing else -1.0)
	if _radius_velocity * target < 0.0:
		_radius_velocity = 0.0
	_radius_velocity = move_toward(_radius_velocity, target, Course.RADIUS_ACCELERATION * delta)
	_radius = clampf(_radius + _radius_velocity * delta, Course.MIN_RADIUS, Course.MAX_RADIUS)
	if is_equal_approx(_radius, bound):
		_radius_velocity = 0.0


func _process(delta: float) -> void:
	match _state:
		State.RUNNING:
			var blend := Engine.get_physics_interpolation_fraction()
			_art.update_frame(lerpf(_previous_radius, _radius, blend), blend, false, false, 0.0, delta)
		State.HOME, State.SETTINGS:
			if _state == State.HOME or _settings_return == State.HOME:
				_art.update_frame(_radius, 1.0, true, false, 0.0, delta)
		State.POPPED:
			if _pop_left > 0.0:
				_pop_left = maxf(0.0, _pop_left - delta)
				_art.update_frame(_radius, 1.0, false, true, _pop_left / POP_DURATION, delta)
				if _pop_left == 0.0:
					_ui.show_view(UI.View.RESULTS)


func _append_gate() -> void:
	var gate := _course.next_gate()
	gate.place(_gates.back().y - gate.spacing)
	_gates.append(gate)


func _move_course(distance: float) -> void:
	for gate in _gates:
		gate.previous_y = gate.y
		gate.y += distance
	for gate in _gates:
		if gate.passed:
			continue
		if _collides(gate):
			_pop_balloon()
			return
		_collect_coins(gate)
		if gate.y - Course.WALL_HALF_HEIGHT >= Art.PLAYER.y + _radius:
			_clear_gate(gate)
	if _gates.front().y > Art.BOARD.y + 32.0:
		_gates.pop_front()
	if _gates.back().y >= 0.0:
		_append_gate()


func _collides(gate: Course.Gate) -> bool:
	var center_y := Art.PLAYER.y
	var vertical_gap := maxf(absf(gate.y - center_y) - Course.WALL_HALF_HEIGHT, 0.0)
	if _radius * _radius > gate.half_gap * gate.half_gap + vertical_gap * vertical_gap:
		return true
	if gate.previous_y < center_y and gate.y >= center_y:
		var crossing := inverse_lerp(gate.previous_y, gate.y, center_y)
		var crossing_radius := lerpf(_previous_radius, _radius, crossing)
		gate.tightness = crossing_radius / gate.half_gap
		return crossing_radius > gate.half_gap
	return false


func _collect_coins(gate: Course.Gate) -> void:
	var reach := _radius + Course.COIN_RADIUS
	var collected := 0
	var last_position := Vector2.ZERO
	for coin in gate.coins:
		if coin.collected:
			continue
		var position_of_coin := coin.position_on(Art.PLAYER.x, gate.y)
		if Art.PLAYER.distance_squared_to(position_of_coin) <= reach * reach:
			coin.collected = true
			collected += 1
			last_position = position_of_coin
	if collected == 0:
		return
	_score += collected
	_refresh_scoreboard()
	_show_feedback("+%d" % collected, "coin_edge")
	_art.sparkle(last_position)
	_sound.play(Sound.Cue.COIN)
	_tactile(15, 0.38)


func _clear_gate(gate: Course.Gate) -> void:
	gate.passed = true
	_walls_cleared += 1
	_refresh_scoreboard()
	_refresh_hint()
	if gate.tightness >= 0.85:
		_show_feedback("Close squeeze", "safe")
		_art.sparkle(Art.PLAYER - Vector2(0, _radius))
		_sound.play(Sound.Cue.CLOSE)
		_tactile(25, 0.46)
	else:
		_sound.play(Sound.Cue.CLEAR)


func _pop_balloon() -> void:
	_state = State.POPPED
	_clear_input()
	_pop_left = POP_DURATION
	var record := _score > _preferences.best
	if record:
		_preferences.best = _score
		_preferences.save_settings()
	_ui.clear_feedback()
	_ui.update_result(_score, _preferences.best, record)
	_sound.play(Sound.Cue.POP)
	_tactile(49, 0.60)


func _show_feedback(message: String, color_name: String) -> void:
	var palette: Dictionary = Style.PALETTES[_preferences.theme_id]
	_ui.show_feedback(message, palette[color_name])


func _tactile(duration_ms: int, amplitude: float) -> void:
	if _preferences.haptics_enabled and OS.has_feature("android"):
		Input.vibrate_handheld(duration_ms, amplitude)


func _refresh_scoreboard() -> void:
	var stage := Course.stage_for_wall(_walls_cleared + 1)
	_ui.update_run(_score, Course.STAGE_NAMES[stage])


func _refresh_hint() -> void:
	if _hint_time >= HINT_SECONDS + HINT_FADE_SECONDS:
		return
	var held := _pointer_held or _space_held
	var hint := "Aim for a close squeeze."
	match _walls_cleared:
		0: hint = "Grow for coins. Shrink for walls."
		1: hint = "Grow to reach the coin."
		2: hint = "Leave room to shrink after a coin."
		3: hint = "Release early for a tighter opening."
	_ui.update_hint("Release to shrink" if held else "Hold to inflate", hint)
