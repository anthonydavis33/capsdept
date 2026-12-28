extends Node2D
## What you can see above a fighter's head: health once it's hurt, effects as coloured dots (one per
## stack), what is left of its layers, and stars while it's weak.

const Data := preload("res://scripts/core/data.gd")
const BACK := Color(0.05, 0.03, 0.07, 0.9)
const HEALTH := Color(0.9, 0.25, 0.25)
const PROTECTED := Color(0.7, 0.5, 1.0)
const PIP := Color(1.0, 0.93, 0.8)
const PROGRESS := Color(1.0, 1.0, 1.0)
const STAR := Color(1.0, 0.88, 0.3)
const STARS := 3
const BAR := Vector2(28, 4)

var only_effects := false  # for the player
var with_bar := true  # minibosses have theirs at the bottom of the screen
static var _empty := {}  # by picture and row

var _who: Node2D


func _ready() -> void:
	_who = get_parent()
	z_index = 3


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _who.vitals == null or _who.vitals.is_dead():
		return
	var sprite: Sprite2D = _who.sprite
	var y := (sprite.offset.y - sprite.texture.get_height() / sprite.vframes / 2.0 + _empty_above(sprite, _who.head_row())) * sprite.scale.y
	if not only_effects:
		if _who.is_weak() or _who.is_stunned():
			_draw_stars(y + 4.0)
		if with_bar:
			y = _draw_health(y - 6.0)
	_draw_effects(y - 5.0)


## Rows of nothing at the top of its pictures.
static func _empty_above(sprite: Sprite2D, row: int) -> float:
	var key := "%s %d" % [sprite.texture.resource_path, row]
	if not _empty.has(key):
		var image := sprite.texture.get_image()
		var used := Rect2i()
		if image != null and not image.is_empty():
			var height := image.get_height() / sprite.vframes
			used = image.get_region(Rect2i(0, row * height, image.get_width(), height)).get_used_rect()
		_empty[key] = float(used.position.y)
	return _empty[key]


## Returns how far up it got.
func _draw_health(y: float) -> float:
	var vitals: RefCounted = _who.vitals
	var pips: int = _who.pips()
	var progress: float = _who.progress()
	var bar := Rect2(-BAR.x / 2.0, y, BAR.x, BAR.y)
	if progress >= 0.0:
		draw_rect(Rect2(bar.position + Vector2(-1, 5), Vector2(bar.size.x + 2, 4)), BACK)
		draw_rect(Rect2(bar.position + Vector2(0, 6), Vector2(bar.size.x * clampf(progress, 0.0, 1.0), 2)), PROGRESS)
	if vitals.health < vitals.max_health or vitals.protected:
		draw_rect(bar.grow(1.0), BACK)
		bar.size.x *= vitals.health / vitals.max_health
		draw_rect(bar, PROTECTED if vitals.protected else HEALTH)
	if pips > 0:
		y -= 6.0
		for i in pips:
			var spot := Vector2((i - (pips - 1) / 2.0) * 7.0, y)
			draw_circle(spot, 3.5, BACK)
			draw_circle(spot, 2.3, PIP)
	return y


func _draw_effects(y: float) -> void:
	var effects: Array[String] = _who.vitals.active_effects()
	var dots: Array[Color] = []
	for effect in effects:
		for i in _who.vitals.stacks(effect):
			dots.append(Color(str(Data.balance.effects[effect].color)))
	for i in dots.size():
		var spot := Vector2((i - (dots.size() - 1) / 2.0) * 6.0, y)
		draw_circle(spot, 3.8, BACK)
		draw_circle(spot, 2.8, dots[i])


## Round and round, those at the back smaller.
func _draw_stars(y: float) -> void:
	var turn := Time.get_ticks_msec() / 260.0
	for i in STARS:
		var angle := turn + TAU * i / STARS
		var radius := 4.0 + sin(angle) * 1.2
		var points := PackedVector2Array()
		for corner in 10:
			points.append(Vector2(cos(angle) * 15.0, y + sin(angle) * 5.0) + Vector2.from_angle(TAU * corner / 10.0 - PI / 2.0) * radius * (1.0 if corner % 2 == 0 else 0.45))
		draw_colored_polygon(points, STAR)
