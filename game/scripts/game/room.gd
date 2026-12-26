extends Node3D
## One test room: the player, one enemy at a time, and what it drops.

const Data := preload("res://scripts/core/data.gd")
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
var _respawn := 0.0

@onready var camera: Camera3D = $Camera


## Call before adding the room to the tree.
func setup(state: RunState) -> void:
	run = state


func _ready() -> void:
	player = PLAYER_SCENE.instantiate()
	player.setup(run)
	player.position = $PlayerSpawn.position
	player.died.connect(func() -> void: player_died.emit())
	add_child(player)
	var tilt := deg_to_rad(Data.balance.camera.tilt_degrees)
	camera.rotation.x = -tilt
	_follow()
	_spawn_enemy()


func _physics_process(delta: float) -> void:
	_follow()
	if enemy == null:
		_respawn -= delta
		if _respawn <= 0.0:
			_spawn_enemy()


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
	var drop: Dictionary = Data.balance.enemy.drop
	var pickup: Pickup = PICKUP_SCENE.instantiate()
	pickup.setup(run.cooking, Data.make_item(drop.id, int(drop.quality)), int(drop.count))
	pickup.position = enemy.position
	# A hit lands during a physics callback, when new physics bodies can't be added.
	add_child.call_deferred(pickup)
	enemy.queue_free()
	enemy = null
	_respawn = Data.balance.enemy.respawn_seconds
