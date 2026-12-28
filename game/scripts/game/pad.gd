extends RefCounted
## Whether you play with a controller right now, and what things are called on it. Whatever you
## touched last counts, so you can switch in the middle of a fight.

const NAMES := {  # with mouse and keyboard, and on a controller
	"walk": ["WASD", "Left stick"], "aim": ["Mouse", "Right stick"],
	"attack": ["Left mouse", "RT"], "secondary": ["Right mouse", "LT"], "dodge": ["Space", "A"],
	"potion": ["Q", "Y"], "interact": ["E", "X"], "map": ["Tab", "View"], "pause": ["Esc", "Menu"],
	"skip": ["Enter", "Y"], "back": ["Esc or E", "B"], "pick": ["Click", "Press A on"],
}
const MOVED := 0.5  # a stick or trigger, less may be drift
const NUDGED := 3.0  # pixels of the mouse

static var used := false
static var device := 0


## Returns whether you just switched.
static func notice(event: InputEvent) -> bool:
	var before := used
	if (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > MOVED):
		used = true
		device = event.device
	elif (event is InputEventKey or event is InputEventMouseButton) and event.pressed or event is InputEventMouseMotion and event.relative.length() > NUDGED:
		used = false
	if used != before:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if used else Input.MOUSE_MODE_VISIBLE
	return used != before


## Puts the right names in a text with things like {attack} in it.
static func words(text: String) -> String:
	for id: String in NAMES:
		text = text.replace("{%s}" % id, NAMES[id][int(used)])
	return text


static func rumble(weak: float, strong: float, seconds: float) -> void:
	if used:
		Input.start_joy_vibration(device, weak, strong, seconds)


## Esc and B leave whatever is open, and so does E, but not the button that does the same as E.
static func is_back(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		return event.pressed and event.button_index == JOY_BUTTON_B
	return event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")
