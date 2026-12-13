## flow_card.gd (root script of scenes/flow/intro.tscn and scenes/flow/ending.tscn)
## Purpose: the title and ending screens. Each shows its painted card (`art`), the
## title card also the game logo (`logo`). If the art is missing, a wordless marble eye
## drawn from polygons is shown instead.
## v2 (step A5):
##   - Title card (`title_menu`): a column of worded buttons under the logo.
##     Continue (only shown when SaveGame has a run to resume) calls
##     GameFlow.continue_run(). New Game forgets the save, plays the story reel, then
##     level 1. Settings opens the same settings screen as the pause menu.
##     Mouse, touch, arrow keys + Enter and a gamepad all work, because they are real
##     Godot Buttons with keyboard focus.
##   - Ending card: any button, key or touch, or its "Back to title" button, goes
##     straight back to the title; with no input it goes back by itself after
##     Balance.ENDING_RETURN_S seconds. Reaching the ending already cleared the save.
extends Node2D

## The full-screen painting (1280 x 720). Set in the scene's Inspector.
@export_file("*.png") var art: String = ""
## Optional logo drawn over the painting's empty left half (title card only).
@export_file("*.png") var logo: String = ""

## Where the eye sits on the 1280 x 720 screen.
const CENTER: Vector2 = Vector2(640.0, 360.0)

## Seconds to ignore input after the card appears, so the press that ended the
## previous scene cannot skip this one.
const INPUT_DELAY_S: float = 0.5

## Seconds since the card appeared.
var _age: float = 0.0

## The title card sets this in intro.tscn: the first key press plays the story reel
## (scripts/story_reel.gd) before level 1 instead of going straight there.
@export var play_story: bool = false
var _story_started: bool = false

## The title card sets this in intro.tscn: show Continue / New Game / Settings buttons
## instead of "press any key".
@export var title_menu: bool = false
## The ending card sets this in ending.tscn: a "Back to title" button, any press goes
## to the title, and it returns by itself after Balance.ENDING_RETURN_S.
@export var ending: bool = false

## The title menu's buttons (null when not built), kept for focus and for the sims.
var continue_button: Button = null
var new_game_button: Button = null
var settings_button: Button = null
## The ending card's button (null on other cards).
var title_button: Button = null
## The layer the buttons sit on, and the settings screen opened from the title.
var _menu_layer: CanvasLayer = null
var _settings: SettingsMenu = null
## True once this card has asked GameFlow to leave, so a second press does nothing.
var _leaving: bool = false


func _ready() -> void:
	_fit_to_screen()
	if title_menu:
		_build_title_menu()
	elif ending:
		_build_ending()
	if _add_art():
		return
	# Fallback eye: a marble almond with a gold iris and a black pupil, built from polygons.
	_add_shape(_almond(220.0, 90.0), Balance.COLOR_MARBLE)
	_add_shape(_almond(60.0, 60.0), Balance.COLOR_GOLD)
	_add_shape(_almond(18.0, 40.0), Balance.COLOR_BLACK)


## _process runs every frame; here it counts up the card's age (and on the ending
## card, goes back to the title once nobody has pressed anything for a while).
func _process(delta: float) -> void:
	_age += delta
	if ending and _age >= Balance.ENDING_RETURN_S:
		back_to_title()


## Any key, button or touch moves on. _unhandled_input only sees input nothing else used
## (a press on one of the menu Buttons is used by that Button, so it never gets here).
func _unhandled_input(event: InputEvent) -> void:
	if _age < INPUT_DELAY_S or not event.is_pressed() or event.is_echo() or _story_started:
		return
	if title_menu:
		return  # the title waits for one of its buttons
	if ending:
		back_to_title()
		return
	if play_story:
		_start_story()
		return
	GameFlow.next_level()


# ---------------------------------------------------------------------------
# Title menu (v2, step A5)
# ---------------------------------------------------------------------------

## Build the button column under the logo on its own CanvasLayer (screen space, above
## the painting). Continue is only added when there is a save to resume, so the first
## button is always the one a returning player most likely wants, and it gets focus.
func _build_title_menu() -> void:
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = Balance.HUD_LAYER
	add_child(_menu_layer)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", Balance.TITLE_BUTTON_GAP)
	# position.x is this card's shift on a wide screen (see _fit_to_screen), so the
	# column stays under the logo.
	column.position = Vector2(position.x + Balance.TITLE_MENU_CENTER_X - Balance.TITLE_BUTTON_SIZE.x * 0.5, Balance.TITLE_MENU_TOP)
	_menu_layer.add_child(column)
	if SaveGame.has_save():
		continue_button = UiText.menu_button("TITLE_CONTINUE", Balance.TITLE_BUTTON_SIZE, Balance.TITLE_BUTTON_FONT_SIZE)
		continue_button.pressed.connect(_on_continue)
		column.add_child(continue_button)
	new_game_button = UiText.menu_button("TITLE_NEW_GAME", Balance.TITLE_BUTTON_SIZE, Balance.TITLE_BUTTON_FONT_SIZE)
	new_game_button.pressed.connect(_on_new_game)
	column.add_child(new_game_button)
	settings_button = UiText.menu_button("TITLE_SETTINGS", Balance.TITLE_BUTTON_SIZE, Balance.TITLE_BUTTON_FONT_SIZE)
	settings_button.pressed.connect(_on_settings)
	column.add_child(settings_button)
	# The settings screen is the pause menu's one; built hidden, opened on demand.
	_settings = SettingsMenu.new()
	add_child(_settings)
	_settings.closed.connect(_on_settings_closed)
	# Focus the top button next frame (once the Buttons are inside the tree), so arrow
	# keys, Enter and a gamepad work without touching the mouse.
	_first_button().grab_focus.call_deferred()


## The top button of the title menu: Continue if there is a save, else New Game.
func _first_button() -> Button:
	return continue_button if continue_button != null else new_game_button


## Continue: resume the saved run at the start of its level.
func _on_continue() -> void:
	if _leaving:
		return
	_leaving = true
	_set_menu_visible(false)
	if not GameFlow.continue_run():
		# The save vanished or was unreadable after all: fall back to a new game.
		_leaving = false
		_on_new_game()


## New Game: forget any saved run, then the story reel and level 1 (or straight to
## level 1 if the card has no story to play).
func _on_new_game() -> void:
	if _leaving or _story_started:
		return
	SaveGame.clear()
	_set_menu_visible(false)
	if play_story:
		_start_story()
	else:
		_leaving = true
		GameFlow.next_level()


## Settings: hide the buttons and open the settings screen over the painting.
func _on_settings() -> void:
	_set_menu_visible(false)
	_settings.open()


## Back from settings: show the buttons again, focus on Settings.
func _on_settings_closed() -> void:
	_set_menu_visible(true)
	settings_button.grab_focus()


func _set_menu_visible(shown: bool) -> void:
	if _menu_layer != null:
		_menu_layer.visible = shown


## Play the story reel; its `finished` signal (connect) moves on to level 1.
func _start_story() -> void:
	_story_started = true
	var reel := StoryReel.new()
	reel.finished.connect(GameFlow.next_level)
	add_child(reel)


# ---------------------------------------------------------------------------
# Ending card (v2, step A5)
# ---------------------------------------------------------------------------

## A "Back to title" button in the bottom-right corner, where the story reel's skip
## button sits, so the way out is in the same place throughout the ending.
func _build_ending() -> void:
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = Balance.HUD_LAYER
	add_child(_menu_layer)
	title_button = UiText.menu_button("ENDING_TO_TITLE", Balance.TITLE_BUTTON_SIZE, Balance.TITLE_BUTTON_FONT_SIZE)
	var screen: Vector2 = get_viewport().get_visible_rect().size
	title_button.position = screen - Balance.TITLE_BUTTON_SIZE - Vector2.ONE * Balance.ENDING_BUTTON_MARGIN \
			- Vector2(ScreenFit.safe_margins().y, 0.0)
	title_button.pressed.connect(back_to_title)
	_menu_layer.add_child(title_button)
	title_button.grab_focus.call_deferred()


## Leave the ending for the title card (GameFlow index 0), once.
func back_to_title() -> void:
	if _leaving:
		return
	_leaving = true
	GameFlow.go_to(0)


## v2 step A6: on a screen wider than 16:9 the 1280 px painting is centred (this whole
## card moves right by half the extra width) with black bands either side, like a
## painting hung on a dark wall. A backdrop ColorRect is added first, so it draws behind.
func _fit_to_screen() -> void:
	var extra: float = ScreenFit.extra_width()
	position.x = extra * 0.5
	if extra <= 0.0:
		return
	var backdrop := ColorRect.new()
	backdrop.color = Balance.COLOR_BLACK
	backdrop.position = Vector2(-position.x, 0.0)
	backdrop.size = ScreenFit.size()
	add_child(backdrop)


## Show the painted card (and the logo, if any). Returns false if the painting is
## missing, so _ready can draw the fallback eye instead.
func _add_art() -> bool:
	if art == "" or not ResourceLoader.exists(art):
		return false
	var card := Sprite2D.new()
	card.texture = load(art) as Texture2D
	card.centered = false
	add_child(card)
	if logo != "" and ResourceLoader.exists(logo):
		var mark := Sprite2D.new()
		mark.texture = load(logo) as Texture2D
		mark.position = Balance.CARD_LOGO_CENTER
		mark.scale = Vector2.ONE * (Balance.CARD_LOGO_WIDTH / mark.texture.get_width())
		add_child(mark)
	return true


## A pointed oval of half-width `w` and half-height `h`, as polygon points.
func _almond(w: float, h: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 24:
		var angle: float = TAU * i / 24.0
		# Squash the top and bottom toward the corners so the ends come to a point.
		points.append(Vector2(cos(angle) * w, sin(angle) * h * (1.0 - 0.35 * absf(cos(angle)))))
	return points


## Add one filled shape to the card. A Polygon2D is a node that draws a filled polygon;
## add_child() puts it in the scene tree so it gets drawn. Shapes added later draw on
## top of earlier ones, which is why the eye is built big to small.
func _add_shape(points: PackedVector2Array, color: Color) -> void:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	poly.position = CENTER
	add_child(poly)
