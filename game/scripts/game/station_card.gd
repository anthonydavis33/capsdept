extends Button
## One choice for the selected slot, with what it would do there. Click it, or drag it onto any slot.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const StationSlot := preload("res://scripts/game/station_slot.gd")
const LONG_HINT := 38  # characters that fit on one line

var item: String
var hint := Label.new()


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
	var title := Label.new()
	title.text = "%s  x%d" % [Data.item_name(item), cooking.count(item)]
	title.add_theme_font_size_override("font_size", 16)
	texts.add_child(title)
	var does := cooking.hint(item, slot)
	hint.modulate = StationSlot.hint_color(does)
	hint.text = "???  Eat it here to find out" if does == "???" else does
	for reaction in cooking.new_reactions_with(item, slot):
		hint.text += ", makes %s!" % Data.reactions[reaction].name
	for mix in cooking.mix_hints(item, slot):
		hint.text += ", " + mix
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	texts.add_child(hint)
	custom_minimum_size = Vector2(0, 50 + 18 * mini(hint.text.length() / LONG_HINT, 5))


func _get_drag_data(_at: Vector2) -> Variant:
	set_drag_preview(StationSlot.make_preview(item))
	return {"item": item, "from": ""}
