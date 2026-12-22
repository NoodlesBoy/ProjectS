class_name InputSim
extends RefCounted

## InputMap & Viewport push_input helpers for headless GUT tests.
## Always releases pressed actions cleanly in release_all().

const STANDARD_ACTIONS: Array[String] = [
	"move_up",
	"move_down",
	"move_left",
	"move_right",
	"pause_game",
	"choose_1",
	"choose_2",
	"choose_3",
	"confirm"
]


static func press_action(action_name: String) -> void:
	if InputMap.has_action(action_name):
		Input.action_press(action_name)


static func release_action(action_name: String) -> void:
	if InputMap.has_action(action_name) and Input.is_action_pressed(action_name):
		Input.action_release(action_name)


static func push_action_event(tree: SceneTree, action_name: String, pressed: bool = true) -> void:
	if tree == null or tree.root == null:
		return
	var ev := InputEventAction.new()
	ev.action = action_name
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	tree.root.push_input(ev, true)


static func tap_action_event(tree: SceneTree, action_name: String) -> void:
	push_action_event(tree, action_name, true)
	push_action_event(tree, action_name, false)


static func push_key_event(tree: SceneTree, physical_keycode: Key, pressed: bool = true, keycode: int = -1) -> void:
	if tree == null or tree.root == null:
		return
	var ev := InputEventKey.new()
	ev.physical_keycode = physical_keycode
	ev.keycode = physical_keycode if keycode < 0 else (keycode as Key)
	ev.pressed = pressed
	tree.root.push_input(ev, true)


static func tap_key_event(tree: SceneTree, physical_keycode: Key, keycode: int = -1) -> void:
	push_key_event(tree, physical_keycode, true, keycode)
	push_key_event(tree, physical_keycode, false, keycode)


static func release_all(tree: SceneTree = null) -> void:
	for action_name: String in STANDARD_ACTIONS:
		if InputMap.has_action(action_name) and Input.is_action_pressed(action_name):
			Input.action_release(action_name)
	if tree != null and tree.root != null:
		for action_name: String in STANDARD_ACTIONS:
			if InputMap.has_action(action_name):
				var ev := InputEventAction.new()
				ev.action = action_name
				ev.pressed = false
				ev.strength = 0.0
				tree.root.push_input(ev, true)
