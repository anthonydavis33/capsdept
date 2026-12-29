extends Node2D
## Your page while the Host doesn't have it. It lies on the floor for a moment, and works for you as
## long as you hold it. Then it's called back.

const LIGHT := preload("res://art/effects/light.png")
const PAGE := preload("res://art/ui/torn_page.png")
const Fighter := preload("res://scripts/game/fighter.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Data := preload("res://scripts/core/data.gd")
const GLOW := Color(1.0, 0.85, 0.5)
const CALLED := Color(0.75, 0.35, 1.0)
const FLY_SECONDS := 0.5
const ABOVE := Vector2(0, -74)

enum State { FALLING, LYING, HELD, RETURNING }

var state := State.FALLING
var _page: Dictionary
var _host: Node2D
var _player: Fighter
var _back: Callable
var _from: Vector2
var _spot: Vector2
var _left := FLY_SECONDS
var _time := 0.0


func setup(page: Dictionary, host: Node2D, player: Fighter, spot: Vector2, back: Callable) -> void:
	_page = page
	_host = host
	_player = player
	_from = host.global_position + Vector2(0, -40)
	_spot = spot
	_back = back
	position = _from


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_host) or _host.is_queued_for_deletion():
		queue_free()
		return
	var rules: Dictionary = Data.own_page.host
	_time += delta
	_left -= delta
	match state:
		State.FALLING:
			var share := 1.0 - maxf(_left, 0.0) / FLY_SECONDS
			position = _from.lerp(_spot, share) + Vector2(0, -60.0 * sin(share * PI))
			if _left <= 0.0:
				_become(State.LYING, rules.lies)
		State.LYING:
			if _player.global_position.distance_to(position) <= rules.touch and not _player.vitals.is_dead():
				_pick_up()
			elif _left <= 0.0:
				_go_back()
		State.HELD:
			position = _player.global_position + ABOVE
			if _left <= 0.0:
				_go_back()
		State.RETURNING:
			position = _from.lerp(_host.global_position + Vector2(0, -40), 1.0 - maxf(_left, 0.0) / FLY_SECONDS)
			if _left <= 0.0:
				queue_free()
				_back.call()
	z_index = 2 if state != State.LYING else -1
	queue_redraw()


func _become(next: State, seconds: float) -> void:
	state = next
	_left = seconds


func _pick_up() -> void:
	_become(State.HELD, Data.own_page.host.keeps)
	Feel.found(_player, "%s is yours!" % _page.name, GLOW)
	_player.run.cooking.hold_page(_page)
	# Without a potion, what a Drink does would be worth nothing.
	if [_page.first, _page.second].any(func(id: String) -> bool: return Data.twists.recipes[id].get("dish", "") == "drink"):
		_player.run.potions = maxi(_player.run.potions, 1)


func _go_back() -> void:
	_player.run.cooking.hold_page({})
	_from = position
	Feel.sound("throw", 0.7)
	_become(State.RETURNING, FLY_SECONDS)


func _exit_tree() -> void:
	if state == State.HELD:
		_player.run.cooking.hold_page({})


func _draw() -> void:
	var rules: Dictionary = Data.own_page.host
	var is_called: bool = state == State.HELD and _left <= rules.warns
	if not is_instance_valid(_host):
		return
	var paint := CALLED if is_called and fmod(_time, 0.4) < 0.2 else GLOW
	var glow := 40.0 + 5.0 * sin(_time * 4.0)
	draw_texture_rect(LIGHT, Rect2(-glow, -glow, glow * 2.0, glow * 2.0), false, paint)
	if state in [State.LYING, State.HELD]:
		var share: float = clampf(_left / (rules.lies if state == State.LYING else rules.keeps), 0.0, 1.0)
		draw_arc(Vector2.ZERO, 21.0, -PI / 2.0, -PI / 2.0 + TAU * share, 40, paint, 3.0)
	if is_called:
		draw_dashed_line(Vector2.ZERO, _host.global_position + Vector2(0, -40) - position, Color(CALLED, 0.6), 2.0, 9.0)
	var size := PAGE.get_size()
	draw_texture_rect(PAGE, Rect2(-size / 2.0 + Vector2(0, roundf(2.0 * sin(_time * 3.0))), size), false)
