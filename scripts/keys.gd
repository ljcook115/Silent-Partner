class_name Keys
extends RefCounted
## Which key or mouse button does what. The options screen changes them, and everything on screen that names a key
## asks here, so prompts always match. Esc (pause), F1 (lighting) and F11 (full screen) are fixed.

## Everything that can be bound: what the options screen calls it, and the two buttons it starts with. Keys are where
## they sit on the keyboard, so WASD stays put on other layouts. A mouse button is its number, negative. 0 is nothing.
const ACTIONS := {
	"up": ["Move up", KEY_W, KEY_UP],
	"down": ["Move down", KEY_S, KEY_DOWN],
	"left": ["Move left", KEY_A, KEY_LEFT],
	"right": ["Move right", KEY_D, KEY_RIGHT],
	"sneak": ["Sneak (hold)", KEY_SHIFT, KEY_CTRL],
	"crouch": ["Sneak (on and off)", KEY_C, 0],
	"roll": ["Roll or vault", KEY_SPACE, 0],
	"use": ["Take, drag, copy", KEY_E, 0],
	"coin": ["Toss a coin", KEY_Q, 0],
	"closer": ["Camera closer", -MOUSE_BUTTON_WHEEL_UP, 0],
	"further": ["Camera further", -MOUSE_BUTTON_WHEEL_DOWN, 0],
	"fire": ["Fire", -MOUSE_BUTTON_LEFT, 0],
	"ads": ["Aim", -MOUSE_BUTTON_RIGHT, 0],
	"melee": ["Strike or take down", KEY_F, 0],
	"reload": ["Reload", KEY_R, 0],
	"swap": ["Switch weapon", KEY_X, KEY_TAB],
	"first": ["First weapon", KEY_1, 0],
	"second": ["Second weapon", KEY_2, 0],
	"toss": ["Throw weapon", KEY_G, -MOUSE_BUTTON_MIDDLE],
}
const FIXED := [KEY_ESCAPE, KEY_F1, KEY_F11]
const MOUSE := {MOUSE_BUTTON_LEFT: "Left click", MOUSE_BUTTON_RIGHT: "Right click", MOUSE_BUTTON_MIDDLE: "Middle click",
	MOUSE_BUTTON_WHEEL_UP: "Wheel up", MOUSE_BUTTON_WHEEL_DOWN: "Wheel down", MOUSE_BUTTON_WHEEL_LEFT: "Wheel left", MOUSE_BUTTON_WHEEL_RIGHT: "Wheel right",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5"}
const SHORT := {KEY_ESCAPE: "Esc", KEY_CTRL: "Ctrl", KEY_PAGEUP: "Page up", KEY_PAGEDOWN: "Page down", KEY_CAPSLOCK: "Caps lock",
	KEY_UP: "Up arrow", KEY_DOWN: "Down arrow", KEY_LEFT: "Left arrow", KEY_RIGHT: "Right arrow", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_SEMICOLON: ";",
	KEY_APOSTROPHE: "'", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_BACKSLASH: "\\", KEY_MINUS: "-", KEY_EQUAL: "=", KEY_QUOTELEFT: "`"}

static var binds := fresh()      # action -> [button, button]


## Everything as it comes.
static func fresh() -> Dictionary:
	var out := {}
	for a: String in ACTIONS:
		out[a] = [ACTIONS[a][1], ACTIONS[a][2]]
	return out


## The number a press goes by, or 0 if it isn't one.
static func code(e: InputEvent) -> int:
	if e is InputEventKey:
		return e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
	if e is InputEventMouseButton:
		return -e.button_index
	return 0


## What this button does, or "" if nothing.
static func action(c: int) -> String:
	if c != 0:
		for a: String in binds:
			if c in binds[a]:
				return a
	return ""


## Whether an action's button is down right now.
static func held(a: String) -> bool:
	for c: int in binds[a]:
		if c > 0 and Input.is_physical_key_pressed(c) or c < 0 and Input.is_mouse_button_pressed(-c):
			return true
	return false


## Which way the four movement keys are pushing.
static func way() -> Vector2:
	return Vector2(int(held("right")) - int(held("left")), int(held("down")) - int(held("up")))


## Gives an action a button. Whatever used that button before loses it, so one press never does two things.
static func bind(a: String, slot: int, c: int) -> void:
	if c in FIXED:
		return
	if c != 0:
		for other: String in binds:
			for i in 2:
				if binds[other][i] == c:
					binds[other][i] = 0
	binds[a][slot] = c


## Puts back what was saved. Anything missing or odd keeps the button it comes with.
static func restore(saved: Dictionary) -> void:
	binds = fresh()
	for a: String in saved:
		var two: Variant = saved[a]
		if binds.has(a) and two is Array and two.size() == 2 and two[0] is int and two[1] is int:
			binds[a] = [0, 0]
	for a: String in saved:
		if binds.has(a) and saved[a] is Array and saved[a].size() == 2 and binds[a] == [0, 0]:
			for i in 2:
				bind(a, i, saved[a][i])


## What a button is called on this keyboard.
static func title(c: int) -> String:
	if c == 0:
		return ""
	if c < 0:
		return MOUSE.get(-c, "Mouse %d" % -c)
	var shown: int = DisplayServer.keyboard_get_label_from_physical(c) if DisplayServer.get_name() != "headless" else c
	if shown == KEY_NONE:
		shown = c
	return SHORT[shown] if SHORT.has(shown) else OS.get_keycode_string(shown)


## The button to name in a prompt: the first one an action has.
static func label(a: String) -> String:
	for c: int in binds[a]:
		if c != 0:
			return title(c)
	return "(no key)"


## Several actions in a row, for the list of controls: "W A S D".
static func labels(list: Array, between := "  ") -> String:
	return between.join(PackedStringArray(list.map(func(a: String) -> String: return label(a))))
