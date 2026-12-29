extends Control
## The cooking station screen, built from dishes.json. All rules live in Cooking.
## On the left is what fits in the selected slot. Clicking one puts it in and opens the next slot, so a
## whole meal is a row of clicks. On the right is what the dish does so far, and under it every
## combination you know for that dish, which go in with one click. Dragging works too.
## Dropping a slotted item anywhere that isn't a slot returns it to stock.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const StationSlot := preload("res://scripts/game/station_slot.gd")
const StationCard := preload("res://scripts/game/station_card.gd")
const StationLine := preload("res://scripts/game/station_line.gd")
const Pad := preload("res://scripts/game/pad.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const Feel := preload("res://scripts/game/feel.gd")
const ComboCard := preload("res://scripts/game/combo_card.gd")
const BACK := Color(0.085, 0.066, 0.062, 0.99)
const PANEL := Color(0.135, 0.105, 0.096)
const GOLD := Color(1.0, 0.85, 0.3)
const RED := Color(0.42, 0.24, 0.2)
const LEFT_WIDTH := 300.0
const RIGHT_WIDTH := 326.0

signal closed
signal book_wanted
signal bench_wanted(dish: String)

var slots: Dictionary[String, StationSlot] = {}
var choice_list := VBoxContainer.new()
var story_list := VBoxContainer.new()
var combo_list := VBoxContainer.new()
var selected := ""  # the slot whose choices are listed
var eat_button := Button.new()
var close_button := Button.new()
var book_button := Button.new()
var _cooking: Cooking
var _reduced := ""  # just cooked down, so a controller can go on from there
var _choice_title := Label.new()
var _choice_note := Label.new()
var _put_back := Button.new()
var _story_title := Label.new()
var _combo_title := Label.new()
var bench_buttons: Dictionary[String, Button] = {}  # dish -> cook it well, or throw it out again
var _sure := ""  # the dish you were asked about before throwing it out
var _status := {}  # dish -> the label behind its name
var _current := Label.new()
var _news := Label.new()
var _how := Label.new()


func setup(cooking: Cooking) -> void:
	_cooking = cooking
	_build()
	_cooking.changed.connect(_refresh)
	select(Data.slots[0])


func _build() -> void:
	var background := ColorRect.new()
	background.color = BACK
	background.set_anchors_preset(PRESET_FULL_RECT)
	background.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var page := _box(VBoxContainer.new(), 10)
	margin.add_child(page)
	var top := _box(HBoxContainer.new(), 12)
	page.add_child(top)
	var heading := _box(VBoxContainer.new(), -2)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(_label("Cooking station", 24))
	_how.add_theme_font_size_override("font_size", 13)
	_how.modulate.a = 0.7
	heading.add_child(_how)
	top.add_child(heading)
	book_button.icon = load("res://art/ui/recipe_book.png")
	book_button.texture_filter = TEXTURE_FILTER_NEAREST
	book_button.custom_minimum_size = Vector2(210, 40)
	book_button.focus_mode = FOCUS_NONE
	style_button(book_button, Color(0.36, 0.25, 0.13))
	for state: String in ["normal", "hover", "pressed"]:
		book_button.get_theme_stylebox(state).content_margin_left = 14.0
	book_button.pressed.connect(func() -> void: book_wanted.emit())
	top.add_child(book_button)
	close_button.custom_minimum_size = Vector2(270, 40)
	close_button.focus_mode = FOCUS_NONE
	style_button(close_button, RED)
	close_button.pressed.connect(func() -> void: closed.emit())
	top.add_child(close_button)

	var columns := _box(HBoxContainer.new(), 14)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(columns)
	columns.add_child(_build_choices())
	var dishes := _box(VBoxContainer.new(), 10)
	dishes.size_flags_horizontal = SIZE_EXPAND_FILL
	columns.add_child(dishes)
	for dish: Dictionary in Data.dishes:
		dishes.add_child(_dish_row(dish))
	columns.add_child(_build_story())

	var bottom := _box(HBoxContainer.new(), 14)
	page.add_child(bottom)
	eat_button.text = "Eat meal"
	eat_button.custom_minimum_size = Vector2(LEFT_WIDTH, 46)
	eat_button.add_theme_font_size_override("font_size", 18)
	style_button(eat_button, Color(0.2, 0.5, 0.28))
	eat_button.focus_mode = FOCUS_NONE
	eat_button.pressed.connect(func() -> void: _cooking.eat())
	bottom.add_child(eat_button)
	var summary := _box(VBoxContainer.new(), 2)
	bottom.add_child(summary)
	summary.size_flags_horizontal = SIZE_EXPAND_FILL
	summary.alignment = BoxContainer.ALIGNMENT_CENTER
	_news.modulate = GOLD
	for label: Label in [_news, _current]:
		label.add_theme_font_size_override("font_size", 14)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = MOUSE_FILTER_PASS
		summary.add_child(label)
	show_keys()
	add_child(PadCursor.new())


func show_keys() -> void:
	_how.text = "A puts an ingredient in and opens the next slot. X empties a slot. LB and RB change slots. Y eats the meal." if Pad.used else "Click an ingredient and the next slot opens. Right-click a slot to empty it."
	close_button.text = Pad.words("Back to the kitchen  ({back})")
	if selected != "":
		_refresh()


## The first ingredient that fits in the selected slot.
func pad_home() -> Control:
	for item: String in [_reduced, _reduced.get_slice(":", 0) + ":%d" % (Data.quality_of(_reduced) + 1)] if _reduced != "" else []:
		for card: StationCard in choice_list.get_children():
			if card.item == item:
				return card.reduce_button if card.reduce_button != null else card
	return choice_list.get_child(0) if choice_list.get_child_count() > 0 else slots[selected]


func pad_button(which: JoyButton) -> void:
	match which:
		JOY_BUTTON_X:
			if _cooking.slotted.has(selected):
				_cooking.take_out(selected)
		JOY_BUTTON_Y:
			if not eat_button.disabled:
				eat_button.pressed.emit()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var step := 1 if which == JOY_BUTTON_RIGHT_SHOULDER else -1
			var index := Data.slots.find(selected)
			for i in Data.slots.size():
				index = posmod(index + step, Data.slots.size())
				if _cooking.slotted.has(Data.slots[index]) or not _cooking.choices(Data.slots[index]).is_empty():
					break  # there is something to do here
			select(Data.slots[index])


func _build_choices() -> Control:
	var left := _box(VBoxContainer.new(), 6)
	left.custom_minimum_size.x = LEFT_WIDTH
	_choice_title.add_theme_font_size_override("font_size", 18)
	left.add_child(_choice_title)
	_choice_note.add_theme_font_size_override("font_size", 13)
	_choice_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_choice_note.modulate.a = 0.7
	left.add_child(_choice_note)
	_put_back.custom_minimum_size.y = 32
	_put_back.focus_mode = FOCUS_NONE
	style_button(_put_back, RED)
	_put_back.pressed.connect(func() -> void: _cooking.take_out(selected))
	left.add_child(_put_back)
	left.add_child(_scrolling(choice_list, 4))
	return left


func _build_story() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = RIGHT_WIDTH
	panel.mouse_filter = MOUSE_FILTER_PASS
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	var all := _box(VBoxContainer.new(), 6)
	_story_title.add_theme_font_size_override("font_size", 18)
	all.add_child(_story_title)
	all.add_child(_box(story_list, 4))
	var gap := HSeparator.new()
	gap.modulate.a = 0.4
	all.add_child(gap)
	_combo_title.add_theme_font_size_override("font_size", 16)
	_combo_title.modulate = GOLD
	_combo_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	all.add_child(_combo_title)
	all.add_child(_box(combo_list, 4))
	panel.add_child(_scrolling(all, 6))
	return panel


func _scrolling(list: BoxContainer, gap: int) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = MOUSE_FILTER_PASS
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_box(list, gap))
	return scroll


func _dish_row(dish: Dictionary) -> Control:
	var row := _box(HBoxContainer.new(), 6)
	row.add_child(_picture(dish.id))
	var body := _box(VBoxContainer.new(), 2)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(body)
	var title := _box(HBoxContainer.new(), 10)
	body.add_child(title)
	title.add_child(_label(dish.name, 17))
	var changes := _label(dish.changes, 13)
	changes.modulate.a = 0.6
	title.add_child(changes)
	var status := _label("", 13)
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_child(status)
	_status[dish.id] = status
	var bench := Button.new()
	bench.focus_mode = FOCUS_NONE
	bench.custom_minimum_size = Vector2(150, 24)
	bench.add_theme_font_size_override("font_size", 13)
	bench.pressed.connect(_use_bench.bind(dish.id), CONNECT_DEFERRED)
	bench_buttons[dish.id] = bench
	title.add_child(bench)
	var line := _box(HBoxContainer.new(), 4)
	body.add_child(line)
	for slot in Data.slots:
		if Data.dish_of(slot) == dish.id:
			var control := StationSlot.new()
			control.setup(_cooking, slot)
			control.chosen.connect(select.bind(slot))
			slots[slot] = control
			line.add_child(control)
	return row


func _picture(id: String) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = load("res://art/ui/%s.png" % id)
	picture.texture_filter = TEXTURE_FILTER_NEAREST
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.custom_minimum_size.x = 42
	picture.mouse_filter = MOUSE_FILTER_PASS
	return picture


static func style_button(button: Button, color: Color) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = color.lightened(0.15) if state == "hover" else color
		if state == "disabled":
			style.bg_color = Color(0.19, 0.165, 0.16)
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


## Starts at the first empty slot every time.
func open() -> void:
	_reduced = ""
	_sure = ""
	select(Data.slots[0] if not _cooking.slotted.has(Data.slots[0]) else _next_after(Data.slots[0]))


func select(slot: String) -> void:
	selected = slot
	_sure = ""
	for other in slots:
		slots[other].selected = other == slot
	_refresh()


## Puts it in the selected slot and goes on to the next one. Swapping something stays where it is.
func _choose(item: String) -> void:
	_reduced = ""
	var was_empty := not _cooking.slotted.has(selected)
	if _cooking.place(item, selected) and was_empty:
		select(_next_after(selected))


func _reduce(item: String) -> void:
	_reduced = item
	if _cooking.reduce(item) != "":
		Feel.sound("block", 1.4)


## The next empty slot that you have something for, or the same one after the last.
func _next_after(slot: String) -> String:
	for next in Data.slots.slice(Data.slots.find(slot) + 1):
		if not _cooking.slotted.has(next) and not _cooking.choices(next).is_empty():
			return next
	return slot


func _refresh() -> void:
	_list_choices()
	_tell_story()
	_list_combos()
	for dish: String in _status:
		_show_status(dish)
		_show_bench(dish)
	eat_button.disabled = _cooking.slotted.is_empty()
	_current.text = "Eaten: " + ("nothing yet" if _cooking.meal.is_empty() else "   |   ".join(_cooking.meal_names()))
	_current.tooltip_text = "Eaten:\n" + "\n".join(_cooking.meal_lines())
	var news := _cooking.news()
	_news.text = "   ".join(news)
	_news.tooltip_text = "\n".join(news)


## Next to a dish: cook it on its station, once you have that, or throw out what was cooked there.
func _show_bench(dish: String) -> void:
	var button := bench_buttons[dish]
	var is_cooked := _cooking.cooked.has(dish)
	button.visible = is_cooked or _cooking.can_cook(dish)
	button.text = "Lose it all? Yes" if is_cooked and _sure == dish else "%s: throw it out" % Data.benches.results[_cooking.cooked[dish]].name if is_cooked else "Cook: %s" % Data.benches.benches[dish].name
	button.tooltip_text = "Its ingredients are lost." if is_cooked else "One try to make this dish better."
	style_button(button, RED if is_cooked else Color(0.2, 0.42, 0.3))


func _use_bench(dish: String) -> void:
	if _cooking.cooked.has(dish):
		if _sure != dish:
			_sure = dish
			_refresh()
			return
		_sure = ""
		_cooking.throw_out(dish)
	else:
		bench_wanted.emit(dish)


func _clear(list: Container) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()


## Behind the name of a dish: the names of what it sets off, or what it's missing.
func _show_status(dish: String) -> void:
	var names: Array[String] = []
	var asleep := false
	for line in _cooking.story(dish):
		asleep = asleep or line.kind == "asleep"
		if line.kind == "combo":
			names.append(line.text.get_slice(":", 0) + "!")
	var label: Label = _status[dish]
	label.text = "  ".join(names) if not names.is_empty() else "Needs a form to wake its flavors" if asleep else ""
	label.modulate = GOLD if not names.is_empty() else StationSlot.FORM


func _tell_story() -> void:
	_clear(story_list)
	var dish := Data.dish_of(selected)
	_story_title.text = "What this %s does" % Data.dish_name(dish)
	var lines := _cooking.story(dish)
	for line in lines:
		var shown := StationLine.new()
		shown.setup(line)
		story_list.add_child(shown)
	if lines.is_empty():
		var tip := _label("Nothing yet.", 13)
		if dish in ["main_dish", "appetizer"]:
			tip.text = "Start with a form: it changes how you attack. Flavors then add what happens."
		elif dish != "drink":
			tip.text = "Every flavor works here by itself."
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.modulate.a = 0.75
		story_list.add_child(tip)


func _list_combos() -> void:
	_clear(combo_list)
	var dish := Data.dish_of(selected)
	var combos := _cooking.known_combos(dish)
	book_button.text = "Recipe book  %d / %d" % [_cooking.recipes_cooked(), _cooking.book().size()]
	for id in _cooking.told_recipes(dish):
		var about := _cooking.page(id)
		var hint := StationLine.new()
		hint.setup({"kind": "page", "ingredients": about.ingredients.filter(func(one: String) -> bool: return one != ""),
				"text": "%s: %s and one more. \"%s\"" % [about.name, "these" if Data.mix_trait(id).is_empty() else " + ".join(about.names.filter(func(one: String) -> bool: return one != "?")), about.text]})
		combo_list.add_child(hint)
	_combo_title.text = "Combos you know (%d)" % combos.size() if not combos.is_empty() else "No combos known here yet"
	for combo in combos:
		var card := ComboCard.new()
		card.setup(_cooking, combo)
		style_button(card, Color(0.31, 0.22, 0.12))
		card.pressed.connect(_place_combo.bind(combo), CONNECT_DEFERRED)
		combo_list.add_child(card)
	var found := _label("In all dishes: %d of %d mixes and %d of %d reactions found" % [_cooking.known_mixes.size() - _cooking.recipes_cooked(), Data.all_mixes().size() - Data.twists.recipes.size(), _cooking.known_reactions.size(), Data.reactions.size()], 12)
	found.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	found.modulate.a = 0.6
	combo_list.add_child(found)


## Then goes on to the dish's next empty slot.
func _place_combo(combo: Dictionary) -> void:
	if not _cooking.place_combo(combo):
		return
	for slot in Data.slots:
		if Data.dish_of(slot) == combo.dish and not _cooking.slotted.has(slot) and not _cooking.choices(slot).is_empty():
			select(slot)
			return


## What makes something with the rest of the dish comes first, then a form if the dish has none.
func _list_choices() -> void:
	_clear(choice_list)
	var choices := _cooking.choices(selected)
	var dish := Data.dish_of(selected)
	var needs_form := dish in ["main_dish", "appetizer"] and not _cooking.has_moment(dish)
	var worth := {}
	for item in choices:
		var makes := _cooking.new_reactions_with(item, selected).size() + _cooking.mix_hints(item, selected).size()
		worth[item] = makes * 2 + int(needs_form and _cooking.role(item, selected) == "form")
	var order := choices.duplicate()
	order.sort_custom(func(a: String, b: String) -> bool: return worth[a] > worth[b] or (worth[a] == worth[b] and choices.find(a) < choices.find(b)))
	var can_reduce := false
	for item in order:
		var card := StationCard.new()
		card.setup(_cooking, item, selected)
		style_button(card, Color(str(Data.ingredient_of(item).color)).darkened(0.68))
		card.pressed.connect(_choose.bind(item), CONNECT_DEFERRED)  # the card is replaced right after
		choice_list.add_child(card)
		if card.reduce_button != null:
			can_reduce = true
			style_button(card.reduce_button, Color(0.5, 0.33, 0.12))
			card.reduce_button.pressed.connect(_reduce.bind(item), CONNECT_DEFERRED)
	_choice_title.text = "%s: %s" % [Data.dish_name(dish), Data.type_of(selected).capitalize()]
	_choice_note.text = Pad.words("{pick} one to put it in.") if not choices.is_empty() else "Nothing you have fits here."
	_put_back.visible = _cooking.slotted.has(selected)
	if _put_back.visible:
		_put_back.text = "Put back %s" % Data.item_name(_cooking.slotted[selected])
		_choice_note.text = Pad.words("{pick} one to swap it in.") if not choices.is_empty() else "Nothing else you have fits here."
	if _cooking.is_cooked(selected):
		_put_back.visible = false
		_choice_note.text = "Your %s is cooked, so its ingredients stay as they are. You can only throw it out." % Data.dish_name(dish)
	if can_reduce:
		_choice_note.text += " %d > 1 cooks that many down into a better one." % int(Data.balance.refine.reduce)


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("item") and data.from != ""


func _drop_data(_at: Vector2, data: Variant) -> void:
	_cooking.take_out(data.from)
