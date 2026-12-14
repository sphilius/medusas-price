## checkpoint.gd (root script of scenes/props/checkpoint.tscn)
## Purpose: a bronze brazier on solid ground. The first time Medusa reaches it, it
## lights (a gold flame and a warm glow) and becomes her death respawn, like a mirror
## pool but with no healing (Events.checkpoint_reached). Enemies she beat before it
## stay beaten after a death (level_base.gd treats it like a pool).
## All art is drawn from polygons here; no image file is needed.
## Place it with its origin on the floor surface; the trigger rises above that point.
class_name Checkpoint
extends Area2D

@onready var _trigger: CollisionShape2D = $Trigger
@onready var _bowl: Polygon2D = $Bowl
@onready var _stand: Polygon2D = $Stand
@onready var _flame: Polygon2D = $Flame
@onready var _light: PointLight2D = $Light

## True once Medusa has lit it (it stays lit for the rest of the level).
var lit: bool = false
## Seconds until the flame flickers to a new size.
var _next_flicker: float = 0.0


## _ready runs once when the brazier enters the level: sets up the trigger zone,
## draws the bowl, stand and (hidden) flame, and builds the glow.
func _ready() -> void:
	collision_layer = 0
	collision_mask = Balance.PHYS_PLAYER
	monitorable = false
	var zone := RectangleShape2D.new()
	zone.size = Vector2(Balance.CHECKPOINT_WIDTH_BL * Balance.BL, Balance.CHECKPOINT_HEIGHT_BL * Balance.BL)
	_trigger.shape = zone
	_trigger.position = Vector2(0.0, -zone.size.y * 0.5)
	var h: float = Balance.CHECKPOINT_STAND_HEIGHT
	var w: float = Balance.CHECKPOINT_BOWL_WIDTH
	# A tripod-like stand: a narrow column with a wider foot.
	_stand.polygon = PackedVector2Array([Vector2(-w * 0.35, 0.0), Vector2(w * 0.35, 0.0),
			Vector2(w * 0.1, -h * 0.2), Vector2(w * 0.08, -h), Vector2(-w * 0.08, -h), Vector2(-w * 0.1, -h * 0.2)])
	_stand.color = Balance.COLOR_BLACK
	# The bowl: wide at the rim, round at the bottom.
	var depth: float = Balance.CHECKPOINT_BOWL_DEPTH
	_bowl.polygon = PackedVector2Array([Vector2(-w * 0.5, -h - depth), Vector2(w * 0.5, -h - depth),
			Vector2(w * 0.35, -h - depth * 0.3), Vector2(w * 0.15, -h), Vector2(-w * 0.15, -h), Vector2(-w * 0.35, -h - depth * 0.3)])
	_bowl.color = Balance.CHECKPOINT_BRONZE
	var flame_h: float = Balance.CHECKPOINT_FLAME_HEIGHT
	_flame.polygon = PackedVector2Array([Vector2(-w * 0.35, 0.0), Vector2(-w * 0.15, -flame_h * 0.6),
			Vector2(0.0, -flame_h), Vector2(w * 0.15, -flame_h * 0.6), Vector2(w * 0.35, 0.0)])
	_flame.position = Vector2(0.0, -h - depth)
	_flame.color = Balance.COLOR_GOLD
	_flame.visible = false
	# The glow: a radial gradient from white in the middle to clear at the edge.
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	_light.texture = texture
	_light.texture_scale = Balance.CHECKPOINT_GLOW_RADIUS * 2.0 / 128.0
	_light.color = Balance.COLOR_GOLD
	_light.energy = Balance.CHECKPOINT_GLOW_ENERGY
	_light.position = _flame.position
	_light.enabled = false
	set_process(false)  # nothing to flicker until it is lit
	body_entered.connect(_on_body_entered)


## Medusa walked into the zone: light it (once) and tell everyone it is her new respawn.
func _on_body_entered(body: Node2D) -> void:
	if lit or not body is Player:
		return
	light()
	Events.checkpoint_reached.emit(global_position)


## Turn the flame and glow on. Public so a sim or a save can light it directly.
func light() -> void:
	lit = true
	_flame.visible = true
	_light.enabled = true
	_bowl.color = Balance.CHECKPOINT_BRONZE.lerp(Balance.COLOR_GOLD, Balance.CHECKPOINT_LIT_GLOW_MIX)
	set_process(true)


## _process runs every frame while lit: the flame grows and shrinks a little at
## CHECKPOINT_FLICKER_RATE times a second.
func _process(delta: float) -> void:
	_next_flicker -= delta
	if _next_flicker > 0.0:
		return
	_next_flicker = 1.0 / Balance.CHECKPOINT_FLICKER_RATE
	var k: float = 1.0 + randf_range(-Balance.CHECKPOINT_FLICKER, Balance.CHECKPOINT_FLICKER)
	_flame.scale = Vector2(1.0, k)
	_light.energy = Balance.CHECKPOINT_GLOW_ENERGY * k
