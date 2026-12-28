extends Control
## The screen of the five stations: what to do, the minigame, and how it went. Without a dish to cook,
## or with one that is cooked already, you practice, which costs and changes nothing.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const BenchGame := preload("res://scripts/game/bench_game.gd")
const Pad := preload("res://scripts/game/pad.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const Station := preload("res://scripts/game/station.gd")
const StationLine := preload("res://scripts/game/station_line.gd")
const Feel := preload("res://scripts/game/feel.gd")
const GAMES := {
	"main_dish": preload("res://scripts/game/bench_grill.gd"), "appetizer": preload("res://scripts/game/bench_board.gd"),
	"dessert": preload("res://scripts/game/bench_cake.gd"), "side": preload("res://scripts/game/bench_wok.gd"), "drink": preload("res://scripts/game/bench_tap.gd"),
}
const BACK := Color(0.085, 0.066, 0.062, 0.99)
const GO := Color(0.2, 0.5, 0.28)
const TRY := Color(0.36, 0.25, 0.13)
const LEAVE := Color(0.42, 0.24, 0.2)
const SOFT := Color(0.8, 0.76, 0.72)
const PRACTICE_ITEMS := 4

signal closed
signal began  # saved at once, so quitting can't give you another try
signal finished

var dish := ""
var game: BenchGame
var is_real := false
var start_button := Button.new()
var practice_button := Button.new()
var close_button := Button.new()
var _run: RunState
var _rng := RandomNumberGenerator.new()
var _title := Label.new()
var _how := Label.new()
var _note := Label.new()
var _area := CenterContainer.new()
var _intro := VBoxContainer.new()
var _headline := Label.new()
var _icons := HBoxContainer.new()
var _worth := Label.new()


func setup(run: RunState) -> void:
	_run = run
	var back := ColorRect.new()
	back.color = BACK
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)
	for entry: Array in [[_title, 28], [_how, 18], [_headline, 34], [_worth, 18], [_note, 16]]:
		entry[0].add_theme_font_size_override("font_size", entry[1])
		entry[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(_title)
	page.add_child(_how)
	_area.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(_area)
	_intro.add_theme_constant_override("separation", 18)
	_area.add_child(_intro)
	_icons.alignment = BoxContainer.ALIGNMENT_CENTER
	_icons.add_theme_constant_override("separation", 14)
	for control: Control in [_headline, _icons, _worth]:
		_intro.add_child(control)
	_note.modulate = SOFT
	page.add_child(_note)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	row.custom_minimum_size.y = 52
	page.add_child(row)
	start_button.pressed.connect(_play.bind(true), CONNECT_DEFERRED)
	practice_button.pressed.connect(_play.bind(false), CONNECT_DEFERRED)
	close_button.pressed.connect(func() -> void: closed.emit())
	for button: Button in [start_button, practice_button, close_button]:
		button.custom_minimum_size = Vector2(300, 50)
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override("font_size", 18)
		row.add_child(button)
	Station.style_button(start_button, GO)
	Station.style_button(practice_button, TRY)
	Station.style_button(close_button, LEAVE)
	add_child(PadCursor.new())


func open(which: String) -> void:
	dish = which
	_stop()
	_show_intro()


## Leaving in the middle of the real thing means it stays plain.
func close() -> void:
	_stop()


func is_playing() -> bool:
	return game != null


func show_keys() -> void:
	if dish != "":
		_show_words()


func pad_home() -> Control:
	return start_button if start_button.visible else close_button if _run.cooking.cooked.has(dish) else practice_button


func _stop() -> void:
	if game != null:
		_area.remove_child(game)
		game.queue_free()
	game = null
	is_real = false


func _show_words() -> void:
	var about: Dictionary = Data.benches.benches[dish]
	_title.text = "%s: %s" % [about.name, Data.dish_name(dish)] + ("" if is_real or not is_playing() else "  (practice)")
	_how.text = str(about.how).format({"cook": "Press A or RT" if Pad.used else "Click or press Space", "pour": "A or RT" if Pad.used else "the mouse button or Space",
			"steer": "Use the left stick" if Pad.used else "Use the mouse, or A and D"})
	close_button.text = Pad.words("Back  ({back})")


func _show_intro() -> void:
	var cooking := _run.cooking
	var can := cooking.can_cook(dish)
	_fill_icons(cooking.slotted_in(dish))
	_intro.visible = true
	_headline.modulate = Color.WHITE
	if cooking.cooked.has(dish):
		_show_result(cooking.cooked[dish], "")
		_note.text = "This one is cooked. Eat your meal at the hearth, or throw the dish out there to start over."
	else:
		_headline.text = "Your %s" % Data.dish_name(dish) if can else "Nothing to cook yet"
		_worth.text = "" if can else "Choose ingredients for your %s at the hearth first. Or practice, it costs nothing." % Data.dish_name(dish)
		if can:
			_worth.text = "    ".join(_worths())
		_note.text = "You get one try per dish. After that its ingredients can't be changed. If it goes wrong, it's still as good as from the hearth." if can else ""
	start_button.visible = can
	start_button.text = "Cook it"
	practice_button.visible = true
	practice_button.text = "Practice"
	close_button.visible = true
	_show_words()


func _worths() -> Array[String]:
	var texts: Array[String] = []
	for i in range(1, Data.benches.results.size()):
		texts.append(Cooking.result_text(i))
	return texts


func _fill_icons(items: Array[String]) -> void:
	for child in _icons.get_children():
		_icons.remove_child(child)
		child.queue_free()
	for item in items:
		_icons.add_child(StationLine.picture(item.get_slice(":", 0), 64.0))


func _play(for_real: bool) -> void:
	var items := _run.cooking.slotted_in(dish)
	if for_real and not _run.cooking.begin_cooking(dish):
		return
	_stop()
	is_real = for_real
	if for_real:
		began.emit()
	if items.is_empty():
		items = _some_items()
	for control: Control in [_intro, start_button, practice_button, close_button]:
		control.visible = false
	_note.text = "" if for_real else Pad.words("Just practice. {back} stops.")
	game = GAMES[dish].new()
	_area.add_child(game)
	game.setup(items, _rng)
	game.done.connect(_on_done)
	_show_words()


## Different ones that would fit, for practice.
func _some_items() -> Array[String]:
	var ids := Data.pantry().filter(func(id: String) -> bool:
		return Data.slots.any(func(slot: String) -> bool: return Data.dish_of(slot) == dish and Data.fits(id + ":1", slot)))
	var items: Array[String] = []
	while items.size() < PRACTICE_ITEMS and not ids.is_empty():
		items.append(ids.pop_at(_rng.randi() % ids.size()) + ":1")
	return items


func _on_done(score: float) -> void:
	var result := Cooking.result_of(score)
	var was_real := is_real
	_fill_icons(_run.cooking.slotted_in(dish))
	_stop()
	if was_real:
		_run.cooking.finish_cooking(dish, result)
		finished.emit()
	_show_intro()
	_show_result(result, "" if was_real else "Practice: ")
	if not was_real:
		_note.text = "That was practice, so nothing changed."
	practice_button.text = "Practice again"
	Feel.sound("block" if result > 0 else "hurt", 0.9 + 0.2 * result)


func _show_result(result: int, before: String) -> void:
	_headline.text = before + str(Data.benches.results[result].name) + ("!" if result > 1 else "")
	_headline.modulate = Color(str(Data.benches.results[result].color))
	_worth.text = Cooking.result_text(result)
