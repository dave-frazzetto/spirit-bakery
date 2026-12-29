@tool
class_name Pentagram
extends Node3D
## The final room's teleport pentagram on the floor (SDD 11): dim while the boss
## lives, glowing Moonlight yellow once it is beaten; stepping on it then ends the run.

const STAR_SCENE: PackedScene = preload("res://core/world/interaction_star.tscn")

@export_range(0.5, 6.0, 0.1) var radius: float = 1.8
## Height of its star over the floor, in metres.
@export_range(0.0, 2.0, 0.05) var star_height: float = 0.25
## Dark red while the boss lives (danger), Moonlight yellow once the way home is open. Each is drawn at its own size.
@export var dormant_art: SceneryArt = preload("res://data/dungeon/scenery/boss/pentagram_dormant.tres")
@export var active_art: SceneryArt = preload("res://data/dungeon/scenery/boss/pentagram_active.tres")
## The glow on the floor while it is active.
@export var glow: GlowLook = preload("res://data/dungeon/scenery/glows/pentagram.tres")

var _active: bool = false
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _trigger: Area3D
var _glow: GlowSprite
var _star: InteractionStar


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = dormant_art.size_metres()
	_mesh.mesh = plane
	_mesh.position = Vector3(0, 0.03, 0)
	_mat = StandardMaterial3D.new()
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh, false, Node.INTERNAL_MODE_FRONT)
	_trigger = Area3D.new()
	_trigger.collision_layer = 0
	_trigger.collision_mask = WorldLayers.WITCH
	_trigger.monitorable = false
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius * 0.7
	cyl.height = 2.0
	col.shape = cyl
	col.position = Vector3(0, 1.0, 0)
	_trigger.add_child(col)
	add_child(_trigger, false, Node.INTERNAL_MODE_FRONT)
	_glow = GlowSprite.new()
	_glow.look = glow
	add_child(_glow, false, Node.INTERNAL_MODE_FRONT)
	# Over the far right of the drawing. The pentagram stays in a fight, its star leaves with the decorations.
	_star = STAR_SCENE.instantiate() as InteractionStar
	_star.position = Vector3(radius * 0.7, star_height, -radius * 0.7)
	_star.add_to_group(FightFader.DECOR_GROUP)
	add_child(_star, false, Node.INTERNAL_MODE_FRONT)
	_refresh()


func set_active(active: bool) -> void:
	_active = active
	_refresh()


func is_active() -> bool:
	return _active


func is_witch_inside(body: Node3D) -> bool:
	return _active and _trigger != null and _trigger.overlaps_body(body)


func _refresh() -> void:
	if _mat == null:
		return
	_mat.albedo_texture = SceneryLook.texture_of(active_art if _active else dormant_art)
	_glow.lit = _active
	_star.usable = _active
