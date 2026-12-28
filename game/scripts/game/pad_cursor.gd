extends Control
## Lets a controller work a menu that is made for the mouse: a frame around one button at a time,
## which the stick or the d-pad moves to the next one that way. A clicks it. A menu adds one on top of
## everything else, and may have:
##   pad_home()         where to go when it opens, and after a click made something new appear
##   pad_button(which)  for its other buttons (X, Y, LB, RB)
##   show_keys()        called when you switch between mouse and controller

const Pad := preload("res://scripts/game/pad.gd")
const FRAME := Color(1.0, 0.92, 0.55)
const DARK := Color(0.08, 0.04, 0.05)
const TILT := 0.5
const FIRST_WAIT := 0.35  # seconds until a held direction repeats
const NEXT_WAIT := 0.1
const ASIDE := 3.0  # how much worse it is to be off to the side
const NOT_IN_LINE := 10000.0  # only if nothing is straight that way
const SCROLL := 900.0  # pixels per second
const SETTLE := 3  # frames until new buttons are where they belong

var current: Control
var _spot := Vector2.ZERO  # where it was, in case that button is gone
var _way := Vector2i.ZERO
var _wait := 0.0
var _settle := 0
var _goes_home := false
var _was_open := false
var _was_used := false


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _is_on() -> bool:
	return Pad.used and is_visible_in_tree()


## Everything that can be clicked right now.
func targets() -> Array[Control]:
	var found: Array[Control] = []
	_collect(get_parent(), found)
	return found


func _collect(node: Node, found: Array[Control]) -> void:
	for child in node.get_children():
		if child is Control and child.visible and not child.is_queued_for_deletion():
			if (child is Button and not child.disabled) or child.has_signal("chosen"):
				found.append(child)
			_collect(child, found)


func _process(delta: float) -> void:
	var is_open := is_visible_in_tree()
	if is_open and (not _was_open or _was_used != Pad.used):
		_was_used = Pad.used
		if get_parent().has_method("show_keys"):
			get_parent().show_keys()
	if is_open and not _was_open:
		current = null
		_spot = Vector2.ZERO
		go_home()
		_way = _direction()  # still held from walking here
		_wait = FIRST_WAIT
	_was_open = is_open
	queue_redraw()
	if not _is_on():
		return
	_settle -= 1
	if _goes_home and _settle <= 0:
		_goes_home = false
		var home: Control = get_parent().pad_home() if get_parent().has_method("pad_home") else null
		if home != null:
			_go_to(home)
	if not _is_there(current):
		_go_to(_nearest(_spot))
	var way := _direction()
	_wait -= delta
	if way != _way:
		_way = way
		_wait = FIRST_WAIT
		move(way)
	elif way != Vector2i.ZERO and _wait <= 0.0:
		_wait = NEXT_WAIT
		move(way)
	if current == null:
		return
	if _settle > -SETTLE:
		var list := _list_of(current)
		if list != null:
			list.ensure_control_visible(current)
	_spot = current.get_global_rect().get_center()
	var tilt := Input.get_joy_axis(Pad.device, JOY_AXIS_RIGHT_Y)
	if absf(tilt) > TILT:
		var near := _list_of(current)
		if near != null:
			near.scroll_vertical += roundi(tilt * SCROLL * delta)


func _is_there(control: Variant) -> bool:
	return is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree() and not control.is_queued_for_deletion() and not (control is Button and control.disabled)


func _direction() -> Vector2i:
	var tilt := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if tilt.length() < TILT:
		return Vector2i.ZERO
	return Vector2i(signi(roundi(tilt.x * 10.0)), 0) if absf(tilt.x) > absf(tilt.y) else Vector2i(0, signi(roundi(tilt.y * 10.0)))


func _list_of(control: Control) -> ScrollContainer:
	var node := control.get_parent()
	while node != null and node != get_parent():
		if node is ScrollContainer:
			return node
		node = node.get_parent()
	return null


## Of another list, only what you can see.
func _is_reachable(control: Control) -> bool:
	var list := _list_of(control)
	return list == null or (current != null and list == _list_of(current)) or list.get_global_rect().has_point(control.get_global_rect().get_center())


func go_home() -> void:
	_goes_home = true
	_settle = SETTLE


func _go_to(control: Control) -> void:
	current = control
	_settle = maxi(_settle, 0)


## Rather something in a list than a button that ends it all.
func _nearest(spot: Vector2) -> Control:
	var best: Control = null
	var all := targets()
	var listed := all.filter(func(control: Control) -> bool: return _list_of(control) != null)
	for control: Control in (all if listed.is_empty() else listed):
		if best == null or control.get_global_rect().get_center().distance_to(spot) < best.get_global_rect().get_center().distance_to(spot):
			best = control
	return best


func move(way: Vector2i) -> void:
	if way == Vector2i.ZERO or current == null:
		return
	var from := current.get_global_rect()
	var best: Control = null
	var least := INF
	for control in targets():
		var to := control.get_global_rect()
		var between := to.get_center() - from.get_center()
		var ahead := between.dot(way)
		if control == current or ahead < 4.0 or not _is_reachable(control):
			continue
		var gap := Vector2(maxf(absf(between.x) - (from.size.x + to.size.x) / 2.0, 0.0), maxf(absf(between.y) - (from.size.y + to.size.y) / 2.0, 0.0))
		var along := gap.x if way.x != 0 else gap.y
		var aside := gap.y if way.x != 0 else gap.x
		if along <= 0.0 and aside > 0.0:
			continue  # beside it, not that way
		var cost := along + aside * ASIDE + (NOT_IN_LINE if aside > 0.0 else 0.0) + between.length() * 0.05
		if cost < least:
			least = cost
			best = control
	if best != null:
		_go_to(best)


func _input(event: InputEvent) -> void:
	Pad.notice(event)  # it may be the first thing you press
	if not _is_on() or not event is InputEventJoypadButton or not event.pressed:
		return
	if event.button_index == JOY_BUTTON_A:
		press()
	elif event.button_index in [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		if get_parent().has_method("pad_button"):
			get_parent().pad_button(event.button_index)
			go_home()
	else:
		return
	get_viewport().set_input_as_handled()


func press() -> void:
	if not _is_there(current):
		return
	if current is Button:
		current.pressed.emit()
	else:
		current.emit_signal("chosen")
	go_home()


func _draw() -> void:
	if not _is_on() or not _is_there(current) or _goes_home:
		return
	var box := current.get_global_rect()
	var list := _list_of(current)
	if list != null:
		box = box.intersection(list.get_global_rect().grow(3.0))
	box.position -= global_position
	box = box.grow(2.0)
	draw_rect(box.grow(2.0), DARK, false, 2.0)
	draw_rect(box, FRAME, false, 3.0)
