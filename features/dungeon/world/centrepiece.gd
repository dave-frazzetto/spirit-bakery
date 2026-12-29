@tool
class_name Centrepiece
extends Node3D
## The heart of a perk room (SDD 10): campfire with tea and pastries, bubbling
## cauldron, altar with trickles of blood, or the blind spirit hanging in chains (shop). The witch walks up and presses
## interact; the room world reports it and the host opens the perk overlay.

const STAR_SCENE: PackedScene = preload("res://core/world/interaction_star.tscn")

@export var kind: MapNodeData.Kind = MapNodeData.Kind.CAMPFIRE:
	set(value):
		kind = value
		_rebuild()
## How close the witch must stand to use it, in metres.
@export_range(0.5, 5.0, 0.1) var interact_radius: float = 2.3
## The glow of the campfire and of the cauldron's brew; it goes out once the perk was used.
@export var campfire_glow: GlowLook = preload("res://data/dungeon/scenery/glows/campfire.tres")
@export var cauldron_glow: GlowLook = preload("res://data/dungeon/scenery/glows/cauldron.tres")
## Moves the star of these two ([member InteractionStar.nudge_px]): closer to the flame, and from his hand to his shoulder.
@export var campfire_star_nudge_px: Vector2 = Vector2(-5, -6)
@export var spirit_star_nudge_px: Vector2 = Vector2(-13, -33)

## The drawings, each at its own size.
@export_group("Drawings")
@export var campfire_art: SceneryArt = preload("res://data/dungeon/scenery/shared/campfire.tres")
@export var campfire_spent_art: SceneryArt = preload("res://data/dungeon/scenery/shared/campfire_spent.tres")
@export var tea_art: SceneryArt = preload("res://data/dungeon/scenery/shared/tea.tres")
@export var pastries_art: SceneryArt = preload("res://data/dungeon/scenery/shared/pastries.tres")
@export var cauldron_art: SceneryArt = preload("res://data/dungeon/scenery/shared/cauldron.tres")
@export var altar_art: SceneryArt = preload("res://data/dungeon/scenery/shared/altar.tres")
@export var spirit_art: SceneryArt = preload("res://data/dungeon/scenery/shared/chained_spirit.tres")
@export var chain_long_art: SceneryArt = preload("res://data/dungeon/scenery/shared/chain_long.tres")
@export var chain_short_art: SceneryArt = preload("res://data/dungeon/scenery/shared/chain_short.tres")
## Where each long chain ends at the top: a root, since the open rooms have no ceiling.
@export var chain_end_art: SceneryArt = preload("res://data/dungeon/scenery/shared/chain_root_end.tres")
@export_group("")

var _spent: bool = false
## The campfire's own part (null in the other rooms): spent, it shows another drawing instead of greying out.
var _fire: PlaceholderBillboard
var _parts: Array[PlaceholderBillboard] = []
var _area: Area3D
var _glow: GlowSprite
var _star: InteractionStar


func _ready() -> void:
	add_to_group(FightFader.DECOR_GROUP)
	var body := StaticBody3D.new()
	body.collision_layer = WorldLayers.SOLID
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 2.0, 1.0)
	col.shape = box
	col.position = Vector3(0, 1.0, 0)
	body.add_child(col)
	add_child(body, false, Node.INTERNAL_MODE_FRONT)
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = WorldLayers.WITCH
	_area.monitorable = false
	var area_col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = interact_radius
	area_col.shape = sphere
	_area.add_child(area_col)
	add_child(_area, false, Node.INTERNAL_MODE_FRONT)
	_rebuild()


func is_in_reach(body: Node3D) -> bool:
	return _area != null and _area.overlaps_body(body)


## Greys the centrepiece out and takes its star once its perk was used (once per visit).
func set_spent(spent: bool) -> void:
	_spent = spent
	for part: PlaceholderBillboard in _parts:
		if part == _fire and campfire_spent_art != null and not campfire_spent_art.is_placeholder():
			SceneryLook.show_on(part, campfire_spent_art if spent else campfire_art)
		else:
			part.set_dimmed(spent)
	if _glow != null:
		_glow.lit = not spent
	if _star != null:
		_star.usable = not spent


func is_spent() -> bool:
	return _spent


func _rebuild() -> void:
	if not is_node_ready():
		return
	for part: PlaceholderBillboard in _parts:
		part.queue_free()
	_parts.clear()
	# Freed with the part it hangs on.
	_glow = null
	_star = null
	_fire = null
	match kind:
		MapNodeData.Kind.CAMPFIRE:
			_fire = _add_part("campfire", campfire_art, Vector2(1.7, 1.3), Color(0.45, 0.25, 0.12), PlaceholderPainter.Decoration.FLAMES, Vector3.ZERO)
			_add_glow(campfire_glow, 0.65)
			_add_star(campfire_star_nudge_px)
			_add_part("tea", tea_art, Vector2(0.8, 0.7), Color(0.55, 0.4, 0.3), PlaceholderPainter.Decoration.TEA, Vector3(-1.6, 0, 0.4))
			_add_part("pastries", pastries_art, Vector2(1.1, 0.6), Color(0.6, 0.35, 0.45), PlaceholderPainter.Decoration.PASTRIES, Vector3(1.75, 0, 0.4))
		MapNodeData.Kind.CAULDRON:
			# Green dark, like every cauldron's brew.
			_add_part("cauldron", cauldron_art, Vector2(1.9, 1.5), Color(0.059, 0.29, 0.271), PlaceholderPainter.Decoration.BUBBLES, Vector3.ZERO)
			_add_glow(cauldron_glow, 1.0)
			_add_star()
		MapNodeData.Kind.ALTAR:
			_add_part("altar", altar_art, Vector2(2.0, 1.4), Color(0.55, 0.52, 0.55), PlaceholderPainter.Decoration.BLOOD, Vector3.ZERO)
			_add_star()
		MapNodeData.Kind.SHOP:
			_add_shop()
		_:
			_add_part("?", null, Vector2(1.0, 1.0), Color.GRAY, PlaceholderPainter.Decoration.NONE, Vector3.ZERO)
	set_spent(_spent)


## The giant blind spirit hangs in chains, feet off the floor. Each part leans back about its own foot, so what hangs
## together is placed along that lean: the chains meet the shackles (1.1 m out, 2.6 m up the drawing).
func _add_shop() -> void:
	var chain := Color(0.42, 0.4, 0.44)
	var lean: Basis = SceneryLook.lean_basis()
	var spirit := Vector3(0, 0.6, 0)
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = spirit + lean * Vector3(1.1 * side, 2.55, -0.04)
		_add_part("", chain_long_art, Vector2(0.25, 3.2), chain, PlaceholderPainter.Decoration.CHAIN, foot)
		_add_part("", chain_end_art, Vector2(1.25, 1.0), chain, PlaceholderPainter.Decoration.NONE, foot + lean * Vector3(0, 2.95, 0.01))
	_add_part("blind spirit", spirit_art, Vector2(2.8, 3.0), Color(0.86, 0.82, 0.78), PlaceholderPainter.Decoration.BANDAGE, spirit)
	_add_star(spirit_star_nudge_px)
	_add_part("", chain_short_art, Vector2(0.22, 1.2), chain, PlaceholderPainter.Decoration.CHAIN, Vector3(-0.6, -0.1, 0.05))


## Hangs the glow on the newest part, its middle [param at_height] metres up.
func _add_glow(look: GlowLook, at_height: float) -> void:
	_glow = GlowSprite.new()
	_glow.look = look
	_glow.height = at_height
	_parts.back().add_child(_glow)


## Puts the "you can use this" star on the newest part.
func _add_star(nudge_px: Vector2 = Vector2.ZERO) -> void:
	_star = STAR_SCENE.instantiate() as InteractionStar
	_star.nudge_px = nudge_px
	_parts.back().add_child(_star)


func _add_part(text: String, art: SceneryArt, size: Vector2, part_color: Color, deco: PlaceholderPainter.Decoration,
		at: Vector3) -> PlaceholderBillboard:
	var part := PlaceholderBillboard.new()
	part.eyes = false
	part.glow_proof = true
	part.label_text = text
	part.label_font_size = 56
	part.block_size = size
	part.color = part_color
	part.decoration = deco
	part.position = at
	SceneryLook.show_on(part, art)
	add_child(part, false, Node.INTERNAL_MODE_FRONT)
	_parts.append(part)
	# What rests on the floor, and the spirit hanging over it, casts a shadow; chains do not.
	if art != chain_short_art and at.y == 0.0 or art == spirit_art:
		GroundShadow.attach(part, 0.0, art.shadow_back_metres() if art != null else 0.0)
	return part
