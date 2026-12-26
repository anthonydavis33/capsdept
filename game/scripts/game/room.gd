extends Node2D
## One screen-sized room: 13 x 7 tiles of floor inside walls, painted on the Tiles layer.
## (0, 0) is the middle of the room. For now it holds the player, a practice dummy,
## one enemy at a time, and what it drops.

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
var _grid := AStarGrid2D.new()

@onready var tiles: TileMapLayer = $Tiles


## Call before adding the room to the tree.
func setup(state: RunState, with_enemies: bool) -> void:
	run = state
	enemies_on = with_enemies


func _ready() -> void:
	_build_grid()
	player = PLAYER_SCENE.instantiate()
	player.setup(run)
	player.position = $PlayerSpawn.position
	player.died.connect(func() -> void: player_died.emit())
	add_child(player)
	if enemies_on:
		_spawn_enemy()


func _physics_process(delta: float) -> void:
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


func _build_grid() -> void:
	_grid.region = tiles.get_used_rect()
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for cell in tiles.get_used_cells():
		if is_solid(cell):
			_grid.set_point_solid(cell)


func is_solid(cell: Vector2i) -> bool:
	var tile := tiles.get_cell_tile_data(cell)
	return tile == null or tile.get_collision_polygons_count(0) > 0


func cell_at(point: Vector2) -> Vector2i:
	return tiles.local_to_map(tiles.to_local(point))


func centre_of(cell: Vector2i) -> Vector2:
	return tiles.to_global(tiles.map_to_local(cell))


## The next tile to walk to on the way around walls and crates.
func next_step(from: Vector2, to: Vector2) -> Vector2:
	var path := _grid.get_id_path(cell_at(from), cell_at(to), true)
	return centre_of(path[1]) if path.size() > 1 else to


## At the spawn point farthest from the player.
func _spawn_enemy() -> void:
	var best: Node2D = null
	for point: Node2D in $EnemySpawns.get_children():
		if best == null or point.position.distance_to(player.position) > best.position.distance_to(player.position):
			best = point
	enemy = ENEMY_SCENE.instantiate()
	enemy.position = best.position
	enemy.target = player
	enemy.find_way = next_step
	enemy.died.connect(_on_enemy_died)
	add_child(enemy)


func _on_enemy_died() -> void:
	var cell := cell_at(enemy.global_position)
	for item in Loot.roll(_rng):
		var pickup: Pickup = PICKUP_SCENE.instantiate()
		pickup.setup(run.cooking, item, 1)
		pickup.position = to_local(centre_of(cell))
		add_child(pickup)
		cell = _free_neighbour(cell)
	enemy.queue_free()
	enemy = null
	_respawn = Data.balance.enemy.respawn_seconds


## So two drops don't lie on top of each other or inside a wall.
func _free_neighbour(cell: Vector2i) -> Vector2i:
	for side: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		if not is_solid(cell + side):
			return cell + side
	return cell
