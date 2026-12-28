extends Control
## The Curing Table's screen: pick an ingredient you have enough Primes of and a Spore, and see which
## traits could come out. All rules live in RunState and Loot.

const Data := preload("res://scripts/core/data.gd")
const Loot := preload("res://scripts/core/loot.gd")
const Spore := preload("res://scripts/core/spore.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Pad := preload("res://scripts/game/pad.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const Station := preload("res://scripts/game/station.gd")
const Feel := preload("res://scripts/game/feel.gd")
const SPORE_ART := preload("res://art/ui/spore.png")
const BACK := Color(0.06, 0.065, 0.1, 0.98)
const FOOD := Color(0.27, 0.21, 0.13)
const SPORE := Color(0.16, 0.24, 0.36)
const PICKED := Color(0.2, 0.42, 0.34)
const CURE := Color(0.2, 0.5, 0.28)
const LEAVE := Color(0.42, 0.24, 0.2)
const SOFT := Color(0.75, 0.78, 0.85)
const GOLD := Color(1.0, 0.85, 0.3)
const PICTURE := 96.0

signal closed
signal cured  # saved at once, so quitting can't give you another try

var food_list := VBoxContainer.new()
var spore_list := VBoxContainer.new()
var trait_list := VBoxContainer.new()
var cure_button := Button.new()
var close_button := Button.new()
var item := ""  # picked
var spore := {}  # picked
var made := ""  # just now
var _run: RunState
var _rng := RandomNumberGenerator.new()
var _picture := TextureRect.new()
var _result := Label.new()


func setup(run: RunState) -> void:
	_run = run
	var back := ColorRect.new()
	back.color = BACK
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)
	page.add_child(_label("The Curing Table", 26))
	page.add_child(_label("%d Prime ones of the same ingredient and a Spore of level %d or higher become one with a trait. The Spore's modifiers decide which." % [int(Data.balance.refine.primes), int(Data.balance.refine.spore_level)], 15, SOFT))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(columns)
	_scroll(_column(columns, "1. Ingredient"), food_list)
	_scroll(_column(columns, "2. Spore"), spore_list)
	var right := _column(columns, "3. What comes out")
	_picture.texture_filter = TEXTURE_FILTER_NEAREST
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size.y = PICTURE
	right.add_child(_picture)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result.add_theme_font_size_override("font_size", 18)
	right.add_child(_result)
	trait_list.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(trait_list)
	cure_button.text = "Cure it"
	cure_button.pressed.connect(_cure, CONNECT_DEFERRED)
	right.add_child(cure_button)
	close_button.pressed.connect(func() -> void: closed.emit())
	right.add_child(close_button)
	for button: Button in [cure_button, close_button]:
		button.custom_minimum_size.y = 48
		button.focus_mode = FOCUS_NONE
		Station.style_button(button, CURE if button == cure_button else LEAVE)
	add_child(PadCursor.new())


func _column(columns: Container, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 1.0
	column.custom_minimum_size.x = 370
	column.add_theme_constant_override("separation", 8)
	columns.add_child(column)
	column.add_child(_label(title, 18))
	return column


func _scroll(column: Container, list: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	column.add_child(scroll)


func _label(text: String, font_size: int, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.modulate = color
	return label


func open() -> void:
	item = ""
	spore = {}
	made = ""
	refresh()


func show_keys() -> void:
	refresh()


## On to the next thing that is missing.
func pad_home() -> Control:
	var list := food_list if item == "" else spore_list if spore.is_empty() else null
	if list == null:
		return cure_button
	for child in list.get_children():
		if child is Button:
			return child
	return close_button


func refresh() -> void:
	for list: Node in [food_list, spore_list, trait_list]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	close_button.text = Pad.words("Back to the kitchen  ({back})")
	var primes := _run.curable()
	for one in primes:
		food_list.add_child(_button(Data.icon(one), "%s  x%d" % [Data.item_name(one), _run.cooking.count(one)], PICKED if one == item else FOOD, _pick_food.bind(one)))
	if primes.is_empty():
		food_list.add_child(_label("You need %d Prime ones of the same ingredient, without a trait. At the hearth you can cook three down into a better one." % int(Data.balance.refine.primes), 15, SOFT))
	var order := _run.curing_spores()
	for one in order:
		spore_list.add_child(_button(SPORE_ART, "%s\n%s" % [Spore.title(one), Spore.mod_names(one)], PICKED if is_same(one, spore) else SPORE, _pick_spore.bind(one)))
	if order.is_empty():
		spore_list.add_child(_label("You need a Spore of level %d or higher. Boss Spores don't work, and one that is planted has to be dug up first." % int(Data.balance.refine.spore_level), 15, SOFT))
	_show_result()
	cure_button.disabled = item == "" or spore.is_empty()


func _show_result() -> void:
	_picture.texture = Data.icon(made if made != "" else item) if made != "" or item != "" else null
	if made != "":
		_result.text = "%s!" % Data.item_name(made)
		_result.modulate = Data.item_color(made)
		trait_list.add_child(_trait_label(Data.trait_of(made)))
		return
	_result.modulate = Color.WHITE
	_result.text = "Pick an ingredient and a Spore." if item == "" and spore.is_empty() else "Now pick a Spore." if spore.is_empty() else "Now pick an ingredient." if item == "" else "One %s, which will be:" % Data.ingredient_of(item).name
	if spore.is_empty():
		return
	var ids := Loot.traits_from(Spore.known_mods(spore))
	for i in ids.size():
		if i > 0:
			trait_list.add_child(_label("or", 13, SOFT))
		trait_list.add_child(_trait_label(ids[i]))
	if Spore.has_secret(spore) and ids.size() < Data.traits.traits.size():
		trait_list.add_child(_label("or whatever %s brings" % Spore.HIDDEN, 15, SOFT))


func _trait_label(id: String) -> Label:
	var about: Dictionary = Data.traits.traits[id]
	return _label("%s: %s" % [about.name, about.text], 15, Color(str(about.color)))


func _pick_food(what: String) -> void:
	item = "" if item == what else what
	made = ""
	refresh()


func _pick_spore(which: Dictionary) -> void:
	spore = {} if is_same(spore, which) else which
	made = ""
	refresh()


func _cure() -> void:
	made = _run.cure(_rng, item, spore)
	if made != "":
		Feel.sound("block", 1.6)
		cured.emit()
	item = ""
	spore = {}
	refresh()


func _button(picture: Texture2D, text: String, color: Color, pressed: Callable) -> Button:
	var button := Button.new()
	button.icon = picture
	button.texture_filter = TEXTURE_FILTER_NEAREST
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = 52
	button.add_theme_font_size_override("font_size", 14)
	Station.style_button(button, color)
	button.pressed.connect(pressed, CONNECT_DEFERRED)
	return button
