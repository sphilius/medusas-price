## sim_settings.gd - dev-only headless check (scene: tools/sim_settings.tscn).
## Step A3, settings: toggle gaze (press to start, press to stop, a hit ends it), key
## rebinding (swap on conflict, refusals, reset), the volume buses, saving and loading a
## settings file, and the settings screen's key capture.
## Sims never read or write the player's real settings file (Settings.persist is false
## under res://tools/); the save test points Settings at a scratch file and deletes it.
extends Node

const SCRATCH: String = "user://sim_settings_scratch.cfg"

var _room: Node
var _player: Player
var _failures: int = 0


func _ready() -> void:
	_check("sims do not touch the real settings file", not Settings.persist)
	_room = load("res://tools/sim_room.tscn").instantiate()
	add_child(_room)
	_player = _room.get_node("Player")
	for child in _room.get_children():
		if child is Enemy:
			child.queue_free()
	await _frames(10)
	_check("defaults: hold to gaze, full volume", not Settings.gaze_toggle \
			and is_equal_approx(Settings.music_volume, 1.0) and is_equal_approx(Settings.sfx_volume, 1.0))
	_check("default gaze keys are K and X", _caps(&"gaze") == "K X")

	await _test_toggle_gaze()
	_test_rebinding()
	_test_volume()
	_test_save_and_load()
	await _test_menu_capture()

	Settings.reset_all()
	print("sim_settings: %s" % ("ALL PASS" if _failures == 0 else "%d FAILED" % _failures))
	get_tree().quit(_failures)


## Toggle mode: one press starts the gaze and it stays on after release; the next press
## stops it; a hit ends it too. Hold mode is back to normal afterwards.
func _test_toggle_gaze() -> void:
	_player.global_position = Vector2(150.0, 568.0)
	await _frames(20)
	Settings.set_gaze_toggle(true)
	await _tap(&"gaze")
	await _frames(10)
	_check("toggle: one tap starts the gaze and it stays on", _player.state == Player.State.GAZE)
	await _tap(&"gaze")
	await _frames(5)
	_check("toggle: a second tap stops it", _player.state != Player.State.GAZE)
	await _tap(&"gaze")
	await _frames(5)
	Events.player_hit.emit(1, &"sim", _player.global_position + Vector2(40.0, 0.0))
	await _frames(60)
	_check("toggle: a hit ends the gaze", _player.state != Player.State.GAZE)
	PortraitState.reset_after_death()
	Settings.set_gaze_toggle(false)
	Input.action_press(&"gaze")
	await _frames(5)
	_check("hold: gazes while held", _player.state == Player.State.GAZE)
	Input.action_release(&"gaze")
	await _frames(5)
	_check("hold: stops on release", _player.state != Player.State.GAZE)


func _test_rebinding() -> void:
	_check("binding gaze to L works", Settings.set_binding(&"gaze", 0, KEY_L) == &"")
	_check("gaze keys are now L and X", _caps(&"gaze") == "L X")
	_check("the InputMap has it: L is gaze", InputMap.event_is_action(_key(KEY_L), &"gaze"))
	_check("and K is no longer gaze", not InputMap.event_is_action(_key(KEY_K), &"gaze"))
	# J belongs to whip: taking it gives whip the key gaze gave up (L).
	_check("taking whip's J swaps", Settings.set_binding(&"gaze", 0, KEY_J) == &"")
	_check("gaze is J and X, whip is L and Z", _caps(&"gaze") == "J X" and _caps(&"whip") == "L Z")
	# Jump's second slot is empty, and Shift is sprint's only key: refused.
	_check("leaving sprint with no key is refused", Settings.set_binding(&"jump", 1, KEY_SHIFT) == &"run")
	_check("sprint keeps Shift", _caps(&"run") == "shift")
	_check("Esc is refused", Settings.set_binding(&"jump", 0, KEY_ESCAPE) == &"reserved")
	_check("P is refused", Settings.set_binding(&"jump", 0, KEY_P) == &"reserved")
	Settings.reset_bindings()
	_check("reset keys brings back K X and J Z", _caps(&"gaze") == "K X" and _caps(&"whip") == "J Z")


func _test_volume() -> void:
	Settings.set_music_volume(0.5)
	Settings.set_sfx_volume(0.0)
	var music: int = AudioServer.get_bus_index(Settings.MUSIC_BUS)
	var sfx: int = AudioServer.get_bus_index(Settings.SFX_BUS)
	_check("the Music and Sfx buses exist", music >= 0 and sfx >= 0)
	_check("music at half is about -6 dB", absf(AudioServer.get_bus_volume_db(music) - linear_to_db(0.5)) < 0.01)
	_check("effects at zero is silent", AudioServer.get_bus_volume_db(sfx) <= -79.0)
	var fx_on_sfx: bool = Fx.get_child_count() > 0
	for child: Node in Fx.get_children():
		if child is AudioStreamPlayer and (child as AudioStreamPlayer).bus != Settings.SFX_BUS:
			fx_on_sfx = false
	_check("every Fx sound plays on the Sfx bus", fx_on_sfx)
	Settings.set_music_volume(1.0)
	Settings.set_sfx_volume(1.0)


func _test_save_and_load() -> void:
	Settings.path = SCRATCH
	Settings.persist = true
	Settings.gaze_toggle = true
	Settings.music_volume = 0.25
	Settings.sfx_volume = 0.75
	Settings.set_binding(&"jump", 1, KEY_C)
	Settings.save_now()
	Settings.reset_all()
	_check("reset_all clears it in memory", not Settings.gaze_toggle and _caps(&"jump") == "space")
	Settings.load_from(SCRATCH)
	Settings.apply()
	_check("load brings back toggle and volumes", Settings.gaze_toggle \
			and is_equal_approx(Settings.music_volume, 0.25) and is_equal_approx(Settings.sfx_volume, 0.75))
	_check("load brings back the rebound key", _caps(&"jump") == "space C")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))
	Settings.persist = false
	Settings.path = Settings.PATH
	Settings.reset_all()


## The settings screen: it opens with the key grid on a desktop, a key button waits for
## a key, the pressed key is bound, and Esc closes the screen.
func _test_menu_capture() -> void:
	var menu := SettingsMenu.new()
	add_child(menu)
	menu.open()
	await _frames(2)
	_check("the screen opens with the key grid", menu.visible and menu._keys_section.visible)
	_check("it has a button per action and slot", menu._key_buttons.size() == Settings.REBINDABLE.size() * Settings.SLOTS)
	_check("the gaze button shows Hold", menu._gaze_button.text == tr("SETTINGS_GAZE_HOLD"))
	menu._begin_capture(&"gaze", 1)
	_check("a key button waits for a key", (menu._key_buttons["gaze/1"] as Button).text == tr("SETTINGS_PRESS_KEY"))
	get_viewport().push_input(_key(KEY_M, true), true)
	await _frames(2)
	_check("the pressed key is bound", _caps(&"gaze") == "K M")
	_check("and its button shows it", (menu._key_buttons["gaze/1"] as Button).text == "M")
	var closed: Array = [false]
	menu.closed.connect(func() -> void: closed[0] = true)
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	get_viewport().push_input(esc, true)
	await _frames(2)
	_check("Esc closes the screen", not menu.visible and closed[0])
	menu.queue_free()
	Settings.reset_bindings()


## Press and release an action over two physics frames (one tap).
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


func _caps(action: StringName) -> String:
	return " ".join(Controls.key_labels(action))


func _key(code: Key, pressed: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	return event


func _check(what: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
