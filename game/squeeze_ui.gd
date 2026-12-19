extends Control

signal action_requested(action: StringName)
signal theme_requested(theme_id: String)
signal music_volume_changed(volume: float)

enum View { HOME, RUN, PAUSE, SETTINGS, RESULTS }

const Style = preload("res://squeeze_style.gd")
const Preferences = preload("res://squeeze_preferences.gd")

var _home: Control
var _hud: Control
var _shade: ColorRect
var _pause: PanelContainer
var _settings: PanelContainer
var _results: PanelContainer
var _best: Label
var _theme_name: Label
var _score: Label
var _stage: Label
var _hint_panel: PanelContainer
var _prompt: Label
var _hint: Label
var _feedback: Label
var _result_score: Label
var _result_detail: Label
var _music_slider: HSlider
var _music_percent: Label
var _effects_button: Button
var _haptics_button: Button
var _sticker_button: Button
var _cloud_button: Button
var _view_tween: Tween
var _feedback_tween: Tween
var _score_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_home()
	_build_hud()
	_shade = ColorRect.new()
	_shade.color = Color(0.10, 0.15, 0.20, 0.39)
	_shade.size = Vector2(360, 640)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_shade)
	_build_pause()
	_build_settings()
	_build_results()
	show_view(View.HOME, false)


func apply_look(theme_id: String) -> void:
	var sticker := theme_id == Preferences.STICKER
	var colors: Dictionary = Style.PALETTES[theme_id]
	theme = Style.make_theme(colors, sticker)
	_theme_name.text = "Sticker Jam" if sticker else "Cloud Nine"
	_sticker_button.set_pressed_no_signal(sticker)
	_cloud_button.set_pressed_no_signal(not sticker)


func update_settings(music_volume: float, effects_enabled: bool, haptics_enabled: bool) -> void:
	_music_slider.set_value_no_signal(roundi(music_volume * 100.0))
	_show_music_percent(_music_slider.value)
	_effects_button.text = "Sound effects  %s" % ("On" if effects_enabled else "Off")
	_haptics_button.text = "Haptics  %s" % ("On" if haptics_enabled else "Off")


func show_view(view: View, animate: bool = true) -> void:
	if _view_tween != null:
		_view_tween.kill()
	_home.visible = view == View.HOME
	_hud.visible = view == View.RUN or view == View.PAUSE
	_pause.visible = view == View.PAUSE
	_settings.visible = view == View.SETTINGS
	_results.visible = view == View.RESULTS
	_shade.visible = _pause.visible or _settings.visible or _results.visible
	var panel: Control
	match view:
		View.HOME: panel = _home
		View.PAUSE: panel = _pause
		View.SETTINGS: panel = _settings
		View.RESULTS: panel = _results
		_: panel = _hud
	panel.modulate.a = 1.0
	if animate and view != View.RUN:
		panel.modulate.a = 0.0
		_view_tween = create_tween()
		_view_tween.tween_property(panel, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)


func update_run(score: int, stage_name: String) -> void:
	var previous := _score.text.to_int()
	if score != previous:
		_score.text = str(score)
		if _score_tween != null:
			_score_tween.kill()
		_score.scale = Vector2.ONE
		if score > previous:
			_score.pivot_offset = _score.size * 0.5
			_score.scale = Vector2.ONE * 1.07
			_score_tween = create_tween()
			_score_tween.tween_property(_score, "scale", Vector2.ONE, 0.23).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_stage.text = stage_name


func update_hint(prompt: String, context: String) -> void:
	_prompt.text = prompt
	_hint.text = context


func set_hint_opacity(opacity: float) -> void:
	_hint_panel.modulate.a = opacity
	_hint_panel.visible = opacity > 0.0


func update_best(best: int) -> void:
	_best.text = "Best  %d" % best


func update_result(score: int, best: int, record: bool) -> void:
	_result_score.text = str(score)
	_result_detail.text = "New high score!" if record else "Best score  %d" % best


func clear_feedback() -> void:
	if _feedback_tween != null:
		_feedback_tween.kill()
	_feedback.hide()


func show_feedback(message: String, color: Color) -> void:
	clear_feedback()
	_feedback.text = message
	_feedback.modulate = color
	_feedback.scale = Vector2.ONE * 1.06
	_feedback.show()
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(_feedback, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_feedback_tween.tween_interval(0.36)
	_feedback_tween.tween_property(_feedback, "modulate:a", 0.0, 0.19)
	_feedback_tween.tween_callback(_feedback.hide)


func _build_home() -> void:
	_home = _layer()
	_theme_name = _label("", "Caption")
	_theme_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_home.add_child(_theme_name)
	_place(_theme_name, Rect2(21, 19, 183, 40))
	var settings := _button("Settings", &"settings", "CompactButton")
	_home.add_child(settings)
	_place(settings, Rect2(244, 18, 97, 46))
	var body := _stack(_home, Rect2(31, 302, 298, 287), 10)
	var title := _label("Balloon\nSqueeze", "Title")
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_constant_override("line_spacing", -12)
	body.add_child(title)
	body.add_child(_label("Hold to grow. Release to fit.", "Caption"))
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.custom_minimum_size.y = 7
	body.add_child(spacer)
	body.add_child(_button("Play", &"play", "PrimaryButton"))
	_best = _label("Best  0", "AccentLabel")
	body.add_child(_best)


func _build_hud() -> void:
	_hud = _layer()
	var meter := _panel(_hud, Rect2(112, 18, 136, 75), 0)
	meter.add_child(_label("Score", "Caption"))
	_score = _label("0", "Metric")
	_score.add_theme_font_size_override("font_size", 34)
	meter.add_child(_score)
	var pause := _button("Pause", &"pause", "CompactButton")
	pause.focus_mode = Control.FOCUS_NONE
	_hud.add_child(pause)
	_place(pause, Rect2(267, 28, 77, 45))
	_stage = _label("Warm-up", "AccentLabel")
	_hud.add_child(_stage)
	_place(_stage, Rect2(36, 99, 288, 27))
	_feedback = _label("", "AccentLabel")
	_feedback.add_theme_font_size_override("font_size", 17)
	_feedback.pivot_offset = Vector2(154, 14)
	_feedback.hide()
	_hud.add_child(_feedback)
	_place(_feedback, Rect2(26, 133, 308, 28))
	var footer := _panel(_hud, Rect2(16, 550, 328, 66), 2)
	_hint_panel = footer.get_parent()
	_prompt = _label("Hold to inflate", "AccentLabel")
	_prompt.add_theme_font_size_override("font_size", 19)
	footer.add_child(_prompt)
	_hint = _label("Fit through the wall opening.", "Caption")
	footer.add_child(_hint)


func _build_pause() -> void:
	var body := _panel(self, Rect2(36, 218, 288, 230), 11)
	_pause = body.get_parent()
	body.add_child(_label("Paused", "Title"))
	body.add_child(_button("Resume", &"resume", "PrimaryButton"))
	body.add_child(_button("Settings", &"settings"))
	body.add_child(_button("Home", &"home"))


func _build_settings() -> void:
	var body := _panel(self, Rect2(24, 115, 312, 410), 9)
	_settings = body.get_parent()
	body.add_child(_label("Settings", "Title"))
	body.add_child(_label("Theme", "Caption"))
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 9)
	body.add_child(choices)
	var group := ButtonGroup.new()
	_sticker_button = _theme_choice(choices, group, "Sticker Jam", Preferences.STICKER)
	_cloud_button = _theme_choice(choices, group, "Cloud Nine", Preferences.CLOUD)
	_build_music_control(body)
	_effects_button = _button("Sound effects", &"effects")
	body.add_child(_effects_button)
	_haptics_button = _button("Haptics", &"haptics")
	body.add_child(_haptics_button)
	body.add_child(_button("Done", &"done", "PrimaryButton"))


func _build_music_control(parent: VBoxContainer) -> void:
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 0)
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(controls)
	var labels := HBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_child(labels)
	var title := _label("Music volume", "AccentLabel")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_child(title)
	_music_percent = _label("", "Caption")
	_music_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	labels.add_child(_music_percent)
	_music_slider = HSlider.new()
	_music_slider.min_value = 0
	_music_slider.max_value = 100
	_music_slider.step = 1
	_music_slider.custom_minimum_size.y = 44
	_music_slider.scrollable = false
	_music_slider.tooltip_text = "Background music volume"
	_music_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_music_slider.value_changed.connect(func(value: float) -> void:
		_show_music_percent(value)
		music_volume_changed.emit(value / 100.0))
	controls.add_child(_music_slider)


func _show_music_percent(value: float) -> void:
	_music_percent.text = "%d%%" % roundi(value)


func _theme_choice(parent: HBoxContainer, group: ButtonGroup, text: String, theme_id: String) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.button_group = group
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 47
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(func() -> void: theme_requested.emit(theme_id))
	parent.add_child(button)
	return button


func _build_results() -> void:
	var body := _panel(self, Rect2(28, 164, 304, 312), 8)
	_results = body.get_parent()
	body.add_child(_label("Balloon popped!", "Title"))
	body.add_child(_label("Coins this run", "Caption"))
	_result_score = _label("0", "Metric")
	_result_score.add_theme_font_size_override("font_size", 52)
	body.add_child(_result_score)
	_result_detail = _label("Best score  0", "AccentLabel")
	body.add_child(_result_detail)
	body.add_child(_button("Try again", &"play", "PrimaryButton"))
	body.add_child(_button("Home", &"home"))


func _layer() -> Control:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer


func _panel(parent: Control, area: Rect2, spacing: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	_place(panel, area)
	var body := VBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", spacing)
	panel.add_child(body)
	return body


func _stack(parent: Control, area: Rect2, spacing: int) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", spacing)
	parent.add_child(stack)
	_place(stack, area)
	return stack


func _button(text: String, action: StringName, variation: StringName = &"Button") -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = variation
	button.custom_minimum_size.y = 50 if variation == &"PrimaryButton" else 44
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(func() -> void: action_requested.emit(action))
	return button


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _place(control: Control, area: Rect2) -> void:
	control.position = area.position
	control.size = area.size
