extends Node2D
## Melted cheese between enemies. What hurts one also hurts the others, a bit less.

const STRINGS := "strings"
const COLOR := Color(1.0, 0.78, 0.22)
const DARK := Color(0.55, 0.26, 0.05)
const LIGHT := Color(1.0, 0.94, 0.62)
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
		var way := PackedVector2Array()
		for step in 13:
			var share := step / 12.0
			way.append(from.lerp(sag, share).lerp(sag.lerp(to, share), share).round())
		# Thick where it holds on and thin in the middle, with drips.
		for layer: Array in [[DARK, 3.0], [COLOR, 0.0]]:
			for step in 12:
				var middle := absf(step - 5.5) / 5.5
				draw_line(way[step], way[step + 1], layer[0], 2.0 + 4.0 * middle * middle + layer[1])
			for step: int in [3, 6, 8]:
				var drip := 5.0 + 4.0 * sin(_seconds * 3.0 + step)
				draw_line(way[step], way[step] + Vector2(0, drip), layer[0], 2.0 + layer[1])
		draw_polyline(way.slice(0, 5), LIGHT, 1.0)
