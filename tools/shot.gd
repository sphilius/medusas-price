## shot.gd - dev-only: save screenshots for a visual check without playing by hand
## (scene: tools/shot.tscn). It loads level 1, saves one picture of the opening view,
## opens the pause menu and saves another. Needs a real renderer, so not --headless:
##   SHOT_DIR=/some/folder godot --path . res://tools/shot.tscn
## (on a machine with no screen, put xvfb-run in front). Pictures: level.png, pause.png.
extends Node


func _ready() -> void:
	var dir: String = OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = OS.get_user_data_dir()
	var level: Node = load(GameFlow.ORDER[1]).instantiate()
	add_child(level)
	GameFlow._begin_level(1)  # so the pause menu agrees we are in a level
	await get_tree().create_timer(2.0).timeout
	await _save(dir.path_join("level.png"))
	var menu: PauseMenu = null
	for child: Node in GameFlow.get_children():
		if child is PauseMenu:
			menu = child
	if menu != null:
		menu.toggle()
		await get_tree().create_timer(0.3, true).timeout
		await _save(dir.path_join("pause.png"))
	get_tree().paused = false
	get_tree().quit()


## Wait for the frame to be drawn, then write the screen to `path`.
func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
