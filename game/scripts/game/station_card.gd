extends Button
## One choice for the selected slot, with what it would do there. Click it, or drag it onto any slot.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const StationSlot := preload("res://scripts/game/station_slot.gd")
const LONG_HINT := 31  # characters that fit on one line

var item: String
var hint := Label.new()
var combo := Label.new()  # what it makes with the rest of the dish


func setup(cooking: Cooking, what: String, slot: String) -> void:
	item = what
	focus_mode = FOCUS_NONE
	# Lets drops on a card reach the station, which returns the item to stock.
	mouse_filter = MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.set_anchors_preset(PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -8
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(row)
	var icon_rect := TextureRect.new()
	icon_rect.texture = Data.icon(item)
	icon_rect.texture_filter = TEXTURE_FILTER_NEAREST
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon_rect.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(icon_rect)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", -2)
	row.add_child(texts)
	var top := HBoxContainer.new()
	top.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_child(top)
	var title := Label.new()
	title.text = "%s  x%d" % [Data.item_name(item), cooking.count(item)]
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	top.add_child(title)
	var role := cooking.role(item, slot)
	if role != "":
		var tag := Label.new()
		tag.text = role.to_upper()
		tag.modulate = StationSlot.FORM if role == "form" else StationSlot.FLAVOR
		tag.add_theme_font_size_override("font_size", 12)
		top.add_child(tag)
	var does := cooking.hint(item, slot)
	hint.modulate = StationSlot.hint_color(does)
	hint.text = "???  Eat it here to find out" if does == "???" else does
	var makes: Array[String] = []
	for reaction in cooking.new_reactions_with(item, slot):
		makes.append("makes %s!" % Data.reactions[reaction].name)
	makes.append_array(cooking.mix_hints(item, slot))
	if makes.is_empty() and role == "flavor" and does != "???":
		makes.append(asleep_text(cooking, item, slot))
	combo.visible = not makes.is_empty() and makes[0] != ""
	if combo.visible:
		combo.text = ", ".join(makes)
		combo.text = combo.text.left(1).to_upper() + combo.text.substr(1)
		combo.modulate = Color(1.0, 0.85, 0.3)
	var height := 32
	for label: Label in [hint, combo]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 13)
		texts.add_child(label)
		height += 18 * mini(1 + label.text.length() / LONG_HINT, 4) * int(label.visible)
	custom_minimum_size = Vector2(0, height)


## What its flavor would do, if this dish had a form.
static func asleep_text(cooking: Cooking, item: String, slot: String) -> String:
	var dish := Data.dish_of(slot)
	if cooking.has_moment(dish):
		return ""
	var flavor := Data.flavor_of(item.get_slice(":", 0), dish)
	return "With a form: %s" % Data.twist_text(flavor, Data.quality_of(item))


func _get_drag_data(_at: Vector2) -> Variant:
	set_drag_preview(StationSlot.make_preview(item))
	return {"item": item, "from": ""}
