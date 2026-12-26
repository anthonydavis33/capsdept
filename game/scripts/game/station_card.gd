extends Button
## One stack in stock. Drag it onto a slot.

const Data := preload("res://scripts/core/data.gd")
const StationSlot := preload("res://scripts/game/station_slot.gd")

var item: String


func setup(what: String, count: int) -> void:
	item = what
	text = "%s  x%d" % [Data.item_name(item), count]
	icon = Data.icon(item)
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	custom_minimum_size = Vector2(0, 32)
	focus_mode = FOCUS_NONE
	# Lets drops on a card reach the station, which returns the item to stock.
	mouse_filter = MOUSE_FILTER_PASS


func _get_drag_data(_at: Vector2) -> Variant:
	set_drag_preview(StationSlot.make_preview(item))
	return {"item": item, "from": ""}
