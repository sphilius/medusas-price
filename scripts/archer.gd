## archer.gd (root script of scenes/enemies/archer.tscn)
## Purpose: the ledge archer. Stands still. When Medusa is within ARCHER_RANGE_BL and
## in line of sight (nothing in the world or a statue between them), it faces her and
## draws for ARCHER_DRAW_TIME with a gold glint on the arrowhead, then looses an arrow
## (scenes/projectiles/arrow.tscn) on a ballistic arc that leads her a little. Then it
## waits ARCHER_COOLDOWN seconds. Losing sight mid-draw lowers the bow. A whip hit
## also breaks the draw. Set eye_shading on the scene for the slow-to-petrify variant.
## v2 fair fight (DEVLOG D-020): the glint grows through the draw and flashes just
## before release, every shot carries a small seeded aim error, and he will not loose
## an arrow whose arc would hit a wall or a statue first: he holds the draw instead,
## so standing behind a statue is real cover.
extends Enemy

enum State { IDLE, DRAW, COOLDOWN }

const ARROW_SCENE: PackedScene = preload("res://scenes/projectiles/arrow.tscn")

## The current behaviour. Assigning it also updates the animation (the setter runs
## _animate), so every `state = ...` line in this script changes the pose too.
var state: State = State.IDLE:
	set(value):
		state = value
		_animate()
## Seconds left in the current DRAW or COOLDOWN.
var _timer: float = 0.0
## Random numbers for the aim error. Seeded in _ready, so the same level plays the same.
var _rng := RandomNumberGenerator.new()
## This draw's aim error in px (NAN = not picked yet).
var _aim_error: float = NAN

@onready var _glint: Polygon2D = $Glint


## _ready runs once when the archer enters the scene. super._ready() runs Enemy's setup
## first (collision layers, contact zone); then we style the gold glint.
func _ready() -> void:
	super._ready()
	_glint.color = Color(Balance.COLOR_GOLD, Balance.GLINT_ALPHA)
	_glint.polygon = SpriteKit.sparkle(Balance.ARCHER_GLINT_ART_RADIUS)
	_glint.scale = Vector2.ONE * (Balance.ARCHER_GLINT_SIZE / Balance.ARCHER_GLINT_ART_RADIUS)
	_glint.visible = false
	_place_glint()
	# Seed from a fixed number plus where he stands, so two archers miss differently.
	_rng.seed = Balance.ARCHER_AIM_SEED + int(global_position.x) * 31 + int(global_position.y)
	# The bow is part of the sprite art, so the placeholder bow line goes.
	var bow := visual.get_node_or_null("Bow") as CanvasItem
	if bow != null and sprite != null:
		bow.visible = false


## _physics_process runs every physics tick (delta = seconds since the last one). It
## applies gravity, handles the whip stagger, then runs whichever state we are in.
func _physics_process(delta: float) -> void:
	apply_gravity(delta)
	if tick_stagger(delta):
		move_and_slide()  # a staggered archer is harmless
		return
	velocity.x = 0.0
	match state:
		State.IDLE: _idle()
		State.DRAW: _draw_bow(delta)
		State.COOLDOWN: _cooldown(delta)
	move_and_slide()
	check_contact()


## IDLE: wait until Medusa is in range with a clear view, then start drawing.
func _idle() -> void:
	var player: Player = find_player()
	if not _can_see(player):
		return
	_face(player)
	state = State.DRAW
	_timer = Balance.ARCHER_DRAW_TIME
	_glint.visible = true
	_update_glint()


## DRAW: hold the bow back (gold glint) for ARCHER_DRAW_TIME, then fire. Named
## _draw_bow because Godot already has a built-in _draw() for custom drawing.
func _draw_bow(delta: float) -> void:
	var player: Player = find_player()
	if not _can_see(player):
		_lower_bow()
		return
	_face(player)
	_timer -= delta
	# Reach for an arrow, nock it, then full draw, each a third of the draw time.
	var drawn: float = 1.0 - _timer / Balance.ARCHER_DRAW_TIME
	SpriteKit.play(sprite, &"reach" if drawn < 1.0 / 3.0 else (&"nock" if drawn < 2.0 / 3.0 else &"draw"))
	_update_glint()
	if _timer <= 0.0:
		# Fully drawn. If the arc is blocked (a statue in the way), keep holding: the
		# glint stays lit and he fires the moment she steps out of cover.
		_timer = 0.0
		var launch: Vector2 = _aim(player)
		if not _arc_clear(_muzzle(), launch, player.global_position):
			return
		_fire(launch)
		_glint.visible = false
		state = State.COOLDOWN
		_timer = Balance.ARCHER_COOLDOWN


## COOLDOWN: do nothing until the pause between shots is over.
func _cooldown(delta: float) -> void:
	_timer -= delta
	# The open-handed release pose first, then lowering the bow.
	if Balance.ARCHER_COOLDOWN - _timer >= Balance.ARCHER_RELEASE_POSE_S:
		SpriteKit.play(sprite, &"cooldown")
	if _timer <= 0.0:
		state = State.IDLE


## A whip hit drops the draw (no shot, no cooldown: he has to start over).
## Parry window: the bow is drawn (only reachable by a lash from close in).
func is_telegraphing() -> bool:
	return state == State.DRAW


func _on_staggered() -> void:
	_lower_bow()


## Abort a draw: back to IDLE with the glint off (the next draw picks a new aim error).
func _lower_bow() -> void:
	state = State.IDLE
	_glint.visible = false
	_aim_error = NAN


## Player in range and nothing from the world or a statue between the eyes.
func _can_see(player: Player) -> bool:
	if player == null:
		return false
	if global_position.distance_to(player.global_position) > Balance.ARCHER_RANGE_BL * Balance.BL:
		return false
	var query := PhysicsRayQueryParameters2D.create(_muzzle(), player.global_position,
			Balance.PHYS_WORLD | Balance.PHYS_STATUES)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Turn toward Medusa (and move the glint to the new side).
func _face(player: Player) -> void:
	var dir: int = 1 if player.global_position.x > global_position.x else -1
	if dir != facing:
		set_facing(dir)
		_place_glint()


## Where the arrow leaves the bow, in world space.
func _muzzle() -> Vector2:
	return global_position + Vector2(facing * Balance.ARCHER_MUZZLE.x, Balance.ARCHER_MUZZLE.y)


## The glint sits on the arrowhead. It lives outside Visual (the gaze tints Visual),
## so it is flipped by hand.
func _place_glint() -> void:
	_glint.position = Vector2(facing * Balance.ARCHER_MUZZLE.x, Balance.ARCHER_MUZZLE.y)


## The glint grows from START to END scale over the draw and turns fully opaque for
## the last ARCHER_GLINT_FLASH_S seconds, the "it is coming now" cue.
func _update_glint() -> void:
	var drawn: float = clampf(1.0 - _timer / Balance.ARCHER_DRAW_TIME, 0.0, 1.0)
	var grow: float = lerpf(Balance.ARCHER_GLINT_START_SCALE, Balance.ARCHER_GLINT_END_SCALE, drawn)
	_glint.scale = Vector2.ONE * (Balance.ARCHER_GLINT_SIZE / Balance.ARCHER_GLINT_ART_RADIUS) * grow
	var alpha: float = 1.0 if _timer <= Balance.ARCHER_GLINT_FLASH_S else Balance.GLINT_ALPHA
	_glint.color = Color(Balance.COLOR_GOLD, alpha)


## Work out the launch velocity for a shot at where Medusa will be. Flight time comes
## from the straight-line distance and ARROW_SPEED; her horizontal motion over that time
## is added (scaled by ARCHER_LEAD, "slightly"), then a random aim error of up to
## ARCHER_AIM_ERROR_BL left or right. The launch velocity cancels gravity's drop over
## the flight: v = d / t - g * t / 2 on y, d / t on x.
## The error is drawn once per draw (_aim_error), so holding the draw keeps the same aim.
func _aim(player: Player) -> Vector2:
	if is_nan(_aim_error):
		_aim_error = _rng.randf_range(-1.0, 1.0) * Balance.ARCHER_AIM_ERROR_BL * Balance.BL
	var from: Vector2 = _muzzle()
	var target: Vector2 = player.global_position
	var t: float = from.distance_to(target) / Balance.ARROW_SPEED
	# Two passes: the lead changes the distance, so the flight time shifts a little.
	for i in 2:
		var lead := Vector2(player.velocity.x * t * Balance.ARCHER_LEAD + _aim_error, 0.0)
		t = maxf(from.distance_to(player.global_position + lead) / Balance.ARROW_SPEED, 0.05)
		target = player.global_position + lead
	var d: Vector2 = target - from
	return Vector2(d.x / t, d.y / t - 0.5 * Balance.ARROW_GRAVITY * t)


## Trace the arrow's arc in small time steps (the same physics the arrow uses) and
## ray-cast each step against walls and statues. True when nothing solid is hit before
## the arc reaches Medusa's side of the shot (her x position).
func _arc_clear(from: Vector2, launch: Vector2, target: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	var pos: Vector2 = from
	var vel: Vector2 = launch
	var dt: float = Balance.ARCHER_ARC_STEP_S
	var t: float = 0.0
	while t < Balance.ARROW_MAX_FLIGHT:
		vel.y += Balance.ARROW_GRAVITY * dt
		var next: Vector2 = pos + vel * dt
		var query := PhysicsRayQueryParameters2D.create(pos, next,
				Balance.PHYS_WORLD | Balance.PHYS_STATUES)
		if not space.intersect_ray(query).is_empty():
			return false
		# Past her (in the direction of flight): the rest of the arc does not matter.
		if signf(next.x - target.x) == signf(launch.x) and launch.x != 0.0:
			return true
		pos = next
		t += dt
	return true


## Loose an arrow with the launch velocity from _aim, then forget the aim error so the
## next draw picks a new one.
func _fire(launch: Vector2) -> void:
	_aim_error = NAN
	var from: Vector2 = _muzzle()
	Fx.play(&"arrow")
	var arrow: Arrow = ARROW_SCENE.instantiate()
	# The arrow belongs to the level, not the archer, so it outlives him.
	get_parent().add_child(arrow)
	arrow.global_position = from
	arrow.launch(launch)


## Pose for the current state (called by the state setter and by Enemy on stagger).
## DRAW and COOLDOWN step through their poses in _draw_bow / _cooldown.
func _animate() -> void:
	if is_staggered():
		SpriteKit.play(sprite, &"stagger")
		return
	match state:
		State.IDLE:
			SpriteKit.play(sprite, &"idle")
		State.DRAW:
			SpriteKit.play(sprite, &"reach")
		State.COOLDOWN:
			SpriteKit.play(sprite, &"release")
