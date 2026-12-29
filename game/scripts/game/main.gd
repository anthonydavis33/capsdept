extends Node
## Owns the run and moves the player between rooms: kitchen, practice and dungeon.
## Keeps running while the game is paused, so the cooking screen can be closed.

const Data := preload("res://scripts/core/data.gd")
const Threads := preload("res://scripts/game/threads.gd")
const FloorPlan := preload("res://scripts/core/floor_plan.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const SaveFile := preload("res://scripts/core/save_file.gd")
const Player := preload("res://scripts/game/player.gd")
const Room := preload("res://scripts/game/room.gd")
const Station := preload("res://scripts/game/station.gd")
const DebugLabel := preload("res://scripts/game/debug_label.gd")
const Feel := preload("res://scripts/game/feel.gd")
const CookingStation := preload("res://scripts/game/cooking_station.gd")
const Stockpot := preload("res://scripts/game/stockpot.gd")
const Spore := preload("res://scripts/core/spore.gd")
const Mycelium := preload("res://scripts/game/mycelium.gd")
const MyceliumMenu := preload("res://scripts/game/mycelium_menu.gd")
const PauseMenu := preload("res://scripts/game/pause_menu.gd")
const WebKnot := preload("res://scripts/game/web_knot.gd")
const WebMenu := preload("res://scripts/game/web_menu.gd")
const CuringTable := preload("res://scripts/game/curing_table.gd")
const CuringMenu := preload("res://scripts/game/curing_menu.gd")
const Grindstone := preload("res://scripts/game/grindstone.gd")
const GrindstoneMenu := preload("res://scripts/game/grindstone_menu.gd")
const Bench := preload("res://scripts/game/bench.gd")
const BenchMenu := preload("res://scripts/game/bench_menu.gd")
const RecipeBook := preload("res://scripts/game/recipe_book.gd")
const Guest := preload("res://scripts/game/guest.gd")
const Pad := preload("res://scripts/game/pad.gd")
const StockpotMenu := preload("res://scripts/game/stockpot_menu.gd")
const BossDoor := preload("res://scripts/game/boss_door.gd")
const LongTable := preload("res://scripts/game/long_table.gd")
const Stew := preload("res://scripts/core/stew.gd")
const BossBar := preload("res://scripts/game/boss_bar.gd")
const Pack := preload("res://scripts/game/pack.gd")
const Status := preload("res://scripts/game/status.gd")
const Minimap := preload("res://scripts/game/minimap.gd")
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const SLIDE_SECONDS := 0.25
const PROMPT_ABOVE := 46.0
const PROMPT_TOP := 70.0  # higher than this, it goes below you instead
const MESSAGE_SECONDS := 4.0
const COLD_KITCHEN := "First Night. Somebody tore up the First Cookbook, and every hearth has gone out.\nThe pantry is empty. Only the left door is open."
const NEWS := {
	"hearth": "The hearth is lit. Cook what you brought, and go back in stronger.",
	"web": "Threads glow between the chefs, on the kitchen floor. What you do and find out makes them grow.",
	"chefs": "Two more chefs have come in from the dark. Walk up to one to play as them.",
	"boss_door": "The big door is unlocked. Somebody behind it is hungry.",
}

@export var save_path := "user://save.json"
@export var with_opening := true  # tests start later

var run := RunState.new()
var plan: FloorPlan
var here: Vector2i
var room: Room
var player: Player
var _rng := RandomNumberGenerator.new()
var _message_left := 0.0
var _between_rooms := false
var _grown_from := []  # what the dungeon behind the left door grew from
var _boss_spore_before := {}  # when the Mycelium was opened
var _skip_asked := false
var _ending_asked := false
var _bench_from_station := false
var _reduced_before := false  # when the run started
var _had_pad := false
var _points_before := 0  # passives, so it can say when there is another one
var _deepest_before := 0  # when facing the Critic
var _extras_before := 0  # when the stockpot was opened

@onready var world: Node2D = $World
@onready var camera: Camera2D = $World/Camera
@onready var station: Station = $StationLayer/Station
@onready var status: Status = $Hud/Status
@onready var pack: Pack = $Hud/BigMap/Pack
@onready var message: Label = $Hud/Message
@onready var prompt: Label = $Hud/Prompt
@onready var minimap: Minimap = $Hud/Minimap
@onready var boss_bar: BossBar = $Hud/BossBar
@onready var big_map: Minimap = $Hud/BigMap
@onready var stockpot_menu: StockpotMenu = $StationLayer/StockpotMenu
@onready var mycelium_menu: MyceliumMenu = $StationLayer/MyceliumMenu
@onready var curing_menu: CuringMenu = $StationLayer/CuringMenu
@onready var grindstone_menu: GrindstoneMenu = $StationLayer/GrindstoneMenu
@onready var bench_menu: BenchMenu = $StationLayer/BenchMenu
@onready var web_menu: WebMenu = $StationLayer/WebMenu
@onready var recipe_book: RecipeBook = $StationLayer/RecipeBook
@onready var pause_menu: PauseMenu = $StationLayer/PauseMenu
@onready var feel: Feel = $Feel


func _ready() -> void:
	feel.setup(camera)
	if not SaveFile.restore(run, save_path) and with_opening:
		run.begin()
	_set_up()
	go_to_kitchen("Cook a meal at the hearth, then take the left door into the dungeon." if run.nights > 0 else COLD_KITCHEN)


func _set_up() -> void:
	pause_menu.setup(save_path.get_basename() + "_settings.cfg")
	pause_menu.closed.connect(_show_pause.bind(false))
	Input.joy_connection_changed.connect(_on_pad_connected)
	status.run = run
	pack.run = run
	station.setup(run.cooking)
	station.closed.connect(_show_station.bind(false))
	recipe_book.setup(run)
	recipe_book.written.connect(_on_page_written)
	station.book_wanted.connect(_show_book.bind(true))
	recipe_book.closed.connect(_show_book.bind(false))
	run.page_read.connect(_on_page_read)
	run.trait_found.connect(_on_trait_found)
	run.part_found.connect(_on_part_found)
	grindstone_menu.setup(run)
	grindstone_menu.closed.connect(_show_grindstone.bind(false))
	grindstone_menu.changed.connect(_save_in_kitchen)
	curing_menu.setup(run)
	curing_menu.closed.connect(_show_curing.bind(false))
	curing_menu.cured.connect(_save_in_kitchen)
	bench_menu.setup(run)
	bench_menu.closed.connect(_show_bench.bind(""))
	bench_menu.began.connect(_save_in_kitchen)
	bench_menu.finished.connect(_save_in_kitchen)
	station.bench_wanted.connect(_show_bench.bind(true))
	web_menu.setup(run)
	web_menu.closed.connect(_show_web.bind(false))
	_points_before = run.passive_points()
	mycelium_menu.setup(run)
	mycelium_menu.closed.connect(_show_mycelium.bind(false))
	stockpot_menu.setup(run)
	stockpot_menu.closed.connect(_show_stockpot.bind(null))
	stockpot_menu.ate.connect(_on_stew_eaten)
	run.cooking.eaten.connect(_save_in_kitchen)
	run.loadout_changed.connect(_save_in_kitchen)


## With a new dungeon behind the left door.
func go_to_kitchen(text: String, at_door: bool = false) -> void:
	_grow_dungeon()
	if at_door:
		player.position = room.position + Vector2(FloorPlan.ENTRANCE * (Room.HALF - Vector2i.ONE)) * Data.TILE_PIXELS
	say(text)


func _grow_dungeon() -> void:
	_grown_from = [run.planted.duplicate(true), run.fed.duplicate()]
	if run.nights == 0:
		_start_plan(FloorPlan.first_night(), FloorPlan.HOME)
		return
	_start_plan(_new_dungeon(), FloorPlan.HOME)


func _new_dungeon() -> FloorPlan:
	var new_plan: FloorPlan = FloorPlan.with_dungeon(_rng, run.planted, run.fed)
	var recipe := run.hidden_page(_rng)
	while recipe != "" and not new_plan.hide_page(_rng, recipe):
		new_plan = FloorPlan.with_dungeon(_rng, run.planted, run.fed)
	return new_plan


## Someone saw a page, so the dungeon behind the left door gets one.
func _on_rumor() -> void:
	var spot := player.position
	_grow_dungeon()
	player.position = spot
	_save_in_kitchen()


func _start_run() -> void:
	SaveFile.store(run, save_path, false)
	_reduced_before = run.cooking.reducing
	run.start()


## A fresh start: new player, full health and potions.
func _start_plan(new_plan: FloorPlan, cell: Vector2i) -> void:
	for node in world.get_children():
		if node != camera:
			world.remove_child(node)
			node.queue_free()
	run.refill_potions()
	plan = new_plan
	player = PLAYER_SCENE.instantiate()
	player.setup(run)
	player.died.connect(_on_player_died)
	status.player = player
	room = _add_room(cell)
	player.position = room.position + Vector2(0, 2) * Data.TILE_PIXELS
	world.add_child(player)
	player.vitals.saved.connect(say.bind("You smell cinnamon, and get back up!"))
	camera.position = room.position
	_arrive(cell)


func _add_room(cell: Vector2i) -> Room:
	var new_room: Room = Room.scene_for(plan.rooms[cell].layout).instantiate()
	new_room.setup(run, plan, cell)
	new_room.position = Vector2(cell) * Room.SIZE
	new_room.door_used.connect(_on_door_used)
	new_room.cleared.connect(_on_room_cleared)
	new_room.announced.connect(say)
	new_room.boss_came.connect(boss_bar.show_boss)
	world.add_child(new_room)
	for node in new_room.get_children():
		if node is CookingStation:
			node.opened.connect(_show_station.bind(true))
		elif node is Stockpot:
			node.opened.connect(_show_stockpot)
		elif node is BossDoor:
			node.opened.connect(_face_boss)
		elif node is LongTable:
			node.opened.connect(_sit_down)
		elif node is Guest:
			node.heard.connect(_on_rumor, CONNECT_DEFERRED)
		elif node is CuringTable:
			node.opened.connect(_show_curing.bind(true))
		elif node is Grindstone:
			node.opened.connect(_show_grindstone.bind(true))
		elif node is Bench:
			node.opened.connect(_show_bench)
		elif node is WebKnot:
			node.opened.connect(_show_web.bind(true))
		elif node is Mycelium:
			node.opened.connect(_show_mycelium.bind(true))
	return new_room


func _arrive(cell: Vector2i) -> void:
	var came_from := here
	here = cell
	if run.in_dungeon and room.info.kind == FloorPlan.Kind.KITCHEN:
		_extract("You made it home", true)
		return
	var is_new := not room.info.visited
	var new_biome := is_new and room.info.biome != "" and not plan.biome_cells(room.info.biome).any(func(other: Vector2i) -> bool: return plan.rooms[other].visited)
	room.enter(player)
	if run.in_dungeon:
		for like in run.cooking.grow_wild(_rng):
			Feel.found(player, "Wild: like %s here" % Data.ingredients[like].name, Color(str(Data.traits.traits.wild.color)))
	if room.info.kind == FloorPlan.Kind.BOSS and _is_host_here():
		say("\"Sit. I have read you.\" The Host has no face, so they wear yours. They have your %s. When they tire, they drop it." % room.info.own.name)
	elif room.info.kind == FloorPlan.Kind.BOSS:
		var boss: Dictionary = Data.balance.enemies[Data.balance.boss.kind]
		var lines: Array[String] = []
		if not plan.boss_spore.is_empty():
			lines.append(("Level %d. %s" % [plan.boss_spore.level, Spore.secret_text(plan.boss_spore)]).strip_edges())
		lines.append("%s, %s!" % [boss.name, boss.title])
		lines.append("He brought %s!" % room.enemies[0]._stats.name if room.enemies.size() > 1 else "Smash the plates of the dishes he sends back.")
		say(" ".join(lines))
	elif run.in_dungeon and is_new:
		_open_new_room(came_from, new_biome)
	if room.info.kind == FloorPlan.Kind.KITCHEN:
		player.vitals.heal(player.vitals.max_health)
		run.hold(run.home_secondary)  # puts back what was only tried in practice
	_show_map()

func _show_map() -> void:
	minimap.show_floor(plan, here)
	big_map.show_floor(plan, here)
	pack.show_room(plan, room.info)
	var spore := plan.boss_spore if room.info.kind == FloorPlan.Kind.BOSS else plan.spore
	if _is_host_here():
		spore = {"level": room.rules.level}  # a win already made the next one harder
	status.level = spore.get("level", 0) if run.in_dungeon else 0


## Some cleared rooms fill up again. The map shows which.
func _open_new_room(came_from: Vector2i, new_biome: bool) -> void:
	var filled := plan.refill(_rng, here, came_from)
	var lines: Array[String] = []
	if here == FloorPlan.ENTRANCE and not plan.spore.is_empty():
		if plan.course > 0:
			lines.append("Course %d of the Long Table." % plan.course)
		lines.append("Level %d." % (plan.spore.level + plan.spore.get("over", 0)))  # the map screen has the modifiers
		if Spore.has_secret(plan.spore):
			lines.append(Spore.secret_text(plan.spore))
	if new_biome and not plan.is_first_night:
		lines.append("You've found the %s." % Data.biomes[room.info.biome].name)
		if room.element() != "":
			var kind: Dictionary = Data.elements.kinds[room.element()]
			lines.append("%s: half of most hits is %s." % [kind.place, kind.name])
	if room.info.kind == FloorPlan.Kind.SAFE:
		lines.append("A safe room. Leave with everything, or %sgo deeper." % ("use the stockpot and " if room.info.stew != null else ""))
	elif room.info.kind == FloorPlan.Kind.MINIBOSS:
		var bosses := Room.lair_kinds(plan, room.info).map(func(kind: String) -> Dictionary: return Data.balance.enemies[kind])
		if bosses.size() == 1:
			lines.append("%s, %s!" % [bosses[0].name, bosses[0].title])
		else:
			lines.append("%s and %s!" % [bosses[0].name, bosses[1].name])
	elif room.info.kind == FloorPlan.Kind.PAGE and not room.info.own.is_empty():
		lines.append("Your own %s guards this course. You know what it does." % room.info.own.name)
	elif room.info.kind == FloorPlan.Kind.PAGE:
		lines.append("A torn page! It cooks itself, and fights with what is written on it.")
	elif room.info.elite:
		lines.append("Elite room: tougher enemies, better ingredients." if room.info.mod == "" else "%s elite room: %s." % [Data.spores.mods[room.info.mod].name, Data.spores.mods[room.info.mod].danger.to_lower()])
	elif not filled.is_empty():
		lines.append("Something is moving again in %s." % ("a room behind you" if filled.size() == 1 else "rooms behind you"))
	elif here == FloorPlan.ENTRANCE and plan.spore.is_empty() and not plan.is_first_night:
		lines.append("Find a safe room, or fight your way back home.")
	say(" ".join(lines))


func _on_door_used(side: Vector2i) -> void:
	if room.info.kind == FloorPlan.Kind.KITCHEN and side == FloorPlan.ENTRANCE:
		run.use_spore()
		run.rumor = false
		_start_run()
	_walk(side)


## Through the big door. Like a run, it uses up the meal and what was planted for it.
func _face_boss() -> void:
	var spore := run.use_boss_spore()
	_deepest_before = run.deepest()
	_start_run()
	plan.add_boss(spore)
	if spore.is_empty():
		plan.rooms[FloorPlan.BOSS_CELL].own = run.cooking.taken
	_walk(FloorPlan.BOSS_CELL)


func _is_host_here() -> bool:
	return room.info.kind == FloorPlan.Kind.BOSS and not room.info.own.is_empty()


func _sit_down() -> void:
	_start_run()
	_next_course()


## The Mycelium takes you from course to course. You keep your health, but get new potions.
func _next_course() -> void:
	_between_rooms = true
	var number := plan.course + 1
	var before: String = plan.biomes[0] if plan.course > 0 else ""
	_clear_shots()
	room.leave()
	await Threads.carry(player, true)
	var pages := run.cooking.own_pages
	var old := room
	plan = FloorPlan.long_table(_rng, number, pages[(number - 1) % pages.size()], before)
	room = _add_room(FloorPlan.ENTRANCE)
	world.remove_child(old)
	old.queue_free()
	player.position = room.position
	camera.position = room.position
	run.refill_potions()
	for node in player.get_children():
		if node is Threads:
			node.queue_free()
	player.visible = true
	await Threads.carry(player, false)
	_between_rooms = false
	_arrive(FloorPlan.ENTRANCE)


func _walk(side: Vector2i) -> void:
	_between_rooms = true
	_clear_shots()
	room.leave()
	var old := room
	room = _add_room(here + side)
	player.set_physics_process(false)
	# Just inside the opposite door.
	var arrival := room.position - Vector2(side * (Room.HALF - Vector2i.ONE)) * Data.TILE_PIXELS
	var slide := create_tween().set_parallel()
	slide.tween_property(camera, "position", room.position, SLIDE_SECONDS)
	slide.tween_property(player, "position", arrival, SLIDE_SECONDS)
	await slide.finished
	old.queue_free()
	player.set_physics_process(true)
	_between_rooms = false
	_arrive(here + side)


func _clear_shots() -> void:
	for shot in get_tree().get_nodes_in_group("shots") + get_tree().get_nodes_in_group("effects") + get_tree().get_nodes_in_group("puffs"):
		shot.queue_free()


func _on_room_cleared() -> void:
	Feel.room_cleared()
	if room.info.kind == FloorPlan.Kind.BOSS:
		_on_boss_beaten()
	if room.info.kind == FloorPlan.Kind.MINIBOSS:
		run.cooking.reducing = true
		if run.cooking.ferment():
			Feel.found(player, "Your whole meal got better", Color(str(Data.traits.traits.fermented.color)))
		if not plan.spore.is_empty():
			_find_benches()
	elif room.is_end_of_course():
		if run.cooking.ferment():
			Feel.found(player, "Your whole meal got better", Color(str(Data.traits.traits.fermented.color)))
		run.longest_table = maxi(run.longest_table, plan.course)
		SaveFile.store(run, save_path, false)
		say("Course %d is done. The threads go deeper from here, not home." % plan.course)
	player.vitals.heal(run.stat("room_heal"))
	player.attacks.specials.room_cleared()
	if not room.info.refilled:
		run.did({FloorPlan.Kind.BOSS: "boss", FloorPlan.Kind.MINIBOSS: "miniboss"}.get(room.info.kind, "room"))
	var better := run.cooking.age()
	if not better.is_empty():
		Feel.found(player, "%s got better" % Data.item_name(better[0]), Data.item_color(better[0]))
	for info_of_room: FloorPlan.RoomInfo in plan.rooms.values():
		if info_of_room.stew != null:
			info_of_room.stew.simmer()
	_show_map()


## Saved right away, so quitting can't undo it.
func _on_boss_beaten() -> void:
	if _is_host_here():
		_on_host_beaten()
		return
	run.critic_wins += 1
	if run.critic_wins == 1:
		run.spores.append(Spore.first())
	_clear_shots()
	SaveFile.store(run, save_path, false)
	say("\"I have... no notes.\" You beat the Critic!" + (" Under his chair lies the empty spine of a book.\nDeep below the kitchen, something remembers it and wakes up. You find a Spore." if run.critic_wins == 1 else "")
			+ (" Levels 6 to 10 are open now, and there is a new table next to the Mycelium!" if run.critic_wins > 1 and _deepest_before > 0 and run.deepest() > _deepest_before else "")
			+ (" There is nothing harder than this." if plan.boss_spore.get("level", 0) == int(Data.spores.highest) else ""))


func _on_host_beaten() -> void:
	run.host_wins += 1
	run.cooking.win_page()
	_clear_shots()
	SaveFile.store(run, save_path, false)
	var first := run.host_wins == 1
	say(("The Host takes one bite. Nobody has ever seen them eat. \"So that is what it's for.\"\nThe %s is yours to cook now." % room.info.own.name)
			+ (" And in your kitchen, somebody is setting a very long table." if first else " The last page is blank again."))


func _extract(how: String, at_door: bool = false) -> void:
	var is_new := run.secondary not in run.unlocked
	var spores := run.spore_bag.size()
	var kept := run.extract()
	var news := _end_night()
	SaveFile.store(run, save_path, true)
	var text := "%s with %d ingredient%s%s." % [how, kept, "" if kept == 1 else "s", _spores_text(spores)]
	if is_new:
		text += " The %s is yours now." % run.weapon("appetizer").name
	go_to_kitchen(text + news, at_door)


func _on_player_died() -> void:
	await get_tree().create_timer(Data.balance.restart_seconds, false).timeout
	if not run.in_dungeon:
		go_to_kitchen("Knocked out in practice. Nothing lost.")
		return
	if room.info.kind == FloorPlan.Kind.BOSS and not room.info.cleared:
		var share := _boss_health_left()
		run.die(_rng)
		SaveFile.store(run, save_path, true)
		if _is_host_here():
			go_to_kitchen("\"You wrote this. You should know how it ends.\" The Host had %d%% of their health left. You only lost the meal." % share)
			return
		go_to_kitchen("\"Zero stars.\" The Critic had %d%% of his health left. You only lost the meal." % share)
		return
	var found := run.bag_size()
	var lost := run.secondary
	var spores := ceili(run.spore_bag.size() / 2.0)
	var kept := run.die(_rng)
	var news := _end_night()
	SaveFile.store(run, save_path, true)
	var text := "Knocked out. You kept %d of the %d ingredients you found%s." % [kept, found, _spores_text(spores)]
	if lost not in run.unlocked:
		text += " You lost the %s." % Data.weapons[lost].name
	go_to_kitchen(text + news)


## Another run is over, which may open something in the kitchen. Returns what to say about it.
func _end_night() -> String:
	if plan.is_first_night and not plan.has_found_way_out():
		return "\nTry again. There must be a way out somewhere behind that door."
	var text := ""
	for what in run.end_night():
		if NEWS.has(what):
			text += "\n" + NEWS[what]
	if run.cooking.reducing and not _reduced_before:
		text += "\nBeating a miniboss taught you something: at the hearth, three of a kind now cook down into a better one."
	if run.favor.is_empty():
		run.ask_favor(_rng)
		if not run.favor.is_empty():
			text += "\n%s has a wish, and has seen a torn page." % run.favor.guest
	return text


func _on_trait_found(id: String) -> void:
	say("Something new: a %s ingredient. It %s." % [Data.traits.traits[id].name, Data.traits.traits[id].text])


## Says so when you have another passive to learn.
func _watch_growth() -> void:
	var points := run.passive_points()
	if points > _points_before and run.is_open("web"):
		Feel.found(player, "A new thread grows", WebKnot.GLOW)
	_points_before = points


func _spores_text(amount: int) -> String:
	return "" if amount == 0 else " and %d Spore%s" % [amount, "" if amount == 1 else "s"]


func _boss_health_left() -> int:
	return ceili(100.0 * boss_bar.boss.vitals.health / boss_bar.boss.vitals.max_health) if is_instance_valid(boss_bar.boss) else 0


## A finished run saves for itself, once the bag is dealt with.
func _save_in_kitchen() -> void:
	if not run.in_dungeon:
		SaveFile.store(run, save_path, true)


## Longer texts stay longer.
func say(text: String) -> void:
	text = Pad.words(text)
	message.text = text
	_message_left = maxf(MESSAGE_SECONDS, text.length() * 0.055)


## Uses _input, not _unhandled_input, so no control can swallow a key.
func _input(event: InputEvent) -> void:
	Pad.notice(event)
	var trying := Data.testing and room.info.kind == FloorPlan.Kind.PRACTICE
	if pause_menu.visible:
		if not (Pad.is_back(event) or event.is_action_pressed("pause")):
			return
		_show_pause(false)
	elif stockpot_menu.visible:
		if not Pad.is_back(event):
			return
		_show_stockpot(null)
	elif mycelium_menu.visible:
		if not Pad.is_back(event):
			return
		_show_mycelium(false)
	elif grindstone_menu.visible:
		if not Pad.is_back(event):
			return
		grindstone_menu.go_back()
	elif curing_menu.visible:
		if not Pad.is_back(event):
			return
		_show_curing(false)
	elif bench_menu.visible:
		if not Pad.is_back(event) or (bench_menu.is_playing() and event.is_action_pressed("interact")):
			return
		_show_bench("")
	elif web_menu.visible:
		if not Pad.is_back(event):
			return
		_show_web(false)
	elif recipe_book.visible:
		if not Pad.is_back(event):
			return
		_show_book(false)
	elif station.visible:
		if not Pad.is_back(event):
			return
		_show_station(false)
	elif event.is_action_pressed("map") or (big_map.visible and Pad.is_back(event)):
		big_map.visible = not big_map.visible
	elif event.is_action_pressed("pause") and not _between_rooms and not player.vitals.is_dead():
		_show_pause(true)
	elif event.is_action_pressed("toggle_debug") and Data.testing:
		DebugLabel.shown = not DebugLabel.shown
	elif event.is_action_pressed("interact") and not _between_rooms and not player.vitals.is_dead():
		_interact()
	elif run.nights == 0 and not run.in_dungeon and event.is_action_pressed("skip"):
		_skip_opening()
	elif event.is_action_pressed("next_weapon") and trying:
		_try_next_weapon()
	elif event.is_action_pressed("toggle_enemies") and trying:
		room.set_enemies(not room.enemies_on)
	elif event.is_action_pressed("toggle_feel") and trying:
		Feel.on = not Feel.on
		say("Hit effects and sounds are %s." % ("on" if Feel.on else "off"))
	elif event.is_action_pressed("next_enemy") and trying:
		say("Now fighting: %s." % room.next_practice_enemy())
	elif event.is_action_pressed("next_miniboss") and trying:
		say("Now fighting: %s." % room.next_practice_miniboss())
	elif event.is_action_pressed("restock") and trying:
		_restock()
	elif event.is_action_pressed("add_spores") and trying:
		_add_spores()
	elif event.is_action_pressed("try_ending") and trying:
		_try_ending()
	else:
		return
	get_viewport().set_input_as_handled()


## Asks twice, like the big door.
func _skip_opening() -> void:
	if not _skip_asked:
		_skip_asked = true
		say("Skip the first night, with everything open? Press {skip} again.")
		return
	run.skip_opening()
	SaveFile.store(run, save_path, true)
	go_to_kitchen("Cook a meal at the hearth, then take the left door into the dungeon.")


## The Mycelium pulls you under, and lets you go next to itself in the kitchen.
func _go_under() -> void:
	_between_rooms = true
	player.position = room.position
	await Threads.carry(player, true)
	if _is_host_here():
		_extract("You won your page back, and the Mycelium brought you home")
	elif plan.course > 0:
		_extract("You leave the Long Table after %s" % ("%d course%s," % [plan.course - 1, "" if plan.course == 2 else "s"] if plan.course > 1 else "the first few bites,"))
	elif room.info.kind == FloorPlan.Kind.BOSS:
		_extract("You beat the Critic, and the Mycelium brought you home")
	else:
		_extract("The Mycelium brought you home" if run.is_mycelium_awake() else "Something under the floor carried you home")
	player.position = room.position + room.get_node("Mycelium").position + Vector2(0, 58)
	await Threads.carry(player, false)
	_between_rooms = false


func _interact() -> void:
	if room.is_end_of_course() and room.is_at_way_out():
		_next_course()
		return
	if room.is_at_way_out():
		_go_under()
		return
	var usable := room.usable_nearby()
	if usable != null:
		var text := usable.use()
		if text != "":
			say(text)


## For testing: any secondary, found or not. The kitchen puts it back.
func _try_next_weapon() -> void:
	var ids: Array = Data.weapons.keys().filter(Data.is_secondary)
	run.hold(ids[(ids.find(run.secondary) + 1) % ids.size()])
	say("Trying the %s, in practice only." % run.weapon("appetizer").name)


## For testing: one of every ingredient in every quality, one with each trait, every station and part.
func _restock() -> void:
	run.cooking.benches.assign(Data.benches.benches.keys())
	for id: String in Data.weapons:
		if not Data.is_secondary(id) and not run.has_part("head/" + id):
			run.parts.append("head/" + id)
	for what: String in ["handle", "temper"]:
		for part in run.choices_of(what):
			if not run.has_part(part):
				run.parts.append(part)
	for id: String in Data.ingredients:
		for quality: int in [1, 2, 3]:
			run.cooking.add(Data.make_item(id, quality))
	var ids := Data.pantry()
	for extra: String in Data.traits.traits:
		run.cooking.add(Data.make_item(ids[_rng.randi() % ids.size()], 3, extra))
	for id: String in Data.twists.recipes:
		var needed := Data.mix_trait(id)
		if not needed.is_empty():
			run.cooking.add(Data.make_item("honey" if needed.on == "" else str(needed.on), 3, needed.id))


## For testing: every page mended, so you can write your own. That can't be undone, so it asks twice and
## keeps the save from before.
func _try_ending() -> void:
	if run.cooking.is_whole():
		say("The book is whole. Its last page is blank, for you to write on.")
	elif not _ending_asked:
		_ending_asked = true
		say("Mend the whole book, to try the ending? Your save from before is kept next to it. Press F9 again.")
	else:
		SaveFile.store(run, save_path.get_basename() + "_before_ending.json", true)
		for id: String in Data.twists.recipes:
			run.cooking.known_mixes[id] = true
		run.critic_wins = maxi(run.critic_wins, 1)
		_save_in_kitchen()
		say("Every page is mended. Open the book at the hearth, and turn to the last page.")


## For testing: one of every level, each with another quality.
func _add_spores() -> void:
	for level in range(1, int(Data.spores.highest) + 1):
		run.spores.append(Spore.make(_rng, level, (level + 1) % 3 + 1))
	for level: int in [1, 5, 10]:
		run.spores.append(Spore.make(_rng, level, 0, true))
	say("A Spore of every level and three boss Spores, for testing. The Mycelium in the kitchen takes them.")


func _process(delta: float) -> void:
	_message_left -= delta
	_watch_growth()
	if _had_pad != Pad.used:
		_had_pad = Pad.used
		big_map.queue_redraw()
	message.visible = _message_left > 0.0 and message.text != ""
	prompt.text = _prompt_text()
	prompt.visible = prompt.text != ""
	if prompt.visible:
		_place_prompt()
	Feel.badly_hurt(player.vitals.health / player.vitals.max_health)


## Above the thing it is about, or below you if that is too high up.
func _place_prompt() -> void:
	var usable := room.usable_nearby()
	var you := player.get_global_transform_with_canvas().origin
	var spot := you if usable == null else usable.get_global_transform_with_canvas().origin
	prompt.reset_size()
	var y := spot.y - PROMPT_ABOVE - (usable.lift if usable != null else 0.0) - prompt.size.y
	if y < PROMPT_TOP:
		y = you.y + 26.0
	var most := get_viewport().get_visible_rect().size.x - prompt.size.x - 8.0
	prompt.position = Vector2(clampf(spot.x - prompt.size.x / 2.0, 8.0, most), y).round()


func _prompt_text() -> String:
	if _between_rooms:
		return ""
	if room.is_end_of_course() and room.is_at_way_out():
		return Pad.words("{interact}") + ": on to course %d" % (plan.course + 1)
	if room.is_at_way_out():
		return Pad.words("{interact}") + ": leave with %d ingredient%s" % [run.bag_size(), "" if run.bag_size() == 1 else "s"]
	var usable := room.usable_nearby()
	return "" if usable == null else usable.prompt().replace("E: ", Pad.words("{interact}: "))


func _show_pause(open: bool) -> void:
	if open:
		pause_menu.open(run.in_dungeon)
	pause_menu.visible = open
	get_tree().paused = open


## Stops when the controller you play with is gone, for example because its battery is empty.
func _on_pad_connected(device: int, connected: bool) -> void:
	if not connected and Pad.used and device == Pad.device and not get_tree().paused and not _between_rooms:
		_show_pause(true)


func _show_station(open: bool) -> void:
	if not open:
		get_viewport().gui_cancel_drag()
	if open:
		station.open()
	station.visible = open
	$Hud.visible = not open
	get_tree().paused = open


## Over the station, which waits below it.
func _show_book(open: bool) -> void:
	if open:
		get_viewport().gui_cancel_drag()
		recipe_book.open()
	recipe_book.visible = open
	station.visible = not open


## Saved at once, so not even quitting loses it. The bag isn't in the save, only what is safe.
func _on_page_read(id: String) -> void:
	run.did("page")
	SaveFile.store(run, save_path, not run.in_dungeon)
	var first := run.cooking.pages.size() == 1
	say("%s %s%s" % ["A torn page of the First Cookbook!" if first else "A torn page!", run.cooking.page_text(id), "\nCook it at the hearth to mend the page. What's left of the book is there." if first else ""])


## Saved at once, so nobody can take it back.
func _on_page_written() -> void:
	_save_in_kitchen()
	say("The ink is still wet when the page is gone. Behind the big door, somebody starts to read your %s out loud." % run.cooking.taken.name)


func _show_grindstone(open: bool) -> void:
	if open:
		grindstone_menu.open()
	grindstone_menu.visible = open
	$Hud.visible = not open
	get_tree().paused = open


## Saved at once, like torn pages.
func _on_part_found(part: String, is_new: bool) -> void:
	SaveFile.store(run, save_path, not run.in_dungeon)
	var about := Data.part_about(part)
	var what: String = "a head for %s's weapon" % Data.chefs[about.chef].name if part.begins_with("head/") else "a handle for any chef's weapon"
	if is_new:
		say("%s: %s, %s. Yours now. Fit it at the grindstone in the kitchen." % [about.name + (" handle" if part.begins_with("handle/") else ""), what, about.about])
	else:
		say("You have the %s already, so it becomes iron: %d. The grindstone takes it for parts you're missing." % [about.name, run.iron])


func _show_curing(open: bool) -> void:
	if open:
		curing_menu.open()
	curing_menu.visible = open
	$Hud.visible = not open
	get_tree().paused = open


## Saved at once, like torn pages.
func _find_benches() -> void:
	var names: Array[String] = []
	for kind in Room.lair_kinds(plan, room.info):
		var dish := run.find_bench(kind)
		if dish != "":
			names.append("the %s, which cooks your %s better" % [Data.benches.benches[dish].name, Data.dish_name(dish)])
	if names.is_empty():
		return
	SaveFile.store(run, save_path, false)
	say("The Mycelium drags something home for your kitchen: %s." % " and ".join(names))


## "" closes it. Opened from the hearth, it goes back there.
func _show_bench(dish: String, from_station: bool = false) -> void:
	if dish != "":
		get_viewport().gui_cancel_drag()
		_bench_from_station = from_station
		bench_menu.open(dish)
	else:
		bench_menu.close()
	bench_menu.visible = dish != ""
	station.visible = dish == "" and _bench_from_station
	$Hud.visible = dish == "" and not _bench_from_station
	get_tree().paused = dish != "" or _bench_from_station


func _show_web(open: bool) -> void:
	if open:
		web_menu.open()
	web_menu.visible = open
	$Hud.visible = not open
	get_tree().paused = open
	if not open:
		_save_in_kitchen()


## Closing it grows a new dungeon if something changed.
func _show_mycelium(open: bool) -> void:
	if open:
		_boss_spore_before = run.planted_boss
		mycelium_menu.open()
	mycelium_menu.visible = open
	$Hud.visible = not open
	get_tree().paused = open
	if open:
		return
	if _boss_spore_before != run.planted_boss:
		_save_in_kitchen()
		say("The roots let go of the big door." if run.planted_boss.is_empty() else "The roots reach for the big door. A level %d Critic waits behind it." % run.planted_boss.level)
	if _grown_from == [run.planted, run.fed]:
		return
	var spot := player.position
	_grow_dungeon()
	player.position = spot
	_save_in_kitchen()
	say("The roots shift. A %s now waits behind the left door." % ("regular dungeon" if run.planted.is_empty() else "level %d dungeon" % run.planted.level))


## Null closes it.
func _show_stockpot(stew: Stew) -> void:
	if stew != null:
		_extras_before = run.cooking.extras.size()
		stockpot_menu.open(stew)
	else:
		_show_map()
	stockpot_menu.visible = stew != null
	$Hud.visible = stew == null
	get_tree().paused = stew != null


func _on_stew_eaten(healing: float) -> void:
	var added := run.cooking.extras.size() > _extras_before
	player.vitals.heal(healing)
	_show_stockpot(null)
	var news: Array[String] = []
	if added:
		news = run.cooking.news()
	var text := "That hits the spot. +%d health." % roundi(healing)
	if added:
		text += " Added to your Main Dish: %s." % ", ".join(run.cooking.extras.slice(_extras_before).map(Data.item_name))
	if not news.is_empty():
		text += "\n" + "   ".join(news)
	say(text)
