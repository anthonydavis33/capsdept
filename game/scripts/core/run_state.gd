extends RefCounted
## Everything that must outlive a room: stock, slots, meal, discoveries, potions and player stats.
## main.gd owns it and hands it to each room.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")

var cooking := Cooking.new()
var potions := 0
var potion_left := 0.0  # seconds the last potion's effects still last


func _init() -> void:
	var start: Dictionary = Data.balance.starting_stock
	for id: String in Data.ingredients:
		cooking.add(Data.make_item(id, int(start.quality)), int(start.count))
	cooking.eaten.connect(refill_potions)


## A player stat with the current meal applied.
func stat(stat_name: String) -> float:
	return Data.balance.player.stats[stat_name] + cooking.bonus(stat_name)


func refill_potions() -> void:
	potions = int(stat("potion_charges"))
	potion_left = 0.0


func use_potion() -> bool:
	if potions < 1:
		return false
	potions -= 1
	if not cooking.effects("drink").is_empty():
		potion_left = Data.balance.player.potion_seconds * cooking.lasting("drink")
	return true


func tick(delta: float) -> void:
	potion_left = maxf(potion_left - delta, 0.0)


## Effects on hits from one dish's action. A potion adds its own to every attack while it lasts.
func attack_effects(dish: String) -> Array[String]:
	var effects := cooking.effects(dish)
	if potion_left > 0.0:
		for effect in cooking.effects("drink"):
			if effect not in effects:
				effects.append(effect)
	return effects
