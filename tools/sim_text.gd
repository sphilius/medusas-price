## sim_text.gd - dev-only headless check (scene: tools/sim_text.tscn).
## v2 words: the string table is loaded, every hint and legend entry has its line, the
## pause legend's key-caps come from the live bindings, and a KeyHint finds its words.
extends Node

var _failures: int = 0


func _ready() -> void:
	await get_tree().physics_frame
	_check("string table is loaded (tr gives English, not the key)", tr("PAUSE_RESUME") == "Resume")
	var expected: Dictionary = {
		&"gaze": "K X", &"whip": "J Z", &"jump": "space", &"run": "shift",
		&"move_left": "A left", &"move_right": "D right", &"aim_up": "W up", &"move_down": "S down",
	}
	for action: StringName in expected:
		var caps: String = " ".join(Controls.key_labels(action))
		_check("live key-caps for %s are '%s' (got '%s')" % [action, expected[action], caps], caps == expected[action])
	for action: String in ["move_left", "jump", "gaze", "whip", "run", "move_down"]:
		var key: String = "HINT_" + action.to_upper()
		_check("level hint words exist: %s" % key, tr(key) != key)
	for entry: Array in PauseMenu.LEGEND:
		var key: String = "ACTION_" + String(entry[1]).to_upper()
		_check("legend words exist: %s" % key, tr(key) != key)
		_check("legend action %s has a key to show" % entry[1], not Controls.key_labels(entry[1]).is_empty())
	for key: String in PauseMenu.ICON_WORDS.values():
		_check("pause button word exists: %s" % key, tr(key) != key)
	for key: String in KeyHint.WORD_KEYS.values():
		_check("wide key name exists: %s" % key, tr(key) != key)
	# A hint placed the way the levels place one works its words out from its action.
	var hint: KeyHint = load("res://scenes/ui/key_hint.tscn").instantiate()
	hint.actions.assign([&"gaze"])
	hint.keys.assign(["K"])
	hint.icon_name = "gaze"
	add_child(hint)
	await get_tree().process_frame
	_check("a gaze hint says 'Hold to gaze'", hint._words == "Hold to gaze")
	_check("the lettering font is Caesar Dressing", UiText.font().resource_path == UiText.FONT_PATH)
	_check("the reading font is Alegreya Sans", UiText.body_font().resource_path == UiText.BODY_FONT_PATH)
	print("sim_text: %s" % ("ALL PASS" if _failures == 0 else "%d FAILED" % _failures))
	get_tree().quit(_failures)


func _check(what: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1
