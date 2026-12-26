extends Area3D
## A player shot. Hits the first enemy or wall it touches.

const Data := preload("res://scripts/core/data.gd")
const Fighter := preload("res://scripts/game/fighter.gd")

var _velocity: Vector3
var _damage: float
var _effects: Array[String]
var _distance_left: float
var _spent := false


## Call before adding the shot to the tree.
func setup(direction: Vector3, damage: float, effects: Array[String]) -> void:
	_velocity = direction * Data.metres(Data.balance.player.shot_speed)
	_distance_left = Data.metres(Data.balance.player.shot_range)
	_damage = damage
	_effects = effects


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if "fire" in _effects:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Fighter.BURN_COLOR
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
	if body is Fighter:
		(body as Fighter).take_hit(_damage, _effects)
	queue_free()
