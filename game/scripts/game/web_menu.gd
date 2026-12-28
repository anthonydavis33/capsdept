extends Control
## The web of passives. Every chef has their own way through it. Pointing at one tells what it does,
## and a click learns it or gives its point back. All rules live in Web and RunState.

const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Web := preload("res://scripts/core/web.gd")
const Pad := preload("res://scripts/game/pad.gd")
const PadCursor := preload("res://scripts/game/pad_cursor.gd")
const Station := preload("res://scripts/game/station.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const BACK := Color(0.07, 0.05, 0.08, 0.98)
const GLOW := Color(0.55, 0.95, 0.8)
const GOLD := Color(1.0, 0.85, 0.4)
const SOFT := Color(0.8, 0.78, 0.82)
const FAR := Color(0.13, 0.11, 0.15)
const NEAR := Color(0.2, 0.24, 0.25)
const LEARNED := Color(0.22, 0.45, 0.38)
const BUTTON := Color(0.42, 0.24, 0.2)
const MIDDLE := Vector2(400, 392)  # of the web, on the screen
const KNOT := Vector2(50, 50)
## Around the middle of the web: how far out, and how far to the side.
const PLACES: Array[Vector2] = [Vector2(345, 0), Vector2(282, -52), Vector2(282, 52), Vector2(214, -98), Vector2(214, 98), Vector2(192, 0), Vector2(124, 0)]
const MIDDLE_OUT := 60.0
const SIDE_WIDTH := 400.0

signal closed

var knots: Dictionary[String, Button] = {}
var spots: Dictionary[String, Vector2] = {}
var forget_button := Button.new()
var close_button := Button.new()
var shown := ""  # the one the text is about
var _run: RunState
var _cursor := PadCursor.new()
var _title := Label.new()
var _points := Label.new()
var _bar := ProgressBar.new()
var _grow := Label.new()
var _name := Label.new()
var _text := Label.new()
var _state := Label.new()
var _portrait := Sprite2D.new()


func setup(run: RunState) -> void:
	_run = run
	mouse_filter = MOUSE_FILTER_STOP
	_place_knots()
	var side := VBoxContainer.new()
	side.set_anchors_preset(PRESET_RIGHT_WIDE)
	side.offset_left = -SIDE_WIDTH - 40.0
	side.offset_right = -40.0
	side.offset_top = 36.0
	side.offset_bottom = -32.0
	side.add_theme_constant_override("separation", 8)
	add_child(side)
	_add_label(side, _title, 26, Color.WHITE)
	_add_label(side, _points, 17, GOLD)
	_bar.custom_minimum_size.y = 12
	_bar.show_percentage = false
	for part: String in ["background", "fill"]:
		var style := StyleBoxFlat.new()
		style.bg_color = GLOW if part == "fill" else FAR
		style.set_corner_radius_all(5)
		_bar.add_theme_stylebox_override(part, style)
	side.add_child(_bar)
	_add_label(side, _grow, 14, SOFT)
	side.add_child(HSeparator.new())
	_add_label(side, _name, 22, Color.WHITE)
	_add_label(side, _text, 16, Color.WHITE)
	_add_label(side, _state, 15, GLOW)
	var space := Control.new()
	space.size_flags_vertical = SIZE_EXPAND_FILL
	side.add_child(space)
	forget_button.text = "Take all points back"
	forget_button.pressed.connect(_forget_all, CONNECT_DEFERRED)
	close_button.pressed.connect(func() -> void: closed.emit())
	for button: Button in [forget_button, close_button]:
		button.custom_minimum_size.y = 46
		button.focus_mode = FOCUS_NONE
		Station.style_button(button, BUTTON if button == close_button else NEAR)
		side.add_child(button)
	_portrait.texture_filter = TEXTURE_FILTER_NEAREST
	add_child(_portrait)
	add_child(_cursor)


func _add_label(to: Container, label: Label, font_size: int, color: Color) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.modulate = color
	to.add_child(label)


## Corners at the bottom left, the top and the bottom right, in the order of the data.
static func _way_of(corner: int) -> Vector2:
	return Vector2.from_angle(deg_to_rad(150.0 + 120.0 * corner))


func _place_knots() -> void:
	var web := Data.passives
	var corners: Array = web.corners.keys()
	for i in corners.size():
		var out := _way_of(i)
		for j in PLACES.size():
			spots[web.corners[corners[i]][j]] = MIDDLE + out * PLACES[j].x + out.orthogonal() * -PLACES[j].y
		spots[web.middle[corners[i]]] = MIDDLE + out * MIDDLE_OUT
	for i in corners.size():
		var from := spots[web.corners[corners[i]][4]]
		var to := spots[web.corners[corners[(i + 1) % corners.size()]][3]]
		for j in 3:
			spots[web.bridges[i][j]] = from.lerp(to, (j + 1) / 4.0)
	for id: String in spots:
		var knot := Button.new()
		knot.icon = load("res://art/%s.png" % web.passives[id].icon)
		knot.expand_icon = true
		knot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		knot.texture_filter = TEXTURE_FILTER_NEAREST
		knot.focus_mode = FOCUS_NONE
		knot.size = KNOT
		knot.position = spots[id] - KNOT / 2.0
		knot.pressed.connect(_switch.bind(id), CONNECT_DEFERRED)
		knot.mouse_entered.connect(_show.bind(id))
		knots[id] = knot
		add_child(knot)


func open() -> void:
	shown = Web.start_of(_run.chef)
	refresh()


func show_keys() -> void:
	refresh()


## The first one to learn, or where this chef starts.
func pad_home() -> Control:
	return knots[shown] if shown != "" else knots[Web.start_of(_run.chef)]


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	if Pad.used and is_instance_valid(_cursor.current) and not _cursor._goes_home:
		var id: Variant = knots.find_key(_cursor.current)
		if id != null and id != shown:
			_show(id)
	queue_redraw()


func _show(id: String) -> void:
	shown = id
	refresh()


func _switch(id: String) -> void:
	shown = id
	if _run.switch_passive(id):
		Feel.sound("block", 1.6 if _run.has_passive(id) else 0.9)
	refresh()


func _forget_all() -> void:
	_run.forget_all()
	refresh()


func refresh() -> void:
	var path := _run.path()
	var left := _run.points_left()
	_title.text = "The web of %s" % Data.chefs[_run.chef].name
	_points.text = "%d of %d learned%s" % [path.size(), _run.passive_points(), ", %d to go" % left if left > 0 else ""]
	var next := Web.progress(_run.growth())
	_bar.visible = not next.is_empty()
	if next.is_empty():
		_grow.text = "It can't grow any further. Choose well."
	else:
		_bar.max_value = next[1]
		_bar.value = next[0]
		_grow.text = "Clear rooms, beat minibosses, and above all, find out what food does. The web grows from it, and all chefs share what it's worth."
	for id: String in knots:
		_style(knots[id], id, path)
	_tell()
	forget_button.disabled = path.is_empty()
	close_button.text = Pad.words("Back to the kitchen  ({back})")
	_portrait.position = MIDDLE + _way_of(Data.passives.corners.keys().find(_run.chef)) * 345.0 + Vector2(-66 if _run.chef != "portobello" else 66, 0)
	Fighter.dress(_portrait, _run.chef)
	_portrait.offset = Vector2.ZERO
	_portrait.frame = Fighter.direction_frame(Vector2.DOWN)
	queue_redraw()


func _style(knot: Button, id: String, path: Array[String]) -> void:
	var learned := id in path
	var near := Web.is_next(path, _run.chef, id)
	for state: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = LEARNED if learned else NEAR if near else FAR
		if state != "normal":
			style.bg_color = style.bg_color.lightened(0.15)
		style.set_corner_radius_all(25)
		style.set_border_width_all(3 if learned or near else 1)
		style.border_color = GOLD if learned else GLOW if near and _run.points_left() > 0 else Color(1, 1, 1, 0.25)
		style.set_content_margin_all(8)
		knot.add_theme_stylebox_override(state, style)
	var paint := Color.WHITE if learned else Color(1, 1, 1, 0.85) if near else Color(0.6, 0.6, 0.65, 0.5)
	for color: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		knot.add_theme_color_override(color, paint)


func _tell() -> void:
	var passive := Web.passive(shown)
	_name.text = passive.name
	_text.text = passive.text
	var problem := _run.forget_problem(shown) if _run.has_passive(shown) else _run.learn_problem(shown)
	_state.modulate = GLOW if problem == "" else SOFT
	if problem != "":
		_state.text = ("Learned. " if _run.has_passive(shown) else "") + problem
	else:
		_state.text = Pad.words("Learned. {pick} it to take the point back." if _run.has_passive(shown) else "{pick} it to learn it.")


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	if _run == null:
		return
	var path := _run.path()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 350.0)
	for id: String in Web.links:
		for other: String in Web.links[id]:
			if id > other:
				continue
			var both := id in path and other in path
			var one := id in path or other in path
			draw_line(spots[id], spots[other], Color(0, 0, 0, 0.5), 7.0)
			draw_line(spots[id], spots[other], GOLD if both else Color(GLOW, 0.35 + 0.3 * pulse) if one and _run.points_left() > 0 else Color(1, 1, 1, 0.16), 3.0 if both else 2.0)
	var font := ThemeDB.fallback_font
	var corners: Array = Data.passives.corners.keys()
	for i in corners.size():
		var spot := MIDDLE + _way_of(i) * 345.0
		var mine: bool = corners[i] == _run.chef
		var words := "%s: %s" % [Data.chefs[corners[i]].name, Data.passives.about[corners[i]].to_lower()]
		var at := spot + (Vector2(40, 6) if i == 1 else Vector2(-100, 52))
		draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT if i == 1 else HORIZONTAL_ALIGNMENT_CENTER, 200.0, 16, GOLD if mine else SOFT)
