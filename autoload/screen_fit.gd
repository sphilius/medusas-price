## screen_fit.gd (autoload "ScreenFit")
## Purpose: v2 step A6, the phone layout. One place that knows the shape and size of
## the screen, so every screen-space layout (touch buttons, pause button, title and
## ending cards, the vase) can follow it instead of assuming 1280 x 720.
##
## How the game fills the screen (project.godot, display/window/stretch):
##   mode "canvas_items", aspect "keep_height": the game is always 720 px tall. A screen
##   wider than 16:9 (most phones are 19.5:9 or 20:9) shows MORE world to the sides,
##   so the visible width grows (1560 px at 19.5:9). A screen narrower than 16:9 (a 4:3
##   tablet) keeps the full 1280 px width with dark bands above and below.
## What this script offers:
##   - extra_width(): how many px wider than 1280 the screen is (0 at 16:9 or narrower).
##   - safe_margins(): px to keep clear on the left and right for a notch or rounded
##     corners (from the phone's safe area; 0 where the platform does not report one).
##   - is_small_screen() and touch_scale(): on a phone-sized screen the touch buttons
##     are drawn larger (Balance.SCREEN_SMALL_TOUCH_SCALE) and the camera moves in a
##     little (Balance.SCREEN_SMALL_CAMERA_ZOOM) so the sprites read bigger.
##   - signal `changed`: emitted when the window changes size (a phone turning, a browser
##     resizing), so layouts can redo themselves without polling.
extends Node

## The window changed size; layouts that depend on this script should redo themselves.
signal changed

## The design size every layout number in Balance is written for.
const BASE_SIZE: Vector2 = Vector2(1280.0, 720.0)

## For sims and the screenshot tool: -1 asks the device, 0 forces a large screen, 1
## forces a small (phone) screen.
var force_small: int = -1
## For sims: a made-up safe area margin (left, right) in game px; Vector2(-1, -1) asks
## the device.
var force_margins: Vector2 = Vector2(-1.0, -1.0)
## For sims: a made-up visible size in game px; Vector2.ZERO asks the window.
var force_size: Vector2 = Vector2.ZERO


## _ready runs once when the autoload starts. PROCESS_MODE_ALWAYS keeps this node
## working while the game is paused (a phone can turn while the pause menu is up).
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# A signal from the root window: re-emit it as ours, one frame later, so the
	# viewport's new visible size is already in place when layouts read it.
	get_tree().root.size_changed.connect(func() -> void: changed.emit.call_deferred())


## The visible game area in game px (720 tall; wider on wide screens).
func size() -> Vector2:
	if force_size != Vector2.ZERO:
		return force_size
	return get_tree().root.get_visible_rect().size


## How many game px wider than 1280 the visible area is (0 on 16:9 and narrower).
func extra_width() -> float:
	return maxf(size().x - BASE_SIZE.x, 0.0)


## Px (in game px) to keep clear at the left (x) and right (y) edges. On Android and
## iOS this is the part of the screen outside the display's safe area (a camera notch,
## rounded corners); elsewhere it is zero.
func safe_margins() -> Vector2:
	if force_margins.x >= 0.0:
		return force_margins
	if not (OS.has_feature("android") or OS.has_feature("ios")):
		return Vector2.ZERO
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var screen: Vector2i = DisplayServer.screen_get_size()
	if screen.x <= 0 or safe.size.x <= 0:
		return Vector2.ZERO
	# Screen px to game px: the game is size() wide across the whole screen.
	var to_game: float = size().x / float(screen.x)
	var left: float = float(safe.position.x) * to_game
	var right: float = float(screen.x - safe.end.x) * to_game
	return Vector2(maxf(left, 0.0), maxf(right, 0.0))


## True on a phone-sized touch screen: a mobile device whose screen is less than
## Balance.SCREEN_SMALL_MAX_HEIGHT_IN inches tall when held sideways.
func is_small_screen() -> bool:
	if force_small >= 0:
		return force_small == 1
	var mobile: bool = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	if not mobile:
		return false
	var screen: Vector2i = DisplayServer.screen_get_size()
	var dpi: float = float(DisplayServer.screen_get_dpi())
	if OS.has_feature("web"):
		# Browsers do not report a real DPI. A phone's CSS pixel is about 1/160 inch, so
		# estimate from the device pixel ratio (the screen scale) instead.
		dpi = Balance.SCREEN_WEB_CSS_DPI * DisplayServer.screen_get_scale()
	if dpi <= 0.0:
		return true  # a mobile device that will not say: assume a phone
	var short_side_in: float = float(mini(screen.x, screen.y)) / dpi
	return short_side_in < Balance.SCREEN_SMALL_MAX_HEIGHT_IN


## How much larger to draw the touch buttons (1.0 on a tablet or a computer).
func touch_scale() -> float:
	return Balance.SCREEN_SMALL_TOUCH_SCALE if is_small_screen() else 1.0


## How far the level camera moves in (1.0 = the normal view).
func camera_zoom() -> float:
	return Balance.SCREEN_SMALL_CAMERA_ZOOM if is_small_screen() else 1.0
