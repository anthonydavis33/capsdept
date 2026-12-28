extends Control
## The Mycelium's screen: your Spores, the one that is planted, and ingredients to feed it.
## All rules live in Spore and RunState.

const Data := preload("res://scripts/core/data.gd")
const Pack := preload("res://scripts/game/pack.gd")
const Spore := preload("res://scripts/core/spore.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Pad := preload("res://scripts/game/pad.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const Station := preload("res://scripts/game/station.gd")
const SPORE_ART := preload("res://art/ui/spore.png")
const BUTTON := Color(0.16, 0.24, 0.36)
const BOSS_BUTTON := Color(0.38, 0.15, 0.19)
const EMPTY := Color(0.13, 0.135, 0.16)
const DANGER := Color(1.0, 0.55, 0.45)
const REWARD := Color(0.6, 0.95, 0.6)
const SOFT := Color(0.75, 0.78, 0.85)

signal closed

var spore_list := VBoxContainer.new()
var planted_box := VBoxContainer.new()
var fed_row := HBoxContainer.new()
var food_list := GridContainer.new()
var close_button := Button.new()
var _run: RunState
var _spores_title := Label.new()
var _food_title := Label.new()


func setup(run: RunState) -> void:
	_run = run
	var back := ColorRect.new()
	back.color = Color(0.05, 0.07, 0.11, 0.97)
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
	page.add_child(_label("The Mycelium", 26))
	page.add_child(_label("Plant a Spore, and your next dungeon grows from it. A boss Spore changes the Critic instead. Each works once, win or lose.", 15, SOFT))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(columns)
	var left := _column(columns, 350)
	_spores_title.add_theme_font_size_override("font_size", 18)
	left.add_child(_spores_title)
	left.add_child(_scroll(spore_list))
	var middle := _column(columns, 400)
	middle.add_child(_scroll(planted_box))
	var right := _column(columns, 400)
	_food_title.add_theme_font_size_override("font_size", 18)
	_food_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_food_title)
	right.add_child(fed_row)
	food_list.columns = 2
	right.add_child(_scroll(food_list))
	close_button.custom_minimum_size = Vector2(360, 48)
	close_button.focus_mode = FOCUS_NONE
	Station.style_button(close_button, Color(0.42, 0.24, 0.2))
	close_button.size_flags_horizontal = SIZE_SHRINK_BEGIN
	close_button.pressed.connect(func() -> void: closed.emit())
	page.add_child(close_button)
	add_child(PadCursor.new())


func show_keys() -> void:
	refresh()


func _column(columns: Container, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = width
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	columns.add_child(column)
	return column


func _scroll(list: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	return scroll


func _label(text: String, font_size: int, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.modulate = color
	return label


func open() -> void:
	refresh()


func refresh() -> void:
	for list: Node in [spore_list, planted_box, fed_row, food_list]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	close_button.text = Pad.words("Done  ({back})")
	_show_spores()
	_show_planted()
	_show_food()


## The highest level first, and among those the best quality. Boss Spores come last.
func _show_spores() -> void:
	_spores_title.text = "No Spores left. Minibosses drop them." if _run.spores.is_empty() else Pad.words("Your Spores. {pick} one to plant it.")
	var order := range(_run.spores.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var one := _run.spores[a]
		var other := _run.spores[b]
		return _rank(one) > _rank(other))
	for index: int in order:
		var spore := _run.spores[index]
		spore_list.add_child(_button(SPORE_ART, ("%s\n%s\n%s" % [Spore.title(spore), Spore.mod_names(spore), Spore.roll_names(spore)]).strip_edges(), BOSS_BUTTON if Spore.is_boss(spore) else BUTTON, _change.bind(_run.plant.bind(index))))


	if _run.deepest() < int(Data.spores.highest):
		spore_list.add_child(_label("To find any above level %d, beat the Critic with a level %d Boss Spore. Beating all three minibosses in one run always gives you a Boss Spore." % [_run.deepest(), _run.deepest()], 14, SOFT))


func _rank(spore: Dictionary) -> int:
	return spore.level * 10 + spore.mods.size() - (1000 if Spore.is_boss(spore) else 0)


func _show_planted() -> void:
	if _run.planted.is_empty():
		planted_box.add_child(_label("Regular dungeon", 18))
		planted_box.add_child(_label("No Spore is planted for the left door. The regular minibosses drop level 1 Spores.", 15, SOFT))
	else:
		_show_one(_run.planted, Spore.level_text(_run.planted.level), _run.dig_up)
	if not _run.planted_boss.is_empty():
		planted_box.add_child(HSeparator.new())
		_show_one(_run.planted_boss, Spore.boss_text(_run.planted_boss), _run.dig_up_boss)


func _show_one(spore: Dictionary, about: String, dig_up: Callable) -> void:
	planted_box.add_child(_label("Planted: " + Spore.title(spore), 18))
	planted_box.add_child(_label(about, 15, SOFT))
	_show_defenses(Spore.boss_rules(spore) if Spore.is_boss(spore) else Spore.rules(spore))
	for id: String in spore.get("rolls", {}):
		var line := Spore.roll_text(spore, id)
		planted_box.add_child(_label(line.danger + ",", 15, DANGER))
		planted_box.add_child(_label("but %s." % line.reward, 15, REWARD))
	for id: String in Spore.known_mods(spore):
		var mod := Spore.mod(id)
		planted_box.add_child(_label(mod.name, 17))
		planted_box.add_child(_label(mod.danger + ",", 15, DANGER))
		planted_box.add_child(_label(("and %s." if Spore.is_boss(spore) else "but %s.") % mod.reward, 15, REWARD))
	if Spore.has_secret(spore):
		planted_box.add_child(_label(Spore.HIDDEN, 17))
		planted_box.add_child(_label("You'll find out once you go in.", 15, SOFT))
	planted_box.add_child(_button(SPORE_ART, "Dig it up again", EMPTY, _change.bind(dig_up)))


## What the meal you have now is worth there.
func _show_defenses(there: Dictionary) -> void:
	planted_box.add_child(_label("Your defenses in there, with this meal:", 15, SOFT))
	var here := _run.dungeon
	_run.dungeon = there
	planted_box.add_child(Pack.defenses(_run))
	_run.dungeon = here


func _show_food() -> void:
	var most := int(Data.spores.most_fed)
	if _run.planted.is_empty():
		_food_title.text = "Plant a Spore first. Then you can feed it ingredients to get more of the biome they come from."
		return
	_food_title.text = "Feed it up to %d ingredients to get more of the biome they come from. Better ones pull harder. They're used up." % most
	for i in most:
		var item := _run.fed[i] if i < _run.fed.size() else ""
		var button := _button(Data.icon(item) if item != "" else null, _biome_name(item) if item != "" else "Empty", BUTTON if item != "" else EMPTY, _change.bind(_run.take_back.bind(i)))
		button.disabled = item == ""
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		fed_row.add_child(button)
	for biome: String in Data.biomes:
		for id: String in Data.ingredients:
			if Data.biome_of(id) != biome:
				continue
			for quality: int in [3, 2, 1]:
				var item := Data.make_item(id, quality)
				if _run.cooking.count(item) == 0:
					continue
				var button := _button(Data.icon(item), "%s x%d\n%s" % [Data.item_name(item), _run.cooking.count(item), _biome_name(item)], Color(str(Data.biomes[biome].color)).darkened(0.62), _change.bind(_run.feed.bind(item)))
				button.disabled = _run.fed.size() >= most
				button.size_flags_horizontal = SIZE_EXPAND_FILL
				food_list.add_child(button)


func _biome_name(item: String) -> String:
	return Data.biomes[Data.biome_of(item)].name


func _change(what: Callable) -> void:
	what.call()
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
