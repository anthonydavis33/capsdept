extends "res://scripts/game/enemy.gd"
## Runs at you, swells and pops, which hurts everyone near it, enemies too. Killing it lights a
## shorter fuse instead, and it can still be knocked about until it pops. So it's your bomb as well.

const Bomb := preload("res://scripts/game/bomb.gd")
const BOMB_SCENE := preload("res://scenes/bomb.tscn")
const SWELL := 0.2  # on top of its picture, which swells too
const HOT := Color(1.8, 0.7, 0.4)
const POP_COLOR := Color(1.0, 0.35, 0.1, 0.35)

var _fuse := 1.0  # how long the current one takes
var _popped := false


func _act(to_target: Vector2, delta: float) -> void:
	if state == State.CHASE:
		if _approach(to_target, delta):
			_light(_stats.windup)
	elif state == State.WINDUP and _state_left <= 0.0:
		_pop()


func _light(seconds: float) -> void:
	if state != State.WINDUP or seconds < _state_left:
		_state_left = seconds
		_fuse = seconds
	state = State.WINDUP
	asleep = 0.0
	marker.radius = Data.pixels(_stats.pop_radius)
	marker.color = POP_COLOR


## Without health it isn't gone yet.
func _on_vitals_died() -> void:
	_light(_stats.killed_fuse)


func _is_gone() -> bool:
	return _popped


func _pop() -> void:
	_popped = true
	Feel.sound("explode")
	_show_blast()
	for victim in _fighters_in(global_position, Data.pixels(_stats.pop_radius), PLAYER_LAYER | ENEMY_LAYER):
		if victim == self:
			continue
		var is_player: bool = victim.collision_layer == PLAYER_LAYER
		var hit := Hit.new(_damage if is_player else roundf(_stats.damage_to_enemies * _health_factor))
		hit.weight = 1.0
		hit.push = global_position.direction_to(victim.global_position) * Data.pixels(_stats.pop_push)
		victim.take_hit(hit)
	died.emit()


func _show_blast() -> void:
	var blast: Bomb = BOMB_SCENE.instantiate()
	blast.position = position
	blast.setup(position, 0.001, Data.pixels(_stats.pop_radius), func(_centre: Vector2) -> void: pass)
	blast.get_node("Sprite").visible = false
	get_parent().add_child(blast)


func _move() -> String:
	return "swell" if state == State.WINDUP else super()


func _move_share(move: String) -> float:
	return 1.0 - _state_left / _fuse if move == "swell" else super(move)


func _update_vitals(delta: float) -> void:
	super(delta)
	var heat := 1.0 - _state_left / _fuse if state == State.WINDUP else 0.0
	sprite.scale = Vector2.ONE * _size * (1.0 + SWELL * heat)
	if _flash <= 0.0:
		sprite.modulate *= Color.WHITE.lerp(HOT, heat)
