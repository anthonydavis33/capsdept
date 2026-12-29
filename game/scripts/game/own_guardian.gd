extends "res://scripts/game/guardian.gd"
## A page you wrote, fighting you with it: first what it does, then what it does at half strength, then
## its three ingredients, and then it's tired. At the end of a course of the Long Table the page does
## this by itself. The Host reads it out loud, and loses it when tired. Whoever has it can use it: grab
## it, and until the Host calls it back only the ingredients are thrown at you, and the rest is yours.
## Its kind is "host:popcorn:curry:side:egg,corn,salt", or the same with "own".

const OwnPage := preload("res://scripts/core/own_page.gd")
const LoosePage := preload("res://scripts/game/loose_page.gd")
const COURSE := "course"  # the attack with the ingredients
const MOST_WAIT := 4.0  # seconds, for what is still going on from the attack before
const SHADES := Color(0.5, 0.36, 0.72)
const DROP_AWAY := 300.0

var page := {}
var is_host := false
var has_page := true
var loose: LoosePage
var _full := 0.0  # damage, before half of it
var _turn := 0
var _times := {}  # recipe -> how often it was used
var _was := State.CHASE
var _is_done := true  # with an attack, so the next one is due
var _waited := 0.0


func setup(kind: String, health_factor: float, elite: bool = false) -> void:
	page = OwnPage.of_kind(kind)
	is_host = kind.begins_with("host:")
	super(kind, health_factor, elite)
	_full = _damage
	# The page looks like who kept its first recipe, whatever it does.
	_base = _base.duplicate()
	for key: String in ["look", "cast", "foot", "paint"]:
		if _stats.has(key):
			_base[key] = _stats[key]
	if not is_host:
		_base.name = page.name


func _ready() -> void:
	if is_host:  # no face of their own
		_kind = target.run.chef
		_moves = Data.moves.get(_kind, {})
		_paint = SHADES
	super()


func toughen(damage: float, quick: float) -> void:
	super(damage, quick)
	_full = _damage


func title() -> String:
	return "%s, with your %s" % [_stats.name, page.name] if is_host else "%s, a page of your own" % page.name


func ingredient() -> String:
	return page.ingredients[0]


## What the others left lying around may still ask for their numbers.
func _learn(id: String) -> void:
	recipe = id
	_stats = _base.duplicate()
	if id != COURSE:
		_stats.merge(Data.guardians[id])
	else:
		_stats.merge(Data.own_page.course)
	for other: String in [page.first, page.second]:
		var rest: Dictionary = Data.guardians[other].duplicate()
		for key: String in ["leaps", "tires_after"]:
			rest.erase(key)
		_stats.merge(rest)
	_stats.merge(Data.own_page.course)


## How often it did this one before, for those that take turns by themselves.
func _count() -> int:
	return _times.get(recipe, 0)


func _physics_process(delta: float) -> void:
	super(delta)
	if state == _was:
		return
	if _was in [State.WINDUP, State.ROLL] and state in [State.CHASE, State.DIZZY]:
		_times[recipe] = _count() + 1
		_is_done = true
		_waited = 0.0
	if state == State.DIZZY and is_host and has_page:
		_lose_page()
	_was = state


func _walk(to_target: Vector2, delta: float) -> bool:
	if _is_done:
		_waited += delta
		if _is_busy() and _waited < MOST_WAIT:
			_approach(to_target, delta)
			return false
		_next()
	return super(to_target, delta)


func _is_busy() -> bool:
	return not _later.is_empty() or _mine.any(func(node: Variant) -> bool:
		return is_instance_valid(node) and not node.is_queued_for_deletion() and (node is Omen or node is DateBomb or node is Slabs or node is CakeDoll or node is Claws))


func _next() -> void:
	_is_done = false
	_forget_looks()
	var order: Array = [page.first, page.second, COURSE]
	var what: String = order[_turn % order.size()] if has_page else COURSE
	if has_page:  # it goes on where it was once it has it back
		_turn += 1
	_learn(what)
	_damage = roundf(_full * Data.own_page.host.half) if what == page.second else _full
	_run_up = 0.0


## Fog and doubles only belong to one recipe.
func _forget_looks() -> void:
	if _fog != null:
		_fog.queue_free()
		_fog = null
	if _other != null:
		_other.queue_free()
		_other = null
	_height = 0.0
	sprite.modulate.a = 1.0
	$Shadow.visible = true


func _begin_course() -> void:
	if angry:
		marker.radius = 14.0
		marker.spokes = int(_stats.shots)


## One at you, one where you're going, and one in between.
func _do_course() -> void:
	for i in page.ingredients.size():
		_later.append([i * _stats.apart, func() -> void:
			var course: Dictionary = Data.own_page.course
			var spot := _inside(target.global_position + target.velocity * [0.0, 0.7, 0.35][i])
			Feel.sound("throw", 0.9 + 0.1 * i)
			_throw(Data.icon(page.ingredients[i]), _hands(), spot, 0.7, course.radius, func() -> void:
				_boom(spot, course.radius, "splash", 46.0, Color(str(Data.ingredients[page.ingredients[i]].color)))
				_hurt(spot, course.radius, 0.8, 80))])
	if angry:
		for i in int(_stats.shots):
			_shoot(global_position, facing.rotated(TAU * i / _stats.shots), Data.own_page.course.shot_speed, Data.icon(page.ingredients[i % page.ingredients.size()]))


## It flutters past you to where there is room, so you have to choose between it and hitting the Host.
func _lose_page() -> void:
	has_page = false
	loose = LoosePage.new()
	var away := global_position.direction_to(target.global_position).rotated(randf_range(-0.5, 0.5))
	var best := target.global_position
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6]:
		var spot := _free_spot(away.rotated(turn), DROP_AWAY)
		if spot.distance_to(target.global_position) > best.distance_to(target.global_position) + 20.0:
			best = spot
	loose.setup(page, self, target, best, func() -> void: has_page = true)
	_put(loose)


# How it looks. A chef has other movements than an enemy.

func _move() -> String:
	if not is_host:
		return super()
	return "dash" if state == State.ROLL else "run" if velocity.length() > 5.0 else "idle"


func _move_share(move: String) -> float:
	if not is_host:
		return super(move)
	return _stride if _moves[move].has("pixels") else fmod(_move_time / _moves[move].seconds, 1.0)


## Above its head is what comes next.
func _draw() -> void:
	super()
	if _is_hidden() or _height > 30.0 or state == State.DIZZY or _is_gone():
		return
	var ids: Array = page.ingredients if recipe == COURSE else Data.mix_ingredients(recipe).slice(0, 3)
	var wide := ids.size() * 22.0 + 8.0
	var box := Rect2(-wide / 2.0, -128.0, wide, 28.0)
	draw_rect(box.grow(2.0), Color(0.23, 0.13, 0.1))
	draw_rect(box, Scraps.PAPER[0])
	for i in ids.size():
		draw_texture_rect(Data.icon(ids[i]), Rect2(box.position + Vector2(5.0 + i * 22.0, 3.0), Vector2(22, 22)), false)
