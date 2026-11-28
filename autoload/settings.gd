## settings.gd (autoload "Settings")
## Purpose: the player's settings, kept between sessions in user://settings.cfg (a
## ConfigFile; on the web build Godot keeps user:// in the browser's IndexedDB).
##   - gaze_toggle: false = hold the gaze button to gaze (the default), true = tap once
##     to start gazing and again to stop (Controls.gaze_held reads it).
##   - music_volume, sfx_volume: 0 to 1, applied to the "Music" and "Sfx" audio buses.
##     Settings makes both buses at start-up, so Fx and Music only have to name them.
##   - bindings: per rebindable action, SLOTS keyboard keys (physical keycodes, KEY_NONE
##     for an empty slot). Gamepad and touch bindings are never touched.
## It must load after Controls (project.godot autoload order): the defaults it can reset
## to are whatever keyboard keys the InputMap holds once Controls has added its own.
## Sims and other dev scenes under res://tools/ get the defaults and never read or write
## the file, so a player's saved settings can never make a sim fail.
extends Node

## Fired after any change has been applied (the pause legend and hints redraw on it).
signal changed

const PATH: String = "user://settings.cfg"
const MUSIC_BUS: StringName = &"Music"
const SFX_BUS: StringName = &"Sfx"
## Actions the player may rebind, in the order the settings screen lists them.
const REBINDABLE: Array[StringName] = [
	&"move_left", &"move_right", &"jump", &"run", &"whip", &"gaze", &"aim_up", &"move_down",
]
## Keyboard keys per action (a main key and an alternate).
const SLOTS: int = 2
## Keys that stay on pausing: Esc (ui_cancel) and P (pause_menu.gd).
const RESERVED_KEYS: Array[int] = [KEY_ESCAPE, KEY_P]

var gaze_toggle: bool = false
var music_volume: float = 1.0
var sfx_volume: float = 1.0
## Action -> Array of SLOTS keycodes.
var bindings: Dictionary = {}
## Where settings live, and whether they are read and written at all (false in sims).
## A sim may point these at a scratch file to test saving.
var path: String = PATH
var persist: bool = true

## The bindings as the game ships them, for "Reset keys".
var _defaults: Dictionary = {}
## Bumped by every request_save(), so only the last of a burst of changes writes the file.
var _save_serial: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the settings screen is used while paused
	persist = not is_dev_scene()
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	_defaults = _read_input_map()
	bindings = _defaults.duplicate(true)
	if persist:
		load_from(path)
	apply()


## Push every setting into the engine (bus volumes, InputMap) and announce it.
func apply() -> void:
	_set_bus_volume(MUSIC_BUS, music_volume)
	_set_bus_volume(SFX_BUS, sfx_volume)
	for action: StringName in bindings:
		if not InputMap.has_action(action):
			continue
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)
		for code: int in bindings[action]:
			if code != KEY_NONE:
				var key := InputEventKey.new()
				key.physical_keycode = code as Key
				InputMap.action_add_event(action, key)
	changed.emit()


func set_gaze_toggle(on: bool) -> void:
	gaze_toggle = on
	Controls.release_gaze_latch()
	_changed()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_changed()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_changed()


## Put `code` in `action`'s `slot`. If another slot already holds that key, the two
## swap (that slot takes this slot's old key), so no key ever does two things.
## Returns &"" when done, &"reserved" for Esc or P, or the name of the action that
## would be left with no key at all (the change is refused then).
func set_binding(action: StringName, slot: int, code: int) -> StringName:
	if RESERVED_KEYS.has(code):
		return &"reserved"
	var old: int = bindings[action][slot]
	if old == code:
		return &""
	for other: StringName in bindings:
		for s in SLOTS:
			if bindings[other][s] == code and not (other == action and s == slot):
				if old == KEY_NONE and other != action and key_count(other) == 1:
					return other
				bindings[other][s] = old
	bindings[action][slot] = code
	_changed()
	return &""


## How many keyboard keys `action` has.
func key_count(action: StringName) -> int:
	var n: int = 0
	for code: int in bindings[action]:
		if code != KEY_NONE:
			n += 1
	return n


## Every rebindable action back to its shipped keys.
func reset_bindings() -> void:
	bindings = _defaults.duplicate(true)
	_changed()


## Everything back to the defaults, in memory only (sims use it to clean up).
func reset_all() -> void:
	gaze_toggle = false
	music_volume = 1.0
	sfx_volume = 1.0
	Controls.release_gaze_latch()
	bindings = _defaults.duplicate(true)
	apply()


## Write the file soon: a slider dragged across its range asks many times, and only
## the last ask, SETTINGS_SAVE_DELAY_S after the change stops, writes.
func request_save() -> void:
	_save_serial += 1
	var mine: int = _save_serial
	await get_tree().create_timer(Balance.SETTINGS_SAVE_DELAY_S, true).timeout
	if mine == _save_serial:
		save_now()


## Write the file now (does nothing in sims unless a sim turned `persist` on).
func save_now() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "gaze_toggle", gaze_toggle)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "effects", sfx_volume)
	for action: StringName in bindings:
		cfg.set_value("keys", String(action), PackedInt32Array(bindings[action]))
	cfg.save(path)


## Read a settings file over the current values. Anything missing or malformed keeps
## its current value; a key list that would leave an action with no key is ignored.
func load_from(file: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(file) != OK:
		return
	gaze_toggle = bool(cfg.get_value("controls", "gaze_toggle", gaze_toggle))
	music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "effects", sfx_volume)), 0.0, 1.0)
	for action: StringName in REBINDABLE:
		var saved: Variant = cfg.get_value("keys", String(action), null)
		if not (saved is PackedInt32Array or saved is Array) or saved.size() != SLOTS:
			continue
		var codes: Array = []
		for code: Variant in saved:
			codes.append(int(code))
		if codes.any(func(c: int) -> bool: return c != KEY_NONE):
			bindings[action] = codes


func _changed() -> void:
	apply()
	request_save()


## The keyboard keys each rebindable action has right now, padded to SLOTS.
func _read_input_map() -> Dictionary:
	var out: Dictionary = {}
	for action: StringName in REBINDABLE:
		var codes: Array = []
		if InputMap.has_action(action):
			for event: InputEvent in InputMap.action_get_events(action):
				var key := event as InputEventKey
				if key == null or codes.size() >= SLOTS:
					continue
				var code: int = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
				if not codes.has(code):
					codes.append(code)
		while codes.size() < SLOTS:
			codes.append(KEY_NONE)
		out[action] = codes
	return out


func _set_bus_volume(bus_name: StringName, value: float) -> void:
	var bus: int = AudioServer.get_bus_index(bus_name)
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value, Balance.SETTINGS_MIN_LINEAR)))


## Make an audio bus routed into Master, unless it exists already.
func _ensure_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
	AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")


## True when the scene being run is a dev tool or sim (res://tools/...). SaveGame asks too.
func is_dev_scene() -> bool:
	for arg: String in OS.get_cmdline_args():
		if arg.begins_with("res://tools/"):
			return true
	return false
