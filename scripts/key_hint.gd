## key_hint.gd (root script of scenes/ui/key_hint.tscn)
## Purpose: an in-world control hint, placed in a level where an action is first needed.
## It shows an action icon (eye = gaze, snake = whip, ...) above one or more key-caps,
## and, since v2, a short line of words under them ("Hold to gaze") from strings.csv.
## Arrow keys are drawn as triangles; Space and Shift are wide caps with their name.
## In touch mode (Controls.touch_mode: the last input was a finger) the icon and the words
## show (the on-screen buttons carry the icons); a key press switches back to key-caps.
## The first time the player uses one of its actions, every hint for that action fades
## out for good (for this play session), so a returning player is not nagged.
class_name KeyHint
extends Node2D

## Input actions that count as "used it" (any one of them hides the hint).
@export var actions: Array[StringName] = []
## Key-caps left to right: a single letter ("A", "J"...), "space" or "shift".
@export var keys: Array[String] = []
## Icon above the caps: a key of Balance.KEY_HINT_ICONS ("left", "gaze", ...), or "".
@export var icon_name: String = ""
## strings.csv key of the words under the caps. Empty = worked out from the first action
## ("gaze" gives HINT_GAZE; on touch HINT_GAZE_TOUCH wins if the table has it). A key
## the table does not have shows no words.
@export var label_key: String = ""

## Cap names drawn as a triangle, and cap names drawn wide with their word.
const ARROW_KEYS: Dictionary = {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}
const WORD_KEYS: Dictionary = {"space": "KEY_SPACE", "shift": "KEY_SHIFT"}

## Actions already used this session. `static var` is shared by every KeyHint, so a
## hint placed later in the game knows the player has already learned that action.
static var _used: Dictionary = {}

var _icon: Texture2D = null
var _touch: bool = false
## The translated words under the caps ("" = none).
var _words: String = ""
var _fading: bool = false


## _ready runs once when the hint enters the level. It removes the hint if its action
## was learned earlier, otherwise picks touch or keyboard mode and loads the icon.
func _ready() -> void:
	for action: StringName in actions:
		if _used.has(action):
			queue_free()  # already learned: never show this hint
			return
	z_index = Balance.KEY_HINT_Z
	_touch = Controls.touch_mode
	var path: String = Balance.KEY_HINT_ICONS.get(icon_name, "")
	if path != "" and ResourceLoader.exists(path):
		_icon = load(path)
	_words = _find_words()
	_refresh_keys()
	Settings.changed.connect(_refresh_keys)
	# v2: switch wording the moment the player changes hands (touch <-> keys/pad).
	Controls.touch_mode_changed.connect(_on_touch_mode_changed)


## Touch mode flipped: pick the matching words (HINT_X_TOUCH or HINT_X) and redraw
## (touch shows icon and words only; keys show the key-caps too).
func _on_touch_mode_changed(on: bool) -> void:
	_touch = on
	_words = _find_words()
	queue_redraw()


## A hint placed in a level (it has `actions`) shows the first key bound to each of its
## actions right now, so a rebound key shows here too. The pause legend sets its own
## `keys` and has no `actions`, so it is left alone.
func _refresh_keys() -> void:
	if not actions.is_empty():
		var live: Array[String] = []
		for action: StringName in actions:
			var labels: Array[String] = Controls.key_labels(action)
			if not labels.is_empty() and not live.has(labels[0]):
				live.append(labels[0])
		if not live.is_empty():
			keys = live
	queue_redraw()  # ask Godot to call _draw() on the next frame


## Look the words up in the string table. tr() returns the key itself when the table has
## no entry, which is how a missing line is told apart from a real one.
func _find_words() -> String:
	var key: String = label_key
	if key == "" and not actions.is_empty():
		key = "HINT_" + String(actions[0]).to_upper()
	if key != "" and _touch and tr(key + "_TOUCH") != key + "_TOUCH":
		key += "_TOUCH"
	if key == "":
		return ""
	var words: String = tr(key)
	return "" if words == key else words


## Polls the actions each frame. Polling (not _unhandled_input) is deliberate: the
## touch buttons press actions through Input.action_press, which sends no InputEvent.
func _process(_delta: float) -> void:
	if _fading:
		return
	for action: StringName in actions:
		if Input.is_action_just_pressed(action):
			_used[action] = true
	for action: StringName in actions:
		if _used.has(action):
			_fade_out()
			return


## A short fade, then the node removes itself.
func _fade_out() -> void:
	_fading = true
	set_process(false)
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, Balance.KEY_HINT_FADE_S)
	tween.tween_callback(queue_free)


## Draws, centered on the node's position: the icon, then the row of key-caps below it.
## _draw() runs once after queue_redraw(); the drawing stays until the next redraw.
func _draw() -> void:
	var cap_h: float = Balance.KEY_HINT_CAP_SIZE
	var gap: float = Balance.KEY_HINT_GAP
	var widths: Array[float] = []
	var row_w: float = 0.0
	if not _touch:
		for key: String in keys:
			var w: float = cap_h if key.length() == 1 or ARROW_KEYS.has(key) else Balance.KEY_HINT_WIDE_CAP_W
			widths.append(w)
			row_w += w
		row_w += gap * maxf(0.0, keys.size() - 1)
	# Icon on top, scaled to KEY_HINT_ICON_H tall.
	var icon_bottom: float = -cap_h - gap if not _touch and not keys.is_empty() else 0.0
	if _icon != null:
		var scale_factor: float = Balance.KEY_HINT_ICON_H / float(_icon.get_height())
		var size := Vector2(_icon.get_width(), _icon.get_height()) * scale_factor
		draw_texture_rect(_icon, Rect2(Vector2(-size.x * 0.5, icon_bottom - size.y), size), false)
	_draw_words()
	if _touch:
		return
	# The key-caps.
	var x: float = -row_w * 0.5
	for i in keys.size():
		_draw_cap(Rect2(x, -cap_h, widths[i], cap_h), keys[i])
		x += widths[i] + gap


## The line of words, centred just under the caps, marble with a dark outline so it
## reads over any background.
func _draw_words() -> void:
	if _words == "":
		return
	var font: Font = UiText.font()
	var font_size: int = Balance.KEY_HINT_LABEL_SIZE
	var width: float = font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline := Vector2(-width * 0.5, Balance.KEY_HINT_GAP + font.get_ascent(font_size))
	draw_string_outline(font, baseline, _words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Balance.KEY_HINT_LABEL_OUTLINE, Balance.COLOR_BLACK)
	draw_string(font, baseline, _words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Balance.COLOR_MARBLE)


## One key-cap: dark rounded key, marble border, and its letter or symbol.
func _draw_cap(rect: Rect2, key: String) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Balance.KEY_HINT_CAP_COLOR
	box.border_color = Balance.COLOR_MARBLE
	box.set_border_width_all(Balance.KEY_HINT_BORDER)
	box.set_corner_radius_all(Balance.KEY_HINT_CORNER)
	draw_style_box(box, rect)
	var center: Vector2 = rect.get_center()
	if ARROW_KEYS.has(key):
		# An arrow key: a filled triangle pointing the way the key does.
		var way: Vector2 = ARROW_KEYS[key]
		var s: float = rect.size.y * 0.28
		draw_colored_polygon(PackedVector2Array([
				center + way * s, center - way * s + way.orthogonal() * s, center - way * s - way.orthogonal() * s]),
				Balance.COLOR_MARBLE)
		return
	# A letter, or the name of a wide key (Space, Shift) from the string table.
	var text: String = tr(WORD_KEYS[key]) if WORD_KEYS.has(key) else key
	# Key-caps use the plain reading font: a cap must show the letter exactly as it is
	# printed on the keyboard, and the lettering font draws some capitals the Greek way.
	var font: Font = UiText.body_font()
	var font_size: int = Balance.KEY_HINT_FONT_SIZE
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var baseline := Vector2(center.x - text_size.x * 0.5,
			center.y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Balance.COLOR_MARBLE)
