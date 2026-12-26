extends Control
## The cooking station screen, built from dishes.json. All rules live in Cooking.
## Clicking a slot lists what fits in it, and clicking a choice puts it in. Dragging works too.
## Dropping a slotted item anywhere that isn't a slot returns it to stock.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const StationSlot := preload("res://scripts/game/station_slot.gd")
const StationCard := preload("res://scripts/game/station_card.gd")

var slots: Dictionary[String, StationSlot] = {}
var choice_list := VBoxContainer.new()
var selected := ""  # the slot whose choices are listed
var eat_button := Button.new()
var _cooking: Cooking
var _choice_title := Label.new()
var _choice_note := Label.new()
var _put_back := Button.new()
var _preview := Label.new()
var _current := Label.new()
var _news := Label.new()


func setup(cooking: Cooking) -> void:
	_cooking = cooking
	_build()
	_cooking.changed.connect(_refresh)
	select(Data.slots[0])


func _build() -> void:
	var background := ColorRect.new()
	background.color = Color(0.07, 0.07, 0.09, 0.985)
	background.set_anchors_preset(PRESET_FULL_RECT)
	background.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var page := _box(VBoxContainer.new(), 8)
	margin.add_child(page)
	page.add_child(_label("Cooking station", 26))
	page.add_child(_label("Click a slot to see what fits, then click an ingredient. Right-click a slot to empty it. C closes.", 14))

	var columns := _box(HBoxContainer.new(), 20)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(columns)
	var left := _box(VBoxContainer.new(), 8)
	left.custom_minimum_size.x = 324
	columns.add_child(left)
	_choice_title.add_theme_font_size_override("font_size", 18)
	left.add_child(_choice_title)
	_choice_note.add_theme_font_size_override("font_size", 13)
	_choice_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_choice_note.modulate.a = 0.7
	left.add_child(_choice_note)
	_put_back.custom_minimum_size.y = 34
	_put_back.focus_mode = FOCUS_NONE
	style_button(_put_back, Color(0.42, 0.24, 0.2))
	_put_back.pressed.connect(func() -> void: _cooking.take_out(selected))
	left.add_child(_put_back)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = MOUSE_FILTER_PASS
	left.add_child(scroll)
	choice_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_box(choice_list, 4))
	var dishes := _box(VBoxContainer.new(), 12)
	columns.add_child(dishes)
	for dish: Dictionary in Data.dishes:
		dishes.add_child(_dish_row(dish))

	var bottom := _box(HBoxContainer.new(), 20)
	page.add_child(bottom)
	eat_button.text = "Eat meal"
	eat_button.custom_minimum_size = Vector2(324, 52)
	style_button(eat_button, Color(0.2, 0.5, 0.28))
	eat_button.focus_mode = FOCUS_NONE
	eat_button.pressed.connect(func() -> void: _cooking.eat())
	bottom.add_child(eat_button)
	var summary := _box(VBoxContainer.new(), 4)
	bottom.add_child(summary)
	summary.size_flags_horizontal = SIZE_EXPAND_FILL
	_news.modulate = Color(1.0, 0.85, 0.3)
	for label: Label in [_news, _preview, _current]:
		label.add_theme_font_size_override("font_size", 15)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary.add_child(label)


func _dish_row(dish: Dictionary) -> Control:
	var row := _box(HBoxContainer.new(), 5)
	var title := _box(VBoxContainer.new(), 0)
	title.custom_minimum_size.x = 120
	title.add_child(_label(dish.name, 18))
	title.add_child(_label(dish.changes, 12))
	row.add_child(title)
	for slot in Data.slots:
		if Data.dish_of(slot) == dish.id:
			var control := StationSlot.new()
			control.setup(_cooking, slot)
			control.chosen.connect(select.bind(slot))
			slots[slot] = control
			row.add_child(control)
	return row


static func style_button(button: Button, color: Color) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = color.lightened(0.15) if state == "hover" else color
		if state == "disabled":
			style.bg_color = Color(0.17, 0.18, 0.21)
		style.set_corner_radius_all(6)
		button.add_theme_stylebox_override(state, style)


## Containers pass the mouse through, so drops between slots reach the station.
func _box(box: BoxContainer, gap: int) -> BoxContainer:
	box.mouse_filter = MOUSE_FILTER_PASS
	box.add_theme_constant_override("separation", gap)
	return box


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	return label


func select(slot: String) -> void:
	selected = slot
	for other in slots:
		slots[other].selected = other == slot
	_refresh()


## Puts it in the selected slot. If the dish has another empty slot of the same type, that one is
## selected next, so filling four spice slots takes four clicks.
func _choose(item: String) -> void:
	var was_empty := not _cooking.slotted.has(selected)
	if not _cooking.place(item, selected) or not was_empty:
		return
	for slot in Data.slots:
		if slot.get_base_dir() == selected.get_base_dir() and not _cooking.slotted.has(slot):
			select(slot)
			return


func _refresh() -> void:
	for card in choice_list.get_children():
		choice_list.remove_child(card)
		card.queue_free()
	var choices := _cooking.choices(selected)
	for item in choices:
		var card := StationCard.new()
		card.setup(_cooking, item, selected)
		style_button(card, Color(str(Data.ingredient_of(item).color)).darkened(0.6))
		card.pressed.connect(_choose.bind(item), CONNECT_DEFERRED)  # the card is replaced right after
		choice_list.add_child(card)
	_choice_title.text = "%s: %s" % [Data.dish_name(Data.dish_of(selected)), Data.type_of(selected).capitalize()]
	_choice_note.text = "Click one to put it in." if not choices.is_empty() else "Nothing you have fits here."
	_put_back.visible = _cooking.slotted.has(selected)
	if _put_back.visible:
		_put_back.text = "Put back %s" % Data.item_name(_cooking.slotted[selected])
		_choice_note.text = "Click one to swap it in." if not choices.is_empty() else "Nothing else you have fits here."
	eat_button.disabled = _cooking.slotted.is_empty()
	_preview.text = "This meal: " + _joined(_cooking.preview_lines(), "empty")
	_current.text = "Eaten: " + _joined(_cooking.meal_lines(), "nothing yet")
	var news: Array[String] = []
	for id in _cooking.new_reactions:
		news.append("New reaction: %s! (%s)" % [Data.reactions[id].name, Data.reactions[id].text])
	_news.text = "   ".join(news)


func _joined(lines: Array[String], empty: String) -> String:
	return empty if lines.is_empty() else "   |   ".join(lines)


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("item") and data.from != ""


func _drop_data(_at: Vector2, data: Variant) -> void:
	_cooking.take_out(data.from)
