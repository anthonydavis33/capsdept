extends PanelContainer
## One sub-slot. It only shows what Cooking says is in it, so it can't disagree with the rules.
## Drag data is {"item": String, "from": slot, or "" for stock}.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")

const EMPTY := Color(0.17, 0.18, 0.21)
const FILLED := Color(0.24, 0.36, 0.27)
const NOTHING := Color(0.11, 0.115, 0.135)
const BORDER := Color(1.0, 0.85, 0.3)
const OPEN := Color(0.2, 0.42, 0.62)
const HINT_LINES := 3  # more would stretch the row. Hovering shows all of it.

signal chosen

var slot: String
var selected := false:
	set(value):
		selected = value
		_style.set_border_width_all(3 if value else 0)
var _cooking: Cooking
var _style := StyleBoxFlat.new()
var _icon := TextureRect.new()
var _type := Label.new()
var _name := Label.new()
var _hint := Label.new()


func setup(cooking: Cooking, which: String) -> void:
	_cooking = cooking
	slot = which
	custom_minimum_size = Vector2(84, 82)
	_style.set_corner_radius_all(6)
	_style.border_color = BORDER
	_style.set_content_margin_all(4)
	add_theme_stylebox_override("panel", _style)
	_icon.texture_filter = TEXTURE_FILTER_NEAREST
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = MOUSE_FILTER_IGNORE
	_icon.modulate.a = 0.3
	add_child(_icon)
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	add_child(box)
	for label: Label in [_type, _name, _hint]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 13 if label == _name else 11)
		box.add_child(label)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_constant_override("line_spacing", -3)
	_hint.max_lines_visible = HINT_LINES
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_type.text = Data.type_of(slot).capitalize()
	_type.modulate.a = 0.6
	_cooking.changed.connect(refresh)
	refresh()


func refresh() -> void:
	var item: String = _cooking.slotted.get(slot, "")
	tooltip_text = "" if item.is_empty() else "%s: %s" % [Data.item_name(item), _cooking.slot_hint(slot)]
	_icon.texture = null if item.is_empty() else Data.icon(item)
	_name.text = "" if item.is_empty() else Data.item_name(item)
	if item.is_empty():
		var kinds := {}
		for choice in _cooking.choices(slot):
			kinds[Data.ingredient_of(choice).name] = true
		_hint.text = "nothing fits" if kinds.is_empty() else "%d to try" % kinds.size()
		_hint.modulate = Color(1, 1, 1, 0.35 if kinds.is_empty() else 0.75)
		_style.bg_color = NOTHING if kinds.is_empty() else EMPTY
		return
	_hint.text = _cooking.slot_hint(slot)
	_hint.modulate = hint_color(_hint.text)
	_style.bg_color = FILLED


static func hint_color(hint: String) -> Color:
	if hint in ["No effect yet", "Adds nothing"]:
		return Color(1.0, 0.7, 0.3)
	return Color(0.7, 0.75, 1.0) if hint.begins_with("???") else Color(0.6, 1.0, 0.6)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			chosen.emit()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			chosen.emit()
			_cooking.take_out(slot)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN and _can_drop_data(Vector2.ZERO, get_viewport().gui_get_drag_data()):
		_style.bg_color = OPEN
	elif what == NOTIFICATION_DRAG_END and _cooking != null:
		refresh()


func _get_drag_data(_at: Vector2) -> Variant:
	if not _cooking.slotted.has(slot):
		return null
	var item := _cooking.slotted[slot]
	set_drag_preview(make_preview(item))
	return {"item": item, "from": slot}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("item") and data.from != slot and Data.fits(data.item, slot)


func _drop_data(_at: Vector2, data: Variant) -> void:
	if data.from == "":
		_cooking.place(data.item, slot)
	else:
		_cooking.move(data.from, slot)


static func make_preview(item: String) -> Control:
	var box := HBoxContainer.new()
	var icon := TextureRect.new()
	icon.texture = Data.icon(item)
	icon.custom_minimum_size = Vector2(48, 48)
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	box.add_child(icon)
	var label := Label.new()
	label.text = Data.item_name(item)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	box.add_child(label)
	return box
