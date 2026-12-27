extends Control
## The part of the HUD that is about you: portrait, health, potions and dishes in the upper left,
## weapons and what you carry in the lower left. Whatever covers the player fades out.
## The rest is in the world (see overhead.gd and player.gd) or on the map screen (see pack.gd).

const Data := preload("res://scripts/core/data.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Player := preload("res://scripts/game/player.gd")
const HEART := preload("res://art/ui/heart.png")
const SHIELD := preload("res://art/ui/shield.png")
const POTION := preload("res://art/ui/potion.png")
const BAG := preload("res://art/ui/bag.png")
const SPORE := preload("res://art/ui/spore.png")
const BACK := Color(0.08, 0.05, 0.09, 0.82)
const FRAME := Color(0.45, 0.33, 0.27)
const HEALTH := Color(0.85, 0.2, 0.25)
const LOST := Color(1.0, 0.85, 0.7)
const SHIELDED := Color(0.5, 0.8, 1.0)
const DRUNK := Color(1.0, 0.5, 0.75)
const WAITING := Color(0.0, 0.0, 0.0, 0.6)
const SENT_BACK := Color(0.95, 0.2, 0.2)
const EMPTY := Color(0.0, 0.0, 0.0, 0.35)
const FADED := 0.25
const FADE_SPEED := 5.0
const DISH := 24.0
const SLOT := 42.0

@export var minimap: Control

var run: RunState
var player: Player
var level := 0:  # of the dungeon you're in
	set(value):
		level = value
		_corner.queue_redraw()
var _you := Control.new()
var _gear := Control.new()
var _corner := Control.new()
var _health_shown := 0.0  # follows slowly, so you see what a hit cost
var _bag_size := 0
var _bag_jump := 0.0
var _pictures := {}  # kept here, because a picture only used while drawing is gone right after


func _ready() -> void:
	_add_panel(_you, _draw_you, Rect2(12, 12, 268, 92))
	_add_panel(_gear, _draw_gear, Rect2(12, -54, 236, SLOT))
	_gear.anchor_top = 1.0
	_gear.anchor_bottom = 1.0
	_add_panel(_corner, _draw_corner, Rect2(-132, 112, 120, 26))
	_corner.anchor_left = 1.0
	_corner.anchor_right = 1.0


func _add_panel(panel: Control, how: Callable, box: Rect2) -> void:
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.draw.connect(how)
	add_child(panel)
	panel.offset_left = box.position.x
	panel.offset_top = box.position.y
	panel.offset_right = box.end.x
	panel.offset_bottom = box.end.y


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var health := player.vitals.health
	_health_shown = health if _health_shown < health else move_toward(_health_shown, health, delta * maxf(30.0, (_health_shown - health) * 3.0))
	var size_now := run.bag_size() + run.spore_bag.size()
	if size_now > _bag_size:
		_bag_jump = 1.0
	_bag_size = size_now
	_bag_jump = maxf(_bag_jump - delta * 4.0, 0.0)
	var spot := player.get_global_transform_with_canvas().origin
	for panel: Control in [_you, _gear, minimap]:
		var covers := panel.get_global_rect().grow(14.0).has_point(spot)
		panel.modulate.a = move_toward(panel.modulate.a, FADED if covers else 1.0, delta * FADE_SPEED)
	_you.queue_redraw()
	_gear.queue_redraw()


func _picture(path: String) -> Texture2D:
	if not _pictures.has(path):
		_pictures[path] = load(path)
	return _pictures[path]


static func _write(on: Control, spot: Vector2, text: String, font_size: int, width: float = -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := on.get_theme_default_font()
	on.draw_string_outline(font, spot, text, align, width, font_size, 5, Color.BLACK)
	on.draw_string(font, spot, text, align, width, font_size)


## As large as fits in the box, but never larger than drawn.
static func _fit(on: Control, picture: Texture2D, box: Rect2, color: Color = Color.WHITE) -> void:
	var full := picture.get_size()
	var shown := full * minf(minf(box.size.x / full.x, box.size.y / full.y), 1.0)
	on.draw_texture_rect(picture, Rect2((box.get_center() - shown / 2.0).round(), shown), false, color)


func _draw_you() -> void:
	if not is_instance_valid(player):
		return
	var vitals := player.vitals
	var portrait := _picture("res://art/portraits/%s.png" % run.chef)
	_you.draw_rect(Rect2(0, 0, 70, 70), BACK)
	_you.draw_texture(portrait, Vector2(35.0 - portrait.get_width() / 2.0, 68.0 - portrait.get_height()).round(), Color(0.4, 0.4, 0.45) if vitals.is_dead() else Color.WHITE)
	_you.draw_rect(Rect2(0, 0, 70, 70), FRAME, false, 2.0)
	var bar := Rect2(78, 2, 186, 18)
	_you.draw_rect(bar, BACK)
	var inside := bar.grow(-3.0)
	_you.draw_rect(Rect2(inside.position, Vector2(inside.size.x * minf(_health_shown / vitals.max_health, 1.0), inside.size.y)), LOST)
	_you.draw_rect(Rect2(inside.position, Vector2(inside.size.x * vitals.health / vitals.max_health, inside.size.y)), HEALTH)
	if vitals.shield > 0.0:
		_you.draw_rect(Rect2(inside.position, Vector2(inside.size.x * minf(vitals.shield / vitals.max_health, 1.0), 5)), SHIELDED)
	_you.draw_rect(bar, FRAME, false, 2.0)
	_you.draw_texture(HEART, Vector2(71, 3))
	_write(_you, Vector2(bar.position.x, 16), str(ceili(vitals.health)) + (" +%d" % ceili(vitals.shield) if vitals.shield > 0.0 else ""), 13, bar.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var x := 80.0
	for i in run.potions:
		_you.draw_texture(POTION, Vector2(x, 25))
		x += 17.0
	if run.potion_left > 0.0:
		var share: float = run.potion_left / (Data.balance.player.potion_seconds * run.cooking.lasting("drink"))
		_you.draw_rect(Rect2(x + 2, 31, 54, 7), BACK)
		_you.draw_rect(Rect2(x + 3, 32, 52.0 * minf(share, 1.0), 5), DRUNK)
		x += 62.0
	for i in player.blocks:
		_you.draw_texture(SHIELD, Vector2(x + 2, 25))
		x += 18.0
	x = 80.0
	for dish: Dictionary in Data.dishes:
		var cooked: bool = run.cooking.meal.keys().any(func(slot: String) -> bool: return Data.dish_of(slot) == dish.id)
		var back: bool = dish.id in run.cooking.sent_back
		var box := Rect2(x, 47, DISH, DISH)
		_fit(_you, _picture("res://art/ui/%s.png" % dish.id), box, EMPTY if not cooked else Color(0.35, 0.3, 0.35) if back else Color.WHITE)
		if back:
			_you.draw_line(box.position + Vector2.ONE * 3.0, box.end - Vector2.ONE * 3.0, SENT_BACK, 4.0)
			_you.draw_line(Vector2(box.end.x - 3.0, box.position.y + 3.0), Vector2(box.position.x + 3.0, box.end.y - 3.0), SENT_BACK, 4.0)
		x += DISH + 6.0


func _draw_gear() -> void:
	if not is_instance_valid(player):
		return
	for i in 2:
		var box := Rect2(i * (SLOT + 6.0), 0, SLOT, SLOT)
		_gear.draw_rect(box, BACK)
		_fit(_gear, _picture("res://art/weapons/%s.png" % run.weapon_id(["main_dish", "appetizer"][i])), box.grow(-5.0))
		if i == 1:
			_gear.draw_rect(Rect2(box.position, Vector2(SLOT, SLOT * player.secondary_wait())), WAITING)
		_gear.draw_rect(box, FRAME, false, 2.0)
	if not run.in_dungeon:
		return
	var size_now := Vector2(BAG.get_size()) * (1.4 + 0.5 * _bag_jump)
	_gear.draw_texture_rect(BAG, Rect2(Vector2(116, 21) - size_now / 2.0, size_now), false)
	_write(_gear, Vector2(134, 28), str(run.bag_size()), 18)
	if not run.spore_bag.is_empty():
		_gear.draw_texture_rect(SPORE, Rect2(172, 8, 26, 26), false)
		_write(_gear, Vector2(202, 28), str(run.spore_bag.size()), 18)


func _draw_corner() -> void:
	if level > 0:
		_corner.draw_texture_rect(SPORE, Rect2(28, 1, 22, 22), false)
		_write(_corner, Vector2(0, 18), "Level %d" % level, 15, 120.0, HORIZONTAL_ALIGNMENT_RIGHT)
