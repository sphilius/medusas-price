## sim_screen_fit.gd - dev-only headless check (scene: tools/sim_screen_fit.tscn).
## Step A6, the phone layout: on a 19.5:9 screen the right-hand touch buttons move out
## to the real right edge and the left ones stay put; a notch margin pushes both
## clusters inward; on a phone-sized screen the buttons grow without overlapping and
## stay on screen; the pause button follows the top-right corner; the title card and
## its menu centre on a wide screen. Screen size, margins and "small" are faked through
## ScreenFit's force_* fields, so it runs the same on any machine.
extends Node

const TOUCH: String = "res://scenes/ui/touch_controls.tscn"
const TITLE: String = "res://scenes/flow/intro.tscn"
## A 19.5:9 phone held sideways is 720 game px tall, so 1560 wide.
const WIDE: Vector2 = Vector2(1560.0, 720.0)

var _failures: int = 0
var _touch: Node = null


func _ready() -> void:
	await get_tree().physics_frame
	_touch = (load(TOUCH) as PackedScene).instantiate()
	add_child(_touch)
	await get_tree().process_frame

	_test_16_9()
	_test_wide()
	_test_notch()
	_test_small()
	_test_pause_corner()
	await _test_title()

	ScreenFit.force_size = Vector2.ZERO
	ScreenFit.force_margins = Vector2(-1.0, -1.0)
	ScreenFit.force_small = -1
	print("sim_screen_fit: %s" % ("ALL PASS" if _failures == 0 else "%d FAILED" % _failures))
	get_tree().quit(_failures)


## Set the fake screen and lay the buttons out again (what the `changed` signal does).
func _fit(size: Vector2, margins: Vector2, small: bool) -> void:
	ScreenFit.force_size = size
	ScreenFit.force_margins = margins
	ScreenFit.force_small = 1 if small else 0
	_touch.layout()


func _pos(action: StringName) -> Vector2:
	return _touch._buttons[action]["pos"]


func _radius(action: StringName) -> float:
	return _touch._buttons[action]["radius"]


## 16:9 with no notch: every button is exactly where Balance puts it.
func _test_16_9() -> void:
	_fit(ScreenFit.BASE_SIZE, Vector2.ZERO, false)
	_check("16:9: jump at its Balance spot", _pos(&"jump").is_equal_approx(Balance.TOUCH_JUMP_POS))
	_check("16:9: left at its Balance spot", _pos(&"move_left").is_equal_approx(Balance.TOUCH_LEFT_POS))
	_check("16:9: normal size", is_equal_approx(_radius(&"jump"), Balance.TOUCH_ACTION_RADIUS))


## 19.5:9: the right cluster moves right by the extra 280 px, the left cluster stays.
func _test_wide() -> void:
	_fit(WIDE, Vector2.ZERO, false)
	_check("wide: extra width is 280 px", is_equal_approx(ScreenFit.extra_width(), 280.0))
	_check("wide: jump moves to the right edge", _pos(&"jump").is_equal_approx(Balance.TOUCH_JUMP_POS + Vector2(280.0, 0.0)))
	_check("wide: gaze and whip move with it", _pos(&"gaze").is_equal_approx(Balance.TOUCH_GAZE_POS + Vector2(280.0, 0.0)) \
			and _pos(&"whip").is_equal_approx(Balance.TOUCH_WHIP_POS + Vector2(280.0, 0.0)))
	_check("wide: left and kneel stay put", _pos(&"move_left").is_equal_approx(Balance.TOUCH_LEFT_POS) \
			and _pos(&"move_down").is_equal_approx(Balance.TOUCH_DOWN_POS))
	_check("wide: the hit test follows the drawing", _touch._button_at(_pos(&"jump")) == &"jump")


## A 40 px notch on each side pushes both clusters inward by 40 px.
func _test_notch() -> void:
	_fit(WIDE, Vector2(40.0, 40.0), false)
	_check("notch: left buttons step right", _pos(&"move_left").is_equal_approx(Balance.TOUCH_LEFT_POS + Vector2(40.0, 0.0)))
	_check("notch: right buttons step left", _pos(&"jump").is_equal_approx(Balance.TOUCH_JUMP_POS + Vector2(240.0, 0.0)))


## Phone-sized: bigger buttons, none overlapping, all fully on screen.
func _test_small() -> void:
	_fit(WIDE, Vector2.ZERO, true)
	var scale: float = Balance.SCREEN_SMALL_TOUCH_SCALE
	_check("small: buttons grow", is_equal_approx(_radius(&"jump"), Balance.TOUCH_ACTION_RADIUS * scale))
	var actions: Array = _touch._buttons.keys()
	var overlap: bool = false
	var off_screen: bool = false
	for i in actions.size():
		var r: float = _radius(actions[i])
		var p: Vector2 = _pos(actions[i])
		if p.x - r < 0.0 or p.x + r > WIDE.x or p.y - r < 0.0 or p.y + r > WIDE.y:
			off_screen = true
			print("  off screen: ", actions[i], " ", p, " r ", r)
		for j in range(i + 1, actions.size()):
			if p.distance_to(_pos(actions[j])) < r + _radius(actions[j]):
				overlap = true
				print("  overlap: ", actions[i], " and ", actions[j])
	_check("small: no two buttons overlap", not overlap)
	_check("small: every button is fully on screen", not off_screen)
	_check("small: the level camera moves in", ScreenFit.camera_zoom() > 1.0)
	_fit(WIDE, Vector2.ZERO, false)
	_check("large screen: camera at its normal zoom", is_equal_approx(ScreenFit.camera_zoom(), 1.0))


## The pause menu's corner button sits in the real top-right corner, left of a notch.
func _test_pause_corner() -> void:
	var menu: PauseMenu = null
	for child: Node in GameFlow.get_children():
		if child is PauseMenu:
			menu = child
	_check("the pause menu exists", menu != null)
	if menu == null:
		return
	ScreenFit.force_size = WIDE
	ScreenFit.force_margins = Vector2(0.0, 40.0)
	menu._fit_to_screen()
	var right: float = menu._corner.position.x + Balance.PAUSE_CORNER_SIZE + Balance.PAUSE_CORNER_MARGIN
	_check("pause button hugs the right edge, left of the notch", is_equal_approx(right, WIDE.x - 40.0))
	_check("pause menu content is centred", is_equal_approx(menu._content.position.x, 140.0))
	ScreenFit.force_size = Vector2.ZERO
	ScreenFit.force_margins = Vector2.ZERO
	menu._fit_to_screen()


## The title card on a wide screen: shifted to the middle, menu still under the logo.
func _test_title() -> void:
	_fit(WIDE, Vector2.ZERO, false)
	var card: Node = (load(TITLE) as PackedScene).instantiate()
	add_child(card)
	await get_tree().process_frame
	_check("title: the painting is centred", is_equal_approx(card.position.x, 140.0))
	var column: Control = card.new_game_button.get_parent()
	_check("title: the menu moves with it", is_equal_approx(column.position.x, 140.0 + Balance.TITLE_MENU_CENTER_X - Balance.TITLE_BUTTON_SIZE.x * 0.5))
	card.queue_free()
	await get_tree().process_frame


func _check(what: String, ok: bool) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1
