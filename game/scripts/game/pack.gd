extends Control
## Beside the big map: the Spore this dungeon grew from, your meal, what you carry, and the keys.

const Data := preload("res://scripts/core/data.gd")
const Pad := preload("res://scripts/game/pad.gd")
const FloorPlan := preload("res://scripts/core/floor_plan.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Spore := preload("res://scripts/core/spore.gd")
const BACK := Color(0.05, 0.05, 0.07, 0.93)
const HEADING := Color(1.0, 0.8, 0.45)
const KEYS := "{walk} move   {aim} aim   {dodge} dash   {potion} potion\n{attack} primary   {secondary} secondary   {interact} use"
const ICON := 30.0
const MOST_RECIPES := 4

var run: RunState
var _plan: FloorPlan
var _info: FloorPlan.RoomInfo
var _shown := ""

@onready var _list: VBoxContainer = $List


func show_room(plan: FloorPlan, info: FloorPlan.RoomInfo) -> void:
	_plan = plan
	_info = info


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _plan != null and _state() != _shown:
		_shown = _state()
		_fill()


## Changes whenever something on it does.
func _state() -> String:
	return text() + _defense_text() + run.chef + run.secondary + str(run.builds) + str(Pad.used)


## Everything on it, as text.
func text() -> String:
	return "\n".join(run_lines() + run.cooking.meal_names() + _passive_lines() + _page_lines() + _bag_lines())


func run_lines() -> Array[String]:
	var lines: Array[String] = []
	if not run.in_dungeon:
		for planted: Dictionary in [run.planted, run.planted_boss]:
			if not planted.is_empty():
				lines.append("Planted: %s" % Spore.title(planted))
		return lines
	var spore := _plan.boss_spore if _info.kind == FloorPlan.Kind.BOSS else _plan.spore
	if not spore.is_empty():
		lines.append("Level %d: %s" % [spore.level, Spore.mod_names(spore, true)])
		if Spore.roll_names(spore) != "":
			lines.append(Spore.roll_names(spore))
	if _info.mod != "":
		lines.append("Here: %s" % Data.spores.mods[_info.mod].name)
	if not run.spore_bag.is_empty():
		lines.append("Spores: %d" % run.spore_bag.size())
	return lines


## What of each kind of damage you ignore here, in its color.
static func defenses(of: RunState) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 14)
	for kind: String in Data.elements.kinds:
		var about: Dictionary = Data.elements.kinds[kind]
		_add_defense(row, "%s %d%%" % [about.defense, roundi(of.defense(kind))], Color(str(about.color)))
	_add_defense(row, "Evasion %d%%" % roundi(of.evasion()), Color(0.7, 1.0, 0.85))
	return row


static func _add_defense(row: Container, words: String, color: Color) -> void:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", color)
	row.add_child(label)


func _defense_text() -> String:
	return " ".join(Data.elements.kinds.keys().map(func(kind: String) -> String: return str(roundi(run.defense(kind))))) + " %d" % roundi(run.evasion())


func _passive_lines() -> Array[String]:
	var lines: Array[String] = []
	if not run.path().is_empty():
		lines.append("Passives: %s" % ", ".join(run.path().map(func(id: String) -> String: return Data.passives.passives[id].name)))
	return lines


## Torn pages you found and haven't cooked, so you know what to look for.
func _page_lines() -> Array[String]:
	var lines: Array[String] = []
	for id: String in Data.twists.recipes:
		if run.cooking.pages.has(id) and not run.cooking.known_mixes.has(id):
			var names: Array = run.cooking.page(id).ingredients.map(func(one: String) -> String: return "?" if one == "" else str(Data.ingredients[one].name))
			lines.append("%s: %s" % [Data.twists.recipes[id].name, " + ".join(names)])
	return lines


func _bag_lines() -> Array[String]:
	var lines: Array[String] = []
	for item in _sorted_bag():
		lines.append("%s x%d" % [Data.item_name(item), run.bag[item]])
	return lines


## The best first, then what you have most of.
func _sorted_bag() -> Array:
	var items := run.bag.keys()
	items.sort_custom(func(a: String, b: String) -> bool:
		if Data.quality_of(a) != Data.quality_of(b):
			return Data.quality_of(a) > Data.quality_of(b)
		if (Data.trait_of(a) == "") != (Data.trait_of(b) == ""):
			return Data.trait_of(a) != ""
		return run.bag[a] > run.bag[b] or (run.bag[a] == run.bag[b] and a < b))
	return items


func _fill() -> void:
	for node in _list.get_children():
		_list.remove_child(node)
		node.queue_free()
	for line in run_lines():
		_add_label(_list, line, 15)
	_add_label(_list, "Meal", 18, HEADING)
	var dishes: Array = Data.dishes.filter(func(dish: Dictionary) -> bool: return run.cooking.meal_names().any(func(line: String) -> bool: return line.begins_with(dish.name + ":")))
	for dish: Dictionary in dishes:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_list.add_child(row)
		row.add_child(_icon(load("res://art/ui/%s.png" % dish.id)))
		for line in run.cooking.meal_names():
			if line.begins_with(dish.name + ":"):
				_add_label(row, line.get_slice(": ", 1), 14)
	if dishes.is_empty():
		_add_label(_list, "Nothing cooked", 14)
	_add_label(_list, "Damage: %s %d, %s %d" % [run.weapon("main_dish").name, roundi(run.weapon_damage("main_dish")), run.weapon("appetizer").name, roundi(run.weapon_damage("appetizer"))], 14)
	if run.fitted("handle") != "worn" or run.fitted("temper") != "none":
		_add_label(_list, "Primary: %s handle, %s" % [run.handle().name, run.temper().name if run.fitted("temper") == "none" else run.temper().name + " temper"], 14)
	_list.add_child(defenses(run))
	for line in _passive_lines():
		_add_label(_list, line, 14)
	var told := _page_lines()
	if not told.is_empty():
		_add_label(_list, "Torn pages to mend", 18, HEADING)
		for line in told.slice(0, MOST_RECIPES):
			_add_label(_list, line, 14)
		if told.size() > MOST_RECIPES:
			_add_label(_list, "and %d more in your recipe book" % (told.size() - MOST_RECIPES), 14)
	if run.in_dungeon:
		_add_label(_list, "Bag: %d" % run.bag_size(), 18, HEADING)
		var bag := HFlowContainer.new()
		_list.add_child(bag)
		for item: String in _sorted_bag():
			var entry := HBoxContainer.new()
			entry.custom_minimum_size.x = 60.0
			entry.add_theme_constant_override("separation", 2)
			entry.add_child(_icon(Data.icon(item)))
			bag.add_child(entry)
			_add_label(entry, str(run.bag[item]), 14, Data.item_color(item))
	var space := Control.new()
	space.size_flags_vertical = SIZE_EXPAND_FILL
	_list.add_child(space)
	_add_label(_list, Pad.words(KEYS), 13)


func _icon(picture: Texture2D) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = picture
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * ICON
	return icon


func _add_label(to: Container, words: String, font_size: int, color: Color = Color.WHITE) -> void:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	to.add_child(label)
