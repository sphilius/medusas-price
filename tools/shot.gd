## shot.gd - dev-only: save screenshots for a visual check without playing by hand
## (scene: tools/shot.tscn). It loads level 1, saves one picture of the opening view,
## opens the pause menu and saves another. Needs a real renderer, so not --headless:
##   SHOT_DIR=/some/folder godot --path . res://tools/shot.tscn
## (on a machine with no screen, put xvfb-run in front). Pictures: level.png, pause.png, settings.png.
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
		menu._on_button(PauseMenu.Icon.SETTINGS)
		await get_tree().create_timer(0.3, true).timeout
		await _save(dir.path_join("settings.png"))
	get_tree().paused = false
	get_tree().quit()


## Wait for the frame to be drawn, then write the screen to `path`.
func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
