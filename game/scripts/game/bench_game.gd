extends Control
## What the five cooking minigames share: one button, a score from 0 to 1 per step, and the word that
## pops up for it. Each has its own script and numbers in benches.json. Everything is drawn in code.
## They run while the game is paused, and read the buttons directly, so nothing gets between.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const Feel := preload("res://scripts/game/feel.gd")
const SIZE := Vector2(1160, 440)
const BACK := Color(0.1, 0.075, 0.07)
const EDGE := Color(0.05, 0.03, 0.03)
const GOLD := Color(1.0, 0.85, 0.3)
const WOOD := Color(0.45, 0.28, 0.17)
const DARK_WOOD := Color(0.3, 0.18, 0.12)
const STEEL := Color(0.55, 0.58, 0.64)
const DARK_STEEL := Color(0.27, 0.28, 0.33)
const WORD_SECONDS := 0.9
const END_SECONDS := 0.8

signal done(score: float)

var items: Array[String] = []
var rng: RandomNumberGenerator
var rules: Dictionary
var time := 0.0
var scores: Array[float] = []
var steps := 1
var running := false
var _held := true  # you may still hold what started it
var _ending := 0.0
var _words: Array[Dictionary] = []


## Items are what is in the dish. A game that needs more of them goes round again.
func setup(ingredients: Array[String], random: RandomNumberGenerator) -> void:
	items = ingredients
	rng = random
	custom_minimum_size = SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	clip_contents = true
	_begin()
	running = true


## Overridden: sets rules and steps.
func _begin() -> void:
	pass


## Overridden: one frame.
func _play(_delta: float, _pressed: bool, _released: bool) -> void:
	pass


## Overridden: draws it.
func _paint() -> void:
	pass


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	for word in _words:
		word.age += delta
	_words = _words.filter(func(word: Dictionary) -> bool: return word.age < WORD_SECONDS)
	queue_redraw()
	if not running:
		return
	time += delta
	var holds := Input.is_action_pressed("attack") or Input.is_action_pressed("dodge")
	var was := _held
	_held = holds
	_play(delta, holds and not was, was and not holds)
	if scores.size() >= steps:
		_ending += delta
		if _ending >= END_SECONDS:
			running = false
			done.emit(total())


func total() -> float:
	var sum := 0.0
	for score in scores:
		sum += score
	return sum / steps


func is_over() -> bool:
	return scores.size() >= steps


## How good it is to be off by this much.
func closeness(off: float) -> float:
	return clampf(1.0 - (absf(off) - rules.full) / (rules.zero - rules.full), 0.0, 1.0)


func add_score(score: float, spot: Vector2, missed: String = "Missed") -> void:
	if is_over():
		return
	scores.append(score)
	var result := Cooking.result_of(score)
	say(missed if result == 0 else str(Data.benches.results[result].name) + "!", spot, Color(1.0, 0.45, 0.4) if result == 0 else Color(str(Data.benches.results[result].color)))
	if result == 0:
		Feel.sound("hurt", 0.8)
	else:
		Feel.sound("hit", 0.9 + 0.2 * result)


func say(text: String, spot: Vector2, color: Color) -> void:
	_words.append({"text": text, "spot": spot, "color": color, "age": 0.0})


func item(index: int) -> String:
	return items[index % items.size()]


func shuffled(count: int) -> Array[int]:
	var order: Array[int] = []
	order.assign(range(count))
	for i in range(count - 1, 0, -1):
		var other := rng.randi() % (i + 1)
		var kept := order[i]
		order[i] = order[other]
		order[other] = kept
	return order


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), BACK)
	_paint()
	for i in steps:  # one light per step
		var spot := Vector2(SIZE.x / 2.0 + (i - (steps - 1) / 2.0) * 22.0, 20)
		draw_rect(Rect2(spot - Vector2.ONE * 7.0, Vector2.ONE * 14.0), EDGE)
		draw_rect(Rect2(spot - Vector2.ONE * 5.0, Vector2.ONE * 10.0), Color(str(Data.benches.results[Cooking.result_of(scores[i])].color)) if i < scores.size() else Color(1, 1, 1, 0.12))
	var font := get_theme_default_font()
	for word in _words:
		var share: float = word.age / WORD_SECONDS
		var at: Vector2 = word.spot + Vector2(-150, -40.0 * share)
		var color := Color(word.color, 1.0 - share * share)
		draw_string_outline(font, at, word.text, HORIZONTAL_ALIGNMENT_CENTER, 300, 28, 8, Color(0, 0, 0, color.a))
		draw_string(font, at, word.text, HORIZONTAL_ALIGNMENT_CENTER, 300, 28, color)


## An ingredient with its middle there.
func draw_item(what: String, spot: Vector2, size: float, tint: Color = Color.WHITE) -> void:
	draw_texture_rect(Data.icon(what), Rect2(spot - Vector2.ONE * size / 2.0, Vector2.ONE * size), false, tint)


## A box with a dark edge.
func draw_box(box: Rect2, color: Color) -> void:
	draw_rect(box.grow(3.0), EDGE)
	draw_rect(box, color)
