extends Control
## The grindstone's screen: a head, a handle and a temper for the primary of the chef you are. Picking
## one you have puts it on. One you're missing can be bought with iron, and a temper is made here from
## Prime ingredients and a Spore. All rules live in RunState.

const Data := preload("res://scripts/core/data.gd")
const Spore := preload("res://scripts/core/spore.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Pad := preload("res://scripts/game/pad.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const Station := preload("res://scripts/game/station.gd")
const Feel := preload("res://scripts/game/feel.gd")
const SPORE_ART := preload("res://art/ui/spore.png")
const BACK := Color(0.08, 0.065, 0.06, 0.98)
const HAVE := Color(0.27, 0.21, 0.15)
const FITTED := Color(0.2, 0.42, 0.34)
const MISSING := Color(0.13, 0.12, 0.13)
const BUY := Color(0.36, 0.28, 0.12)
const SPORE := Color(0.16, 0.24, 0.36)
const MAKE := Color(0.2, 0.5, 0.28)
const LEAVE := Color(0.42, 0.24, 0.2)
const SOFT := Color(0.8, 0.77, 0.72)
const PICTURE := 84.0

signal closed
signal changed  # saved at once

var making := ""  # the temper you're making, or ""
var items: Array[String] = []  # picked for it
var spore := {}  # picked for it
var lists: Array[VBoxContainer] = [VBoxContainer.new(), VBoxContainer.new(), VBoxContainer.new()]
var make_button := Button.new()
var close_button := Button.new()
var _run: RunState
var _titles: Array[Label] = []
var _picture := TextureRect.new()
var _name := Label.new()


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
	page.add_child(_label("The grindstone", 26))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	page.add_child(top)
	_picture.texture_filter = TEXTURE_FILTER_NEAREST
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size = Vector2(PICTURE * 1.8, PICTURE)
	top.add_child(_picture)
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.add_theme_font_size_override("font_size", 18)
	top.add_child(_name)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(columns)
	for list in lists:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		column.custom_minimum_size.x = 370
		column.add_theme_constant_override("separation", 8)
		columns.add_child(column)
		var title := _label("", 18)
		_titles.append(title)
		column.add_child(title)
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		list.size_flags_horizontal = SIZE_EXPAND_FILL
		scroll.add_child(list)
		column.add_child(scroll)
	var below := HBoxContainer.new()
	below.add_theme_constant_override("separation", 16)
	page.add_child(below)
	close_button.pressed.connect(func() -> void: go_back(), CONNECT_DEFERRED)
	make_button.pressed.connect(_make, CONNECT_DEFERRED)
	for button: Button in [close_button, make_button]:
		button.custom_minimum_size = Vector2(360, 48)
		button.focus_mode = FOCUS_NONE
		Station.style_button(button, MAKE if button == make_button else LEAVE)
		below.add_child(button)
	add_child(PadCursor.new())


func _label(text: String, font_size: int, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.modulate = color
	return label


func open() -> void:
	making = ""
	refresh()


func show_keys() -> void:
	refresh()


## Out of making a temper first, then out of the screen.
func go_back() -> void:
	if making == "":
		closed.emit()
	else:
		making = ""
		refresh()


## On to the next thing that is missing.
func pad_home() -> Control:
	if making != "" and not make_button.disabled:
		return make_button
	var list := lists[1] if making != "" and items.size() == int(Data.parts.primes) else lists[0]
	for child in list.get_children():
		if child is Button:
			return child
	return close_button


func refresh() -> void:
	for list in lists:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	var weapon := _run.weapon("main_dish")
	_picture.texture = Data.weapon_art(_run.weapon_id("main_dish"))
	_name.text = "%s's %s: %s\n%s handle: %s. %s: %s.\nIron: %d. A part you already have melts into one." % [Data.chefs[_run.chef].name, weapon.name, weapon.about,
			_run.handle().name, _run.handle().about, _run.temper().name, _run.temper().about, _run.iron]
	make_button.visible = making != ""
	close_button.text = Pad.words("Done  ({back})" if making == "" else "Back  ({back})")
	if making == "":
		_show_parts()
	else:
		_show_making()


func _show_parts() -> void:
	var whats: Array[String] = ["head", "handle", "temper"]
	for i in 3:
		_titles[i].text = ["Head: what the attack does", "Handle: how it handles", "Temper: the element it has"][i]
		for part in _run.choices_of(whats[i]):
			lists[i].add_child(_part_button(part))
	lists[0].add_child(_label("Minibosses leave these, and whatever guards a torn page.", 14, SOFT))
	lists[1].add_child(_label("Elite rooms leave these.", 14, SOFT))


## What a part you're missing does stays a mystery, until you could buy it.
func _part_button(part: String) -> Button:
	var about := Data.part_about(part)
	if _run.has_part(part):
		var is_on: bool = _run.fitted(part.get_slice("/", 0)) == part.get_slice("/", 1)
		return _button(Data.part_art(part), "%s%s\n%s" % [about.name, "  (on)" if is_on else "", about.about], FITTED if is_on else HAVE, _fit.bind(part))
	if part.begins_with("temper/"):
		var kind := part.get_slice("/", 1)
		return _button(Data.part_art(part), "Make: %s\n%s" % [about.name, about.about], BUY, _start_making.bind(kind))
	var price := RunState.price(part)
	if _run.iron >= price:
		return _button(Data.part_art(part), "%s, for %d iron\n%s" % [about.name, price, about.about], BUY, _buy.bind(part))
	var locked := _button(null, "???\n%d iron, or find it" % price, MISSING, func() -> void: pass)
	locked.disabled = true
	return locked


func _show_making() -> void:
	var temper: Dictionary = Data.parts.tempers[making]
	var most := int(Data.parts.primes)
	_titles[0].text = "1. Pick %d Prime ones  (%d of %d)" % [most, items.size(), most]
	_titles[1].text = "2. A Spore with %s in it" % temper.name
	_titles[2].text = "3. A %s temper" % temper.name
	var food := _run.tempering(making)
	for item in food:
		var used := items.count(item)
		var button := _button(Data.icon(item), "%s  x%d%s" % [Data.item_name(item), _run.cooking.count(item), "\n%d picked" % used if used > 0 else ""], FITTED if used > 0 else HAVE, _pick.bind(item))
		button.disabled = items.size() >= most or used >= _run.cooking.count(item)
		lists[0].add_child(button)
	if not items.is_empty():
		lists[0].add_child(_button(null, "Put them back", LEAVE, _put_back))
	if food.is_empty():
		lists[0].add_child(_label("You have no Prime ones that suit it.", 15, SOFT))
	var suited: Array[String] = []
	for id: String in Data.ingredients:
		if RunState.suits(id, making) and _run.cooking.known.keys().any(func(key: String) -> bool: return key.get_slice("/", 0) == id):
			suited.append(Data.ingredients[id].name)
	lists[0].add_child(_label("Those that protect from it will do%s" % (": %s." % ", ".join(suited) if not suited.is_empty() else "."), 14, SOFT))
	var there := _run.tempering_spores(making)
	for one in there:
		lists[1].add_child(_button(SPORE_ART, "%s\n%s\n%s" % [Spore.title(one), Spore.mod_names(one), Spore.roll_names(one)], FITTED if is_same(one, spore) else SPORE, _pick_spore.bind(one)))
	if there.is_empty():
		lists[1].add_child(_label("You have no Spore with \"%s\" among its percentages. Boss Spores don't work, and one that is planted has to be dug up first." % Data.elements.kinds[making].name, 15, SOFT))
	lists[2].add_child(_label("%s: %s." % [temper.name, temper.about], 17, Color(str(Data.elements.kinds[making].color))))
	lists[2].add_child(_label("Yours for good, for every chef. The ingredients and the Spore are used up.", 15, SOFT))
	make_button.text = "Make it"
	make_button.disabled = items.size() < most or spore.is_empty()


func _fit(part: String) -> void:
	if _run.fit(part):
		Feel.sound("block", 1.4)
		changed.emit()
	refresh()


func _buy(part: String) -> void:
	if _run.buy_part(part):
		_fit(part)
	refresh()


func _start_making(kind: String) -> void:
	making = kind
	items.clear()
	spore = {}
	refresh()


func _pick(item: String) -> void:
	items.append(item)
	refresh()


func _put_back() -> void:
	items.clear()
	refresh()


func _pick_spore(which: Dictionary) -> void:
	spore = {} if is_same(spore, which) else which
	refresh()


func _make() -> void:
	if _run.make_temper(making, items, spore):
		var part := "temper/" + making
		making = ""
		_fit(part)
	refresh()


func _button(picture: Texture2D, text: String, color: Color, pressed: Callable) -> Button:
	var button := Button.new()
	button.icon = picture
	button.texture_filter = TEXTURE_FILTER_NEAREST
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = 56
	button.add_theme_font_size_override("font_size", 14)
	Station.style_button(button, color)
	button.pressed.connect(pressed, CONNECT_DEFERRED)
	return button
