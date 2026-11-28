## settings_menu.gd (built in code by PauseMenu; not a scene)
## Purpose: the settings screen, opened from the pause menu's gear button.
##   - Gaze: hold, or tap to toggle (Settings.gaze_toggle).
##   - Music and Effects volume sliders.
##   - Keys: two keyboard keys per action. Select one, then press the new key; Esc
##     cancels. A key already in use swaps places with the old one. Hidden while the
##     touch buttons are in use, since a phone has no keyboard to rebind.
##   - Reset keys, Back (Esc also goes back).
## Changes take effect at once and Settings saves them shortly after. Every word comes
## from strings.csv; short words in the lettering font, key names and notes in the
## reading font (UiText).
class_name SettingsMenu
extends CanvasLayer

## Fired when the screen closes (PauseMenu shows itself again).
signal closed

var _panel: PanelContainer = null
var _gaze_button: Button = null
var _music: HSlider = null
var _sfx: HSlider = null
var _keys_section: VBoxContainer = null
## "action/slot" -> the Button showing that key.
var _key_buttons: Dictionary = {}
var _status: Label = null
## [action, slot] while waiting for the player to press a key, else empty.
var _capturing: Array = []
## Ticks (ms) of the last sample sound played while the effects slider moves.
var _last_sample_ms: int = 0
## True while _refresh() sets the sliders, so their value_changed does not save.
var _refreshing: bool = false


func _ready() -> void:
	layer = Balance.HUD_LAYER + 21  # above the pause menu
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false
	Settings.changed.connect(_refresh)


## Show the screen with the current settings, focus on its first control.
func open() -> void:
	_capturing = []
	_status.text = ""
	_keys_section.visible = not _touch_active()
	_refresh()
	visible = true
	_recenter.call_deferred()
	_gaze_button.grab_focus()


## Hide the screen, write the file now, and tell PauseMenu.
func close() -> void:
	_capturing = []
	visible = false
	Settings.save_now()
	closed.emit()


## Esc goes back (or cancels a key capture); while capturing, the next key pressed is
## the new binding. _input runs before the buttons see the event, so a captured Space or
## Enter does not also press the focused button.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if not _capturing.is_empty():
		var key := event as InputEventKey
		if key == null or not key.pressed or key.echo:
			return
		get_viewport().set_input_as_handled()
		var code: int = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		var action: StringName = _capturing[0]
		var slot: int = _capturing[1]
		_capturing = []
		if code == KEY_ESCAPE:
			_status.text = ""
			_refresh()
			return
		var result: StringName = Settings.set_binding(action, slot, code)
		if result == &"reserved":
			_status.text = tr("SETTINGS_KEY_RESERVED")
		elif result != &"":
			_status.text = tr("SETTINGS_KEY_ONLY").format({"action": tr("ACTION_" + String(result).to_upper())})
		else:
			_status.text = ""
		_refresh()
		_key_buttons["%s/%d" % [action, slot]].grab_focus()
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# ---------------------------------------------------------------------------
# Building the screen
# ---------------------------------------------------------------------------

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(Balance.COLOR_BLACK, Balance.PAUSE_DIM)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override(&"panel", _box(Color(Balance.COLOR_BLACK, 0.94), Balance.COLOR_MARBLE, 2, 10, Balance.SETTINGS_PANEL_MARGIN))
	root.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", Balance.SETTINGS_ROW_GAP)
	_panel.add_child(column)

	column.add_child(UiText.label("SETTINGS_TITLE", Balance.SETTINGS_TITLE_SIZE))

	_gaze_button = _button("", Balance.SETTINGS_CONTROL_W)
	_gaze_button.pressed.connect(func() -> void: Settings.set_gaze_toggle(not Settings.gaze_toggle))
	column.add_child(_row("SETTINGS_GAZE", _gaze_button))

	_music = _slider()
	_music.value_changed.connect(func(v: float) -> void:
		if not _refreshing:
			Settings.set_music_volume(v))
	column.add_child(_row("SETTINGS_MUSIC", _music))

	_sfx = _slider()
	_sfx.value_changed.connect(_on_sfx_changed)
	column.add_child(_row("SETTINGS_EFFECTS", _sfx))

	_keys_section = VBoxContainer.new()
	_keys_section.add_theme_constant_override(&"separation", Balance.SETTINGS_ROW_GAP)
	column.add_child(_keys_section)
	_keys_section.add_child(UiText.label("SETTINGS_KEYS", Balance.SETTINGS_LABEL_SIZE))
	# Two actions per line: name, main key, alternate key, then the same again.
	var grid := GridContainer.new()
	grid.columns = 2 * (1 + Settings.SLOTS)
	grid.add_theme_constant_override(&"h_separation", Balance.SETTINGS_ROW_GAP)
	grid.add_theme_constant_override(&"v_separation", Balance.SETTINGS_ROW_GAP)
	_keys_section.add_child(grid)
	for action: StringName in Settings.REBINDABLE:
		var name_label: Label = UiText.label("ACTION_" + String(action).to_upper(), Balance.SETTINGS_KEY_SIZE, true)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		name_label.custom_minimum_size.x = Balance.SETTINGS_ACTION_W
		grid.add_child(name_label)
		for slot in Settings.SLOTS:
			var key_button := _button("", Balance.SETTINGS_KEY_W, true)
			key_button.pressed.connect(_begin_capture.bind(action, slot))
			grid.add_child(key_button)
			_key_buttons["%s/%d" % [action, slot]] = key_button

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", Balance.SETTINGS_ROW_GAP * 3)
	column.add_child(buttons)
	var reset := _button(tr("SETTINGS_RESET_KEYS"), Balance.SETTINGS_CONTROL_W * 0.6)
	reset.pressed.connect(func() -> void:
		Settings.reset_bindings()
		_status.text = "")
	buttons.add_child(reset)
	var back := _button(tr("SETTINGS_BACK"), Balance.SETTINGS_CONTROL_W * 0.6)
	back.pressed.connect(close)
	buttons.add_child(back)
	# Reset keys only makes sense with the keys showing.
	_keys_section.visibility_changed.connect(func() -> void: reset.visible = _keys_section.visible)

	_status = UiText.label("", Balance.SETTINGS_NOTE_SIZE, true)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = Balance.SETTINGS_PANEL_W
	column.add_child(_status)


## A line: the setting's name on the left, its control on the right.
func _row(key: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", Balance.SETTINGS_ROW_GAP * 2)
	var label: Label = UiText.label(key, Balance.SETTINGS_LABEL_SIZE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.custom_minimum_size.x = Balance.SETTINGS_LABEL_W
	row.add_child(label)
	row.add_child(control)
	return row


## A flat button in the menu's style: dark, marble edge, gold edge when focused.
func _button(text: String, width: float, body: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, Balance.SETTINGS_BUTTON_H)
	b.add_theme_font_override(&"font", UiText.body_font() if body else UiText.font())
	b.add_theme_font_size_override(&"font_size", Balance.SETTINGS_KEY_SIZE if body else Balance.SETTINGS_LABEL_SIZE)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, Balance.COLOR_MARBLE)
	b.add_theme_stylebox_override(&"normal", _box(Color(Balance.COLOR_BLACK, 0.85), Balance.COLOR_MARBLE, 2, 6, 6))
	for state: String in ["hover", "pressed"]:
		b.add_theme_stylebox_override(state, _box(Color(Balance.COLOR_BLACK, 0.85), Balance.COLOR_GOLD, 2, 6, 6))
	var focus := _box(Color(0, 0, 0, 0), Balance.COLOR_GOLD, 3, 6, 6)
	focus.draw_center = false
	b.add_theme_stylebox_override(&"focus", focus)
	return b


## A 0-to-1 slider: marble track, gold fill.
func _slider() -> HSlider:
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = Balance.SETTINGS_SLIDER_STEP
	slider.custom_minimum_size = Vector2(Balance.SETTINGS_CONTROL_W, Balance.SETTINGS_BUTTON_H)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := _box(Color(Balance.COLOR_MARBLE, 0.35), Balance.COLOR_MARBLE, 0, 4, 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	slider.add_theme_stylebox_override(&"slider", track)
	var fill := _box(Balance.COLOR_GOLD, Balance.COLOR_GOLD, 0, 4, 0)
	slider.add_theme_stylebox_override(&"grabber_area", fill)
	slider.add_theme_stylebox_override(&"grabber_area_highlight", fill)
	return slider


func _box(fill: Color, edge: Color, edge_px: int, radius: int, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(edge_px)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(margin)
	return box


# ---------------------------------------------------------------------------
# Keeping it in step with Settings
# ---------------------------------------------------------------------------

## Show the current settings. Called on open and whenever Settings changes.
func _refresh() -> void:
	_refreshing = true
	_gaze_button.text = tr("SETTINGS_GAZE_TOGGLE") if Settings.gaze_toggle else tr("SETTINGS_GAZE_HOLD")
	_music.value = Settings.music_volume
	_sfx.value = Settings.sfx_volume
	for action: StringName in Settings.REBINDABLE:
		for slot in Settings.SLOTS:
			var b: Button = _key_buttons["%s/%d" % [action, slot]]
			var waiting: bool = _capturing == [action, slot]
			b.text = tr("SETTINGS_PRESS_KEY") if waiting else Controls.key_display(Settings.bindings[action][slot])
	_refreshing = false
	_recenter.call_deferred()


func _begin_capture(action: StringName, slot: int) -> void:
	_capturing = [action, slot]
	_status.text = tr("SETTINGS_KEYS_HINT")
	_refresh()


## The effects slider also plays a sample, at most every SETTINGS_SAMPLE_GAP_S, so the
## player hears the level they are setting.
func _on_sfx_changed(value: float) -> void:
	if _refreshing:
		return
	Settings.set_sfx_volume(value)
	var now: int = Time.get_ticks_msec()
	if now - _last_sample_ms >= int(Balance.SETTINGS_SAMPLE_GAP_S * 1000.0):
		_last_sample_ms = now
		Fx.play(&"shard")


## Size the panel to its contents and centre it on the screen.
func _recenter() -> void:
	_panel.reset_size()
	_panel.position = (get_viewport().get_visible_rect().size - _panel.size) * 0.5


## True while the on-screen touch buttons are in use.
func _touch_active() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"touch_controls"):
		if node.has_method(&"is_touch_active") and node.call(&"is_touch_active"):
			return true
	return false
