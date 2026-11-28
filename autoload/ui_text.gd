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
