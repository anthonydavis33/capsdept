extends CharacterBody3D
## What the player, enemies and the dummy share: health, being hit and pushed, swings and debug text.

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const Vitals := preload("res://scripts/core/vitals.gd")

const WORLD_LAYER := 1
const PLAYER_LAYER := 2
const ENEMY_LAYER := 4
const CHEST := Vector3(0.0, 0.9, 0.0)
const FLASH_SECONDS := 0.1
const PUSH_SECONDS := 0.15

signal died

@export var color := Color.WHITE

var vitals: Vitals
var _flash := 0.0
var _push_velocity := Vector3.ZERO
var _push_left := 0.0
var _material := StandardMaterial3D.new()
var _marker_material := StandardMaterial3D.new()

@onready var body: MeshInstance3D = $Body
@onready var marker: MeshInstance3D = get_node_or_null("SwingMarker")


func _start(max_health: float) -> void:
	vitals = Vitals.new(max_health)
	vitals.hurt.connect(func(_amount: float) -> void: _flash = FLASH_SECONDS)
	vitals.died.connect(func() -> void: died.emit())
	body.material_override = _material


## Every hit goes through here, whoever it comes from. Returns the damage done.
func take_hit(hit: Hit) -> float:
	var done := vitals.damage(hit.damage)
	for effect in hit.effects:
		vitals.apply_effect(effect, hit.lasting)
	if hit.push != Vector3.ZERO:
		_push_velocity = hit.push / PUSH_SECONDS
		_push_left = PUSH_SECONDS
	return done


## Hits someone, and heals this fighter if the hit carries Heal.
func deal(hit: Hit, victim: Node3D) -> void:
	var done: float = victim.take_hit(hit)
	if "heal" in hit.effects:
		vitals.heal(done * Data.balance.effects.heal.share_of_damage)


func _update_vitals(delta: float) -> void:
	vitals.tick(delta)
	_flash = maxf(_flash - delta, 0.0)
	_push_left = maxf(_push_left - delta, 0.0)
	_material.albedo_color = Color.WHITE if _flash > 0.0 else effect_color(vitals.active_effects(), color)


## The newest effect's colour.
static func effect_color(effects: Array[String], otherwise: Color) -> Color:
	return otherwise if effects.is_empty() else Color(str(Data.balance.effects[effects.back()].color))


func _turn_towards(direction: Vector3, speed: float, delta: float) -> void:
	if direction.length_squared() > 0.0001:
		var angle := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, angle, minf(speed * delta, 1.0))


func _setup_marker(radius: float) -> void:
	marker.scale = Vector3(radius, 1.0, radius)
	marker.visible = false
	_marker_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = _marker_material


## Everyone on a layer inside a circle, except behind walls and pillars.
func _fighters_in(centre: Vector3, radius: float, layer: int) -> Array[Node3D]:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = centre + CHEST
	query.collision_mask = layer
	var space := get_world_3d().direct_space_state
	var found: Array[Node3D] = []
	for result in space.intersect_shape(query):
		var other: Node3D = result.collider
		var sight := PhysicsRayQueryParameters3D.create(global_position + CHEST, other.global_position + CHEST, WORLD_LAYER)
		if space.intersect_ray(sight).is_empty():
			found.append(other)
	return found


func _debug_lines(speed: float, damage: String, attack_effects: Array[String]) -> String:
	var health := "Health %d / %d" % [ceili(vitals.health), roundi(vitals.max_health)]
	if vitals.shield > 0.0:
		health += "  Shield %d" % ceili(vitals.shield)
	var lines: Array[String] = [health, "Speed %d  Damage %s" % [roundi(speed), damage]]
	if not attack_effects.is_empty():
		lines.append("Attacks: " + _effect_names(attack_effects))
	if not vitals.active_effects().is_empty():
		lines.append("On it: " + _effect_names(vitals.active_effects()))
	return "\n".join(lines)


func _effect_names(effects: Array[String]) -> String:
	var names: Array[String] = []
	for effect in effects:
		var stacks := vitals.stacks(effect)
		names.append(Data.balance.effects[effect].name + (" x%d" % stacks if stacks > 1 else ""))
	return ", ".join(names)
