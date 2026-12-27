extends Node2D
## The way out: the Mycelium breaks through the floor in a ring. Its threads creep over the ground to
## the nearest walls, and light runs through them.

const RING := preload("res://art/grown/ring.png")
const THREAD := Color(0.72, 0.9, 0.95)
const LIT := Color(0.3, 0.95, 1.0)
const COUNT := 26
const STEP := 7.0  # pixels
const FLOOR_Z := -1  # like everything that lies on the floor

var _threads: Array[PackedVector2Array] = []
var _time := 0.0


## `is_free` says whether a thread can go over a tile.
func grow(is_free: Callable) -> void:
	z_as_relative = false
	z_index = FLOOR_Z
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in COUNT:
		var out := TAU * i / COUNT
		var angle := out + rng.randf_range(-0.1, 0.1)
		var spot := Vector2.from_angle(angle) * Vector2(46, 36)
		var line := PackedVector2Array([spot])
		for step in rng.randi_range(12, 34) if i % 3 else 90:
			angle = lerp_angle(angle + rng.randf_range(-0.34, 0.34), out, 0.12)
			spot += Vector2.from_angle(angle) * STEP
			line.append(spot)
			if not is_free.call(Vector2i((spot / 32.0).round())):
				break
		_threads.append(line)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for i in _threads.size():
		var line := _threads[i]
		for at in range(line.size() - 1):
			# From the walls to the ring.
			var beat := fposmod(at * 0.09 + _time * 0.55 + i * 0.37, 1.0)
			var glow := maxf(0.0, 1.0 - absf(beat - 0.5) * 7.0)
			var thin := 1.0 - float(at) / line.size()
			draw_line(line[at].round(), line[at + 1].round(), Color(THREAD.lerp(LIT, glow), 0.3 + 0.35 * thin + 0.35 * glow), 2.0 if thin > 0.55 else 1.0)
	var pulse := 0.92 + 0.08 * sin(_time * 2.4)
	draw_texture(RING, (-RING.get_size() / 2.0).round(), Color(pulse, pulse, 1.0))
