## controls.gd (autoload "Controls")
## Purpose: the one place that knows how the player's hands reach the game. At start-up it
## adds the v2 bindings on top of the ones saved in project.godot: the new "aim_up" action,
## a left-hand key cluster (Z whip, X gaze) for players who steer with the arrow keys, and
## a gamepad layout. It also answers "which way is she tilting her gaze?" for the keyboard,
## the gamepad and the touch gaze button alike (aim_axis), so Player and the camera never
## ask a device directly.
## Bindings are added in code (InputMap.add_action / action_add_event) instead of being
## typed into project.godot, so a later settings screen can rebind them from the same place.
extends Node

## True while a thumb that began on the touch gaze button is steering the aim.
var touch_aiming: bool = false
## That thumb's aim: -1 (fully down) to 1 (fully up). Only read while touch_aiming.
var touch_aim: float = 0.0

## Keys that KeyHint draws as a shape or a word instead of a letter (see key_labels).
const KEY_NAMES: Dictionary = {
	KEY_SPACE: "space", KEY_SHIFT: "shift",
	KEY_LEFT: "left", KEY_RIGHT: "right", KEY_UP: "up", KEY_DOWN: "down",
}


func _ready() -> void:
	_bind(&"aim_up", [_key(KEY_W), _key(KEY_UP), _pad(JOY_BUTTON_DPAD_UP), _stick(JOY_AXIS_LEFT_Y, -1.0)])
	_bind(&"move_down", [_pad(JOY_BUTTON_DPAD_DOWN), _stick(JOY_AXIS_LEFT_Y, 1.0)])
	_bind(&"move_left", [_pad(JOY_BUTTON_DPAD_LEFT), _stick(JOY_AXIS_LEFT_X, -1.0)])
	_bind(&"move_right", [_pad(JOY_BUTTON_DPAD_RIGHT), _stick(JOY_AXIS_LEFT_X, 1.0)])
	_bind(&"whip", [_key(KEY_Z)])
	_bind(&"gaze", [_key(KEY_X), _pad(JOY_BUTTON_B), _pad(JOY_BUTTON_RIGHT_SHOULDER)])
	_bind(&"run", [_pad(JOY_BUTTON_LEFT_SHOULDER)])


## How far the player wants the gaze tilted: -1 = fully down, 0 = level, 1 = fully up.
## A thumb on the touch gaze button wins over keys and sticks while it is down.
func aim_axis() -> float:
	if touch_aiming:
		return touch_aim
	return Input.get_axis(&"move_down", &"aim_up")


## The keyboard keys bound to `action` right now, as KeyHint cap names: a letter ("K"),
## or "space", "shift", "left", "right", "up", "down". Read from the live InputMap, so a
## rebound key shows up in every hint and in the pause legend without further work.
func key_labels(action: StringName) -> Array[String]:
	var labels: Array[String] = []
	if not InputMap.has_action(action):
		return labels
	for event: InputEvent in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key == null:
			continue
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		var label: String = KEY_NAMES.get(code, OS.get_keycode_string(code))
		if not labels.has(label):
			labels.append(label)
	return labels


## The touch gaze button reports its thumb's tilt here (see touch_controls.gd).
func set_touch_aim(value: float) -> void:
	touch_aiming = true
	touch_aim = clampf(value, -1.0, 1.0)


## The thumb left the gaze button: keys and sticks steer the aim again.
func clear_touch_aim() -> void:
	touch_aiming = false
	touch_aim = 0.0


## Make sure `action` exists, then add every event it does not already have.
func _bind(action: StringName, events: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, Balance.CONTROLS_DEADZONE)
	for event: InputEvent in events:
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)


## A key, matched by its place on the keyboard (so Z and X stay together on any layout).
func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event


## A gamepad button on any connected pad.
func _pad(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	return event


## Half of a gamepad stick axis (direction -1.0 or 1.0) on any connected pad.
func _stick(axis: JoyAxis, direction: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = -1
	event.axis = axis
	event.axis_value = direction
	return event
