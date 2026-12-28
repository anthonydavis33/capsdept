extends "res://scripts/game/enemy.gd"
## Harmless, until it's hit three times in a row. Then it puffs up, which nothing gets through, and
## fires spikes all around. So hit it hard, or give it a moment to calm down.

const Shot := preload("res://scripts/game/shot.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const CALM_ART := preload("res://art/characters/pufferfish.png")
const PUFFED_ART := preload("res://art/characters/pufferfish_puffed.png")
const CALM_MIDDLE := -14.0
const PUFFED_MIDDLE := -26.0
const PUFFS_FROM := 0.75  # how large the puffed up one starts
const PER_HIT := 0.13
const ANGRY := Color(1.7, 0.85, 0.75)
const SPIKE_COLOR := Color(1.0, 0.75, 0.35)

var anger := 0  # hits in a row
var _calm_in := 0.0


func take_hit(hit: Hit) -> float:
	var done := super(hit)
	if done >= _stats.counts_from and state in [State.IDLE, State.CHASE] and not vitals.is_dead():
		anger += 1
		_calm_in = _stats.calm_seconds
		if anger >= int(_stats.hits):
			asleep = 0.0
			state = State.WINDUP
			_state_left = _stats.windup
			marker.radius = BODY_RADIUS * _size
			marker.spokes = int(_stats.spikes)
			marker.color = WARN_COLOR
	return done


func _blocks(_hit: Hit) -> bool:
	return state == State.WINDUP


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			_approach(to_target, delta)
		State.WINDUP:
			if _state_left <= 0.0:
				_fire()
				anger = 0
				state = State.OPEN
				_state_left = _stats.flat_seconds
		State.OPEN:
			if _state_left <= 0.0:
				state = State.CHASE


func _fire() -> void:
	Feel.sound("throw", 0.7)
	for i in int(_stats.spikes):
		var spike: Shot = SHOT_SCENE.instantiate()
		spike.setup(self, Vector2.from_angle(TAU * i / _stats.spikes), Hit.new(_damage), _stats.spike_speed, _stats.spike_range, PLAYER_LAYER)
		spike.tint = SPIKE_COLOR
		spike.position = position
		get_parent().add_child(spike)


func _update_vitals(delta: float) -> void:
	super(delta)
	if state in [State.IDLE, State.CHASE]:
		_calm_in = maxf(_calm_in - delta, 0.0)
		if _calm_in <= 0.0:
			anger = 0
	var size := 1.0 + PER_HIT * anger
	var puffed := state == State.WINDUP
	if puffed != (sprite.texture == PUFFED_ART):
		_wear(PUFFED_ART if puffed else CALM_ART, PUFFED_MIDDLE if puffed else CALM_MIDDLE)
		sprite.scale = Vector2.ONE * _size * (PUFFS_FROM if puffed else 1.0)
	if puffed:
		size = 1.0
	elif state == State.OPEN:
		size = 0.8
	sprite.scale = sprite.scale.move_toward(Vector2.ONE * _size * size, 5.0 * delta)
	if _flash <= 0.0:
		sprite.modulate *= Color.WHITE.lerp(ANGRY, minf(anger / float(_stats.hits), 1.0))


func is_weak() -> bool:
	return state == State.OPEN


func debug_text() -> String:
	return super() + ("\nPuffed up" if state == State.WINDUP else "\nAngry %d" % anger if anger > 0 else "")
