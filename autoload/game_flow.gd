## game_flow.gd (autoload "GameFlow")
## Purpose: the order of the game and the way between its parts. When Medusa reaches
## a level's exit (Events.level_exit_reached) it fades to black, loads the next scene
## in ORDER, and fades back in. It logs "level_start" and "level_end" (with the seconds
## spent) to RunLedger, and calls RunLedger.start_run() when the intro begins.
## Dev only: in debug builds the number keys 1 to 5 jump straight to a level. In a
## release build that code is switched off (see _ready).
## A scene that is not in ORDER (like the test room) can still be played on its own;
## the flow just stays idle until you reach a scene that is in the list.
extends Node

## The game, in order. The position in this list is the level number RunLedger uses
## (intro 0, temple 1, cliffs 2, cave 3, boss 4, vase 5, museum 6, ending 7).
const ORDER: Array[String] = [
	"res://scenes/flow/intro.tscn",
	"res://scenes/levels/level_1_temple.tscn",
	"res://scenes/levels/level_2_cliffs.tscn",
	"res://scenes/levels/level_3_cave.tscn",
	"res://scenes/levels/boss.tscn",
	"res://scenes/flow/vase.tscn",
	"res://scenes/flow/museum.tscn",
	"res://scenes/flow/ending.tscn",
]
## Names for the ledger (same order as ORDER).
const NAMES: Array[String] = ["intro", "level_1_temple", "level_2_cliffs", "level_3_cave", "boss", "vase", "museum", "ending"]

## ORDER indexes: the four playable levels, and the ending (which clears the save).
const FIRST_LEVEL: int = 1
const LAST_LEVEL: int = 4
const ENDING: int = 7

## Index in ORDER of the scene we are in, or -1 for a scene that is not in the list.
var current_index: int = -1

## Ticks (ms) when the current scene started, for the time spent in it.
var _level_start_ms: int = 0
## True while a fade and scene change is running, so a second request is ignored.
var _changing: bool = false
## The black screen drawn over everything, above the HUD.
var _fade: ColorRect


func _ready() -> void:
	# Always run: the fade must keep going even if the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 200
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Balance.COLOR_BLACK
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	# The wordless pause menu (Esc / P / corner button) lives here so it survives scene
	# changes; it only opens inside the levels.
	add_child(WebcamStare.new())  # webcam stare mode's link to the page (web only, opt-in)
	add_child(PauseMenu.new())
	# A signal is "something happened" announced on the Events bus; connect() makes
	# next_level run every time it is emitted, so no script has to poll for the exit.
	Events.level_exit_reached.connect(next_level)
	# Debug-only level skip. Release builds never listen for the number keys.
	set_process_unhandled_input(OS.is_debug_build())
	# Debug-only performance log: frames per second to the browser console once a
	# second (never on screen). Release builds skip _process entirely.
	set_process(OS.is_debug_build())
	# The first scene is loaded after the autoloads, so look at it next frame.
	_adopt_current_scene.call_deferred()


## Seconds since the last FPS log line (debug builds only).
var _fps_clock: float = 0.0


## Debug builds: print the frame rate, the scene and the music track (with how far into
## it the music is, in seconds) once a second. Console only, never on screen.
func _process(delta: float) -> void:
	_fps_clock += delta
	if _fps_clock >= 1.0:
		_fps_clock = 0.0
		var track: AudioStreamPlayer = Music.current()
		var music: String = "none"
		if track != null and track.playing:
			music = "%s %.0fs" % [track.stream.resource_path.get_file(), track.get_playback_position()]
		print("fps %d scene %d music %s" % [Engine.get_frames_per_second(), current_index, music])


## Go to the next scene in ORDER (after the last one, back to the intro).
func next_level() -> void:
	if current_index < 0:
		return  # not in the flow (test room): nothing comes next
	go_to((current_index + 1) % ORDER.size())


## Fade out, load ORDER[index], fade in. Missing scenes are skipped silently (no popups).
func go_to(index: int) -> void:
	if _changing or index < 0 or index >= ORDER.size():
		return
	if not ResourceLoader.exists(ORDER[index]):
		return
	_changing = true
	_log_level_end()
	# A Tween animates a property over time (here the black screen's alpha 0 -> 1).
	# `await` pauses THIS function until the signal fires, while the game keeps running;
	# that is how the code waits for the fade without freezing anything.
	var out: Tween = create_tween()
	out.tween_property(_fade, "modulate:a", 1.0, Balance.FADE_OUT_S)
	await out.finished
	# Between levels: a short wordless story reel (3 painted panels) if its art exists,
	# else the next level's painting rises out of the dark and drifts, then sinks back.
	if Balance.TRANSITION_STORIES.has(index) and StoryReel.has_any(Balance.TRANSITION_STORIES[index]):
		await _transition_reel(Balance.TRANSITION_STORIES[index])
	elif Balance.TRANSITION_PANELS.has(index):
		await _transition_panel(Balance.TRANSITION_PANELS[index])
	get_tree().change_scene_to_file(ORDER[index])
	# The new scene is in the tree a frame later.
	await get_tree().process_frame
	await get_tree().process_frame
	_begin_level(index)
	var back: Tween = create_tween()
	back.tween_property(_fade, "modulate:a", 0.0, Balance.FADE_IN_S)
	await back.finished
	_changing = false


## Play a StoryReel of `beats` (no portrait beat) and wait for its `finished` signal.
## The player can skip it with jump, whip or gaze after STORY_SKIP_AFTER seconds.
func _transition_reel(beats: Array) -> void:
	var reel := StoryReel.new()
	reel.panels = beats
	reel.show_portrait = false
	add_child(reel)
	# Above the black fade screen (layer 200), which is fully up during a transition;
	# set AFTER add_child because the reel's _ready sets its own (title-card) layer.
	reel.layer = 201
	await reel.finished
	reel.queue_free()


## Show one painting over the black fade: fade up, slow push-in, fade down. `await`
## on the tween's `finished` signal waits for it without freezing the game.
func _transition_panel(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var panel := TextureRect.new()
	panel.texture = load(path)
	panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	panel.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	panel.size = get_viewport().get_visible_rect().size
	panel.pivot_offset = panel.size * 0.5
	panel.modulate.a = 0.0
	_fade.get_parent().add_child(panel)  # on the fade's layer, above the black
	var drift := create_tween()
	drift.tween_property(panel, "scale", Vector2.ONE * Balance.TRANSITION_ZOOM, Balance.TRANSITION_S)
	var show := create_tween()
	show.tween_property(panel, "modulate:a", 1.0, Balance.STORY_FADE_S)
	show.tween_interval(Balance.TRANSITION_S - Balance.STORY_FADE_S * 2.0)
	show.tween_property(panel, "modulate:a", 0.0, Balance.STORY_FADE_S)
	await show.finished
	panel.queue_free()


## Debug builds: keys 1 to 5 jump to the temple, cliffs, cave, boss and run vase.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var slot: int = key.keycode - KEY_1  # KEY_1 gives 0 ... KEY_5 gives 4
	if slot >= 0 and slot < 5:
		go_to(slot + 1)  # +1 skips the intro at index 0


## Work out which ORDER entry the starting scene is (F5, or F6 on a level).
func _adopt_current_scene() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var index: int = ORDER.find(scene.scene_file_path)
	if index >= 0:
		_begin_level(index)


## A scene in ORDER is now showing: remember it and log it.
func _begin_level(index: int) -> void:
	current_index = index
	Events.level_started.emit(index)
	_level_start_ms = Time.get_ticks_msec()
	if index == 0:
		RunLedger.start_run()  # a new run begins at the intro
		PortraitState.reset_run()  # (v1 never did, so a second run started aged)
	RunLedger.set_level(index)
	RunLedger.log_event("level_start", {"level": index, "name": NAMES[index]})
	if index >= FIRST_LEVEL and index <= LAST_LEVEL:
		SaveGame.save_level_start(index)  # resume point: the start of this level
	elif index == ENDING:
		SaveGame.clear()  # the run is over: nothing left to resume


## Resume the saved run: restore the portrait and ledger, then go to the saved level.
## Returns false (and does nothing) if there is no save. The title screen calls it.
func continue_run() -> bool:
	var index: int = SaveGame.restore()
	if index < FIRST_LEVEL:
		return false
	current_index = -1  # leaving the title: no level_end entry for it in the restored ledger
	go_to(index)
	return true


## Write a "level_end" event with how many seconds we spent in this scene. Called just
## before leaving it. Does nothing outside the flow (current_index is -1), so the test
## room never writes half-empty events.
func _log_level_end() -> void:
	if current_index < 0:
		return
	var seconds: float = (Time.get_ticks_msec() - _level_start_ms) / 1000.0
	RunLedger.log_event("level_end", {"level": current_index, "name": NAMES[current_index], "seconds": seconds})
