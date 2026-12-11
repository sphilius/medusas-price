## sim_title.gd - dev-only headless check (scene: tools/sim_title.tscn).
## Step A5, the shell: the title card shows Continue only when there is a save, and
## focuses the top button; Settings opens and closes over the title; New Game forgets
## the save and starts the story reel; the ending card goes back to the title on its
## button; Continue restores the saved portrait and ledger and heads for the saved level.
## Uses a scratch save file, never the player's real save.
## The last two checks each ask GameFlow to change scene, which takes a 0.35 s fade, so
## they run last and the sim quits in the same frame, before any scene actually changes.
extends Node

const SCRATCH: String = "user://sim_title_scratch.cfg"
const TITLE: String = "res://scenes/flow/intro.tscn"
const ENDING: String = "res://scenes/flow/ending.tscn"

var _failures: int = 0


func _ready() -> void:
	await get_tree().physics_frame
	SaveGame.path = SCRATCH
	SaveGame.persist = true
	SaveGame.clear()

	await _test_no_save()
	await _test_with_save()
	await _test_settings()
	await _test_new_game()
	await _test_ending()
	_test_continue()

	SaveGame.clear()
	SaveGame.persist = false
	SaveGame.path = SaveGame.PATH
	print("sim_title: %s" % ("ALL PASS" if _failures == 0 else "%d FAILED" % _failures))
	get_tree().quit(_failures)


## Make a fresh title or ending card, wait a frame for its deferred focus.
func _card(path: String) -> Node:
	var card: Node = (load(path) as PackedScene).instantiate()
	add_child(card)
	await get_tree().process_frame
	return card


func _focused() -> Control:
	return get_viewport().gui_get_focus_owner()


## No save: New Game and Settings only, New Game has focus.
func _test_no_save() -> void:
	var card: Node = await _card(TITLE)
	_check("no save: no Continue button", card.continue_button == null)
	_check("no save: New Game and Settings are there", card.new_game_button != null and card.settings_button != null)
	_check("no save: New Game has focus", _focused() == card.new_game_button)
	card.queue_free()
	await get_tree().process_frame


## A save at level 3: Continue is the first button and has focus.
func _test_with_save() -> void:
	_make_save(3)
	var card: Node = await _card(TITLE)
	_check("with a save: Continue is shown", card.continue_button != null and card.continue_button.visible)
	_check("with a save: Continue is the top button", card.continue_button != null \
			and card.continue_button.get_index() == 0)
	_check("with a save: Continue has focus", _focused() == card.continue_button)
	card.queue_free()
	await get_tree().process_frame


## Settings hides the buttons and opens the settings screen; Back brings them back.
func _test_settings() -> void:
	var card: Node = await _card(TITLE)
	card.settings_button.pressed.emit()
	_check("Settings opens the settings screen", card._settings.visible and not card._menu_layer.visible)
	card._settings.closed.emit()
	_check("closing settings shows the buttons again", card._menu_layer.visible)
	card._settings.visible = false
	card.queue_free()
	await get_tree().process_frame


## New Game: the save is gone, the story reel starts, the buttons hide.
func _test_new_game() -> void:
	_make_save(2)
	var card: Node = await _card(TITLE)
	card.new_game_button.pressed.emit()
	_check("New Game clears the save", not SaveGame.has_save())
	_check("New Game starts the story reel", card._story_started)
	_check("New Game hides the buttons", not card._menu_layer.visible)
	card.new_game_button.pressed.emit()
	_check("a second press does nothing more", card.get_children().filter(func(n: Node) -> bool: return n is StoryReel).size() == 1)
	card.queue_free()
	await get_tree().process_frame


## The ending card: its button has focus and goes back to the title (GameFlow starts
## the fade to index 0). The auto-return timer is checked by its setting only.
func _test_ending() -> void:
	var card: Node = await _card(ENDING)
	_check("ending: Back to title button has focus", card.title_button != null and _focused() == card.title_button)
	_check("ending: returns by itself after a while", Balance.ENDING_RETURN_S > 5.0)
	card.title_button.pressed.emit()
	_check("ending: the button heads for the title", card._leaving and GameFlow._changing)
	# Let the next check start its own scene change (the sim quits before either lands).
	GameFlow._changing = false


## Continue: the portrait and ledger come back and GameFlow heads for the saved level.
func _test_continue() -> void:
	_make_save(3)
	RunLedger.start_run()
	PortraitState.reset_run()
	var card: Node = (load(TITLE) as PackedScene).instantiate()
	add_child(card)
	card.continue_button.pressed.emit()
	_check("Continue restores the portrait", PortraitState.stage == 3 and PortraitState.cracks_in_stage == 2)
	_check("Continue restores the ledger", RunLedger.events_of("petrify").size() == 1)
	_check("Continue starts the change to the saved level", card._leaving and GameFlow._changing)
	_check("Continue keeps the save (a quit mid-level resumes again)", SaveGame.saved_level() == 3)


## Write a save as if the player had just entered `level` aged to stage 3, 2 cracks,
## with one statue in the ledger.
func _make_save(level: int) -> void:
	RunLedger.start_run()
	PortraitState.reset_run()
	PortraitState.restore(3, 2, 0)
	RunLedger.log_event("petrify", {"enemy_type": "hoplite", "level": 1})
	SaveGame.save_level_start(level)


func _check(what: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1
