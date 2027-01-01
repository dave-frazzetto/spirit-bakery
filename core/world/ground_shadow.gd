class_name GroundShadow
extends MeshInstance3D
## The hard-edged, see-through shadow on the floor under a standing thing (ADR
## dungeon-art-on-the-platform-is-flat-unlit-pixel-sprites-in-the-3d-world). Opt-in: [method attach] puts one under a
## node whose origin is at its foot. It is a child, so it hides and fades ([FightFader]) with its owner, but it stays on
## the ground while the owner hops and is gone once a [PlaceholderBillboard] has died.

## Height over the floor: above its overlays (0.014), below the pentagram (0.03) and the glow pools (0.035).
const HEIGHT := 0.02
## Drawn before the glow pools (-2) and the edge fog (-1).
const PRIORITY := -3
## The five drawn sizes, narrowest first (`data/dungeon/scenery/shared/shadow_*`).
const TEXTURES: Array[Texture2D] = [
	preload("res://assets/art/dungeon/shadows/shadow_16x6.png"),
	preload("res://assets/art/dungeon/shadows/shadow_24x8.png"),
	preload("res://assets/art/dungeon/shadows/shadow_32x12.png"),
	preload("res://assets/art/dungeon/shadows/shadow_56x18.png"),
	preload("res://assets/art/dungeon/shadows/shadow_80x24.png"),
]
const PIXELS_PER_METRE := 32.0

static var _materials: Dictionary[Texture2D, StandardMaterial3D] = {}
static var _meshes: Dictionary[Texture2D, QuadMesh] = {}

## How far behind its thing's origin the middle lies, in metres.
var _back: float = 0.0


## Puts a shadow under [param thing], in the drawn size closest to [param width_m] (0: the width of a
## [PlaceholderBillboard]'s art), its middle [param back_m] metres behind the thing's origin: a wide round thing touches
## the ground with its front edge there, and floats over a shadow that reaches out in front of it. [param drawing] is a
## shadow of the thing's own instead of one of the five. A thing has one shadow: calling again only changes its look and
## place.
static func attach(thing: Node3D, width_m: float = 0.0, back_m: float = 0.0, drawing: Texture2D = null) -> GroundShadow:
	if thing == null:
		return null
	var width: float = width_m
	if width <= 0.0:
		var billboard := thing as PlaceholderBillboard
		width = billboard.block_size.x * billboard.art_scale if billboard != null else 1.0
	var shadow: GroundShadow = of(thing)
	if shadow == null:
		shadow = GroundShadow.new()
		shadow.name = &"GroundShadow"
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow.top_level = true
		thing.add_child(shadow, false, Node.INTERNAL_MODE_BACK)
	shadow._set_texture(drawing if drawing != null else texture_for(width))
	shadow._back = back_m
	shadow._follow()
	return shadow


## The shadow [method attach] put under [param thing], or null.
static func of(thing: Node) -> GroundShadow:
	for child: Node in thing.get_children(true):
		if child is GroundShadow:
			return child as GroundShadow
	return null


## The drawn size closest to [param width_m].
static func texture_for(width_m: float) -> Texture2D:
	var best: Texture2D = TEXTURES[0]
	for texture: Texture2D in TEXTURES:
		if absf(texture.get_width() / PIXELS_PER_METRE - width_m) < absf(best.get_width() / PIXELS_PER_METRE - width_m):
			best = texture
	return best


## Draws one under [param holder] so its material is compiled ahead of play. Returns the materials to keep.
static func warm_up(holder: Node3D, at: Vector3, facing: Basis) -> Array[Material]:
	var mesh := MeshInstance3D.new()
	mesh.mesh = _mesh_of(TEXTURES[0])
	mesh.material_override = _material_of(TEXTURES[0])
	holder.add_child(mesh)
	mesh.global_transform = Transform3D(facing * Basis(Vector3.RIGHT, PI * 0.5), at)
	return [mesh.material_override]


func _process(_delta: float) -> void:
	_follow()


func _set_texture(texture: Texture2D) -> void:
	mesh = _mesh_of(texture)
	material_override = _material_of(texture)


func _follow() -> void:
	var thing := get_parent() as Node3D
	if thing == null or not thing.is_inside_tree():
		return
	var billboard := thing as PlaceholderBillboard
	visible = billboard == null or not billboard.is_dead()
	var at: Vector3 = thing.global_position
	var under := Vector3(at.x, HEIGHT, at.z - _back)
	if global_position != under:
		global_position = under


static func _mesh_of(texture: Texture2D) -> QuadMesh:
	if not _meshes.has(texture):
		var quad := QuadMesh.new()
		quad.size = texture.get_size() / PIXELS_PER_METRE
		quad.orientation = PlaneMesh.FACE_Y
		_meshes[texture] = quad
	return _meshes[texture]


## A plain material, so a [FightFader] fades it with its owner.
static func _material_of(texture: Texture2D) -> StandardMaterial3D:
	if not _materials.has(texture):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.render_priority = PRIORITY
		mat.albedo_texture = texture
		_materials[texture] = mat
	return _materials[texture]
