extends Area2D
## An ingredient on the floor. Touch it to collect it.

const LIGHT := preload("res://art/effects/light.png")
const Data := preload("res://scripts/core/data.gd")
const Feel := preload("res://scripts/game/feel.gd")
const RunState := preload("res://scripts/core/run_state.gd")

var item: String
var count: int
var rivals: Array = []  # other pickups that go once you take this one
var _run: RunState


## Call before adding the pickup to the tree.
func setup(run: RunState, what: String, amount: int) -> void:
	_run = run
	item = what
	count = amount


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	$Sprite.texture = Data.icon(item)


func _process(_delta: float) -> void:
	$Sprite.position.y = roundf(2.0 * sin(Time.get_ticks_msec() / 250.0))
	queue_redraw()


## Better ingredients lie on a glow, and Prime ones sparkle.
func _draw() -> void:
	var quality := Data.quality_of(item)
	if quality < 2:
		return
	var color := Data.item_color(item)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 300.0)
	var glow := 24.0 + 2.0 * pulse
	draw_texture_rect(LIGHT, Rect2(-glow, -glow, glow * 2.0, glow * 2.0), false, color)
	if quality == 3:
		var sparks := 4 if Data.trait_of(item) == "" else 7
		for i in sparks:
			var spot := Vector2.from_angle(TAU * i / sparks + Time.get_ticks_msec() / 900.0) * 15.0
			var arm := 2.0 + 2.5 * pulse
			draw_line(spot - Vector2(arm, 0), spot + Vector2(arm, 0), color, 1.5)
			draw_line(spot - Vector2(0, arm), spot + Vector2(0, arm), color, 1.5)


func _on_body_entered(body: Node2D) -> void:
	if count > 0:
		_run.collect(item, count)
		Feel.found(body, "+%d %s" % [count, Data.item_name(item)], Data.item_color(item))
		count = 0
		for other: Variant in rivals:
			if is_instance_valid(other) and other != self:
				other.count = 0
				other.queue_free()
		queue_free()


func debug_text() -> String:
	return "%s x%d" % [Data.item_name(item), count]
