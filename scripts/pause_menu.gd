## pause_menu.gd (built in code by GameFlow; not a scene)
## v2: each round button has its name under it and the legend is built from the live
## key bindings (Controls.key_labels), two rows, each with its action's name.
## Purpose: the pause menu. Esc or P, or the small two-bar button in the top
## right corner (for mouse and touch), pauses a level and shows:
##   - four round buttons, standard symbols: return to the game (the bent arrow of the
##     Enter key), restart this level (circular arrow; the portrait keeps its cracks,
##     so it is no free heal), quit to the title card (an X), music on/off (a note),
##     and in web builds webcam stare mode on/off (a camera; see webcam_stare.gd);
##   - below them, the controls legend: each action's icon over its key-caps (KeyHint).
## Everything is drawn with shapes and icons, no words or numbers (CLAUDE.md HARD RULE).
## The buttons are real Godot Buttons, so mouse, touch, arrow keys + Enter all work.
## It only opens inside the four levels (GameFlow index 1 to 4), never on cards.
class_name PauseMenu
extends CanvasLayer

## What each round button draws (see _draw_icon).
enum Icon { RESUME, RESTART, QUIT, MUSIC, SETTINGS, CAMERA }
## The strings.csv key of the word under each round button.
const ICON_WORDS: Dictionary = {
	Icon.RESUME: "PAUSE_RESUME", Icon.RESTART: "PAUSE_RESTART", Icon.QUIT: "PAUSE_QUIT",
	Icon.MUSIC: "PAUSE_MUSIC", Icon.SETTINGS: "PAUSE_SETTINGS", Icon.CAMERA: "PAUSE_CAMERA",
}
## The legend, in reading order: [icon name ("" = none), input action]. The key-caps come
## from the action's live bindings and the words from ACTION_<ACTION> in strings.csv.
const LEGEND: Array = [
	["left", &"move_left"], ["right", &"move_right"], ["jump", &"jump"], ["", &"run"],
	["whip", &"whip"], ["gaze", &"gaze"], ["", &"aim_up"], ["down", &"move_down"],
]

## Everything shown while paused (hidden otherwise).
var _panel: Control = null
## The buttons and legend, laid out at 1280 x 720 and centred by _fit_to_screen().
var _content: Control = null
## The small always-visible pause button (top right).
var _corner: Button = null
## The round buttons, kept so focus can start on "resume".
var _buttons: Array[Button] = []
## Name of the audio bus the Music autoload plays on (muted by the music button).
const MUSIC_BUS: StringName = &"Music"
## The settings screen (opened by the gear button) and the legend's hints, kept so the
## legend can be rebuilt when a key is rebound.
var _settings: SettingsMenu = null
var _legend: Array[Node] = []


## _ready: build the corner button and the (hidden) menu. process_mode ALWAYS keeps
## this layer working while the rest of the game is paused by get_tree().paused.
func _ready() -> void:
	layer = Balance.HUD_LAYER + 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_corner = _round_button(Balance.PAUSE_CORNER_SIZE, _draw_bars)
	_corner.focus_mode = Control.FOCUS_NONE  # clicking it must not steal the keyboard
	_corner.pressed.connect(toggle)
	add_child(_corner)
	_build_panel()
	_panel.visible = false
	_settings = SettingsMenu.new()
	add_child(_settings)
	_settings.closed.connect(_on_settings_closed)
	Settings.changed.connect(func() -> void: _build_legend(ScreenFit.BASE_SIZE))
	# v2 phone layout (step A6): place the corner button and centre the menu for this
	# screen now, and again whenever ScreenFit says the screen changed (signal).
	_fit_to_screen()
	ScreenFit.changed.connect(_fit_to_screen)
	_refresh_corner()
	Events.level_started.connect(func(_i: int) -> void: _refresh_corner())


## The dim backdrop, the round buttons and the controls legend. The backdrop covers
## the whole screen; the buttons and legend are laid out on the 1280 x 720 design
## screen inside `_content`, which _fit_to_screen() centres on wider screens.
func _build_panel() -> void:
	var screen: Vector2 = ScreenFit.BASE_SIZE
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	var dim := ColorRect.new()
	dim.color = Color(Balance.COLOR_BLACK, Balance.PAUSE_DIM)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(dim)
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE  # only its buttons take clicks
	_panel.add_child(_content)
	var size: float = Balance.PAUSE_BUTTON_SIZE
	var gap: float = size * 0.5
	var icons: Array[Icon] = [Icon.RESUME, Icon.RESTART, Icon.QUIT, Icon.MUSIC, Icon.SETTINGS]
	var webcam: WebcamStare = _webcam()
	if webcam != null and webcam.is_ready():
		icons.append(Icon.CAMERA)
		# Redraw the camera button whenever the mode changes (loading, on, failed).
		webcam.state_changed.connect(func(_s: StringName) -> void: _buttons[icons.size() - 1].queue_redraw())
	var left: float = screen.x * 0.5 - (icons.size() * size + (icons.size() - 1) * gap) * 0.5
	for i in icons.size():
		var b := _round_button(size, _draw_icon.bind(icons[i]))
		b.position = Vector2(left + i * (size + gap), screen.y * Balance.PAUSE_BUTTONS_Y)
		b.pressed.connect(_on_button.bind(icons[i]))
		_content.add_child(b)
		_buttons.append(b)
		# The button's name, centred under it (a box as wide as the button plus its gap).
		var word: Label = UiText.label(ICON_WORDS[icons[i]], Balance.PAUSE_LABEL_SIZE)
		word.position = b.position + Vector2(-gap * 0.5, size + 6.0)
		word.size = Vector2(size + gap, Balance.PAUSE_LABEL_SIZE + 8.0)
		_content.add_child(word)
	# Focus neighbours: left/right arrows (ui_left / ui_right) move between buttons.
	for i in _buttons.size():
		_buttons[i].focus_neighbor_left = _buttons[(i - 1 + _buttons.size()) % _buttons.size()].get_path()
		_buttons[i].focus_neighbor_right = _buttons[(i + 1) % _buttons.size()].get_path()
	_build_legend(screen)


## v2 step A6: the corner button sits in the real top-right corner (inside the safe
## area on a phone with a notch), and the menu is centred on screens wider than 16:9.
func _fit_to_screen() -> void:
	var right_edge: float = ScreenFit.size().x - ScreenFit.safe_margins().y
	_corner.position = Vector2(right_edge - Balance.PAUSE_CORNER_SIZE - Balance.PAUSE_CORNER_MARGIN, Balance.PAUSE_CORNER_MARGIN)
	_content.position = Vector2(ScreenFit.extra_width() * 0.5, 0.0)


## The controls legend: one KeyHint (icon over key-caps) per action, in a row. Its
## `actions` list is left empty so the hints never fade out here.
func _build_legend(screen: Vector2) -> void:
	for old: Node in _legend:
		old.queue_free()
	_legend.clear()
	var per_row: int = Balance.PAUSE_LEGEND_PER_ROW
	var step: float = screen.x * Balance.PAUSE_LEGEND_STEP
	var left: float = screen.x * 0.5 - step * (per_row - 1) * 0.5
	for i in LEGEND.size():
		var action: StringName = LEGEND[i][1]
		var hint: KeyHint = load("res://scenes/ui/key_hint.tscn").instantiate()
		hint.icon_name = LEGEND[i][0]
		hint.keys.assign(Controls.key_labels(action))
		hint.label_key = "ACTION_" + String(action).to_upper()
		@warning_ignore("integer_division")
		var row: int = i / per_row
		hint.position = Vector2(left + (i % per_row) * step,
				screen.y * (Balance.PAUSE_LEGEND_Y + row * Balance.PAUSE_LEGEND_ROW_GAP))
		hint.scale = Vector2.ONE * Balance.PAUSE_LEGEND_SCALE
		_content.add_child(hint)
		_legend.append(hint)


## A flat round Button of `size` px whose picture is drawn by `painter` (a Callable
## hooked to the button's `draw` signal). Styles: dark disc, gold ring on hover/focus.
func _round_button(size: float, painter: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(size, size)
	b.size = Vector2(size, size)
	for style_name: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(Balance.COLOR_BLACK, 0.85)
		box.set_corner_radius_all(int(size * 0.5))
		box.set_border_width_all(3)
		box.border_color = Balance.COLOR_GOLD if style_name in ["hover", "focus", "pressed"] else Balance.COLOR_MARBLE
		if style_name == "focus":
			box.draw_center = false  # focus is drawn on top of normal/hover: ring only
		b.add_theme_stylebox_override(style_name, box)
	b.draw.connect(func() -> void: painter.call(b))
	return b


## The window or tab lost focus, or the app went to the background (a phone call, the
## home button, another tab): open the menu so the game waits for the player.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		pause_for_focus_loss()


## Open the menu unless it (or the settings screen) is already up, or we are not in a level.
func pause_for_focus_loss() -> void:
	if _panel == null or _panel.visible or (_settings != null and _settings.visible):
		return
	if _can_open():
		toggle()


## Esc or P toggles the menu (Esc is Godot's built-in "ui_cancel" action).
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pause_key: bool = key != null and key.pressed and not key.echo and key.physical_keycode == KEY_P
	if event.is_action_pressed(&"ui_cancel") or pause_key:
		toggle()
		get_viewport().set_input_as_handled()


## Open or close. Opening is only allowed inside a level and not mid-transition.
func toggle() -> void:
	if _settings != null and _settings.visible:
		return  # the settings screen handles Esc itself (back to this menu)
	if _panel.visible:
		_close()
	elif _can_open():
		_panel.visible = true
		get_tree().paused = true
		_buttons[0].grab_focus()
		Fx.play(&"shard", 0.7)


## Hide the menu and let the game run again (get_tree().paused = false).
func _close() -> void:
	_panel.visible = false
	get_tree().paused = false


## True inside the four levels while no scene change is running.
func _can_open() -> bool:
	return GameFlow.current_index >= 1 and GameFlow.current_index <= 4 and not GameFlow._changing


## The corner button shows only where the menu can open.
func _refresh_corner() -> void:
	_corner.visible = GameFlow.current_index >= 1 and GameFlow.current_index <= 4


## A round button was pressed.
func _on_button(icon: Icon) -> void:
	match icon:
		Icon.RESUME:
			_close()
		Icon.RESTART:
			_close()
			GameFlow.go_to(GameFlow.current_index)
		Icon.QUIT:
			_close()
			GameFlow.go_to(0)  # back to the title card (a new run starts from there)
		Icon.MUSIC:
			var bus: int = AudioServer.get_bus_index(MUSIC_BUS)
			if bus >= 0:
				AudioServer.set_bus_mute(bus, not AudioServer.is_bus_mute(bus))
			_buttons[3].queue_redraw()
		Icon.SETTINGS:
			_panel.visible = false
			_settings.open()
		Icon.CAMERA:
			var webcam: WebcamStare = _webcam()
			if webcam != null:
				webcam.toggle()


## Back from the settings screen: show this menu again, focus on the gear.
func _on_settings_closed() -> void:
	_panel.visible = true
	_buttons[Icon.SETTINGS].grab_focus()


## The webcam stare node GameFlow adds (null if missing).
func _webcam() -> WebcamStare:
	return get_tree().get_first_node_in_group(&"webcam") as WebcamStare


# ---------------------------------------------------------------------------
# Icon drawing (in the button's own coordinates; called through its `draw` signal)
# ---------------------------------------------------------------------------

## Two upright bars: the universal pause sign.
func _draw_bars(b: Button) -> void:
	var s: float = b.size.x
	var w: float = s * 0.14
	var h: float = s * 0.44
	for x: float in [s * 0.36, s * 0.64]:
		b.draw_rect(Rect2(x - w * 0.5, (s - h) * 0.5, w, h), Balance.COLOR_MARBLE)


## The picture for each round menu button, in marble.
func _draw_icon(b: Button, icon: Icon) -> void:
	var s: float = b.size.x
	var c := Vector2(s, s) * 0.5
	var col: Color = Balance.COLOR_MARBLE
	match icon:
		Icon.RESUME:
			# The Enter key's return arrow: down from the top right, then left, with
			# an arrowhead pointing left.
			var w: float = s * 0.07
			var corner: Vector2 = c + Vector2(s * 0.2, s * 0.08)
			b.draw_line(c + Vector2(s * 0.2, -s * 0.22), corner, col, w)
			b.draw_line(corner + Vector2(w * 0.5, 0.0), c + Vector2(-s * 0.12, s * 0.08), col, w)
			var tip: Vector2 = c + Vector2(-s * 0.24, s * 0.08)
			b.draw_colored_polygon(PackedVector2Array([
				tip, tip + Vector2(s * 0.14, -s * 0.12), tip + Vector2(s * 0.14, s * 0.12)]), col)
		Icon.QUIT:
			# An X: two crossing bars.
			var r: float = s * 0.2
			b.draw_line(c + Vector2(-r, -r), c + Vector2(r, r), col, s * 0.08)
			b.draw_line(c + Vector2(r, -r), c + Vector2(-r, r), col, s * 0.08)
		Icon.RESTART:
			# Three quarters of a circle with an arrowhead at its open end.
			var r: float = s * 0.22
			b.draw_arc(c, r, deg_to_rad(-60.0), deg_to_rad(230.0), 32, col, s * 0.07, true)
			var tip: Vector2 = c + Vector2.from_angle(deg_to_rad(-60.0)) * r
			b.draw_colored_polygon(PackedVector2Array([
				tip + Vector2(-s * 0.11, -s * 0.04), tip + Vector2(s * 0.06, -s * 0.1), tip + Vector2(s * 0.04, s * 0.09)]), col)
		Icon.MUSIC:
			# A quaver: round head, stem, flag. Muted: a gold slash across it.
			var head: Vector2 = c + Vector2(-s * 0.08, s * 0.14)
			b.draw_circle(head, s * 0.09, col)
			var top: Vector2 = head + Vector2(s * 0.08, -s * 0.38)
			b.draw_line(head + Vector2(s * 0.08, 0.0), top, col, s * 0.05)
			b.draw_line(top, top + Vector2(s * 0.14, s * 0.12), col, s * 0.05)
			var bus: int = AudioServer.get_bus_index(MUSIC_BUS)
			if bus >= 0 and AudioServer.is_bus_mute(bus):
				b.draw_line(c + Vector2(-s * 0.26, -s * 0.26), c + Vector2(s * 0.26, s * 0.26), Balance.COLOR_GOLD, s * 0.07)
		Icon.SETTINGS:
			# A gear: eight teeth around a wheel, with a hole in the middle.
			var r_in: float = s * 0.18
			var r_out: float = s * 0.27
			b.draw_circle(c, r_in, col)
			for i in 8:
				var dir: Vector2 = Vector2.from_angle(TAU * i / 8.0)
				var side: Vector2 = dir.orthogonal() * s * 0.05
				b.draw_colored_polygon(PackedVector2Array([
					c + dir * r_in * 0.9 - side, c + dir * r_out - side * 0.8,
					c + dir * r_out + side * 0.8, c + dir * r_in * 0.9 + side]), col)
			b.draw_circle(c, s * 0.075, Balance.COLOR_BLACK)
		Icon.CAMERA:
			# A camera: body, viewfinder bump, round lens. Off or failed: a gold slash.
			# Loading: a gold lens ring. On: a gold ring with a gold eye in the lens.
			var webcam: WebcamStare = _webcam()
			var mode: StringName = webcam.state if webcam != null else &"off"
			var lit: bool = mode == &"on" or mode == &"loading"
			b.draw_rect(Rect2(c + Vector2(-s * 0.26, -s * 0.15), Vector2(s * 0.52, s * 0.34)), col, false, s * 0.05)
			b.draw_rect(Rect2(c + Vector2(-s * 0.08, -s * 0.22), Vector2(s * 0.16, s * 0.07)), col)
			var lens: Vector2 = c + Vector2(0.0, s * 0.02)
			b.draw_arc(lens, s * 0.1, 0.0, TAU, 24, Balance.COLOR_GOLD if lit else col, s * 0.04, true)
			if mode == &"on":
				b.draw_circle(lens, s * 0.05, Balance.COLOR_GOLD)
			if not lit:
				b.draw_line(c + Vector2(-s * 0.26, -s * 0.26), c + Vector2(s * 0.26, s * 0.26), Balance.COLOR_GOLD, s * 0.07)
