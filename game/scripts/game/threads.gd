extends Node2D
## The Mycelium's threads come up around someone, wrap them and pull them under, or let them go again.

const SINK := preload("res://scripts/game/sink.gdshader")
const COLORS: Array[Color] = [Color(0.86, 0.96, 1.0), Color(0.45, 0.9, 0.95), Color(0.65, 0.8, 0.95)]
const COUNT := 11
const GROW_SECONDS := 0.55
const SINK_SECONDS := 0.65
const FEET := Vector2(0, 11)

var _height := 0.0  # how far up they are, 0 to 1
var _time := 0.0


## Await this. The player can't do anything meanwhile.
static func carry(player: Node2D, down: bool) -> void:
	var threads := new()
	threads.z_index = 1
	player.add_child(threads)
	player.set_physics_process(false)
	var material_ := ShaderMaterial.new()
	material_.shader = SINK
	material_.set_shader_parameter("rows", float(player.sprite.vframes))
	player.sprite.material = material_
	player.sprite.modulate = Color.WHITE
	player.held.visible = false
	material_.set_shader_parameter("sunk", 0.0 if down else 1.0)
	threads._height = 0.0 if down else 1.0
	var tween := player.create_tween()
	if down:
		tween.tween_property(threads, "_height", 1.0, GROW_SECONDS).set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(value: float) -> void: material_.set_shader_parameter("sunk", value), 0.0 if down else 1.0, 1.0 if down else 0.0, SINK_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if down else Tween.EASE_OUT)
	tween.parallel().tween_property(threads, "_height", 0.0, SINK_SECONDS).set_delay(0.1 if down else 0.25)
	await tween.finished
	if down:
		player.visible = false
		return
	player.sprite.material = null
	player.set_physics_process(true)
	threads.queue_free()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for i in COUNT:
		var from := TAU * i / COUNT
		var line := PackedVector2Array()
		for step in 15:
			var up := step / 14.0
			var angle := from + up * 2.6 + sin(_time * 3.0 + i) * 0.12
			var wide := lerpf(30.0, 9.0, up)
			line.append((FEET + Vector2(cos(angle) * wide, sin(angle) * wide * 0.4 - up * 62.0 * _height)).round())
		if _height > 0.03:
			draw_polyline(line, COLORS[i % COLORS.size()], 2.0)
