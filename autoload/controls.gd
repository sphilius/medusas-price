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

## Toggle-gaze mode (Settings.gaze_toggle): true from one gaze press to the next.
var _gaze_latched: bool = false

## v2: is the player using a touch screen right now? Set at start-up from the device,
## then flipped by the last input: a finger on the screen turns it on, a key or gamepad
## button turns it off. Key hints and the pause legend pick their wording from it
## (touch words vs key-caps), and the touch buttons show and hide with it.
var touch_mode: bool = false
## Emitted when touch_mode flips, with its new value.
signal touch_mode_changed(on: bool)

## strings.csv keys for the key names that are words rather than letters.
const KEY_WORDS: Dictionary = {
	"space": "KEY_SPACE", "shift": "KEY_SHIFT",
	"left": "KEY_LEFT", "right": "KEY_RIGHT", "up": "KEY_UP", "down": "KEY_DOWN",
}

## Keys that KeyHint draws as a shape or a word instead of a letter (see key_labels).
const KEY_NAMES: Dictionary = {
	KEY_SPACE: "space", KEY_SHIFT: "shift",
	KEY_LEFT: "left", KEY_RIGHT: "right", KEY_UP: "up", KEY_DOWN: "down",
}


func _ready() -> void:
	# Keep listening while the game is paused, so the pause legend follows a key press.
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch_mode = _detect_touch_device()
	_bind(&"aim_up", [_key(KEY_W), _key(KEY_UP), _pad(JOY_BUTTON_DPAD_UP), _stick(JOY_AXIS_LEFT_Y, -1.0)])
	_bind(&"move_down", [_pad(JOY_BUTTON_DPAD_DOWN), _stick(JOY_AXIS_LEFT_Y, 1.0)])
	_bind(&"move_left", [_pad(JOY_BUTTON_DPAD_LEFT), _stick(JOY_AXIS_LEFT_X, -1.0)])
	_bind(&"move_right", [_pad(JOY_BUTTON_DPAD_RIGHT), _stick(JOY_AXIS_LEFT_X, 1.0)])
	_bind(&"whip", [_key(KEY_Z)])
	_bind(&"gaze", [_key(KEY_X), _pad(JOY_BUTTON_B), _pad(JOY_BUTTON_RIGHT_SHOULDER)])
	_bind(&"run", [_pad(JOY_BUTTON_LEFT_SHOULDER)])
	Events.level_started.connect(func(_index: int) -> void: release_gaze_latch())


## Toggle mode: each new gaze press flips the latch. Autoloads process before the level,
## so Player reads an up-to-date gaze_held() in the same physics frame.
func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return  # Controls runs while paused (for touch_mode); the gaze latch must not
	if Settings.gaze_toggle and Input.is_action_just_pressed(&"gaze"):
		_gaze_latched = not _gaze_latched


## Turn touch mode on or off. Does nothing (and emits nothing) if it is already so.
func set_touch_mode(on: bool) -> void:
	if on == touch_mode:
		return
	touch_mode = on
	touch_mode_changed.emit(on)


## Godot calls _input() for every input event. A touch turns touch mode on; a fresh key
## or gamepad button press (not a held-key repeat) turns it off. Mouse and stick motion
## change nothing (a phone's browser can fake mouse events from touches).
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		set_touch_mode(true)
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			set_touch_mode(false)
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		set_touch_mode(false)


## True on a device that reports a touch screen, or when the page address ends in ?touch
## (handy for trying the buttons on a computer).
func _detect_touch_device() -> bool:
	if DisplayServer.is_touchscreen_available():
		return true
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).has('touch')", true))
	return false


## Is the player asking to gaze? Hold mode: while the gaze input is held. Toggle mode:
## from one press to the next. (In toggle mode the webcam stare toggles too: each time
## the eyes open wide counts as a press.)
func gaze_held() -> bool:
	if Settings.gaze_toggle:
		return _gaze_latched
	return Input.is_action_pressed(&"gaze")


## End a toggled gaze (a whip, a hit, death, a new level or a settings change).
func release_gaze_latch() -> void:
	_gaze_latched = false


## How a key looks on a button: a letter, or its name from strings.csv ("Space", "Left").
## KEY_NONE (an empty slot) shows SETTINGS_KEY_NONE.
func key_display(code: int) -> String:
	if code == KEY_NONE:
		return tr("SETTINGS_KEY_NONE")
	var label: String = _label_for(code as Key)
	return tr(KEY_WORDS[label]) if KEY_WORDS.has(label) else label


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
		var label: String = _label_for(code)
		if not labels.has(label):
			labels.append(label)
	return labels


## A key's cap name: "space", "left"... for KEY_NAMES, else its letter ("K").
func _label_for(code: Key) -> String:
	return KEY_NAMES.get(code, OS.get_keycode_string(code))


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
