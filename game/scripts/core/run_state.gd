extends RefCounted
## Everything that must outlive a room: stock, slots, meal and the player's stats.
## main.gd owns it and hands it to each room.

const Data := preload("res://scripts/core/data.gd")
const Cooking := preload("res://scripts/core/cooking.gd")

var cooking := Cooking.new()


func _init() -> void:
	for entry: Dictionary in Data.balance.starting_stock:
		cooking.add(Data.make_item(entry.id, int(entry.quality)), int(entry.count))


## A player stat with the current meal applied.
func stat(stat_name: String) -> float:
	return Data.balance.player.stats[stat_name] + cooking.meal_bonus(stat_name)
