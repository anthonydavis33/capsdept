extends Node
## Owns the run state and swaps rooms. Keeps running while the game is paused, so C always works.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Room := preload("res://scripts/game/room.gd")
const Station := preload("res://scripts/game/station.gd")
const DebugLabel := preload("res://scripts/game/debug_label.gd")
const ROOM_SCENE := preload("res://scenes/room.tscn")

var run := RunState.new()
var room: Room
var enemies_on := true

@onready var station: Station = $StationLayer/Station
@onready var info: Label = $Hud/Info


func _ready() -> void:
	station.setup(run.cooking)
	_start_room()


## Uses _input, not _unhandled_input, so no control can swallow the station's key.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_station"):
		_show_station(not station.visible)
	elif event.is_action_pressed("ui_cancel") and station.visible:
		_show_station(false)
	elif event.is_action_pressed("toggle_debug"):
		DebugLabel.shown = not DebugLabel.shown
	elif event.is_action_pressed("toggle_enemies"):
		enemies_on = not enemies_on
		room.set_enemies(enemies_on)
	elif event.is_action_pressed("restock"):
		_restock()
	else:
		return
	get_viewport().set_input_as_handled()


## For testing: one of every ingredient in every quality.
func _restock() -> void:
	for id: String in Data.ingredients:
		for quality: int in [1, 2, 3]:
			run.cooking.add(Data.make_item(id, quality))


func _process(_delta: float) -> void:
	var vitals := room.player.vitals
	var lines: Array[String] = []
	if vitals.is_dead():
		lines.append("Knocked out")
	else:
		lines.append("Health %d / %d" % [ceili(vitals.health), roundi(vitals.max_health)])
		if vitals.shield > 0.0:
			lines[0] += "  + %d shield" % ceili(vitals.shield)
	lines.append("Dash ready" if room.player.dodge_wait <= 0.0 else "Dash in %.1f s" % room.player.dodge_wait)
	lines.append("Potions %d" % run.potions + ("  (active %.0f s)" % ceilf(run.potion_left) if run.potion_left > 0.0 else ""))
	lines.append("No meal yet" if run.cooking.meal.is_empty() else "")
	lines.append_array(run.cooking.meal_lines())
	info.text = "\n".join(lines)


func _show_station(open: bool) -> void:
	if not open:
		get_viewport().gui_cancel_drag()
	station.visible = open
	$Hud.visible = not open
	get_tree().paused = open


func _start_room() -> void:
	if room != null:
		remove_child(room)
		room.queue_free()
	room = ROOM_SCENE.instantiate()
	room.process_mode = Node.PROCESS_MODE_PAUSABLE
	room.setup(run, enemies_on)
	room.player_died.connect(_on_player_died)
	add_child(room)


func _on_player_died() -> void:
	await get_tree().create_timer(Data.balance.restart_seconds, false).timeout
	run.refill_potions()
	_start_room()
