extends RefCounted

const STICKER := "sticker"
const CLOUD := "cloud"
const BEST_KEY := "best_coins"
const DEFAULT_MUSIC_VOLUME := 0.65

var theme_id := STICKER
var music_volume := DEFAULT_MUSIC_VOLUME
var effects_enabled := true
var haptics_enabled := true
var best := 0

var _path: String


func _init(path: String = "") -> void:
	if not path.is_empty():
		_path = path
	elif OS.has_feature("editor"):
		_path = ProjectSettings.globalize_path("res://.godot/balloon_settings.cfg")
	else:
		_path = "user://balloon_settings.cfg"


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(_path) != OK:
		return
	var saved_theme: Variant = config.get_value("preferences", "theme", STICKER)
	theme_id = CLOUD if saved_theme == CLOUD else STICKER
	var saved_sound: Variant = config.get_value("preferences", "sound", true)
	var inherited_sound: bool = saved_sound if saved_sound is bool else true
	var saved_effects: Variant = config.get_value("preferences", "sound_effects", inherited_sound)
	var fallback_volume := DEFAULT_MUSIC_VOLUME if inherited_sound else 0.0
	var saved_volume: Variant = config.get_value("preferences", "music_volume", fallback_volume)
	var saved_haptics: Variant = config.get_value("preferences", "haptics", true)
	effects_enabled = saved_effects if saved_effects is bool else inherited_sound
	music_volume = fallback_volume
	if saved_volume is float or saved_volume is int:
		var volume := float(saved_volume)
		if is_finite(volume):
			music_volume = clampf(volume, 0.0, 1.0)
	haptics_enabled = saved_haptics if saved_haptics is bool else true
	var saved_best: Variant = config.get_value("scores", BEST_KEY, 0)
	best = maxi(saved_best, 0) if saved_best is int else 0


func save_settings() -> void:
	var config := ConfigFile.new()
	# The previous rules awarded wall points. Keep that record in its original field.
	var read_error := config.load(_path)
	if read_error != OK and read_error != ERR_FILE_NOT_FOUND:
		push_warning("Could not read Balloon Squeeze preferences (error %d)." % read_error)
		return
	config.set_value("preferences", "theme", theme_id)
	config.set_value("preferences", "music_volume", music_volume)
	config.set_value("preferences", "sound_effects", effects_enabled)
	config.set_value("preferences", "haptics", haptics_enabled)
	config.set_value("scores", BEST_KEY, best)
	var error := config.save(_path)
	if error != OK:
		push_warning("Could not save Balloon Squeeze preferences (error %d)." % error)
