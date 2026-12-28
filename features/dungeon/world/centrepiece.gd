@tool
class_name Centrepiece
extends Node3D
## The heart of a perk room (SDD 10): campfire with tea and pastries, bubbling
## cauldron, altar with trickles of blood, or the blind spirit hanging in chains (shop). The witch walks up and presses
## interact; the room world reports it and the host opens the perk overlay.

@export var kind: MapNodeData.Kind = MapNodeData.Kind.CAMPFIRE:
	set(value):
		kind = value
		_rebuild()
## How close the witch must stand to use it, in metres.
@export_range(0.5, 5.0, 0.1) var interact_radius: float = 2.3
## The glow of the campfire and of the cauldron's brew; it goes out once the perk was used.
@export var campfire_glow: GlowLook = preload("res://data/dungeon/scenery/glows/campfire.tres")
@export var cauldron_glow: GlowLook = preload("res://data/dungeon/scenery/glows/cauldron.tres")

var _spent: bool = false
var _parts: Array[PlaceholderBillboard] = []
var _area: Area3D
var _glow: GlowSprite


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


## Greys the centrepiece out once its perk was used (once per visit).
func set_spent(spent: bool) -> void:
	_spent = spent
	for part: PlaceholderBillboard in _parts:
		part.set_dimmed(spent)
	if _glow != null:
		_glow.lit = not spent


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
	match kind:
		MapNodeData.Kind.CAMPFIRE:
			_add_part("campfire", Vector2(1.7, 1.3), Color(0.45, 0.25, 0.12), PlaceholderPainter.Decoration.FLAMES, Vector3.ZERO)
			_add_glow(campfire_glow, 0.65)
			_add_part("tea", Vector2(0.8, 0.7), Color(0.55, 0.4, 0.3), PlaceholderPainter.Decoration.TEA, Vector3(-1.6, 0, 0.4))
			_add_part("pastries", Vector2(1.1, 0.6), Color(0.6, 0.35, 0.45), PlaceholderPainter.Decoration.PASTRIES, Vector3(1.75, 0, 0.4))
		MapNodeData.Kind.CAULDRON:
			# Green dark, like every cauldron's brew.
			_add_part("cauldron", Vector2(1.9, 1.5), Color(0.059, 0.29, 0.271), PlaceholderPainter.Decoration.BUBBLES, Vector3.ZERO)
			_add_glow(cauldron_glow, 1.1)
		MapNodeData.Kind.ALTAR:
			_add_part("altar", Vector2(2.0, 1.4), Color(0.55, 0.52, 0.55), PlaceholderPainter.Decoration.BLOOD, Vector3.ZERO)
		MapNodeData.Kind.SHOP:
			# The giant blind spirit hangs on chains from the ceiling, feet off the floor.
			var chain := Color(0.42, 0.4, 0.44)
			_add_part("", Vector2(0.25, 3.2), chain, PlaceholderPainter.Decoration.CHAIN, Vector3(-1.1, 3.4, -0.05))
			_add_part("", Vector2(0.25, 3.2), chain, PlaceholderPainter.Decoration.CHAIN, Vector3(1.1, 3.4, -0.05))
			_add_part("blind spirit", Vector2(2.8, 3.0), Color(0.86, 0.82, 0.78), PlaceholderPainter.Decoration.BANDAGE, Vector3(0, 0.6, 0))
			_add_part("", Vector2(0.22, 1.2), chain, PlaceholderPainter.Decoration.CHAIN, Vector3(-0.6, -0.1, 0.05))
		_:
			_add_part("?", Vector2(1.0, 1.0), Color.GRAY, PlaceholderPainter.Decoration.NONE, Vector3.ZERO)
	set_spent(_spent)


## Hangs the glow on the newest part, its middle [param at_height] metres up.
func _add_glow(look: GlowLook, at_height: float) -> void:
	_glow = GlowSprite.new()
	_glow.look = look
	_glow.height = at_height
	_parts.back().add_child(_glow)


func _add_part(text: String, size: Vector2, part_color: Color, deco: PlaceholderPainter.Decoration, at: Vector3) -> void:
	var part := PlaceholderBillboard.new()
	part.eyes = false
	part.glow_proof = true
	part.label_text = text
	part.label_font_size = 56
	part.block_size = size
	part.color = part_color
	part.decoration = deco
	part.position = at
	add_child(part, false, Node.INTERNAL_MODE_FRONT)
	_parts.append(part)
