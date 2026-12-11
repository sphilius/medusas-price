## ui_text.gd (autoload "UiText")
## Purpose: the one place that says which fonts the game's words are drawn in. v2 allows
## text (CLAUDE.md, "Text"), and every script that draws or labels words asks here.
## Two fonts, chosen 2026-11-13 (DEVLOG D-014), both under the SIL Open Font License
## (licence texts sit beside the files in res://text/fonts/):
##   - Caesar Dressing: the painted, vase-style capitals for SHORT words: prompts, button
##     names, plaque titles. It has capitals only and a Greek-looking E, so it is tiring
##     in a full sentence.
##   - Alegreya Sans: the plain, easy face for anything long (subtitles, descriptions)
##     and for single key-cap letters, where a letter must not be mistaken for another.
## If a font file is missing the engine's built-in font is used, which is always exported.
## The words themselves never live in scripts: they come from res://text/strings.csv
## through tr() and a table key.
extends Node

## The lettering font for short words, and the reading font for long text and key-caps.
const FONT_PATH: String = "res://text/fonts/CaesarDressing-Regular.ttf"
const BODY_FONT_PATH: String = "res://text/fonts/AlegreyaSans-Regular.ttf"

var _font: Font = null
var _body_font: Font = null


## The lettering font: short on-screen words (prompts, button names, plaque titles).
func font() -> Font:
	if _font == null:
		_font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else ThemeDB.fallback_font
	return _font


## The reading font: subtitles, longer text, and the letters on key-caps.
func body_font() -> Font:
	if _body_font == null:
		_body_font = load(BODY_FONT_PATH) if ResourceLoader.exists(BODY_FONT_PATH) else ThemeDB.fallback_font
	return _body_font


## A flat menu Button in the house style (the settings screen's look): dark fill, marble
## edge, gold edge when hovered, pressed or focused, the lettering font in marble.
## `key` is a strings.csv key; a Button translates its own text, like the Label below.
## Used by the title and ending cards (scripts/flow_card.gd).
func menu_button(key: String, button_size: Vector2, font_size: int) -> Button:
	var b := Button.new()
	b.text = key
	b.custom_minimum_size = button_size
	b.add_theme_font_override(&"font", font())
	b.add_theme_font_size_override(&"font_size", font_size)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		b.add_theme_color_override(state, Balance.COLOR_MARBLE)
	var fill := Color(Balance.COLOR_BLACK, 0.85)
	b.add_theme_stylebox_override(&"normal", _box(fill, Balance.COLOR_MARBLE, 2))
	b.add_theme_stylebox_override(&"hover", _box(fill, Balance.COLOR_GOLD, 2))
	b.add_theme_stylebox_override(&"pressed", _box(fill, Balance.COLOR_GOLD, 2))
	# The focus box is drawn on top of the normal one, so only its gold edge shows.
	var focus := _box(Color(0, 0, 0, 0), Balance.COLOR_GOLD, 3)
	focus.draw_center = false
	b.add_theme_stylebox_override(&"focus", focus)
	return b


## A rounded box for a Button state: `fill` inside, an `edge_px` wide `edge` border.
func _box(fill: Color, edge: Color, edge_px: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(edge_px)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(6)
	return box


## A Label set up in the house style: the lettering font (or with `body`, the reading
## font), `size` px, marble, centred. `key` is a strings.csv key; the Label translates
## it itself and follows a language change.
func label(key: String, size: int, body: bool = false) -> Label:
	var node := Label.new()
	node.text = key
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.add_theme_font_override(&"font", body_font() if body else font())
	node.add_theme_font_size_override(&"font_size", size)
	node.add_theme_color_override(&"font_color", Balance.COLOR_MARBLE)
	node.add_theme_color_override(&"font_outline_color", Balance.COLOR_BLACK)
	node.add_theme_constant_override(&"outline_size", Balance.TEXT_OUTLINE_PX)
	return node
