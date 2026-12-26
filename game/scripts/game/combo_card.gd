extends Button
## One combination you know, for one dish. Clicking it puts the ingredients in.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")


func setup(cooking: Cooking, combo: Dictionary) -> void:
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(0, 50)
	var row := HBoxContainer.new()
	row.set_anchors_preset(PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -8
	row.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(row)
	var names: Array[String] = []
	for id: String in combo.ingredients:
		names.append(Data.ingredients[id].name)
		var icon_rect := TextureRect.new()
		icon_rect.texture = Data.icon(id)
		icon_rect.texture_filter = TEXTURE_FILTER_NEAREST
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon_rect.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(icon_rect)
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", -2)
	row.add_child(texts)
	var title := Label.new()
	title.text = " + ".join(names)
	title.add_theme_font_size_override("font_size", 14)
	texts.add_child(title)
	var note := Label.new()
	note.add_theme_font_size_override("font_size", 13)
	texts.add_child(note)
	if combo.has("mix"):
		var does := Label.new()
		does.text = Data.mix_text(combo.mix)
		does.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		does.add_theme_font_size_override("font_size", 12)
		does.modulate = Color(1, 1, 1, 0.75)
		texts.size_flags_horizontal = SIZE_EXPAND_FILL
		texts.add_child(does)
		custom_minimum_size.y = 84
	var missing := cooking.missing_for(combo)
	note.text = "in " + Data.dish_name(combo.dish)
	note.modulate = Color(0.6, 1.0, 0.6)
	if cooking.is_placed(combo):
		disabled = true
		note.text = "Already in " + Data.dish_name(combo.dish)
	elif not missing.is_empty():
		disabled = true
		note.text += ", needs more " + " and ".join(missing.map(func(id: String) -> String: return Data.ingredients[id].name))
		note.modulate = Color(1.0, 0.7, 0.3)
