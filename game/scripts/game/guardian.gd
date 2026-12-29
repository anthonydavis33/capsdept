extends "res://scripts/game/miniboss.gd"
## A torn page that cooks itself. It takes the shape of an enemy and fights with its own recipe, so you
## see what it does before you can read it. Each recipe has a `_begin_` for what it shows and a `_do_`
## for the attack. Every third attack tires it out, which is the moment to hit it. Numbers are in
## guardians.json. Its kind is "guardian:popcorn".

const Shot := preload("res://scripts/game/shot.gd")
const Omen := preload("res://scripts/game/omen.gd")
const Claws := preload("res://scripts/game/claws.gd")
const Imp := preload("res://scripts/game/imp.gd")
const Leftover := preload("res://scripts/game/leftover.gd")
const Flame := preload("res://scripts/game/flame.gd")
const Wave := preload("res://scripts/game/wave.gd")
const Noodles := preload("res://scripts/game/noodles.gd")
const HotPan := preload("res://scripts/game/hot_pan.gd")
const Scraps := preload("res://scripts/game/scraps.gd")
const Slick := preload("res://scripts/game/slick.gd")
const CakeDoll := preload("res://scripts/game/cake_doll.gd")
const DateBomb := preload("res://scripts/game/date_bomb.gd")
const Spikes := preload("res://scripts/game/spikes.gd")
const Slabs := preload("res://scripts/game/slabs.gd")
const Heap := preload("res://scripts/game/heap.gd")
const Enemy := preload("res://scripts/game/enemy.gd")
const SHOT_SCENE := preload("res://scenes/shot.tscn")
const PUFFBALL := preload("res://art/effects/puffball.png")
const PEARL := preload("res://art/effects/pearl.png")
const LIGHT := preload("res://art/effects/light.png")
const SIZE := 1.7
const LOCKED := 0.2  # seconds before an attack in which it no longer aims
const FLOOR_HALF := Vector2(18.0, 9.0) * 32.0
const POISON := Color(0.35, 0.7, 0.2, 0.6)
const POISON_INSIDE := Color(0.6, 0.95, 0.35, 0.7)
const HONEY := Color(1.0, 0.72, 0.2)
const SHADE := Color(0.55, 0.7, 1.4, 0.55)
const SUGAR := Color(1.0, 0.72, 0.3)
const GLOW := Color(1.0, 0.88, 0.6, 0.5)
const SCRAPS := 7
const PEA := Color(0.62, 0.78, 0.42, 0.95)
const VINE := Color(0.55, 0.85, 0.35)
const MINT := Color(0.65, 1.0, 0.8)
const COCOA := Color(0.5, 0.28, 0.17)
const EYES := Color(1.0, 1.0, 0.55)
const SOAKED := Color(1.7, 1.35, 0.7)

var recipe: String
var _base: Dictionary  # what all guardians have
var shell_left := 0.0  # seconds that sugar is around it
var _attacks := 0  # since it was last tired
var _leaps := 0  # still to come in this attack
var _has_hit := false  # one try per leap
var _run_up := 0.0  # seconds it has been running, for Trail Mix
var _later: Array = []  # [seconds, what to do]
var _mine: Array[Node] = []  # goes with it
var _time := 0.0
var _paint := Color.WHITE  # for one that borrows the look of another
var _fog: SwingMarker
var _row := 0.0  # which rows it hits first, for Tomato Salad
var _from := Vector2.ZERO  # where this dash started, for Prickly Pear Sorbet
var _serves := false  # a tart is about to be served
var _height := 0.0  # above its shadow, for Meringue
var _fallen := false
var _soaked := 0.0  # what you did to a glowing Bread Pudding
var _has_risen := false
var _other: Sprite2D  # the second one of a Sunday Roast, always across from you
var _rank := 0  # how far Kimchi has fermented
var _burning := false  # its heaps are about to go off, for Smokehouse


func setup(kind: String, health_factor: float, _elite: bool = false) -> void:
	super(kind.get_slice(":", 0), health_factor)
	_base = _stats
	_learn(kind.get_slice(":", 1))
	_kind = _stats.look
	_moves = Data.moves.get(_kind, {})
	_size = SIZE
	_paint = Color(str(_stats.get("paint", "#ffffff")))


## Its own numbers count before those that all guardians share.
func _learn(id: String) -> void:
	recipe = id
	_stats = _base.duplicate()
	_stats.merge(Data.guardians[id], true)


## Which attack this is since it was last tired.
func _count() -> int:
	return _attacks


func _ready() -> void:
	sprite.texture = Data.chef_art(_kind)
	sprite.offset.y = _stats.foot
	super()


func ingredient() -> String:
	return _stats.drops


## Whatever it started stops with it.
func _on_vitals_died() -> void:
	if _rises():
		return
	if is_instance_valid(target) and target.get("slices") != null:
		target.slices = 0
	_later.clear()
	for node in _mine:
		if is_instance_valid(node) and node is not Enemy:  # those wither
			node.queue_free()
	super()


func _speed() -> float:
	return Data.pixels(_stats.speed) * _quick


func _physics_process(delta: float) -> void:
	_time += delta
	shell_left = maxf(shell_left - delta, 0.0)
	if not is_frozen() and not _is_gone():
		var due: Array = []
		for one: Array in _later:
			one[0] -= delta
			if one[0] <= 0.0:
				due.append(one)
		for one: Array in due:
			_later.erase(one)
			one[1].call()
	if state == State.CHASE and _in_pan():
		_cooldown -= delta * _stats.hot
	super(delta)
	queue_redraw()


func _act(to_target: Vector2, delta: float) -> void:
	match state:
		State.CHASE:
			if _walk(to_target, delta):
				_leaps = int(_stats.get("leaps", 1)) + int(angry)
				_wind_up(_stats.windup)
		State.WINDUP:
			if _state_left > LOCKED and recipe != "gingerbread":  # its doubles can't follow you either
				facing = to_target.normalized()
				marker.rotation = facing.angle()
			if _state_left <= 0.0:
				call("_do_" + recipe)
				if state == State.WINDUP:
					_finish_attack()
		State.ROLL:
			match recipe:
				"spiced_nuts": _run(delta)
				"meringue": _fly()
				_: _leap()
		State.DIZZY, State.OPEN:
			if _state_left <= 0.0:
				state = State.CHASE
				_cooldown = _stats.attack_interval * 0.5


func _wind_up(seconds: float) -> void:
	state = State.WINDUP
	_state_left = seconds
	facing = global_position.direction_to(target.global_position)
	marker.radius = 0.0
	marker.lane = 0.0
	marker.spokes = 0
	marker.color = WARN_COLOR
	marker.rotation = facing.angle()
	if has_method("_begin_" + recipe):
		call("_begin_" + recipe)


func _finish_attack() -> void:
	_attacks += 1
	if _attacks >= int(_stats.tires_after):
		_attacks = 0
		if recipe == "kimchi" and _rank + int(_stats.jars) < int(_stats.most_jars):
			_rank += 1
			swell(1.07)
		state = State.DIZZY
		_state_left = _stats.tired_seconds
		return
	state = State.CHASE
	_cooldown = _stats.attack_interval * (0.65 if angry else 1.0)


## Returns true once it can attack.
func _walk(to_target: Vector2, delta: float) -> bool:
	if recipe == "trail_mix":
		return _circle(to_target, delta)
	if _stats.speed == 0:
		_turn_towards(to_target, _stats.turn_speed, delta)
		return _cooldown <= 0.0
	if recipe == "stink_garden":  # with puffballs around you, it comes to throw you into them
		var is_set := _mine.any(func(node: Variant) -> bool: return is_instance_valid(node) and node is Leftover and not node.is_queued_for_deletion())
		_stats.attack_range = _stats.stench * 0.8 if is_set else Data.guardians[recipe].attack_range
	return _approach(to_target, delta)


# What the attacks are made of. Spots are in the world, distances in hundredths of a tile.

func _reach(units: float) -> bool:
	return global_position.distance_to(target.global_position) <= Data.pixels(units)


func _near_target(away: float) -> Vector2:
	return _inside(target.global_position + Vector2.from_angle(randf() * TAU) * Data.pixels(away))


func _inside(spot: Vector2) -> Vector2:
	var middle: Vector2 = target.room_centre
	var floor_box: Rect2 = target.room.floor_box.grow(-16.0) if target.room != null else Rect2(-FLOOR_HALF, FLOOR_HALF * 2.0)
	return spot.clamp(middle + floor_box.position, middle + floor_box.end)


func _put(node: Node2D) -> void:
	_mine.append(node)
	target.get_parent().add_child(node)


func _omen(spot: Vector2, seconds: float, radius: float, go: Callable) -> Omen:
	var omen := Omen.new()
	omen.setup(spot, seconds, Data.pixels(radius), go)
	_put(omen)
	return omen


func _throw(picture: Texture2D, from: Vector2, spot: Vector2, seconds: float, radius: float, go: Callable) -> void:
	_omen(spot, seconds, radius, go).throw(picture, from)


## Throws them away from the spot. Returns whether it hit.
func _hurt(spot: Vector2, radius: float, share: float, push: float = 0.0) -> bool:
	if target.global_position.distance_to(spot) > Data.pixels(radius):
		return false
	var hit := Hit.new(roundf(_damage * share))
	hit.weight = 1.0
	var away := spot.direction_to(target.global_position)
	if target.take_hit(hit) <= 0.0:
		return false
	if push > 0.0:
		target.fling((away if away != Vector2.ZERO else facing) * Data.pixels(push))
	return true


func _boom(spot: Vector2, radius: float, picture: String = "boom", reach: float = 35.0, paint: Color = Color.WHITE) -> void:
	Feel.sound("explode")
	Feel.effect(picture, self, spot - global_position, paint, 0.0, Data.pixels(radius) / reach)


func _shoot(from: Vector2, way: Vector2, speed: float, picture: Texture2D, radius: float = 7.0) -> Shot:
	var shot: Shot = SHOT_SCENE.instantiate()
	shot.setup(self, way, Hit.new(_damage), speed, 3000, PLAYER_LAYER)
	shot.texture = picture
	shot.radius = radius
	shot.position = from
	_put(shot)
	return shot


func _fan_out(from: Vector2, way: Vector2, amount: int, fan: float, speed: float, picture: Texture2D) -> Array[Shot]:
	Feel.sound("throw", 0.8)
	var shots: Array[Shot] = []
	for i in amount:
		shots.append(_shoot(from, way.rotated(fan * (i / (amount - 1.0) - 0.5) if amount > 1 else 0.0), speed, picture))
	return shots


func _aim_fan() -> void:
	marker.radius = 14.0
	marker.fan = _stats.fan
	marker.spokes = int(_stats.shots) + (2 if angry else 0)


func _hands() -> Vector2:
	return global_position + Vector2(0, -36)


# Popcorn: what lands throws kernels that pop again.

func _do_popcorn() -> void:
	_throw_kernel(target.global_position)
	if angry:
		_later.append([0.35, func() -> void: _throw_kernel(target.global_position)])


func _throw_kernel(spot: Vector2) -> void:
	Feel.sound("throw", 1.2)
	_throw(Data.icon("corn"), _hands(), _inside(spot), 0.8, _stats.radius, _pop.bind(_inside(spot)))


func _pop(spot: Vector2) -> void:
	_boom(spot, _stats.radius)
	_hurt(spot, _stats.radius, 1.0, 120)
	var turn := randf() * TAU
	for i in int(_stats.kernels):
		var next := _inside(spot + Vector2.from_angle(turn + TAU * i / _stats.kernels) * Data.pixels(_stats.distance))
		_throw(Data.icon("corn"), spot, next, _stats.again, _stats.small_radius, func() -> void:
			_boom(next, _stats.small_radius)
			_hurt(next, _stats.small_radius, 0.7, 80))


# Sticky Shell: pearls that bounce, and hold on to you.

func _begin_sticky_shell() -> void:
	_aim_fan()


func _do_sticky_shell() -> void:
	for pearl in _fan_out(global_position, facing, marker.spokes, _stats.fan, _stats.shot_speed, PEARL):
		pearl.bounces = int(_stats.bounces)
		pearl.tint = HONEY
		pearl.get_node("Sprite").modulate = HONEY
		pearl.on_hit = func(victim: Node2D) -> void:
			var held: bool = victim.hold(_stats.hold)
			victim.take_hit(Hit.new(roundf(_damage * (0.8 if held else 0.6))))


# Crab Melt: claws from both sides that meet where you are, one pair after the other.

func _do_crab_melt() -> void:
	for i in int(_stats.snaps) + int(angry):
		_later.append([i * _stats.apart, _snap])


func _snap() -> void:
	Feel.sound("throw", 0.9)
	var spot := _inside(target.global_position)
	_omen(spot, _stats.seconds, _stats.radius, func() -> void: pass)
	var claws := Claws.new()
	claws.setup(global_position, spot, 0.5, _stats.seconds, Data.pixels(_stats.radius),
			func(where: Vector2) -> void: _hurt(where, 55, 0.6),
			func(where: Vector2) -> void:
				if _hurt(where, _stats.radius, 1.0):
					target.hold(_stats.hold))
	_put(claws)


# Deviled Egg: eggs that hatch into imps.

func _do_deviled_egg() -> void:
	Feel.sound("throw")
	for i in int(_stats.eggs) + int(angry):
		var spot := _near_target(170.0 * i)
		_throw(Data.icon("egg"), _hands(), spot, 0.75, _stats.radius, func() -> void:
			_hurt(spot, _stats.radius, 0.7)
			var egg := Leftover.new()
			egg.setup(spot, Data.icon("egg"), _stats.hatch, _hatch)
			_put(egg))


func _hatch(spot: Vector2) -> void:
	if _mine.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node is Imp).size() >= int(_stats.most):
		return
	var imp := Imp.new()
	imp.prey = target
	imp.setup(spot, _stats.imp, func(victim: Node2D) -> void: victim.take_hit(Hit.new(roundf(_damage * 0.5))))
	_put(imp)


# Stink Garden: puffballs around you, and a stench that throws you into them.

func _begin_stink_garden() -> void:
	if _reach(_stats.stench):
		marker.radius = Data.pixels(_stats.stench)


func _do_stink_garden() -> void:
	if marker.radius > 0.0:
		_boom(global_position, _stats.stench, "splash", 46.0, Color(0.7, 0.5, 0.95))
		_hurt(global_position, _stats.stench, 0.7, _stats.stench_push)
		return
	Feel.sound("throw", 1.1)
	var turn := randf() * TAU
	var amount := int(_stats.puffballs) + 2 * int(angry)
	for i in amount:
		var spot := _inside(target.global_position + Vector2.from_angle(turn + TAU * i / amount) * Data.pixels(_stats.spread))
		_throw(PUFFBALL, _hands(), spot, 0.7, _stats.step_radius, _plant.bind(spot))


func _plant(spot: Vector2) -> void:
	var puffball := Leftover.new()
	puffball.prey = target
	puffball.setup(spot, PUFFBALL, _stats.lasts, func(where: Vector2) -> void:
		_boom(where, _stats.step_radius * 1.3)
		_hurt(where, _stats.step_radius * 1.6, 0.7, _stats.push), Data.pixels(_stats.step_radius), 0.3)
	_put(puffball)


# Chowder: a pearl that leaves poison where it bounces, which then explodes.

func _begin_chowder() -> void:
	if _reach(_stats.near):
		marker.radius = Data.pixels(_stats.near_radius)
	else:
		marker.radius = 9.0
		marker.lane = 120.0


func _do_chowder() -> void:
	if marker.lane == 0.0:
		_spill(global_position, _stats.near_radius)
		_boom(global_position, _stats.near_radius)
		_hurt(global_position, _stats.near_radius, 1.0, 350)
		return
	for i in 1 + int(angry):
		var pearl := _shoot(global_position, facing.rotated(0.5 * i), _stats.shot_speed, PEARL, 9.0)
		pearl.bounces = int(_stats.bounces)
		pearl.turn = func(spot: Vector2, way: Vector2) -> Vector2:
			_spill(spot, _stats.puddle)
			_omen(spot, _stats.fuse, _stats.radius, func() -> void:
				_boom(spot, _stats.radius)
				_hurt(spot, _stats.radius, 1.0, 120))
			return way
	Feel.sound("throw", 0.6)


func _spill(spot: Vector2, radius: float) -> void:
	var puddle := Flame.new()
	puddle.setup(target, roundf(_damage * 0.4), Data.pixels(radius), 0.5, _stats.puddle_seconds)
	puddle.outside = POISON
	puddle.kind = "poison"
	puddle.inside = POISON_INSIDE
	puddle.position = spot
	_put(puddle)


# Bouillabaisse: one wave after another, that take you along.

func _do_bouillabaisse() -> void:
	for i in int(_stats.waves) + int(angry):
		_later.append([i * _stats.apart, _warn_wave])


func _warn_wave() -> void:
	var way := global_position.direction_to(target.global_position)
	var omen := _omen(global_position, _stats.seconds, _stats.half_width, _send_wave.bind(global_position, way))
	omen.marker.lane = Data.pixels(_stats.reach)
	omen.rotation = way.angle()


func _send_wave(spot: Vector2, way: Vector2) -> void:
	Feel.sound("explode", 1.5)
	var wave := Wave.new()
	wave.prey = target
	wave.setup(spot, way, Data.pixels(_stats.wave_speed), _stats.reach / _stats.wave_speed, Data.pixels(_stats.half_width),
			func(victim: Node2D) -> void: victim.take_hit(Hit.new(roundf(_damage * 0.8))))
	_put(wave)


# Carbonara: noodles that reel you in, and then it lands on you.

func _begin_carbonara() -> void:
	if _reach(_stats.near):
		marker.radius = Data.pixels(_stats.near)
	else:
		marker.radius = Data.pixels(_stats.whip_width)
		marker.lane = Data.pixels(_stats.whip)


func _do_carbonara() -> void:
	var there := target.global_position - global_position
	var caught := there.length() <= Data.pixels(_stats.near)
	if marker.lane > 0.0:
		var along := there.rotated(-marker.rotation)
		caught = along.x > 0.0 and along.x <= marker.lane and absf(along.y) <= marker.radius
	if caught and target.fling(-there * _stats.pull):
		var noodles := Noodles.new()
		noodles.setup(global_position, target)
		_put(noodles)
	Feel.sound("throw", 0.7)
	_omen(global_position, _stats.slam_after, _stats.slam_radius, _slam.bind(global_position))


func _slam(spot: Vector2) -> void:
	_boom(spot, _stats.slam_radius, "dirt", 26.0)
	_hurt(spot, _stats.slam_radius, 1.3, 200)


# Shakshuka: leaves hot pans, and attacks much faster while it stands in one. So lead it away, and
# use them yourself.

func _begin_shakshuka() -> void:
	_aim_fan()


func _do_shakshuka() -> void:
	_fan_out(global_position, facing, marker.spokes, _stats.fan, _stats.shot_speed, Data.icon("tomato"))
	var pans := _pans()
	if pans.any(func(pan: HotPan) -> bool: return pan.holds(global_position)):
		return
	if pans.size() >= int(_stats.pans):
		pans[0].queue_free()
	var pan := HotPan.new()
	pan.setup(global_position, target, _stats.pan_seconds, Data.pixels(_stats.pan_radius), _stats.hurry)
	_put(pan)


func _pans() -> Array:
	return _mine.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node is HotPan and not node.is_queued_for_deletion())


func _in_pan() -> bool:
	return recipe == "shakshuka" and _pans().any(func(pan: HotPan) -> bool: return pan.holds(global_position))


# Crème Brûlée: a leap leaves sugar around it. Break it, and get away from the splinters.

func _begin_creme_brulee() -> void:
	_aim_leap()


func _do_creme_brulee() -> void:
	_start_leap()


func take_hit(hit: Hit) -> float:
	if _is_soaking() and hit.damage > 0.0:
		_soaked += hit.damage
		hit = hit.times(_stats.takes)
		Feel.effect("orb", self, Vector2(randf_range(-20, 20), -30), SUGAR)
	if shell_left <= 0.0 or hit.damage <= 0.0:
		return super(hit)
	shell_left = 0.0
	Feel.blocked(self)
	var spot := global_position
	_omen(spot, _stats.shatter_after, _stats.shatter_radius, func() -> void:
		_boom(spot, _stats.shatter_radius, "splash", 46.0, SUGAR)
		_hurt(spot, _stats.shatter_radius, 1.0, 150))
	return super(hit.times(hit.through)) if hit.through > 0.0 else 0.0


# Trail Mix: runs around you, faster and faster, until it attacks.

func _circle(to_target: Vector2, delta: float) -> bool:
	_run_up += delta
	var pace := lerpf(1.0, _stats.ramp, minf(_run_up / _stats.ramp_seconds, 1.0))
	var apart := (to_target.length() - Data.pixels(_stats.orbit)) / Data.pixels(_stats.orbit)
	var wanted := (to_target.normalized().orthogonal() + to_target.normalized() * clampf(apart * 2.0, -1.0, 2.0)).normalized()
	velocity = _free_way(wanted) * _speed() * pace
	_turn_towards(velocity, _stats.turn_speed, delta)
	return _run_up >= _stats.ramp_seconds and _is_way_clear()


func _begin_trail_mix() -> void:
	_run_up = 0.0
	_aim_leap()


func _do_trail_mix() -> void:
	_start_leap()


func _aim_leap() -> void:
	marker.radius = Data.pixels(_stats.leap_radius)
	marker.lane = Data.pixels(_stats.leap_speed) * _stats.leap_seconds


func _start_leap() -> void:
	Feel.sound("dash", 0.7)
	state = State.ROLL
	_state_left = _stats.leap_seconds
	_has_hit = false


func _leap() -> void:
	velocity = facing * Data.pixels(_stats.leap_speed)
	if not _has_hit and recipe == "stuffed_dates":
		_has_hit = _hurt(global_position, _stats.leap_radius + 30.0, 0.3)
		if _has_hit:
			_hand_over()
	elif not _has_hit:
		_has_hit = _hurt(global_position, _stats.leap_radius + 30.0, 1.2, 200)
	if _state_left > 0.0:
		return
	velocity = Vector2.ZERO
	_leaps -= 1
	if recipe == "creme_brulee":
		shell_left = _stats.shell
	elif recipe == "prickly_pear_sorbet":
		_leave_spikes()
	if _leaps > 0:
		_wind_up(_stats.windup * 0.8)
	else:
		_finish_attack()


# Hot Toddy: everything it does happens twice, the second time from where it stood.

func _begin_hot_toddy() -> void:
	_aim_fan()


func _do_hot_toddy() -> void:
	var amount := marker.spokes
	var spot := global_position
	_fan_out(spot, facing, amount, _stats.fan, _stats.shot_speed, Data.icon("ginger"))
	var way := spot.direction_to(target.global_position + target.velocity * 0.4)
	var echo := _omen(spot, _stats.again, 0.0, func() -> void:
		_fan_out(spot, way, amount, _stats.fan, _stats.shot_speed, Data.icon("ginger")))
	echo.marker.radius = 14.0
	echo.marker.fan = _stats.fan
	echo.marker.spokes = amount
	echo.marker.rotation = way.angle()
	var shade: Sprite2D = sprite.duplicate()
	shade.modulate = SHADE
	echo.add_child(shade)


# Ratatouille: a splash, a ring and a rolling tomato, and then all three again in a row.

func _begin_ratatouille() -> void:
	match _count() % 4:
		0: marker.radius = 16.0
		1:
			marker.radius = 14.0
			marker.spokes = int(_stats.shots) + 2 * int(angry)
		2:
			marker.radius = Data.pixels(_stats.width)
			marker.lane = Data.pixels(_stats.reach)
		3: marker.radius = 60.0


func _do_ratatouille() -> void:
	match _count() % 4:
		0: _splash_garlic()
		1: _ring_of_onion(0.0)
		2: _roll_tomato(facing)
		3:
			_splash_garlic()
			_later.append([_stats.apart, func() -> void: _ring_of_onion(0.5)])
			_later.append([_stats.apart * 1.2, func() -> void:
				var way := global_position.direction_to(target.global_position)
				var omen := _omen(global_position, 0.6, _stats.width, _roll_tomato.bind(way))
				omen.marker.lane = Data.pixels(_stats.reach)
				omen.rotation = way.angle()])


func _splash_garlic() -> void:
	Feel.sound("throw")
	var spot := _inside(target.global_position)
	_throw(Data.icon("garlic"), _hands(), spot, 0.75, _stats.radius, func() -> void:
		_boom(spot, _stats.radius, "splash", 46.0, Color(0.95, 0.9, 1.0))
		_hurt(spot, _stats.radius, 1.0, 80))


func _ring_of_onion(turned: float) -> void:
	Feel.sound("throw", 0.8)
	var amount := int(_stats.shots) + 2 * int(angry)
	for i in amount:
		_shoot(global_position, facing.rotated(TAU * (i + turned) / amount), _stats.shot_speed, Data.icon("onion"))


func _roll_tomato(way: Vector2) -> void:
	Feel.sound("throw", 0.6)
	_shoot(global_position, way, 1100, Data.icon("tomato"), Data.pixels(_stats.width) * 0.8)


# Roast Carrots: glaze on the floor, and then a shove that sends you much further if you stand in it.

func _begin_roast_carrots() -> void:
	if _count() % 2 == 1:
		marker.radius = Data.pixels(_stats.shove_width)
		marker.lane = Data.pixels(_stats.shove_reach)


func _do_roast_carrots() -> void:
	if marker.lane > 0.0:
		Feel.sound("dash", 0.6)
		Feel.effect("slash", self, Vector2(0, -12), SUGAR, facing.angle(), 3.0)
		var along := (target.global_position - global_position).rotated(-marker.rotation)
		if along.x > 0.0 and along.x <= marker.lane and absf(along.y) <= marker.radius + 8.0 and target.take_hit(Hit.new(_damage)) > 0.0:
			var is_on := _mine.any(func(node: Variant) -> bool: return is_instance_valid(node) and node is Slick and node.holds(target.global_position))
			target.fling(facing * Data.pixels(_stats.shove_on_slick if is_on else _stats.shove))
		return
	Feel.sound("throw")
	for i in int(_stats.slicks) + int(angry):
		var spot := _near_target(210.0 * i)
		_throw(Data.icon("carrot"), _hands(), spot, 0.7, _stats.slick_radius * 0.5, func() -> void:
			_hurt(spot, _stats.slick_radius * 0.5, 0.5)
			var there := _mine.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node is Slick and not node.is_queued_for_deletion())
			if there.size() >= int(_stats.most):
				there[0].queue_free()
			var slick := Slick.new()
			slick.setup(spot, target, Data.pixels(_stats.slick_radius), _stats.slick_seconds)
			_put(slick))


# Pea Soup: hides in its own fog. Only its eyes show, and what it's about to do.

func _do_pea_soup() -> void:
	_fan_out(global_position, facing, marker.spokes, _stats.fan, _stats.shot_speed, Data.icon("peas"))
	if angry:
		_later.append([_stats.again, func() -> void:
			_fan_out(global_position, global_position.direction_to(target.global_position), int(_stats.shots) - 1, _stats.fan, _stats.shot_speed, Data.icon("peas"))])


func _begin_pea_soup() -> void:
	_aim_fan()


func _is_hidden() -> bool:
	return recipe == "pea_soup" and state != State.DIZZY and not _is_gone()


func _spread_fog() -> void:
	if _fog == null:
		_fog = SwingMarker.new()
		_fog.style = SwingMarker.FOG
		_fog.color = PEA
		_fog.z_index = 1
		add_child(_fog)
	_fog.radius = move_toward(_fog.radius, Data.pixels(_stats.fog) if _is_hidden() else 1.0, 6.0)
	sprite.modulate.a = 0.0 if _is_hidden() and _flash <= 0.0 else 1.0
	$Shadow.visible = not _is_hidden()


# Honey Cake: ties you to a cake that looks like you, and hits that.

func _do_honey_cake() -> void:
	Feel.sound("throw")
	var spot := _near_target(150.0)
	_throw(Data.icon("honey"), _hands(), spot, 0.7, _stats.radius, func() -> void:
		_hurt(spot, _stats.radius, 0.4)
		var doll := CakeDoll.new()
		doll.setup(spot, target, Data.pixels(_stats.rope))
		_put(doll)
		_slam_doll(doll, int(_stats.slams) + int(angry)))


func _slam_doll(doll: CakeDoll, times: int) -> void:
	_omen(doll.global_position, _stats.slam_after, _stats.slam_radius, func() -> void:
		if not is_instance_valid(doll):
			return
		_boom(doll.global_position, _stats.slam_radius, "dirt", 26.0)
		if doll.is_tied:
			target.take_hit(Hit.new(roundf(_damage * 0.8)))
		else:
			_hurt(doll.global_position, _stats.slam_radius, 0.8)
		if times > 1:
			_slam_doll(doll, times - 1)
		else:
			doll.queue_free())


# Tomato Salad: takes root, and hits every other row of the room. Then the ones in between.

func _begin_tomato_salad() -> void:
	marker.radius = 60.0


func _do_tomato_salad() -> void:
	for i in (int(_stats.rounds) + int(angry)):
		_later.append([i * _stats.apart, _warn_rows.bind(i % 2)])


## The first rows always have you in one of them.
func _warn_rows(odd: int) -> void:
	if odd == 0:
		_row = target.global_position.y
	var high := Data.pixels(_stats.row)
	var middle: Vector2 = target.room_centre
	var y := fposmod(_row - middle.y + FLOOR_HALF.y + high * odd, high * 2.0) - FLOOR_HALF.y - high * 2.0
	while y <= FLOOR_HALF.y + high:
		var spot := middle + Vector2(-FLOOR_HALF.x, y)
		if absf(y) <= FLOOR_HALF.y + high * 0.4:
			var omen := _omen(spot, _stats.warns, _stats.row / 2.0, func() -> void:
				for i in 5:
					Feel.effect("dirt", self, spot + Vector2(FLOOR_HALF.x * 2.0 * (i + 0.5) / 5.0, 0) - global_position, VINE, 0.0, 0.8)
				if absf(target.global_position.y - spot.y) <= high / 2.0:
					target.take_hit(Hit.new(_damage)))
			omen.marker.lane = FLOOR_HALF.x * 2.0
		y += high * 2.0
	_later.append([_stats.warns, func() -> void: Feel.sound("explode", 1.2)])


# Garden Tonic: grows plants that heal it until you cut them down.

func _do_garden_tonic() -> void:
	var there := _mine.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node is Enemy and not node.is_queued_for_deletion())
	if _count() % 3 == 1:
		for i in mini(int(_stats.plants), int(_stats.most) - there.size()):
			var plant: Node2D = spawn.call("sprout", _free_spot(Vector2.from_angle(randf() * TAU), 260))
			plant.mother = self
			plant.heals = _stats.heals
			_mine.append(plant)
			died.connect(plant.wither)
	for i in int(_stats.lobs) + int(angry):
		_later.append([i * _stats.apart, func() -> void:
			var spot := _inside(target.global_position)
			Feel.sound("throw", 1.2)
			_throw(Data.icon("lemon"), _hands(), spot, 0.75, _stats.radius, func() -> void:
				_boom(spot, _stats.radius, "splash", 46.0, Color(1.0, 0.95, 0.35))
				_hurt(spot, _stats.radius, 0.8, 60))])


# Curry: heats the floor in a pattern, and stomps.

func _begin_curry() -> void:
	marker.radius = 50.0


func _do_curry() -> void:
	Feel.sound("block", 0.5)
	var grid := Data.pixels(_stats.grid)
	var middle := target.global_position
	var spots: Array[Vector2] = [middle]
	for x in range(-3, 4):
		for y in range(-3, 4):
			if (x != 0 or y != 0) and (x + y) % 2 == 0:
				spots.append(middle + Vector2(x, y) * grid)
	var most := int(_stats.tiles) + 6 * int(angry)
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(middle) < b.distance_squared_to(middle))
	for spot in spots.slice(0, most * 2 - 1):
		if _inside(spot) != spot:
			continue
		_omen(spot, _stats.heats, _stats.radius, func() -> void:
			_boom(spot, _stats.radius)
			_hurt(spot, _stats.radius, 1.0, 60)
			var flame := Flame.new()
			flame.setup(target, roundf(_damage * 0.4), Data.pixels(_stats.radius) * 0.6, 0.2, _stats.burns)
			flame.position = spot
			_put(flame))


# Stuffed Dates: jumps at you to hand you a bomb. Touch it, and it has it back.

func _begin_stuffed_dates() -> void:
	_aim_leap()


func _do_stuffed_dates() -> void:
	_start_leap()


func _hand_over() -> void:
	if _mine.any(func(node: Variant) -> bool: return is_instance_valid(node) and node is DateBomb and not node.is_queued_for_deletion()):
		return
	var bomb := DateBomb.new()
	bomb.setup(target, _stats.fuse, Data.pixels(_stats.touch), _stats.again, func() -> Array: return [target, self], func(spot: Vector2, _passes: int) -> void:
		_boom(spot, _stats.blast)
		if bomb.carrier == self and not _is_gone():
			vitals.damage(_stats.own_damage)
			_attacks = 0
			_leaps = 0
			state = State.DIZZY
			_state_left = _stats.tired_seconds
		_hurt(spot, _stats.blast, 1.5, 200))
	_put(bomb)


# Prickly Pear Sorbet: dashes right through where you are, again and again, and leaves spikes.

func _begin_prickly_pear_sorbet() -> void:
	_from = global_position
	_aim_leap()


func _do_prickly_pear_sorbet() -> void:
	_from = global_position
	_start_leap()


func _leave_spikes() -> void:
	if _from.distance_to(global_position) < Data.TILE_PIXELS:
		return
	var spikes := Spikes.new()
	spikes.prey = target
	spikes.setup(_from, global_position, _stats.spikes, Data.pixels(_stats.touch), 0.6, func(victim: Node2D) -> void:
		victim.take_hit(Hit.new(roundf(_damage * 0.6)).of("cold", true)))
	_put(spikes)


# Spiced Nuts: runs at you, faster and harder the longer it runs. It can't turn well, and a wall stops it.

func _begin_spiced_nuts() -> void:
	marker.radius = Data.pixels(_stats.radius)
	marker.lane = 260.0


func _do_spiced_nuts() -> void:
	Feel.sound("dash", 0.6)
	state = State.ROLL
	_state_left = _stats.runs
	_run_up = 0.0
	_has_hit = false


func _run(delta: float) -> void:
	_run_up += delta
	var share := clampf(_run_up / _stats.ramp, 0.0, 1.0)
	var off := facing.angle_to(global_position.direction_to(target.global_position))
	facing = facing.rotated(clampf(off, -_stats.turn * delta, _stats.turn * delta))
	velocity = facing * Data.pixels(lerpf(_stats.run_speed, _stats.top_speed * (1.15 if angry else 1.0), share))
	if not _has_hit and _hurt(global_position, _stats.radius + 25.0, lerpf(0.6, 1.7, share), lerpf(80, 420, share)):
		_has_hit = true
		_state_left = minf(_state_left, 0.25)
	var crashed := test_move(global_transform, facing * 6.0)
	if crashed and share > 0.35:
		Feel.crashed()
		_attacks = 0
		state = State.DIZZY
		_state_left = _stats.tired_seconds
	elif crashed or _state_left <= 0.0:
		_finish_attack()


# Mole: whatever it does happens two seconds later. So remember where you've been.

func _do_mole() -> void:
	for i in int(_stats.marks) + 2 * int(angry):
		_later.append([i * _stats.apart, func() -> void:
			var spot := _inside(target.global_position)
			Feel.sound("throw", 0.7)
			_omen(spot, _stats.late, _stats.radius, func() -> void:
				_boom(spot, _stats.radius, "splash", 46.0, COCOA)
				_hurt(spot, _stats.radius, 1.0, 100))])


# Mint Tea: a cup that slows you down, and then it pours where you'll be.

func _do_mint_tea() -> void:
	var spot := _inside(target.global_position)
	Feel.sound("throw", 0.9)
	_throw(Data.icon("ice"), _hands(), spot, 0.75, _stats.radius, func() -> void:
		_boom(spot, _stats.radius, "splash", 46.0, MINT)
		if _hurt(spot, _stats.radius, 0.4):
			target.tire(_stats.slows, _stats.slow))
	for i in int(_stats.marks) + int(angry):
		_later.append([0.8 + i * _stats.apart, func() -> void:
			var next := _inside(target.global_position + target.velocity * _stats.lands)
			_throw(Data.icon("lemon"), next + Vector2(0, -260), next, _stats.lands, _stats.mark_radius, func() -> void:
				_boom(next, _stats.mark_radius, "splash", 46.0, MINT)
				_hurt(next, _stats.mark_radius, 0.9, 60))])


# Croque Madame: two halves close around you. Get out at the open ends.

func _do_croque_madame() -> void:
	var angle := [0.0, PI / 2.0].pick_random() as float
	for i in int(_stats.presses) + int(angry):
		_later.append([i * _stats.apart, _close.bind(angle + PI / 2.0 * i)])


func _close(angle: float) -> void:
	var spot := _inside(target.global_position)
	var half := Data.pixels(_stats.slab)
	var slabs := Slabs.new()
	slabs.setup(spot, angle, half, Data.pixels(_stats.gap), Data.pixels(_stats.thick), _stats.closes)
	_put(slabs)
	var across := Vector2.from_angle(angle)
	var along := across.orthogonal()
	var omen := _omen(spot - along * half, _stats.closes, _stats.thick * 1.5, func() -> void:
		Feel.sound("heavy_hit", 0.6)
		Feel.effect("spark", self, spot - global_position, Color(1.0, 0.8, 0.3), 0.0, 4.0)
		var off: Vector2 = target.global_position - spot
		if absf(off.dot(across)) <= Data.pixels(_stats.thick * 1.5) and absf(off.dot(along)) <= half and target.take_hit(Hit.new(roundf(_damage * 1.2))) > 0.0:
			target.hold(0.4))
	omen.marker.lane = half * 2.0
	omen.rotation = along.angle()


# Strawberry Tart: every slice that hits you stays on you, and five are served. A dash shakes them off.

func _begin_strawberry_tart() -> void:
	_aim_fan()


func _do_strawberry_tart() -> void:
	_throw_slices(facing)
	for i in 1 + int(angry):
		_later.append([_stats.again * (i + 1), func() -> void: _throw_slices(global_position.direction_to(target.global_position))])


func _throw_slices(way: Vector2) -> void:
	for slice in _fan_out(global_position, way, int(_stats.shots) + 2 * int(angry), _stats.fan, _stats.shot_speed, Data.icon("strawberry")):
		slice.on_hit = func(victim: Node2D) -> void:
			var before: int = target.slices
			if victim.take_hit(Hit.new(roundf(_damage * _stats.share))) > 0.0 and victim == target:
				target.slices = before + 2
				if target.slices >= int(_stats.slices) and not _serves:
					_serve()


## You're told, and there's still time to dash.
func _serve() -> void:
	_serves = true
	Feel.sound("block", 0.5)
	var omen := _omen(target.global_position, _stats.serve, 110, func() -> void:
		_serves = false
		if target.slices >= int(_stats.slices):
			target.slices = 0
			_boom(target.global_position, 110, "splash", 46.0, Color(0.95, 0.2, 0.3))
			target.take_hit(Hit.new(roundf(_damage * _stats.serves))))
	omen.follows = target


# Meringue: jumps out of the picture, and only its shadow tells you where it is.

func _do_meringue() -> void:
	_leaps = int(_stats.jumps) + int(angry)
	_jump_up()


func _jump_up() -> void:
	Feel.sound("dash", 0.5)
	state = State.ROLL
	_state_left = _stats.air + _stats.lands
	collision_layer = 0
	_fallen = false


func _fly() -> void:
	velocity = Vector2.ZERO
	var time: float = _stats.air + _stats.lands - _state_left
	_height = 420.0 * minf(time / 0.3, 1.0) if _state_left > 0.18 else 420.0 * _state_left / 0.18
	if _state_left > _stats.lands:
		var there := target.global_position - global_position
		velocity = there.limit_length(1.0) * minf(Data.pixels(_stats.follows), there.length() / 0.1)
	elif not _fallen:
		_fallen = true
		var spot := global_position
		_omen(spot, _state_left, _stats.radius, func() -> void:
			_boom(spot, _stats.radius, "puff", 47.0, Color(1.0, 0.98, 0.92))
			_hurt(spot, _stats.radius, 1.2, _stats.push))
	if _state_left > 0.0:
		return
	_height = 0.0
	collision_layer = ENEMY_LAYER
	_leaps -= 1
	if _leaps > 0:
		_jump_up()
	else:
		_finish_attack()


# Gingerbread: suddenly there are three of it around you. Only the real one casts a shadow.

func _begin_gingerbread() -> void:
	var turn := randf() * TAU
	var real := randi() % 3
	Feel.effect("puff", self, Vector2.ZERO, Color(0.9, 0.75, 0.5), 0.0, 1.0)
	for i in 3:
		var spot := _free_spot(Vector2.from_angle(turn + TAU * i / 3.0), _stats.around)
		if i == real:
			global_position = spot
			continue
		var fake := Node2D.new()
		fake.add_to_group("shots")
		fake.position = spot
		var picture: Sprite2D = sprite.duplicate()
		picture.modulate = Color.WHITE
		picture.frame = move_frame(_kind, _stats.cast, 0.4, spot.direction_to(target.global_position))
		fake.add_child(picture)
		var shown := SwingMarker.new()
		shown.color = WARN_COLOR
		shown.radius = Data.pixels(_stats.leap_radius)
		shown.lane = Data.pixels(_stats.leap_speed) * _stats.leap_seconds
		shown.share = 0.3
		shown.z_index = -1
		shown.rotation = spot.angle_to_point(target.global_position)
		fake.add_child(shown)
		_put(fake)
		var way := spot.direction_to(target.global_position) * shown.lane
		var jump := fake.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		jump.tween_property(shown, "share", 1.0, _stats.windup)
		jump.tween_callback(shown.hide)
		jump.tween_property(fake, "position", spot + way, _stats.leap_seconds)
		jump.tween_callback(func() -> void:
			Feel.effect("dirt", fake, Vector2.ZERO, Color(0.8, 0.5, 0.25), 0.0, 0.7)
			fake.queue_free())
	facing = global_position.direction_to(target.global_position)
	marker.rotation = facing.angle()
	_aim_leap()


func _do_gingerbread() -> void:
	_start_leap()


# Bread Pudding: soaks up what you do to it while it glows, and lets it all out. So stop for a moment.

func _begin_bread_pudding() -> void:
	_soaked = 0.0
	marker.radius = Data.pixels(_stats.radius)


func _do_bread_pudding() -> void:
	_boom(global_position, _stats.radius, "splash", 46.0, SUGAR)
	_hurt(global_position, _stats.radius, 1.0, 200)
	var amount := mini(int(_stats.shots) + int(_soaked / _stats.per_shot), int(_stats.most))
	_soaked = 0.0
	Feel.sound("throw", 0.6)
	for i in amount:
		_shoot(global_position, facing.rotated(TAU * i / amount), _stats.shot_speed, Data.icon("bread"))


func _is_soaking() -> bool:
	return recipe == "bread_pudding" and state == State.WINDUP


# Hot Chocolate: throws marshmallows, and gets up once more if any of them are left. Step on them.

func _do_hot_chocolate() -> void:
	for i in int(_stats.throws) + int(angry):
		_later.append([i * _stats.apart, func() -> void:
			var spot := _near_target(110.0 * i)
			Feel.sound("throw", 1.3)
			_throw(Data.icon("sugar"), _hands(), spot, 0.8, _stats.radius, func() -> void:
				_boom(spot, _stats.radius, "splash", 46.0, COCOA)
				_hurt(spot, _stats.radius, 0.9, 60)
				if _marshmallows().size() >= int(_stats.most) or _has_risen:
					return
				var soft := Leftover.new()
				soft.prey = target
				soft.setup(spot, Data.icon("sugar"), INF, func(where: Vector2) -> void:
					Feel.sound("hit", 1.5)
					Feel.effect("puff", self, where - global_position, Color.WHITE, 0.0, 0.5), Data.pixels(_stats.step), 0.4)
				_put(soft))])


func _marshmallows() -> Array:
	return _mine.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node is Leftover and not node.is_queued_for_deletion())


## Eats what is left of them. Returns whether that was enough.
func _rises() -> bool:
	if recipe != "hot_chocolate" or _has_risen or _marshmallows().is_empty():
		return false
	_has_risen = true
	for soft: Node2D in _marshmallows():
		Feel.effect("puff", self, soft.global_position - global_position, Color.WHITE, 0.0, 0.5)
		soft.queue_free()
	vitals.health = vitals.max_health * _stats.rises
	_later.clear()
	state = State.OPEN
	_state_left = 1.0
	Feel.sound("explode", 0.6)
	_boom(global_position, 150, "puff", 47.0, COCOA)
	announced.emit("The marshmallows brought it back!")
	return true


# Sunday Roast: there are two of it, one on each side of you, and they always do the same.

func _across() -> Vector2:
	return _inside(target.global_position * 2.0 - global_position)


func _show_other() -> void:
	if _other == null:
		_other = sprite.duplicate()
		_other.add_to_group("shots")
		_other.position = _across()
		_put(_other)
	_other.visible = state != State.DIZZY and not _is_gone()
	_other.frame = sprite.frame if not _moves.has("fly") else move_frame(_kind, _stats.cast if state in [State.WINDUP, State.ROLL] else "fly", _move_share(_stats.cast) if state in [State.WINDUP, State.ROLL] else fmod(_time / 0.6, 1.0), _other.position.direction_to(target.global_position))
	_other.modulate = Color(1.0, 0.86, 0.6, 0.85)
	if state != State.ROLL:
		_other.position = _other.position.lerp(_across(), 0.2)


func _begin_sunday_roast() -> void:
	if _count() % 2 == 0:
		_aim_fan()
		return
	_aim_leap()
	_other.position = _across()
	var way := _other.position.direction_to(target.global_position)
	var omen := _omen(_other.position, _state_left, _stats.leap_radius, _other_dives.bind(way))
	omen.marker.lane = marker.lane
	omen.rotation = way.angle()


func _do_sunday_roast() -> void:
	if marker.lane > 0.0:
		_start_leap()
		return
	_fan_out(global_position, facing, marker.spokes, _stats.fan, _stats.shot_speed, Data.icon("onion"))
	var from := _other.position
	_later.append([0.25, func() -> void:
		_fan_out(from, from.direction_to(target.global_position), int(_stats.shots) + 2 * int(angry), _stats.fan, _stats.shot_speed, Data.icon("carrot"))])


func _other_dives(way: Vector2) -> void:
	var from := _other.position
	var long := Data.pixels(_stats.leap_speed) * float(_stats.leap_seconds)
	var there := (target.global_position - from).rotated(-way.angle())
	if there.x > -20.0 and there.x <= long and absf(there.y) <= Data.pixels(_stats.leap_radius):
		_hurt(target.global_position, 10.0, 1.0)
	_other.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(_other, "position", _inside(from + way * long), _stats.leap_seconds)


# Smokehouse: leaves smoldering fish, and then sets all of it off. Dash through one to do that first,
# while it's standing there itself.

func _heaps() -> Array:
	return _mine.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node is Heap and not node.is_queued_for_deletion())


func _do_smokehouse() -> void:
	if _count() % 3 == 2 and not _heaps().is_empty():
		_light_heaps()
		return
	for i in int(_stats.throws) + int(angry):
		_later.append([i * 0.18, func() -> void:
			var spot := _near_target(190.0 * i)
			Feel.sound("throw", 0.8)
			_throw(Data.icon("fish"), _hands(), spot, 0.75, _stats.radius, func() -> void:
				_boom(spot, _stats.radius, "puff", 47.0, Color(0.8, 0.75, 0.75))
				_hurt(spot, _stats.radius, 0.7, 60)
				if _heaps().size() >= int(_stats.most) or _burning:
					return
				var heap := Heap.new()
				heap.setup(spot, target, Data.pixels(_stats.touch), _light_heaps)
				_put(heap))])


func _light_heaps() -> void:
	if _burning or _is_gone():
		return
	_burning = true
	Feel.sound("block", 0.6)
	var heaps := _heaps()
	for i in heaps.size():
		var heap: WeakRef = weakref(heaps[i])
		var spot: Vector2 = heaps[i].global_position
		_omen(spot, _stats.fuse + i * _stats.apart, _stats.blast, func() -> void:
			if heap.get_ref() != null:
				heap.get_ref().queue_free()
			_boom(spot, _stats.blast)
			_hurt(spot, _stats.blast, 1.1, 140)
			if global_position.distance_to(spot) <= Data.pixels(_stats.blast) and not _is_gone():
				_flash = 0.1
				vitals.damage(_stats.own_damage))
	_later.append([_stats.fuse + heaps.size() * _stats.apart, func() -> void: _burning = false])


# Affogato: what it throws hangs in the air, and then time goes on for all of it.

func _do_affogato() -> void:
	var rounds := int(_stats.rounds) + int(angry)
	var goes := rounds * float(_stats.apart) + float(_stats.hangs)
	for i in rounds:
		_later.append([i * _stats.apart, _hang_shots.bind(goes - i * _stats.apart)])
	_later.append([goes, func() -> void: Feel.sound("throw", 0.5)])


## Around you, aimed at where you are now, with a gap to get out.
func _hang_shots(seconds: float) -> void:
	Feel.sound("block", 1.4)
	var turn := randf() * TAU
	var middle := target.global_position
	for i in int(_stats.shots):
		var spot := middle + Vector2.from_angle(turn + TAU * 0.8 * i / _stats.shots) * Data.pixels(_stats.around)
		if _inside(spot) != spot:
			continue
		var shot := _shoot(spot, spot.direction_to(middle), _stats.shot_speed, Data.icon("coffee"))
		shot.set_physics_process(false)
		shot.modulate = Color(1.7, 2.2, 3.2)
		var there: WeakRef = weakref(shot)
		_later.append([seconds, func() -> void:
			if there.get_ref() != null:
				there.get_ref().modulate = Color.WHITE
				there.get_ref().set_physics_process(true)])


# Kimchi: jars that burst again and again, wider every time. And there are more after each rest.

func _do_kimchi() -> void:
	for i in int(_stats.jars) + _rank:
		_later.append([i * 0.3, func() -> void:
			var spot := _near_target(200.0 * i)
			Feel.sound("throw", 0.8)
			_throw(Data.icon("garlic"), _hands(), spot, 0.8, _stats.radius, _burst_jar.bind(spot, 0))])


func _burst_jar(spot: Vector2, stage: int) -> void:
	var radius: float = _stats.radius + _stats.grows * stage
	_boom(spot, radius, "splash", 46.0, Color(1.0, 0.45, 0.3))
	_hurt(spot, radius, 0.8 + 0.15 * stage, 80)
	if stage + 1 < int(_stats.bursts) + int(angry):
		_omen(spot, _stats.apart, radius + _stats.grows, _burst_jar.bind(spot, stage + 1))


# Leftover Pie: slices that miss stay on the floor, and come at you once more with its next attack.
# Eat them before that.

func _slices() -> Array:
	return _mine.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node is Leftover and not node.is_queued_for_deletion())


func _do_leftover_pie() -> void:
	for slice: Node2D in _slices():
		var spot := slice.global_position
		var way := spot.direction_to(target.global_position)
		slice.queue_free()
		var omen := _omen(spot, _stats.warns, 16.0 / 32.0 * 100.0, func() -> void: _shoot(spot, way, _stats.shot_speed, Data.icon("bread"), 11.0))
		omen.marker.lane = 260.0
		omen.rotation = way.angle()
		omen.throw(Data.icon("bread"), spot)
	for i in int(_stats.throws) + int(angry):
		_later.append([0.3 + i * 0.2, func() -> void:
			var spot := _near_target(170.0 * i)
			Feel.sound("throw")
			_throw(Data.icon("bread"), _hands(), spot, 0.75, _stats.radius, func() -> void:
				_boom(spot, _stats.radius, "dirt", 26.0, SUGAR)
				if _hurt(spot, _stats.radius, 0.8, 60) or _slices().size() >= int(_stats.most):
					return
				var slice := Leftover.new()
				slice.prey = target
				slice.setup(spot, Data.icon("bread"), INF, func(_where: Vector2) -> void:
					Feel.sound("hit", 1.4)
					target.vitals.heal(_stats.heals), Data.pixels(_stats.step), 0.4)
				_put(slice))])


# Forager's Plate: two mushrooms grow, one on each side of you. Step on one, and the other is what
# you get. Or you get both.

func _do_foragers_plate() -> void:
	var kinds := ["chili", "onion", "lemon", "pepper"]
	var side := facing.orthogonal()
	for i in 2:
		var id: String = kinds.pop_at(randi() % kinds.size())
		var spot := _free_spot(side * (1.0 if i == 0 else -1.0), _stats.away)
		Feel.effect("puff", self, spot - global_position, Color(str(Data.ingredients[id].color)), 0.0, 0.7)
		var mushroom := Leftover.new()
		mushroom.prey = target
		mushroom.setup(spot, Data.icon(id), INF, func(where: Vector2) -> void:
			Feel.sound("hit", 1.3)
			Feel.effect("puff", self, where - global_position, Color(str(Data.ingredients[id].color)), 0.0, 0.5), Data.pixels(_stats.step), 0.35)
		_put(mushroom)
		var glow := SwingMarker.new()
		glow.color = Color(str(Data.ingredients[id].color))
		glow.radius = Data.pixels(_stats.step)
		glow.share = 0.5
		glow.z_index = -1
		mushroom.add_child(glow)
		var there: WeakRef = weakref(mushroom)
		_later.append([_stats.grows * (0.75 if angry else 1.0), func() -> void:
			if there.get_ref() != null and not there.get_ref().is_queued_for_deletion():
				there.get_ref().queue_free()
				_ripens(id, spot)])


func _ripens(id: String, spot: Vector2) -> void:
	Feel.sound("throw", 0.7)
	match id:
		"chili":
			for i in 3:
				var there := _near_target(130.0 * i)
				_throw(Data.icon("chili"), spot, there, 0.75, _stats.radius, func() -> void:
					_boom(there, _stats.radius)
					_hurt(there, _stats.radius, 0.9)
					var flame := Flame.new()
					flame.setup(target, roundf(_damage * 0.4), Data.pixels(_stats.radius) * 0.6, 0.2, _stats.burns)
					flame.position = there
					_put(flame))
		"onion":
			var turn := spot.angle_to_point(target.global_position)
			for i in int(_stats.shots):
				_shoot(spot, Vector2.from_angle(turn + TAU * i / _stats.shots), _stats.shot_speed, Data.icon("onion"))
		"lemon":
			for i in 3:
				_later.append([i * 0.35, func() -> void:
					var there := _inside(target.global_position)
					_throw(Data.icon("lemon"), spot, there, 0.7, _stats.radius, func() -> void:
						_boom(there, _stats.radius, "splash", 46.0, Color(1.0, 0.95, 0.35))
						_hurt(there, _stats.radius, 0.8, 40))])
		"pepper":
			_omen(spot, 0.7, _stats.wave, func() -> void:
				_boom(spot, _stats.wave, "puff", 47.0, Color(1.0, 0.6, 0.5))
				_hurt(spot, _stats.wave, 0.9, 320))


## A spot this far from you that way, or just before the wall that is in between.
func _free_spot(way: Vector2, away: float) -> Vector2:
	var from: Vector2 = target.global_position
	var to := _inside(from + way * Data.pixels(away))
	var wall := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, WORLD_LAYER | ENEMY_WALL_LAYER))
	return to if wall.is_empty() else from.move_toward(wall.position, maxf(from.distance_to(wall.position) - 22.0, 0.0))


# How it looks.

func _move() -> String:
	if state in [State.WINDUP, State.ROLL] and _moves.has(_stats.cast):
		return _stats.cast
	if state == State.DIZZY and _moves.has("dizzy"):
		return "dizzy"
	return super()


func _update_vitals(delta: float) -> void:
	super(delta)
	if _flash <= 0.0:
		sprite.modulate *= _paint
		if _is_soaking():
			sprite.modulate *= Color.WHITE.lerp(SOAKED, 0.6 + 0.4 * sin(_time * 16.0))
	sprite.position.y -= _height
	if recipe == "pea_soup":
		_spread_fog()
	elif recipe == "sunday_roast":
		_show_other()


func _move_share(move: String) -> float:
	if move == _stats.cast:
		return _windup_share() if state == State.WINDUP else 1.0
	return super(move)


## Light, and scraps of the page that circle around it.
func _draw() -> void:
	if _is_hidden():
		for side: float in [-1.0, 1.0]:
			draw_circle(Vector2(side * 9.0, -30) + facing * 5.0, 7.0, Color(0.1, 0.15, 0.05))
			draw_circle(Vector2(side * 9.0, -30) + facing * 5.0, 4.5 if fmod(_time, 2.6) > 0.12 else 1.0, EYES)
		return
	if _height > 30.0:  # its shadow is all you get
		draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 40.0 + 3.0 * sin(_time * 9.0), Color(0.05, 0.02, 0.08, 0.6))
		draw_circle(Vector2.ZERO, 26.0, Color(0.05, 0.02, 0.08, 0.5))
		draw_set_transform(Vector2.ZERO)
		return
	draw_texture_rect(LIGHT, Rect2(-62, -62, 124, 110), false, GLOW)
	for i in SCRAPS:
		var angle := _time * (3.4 if state == State.WINDUP else 1.6) + TAU * i / SCRAPS
		var spot := Vector2(cos(angle) * 44.0, sin(angle) * 15.0 - 12.0 + 7.0 * sin(_time * 2.3 + i * 1.9))
		draw_set_transform(spot, angle * 1.3)
		draw_rect(Rect2(-5.0, -4.0, 10.0, 8.0), Color(0.23, 0.13, 0.1))
		draw_rect(Rect2(-4.0, -3.0, 8.0, 6.0), Scraps.PAPER[i % 3])
	draw_set_transform(Vector2.ZERO)
	if shell_left > 0.0:
		_draw_shell()


func _draw_shell() -> void:
	var seen := 1.0 if shell_left > 0.7 or fmod(shell_left, 0.2) > 0.1 else 0.35
	var corners := PackedVector2Array()
	for i in 9:
		corners.append(Vector2(0, -20) + Vector2.from_angle(TAU * i / 8.0 + PI / 8.0) * Vector2(56, 62))
	draw_colored_polygon(corners.slice(0, 8), Color(SUGAR, 0.35 * seen))
	draw_polyline(corners, Color(SUGAR.darkened(0.45), seen), 6.0)
	draw_polyline(corners, Color(SUGAR.lightened(0.35), seen), 3.0)


func debug_text() -> String:
	return super() + "\n" + recipe
