extends Node3D
## One test room: the player, a practice dummy, one enemy at a time, and what it drops.

const Data := preload("res://scripts/core/data.gd")
const Loot := preload("res://scripts/core/loot.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Player := preload("res://scripts/game/player.gd")
const Enemy := preload("res://scripts/game/enemy.gd")
const Pickup := preload("res://scripts/game/pickup.gd")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const PICKUP_SCENE := preload("res://scenes/pickup.tscn")

signal player_died

var run: RunState
var player: Player
var enemy: Enemy
var enemies_on := true
var _respawn := 0.0
var _rng := RandomNumberGenerator.new()

@onready var camera: Camera3D = $Camera


## Call before adding the room to the tree.
func setup(state: RunState, with_enemies: bool) -> void:
	run = state
	enemies_on = with_enemies


func _ready() -> void:
	player = PLAYER_SCENE.instantiate()
	player.setup(run)
	player.position = $PlayerSpawn.position
	player.died.connect(func() -> void: player_died.emit())
	add_child(player)
	var tilt := deg_to_rad(Data.balance.camera.tilt_degrees)
	camera.rotation.x = -tilt
	_follow()
	if enemies_on:
		_spawn_enemy()


func _physics_process(delta: float) -> void:
	_follow()
	if enemy == null and enemies_on:
		_respawn -= delta
		if _respawn <= 0.0:
			_spawn_enemy()


## Turning enemies off removes the current one without a drop.
func set_enemies(on: bool) -> void:
	enemies_on = on
	_respawn = 0.0
	if not on and enemy != null:
		enemy.queue_free()
		enemy = null


func _follow() -> void:
	camera.position = player.position + camera.basis.z * Data.metres(Data.balance.camera.distance)


## At the spawn point farthest from the player.
func _spawn_enemy() -> void:
	var best := Vector3.ZERO
	for point: Node3D in $EnemySpawns.get_children():
		if point.position.distance_to(player.position) > best.distance_to(player.position):
			best = point.position
	enemy = ENEMY_SCENE.instantiate()
	enemy.position = best
	enemy.target = player
	enemy.died.connect(_on_enemy_died)
	add_child(enemy)


func _on_enemy_died() -> void:
	var items := Loot.roll(_rng)
	for i in items.size():
		var pickup: Pickup = PICKUP_SCENE.instantiate()
		pickup.setup(run.cooking, items[i], 1)
		pickup.position = enemy.position + Vector3((i - (items.size() - 1) / 2.0) * 2.6, 0.0, 0.0)
		# A hit lands during a physics callback, when new physics bodies can't be added.
		add_child.call_deferred(pickup)
	enemy.queue_free()
	enemy = null
	_respawn = Data.balance.enemy.respawn_seconds
