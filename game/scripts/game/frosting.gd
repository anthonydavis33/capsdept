extends Node2D
## A Cupcake's frosting on its way to a friend. It heals whoever gets it first, you too.

const Feel := preload("res://scripts/game/feel.gd")
const PINK := Color(1.0, 0.65, 0.82)
const DARK := Color(0.45, 0.12, 0.28)
const GREEN := Color(0.35, 0.95, 0.45)
const CATCH := 24.0
const REACHED := 14.0
const LONGEST := 8.0  # seconds

var _friend: Node2D
var _player: Node2D
var _speed: float
var _heals: float
var _heals_you: float
var _time := 0.0


func setup(from: Vector2, friend: Node2D, player: Node2D, speed: float, heals: float, heals_you: float) -> void:
	position = from
	_friend = friend
	_player = player
	_speed = speed
	_heals = heals
	_heals_you = heals_you


func _ready() -> void:
	add_to_group("shots")


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time > LONGEST or not is_instance_valid(_friend) or _friend.is_queued_for_deletion() or _friend.vitals.is_dead():
		queue_free()
		return
	global_position = global_position.move_toward(_friend.global_position, _speed * delta)
	if is_instance_valid(_player) and global_position.distance_to(_player.global_position) <= CATCH:
		_player.vitals.heal(_heals_you)
		Feel.sound("block", 1.8)
		Feel.found(_player, "+%d" % roundi(_heals_you), GREEN)
		queue_free()
	elif global_position.distance_to(_friend.global_position) <= REACHED:
		_friend.vitals.heal(_heals)
		Feel.found(_friend, "+%d" % roundi(_heals), PINK)
		queue_free()


## A blob with a plus, and a line to who it's for.
func _draw() -> void:
	if is_instance_valid(_friend):
		draw_dashed_line(Vector2.ZERO, to_local(_friend.global_position), Color(PINK, 0.5), 2.0, 8.0)
	var middle := Vector2(0, -10.0 + 2.0 * sin(_time * 8.0))
	draw_circle(middle, 11.0, DARK)
	draw_circle(middle, 9.5, PINK)
	draw_rect(Rect2(middle - Vector2(5, 1.5), Vector2(10, 3)), Color.WHITE)
	draw_rect(Rect2(middle - Vector2(1.5, 5), Vector2(3, 10)), Color.WHITE)
