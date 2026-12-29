extends Control
## What is left of the First Cookbook: a page for each recipe, in chapters. Empty ones are still out
## there, a torn page has all but one ingredient, and cooking it mends it. What is on a page comes from Cooking.page.

const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const BlankPage := preload("res://scripts/game/blank_page.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Pad := preload("res://scripts/game/pad.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const Station := preload("res://scripts/game/station.gd")
const StationLine := preload("res://scripts/game/station_line.gd")
const BACK := Color(0.16, 0.09, 0.07, 0.99)
const PAPER := Color(0.93, 0.86, 0.71)
const EMPTY := Color(0.93, 0.86, 0.71, 0.16)
const INK := Color(0.24, 0.13, 0.09)
const RIDDLE := Color(0.5, 0.2, 0.1)
const PALE := Color(1.0, 0.93, 0.8, 0.5)
const LINE_WIDTH := 260.0
const IN_ROW := 6  # at most, and then the lines are shorter
const NARROW := 172.0

signal closed
signal written  # a page of your own

var pages: Array[Control] = []
var chapters := VBoxContainer.new()
var close_button := Button.new()
var turn_button := Button.new()
var sheet := 0  # which chapters are open
var blank: BlankPage  # while the last sheet of a whole book is open
var _run: RunState
var _cooking: Cooking
var _count := Label.new()


func setup(run: RunState) -> void:
	_run = run
	_cooking = run.cooking
	var back := ColorRect.new()
	back.color = BACK
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16 if side in ["top", "bottom"] else 24)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	margin.add_child(page)
	var top := HBoxContainer.new()
	page.add_child(top)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation", 0)
	top.add_child(heading)
	heading.add_child(_label("The First Cookbook", 26, Color.WHITE))
	_count.add_theme_font_size_override("font_size", 14)
	_count.modulate.a = 0.75
	_count.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(_count)
	close_button.custom_minimum_size = Vector2(200, 44)
	close_button.focus_mode = FOCUS_NONE
	Station.style_button(close_button, Station.RED)
	close_button.pressed.connect(func() -> void: closed.emit())
	turn_button.custom_minimum_size = Vector2(200, 44)
	turn_button.focus_mode = FOCUS_NONE
	Station.style_button(turn_button, Station.GOLD.darkened(0.55))
	turn_button.pressed.connect(turn)
	top.add_theme_constant_override("separation", 12)
	top.add_child(turn_button)
	top.add_child(close_button)
	chapters.size_flags_vertical = SIZE_EXPAND_FILL
	chapters.add_theme_constant_override("separation", 2)
	page.add_child(chapters)
	add_child(PadCursor.new())


func show_keys() -> void:
	close_button.text = Pad.words("Close the book  ({back})")


func sheets() -> int:
	return 1 + int(_cooking.chapters().back().sheet) + int(_has_blank())


## Behind the last chapter, once everything before it is mended.
func _has_blank() -> bool:
	return _cooking.is_whole()


func turn() -> void:
	sheet = (sheet + 1) % sheets()
	Feel.sound("throw", 1.4)
	_show_sheet()


func pad_home() -> Control:
	if blank != null and is_instance_valid(blank.last) and blank.last.is_visible_in_tree():
		return blank.last
	return close_button


func open() -> void:
	show_keys()
	_show_sheet()


func _show_sheet() -> void:
	sheet = mini(sheet, sheets() - 1)
	turn_button.text = "Turn the page  (%d of %d)" % [sheet + 1, sheets()]
	for child in chapters.get_children():
		chapters.remove_child(child)
		child.queue_free()
	pages.clear()
	blank = null
	if _has_blank() and sheet == sheets() - 1:
		_open_blank()
	var here: Array = _cooking.chapters().filter(func(chapter: Dictionary) -> bool: return int(chapter.sheet) == sheet)
	for chapter: Dictionary in here:
		_add_chapter(chapter, IN_ROW if here.size() > 1 else 3)
	_count.text = "%s\n%d of %d pages mended.%s" % [Data.story.whole if _cooking.recipes_cooked() == _cooking.book().size() else Data.story.foreword, _cooking.recipes_cooked(), _cooking.book().size(),
			"" if _run.longest_table == 0 else "  The Long Table: %d course%s." % [_run.longest_table, "" if _run.longest_table == 1 else "s"]]


func _open_blank() -> void:
	blank = BlankPage.new()
	blank.setup(_cooking)
	blank.written.connect(func() -> void:
		_show_sheet()
		written.emit())
	chapters.add_child(blank)


## Its piece of the story comes with its last page.
func _add_chapter(chapter: Dictionary, columns: int) -> void:
	var mended := _cooking.mended(chapter.recipes)
	var heading := _label("%s   %s" % [chapter.name, chapter.text if mended == chapter.recipes.size() else "%d of %d" % [mended, chapter.recipes.size()]], 15, Station.GOLD if mended == chapter.recipes.size() else PALE)
	chapters.add_child(heading)
	var row: HBoxContainer
	for i: int in chapter.recipes.size():
		if i % columns == 0:
			row = HBoxContainer.new()
			row.size_flags_vertical = SIZE_EXPAND_FILL
			row.add_theme_constant_override("separation", 12)
			chapters.add_child(row)
		var one := _page(_cooking.page(chapter.recipes[i]), NARROW if chapter.recipes.size() > 4 and columns > 4 else LINE_WIDTH)
		pages.append(one)
		row.add_child(one)


func _page(about: Dictionary, wide: float) -> Control:
	var paper := PanelContainer.new()
	paper.size_flags_horizontal = SIZE_EXPAND_FILL
	paper.size_flags_vertical = SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER if about.is_told else EMPTY
	style.border_color = Station.GOLD if about.is_known else INK
	style.set_border_width_all(3 if about.is_known else 0)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	paper.add_theme_stylebox_override("panel", style)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 2)
	paper.add_child(all)
	if not about.is_told:
		all.alignment = BoxContainer.ALIGNMENT_CENTER
		var secret := _label("???", 26, PALE, wide)
		secret.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		all.add_child(secret)
		if about.text != "":
			var where := _label(about.text, 13, PALE, wide)
			where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			all.add_child(where)
		return paper
	all.add_child(_label(about.name, 20, INK, wide))
	all.add_child(_label(" or ".join(about.dishes.map(Data.dish_name)), 13, Color(INK, 0.75), wide))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	all.add_child(row)
	for id: String in about.ingredients:
		row.add_child(_label("?", 25, RIDDLE) if id == "" else StationLine.picture(id, 36.0))
	all.add_child(_label(" + ".join(about.names), 13, INK, wide))
	all.add_child(_label(about.text + "." if about.is_known else "\"%s\"" % about.text, 14, INK if about.is_known else RIDDLE, wide))
	return paper


func _label(text: String, font_size: int, color: Color, wide: float = LINE_WIDTH) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if text.length() > 2:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = wide  # or it starts out as a very tall column
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label
