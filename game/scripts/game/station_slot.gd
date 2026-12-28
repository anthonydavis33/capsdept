extends PanelContainer
## One sub-slot. It only shows what Cooking says is in it, so it can't disagree with the rules.
## Drag data is {"item": String, "from": slot, or "" for stock}.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")

const EMPTY := Color(0.2, 0.165, 0.155)
const FILLED := Color(0.3, 0.24, 0.19)
const NOTHING := Color(0.125, 0.105, 0.1)
const BORDER := Color(1.0, 0.85, 0.3)
const OPEN := Color(0.2, 0.42, 0.62)
const FORM := Color(1.0, 0.62, 0.25)
const FLAVOR := Color(0.45, 0.82, 1.0)
const ASLEEP := Color(0.5, 0.47, 0.46)
const SIZE := Vector2(63, 66)

signal chosen

var slot: String
var selected := false:
	set(value):
		selected = value
		_style.set_border_width_all(3 if value else 0)
var _cooking: Cooking
var _style := StyleBoxFlat.new()
var _icon := TextureRect.new()
var _name := Label.new()
var _mark := ColorRect.new()  # orange under a form, blue under a flavor, grey if that is asleep
var _note := Label.new()


func setup(cooking: Cooking, which: String) -> void:
	_cooking = cooking
	slot = which
	custom_minimum_size = SIZE
	_style.set_corner_radius_all(6)
	_style.border_color = BORDER
	_style.set_content_margin_all(4)
	_style.content_margin_left = 1
	_style.content_margin_right = 1
	add_theme_stylebox_override("panel", _style)
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 1)
	add_child(box)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", 11)
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(_name)
	_icon.texture_filter = TEXTURE_FILTER_NEAREST
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = MOUSE_FILTER_IGNORE
	_icon.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(_icon)
	_note.add_theme_font_size_override("font_size", 17)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.set_anchors_preset(PRESET_FULL_RECT)
	_icon.add_child(_note)
	_mark.custom_minimum_size.y = 4
	_mark.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(_mark)
	_cooking.changed.connect(refresh)
	refresh()


func refresh() -> void:
	var item: String = _cooking.slotted.get(slot, "")
	tooltip_text = "" if item.is_empty() else "%s: %s" % [Data.item_name(item), _cooking.slot_hint(slot)]
	if Data.trait_of(item) != "":
		tooltip_text += "\n%s." % Data.trait_text(item)
	_name.self_modulate = Color.WHITE if Data.trait_of(item) == "" else Data.item_color(item)
	_icon.texture = null if item.is_empty() else Data.icon(item)
	_name.text = Data.type_of(slot).capitalize() if item.is_empty() else Data.ingredient_of(item).name
	_name.modulate.a = 0.6 if item.is_empty() else 1.0
	_mark.color = Color.TRANSPARENT
	if item.is_empty():
		var empty := _cooking.choices(slot).is_empty()
		_note.text = "" if empty else "+"
		_note.modulate = Color(1, 1, 1, 0.45)
		_style.bg_color = NOTHING if empty else EMPTY
		return
	_note.text = "?" if _cooking.slot_hint(slot) == "???" else ""
	_note.modulate = Color(0.75, 0.8, 1.0)
	_icon.self_modulate.a = 0.45 if _note.text == "?" else 1.0
	_mark.color = role_color(_cooking, item, slot)
	_style.bg_color = FILLED


static func role_color(cooking: Cooking, item: String, where: String) -> Color:
	match cooking.role(item, where):
		"form": return FORM
		"flavor": return FLAVOR if cooking.has_moment(Data.dish_of(where)) else ASLEEP
	return Color.TRANSPARENT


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
	if not _cooking.slotted.has(slot) or _cooking.is_cooked(slot):
		return null
	var item := _cooking.slotted[slot]
	set_drag_preview(make_preview(item))
	return {"item": item, "from": slot}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("item") and data.from != slot and Data.fits(data.item, slot) and not _cooking.is_cooked(slot)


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
