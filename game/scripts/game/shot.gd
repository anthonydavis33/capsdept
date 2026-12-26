extends Area3D
## A player shot. Hits the first enemy or wall it touches.

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Fighter := preload("res://scripts/game/fighter.gd")

var _shooter: Fighter
var _hit: Hit
var _velocity: Vector3
var _distance_left: float
var _spent := false


## Call before adding the shot to the tree.
func setup(shooter: Fighter, direction: Vector3, hit: Hit) -> void:
	_shooter = shooter
	_hit = hit
	_velocity = direction * Data.metres(Data.balance.player.shot_speed)
	_distance_left = Data.metres(Data.balance.player.shot_range)


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if not _hit.effects.is_empty():
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Fighter.effect_color(_hit.effects, Color.WHITE)
		$Mesh.material_override = material


func _physics_process(delta: float) -> void:
	position += _velocity * delta
	_distance_left -= _velocity.length() * delta
	if _distance_left <= 0.0:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if _spent:
		return
	_spent = true
	if body is Fighter and is_instance_valid(_shooter):
		_shooter.deal(_hit, body)
	queue_free()
