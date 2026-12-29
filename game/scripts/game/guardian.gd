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

var recipe: String
var shell_left := 0.0  # seconds that sugar is around it
var _attacks := 0  # since it was last tired
var _leaps := 0  # still to come in this attack
var _has_hit := false  # one try per leap
var _run_up := 0.0  # seconds it has been running, for Trail Mix
var _later: Array = []  # [seconds, what to do]
var _mine: Array[Node] = []  # goes with it
var _time := 0.0


func setup(kind: String, health_factor: float, _elite: bool = false) -> void:
	recipe = kind.get_slice(":", 1)
	super("guardian", health_factor)
	_stats = _stats.duplicate()
	_stats.merge(Data.guardians[recipe])
	_kind = _stats.look
	_moves = Data.moves.get(_kind, {})
	_size = SIZE


func _ready() -> void:
	sprite.texture = Data.chef_art(_kind)
	sprite.offset.y = _stats.foot
	super()


func ingredient() -> String:
	return _stats.drops


## Whatever it started stops with it.
func _on_vitals_died() -> void:
	_later.clear()
	for node in _mine:
		if is_instance_valid(node):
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
				_leaps = 2 if angry else 1
				_wind_up(_stats.windup)
		State.WINDUP:
			if _state_left > LOCKED:
				facing = to_target.normalized()
				marker.rotation = facing.angle()
			if _state_left <= 0.0:
				call("_do_" + recipe)
				if state == State.WINDUP:
					_finish_attack()
		State.ROLL:
			_leap()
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
	return spot.clamp(middle - FLOOR_HALF, middle + FLOOR_HALF)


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
	if not _has_hit:
		_has_hit = _hurt(global_position, _stats.leap_radius + 30.0, 1.2, 200)
	if _state_left > 0.0:
		return
	velocity = Vector2.ZERO
	_leaps -= 1
	if recipe == "creme_brulee":
		shell_left = _stats.shell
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


# How it looks.

func _move() -> String:
	if state in [State.WINDUP, State.ROLL] and _moves.has(_stats.cast):
		return _stats.cast
	if state == State.DIZZY and _moves.has("dizzy"):
		return "dizzy"
	return super()


func _move_share(move: String) -> float:
	if move == _stats.cast:
		return _windup_share() if state == State.WINDUP else 1.0
	return super(move)


## Light, and scraps of the page that circle around it.
func _draw() -> void:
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
