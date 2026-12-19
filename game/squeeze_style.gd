extends RefCounted

const PALETTES := {
	"sticker": {
		"sky": Color("#eef7bc"), "horizon": Color("#b8d77e"),
		"ink": Color("#26351e"), "muted": Color("#445c38"), "panel": Color("#fff9dd"),
		"edge": Color("#364b29"), "action": Color("#ffca56"), "action_ink": Color("#292f18"),
		"secondary": Color("#e4efb5"), "track": Color("#faffd4"),
		"gate": Color("#4d6e3c"), "gate_lip": Color("#86a75a"), "cleared": Color("#809960"),
		"shine": Color("#ffe1ae"), "balloon": Color("#f77650"), "shade": Color("#a5332a"),
		"safe": Color("#315c31"), "danger": Color("#ab3229"), "coin": Color("#ffcf55"),
		"coin_edge": Color("#785019"), "shadow": Color("#5d743b"),
	},
	"cloud": {
		"sky": Color("#86bde8"), "horizon": Color("#e7f7f8"),
		"ink": Color("#234457"), "muted": Color("#486475"), "panel": Color("#f6fcff"),
		"edge": Color("#82aec7"), "action": Color("#247496"), "action_ink": Color("#ffffff"),
		"secondary": Color("#eaf6fb"), "track": Color("#f2fbff"),
		"gate": Color("#ecf8fc"), "gate_lip": Color("#7cabc6"), "cleared": Color("#a9ccd9"),
		"shine": Color("#fff9cc"), "balloon": Color("#ffc555"), "shade": Color("#cb742c"),
		"safe": Color("#2f7092"), "danger": Color("#a7353d"), "coin": Color("#ffe18a"),
		"coin_edge": Color("#89602d"), "shadow": Color("#628dac"),
	},
}


static func make_theme(palette: Dictionary, sticker: bool) -> Theme:
	var theme := Theme.new()
	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 1.05 if sticker else 0.6
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", palette.ink)
	for variation in ["Title", "Metric", "AccentLabel"]:
		theme.set_type_variation(variation, "Label")
		theme.set_font("font", variation, bold)
	theme.set_font_size("font_size", "Title", 31)
	theme.set_font_size("font_size", "Metric", 29)
	theme.set_font_size("font_size", "AccentLabel", 13)
	theme.set_type_variation("Caption", "Label")
	theme.set_color("font_color", "Caption", palette.muted)
	theme.set_font_size("font_size", "Caption", 14)
	var corners := 12 if sticker else 24
	var outline := 2 if sticker else 1
	var shadow := Color(palette.edge, 0.73) if sticker else Color(palette.shadow, 0.19)
	theme.set_stylebox("panel", "PanelContainer", _box(palette.panel, palette.edge, shadow, corners, outline))
	theme.set_type_variation("PrimaryButton", "Button")
	theme.set_type_variation("CompactButton", "Button")
	for button_type in ["Button", "PrimaryButton", "CompactButton"]:
		var primary: bool = button_type == "PrimaryButton"
		var fill: Color = palette.action if primary else palette.secondary
		var text_color: Color = palette.action_ink if primary else palette.ink
		var radius := 9 if sticker else 19
		theme.set_font("font", button_type, bold)
		theme.set_color("font_color", button_type, text_color)
		theme.set_color("font_hover_color", button_type, text_color)
		theme.set_color("font_pressed_color", button_type, palette.action_ink)
		theme.set_color("font_hover_pressed_color", button_type, palette.action_ink)
		theme.set_stylebox("normal", button_type, _box(fill, palette.edge, shadow, radius, outline))
		theme.set_stylebox("hover", button_type, _box(fill.lightened(0.08), palette.edge, shadow, radius, outline))
		theme.set_stylebox("pressed", button_type, _box(palette.action, palette.edge, Color.TRANSPARENT, radius, outline))
		var focus := _box(Color.TRANSPARENT, palette.safe, Color.TRANSPARENT, radius, 2)
		focus.set_expand_margin_all(3)
		theme.set_stylebox("focus", button_type, focus)
	theme.set_font_size("font_size", "PrimaryButton", 18)
	theme.set_font_size("font_size", "CompactButton", 14)
	theme.set_stylebox("slider", "HSlider", _slider_track(palette.secondary))
	theme.set_stylebox("grabber_area", "HSlider", _slider_track(palette.safe))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _slider_track(palette.safe.lightened(0.10)))
	theme.set_icon("grabber", "HSlider", _slider_thumb(palette.action, palette.edge))
	theme.set_icon("grabber_highlight", "HSlider", _slider_thumb(palette.action.lightened(0.10), palette.edge))
	return theme


static func _slider_track(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


static func _slider_thumb(fill: Color, rim: Color) -> ImageTexture:
	var thumb := Image.create_empty(23, 23, false, Image.FORMAT_RGBA8)
	var center := Vector2(11, 11)
	for y in range(thumb.get_height()):
		for x in range(thumb.get_width()):
			var distance := Vector2(x, y).distance_to(center)
			var color := fill.lerp(rim, smoothstep(8.0, 9.5, distance))
			color.a = 1.0 - smoothstep(10.0, 11.5, distance)
			thumb.set_pixel(x, y, color)
	return ImageTexture.create_from_image(thumb)


static func _box(fill: Color, edge: Color, shadow: Color, radius: int, outline: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(outline)
	style.set_corner_radius_all(radius)
	style.shadow_color = shadow
	style.shadow_size = 3 if shadow.a > 0.0 else 0
	style.shadow_offset = Vector2(2, 3)
	style.content_margin_left = 13
	style.content_margin_right = 13
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style
