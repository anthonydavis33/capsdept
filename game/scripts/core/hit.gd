extends RefCounted
## One hit on its way to a character.

var damage := 0.0
var effects: Array[String] = []
var lasting := 1.0  # how long the effects last, where 1 is normal
var push := Vector3.ZERO  # metres


func _init(amount: float = 0.0, what: Array[String] = [], effect_length: float = 1.0) -> void:
	damage = amount
	effects = what
	lasting = effect_length
