@tool
class_name Pentagram
extends Node3D
## The final room's teleport pentagram on the floor (SDD 11). Moonlight yellow with the star it can be used, by a press
## beside or on it ([method is_in_reach]), never by stepping on it; it is dark red while the boss is there. Before he is
## summoned it looks just like the way home: the trap (ADR the-boss-is-summoned-by-pressing-the-pentagram). What a press
## does is the host's business.
## `way_home.tscn` is the small one where she arrives, in every room between the first and the final one ([WayHome]).

const STAR_SCENE: PackedScene = preload("res://core/world/interaction_star.tscn")

@export_range(0.5, 6.0, 0.1) var radius: float = 1.8
## How far beyond the drawing the witch can stand and still use it, in metres.
@export_range(0.0, 3.0, 0.05) var reach_margin: float = 0.3
## Height of its star over the floor, in metres.
@export_range(0.0, 2.0, 0.05) var star_height: float = 0.25
## Dark red while the boss is there (danger), Moonlight yellow while it can be used. Each is drawn at its own size. One
## that is always usable outside fights has no dormant drawing.
@export var dormant_art: SceneryArt = preload("res://data/dungeon/scenery/boss/pentagram_dormant.tres")
@export var active_art: SceneryArt = preload("res://data/dungeon/scenery/boss/pentagram_active.tres")
## The glow on the floor while it is active.
@export var glow: GlowLook = preload("res://data/dungeon/scenery/glows/pentagram.tres")
## The glow leaves for a fight and comes back with the decorations, as the star always does.
@export var glow_leaves_in_fight: bool = false

var _active: bool = false
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _reach: Area3D
var _glow: GlowSprite
var _star: InteractionStar


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = _art().size_metres()
	_mesh.mesh = plane
	_mesh.position = Vector3(0, 0.03, 0)
	_mat = StandardMaterial3D.new()
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh, false, Node.INTERNAL_MODE_FRONT)
	_reach = Area3D.new()
	_reach.collision_layer = 0
	_reach.collision_mask = WorldLayers.WITCH
	_reach.monitorable = false
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius + reach_margin
	cyl.height = 2.0
	col.shape = cyl
	col.position = Vector3(0, 1.0, 0)
	_reach.add_child(col)
	add_child(_reach, false, Node.INTERNAL_MODE_FRONT)
	_glow = GlowSprite.new()
	_glow.look = glow
	if glow_leaves_in_fight:
		_glow.add_to_group(FightFader.DECOR_GROUP)
	add_child(_glow, false, Node.INTERNAL_MODE_FRONT)
	# Over the far right of the drawing. The pentagram stays in a fight, its star leaves with the decorations.
	_star = STAR_SCENE.instantiate() as InteractionStar
	_star.position = Vector3(radius * 0.7, star_height, -radius * 0.7)
	_star.add_to_group(FightFader.DECOR_GROUP)
	add_child(_star, false, Node.INTERNAL_MODE_FRONT)
	_refresh()


## Yellow, with its star, and it can be used; else dark red.
func set_active(active: bool) -> void:
	_active = active
	_refresh()


func is_active() -> bool:
	return _active


## The witch can press interact on it from where she stands (only while it is active).
func is_in_reach(body: Node3D) -> bool:
	return _active and _reach != null and _reach.overlaps_body(body)


func _art() -> SceneryArt:
	return active_art if _active or dormant_art == null else dormant_art


func _refresh() -> void:
	if _mat == null:
		return
	_mat.albedo_texture = SceneryLook.texture_of(_art())
	_glow.lit = _active
	_star.usable = _active
