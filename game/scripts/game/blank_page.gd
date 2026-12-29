extends VBoxContainer
## The last sheet of a whole book, where you write a page yourself: a dish, three ingredients, and what
## two of the recipes you mended do. What makes sense is in own_page.gd.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const OwnPage := preload("res://scripts/core/own_page.gd")
const Station := preload("res://scripts/game/station.gd")
const StationLine := preload("res://scripts/game/station_line.gd")
const Feel := preload("res://scripts/game/feel.gd")
const PAPER := Color(0.93, 0.86, 0.71)
const INK := Color(0.24, 0.13, 0.09)
const PALE := Color(1.0, 0.93, 0.8, 0.6)
const PLAIN := Color(0.26, 0.17, 0.14)
const FIRST := Color(0.62, 0.45, 0.08)
const SECOND := Color(0.4, 0.4, 0.48)
const PICKED := Color(0.3, 0.45, 0.2)
const COLUMNS := 6
const MOST_SHOWN := 4  # of the pages you've won back

signal written

var dish_buttons: Dictionary[String, Button] = {}
var ingredient_buttons: Dictionary[String, Button] = {}
var recipe_buttons: Dictionary[String, Button] = {}
var write_button := Button.new()
var dish := "main_dish"
var ingredients: Array[String] = []
var first := ""
var second := ""
var last: Button  # clicked, where a controller goes on
var _cooking: Cooking
var _sure := false
var _title := Label.new()
var _what := Label.new()
var _icons := HBoxContainer.new()
var _count := Label.new()


func setup(cooking: Cooking) -> void:
	_cooking = cooking
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	if _cooking.can_write():
		_build()
		_refresh()
	else:
		_add_label("The Host has your page", 20, Station.GOLD)
		_add_label("%s. %s\nIt was torn out the same night. The Host sits behind the big door, and will fight you with every word of it. Win it back, and it's yours to cook, and there is room for another one." % [_cooking.taken.name, OwnPage.text(_cooking.taken)], 15, PAPER)
	_show_won()


func _build() -> void:
	_add_label("The last page was always blank. What you write here works like any other recipe.", 15, Station.GOLD)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	for one: Dictionary in Data.dishes:
		dish_buttons[one.id] = _button(row, one.name, func() -> void: _pick_dish(one.id))
		dish_buttons[one.id].size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(_count)
	_count.add_theme_font_size_override("font_size", 14)
	var shelf := HFlowContainer.new()
	shelf.add_theme_constant_override("h_separation", 4)
	shelf.add_theme_constant_override("v_separation", 4)
	add_child(shelf)
	for id: String in Data.ingredients:
		if id in Data.rare():
			continue
		var button := _button(shelf, "", func() -> void: _pick_ingredient(id))
		button.icon = Data.icon(id)
		button.texture_filter = TEXTURE_FILTER_NEAREST
		button.expand_icon = true
		button.custom_minimum_size = Vector2(38, 36)
		button.tooltip_text = Data.ingredients[id].name
		ingredient_buttons[id] = button
	_add_label("What it does. The first you choose works fully, the second at half strength.", 14, PALE)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	add_child(grid)
	for chapter: Dictionary in Data.story.chapters:
		for id: String in chapter.recipes:
			var button := _button(grid, Data.twists.recipes[id].name, func() -> void: _pick_recipe(id))
			button.size_flags_horizontal = SIZE_EXPAND_FILL
			button.tooltip_text = Data.twists.recipes[id].text
			recipe_buttons[id] = button
	_add_paper()


func _add_paper() -> void:
	var paper := PanelContainer.new()
	paper.size_flags_vertical = SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	paper.add_theme_stylebox_override("panel", style)
	add_child(paper)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	paper.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	texts.add_child(top)
	for label: Label in [_title, _what]:
		label.add_theme_color_override("font_color", INK)
	_title.add_theme_font_size_override("font_size", 20)
	top.add_child(_title)
	top.add_child(_icons)
	_what.add_theme_font_size_override("font_size", 14)
	_what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(_what)
	write_button.custom_minimum_size = Vector2(190, 44)
	write_button.size_flags_vertical = SIZE_SHRINK_CENTER
	write_button.focus_mode = FOCUS_NONE
	write_button.pressed.connect(_write)
	row.add_child(write_button)


func _pick_dish(id: String) -> void:
	dish = id
	last = dish_buttons[id]
	var left := ingredients.duplicate()
	ingredients.clear()
	for one: String in left:
		if OwnPage.fit_together(dish, ingredients + ([one] as Array[String])):
			ingredients.append(one)
	_refresh()


func _pick_ingredient(id: String) -> void:
	last = ingredient_buttons[id]
	if id in ingredients:
		ingredients.erase(id)
	elif _can_add(id):
		ingredients.append(id)
	_refresh()


func _can_add(id: String) -> bool:
	return ingredients.size() < OwnPage.COUNT and OwnPage.fit_together(dish, ingredients + ([id] as Array[String]))


## The first click is the first recipe. Clicking a chosen one lets go of it.
func _pick_recipe(id: String) -> void:
	last = recipe_buttons[id]
	if id == first:
		first = second
		second = ""
	elif id == second:
		second = ""
	elif first == "":
		first = id
	else:
		second = id
	_refresh()


func page() -> Dictionary:
	return OwnPage.make(dish, ingredients, first, second)


func _refresh() -> void:
	_sure = false
	for id in dish_buttons:
		Station.style_button(dish_buttons[id], PICKED if id == dish else PLAIN)
	_count.text = "Three ingredients that fit together, %d of %d%s" % [ingredients.size(), OwnPage.COUNT, "" if ingredients.is_empty() else ": " + ", ".join(ingredients.map(func(id: String) -> String: return Data.ingredients[id].name))]
	for id in ingredient_buttons:
		var picked := id in ingredients
		var usable := picked or _can_add(id)
		Station.style_button(ingredient_buttons[id], PICKED if picked else PLAIN)
		ingredient_buttons[id].disabled = not usable
		ingredient_buttons[id].modulate.a = 1.0 if usable else 0.3
	for id in recipe_buttons:
		Station.style_button(recipe_buttons[id], FIRST if id == first else SECOND if id == second else PLAIN)
	for child in _icons.get_children():
		_icons.remove_child(child)
		child.queue_free()
	for id in ingredients:
		_icons.add_child(StationLine.picture(id, 28.0))
	var now := page()
	var why := OwnPage.problem(now, _cooking.own_pages)
	_title.text = now.name if now.name != "" else "???"
	_what.text = OwnPage.text(now) if why == "" else why
	if why != "" and first != "":
		_what.text += "\n%s" % (Data.twists.recipes[second if second != "" else first].text)
	write_button.disabled = why != ""
	Station.style_button(write_button, Station.RED)
	write_button.text = "Write it down"


## Asks twice, because it can't be changed until you've won it back.
func _write() -> void:
	last = write_button
	if not _sure:
		_sure = true
		write_button.text = "In ink. Sure?"
		return
	if _cooking.write(page()) == "":
		Feel.sound("throw", 0.6)
		written.emit()


func _show_won() -> void:
	if _cooking.own_pages.is_empty():
		return
	var shown: Array = _cooking.own_pages.slice(-MOST_SHOWN)
	if _cooking.can_write():
		_add_label("Yours: " + ", ".join(shown.map(func(one: Dictionary) -> String: return one.name)), 13, PALE)
		return
	_add_label("Pages you won back", 18, Station.GOLD)
	for one: Dictionary in shown:
		_add_label("%s (%s: %s). %s" % [one.name, Data.dish_name(one.dish), " + ".join(one.ingredients.map(func(id: String) -> String: return Data.ingredients[id].name)), OwnPage.text(one)], 14, PAPER)


func _button(into: Container, text: String, does: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(does)
	into.add_child(button)
	return button


func _add_label(text: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
