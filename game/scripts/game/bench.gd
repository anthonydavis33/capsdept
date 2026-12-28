extends "res://scripts/game/usable.gd"
## A station in the kitchen that cooks one dish better, with a minigame (see bench_menu.gd). Only there
## once you have it. The picture is a stand-in: a prop, on a drawn table unless it stands by itself.

const SHADOW := preload("res://art/props/shadow.png")
const EDGE := Color(0.13, 0.07, 0.05)
const TOP := Color(0.5, 0.48, 0.5)
const WOOD := Color(0.36, 0.21, 0.13)
const STEEL := Color(0.3, 0.31, 0.36)

@export var dish := "main_dish"
@export var picture: Texture2D
@export var on_table := true

signal opened(dish: String)


func setup(state: RunState) -> void:
	opens_with = "bench/" + dish
	super(state)


func _ready() -> void:
	if picture == null:
		return
	var sprite := Sprite2D.new()
	sprite.texture = picture
	sprite.position.y = 14.0 - picture.get_height() / 2.0 - (22.0 if on_table else 0.0)
	add_child(sprite)


func prompt() -> String:
	var name_of: String = Data.benches.benches[dish].name
	if run.cooking.cooked.has(dish):
		return "E: %s (your %s is %s)" % [name_of, Data.dish_name(dish), Data.benches.results[run.cooking.cooked[dish]].name]
	return "E: %s (%s)" % [name_of, "cook your " + Data.dish_name(dish) if run.cooking.can_cook(dish) else "practice"]


func use() -> String:
	opened.emit(dish)
	return ""


func _draw() -> void:
	draw_texture_rect(SHADOW, Rect2(-34, 6, 68, 13), false)
	if not on_table:
		return
	draw_rect(Rect2(-29, -13, 58, 28), EDGE)
	draw_rect(Rect2(-28, -12, 56, 13), TOP)
	draw_rect(Rect2(-28, 2, 56, 12), WOOD)
	for x: float in [-26.0, 1.0]:
		draw_rect(Rect2(x, 4, 25, 8), EDGE)
		draw_rect(Rect2(x + 1, 5, 23, 6), WOOD.lightened(0.12))
	if picture == null:  # the wok
		draw_rect(Rect2(-17, -22, 34, 3), STEEL.lightened(0.3))
		draw_colored_polygon(PackedVector2Array([Vector2(-17, -19), Vector2(17, -19), Vector2(10, -9), Vector2(-10, -9)]), STEEL)
		draw_line(Vector2(17, -20), Vector2(31, -26), EDGE, 4.0)
