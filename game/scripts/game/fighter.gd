extends CharacterBody3D
## What the player and enemies share: health, turning, hit flash and the debug text.

const Data := preload("res://scripts/core/data.gd")
const Vitals := preload("res://scripts/core/vitals.gd")

const FLASH_SECONDS := 0.1
const BURN_COLOR := Color(1.0, 0.45, 0.1)

signal died

@export var color := Color.WHITE

var vitals: Vitals
var _flash := 0.0
var _material := StandardMaterial3D.new()

@onready var body: MeshInstance3D = $Body


func _start(max_health: float) -> void:
	vitals = Vitals.new(max_health)
	vitals.hurt.connect(func() -> void: _flash = FLASH_SECONDS)
	vitals.died.connect(func() -> void: died.emit())
	body.material_override = _material


## Every hit goes through here, whoever it comes from.
func take_hit(damage: float, effects: Array[String]) -> void:
	vitals.damage(damage)
	for effect in effects:
		vitals.apply_effect(effect)


func _update_vitals(delta: float) -> void:
	vitals.tick(delta)
	_flash = maxf(_flash - delta, 0.0)
	var burning := "fire" in vitals.active_effects()
	_material.albedo_color = Color.WHITE if _flash > 0.0 else BURN_COLOR if burning else color


func _turn_towards(direction: Vector3, speed: float, delta: float) -> void:
	if direction.length_squared() > 0.0001:
		var angle := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, angle, minf(speed * delta, 1.0))


func _debug_lines(speed: float, damage: float, attack_effects: Array[String]) -> String:
	var lines: Array[String] = [
		"Health %d / %d" % [ceili(vitals.health), int(vitals.max_health)],
		"Speed %d  Damage %d" % [int(speed), int(damage)],
	]
	if not attack_effects.is_empty():
		lines.append("Attacks: " + _effect_names(attack_effects))
	if not vitals.active_effects().is_empty():
		lines.append("On it: " + _effect_names(vitals.active_effects()))
	return "\n".join(lines)


func _effect_names(effects: Array[String]) -> String:
	return ", ".join(effects.map(func(effect: String) -> String: return Data.balance.effects[effect].name))
