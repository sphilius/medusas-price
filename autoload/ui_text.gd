## ui_text.gd (autoload "UiText")
## Purpose: the one place that says which font the game's words are drawn in. v2 allows
## text (CLAUDE.md, "Text"), and every script that draws or labels words asks here, so
## swapping in the vase-lettering font later is a one-file change: drop it at FONT_PATH.
## Until that file exists the engine's built-in font is used, which is always exported.
## The words themselves never live in scripts: they come from res://text/strings.csv
## through tr() and a table key.
extends Node

## Where the game's lettering font goes when it is chosen (a .ttf or .otf).
const FONT_PATH: String = "res://text/font.ttf"

var _font: Font = null


## The font for all on-screen words.
func font() -> Font:
	if _font == null:
		_font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else ThemeDB.fallback_font
	return _font


## A Label set up in the house style: this font, `size` px, marble, centred. `key` is a
## strings.csv key; the Label translates it itself and follows a language change.
func label(key: String, size: int) -> Label:
	var node := Label.new()
	node.text = key
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.add_theme_font_override(&"font", font())
	node.add_theme_font_size_override(&"font_size", size)
	node.add_theme_color_override(&"font_color", Balance.COLOR_MARBLE)
	node.add_theme_color_override(&"font_outline_color", Balance.COLOR_BLACK)
	node.add_theme_constant_override(&"outline_size", Balance.TEXT_OUTLINE_PX)
	return node
