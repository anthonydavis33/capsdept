extends Node
## What the passives from the web do in a fight. The player, attacks.gd and the room tell it when
## something happens, and it looks at which ones this chef has. Numbers are in passives.json, and
## the three in the middle of the web change cooking instead (Cooking.bend). What a passive does by
## itself never counts as an attack or a hit, so nothing goes on forever.

const Data := preload("res://scripts/core/data.gd")
const Hit := preload("res://scripts/core/hit.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Feel := preload("res://scripts/game/feel.gd")
const Fighter := preload("res://scripts/game/fighter.gd")
const Shot := preload("res://scripts/game/shot.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const PRIMARY := "main_dish"
const SECONDARY := "appetizer"
const GOLD := Color(1.0, 0.85, 0.4)
const DUST := Color(0.9, 0.85, 0.75)
const TOGETHER := 9  # frames in which hits count as one swing
const RHYTHM := ["encore", "chorus", "waltz", "gong"]  # they share one count

var swings := 0  # attacks left that happen twice, from Swing Time
var _player: Fighter
var _run: RunState
var _attacks: Node
var _beat := 0  # attacks since the last fifth one
var _brew := 0  # and since the last one with forms
var _tempo := 0
var _tempo_left := 0.0
var _quiet := 0.0  # seconds without an attack
var _offbeat := 0  # quick attacks left
var _primaries := 0
var _payback_left := 0.0
var _row: Dictionary[int, Dictionary] = {}  # enemy -> {count, frame} of hits in a row
var _shoved: Dictionary[int, int] = {}  # enemy -> the frame from which it can slide again
var _opened: Dictionary[int, bool] = {}  # enemies you dashed through
var _still := 0.0
var _stand_wait := 0.0
var _walked := 0.0
var _paused := 0.0
var _burn_wait := 0.0
var _since_dash := INF
var _flourishes := false
var _nibbles := false
var _slipped := false  # already got something for this dash
var _quick: Array[String] = []  # weapons that this dash has made ready
var _spare_left := 0.0  # seconds in which there's a second dash


## Call before adding it to the tree.
func setup(attacks: Node, who: Fighter, state: RunState) -> void:
	_attacks = attacks
	_player = who
	_run = state


func has(id: String) -> bool:
	return _run.has_passive(id)


func _rules(id: String) -> Dictionary:
	return Data.passives.passives[id]


func is_close(spot: Vector2) -> bool:
	return spot.distance_to(_player.global_position) <= Data.pixels(Data.passives.close)


## Once per frame, with how far you got in it.
func tick(delta: float, way: Vector2) -> void:
	if not _player.is_filling():  # that is part of the attack
		_quiet += delta
	_since_dash += delta
	_payback_left = maxf(_payback_left - delta, 0.0)
	_spare_left = maxf(_spare_left - delta, 0.0)
	_stand_wait = maxf(_stand_wait - delta, 0.0)
	_tempo_left = maxf(_tempo_left - delta, 0.0)
	if _tempo_left <= 0.0:
		_tempo = 0
	var moved := way.length() > 0.2
	_still = 0.0 if moved else _still + delta
	_paused = 0.0 if moved else _paused + delta
	if has("stride"):
		_walked = _walked + way.length() if _paused <= _rules("stride").rest else 0.0
	if has("hot_plate"):
		_burn_wait -= delta
		if _burn_wait <= 0.0:
			_burn_wait = _rules("hot_plate").again
			for enemy in _near(_rules("hot_plate").radius):
				_player.deal(Hit.new(0.0, ["fire"] as Array[String]), enemy)


## An attack you asked for is about to happen. Returns its power, the power of each time it happens
## again, and how much of the usual wait comes after it.
func attacking(dish: String, in_dash: bool) -> Dictionary:
	var plan := {"power": 1.0, "again": [] as Array[float], "wait": 1.0, "behind": 0.0}
	if has("rest") and _quiet >= _rules("rest").seconds:
		plan.power = 2.0
		Feel.effect("spark", _player, Vector2(0, -20), GOLD, 0.0, 1.6)
	_quiet = 0.0
	if has("flourish") and _flourishes and _since_dash <= _rules("flourish").seconds:
		plan.again.append(float(_rules("flourish").power))
	_flourishes = false
	if swings > 0:
		swings -= 1
		plan.again.append(float(_rules("swing_time").power))
	if dish == SECONDARY:
		_offbeat = int(_rules("offbeat").attacks) if has("offbeat") else 0
	else:
		_primaries += 1
		if has("backhand") and _primaries % int(_rules("backhand").every) == 0:
			plan.behind = float(_rules("backhand").power)
		if _offbeat > 0:
			_offbeat -= 1
			plan.wait = float(_rules("offbeat").share)
	if in_dash and has("quickstep") and dish not in _quick:
		_quick.append(dish)
		plan.wait = 0.0
	if _keeps_time():
		_beat += 1
		if _beat >= _measure():
			_beat = 0
			if has("encore"):
				plan.again.append(float(_rules("encore").power))
			_fifth(dish)
	return plan


func _keeps_time() -> bool:
	return RHYTHM.any(has)


func _measure() -> int:
	return int(_rules("encore").every)


func _fifth(dish: String) -> void:
	if has("chorus"):
		var rules := _rules("chorus")
		for i in int(rules.shots):
			var way := Vector2.from_angle(TAU * i / rules.shots)
			var hit := Hit.new(_run.weapon_damage(dish) * rules.damage)
			hit.push = way * 6.0
			var shot: Shot = SHOT_SCENE.instantiate()
			shot.setup(_player, way, hit, rules.speed, rules.reach, Fighter.ENEMY_LAYER)
			shot.tint = GOLD
			shot.radius = 4.5
			shot.position = _player.global_position
			_attacks.add(shot)
	if has("gong"):
		Feel.sound("heavy_hit", 0.6)
		_blast(_player.global_position, _rules("gong"), GOLD)
	if has("waltz"):
		_ready_dash()


## Whether this attack goes without its forms, since they only work every third time.
func is_plain() -> bool:
	if not has("slow_cooker"):
		return false
	_brew = (_brew + 1) % int(_rules("slow_cooker").every)
	return _brew != 0


## What the player shows as marks around their feet: [done, all of them], or [].
func beats() -> Array[int]:
	var marks: Array[int] = []
	if _keeps_time():
		marks.assign([_beat, _measure()])
	return marks


func brew() -> Array[int]:
	var marks: Array[int] = []
	if has("slow_cooker"):
		marks.assign([_brew, int(_rules("slow_cooker").every)])
	return marks


## The next hit or attack does more, which shows on the weapon.
func is_charged() -> bool:
	return (has("rest") and _quiet >= _rules("rest").seconds) or _payback_left > 0.0 or _strides() \
			or (has("flourish") and _flourishes and _since_dash <= _rules("flourish").seconds)


func _strides() -> bool:
	return has("stride") and _walked >= _rules("stride").tiles * Data.TILE_PIXELS


## How much faster than usual you attack.
func pace() -> float:
	return 1.0 + _tempo * float(_rules("tempo").each)


## A weapon is about to hit. Returns the hit it becomes.
func sharpen(hit: Hit, victim: Node2D) -> Hit:
	if hit.damage <= 0.0:
		return hit
	var times := 1.0
	var id := victim.get_instance_id()
	if _payback_left > 0.0:
		_payback_left = 0.0
		times *= _rules("payback").times
	if _opened.erase(id):
		times *= _rules("opening").times
	if times > 1.0:
		hit = hit.stronger(times)
	if has("tenderize") and is_close(victim.global_position):
		var rules := _rules("tenderize")
		hit = hit.times(1.0 + rules.each * mini(_row.get(id, {}).get("count", 0), int(rules.most)))
	return hit


## A weapon has hit someone, who may be dead by now.
func landed(victim: Node2D, spot: Vector2) -> void:
	var there: bool = is_instance_valid(victim) and not victim.vitals.is_dead() and not victim.is_queued_for_deletion()
	var close := is_close(spot)
	if has("tempo"):
		_tempo = mini(_tempo + 1, int(_rules("tempo").most))
		_tempo_left = _rules("tempo").seconds
	var in_row := _count_row(victim)
	if there and has("downbeat") and in_row % int(_rules("downbeat").hits) == 0:
		_stun(victim, _rules("downbeat").seconds)
	if _strides():
		_walked = 0.0
		Feel.sound("explode")
		_attacks.specials.exploded(spot, Data.pixels(_rules("stride").radius))
		_blast(spot, _rules("stride"), Color.WHITE, "boom")
	var is_first := there and not victim.has_meta("bitten")
	if there:
		victim.set_meta("bitten", true)
	if not close:
		return
	if has("nibble") and _nibbles and _since_dash <= _rules("nibble").seconds:
		_nibbles = false
		_player.vitals.heal(_rules("nibble").heals)
	if has("swat"):
		_knock_down(_rules("swat").radius)
	if is_first and has("first_bite"):
		_stun(victim, _rules("first_bite").seconds)
	if there and has("shoulder"):
		_shoulder(victim)


## Hits by one swing don't end each other's row.
func _count_row(victim: Node2D) -> int:
	var now := Engine.get_physics_frames()
	var id := victim.get_instance_id()
	for other: int in _row.keys():
		if other != id and now - int(_row[other].frame) > TOGETHER:
			_row.erase(other)
	_row[id] = {"count": _row.get(id, {}).get("count", 0) + 1, "frame": now}
	return _row[id].count


func _stun(victim: Node2D, seconds: float) -> void:
	if victim.has_method("stun"):
		victim.stun(seconds)


func _shoulder(victim: Node2D) -> void:
	var rules := _rules("shoulder")
	var now := Engine.get_physics_frames()
	if not victim.has_method("slide") or now < _shoved.get(victim.get_instance_id(), 0):
		return
	_shoved[victim.get_instance_id()] = now + int(rules.again * Engine.physics_ticks_per_second)
	victim.slide(_player.global_position.direction_to(victim.global_position) * Data.pixels(rules.speed), rules.seconds, func(enemy: Node2D) -> void:
		Feel.crashed()
		_player.deal(Hit.new(_run.stat("attack_damage") * rules.damage), enemy))


func killed(enemy: Node2D) -> void:
	if has("finale"):
		_player._secondary_wait = 0.0
	if has("crust") and is_close(enemy.global_position):
		var rules := _rules("crust")
		_player.vitals.shield = maxf(_player.vitals.shield, minf(_player.vitals.shield + rules.shield, rules.most))
	if has("tailwind"):
		_ready_dash()
		_player.rush(_rules("tailwind").seconds, _rules("tailwind").speed)


## You lost health.
func hurt() -> void:
	_tempo = 0
	if has("payback"):
		_payback_left = _rules("payback").seconds


## Whether standing still stops this hit.
func stands() -> bool:
	if not is_firm():
		return false
	var rules := _rules("stand")
	_stand_wait = rules.again
	Feel.sound("block", 0.7)
	_attacks.flavors._show("puff", _player.global_position, Data.pixels(rules.radius), GOLD)
	for enemy in _near(rules.radius):
		_attacks.flavors._push(enemy, _player.global_position.direction_to(enemy.global_position) * Data.pixels(rules.push))
	return true


func is_firm() -> bool:
	return has("stand") and _still >= _rules("stand").seconds and _stand_wait <= 0.0


## A dash starts. Returns how long until the next one.
func dashed(normal: float) -> float:
	_since_dash = 0.0
	_flourishes = true
	_nibbles = true
	_slipped = false
	_quick.clear()
	if has("waltz"):  # the fifth is always an attack
		_beat = mini(_beat + int(_rules("waltz").counts), _measure() - 1)
	if not has("second_step"):
		return normal
	if _spare_left > 0.0:
		_spare_left = 0.0
		return normal * _rules("second_step").wait
	_spare_left = normal
	return 0.0


func _ready_dash() -> void:
	_player.dodge_wait = 0.0
	_spare_left = 0.0


## Every frame of a dash.
func dashing() -> void:
	if has("draft"):
		_knock_down(_rules("draft").radius)


## A dash goes through someone, once for each.
func touched(enemy: Node2D, way: Vector2) -> void:
	if has("opening"):
		_opened[enemy.get_instance_id()] = true
	if has("bowling"):
		var rules := _rules("bowling")
		var aside := way.orthogonal()
		if aside.dot(enemy.global_position - _player.global_position) < 0.0:
			aside = -aside
		_attacks.flavors._push(enemy, aside * Data.pixels(rules.push))
		_player.deal(Hit.new(_run.stat("attack_damage") * rules.damage), enemy)


func dash_ended() -> void:
	if has("landing"):
		_blast(_player.global_position, _rules("landing"), DUST)


## A hit went through you while you dashed.
func slipped() -> void:
	if _slipped:
		return
	_slipped = true
	if has("slipstream"):
		_ready_dash()
	if has("swing_time"):
		swings = int(_rules("swing_time").attacks)


## Hurts everyone around a spot, and pushes them away.
func _blast(spot: Vector2, rules: Dictionary, paint: Color, look: String = "puff") -> void:
	_attacks.flavors._show(look, spot, Data.pixels(rules.radius), paint)
	for enemy: Node2D in _attacks.by_distance(spot, [] as Array[int], Data.pixels(rules.radius)):
		var hit := Hit.new(_run.stat("attack_damage") * rules.damage)
		hit.push = spot.direction_to(enemy.global_position) * Data.pixels(rules.push)
		hit.weight = 0.4
		_player.deal(hit, enemy)


func _near(radius: float) -> Array[Node2D]:
	return _attacks.by_distance(_player.global_position, [] as Array[int], Data.pixels(radius))


## Enemy shots around you fall out of the air.
func _knock_down(radius: float) -> void:
	for shot in get_tree().get_nodes_in_group("shots"):
		if shot is Shot and shot.is_at_player() and not shot.is_queued_for_deletion() and shot.global_position.distance_to(_player.global_position) <= Data.pixels(radius):
			shot.queue_free()
			Feel.sound("block", 1.4)
			if Feel.on:
				_attacks.flavors._show("salt", shot.global_position, 12.0)
