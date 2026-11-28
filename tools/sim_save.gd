## sim_save.gd - dev-only headless check (scene: tools/sim_save.tscn).
## Step A4, save and resume: a save written at a level start brings back the level, the
## portrait and the run ledger; the ending clears it; a save from another version or a
## broken file is ignored; a new run resets the portrait; losing focus opens the pause
## menu. Uses a scratch file, never the player's real save.
extends Node

const SCRATCH: String = "user://sim_save_scratch.cfg"

var _failures: int = 0


func _ready() -> void:
	await get_tree().physics_frame
	_check("sims do not touch the real save", not SaveGame.persist and not SaveGame.has_save())
	SaveGame.path = SCRATCH
	SaveGame.persist = true
	SaveGame.clear()

	_test_round_trip()
	_test_bad_files()
	_test_flow_hooks()
	await _test_focus_pause()

	SaveGame.clear()
	SaveGame.persist = false
	SaveGame.path = SaveGame.PATH
	print("sim_save: %s" % ("ALL PASS" if _failures == 0 else "%d FAILED" % _failures))
	get_tree().quit(_failures)


## Save on entering level 3 aged to stage 3 with 2 cracks and a ward ring, wipe it all,
## restore: everything comes back, and the ledger clock carries on from where it was.
func _test_round_trip() -> void:
	RunLedger.start_run()
	PortraitState.reset_run()
	PortraitState.restore(3, 2, 1)
	RunLedger.log_event("petrify", {"enemy_type": "hoplite", "level": 1})
	RunLedger.log_event("petrify", {"enemy_type": "archer", "level": 2})
	SaveGame.save_level_start(3)
	_check("a save exists for level 3", SaveGame.has_save() and SaveGame.saved_level() == 3)
	RunLedger.start_run()
	PortraitState.reset_run()
	_check("wiped: fresh portrait and an empty ledger", PortraitState.stage == 1 \
			and RunLedger.events_of("petrify").is_empty())
	_check("restore returns level 3", SaveGame.restore() == 3)
	_check("the portrait comes back (stage 3, 2 cracks, 1 ward ring)", PortraitState.stage == 3 \
			and PortraitState.cracks_in_stage == 2 and PortraitState.ward == 1)
	_check("the ledger comes back (both statues)", RunLedger.events_of("petrify").size() == 2)
	RunLedger.log_event("petrify", {"enemy_type": "hoplite", "level": 3})
	var events: Array = JSON.parse_string(RunLedger.to_json())
	_check("new events follow the old ones in time", events.size() == 3 \
			and float(events[2]["t"]) >= float(events[1]["t"]))


## Out-of-range values are clamped; another version or a broken file is no save at all.
func _test_bad_files() -> void:
	PortraitState.restore(99, 99, 99)
	_check("restore clamps to valid values", PortraitState.stage == Balance.PORTRAIT_STAGE_COUNT \
			and PortraitState.cracks_in_stage < PortraitState.threshold(PortraitState.stage) \
			and PortraitState.ward <= Balance.SHARD_WARD_MAX)
	PortraitState.reset_run()
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SaveGame.VERSION + 1)
	cfg.set_value("run", "level", 2)
	cfg.save(SCRATCH)
	_check("a save from another version is ignored", not SaveGame.has_save() and SaveGame.restore() == -1)
	var file := FileAccess.open(SCRATCH, FileAccess.WRITE)
	file.store_string("this is not a config file [[[")
	file.close()
	_check("a broken file is ignored", not SaveGame.has_save() and SaveGame.restore() == -1)
	SaveGame.clear()
	_check("clear removes the file", not FileAccess.file_exists(SCRATCH))


## GameFlow saves on entering a level, clears at the ending, and a new run (the intro)
## resets the portrait. _begin_level is what GameFlow runs once a scene has loaded.
func _test_flow_hooks() -> void:
	PortraitState.restore(2, 1, 0)
	GameFlow._begin_level(2)
	_check("entering level 2 saves it", SaveGame.saved_level() == 2)
	GameFlow._begin_level(5)
	_check("the vase and museum keep the save", SaveGame.saved_level() == 2)
	GameFlow._begin_level(GameFlow.ENDING)
	_check("the ending clears the save", not SaveGame.has_save())
	PortraitState.restore(4, 1, 0)
	GameFlow._begin_level(0)
	_check("a new run starts with a fresh portrait", PortraitState.stage == 1 \
			and PortraitState.cracks_in_stage == 0)
	_check("the intro does not save", not SaveGame.has_save())
	GameFlow.current_index = -1


## Inside a level, losing focus opens the pause menu (and pauses the game); outside the
## levels it does nothing.
func _test_focus_pause() -> void:
	var menu: PauseMenu = null
	for child: Node in GameFlow.get_children():
		if child is PauseMenu:
			menu = child
	_check("the pause menu exists", menu != null)
	if menu == null:
		return
	GameFlow.current_index = 0
	menu.pause_for_focus_loss()
	_check("on the title, losing focus does not pause", not get_tree().paused)
	GameFlow.current_index = 1
	menu.pause_for_focus_loss()
	await get_tree().process_frame
	_check("in a level, losing focus opens the menu and pauses", menu._panel.visible and get_tree().paused)
	menu.pause_for_focus_loss()
	_check("a second focus loss leaves it open", menu._panel.visible and get_tree().paused)
	menu.toggle()
	_check("resume closes it", not menu._panel.visible and not get_tree().paused)
	GameFlow.current_index = -1


func _check(what: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1
