extends Node
## Everything that makes hits feel like hits: short freezes, screen shake, damage numbers, bursts,
## the red screen edge and sounds. Only for show: nothing here changes who gets hurt.
## Strengths are in data/feel.json, and each weapon's weight (0 to 1) is in weapons.json.
## Call the static functions from anywhere. They do nothing without a running game.

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Pad := preload("res://scripts/game/pad.gd")
const Burst := preload("res://scripts/game/burst.gd")
const Effect := preload("res://scripts/game/effect.gd")
const CHEST := Vector2(0, -14)
const FROZEN_SPEED := 0.02
const SOUND_PLAYERS := 12
const SAME_SOUND_GAP := 30  # milliseconds, so hitting a group isn't five sounds at once
const PITCH_SPREAD := 0.08
const NUMBER_COLOR := Color(1, 1, 1)
const CRIT_COLOR := Color(1.0, 0.85, 0.25)
const HURT_COLOR := Color(1.0, 0.35, 0.35)
const BLOCKED_COLOR := Color(0.8, 0.85, 1.0)
const EDGE_SHADER := "shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	vec2 side = abs(UV - 0.5) * 2.0;
	float edge = smoothstep(0.8, 1.0, max(side.x, side.y));
	COLOR = vec4(0.85, 0.05, 0.08, edge * strength * 0.7);
}"

static var on := true
static var _running: Node

var _camera: Camera2D
var _freeze := 0.0
var _shake := 0.0
var _edge := 0.0
var _edge_material := ShaderMaterial.new()
var _numbers := CanvasLayer.new()
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _low := 0.0  # how badly hurt the player is, for the red edge
var _found := 0  # texts about pickups, one above the other
var _found_at := 0
var _played := {}  # sound -> when, in milliseconds


func setup(camera: Camera2D) -> void:
	_camera = camera


func _ready() -> void:
	_running = self
	add_child(_numbers)
	var edge := ColorRect.new()
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge_material.shader = Shader.new()
	_edge_material.shader.code = EDGE_SHADER
	edge.material = _edge_material
	_numbers.add_child(edge)
	for i in SOUND_PLAYERS:
		var player := AudioStreamPlayer.new()
		player.volume_db = Data.feel.volume_db
		add_child(player)
		_players.append(player)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if _running == self:
		_running = null


func _process(delta: float) -> void:
	delta /= Engine.time_scale  # keeps running at normal speed during a freeze
	_freeze = maxf(_freeze - delta, 0.0)
	Engine.time_scale = FROZEN_SPEED if _freeze > 0.0 else 1.0
	_shake = maxf(_shake - _shake * 3.0 * delta / Data.feel.shake_fade_seconds, 0.0)
	if _shake < 0.3:
		_shake = 0.0
	_camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake
	_edge = maxf(_edge - delta / Data.feel.hurt_edge_seconds, 0.0)
	_edge_material.set_shader_parameter("strength", maxf(_edge, _low * (0.45 + 0.25 * sin(Time.get_ticks_msec() / 220.0))))


static func _active() -> bool:
	return on and is_instance_valid(_running)


## A freeze never adds up: the longest one wins. The same goes for shaking.
static func _jolt(what: String, share: float = 1.0) -> void:
	_running._freeze = maxf(_running._freeze, Data.feel.freeze_seconds[what] * share)
	_running._shake = maxf(_running._shake, Data.feel.shake_pixels[what] * share)


## Plays a picture from data/effects.json next to someone, in the room.
static func effect(id: String, who: Node2D, beside: Vector2 = Vector2.ZERO, paint: Color = Color.WHITE, angle: float = 0.0, size: float = 1.0) -> void:
	if not _active() or not who.is_inside_tree():
		return
	var picture := Effect.new()
	picture.setup(id, who.position + beside, paint, angle, size)
	who.get_parent().add_child(picture)


## The edge of the screen stays red while you're badly hurt. Share is of your health.
static func badly_hurt(share: float) -> void:
	if is_instance_valid(_running):
		_running._low = clampf((Data.feel.low_health - share) / Data.feel.low_health * 0.6 + 0.4, 0.0, 1.0) if share > 0.0 and share < Data.feel.low_health else 0.0


## Picked something up. Several at once go above each other.
static func found(who: Node2D, text: String, color: Color) -> void:
	if not _active():
		return
	var now := Time.get_ticks_msec()
	_running._found = _running._found + 1 if now - _running._found_at < 500 else 0
	_running._found_at = now
	_float_text(who, text, color, 14, 16.0 * _running._found, 1.0)


## A hit did nothing, because of a guard or protection.
static func blocked(victim: Node2D) -> void:
	sound("block", 1.3)
	_float_text(victim, "blocked", BLOCKED_COLOR, 15)


## A hit missed the player.
static func evaded(player: Node2D) -> void:
	sound("dash", 1.5)
	_float_text(player, "evaded", BLOCKED_COLOR, 15)


## The player's hit landed on someone.
static func landed(victim: Node2D, damage: float, hit: Hit) -> void:
	if not _active() or damage <= 0.0:
		return
	var light: float = Data.feel.freeze_from_weight
	if hit.weight > light:
		_jolt("heaviest_hit", (hit.weight - light) / (1.0 - light))
	effect("spark", victim, CHEST + Vector2(randf_range(-6.0, 6.0), 3.0), CRIT_COLOR if hit.crit else Color.WHITE, randf() * TAU, 0.8 + 0.6 * hit.weight)
	sound("heavy_hit" if hit.weight >= Data.feel.heavy_from_weight else "hit")
	number(victim, damage, CRIT_COLOR if hit.crit else NUMBER_COLOR, 26 if hit.crit else 18 + roundi(6.0 * hit.weight))


static func hurt(player: Node2D, damage: float, color: Color = HURT_COLOR) -> void:
	if not _active() or damage <= 0.0:
		return
	_jolt("hurt")
	_running._edge = 1.0
	Pad.rumble(0.4, 0.7, 0.18)
	sound("hurt")
	number(player, damage, color, 24)


static func killed(sprite: Sprite2D, direction: Vector2, color: Color) -> void:
	if not _active():
		return
	_jolt("kill")
	sound("kill")
	_burst(sprite, direction, color)


## An enemy lost a layer.
static func peeled(sprite: Sprite2D, color: Color) -> void:
	if not _active():
		return
	sound("kill", 1.5)
	_burst(sprite, Vector2.ZERO, color)


## An enemy ran into something.
static func crashed() -> void:
	if _active():
		_jolt("kill")
		sound("heavy_hit", 0.8)


static func _burst(sprite: Sprite2D, direction: Vector2, color: Color) -> void:
	var burst := Burst.new()
	burst.setup(sprite, direction, color)
	var enemy: Node2D = sprite.get_parent()
	burst.position = enemy.position
	enemy.get_parent().add_child(burst)


static func room_cleared() -> void:
	if _active():
		_jolt("last_kill")


## Floats up from someone's head. Drawn at screen size, like the debug text.
static func number(who: Node2D, amount: float, color: Color, size: int) -> void:
	if amount > 0.0:
		_float_text(who, str(maxi(roundi(amount), 1)), color, size)


static func _float_text(who: Node2D, text: String, color: Color, size: int, lift: float = 0.0, longer: float = 0.0) -> void:
	if not _active():
		return
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.modulate = color
	_running._numbers.add_child(label)
	label.reset_size()
	var spot := who.get_global_transform_with_canvas().origin + Vector2(randf_range(-14.0, 14.0) if longer == 0.0 else 0.0, -36.0 - lift)
	label.position = spot - label.size / 2.0
	var seconds: float = Data.feel.number_seconds + longer
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y - 34.0, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(label, "modulate:a", 0.0, seconds * 0.4).set_delay(seconds * 0.6)
	tween.chain().tween_callback(label.queue_free)


static func sound(id: String, pitch: float = 1.0) -> void:
	if not _active():
		return
	var now := Time.get_ticks_msec()
	if now - _running._played.get(id, -1000) < SAME_SOUND_GAP:
		return
	_running._played[id] = now
	var player: AudioStreamPlayer = _running._players[_running._next_player]
	_running._next_player = (_running._next_player + 1) % SOUND_PLAYERS
	player.stream = load("res://audio/%s.wav" % id)
	player.pitch_scale = pitch * randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD)
	player.play()
