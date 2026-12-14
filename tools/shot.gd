## shot.gd - dev-only: save screenshots for a visual check without playing by hand
## (scene: tools/shot.tscn). It loads level 1, saves one picture of the opening view,
## opens the pause menu and saves another. Needs a real renderer, so not --headless:
##   SHOT_DIR=/some/folder godot --path . res://tools/shot.tscn
## (on a machine with no screen, put xvfb-run in front). Pictures: title.png (no save),
## title_continue.png (with a save, from a scratch file), ending.png, level.png,
## pause.png, settings.png.
## Phone layout (step A6): pass a window size with --resolution (1560x720 is a 19.5:9
## phone, 960x720 a 4:3 tablet), and set SHOT_TOUCH=1 to show the touch buttons and
## lay the screen out as a phone-sized one (bigger buttons, camera moved in).
## Step B (fair fight): set SHOT_SPOTS=1 to also save checkpoint.png (a lit brazier),
## archer.png (an archer mid-draw with his growing glint) and gate.png (the statue gate
## at the end of level 1, shut: she stands off its plate), by moving Medusa to each spot.
## To try a lettering font without installing it, also set SHOT_FONT to a .ttf or .otf
## file anywhere on disk: the pictures are drawn with it instead of UiText's font.
extends Node


func _ready() -> void:
	var dir: String = OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = OS.get_user_data_dir()
	var font_path: String = OS.get_environment("SHOT_FONT")
	if font_path != "":
		var trial := FontFile.new()
		if trial.load_dynamic_font(font_path) == OK:
			UiText._font = trial
			UiText._body_font = trial
			# Labels made before this line (the pause menu's) took the old font: swap it.
			for node: Node in GameFlow.find_children("*", "Label", true, false):
				(node as Label).add_theme_font_override(&"font", trial)
	var touch: bool = OS.get_environment("SHOT_TOUCH") == "1"
	if touch:
		ScreenFit.force_small = 1  # before the level is made, so its camera zooms in
	await _shoot_cards(dir)
	var level: Node = load(GameFlow.ORDER[1]).instantiate()
	add_child(level)
	GameFlow._begin_level(1)  # so the pause menu agrees we are in a level
	if touch:
		for controls: Node in get_tree().get_nodes_in_group(&"touch_controls"):
			controls.set_touch_active(true)
			controls.layout()
	await get_tree().create_timer(2.0).timeout
	await _save(dir.path_join("level.png"))
	if OS.get_environment("SHOT_SPOTS") == "1":
		await _shoot_spots(level, dir)
	var menu: PauseMenu = null
	for child: Node in GameFlow.get_children():
		if child is PauseMenu:
			menu = child
	if menu != null:
		menu.toggle()
		await get_tree().create_timer(0.3, true).timeout
		await _save(dir.path_join("pause.png"))
		menu._on_button(PauseMenu.Icon.SETTINGS)
		await get_tree().create_timer(0.3, true).timeout
		await _save(dir.path_join("settings.png"))
	get_tree().paused = false
	get_tree().quit()


## Step B pictures: move Medusa to a spot in level 1, wait for the camera, save.
## Tile x positions come from tools/build_levels.gd (1 tile = 32 px).
func _shoot_spots(level: Node, dir: String) -> void:
	var player: Node2D = get_tree().get_first_node_in_group(&"player")
	var cp: Checkpoint = level.get_node("CheckpointGap")
	cp.light()
	var spots: Array = [
		["checkpoint.png", Vector2(76 * 32, 15 * 32 - 40), 1.5],
		["archer.png", Vector2(149 * 32, 15 * 32 - 40), 0.75],
		["gate.png", Vector2(196 * 32, 10 * 32 - 40), 1.5],
	]
	for spot: Array in spots:
		player.global_position = spot[1]
		await get_tree().create_timer(spot[2]).timeout
		await _save(dir.path_join(spot[0]))


## The title card without and with a save (a scratch save, never the player's real one),
## then the ending card. Each card is shown for a moment, saved and removed.
func _shoot_cards(dir: String) -> void:
	SaveGame.path = "user://shot_scratch.cfg"
	SaveGame.persist = true
	SaveGame.clear()
	await _shoot_card(GameFlow.ORDER[0], dir.path_join("title.png"))
	SaveGame.save_level_start(2)
	await _shoot_card(GameFlow.ORDER[0], dir.path_join("title_continue.png"))
	SaveGame.clear()
	SaveGame.persist = false
	SaveGame.path = SaveGame.PATH
	await _shoot_card(GameFlow.ORDER[GameFlow.ENDING], dir.path_join("ending.png"))


func _shoot_card(scene: String, path: String) -> void:
	var card: Node = load(scene).instantiate()
	add_child(card)
	await get_tree().create_timer(0.3).timeout
	await _save(path)
	card.queue_free()
	await get_tree().process_frame


## Wait for the frame to be drawn, then write the screen to `path`.
func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
