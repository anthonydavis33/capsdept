extends Control
## The stockpot screen: the bag on the left, the pot on the right. All rules live in Stew.

const Data := preload("res://scripts/core/data.gd")
const Stew := preload("res://scripts/core/stew.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Pad := preload("res://scripts/game/pad.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const Station := preload("res://scripts/game/station.gd")
const BUTTON := Color(0.2, 0.24, 0.32)
const EMPTY := Color(0.13, 0.135, 0.16)

signal closed
signal ate(healing: float)

var stew: Stew
var bag_list := GridContainer.new()
var pot_list := VBoxContainer.new()
var eat_button := Button.new()
var close_button := Button.new()
var _run: RunState
var _bag_title := Label.new()
var _summary := Label.new()
var _pot_title := Label.new()


func setup(run: RunState) -> void:
	_run = run
	var back := ColorRect.new()
	back.color = Color(0.07, 0.07, 0.09, 0.97)
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	page.add_child(_label("Stockpot", 26))
	page.add_child(_label("Eat right away to heal, or let it simmer. After you clear a room, what's in the pot also joins your Main Dish\nwhen you eat it, for the rest of the run. The more rooms you clear first, the better it gets.", 15))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	columns.add_child(left)
	_bag_title.add_theme_font_size_override("font_size", 18)
	left.add_child(_bag_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	bag_list.columns = 3
	bag_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(bag_list)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 440
	columns.add_child(right)
	_pot_title.add_theme_font_size_override("font_size", 18)
	right.add_child(_pot_title)
	right.add_child(pot_list)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_theme_font_size_override("font_size", 16)
	_summary.modulate = Color(1.0, 0.85, 0.3)
	right.add_child(_summary)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 20)
	page.add_child(bottom)
	_big_button(eat_button, Color(0.2, 0.5, 0.28))
	eat_button.pressed.connect(_eat)
	bottom.add_child(eat_button)
	_big_button(close_button, Color(0.42, 0.24, 0.2))
	close_button.pressed.connect(func() -> void: closed.emit())
	bottom.add_child(close_button)
	add_child(PadCursor.new())


func show_keys() -> void:
	if stew != null:
		refresh()


func _big_button(button: Button, color: Color) -> void:
	button.custom_minimum_size = Vector2(360, 52)
	button.focus_mode = FOCUS_NONE
	Station.style_button(button, color)


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	return label


func open(what: Stew) -> void:
	stew = what
	refresh()


func _eat() -> void:
	ate.emit(stew.eat(_run))


func refresh() -> void:
	for list: Node in [bag_list, pot_list]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	var full := stew.parts.size() >= int(Data.balance.stew.most)
	_bag_title.text = "Your bag is empty." if _run.bag.is_empty() else "The pot is full." if full else Pad.words("Your bag. {pick} one to put it in.")
	_pot_title.text = Pad.words("In the pot. {pick} one to take it back.")
	var items := _run.bag.keys()
	items.sort()
	for item: String in items:
		var button := _item_button(item, "%s  x%d" % [Data.item_name(item), _run.bag[item]])
		button.disabled = full
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void:
			stew.add(_run, item)
			refresh(), CONNECT_DEFERRED)
		bag_list.add_child(button)
	for i in int(Data.balance.stew.most):
		if i >= stew.parts.size():
			var empty := Button.new()
			empty.disabled = true
			empty.text = "Empty"
			empty.custom_minimum_size.y = 52
			Station.style_button(empty, EMPTY)
			pot_list.add_child(empty)
			continue
		var part := stew.parts[i]
		var ready := Stew.ready_item(part)
		var state := "only heals so far" if ready == "" else "now adds %s" % Data.item_name(ready)
		var button := _item_button(part.item, "%s, simmered %d room%s: %s" % [Data.item_name(part.item), part.rooms, "" if part.rooms == 1 else "s", state])
		button.pressed.connect(func() -> void:
			stew.take_out(_run, i)
			refresh(), CONNECT_DEFERRED)
		pot_list.add_child(button)
	eat_button.disabled = stew.parts.is_empty()
	eat_button.text = "Eat it now"
	_summary.text = "" if stew.parts.is_empty() else "Eating heals %d." % roundi(stew.healing())
	close_button.text = ("Leave" if stew.parts.is_empty() else "Let it simmer") + Pad.words("  ({back})")


func _item_button(item: String, text: String) -> Button:
	var button := Button.new()
	button.icon = Data.icon(item)
	button.texture_filter = TEXTURE_FILTER_NEAREST
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = 52
	button.add_theme_font_size_override("font_size", 14)
	Station.style_button(button, BUTTON)
	return button
