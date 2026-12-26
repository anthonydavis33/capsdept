extends Node2D
## Melted cheese between enemies. What hurts one also hurts the others, a bit less.

const STRINGS := "strings"
const COLOR := Color(1.0, 0.8, 0.25, 0.85)
const CHEST := Vector2(0, -8)

static var _sharing := false  # shared damage isn't shared again

var tied: Array[Node2D] = []
var _seconds: float
var _share: float
var _hurt: Callable  # (enemy, amount)


func setup(seconds: float, share: float, hurt: Callable) -> void:
	_seconds = seconds
	_share = share
	_hurt = hurt


func _ready() -> void:
	add_to_group("shots")
	add_to_group(STRINGS)


func tie(enemy: Node2D) -> void:
	if enemy not in tied:
		tied.append(enemy)
		enemy.vitals.hurt.connect(_on_hurt.bind(enemy))


func renew(seconds: float) -> void:
	_seconds = maxf(_seconds, seconds)


func _on_hurt(amount: float, who: Node2D) -> void:
	if _sharing or is_queued_for_deletion():
		return
	_sharing = true
	for other in tied.duplicate():
		if is_instance_valid(other) and other != who and not other.vitals.is_dead():
			_hurt.call(other, amount * _share)
	_sharing = false


func _physics_process(delta: float) -> void:
	_seconds -= delta
	var there: Array[Node2D] = []
	for enemy in tied:
		if is_instance_valid(enemy) and not enemy.vitals.is_dead() and not enemy.is_queued_for_deletion():
			there.append(enemy)
	tied = there
	if _seconds <= 0.0 or tied.size() < 2:
		queue_free()
	queue_redraw()


func _draw() -> void:
	for i in range(1, tied.size()):
		if not is_instance_valid(tied[i - 1]) or not is_instance_valid(tied[i]):
			continue
		var from := tied[i - 1].global_position - global_position + CHEST
		var to := tied[i].global_position - global_position + CHEST
		var sag := (from + to) / 2.0 + Vector2(0, 14)
		draw_polyline([from, from.lerp(sag, 0.6), sag, to.lerp(sag, 0.6), to], COLOR, 3.0)
