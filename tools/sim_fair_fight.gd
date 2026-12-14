## sim_fair_fight.gd - dev-only headless check (scene: tools/sim_fair_fight.tscn).
## Step B of v2, "fair fight" (DEVLOG D-020):
##  - a checkpoint brazier lights once, moves the death respawn, heals nothing, and keeps
##    enemies beaten before it beaten (like a pool);
##  - a gate keeper who is slain, or whose statue is shattered, walks back in after
##    Balance.GATE_KEEPER_RESPAWN_S, and is never made "permanent" by a checkpoint;
##  - level 1's ramp: no archer before the pool, one leaper, two checkpoints, the pool
##    out of archer range, and a statue gate whose plate is too far from it to hold;
##  - hints and the pause legend switch to touch wording on the first touch and back.
## Prints PASS/FAIL lines and exits with the number of failures.
extends Node

const LEVEL_1: String = "res://scenes/levels/level_1_temple.tscn"

var _failures: int = 0


func _ready() -> void:
	await _test_checkpoint()
	await _test_gate_keeper()
	await _test_level_1_ramp()
	await _test_input_mode()
	print("sim_fair_fight: %s" % ("ALL PASS" if _failures == 0 else "%d FAILED" % _failures))
	get_tree().quit(_failures)


## Brazier: unlit at start; Medusa entering lights it, emits checkpoint_reached, moves
## her death respawn there, leaves her cracks alone; a second touch does nothing; an
## enemy beaten before it stays beaten after a death.
func _test_checkpoint() -> void:
	var level: LevelBase = (load(LEVEL_1) as PackedScene).instantiate()
	add_child(level)
	await _frames(2)
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var cp: Checkpoint = level.get_node("CheckpointGap")
	_check(not cp.lit and not cp.get_node("Flame").visible, "checkpoint starts unlit")
	var heard: Array[Vector2] = []
	var listen := func(p: Vector2) -> void: heard.append(p)
	Events.checkpoint_reached.connect(listen)
	PortraitState.add_cracks(2, &"test")
	var cracks_before: int = PortraitState.total_cracks()
	# Beat the first hoplite before the checkpoint (petrifying costs a crack, so the
	# crack count is read after it).
	var hop: Enemy = level.get_node("Hoplite1")
	var hop_home: Vector2 = hop.position
	hop.petrify()
	await _frames(2)
	cracks_before = PortraitState.total_cracks()
	cp._on_body_entered(player)
	cp._on_body_entered(player)  # a second touch must not fire again
	await _frames(1)
	_check(cp.lit and cp.get_node("Flame").visible, "Medusa lights the checkpoint")
	_check(heard.size() == 1 and heard[0] == cp.global_position, "checkpoint_reached fired once at the brazier (%d)" % heard.size())
	_check(player._pool_point.distance_to(cp.global_position + Vector2(0, -Balance.PLAYER_FEET_OFFSET)) < 1.0, "it is her new death respawn")
	_check(PortraitState.total_cracks() == cracks_before, "a checkpoint heals nothing")
	Events.player_respawned.emit(Vector2.ZERO)
	await _frames(2)
	var hoplites: int = 0
	for n: Node in level.get_children():
		if n is Enemy and n.enemy_type == &"hoplite" and n.position.distance_to(hop_home) < Balance.BL and not n.is_queued_for_deletion():
			hoplites += 1
	_check(hoplites == 0, "an enemy beaten before the checkpoint stays beaten")
	Events.checkpoint_reached.disconnect(listen)
	PortraitState.reset_run()
	level.free()
	await _frames(2)


## The level 1 gate keeper: slain -> back after the delay; petrified -> his statue
## stands, no new keeper; statue shattered -> back after the delay; a checkpoint does
## not make him permanent.
func _test_gate_keeper() -> void:
	var level: LevelBase = (load(LEVEL_1) as PackedScene).instantiate()
	add_child(level)
	await _frames(2)
	var keeper: Enemy = level.get_node("GateKeeper")
	_check(keeper.gate_keeper, "level 1 GateKeeper is marked gate_keeper")
	# His start, from the level file (he may have stepped since _ready).
	var home: Vector2 = Vector2.INF
	for slot: Dictionary in level._enemy_slots:
		if slot["template"].gate_keeper:
			home = (slot["template"] as Node2D).position
	keeper._die()
	await _seconds(Balance.GATE_KEEPER_RESPAWN_S * 0.5)
	_check(_keepers(level).is_empty(), "no keeper during the respawn delay")
	await _seconds(Balance.GATE_KEEPER_RESPAWN_S * 0.5 + 0.2)
	var back: Array = _keepers(level)
	_check(back.size() == 1 and (back[0] as Node2D).position.distance_to(home) < Balance.BL, "a slain keeper walks back in at his start")
	Events.checkpoint_reached.emit(Vector2.ZERO)  # must not make him permanent
	var again: Enemy = back[0]
	again.set_physics_process(false)
	var again_id: int = again.get_instance_id()  # petrify frees him, so read it first
	again.petrify()
	await _frames(3)
	var statue: Statue = null
	for s: Node in get_tree().get_nodes_in_group(&"statues"):
		if s.get_meta(&"from_enemy", 0) == again_id:
			statue = s
	_check(statue != null, "the petrified keeper stands as a statue")
	await _seconds(Balance.GATE_KEEPER_RESPAWN_S + 0.2)
	_check(_keepers(level).is_empty(), "while his statue stands, no second keeper")
	statue.shatter()
	await _seconds(Balance.GATE_KEEPER_RESPAWN_S + 0.2)
	_check(_keepers(level).size() == 1, "after his statue shatters, the keeper comes back")
	level.free()
	await _frames(2)


## Level 1's layout after the ramp.
func _test_level_1_ramp() -> void:
	var level: LevelBase = (load(LEVEL_1) as PackedScene).instantiate()
	add_child(level)
	await _frames(1)
	var pool: Node2D = level.get_node("Pool")
	var archers: Array = level.get_children().filter(func(n: Node) -> bool: return n is Enemy and n.enemy_type == &"archer")
	var before_pool: Array = archers.filter(func(a: Node2D) -> bool: return a.position.x < pool.position.x)
	_check(before_pool.is_empty(), "no archer before the pool (%d)" % before_pool.size())
	var near_pool: Array = archers.filter(func(a: Node2D) -> bool: return a.position.distance_to(pool.position) <= Balance.ARCHER_RANGE_BL * Balance.BL)
	_check(near_pool.is_empty(), "the pool is out of every archer's range")
	var leapers: int = level.get_children().filter(func(n: Node) -> bool: return n is Enemy and n.enemy_type == &"leaper").size()
	_check(leapers == 1, "one leaper (%d)" % leapers)
	var checkpoints: int = level.get_children().filter(func(n: Node) -> bool: return n is Checkpoint).size()
	_check(checkpoints == 2, "two checkpoints (%d)" % checkpoints)
	var first: Node2D = archers[0] if not archers.is_empty() else null
	var cover: bool = false
	for n: Node in level.get_children():
		if first != null and n is Enemy and n.enemy_type == &"hoplite" and n.position.x < first.position.x \
				and first.position.x - n.position.x < Balance.ARCHER_RANGE_BL * Balance.BL:
			cover = true
	_check(cover, "the first archer has a hoplite in front of him to turn into cover")
	var plate: Node2D = level.get_node("GatePlate")
	var gate: Gate = level.get_node("ExitGate")
	_check(gate.position.x - plate.position.x >= 8 * Balance.TILE_SIZE, "the gate is too far from its plate to hold both")
	_check(gate.height_tiles * Balance.TILE_SIZE > Balance.BL * 3.0, "the gate is too tall to climb over from a statue")
	_check(level.get_node("LevelExit").position.x > gate.position.x, "the exit is behind the gate")
	level.free()
	await _frames(2)


## Hints and the pause legend: touch words after a touch, key words after a key press.
func _test_input_mode() -> void:
	var hint: KeyHint = (load("res://scenes/ui/key_hint.tscn") as PackedScene).instantiate()
	hint.actions = [&"run"]  # "run" has touch words (HINT_RUN_TOUCH)
	hint.keys = ["shift"]
	add_child(hint)
	await _frames(1)
	Controls.set_touch_mode(false)
	await _frames(1)
	var keys_words: String = hint._words
	_check(not hint._touch and keys_words == tr("HINT_RUN"), "keyboard: hint shows the key words")
	Controls.set_touch_mode(true)
	await _frames(1)
	_check(hint._touch and hint._words == tr("HINT_RUN_TOUCH"), "first touch: hint switches to touch words")
	Controls.set_touch_mode(false)
	await _frames(1)
	_check(not hint._touch and hint._words == keys_words, "key press: hint switches back")
	# Real input events drive the switch.
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	Input.parse_input_event(touch)
	await _idle_frames(3)
	_check(Controls.touch_mode, "a screen touch turns touch mode on")
	var key := InputEventKey.new()
	key.keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	await _idle_frames(3)
	_check(not Controls.touch_mode, "a key press turns it off")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	Controls.set_touch_mode(true)
	Input.parse_input_event(pad)
	await _idle_frames(3)
	_check(not Controls.touch_mode, "a gamepad button turns it off too")
	key.pressed = false
	Input.parse_input_event(key)
	pad.pressed = false
	Input.parse_input_event(pad)
	hint.free()
	# Pause legend: its hints follow the mode too (they listen to Controls themselves).
	# GameFlow builds the one PauseMenu at start-up; use that one.
	var menu: PauseMenu = GameFlow.get_children().filter(func(n: Node) -> bool: return n is PauseMenu)[0]
	Controls.set_touch_mode(false)
	await _frames(1)
	var legend: Array = menu._legend
	_check(not legend.is_empty() and legend.all(func(h: KeyHint) -> bool: return not h._touch), "pause legend shows keys after a key press")
	Controls.set_touch_mode(true)
	await _frames(1)
	var all_touch: bool = true
	for h: KeyHint in legend:
		var touch_key: String = h.label_key + "_TOUCH"
		var has_touch_words: bool = tr(touch_key) != touch_key
		if not h._touch or (has_touch_words and h._words != tr(touch_key)):
			all_touch = false
	_check(all_touch, "pause legend switches to touch wording on a touch")
	Controls.set_touch_mode(false)
	await _frames(1)
	_check(legend.all(func(h: KeyHint) -> bool: return not h._touch), "pause legend switches back to keys")


## Live (not dying, not stone, not freed) gate keepers in the level.
func _keepers(level: Node) -> Array:
	var found: Array = []
	for n: Node in level.get_children():
		if n is Enemy and n.gate_keeper and not n.is_queued_for_deletion() and not n._dying and not n._petrified:
			found.append(n)
	return found


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Idle (process) frames: input events parsed by a test are delivered once per idle
## frame, and several physics frames can pass in one idle frame when running headless.
func _idle_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seconds(s: float) -> void:
	await _frames(int(ceil(s * Engine.physics_ticks_per_second)))


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_failures += 1
