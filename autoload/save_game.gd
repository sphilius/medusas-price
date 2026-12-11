## save_game.gd (autoload "SaveGame")
## Purpose: save and resume a run, so a phone call or a closed browser tab does not cost
## the whole game. One save slot, user://save.cfg (a ConfigFile; IndexedDB on the web).
##
## What is saved, and when: at the start of each of the four levels (GameFlow calls
## save_level_start), the level number, the portrait as it was on entering (stage,
## cracks, ward rings) and the run ledger (so the vase and the museum still show every
## statue made before the break). Resuming starts that level from its beginning.
## Not saved: progress inside a level. Saving at pools was considered and dropped: a
## pool-time save resumed from the level start would hand back a healed portrait with
## the pool unused, a free heal for quitting.
## Finishing the game (the ending) clears the save. New Game (title screen, step A5)
## clears it too, and Continue there resumes it.
## Like Settings, scenes under res://tools/ never read or write the real file.
extends Node

const PATH: String = "user://save.cfg"
## Bumped when the format changes; a save from another version is ignored.
const VERSION: int = 1

## Where the save lives, and whether it is read and written at all (false in sims).
var path: String = PATH
var persist: bool = true


func _ready() -> void:
	persist = not Settings.is_dev_scene()


## True if there is a run to resume.
func has_save() -> bool:
	return saved_level() >= 1


## The level a resume would start (GameFlow ORDER index 1 to 4), or -1 for none.
func saved_level() -> int:
	var cfg: ConfigFile = _read()
	return int(cfg.get_value("run", "level", -1)) if cfg != null else -1


## Write the slot as the player enters level `index`.
func save_level_start(index: int) -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("meta", "saved_at", Time.get_unix_time_from_system())
	cfg.set_value("run", "level", index)
	cfg.set_value("portrait", "stage", PortraitState.stage)
	cfg.set_value("portrait", "cracks", PortraitState.cracks_in_stage)
	cfg.set_value("portrait", "ward", PortraitState.ward)
	cfg.set_value("run", "ledger", RunLedger.to_json())
	cfg.set_value("run", "elapsed_s", RunLedger.elapsed())
	cfg.save(path)


## Put the saved portrait and ledger back and return the level to start, or -1 if there
## is nothing (usable) to resume. GameFlow.continue_run() calls this, then loads it.
func restore() -> int:
	var cfg: ConfigFile = _read()
	if cfg == null:
		return -1
	var level: int = int(cfg.get_value("run", "level", -1))
	if level < 1 or level > 4:
		return -1
	PortraitState.restore(
			int(cfg.get_value("portrait", "stage", 1)),
			int(cfg.get_value("portrait", "cracks", 0)),
			int(cfg.get_value("portrait", "ward", 0)))
	RunLedger.restore(str(cfg.get_value("run", "ledger", "[]")), float(cfg.get_value("run", "elapsed_s", 0.0)))
	return level


## Forget the saved run.
func clear() -> void:
	if not persist:
		return
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## The save file, or null if there is none or it is from another version.
func _read() -> ConfigFile:
	if not persist or not FileAccess.file_exists(path):
		return null
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK or int(cfg.get_value("meta", "version", 0)) != VERSION:
		return null
	return cfg
