extends Button
## One combination you know, for one dish. Clicking it puts the ingredients in.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const StationLine := preload("res://scripts/game/station_line.gd")
const LONG := 34  # characters that fit on one line

var combo: Dictionary


func setup(cooking: Cooking, what: Dictionary) -> void:
	combo = what
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.set_anchors_preset(PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -6
	row.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(row)
	var names: Array[String] = []
	if combo.has("mix"):
		names = Data.mix_names(combo.mix)
	for id: String in combo.ingredients:
		if not combo.has("mix"):
			names.append(Data.ingredients[id].name)
		row.add_child(StationLine.picture(id, 30.0))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", -2)
	row.add_child(texts)
	var title := Label.new()
	title.text = " + ".join(names)
	title.add_theme_font_size_override("font_size", 14)
	texts.add_child(title)
	var height := 34.0
	for text: String in combo.texts:
		var does := Label.new()
		does.text = text.left(1).to_upper() + text.substr(1)
		does.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		does.add_theme_font_size_override("font_size", 12)
		does.modulate = Color(1.0, 0.92, 0.7)
		texts.add_child(does)
		height += 17.0 * ceili(text.length() / float(LONG - 4 * (combo.ingredients.size() - 1)))
	var missing := cooking.missing_for(combo)
	disabled = cooking.is_placed(combo) or not missing.is_empty()
	if disabled:
		var note := Label.new()
		note.text = "In your dish" if missing.is_empty() else "Needs more " + " and ".join(missing.map(_name_of))
		note.modulate = Color(0.6, 1.0, 0.6) if missing.is_empty() else Color(1.0, 0.7, 0.3)
		note.add_theme_font_size_override("font_size", 12)
		texts.add_child(note)
		height += 17.0
		row.modulate.a = 1.0 if missing.is_empty() else 0.6
	custom_minimum_size.y = height


## Of something that is missing, see Cooking.missing_for.
func _name_of(id: String) -> String:
	if " " not in id:
		return Data.ingredients[id].name
	var on := id.get_slice(" ", 1)
	return "%s %s" % [Data.traits.traits[id.get_slice(" ", 0)].name, "food" if on == "" else Data.ingredients[on].name]
