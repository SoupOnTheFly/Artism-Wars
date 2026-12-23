## Every rebindable key of the match. Each action has two keys (either may
## be empty), one key never does two things, and only changes from the
## defaults are saved (by user_settings.gd). Input code asks `action_for`
## what a key means and `held` whether an action's key is down; texts ask
## `label`, so tooltips always name the player's own keys.
extends RefCounted

## [action, name in the options menu, [first key, second key]]
const GROUPS := [
	["Camera", [
		["cam_up", "Pan up", [KEY_W, KEY_UP]],
		["cam_down", "Pan down", [KEY_S, KEY_DOWN]],
		["cam_left", "Pan left", [KEY_A, KEY_LEFT]],
		["cam_right", "Pan right", [KEY_D, KEY_RIGHT]],
		["center_selection", "Jump to selection", [KEY_SPACE, KEY_NONE]],
		["center_yard", "Jump to my yard", [KEY_BACKSPACE, KEY_NONE]],
	]],
	["Workers", [
		["select_artist", "Select the Artist", [KEY_B, KEY_NONE]],
		["next_worker", "Next worker", [KEY_TAB, KEY_NONE]],
		["portrait_1", "Portrait 1", [KEY_1, KEY_F1]],
		["portrait_2", "Portrait 2", [KEY_2, KEY_F2]],
		["portrait_3", "Portrait 3", [KEY_3, KEY_F3]],
		["portrait_4", "Portrait 4", [KEY_4, KEY_F4]],
		["portrait_5", "Portrait 5", [KEY_5, KEY_F5]],
		["portrait_6", "Portrait 6", [KEY_6, KEY_F6]],
		["portrait_7", "Portrait 7", [KEY_7, KEY_NONE]],
		["portrait_8", "Portrait 8", [KEY_8, KEY_NONE]],
		["portrait_9", "Portrait 9", [KEY_9, KEY_NONE]],
	]],
	["Command card (bottom right)", [
		["card_1", "Top row, button 1", [KEY_Q, KEY_NONE]],
		["card_2", "Top row, button 2", [KEY_E, KEY_NONE]],
		["card_3", "Top row, button 3", [KEY_R, KEY_NONE]],
		["card_4", "Top row, button 4", [KEY_T, KEY_NONE]],
		["card_5", "Top row, button 5", [KEY_Y, KEY_NONE]],
		["card_6", "Middle row, button 1", [KEY_F, KEY_NONE]],
		["card_7", "Middle row, button 2", [KEY_G, KEY_NONE]],
		["card_8", "Middle row, button 3", [KEY_H, KEY_NONE]],
		["card_9", "Middle row, button 4", [KEY_J, KEY_NONE]],
		["card_10", "Middle row, button 5", [KEY_K, KEY_NONE]],
		["card_11", "Bottom row, button 1", [KEY_Z, KEY_NONE]],
		["card_12", "Bottom row, button 2", [KEY_X, KEY_NONE]],
		["card_13", "Bottom row, button 3", [KEY_C, KEY_NONE]],
		["card_14", "Bottom row, button 4", [KEY_V, KEY_NONE]],
		["card_15", "Bottom row, button 5", [KEY_N, KEY_NONE]],
	]],
	["Game", [
		["chat", "Write in the chat", [KEY_ENTER, KEY_KP_ENTER]],
		["mute", "Sound on or off", [KEY_M, KEY_NONE]],
		["options", "Options menu", [KEY_F10, KEY_NONE]],
	]],
]
## Esc always backs out, Delete clears a key in the options menu, and the
## modifiers have fixed jobs (Shift paints several).
const RESERVED := [KEY_NONE, KEY_ESCAPE, KEY_DELETE, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK]
const SHORT := {
	KEY_NONE: "-", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_SEMICOLON: ";",
	KEY_APOSTROPHE: "'", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/",
	KEY_BACKSLASH: "\\", KEY_MINUS: "-", KEY_EQUAL: "=", KEY_QUOTELEFT: "`",
}

static var _binds: Dictionary = _defaults()    # action -> [key, key]


static func _defaults() -> Dictionary:
	var out := {}
	for g in GROUPS:
		for a in g[1]:
			out[a[0]] = a[2].duplicate()
	return out


static func reset() -> void:
	_binds = _defaults()


static func keys_of(action: String) -> Array:
	return _binds[action]


static func name_of(action: String) -> String:
	for g in GROUPS:
		for a in g[1]:
			if a[0] == action:
				return a[1]
	return action


## The number pad's digits count as the ordinary digits.
static func normalize(key: int) -> int:
	return key - KEY_KP_0 + KEY_0 if key >= KEY_KP_0 and key <= KEY_KP_9 else key


## The action a key triggers, or "".
static func action_for(key: int) -> String:
	key = normalize(key)
	if key != KEY_NONE:
		for action in _binds:
			if _binds[action].has(key):
				return action
	return ""


static func held(action: String) -> bool:
	return _binds[action].any(func(k): return k != KEY_NONE and Input.is_key_pressed(k))


static func key_name(key: int) -> String:
	return SHORT[key] if SHORT.has(key) else OS.get_keycode_string(key)


## The key to show for an action ("-" when it has none).
static func label(action: String) -> String:
	var k: Array = _binds[action]
	return key_name(k[0] if k[0] != KEY_NONE else k[1])


## Give an action's slot (0 or 1) a key. A key that already did something
## else swaps places with the old one, so nothing silently loses its key.
## Returns the action it swapped with, or "".
static func rebind(action: String, slot: int, key: int) -> String:
	key = normalize(key)
	if key != KEY_NONE and RESERVED.has(key):
		return ""
	var old: int = _binds[action][slot]
	var other := action_for(key)
	if other != "":
		_binds[other][_binds[other].find(key)] = old
	_binds[action][slot] = key
	return other if other != action else ""


## Actions whose keys differ from the defaults, for the settings file.
static func changes() -> Dictionary:
	var out := {}
	var base := _defaults()
	for action in _binds:
		if _binds[action] != base[action]:
			out[action] = _binds[action].duplicate()
	return out


## Load saved changes. Broken or repeated entries are ignored, and a saved
## key wins over the default of another action (one added by an update).
static func restore(saved: Dictionary) -> void:
	var base := _defaults()
	var taken := {}
	var out := {}
	for pass_saved in [true, false]:
		for action in base:
			var good := _is_pair(saved.get(action))
			if good != pass_saved:
				continue
			var pair: Array = []
			for k in (saved[action] if good else base[action]):
				var key := normalize(k)
				if taken.has(key) or RESERVED.has(key):
					key = KEY_NONE
				else:
					taken[key] = true
				pair.append(key)
			out[action] = pair
	# Keep the menu's order.
	for action in base:
		_binds[action] = out[action]


static func _is_pair(v) -> bool:
	return v is Array and v.size() == 2 and v[0] is int and v[1] is int
