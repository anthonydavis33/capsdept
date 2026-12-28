extends "res://scripts/game/miniboss.gd"
## The Critic, the first boss. Sits behind his table and judges you with giant cutlery. Now and then
## he sends back a dish: it stops working until you smash its plate. Once every plate is broken he's
## lost for words, and takes extra damage. Furious, he sends back two at once. At each quarter of his
## health nothing hurts him until the plates are gone, so even the best meal has to deal with them.

const Cutlery := preload("res://scripts/game/cutlery.gd")
const Shot := preload("res://scripts/game/shot.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const WINE := Color(0.75, 0.15, 0.35)
const ORDER := ["fork", "knife", "send_back", "spit"]
const PICTURES := 8  # in each row of his sheet
const ROWS := ["idle", "fork", "knife", "wine", "slam", "bell", "lid", "shock", "fume"]
const LOOPS := {"idle": 1.4, "bell": 0.7, "fume": 0.9}  # seconds
const HITS := 0.5  # of the movement, when his fork, knife or fists come down
const AFTER := 0.3  # seconds before he sits up again
const DRINK_SECONDS := 0.5
const SIPS := 6  # pictures of him drinking, the rest is spitting
const SPIT_SECONDS := 0.4
const BELL_SECONDS := 1.4
const CLOTH := 134.0  # pixels, where his table starts in each picture
const TABLE := 34.0  # pixels, his fork starts in front of it
const LID_SECONDS := 0.2
const MOUTH := Vector2(0, 26)  # where he spits from, below the table
const PLATE_SPOTS: Array[Vector2] = [Vector2(-13, -6), Vector2(13, -6), Vector2(-14, 1), Vector2(14, 1), Vector2(-10, 7), Vector2(10, 7)]  # tiles from the middle of the room
const CUTS := [0.0, PI / 4.0, PI / 2.0, PI * 0.75]

var plates: Array[Node2D] = []
var mods: Array = []  # from a boss Spore, see spores.json
var guarded := false
var _passed := 0  # how many of guards_at
var _turn := 0
var _slammed := false  # never twice in a row, so you can come back
var _steps: Array[Callable] = []  # what is left of the current attack
var _step_in := 0.0
var _step_gap := 0.0
var _clock := 0.0
var _blows: Array[Dictionary] = []  # what he is about to do: {row, seconds, at}, where `at` is when it lands
var _spat := -INF
var _rang := -INF
var _shut := 0.0  # how far his lid is down, from 0 to 1

@onready var cloth: Sprite2D = $Cloth


func setup(kind: String, health_factor: float, _elite: bool = false) -> void:
	super(kind, health_factor, false)


## Checked before anything else, so a big hit can't skip one. Without a meal there is nothing to send
## back, and he never stops you.
func _physics_process(delta: float) -> void:
	if _passed < _stats.guards_at.size() and not _is_gone() and is_instance_valid(target):
		var line: float = vitals.max_health * _stats.guards_at[_passed]
		if vitals.health <= line:
			_passed += 1
			angry = angry or line <= vitals.max_health / 2.0
			if not plates.is_empty() or not target.run.cooking.served_dishes().is_empty():
				vitals.health = line
				guarded = true
				_send_back()
	super(delta)


## He always gets the last word.
func _finish_share() -> float:
	return 0.0


func _is_protected() -> bool:
	return guarded or super()


func _act(to_target: Vector2, delta: float) -> void:
	facing = Vector2(signf(to_target.x), 0) if absf(to_target.x) > 8.0 else facing
	match state:
		State.CHASE:
			if _cooldown <= 0.0:
				_choose(to_target)
		State.WINDUP:
			_step_in -= delta
			if _step_in <= 0.0 and not _steps.is_empty():
				_step_in = _step_gap
				_steps.pop_front().call()
			if _state_left <= 0.0 and _steps.is_empty():
				_rest()
		State.DIZZY:
			if _state_left <= 0.0:
				_rest()


func _rest() -> void:
	state = State.CHASE
	marker.radius = 0.0
	_cooldown = _stats.angry_interval if angry else _stats.attack_interval


func _choose(to_target: Vector2) -> void:
	if to_target.length() <= Data.pixels(_stats.slam_radius) and not _slammed:
		_slammed = true
		_attack([_ready_slam, _slam], _stats.slam_windup, 0.1)
		return
	_slammed = false
	var next: String = ORDER[_turn % ORDER.size()]
	_turn += 1
	match next:
		"fork":
			_attack(_with_wine(_times(_stab, 2 if angry else 1)), _stats.fork_gap, _stats.fork_windup)
		"knife":
			_attack(_with_wine(_times(_cut, int(_stats.cuts) + (1 if angry else 0))), _stats.cut_gap, _stats.cut_windup)
		"spit":
			_attack(_times(_spit, int(_stats.waves) + (1 if angry else 0)), _stats.wave_gap, 0.3)
		"send_back":
			_send_back()


## Does these one after the other, then waits for the last one to land.
func _attack(steps: Array[Callable], gap: float, after: float) -> void:
	state = State.WINDUP
	marker.radius = 0.0
	_steps = steps
	_step_gap = gap
	_step_in = 0.0
	_state_left = gap * (steps.size() - 1) + after


func _times(what: Callable, amount: int) -> Array[Callable]:
	var steps: Array[Callable] = []
	for i in amount:
		steps.append(what)
	return steps


## Vintage: a ring of wine after everything else.
func _with_wine(steps: Array[Callable]) -> Array[Callable]:
	if "vintage" in mods:
		steps.append(_spit)
	return steps


## Three prongs with room to stand in between.
func _stab() -> void:
	_swing("fork", _stats.fork_windup)
	var way := global_position.direction_to(target.global_position)
	for i: int in [-1, 0, 1]:
		_lay(global_position + way * TABLE + way.orthogonal() * i * Data.pixels(_stats.prong_gap), way, Data.pixels(_stats.reach), Data.pixels(_stats.prong_radius), _stats.fork_windup, Cutlery.Kind.PRONG)


## Right through where you are, so keep moving. With Crosscut two at once, and the way out is between them.
func _cut() -> void:
	_swing("knife", _stats.cut_windup)
	var way := Vector2.from_angle(CUTS.pick_random())
	var reach := Data.pixels(_stats.reach)
	for each: Vector2 in [way, way.orthogonal()] if "crosscut" in mods else [way]:
		_lay(target.global_position - each * reach / 2.0, each, reach, Data.pixels(_stats.cut_radius), _stats.cut_windup, Cutlery.Kind.KNIFE)


func _lay(from: Vector2, way: Vector2, reach: float, radius: float, seconds: float, what: Cutlery.Kind) -> void:
	var piece := Cutlery.new()
	piece.setup(target, from, way, reach, radius, seconds, _damage, what)
	if what == Cutlery.Kind.PRONG and "flambe" in mods:
		piece.burns(Data.spores.boss_mods.flambe.seconds, roundf(_damage * Data.spores.boss_mods.flambe.damage))
	died.connect(piece.queue_free)
	target.get_parent().add_child(piece)


## Every other wave goes through the gaps of the last.
func _spit() -> void:
	_spat = _clock
	Feel.sound("throw", 0.5)
	var amount := int(_stats.drops)
	for i in amount:
		var shot: Shot = SHOT_SCENE.instantiate()
		var angle := TAU * (i + (0.5 if _steps.size() % 2 == 0 else 0.0)) / amount
		shot.setup(self, Vector2.from_angle(angle), Hit.new(roundf(_damage * _stats.spit_damage)), _stats.spit_speed, _stats.reach, PLAYER_LAYER)
		shot.tint = WINE
		shot.radius = 8.0
		shot.position = position + MOUTH
		get_parent().add_child(shot)


func _ready_slam() -> void:
	_swing("slam", _stats.slam_windup)
	marker.radius = Data.pixels(_stats.slam_radius)
	marker.color = WARN_COLOR
	Feel.sound("dash", 0.5)


func _slam() -> void:
	Feel.crashed()
	for victim in _fighters_in(global_position, Data.pixels(_stats.slam_radius), PLAYER_LAYER):
		victim.take_hit(Hit.new(_damage))
	marker.radius = 0.0


## Nothing to send back means he moves on to the next attack.
func _send_back() -> void:
	var dishes: Array = target.run.cooking.served_dishes()
	if dishes.is_empty() or not plates.is_empty():
		return
	dishes.shuffle()
	dishes = dishes.slice(0, (2 if angry else 1) + int("picky" in mods))
	var middle: Vector2 = target.room_centre
	var spots := PLATE_SPOTS.map(func(spot: Vector2) -> Vector2: return middle + spot * Data.TILE_PIXELS)
	spots.shuffle()
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(target.global_position) > b.distance_to(target.global_position))
	spots = spots.slice(0, 4)  # not right next to you
	spots.shuffle()
	for i in dishes.size():
		var plate: Node2D = spawn.call("plate", spots[i])
		plate.hold(dishes[i], target.run.cooking)
		plates.append(plate)
		plate.died.connect(_on_plate_smashed.bind(plate))
		died.connect(plate.wither)
	_rang = _clock
	var names: Array = dishes.map(Data.dish_name)
	var what := "plate" if names.size() == 1 else "plates"
	announced.emit("\"The %s? Send %s back!\"  %s" % [", the ".join(names.slice(0, -1)) + (" and the " if names.size() > 1 else "") + names[-1], "it" if names.size() == 1 else "them",
			("Nothing hurts him until you smash the %s." if guarded else "Smash the %s.") % what])
	Feel.sound("block", 0.7)
	_attack([] as Array[Callable], 0.0, 0.8)


func _on_plate_smashed(plate: Node2D) -> void:
	plates.erase(plate)
	if plates.is_empty() and not vitals.is_dead():
		guarded = false
		_steps.clear()
		_blows.clear()
		marker.radius = 0.0
		state = State.DIZZY
		_state_left = _stats.dizzy_seconds
		announced.emit("The Critic is lost for words! Hit him now.")


## He doesn't move for anyone.
func _make_room() -> void:
	velocity = Vector2.ZERO


## Shows him doing this, so that it comes down after that many seconds.
func _swing(row: String, seconds: float) -> void:
	_blows.append({"row": row, "seconds": seconds, "at": _clock + seconds})


func _update_vitals(delta: float) -> void:
	super(delta)
	sprite.rotation = 0.0  # his table stands still
	_draw_cloth.call_deferred()
	if is_frozen():
		return
	_clock += delta
	_shut = move_toward(_shut, 1.0 if guarded else 0.0, delta / LID_SECONDS)
	while not _blows.is_empty() and _clock >= _blows[0].at + AFTER * (0.5 if _blows.size() > 1 else 1.0):
		_blows.pop_front()
	sprite.frame = _picture()


## His table again, over the one in his picture, because it never changes color with him.
func _draw_cloth() -> void:
	var size := sprite.texture.get_size() / Vector2(sprite.hframes, sprite.vframes)
	cloth.region_rect = Rect2(Vector2(sprite.frame_coords) * size + Vector2(0, CLOTH), size - Vector2(0, CLOTH))
	cloth.offset = sprite.offset + Vector2(0, CLOTH / 2.0)


func _picture() -> int:
	if state == State.DIZZY:
		var over: float = _stats.dizzy_seconds - _state_left
		return _at("shock", over / 0.6 if over < 0.6 else 0.5 + fmod(over, 0.8) / 1.6)
	if not _blows.is_empty():
		var blow := _blows[0]
		if _clock < blow.at:
			return _at(blow.row, clampf(1.0 - (blow.at - _clock) / blow.seconds, 0.0, 1.0) * HITS * 0.99)
		return _at(blow.row, lerpf(HITS, 1.0, (_clock - blow.at) / AFTER))
	var sips := float(SIPS) / PICTURES
	if _clock < _spat + SPIT_SECONDS:
		return _at("wine", lerpf(sips, 1.0, (_clock - _spat) / SPIT_SECONDS))
	if _clock < _rang + BELL_SECONDS * (0.5 if guarded else 1.0):
		return _loop("bell")
	if _shut > 0.0:
		return _at("lid", _shut * 0.99)
	if state == State.CHASE and _cooldown < DRINK_SECONDS and ORDER[_turn % ORDER.size()] == "spit":
		return _at("wine", (1.0 - _cooldown / DRINK_SECONDS) * sips * 0.99)
	return _loop("fume" if angry else "idle")


func _loop(row: String) -> int:
	return _at(row, fmod(_clock / LOOPS[row], 1.0))


func _at(row: String, share: float) -> int:
	return ROWS.find(row) * PICTURES + clampi(int(share * PICTURES), 0, PICTURES - 1)


func debug_text() -> String:
	return super() + ("\nPlates %d" % plates.size() if not plates.is_empty() else "") + ("\nCan't be hurt" if guarded else "")
