extends Control
## Stops the game: go on, full screen, sound, or quit. The choices are kept in a file next to the save.

const Pad := preload("res://scripts/game/pad.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const Station := preload("res://scripts/game/station.gd")
const BACK := Color(0.05, 0.03, 0.06, 0.78)
const BUTTON := Color(0.24, 0.18, 0.2)
const WIDTH := 340.0

signal closed

var buttons: Dictionary[String, Button] = {}
var in_run := false
var _settings := ConfigFile.new()
var _path := ""
var _keys := Label.new()


## A Steam Deck starts with a full screen, unless you chose something else.
func setup(path: String) -> void:
	_path = path
	_settings.load(path)
	_build()
	if DisplayServer.get_name() != "headless" and _settings.get_value("game", "full_screen", OS.get_environment("SteamDeck") == "1"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	AudioServer.set_bus_mute(0, not _settings.get_value("game", "sound", true))


func _build() -> void:
	var back := ColorRect.new()
	back.color = BACK
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(PRESET_FULL_RECT)
	add_child(middle)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	middle.add_child(page)
	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	page.add_child(title)
	var does := {"go_on": func() -> void: closed.emit(), "full_screen": _switch_screen, "sound": _switch_sound, "quit": func() -> void: get_tree().quit()}
	for id: String in does:
		var button := Button.new()
		button.custom_minimum_size = Vector2(WIDTH, 48)
		button.size_flags_horizontal = SIZE_SHRINK_CENTER
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override("font_size", 18)
		Station.style_button(button, BUTTON)
		button.pressed.connect(does[id])
		page.add_child(button)
		buttons[id] = button
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keys.add_theme_font_size_override("font_size", 16)
	_keys.modulate.a = 0.8
	page.add_child(_keys)
	add_child(PadCursor.new())


func open(during_run: bool) -> void:
	in_run = during_run
	show_keys()


func show_keys() -> void:
	buttons.go_on.text = Pad.words("Keep playing  ({pause})")
	buttons.full_screen.text = "Full screen: " + ("on" if _is_full() else "off")
	buttons.sound.text = "Sound: " + ("off" if AudioServer.is_bus_mute(0) else "on")
	buttons.quit.text = "Quit, and lose this run" if in_run else "Quit"
	_keys.text = Pad.words("{walk} move   {aim} aim   {dodge} dash\n{attack} attack   {secondary} secondary\n{interact} use   {potion} potion   {map} map")


func _is_full() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


func _switch_screen() -> void:
	var full := not _is_full()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)
	_keep("full_screen", full)


func _switch_sound() -> void:
	var muted := not AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, muted)
	_keep("sound", not muted)


func _keep(what: String, value: bool) -> void:
	_settings.set_value("game", what, value)
	_settings.save(_path)
	show_keys()
