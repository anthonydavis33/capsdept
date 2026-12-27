extends Node
## Look test, only with `-- --look`: a Garden room in the new style with the three taller chefs. It has
## its own save, and nothing of it is in the normal game.

const Data := preload("res://scripts/core/data.gd")
const FloorPlan := preload("res://scripts/core/floor_plan.gd")
const SAVE := "user://look_test.json"
const CHEFS := {KEY_1: "button", KEY_2: "portobello", KEY_3: "enoki"}
const ROOM := Vector2i.LEFT
const ENEMIES := [["tomato", 8, -5], ["carrot", 10, 2], ["pea_pod", -10, -5]]

static var on := false

var main: Node


static func wanted() -> bool:
	return "--look" in OS.get_cmdline_user_args()


static func plan() -> FloorPlan:
	var all := FloorPlan.kitchen()
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/look_test.json"))
	var room := FloorPlan.RoomInfo.new(FloorPlan.Kind.SAFE, "open")
	room.biome = "garden"
	room.depth = 1
	room.staged = layout
	room.doors.assign([-ROOM])
	all.rooms[ROOM] = room
	all.rooms[FloorPlan.HOME].doors.append(ROOM)
	all.biomes.assign(["garden"])
	return all


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo) or main.player.vitals.is_dead():
		return
	if CHEFS.has(event.physical_keycode):
		main.run.chef = CHEFS[event.physical_keycode]
		main.run.loadout_changed.emit()
	elif event.physical_keycode == KEY_4 and main.room.info.staged.has("map") and main.room.enemies.is_empty():
		for one: Array in ENEMIES:
			main.room.spawn_enemy(one[0], Vector2(one[1], one[2]) * Data.TILE_PIXELS, 1.0)
