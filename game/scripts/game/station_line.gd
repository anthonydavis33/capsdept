extends PanelContainer
## One line about what a dish does, from Cooking.story: the ingredients behind it and the text.
## Also what a torn page says about a recipe for it.

const Data := preload("res://scripts/core/data.gd")
const StationSlot := preload("res://scripts/game/station_slot.gd")
const TITLES := {"form": "FORM", "flavor": "FLAVOR", "asleep": "FLAVOR, ASLEEP", "combo": "COMBO", "page": "TORN PAGE", "cooked": "COOKING", "numbers": ""}
const ICON := 28.0


static func color_of(kind: String) -> Color:
	return {"form": StationSlot.FORM, "flavor": StationSlot.FLAVOR, "combo": Color(1.0, 0.85, 0.3), "cooked": Color(0.56, 0.83, 0.42), "page": Color(0.93, 0.72, 0.5)}.get(kind, Color(0.6, 0.56, 0.54))


func setup(line: Dictionary) -> void:
	mouse_filter = MOUSE_FILTER_PASS
	var color := color_of(line.kind)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color, 0.1)
	style.border_color = color
	style.border_width_left = 3
	style.set_content_margin_all(5)
	style.content_margin_left = 9
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(row)
	for id: String in line.ingredients:
		row.add_child(picture(id))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", -3)
	row.add_child(texts)
	if TITLES[line.kind] != "":
		var title := Label.new()
		title.text = TITLES[line.kind]
		title.add_theme_font_size_override("font_size", 12)
		title.modulate = color
		texts.add_child(title)
	var text := Label.new()
	text.text = line.text
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 13)
	texts.add_child(text)
	modulate.a = 0.75 if line.kind == "asleep" else 1.0


static func picture(id: String, size: float = ICON) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = Data.icon(id)
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * size
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	return icon
