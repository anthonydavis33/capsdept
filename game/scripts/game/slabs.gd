extends Node2D
## Two halves of a sandwich that close from both sides. Only shows it: the guardian of the Croque
## Madame does the pressing. Its x axis goes from one half to the other.

const CRUST := Color(0.72, 0.42, 0.18)
const BREAD := Color(0.98, 0.84, 0.55)
const TOAST := Color(0.88, 0.62, 0.3)
const CHEESE := Color(1.0, 0.78, 0.2)
const DARK := Color(0.18, 0.08, 0.05)
const SHOWN := 0.18

var _half: float  # how long a slab is to each side
var _gap: float
var _thick: float
var _seconds: float
var _time := 0.0


func setup(spot: Vector2, angle: float, half: float, gap: float, thick: float, seconds: float) -> void:
	position = spot
	rotation = angle
	_half = half
	_gap = gap
	_thick = thick
	_seconds = seconds


func _ready() -> void:
	add_to_group("shots")


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time >= _seconds + SHOWN:
		queue_free()


## Slow at first, and then all at once.
func _draw() -> void:
	var share := minf(_time / _seconds, 1.0)
	var away := lerpf(_gap, _thick * 0.5, pow(share, 3.0))
	modulate.a = minf(share * 5.0, 1.0) * clampf((_seconds + SHOWN - _time) / SHOWN, 0.0, 1.0)
	for side: float in [-1.0, 1.0]:
		var inner := side * away
		var outer := side * (away + _thick)
		var from := minf(inner, outer)
		draw_rect(Rect2(from - 3.0, -_half - 3.0, _thick + 6.0, _half * 2.0 + 6.0), DARK)
		draw_rect(Rect2(from, -_half, _thick, _half * 2.0), CRUST)
		draw_rect(Rect2(from + 4.0, -_half + 4.0, _thick - 8.0, _half * 2.0 - 8.0), BREAD)
		for i in 5:
			var spot := Vector2(from + _thick * (0.35 + 0.3 * (i % 2)), lerpf(-_half, _half, (i + 0.5) / 5.0))
			draw_rect(Rect2(spot - Vector2(6, 9), Vector2(12, 18)), TOAST)
		for i in 7:  # cheese runs out on the inside
			var y := lerpf(-_half, _half, (i + 0.5) / 7.0)
			draw_line(Vector2(inner, y), Vector2(inner - side * (6.0 + 5.0 * sin(i * 2.1 + _time * 5.0)), y), CHEESE, 9.0)
