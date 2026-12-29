class_name ClusterField
extends Node3D
## The low clusters of grass, mushrooms and pebbles on a room's floor ([ClusterSet], placed by the node-free
## [ClusterPlan]). Only to look at, no collision. One MultiMesh per drawing, whose tips sway and bend away from the witch,
## and one for their ground shadows; all of it leaves in a fight ([constant FightFader.DECOR_GROUP]).

## The tallest drawing shown, in pixels: below knee height.
const MAX_HEIGHT := 12
## Clear columns at each side of a drawing for its swaying rows (the shader's PAD).
const PAD := 3
## Metres kept clear in front of a door and around what stands in the room.
const DOOR_CLEAR := 1.2
const SPOT_CLEAR := 0.8
const ENEMY_CLEAR := 0.7
const SPAWN_CLEAR := 0.8
const WELL_CLEAR := 1.3
const CENTREPIECE_CLEAR := 1.6
const PENTAGRAM_CLEAR := 2.0
## A drawing narrower than this, in pixels, is too small to need a shadow of its own.
const MIN_SHADOW_WIDTH := 15
## The witch's speed in metres per second at which the tufts rustle fully.
const RUSTLE_SPEED := 2.0
const SHADER: Shader = preload("res://features/dungeon/world/cluster_sway.gdshader")

## A drawing -> its sheet of the three infections.
static var _sheets: Dictionary[SceneryArt, Texture2D] = {}

var _witch: Node3D
var _witch_was := Vector3.ZERO
var _motion: float = 0.0
var _placements: Array[ClusterPlan.Placement] = []


func _init() -> void:
	name = &"ClusterField"
	add_to_group(FightFader.DECOR_GROUP)
	set_process(false)


## Replaces what the last room had with [param context]'s.
func build(context: SceneryContext) -> void:
	clear()
	var rules: ClusterSet = context.biome.clusters if context.biome != null else null
	if rules == null:
		return
	var plants: Array[SceneryArt] = _low(rules.pieces)
	var stones: Array[SceneryArt] = _low(rules.stones)
	_placements = ClusterPlan.plan(context.floors, _blocked(context), clear_circles(context), rules, plants.size(),
			stones.size(), context.seed_value)
	if _placements.is_empty():
		return
	## Drawing -> its placements.
	var by_art: Dictionary[SceneryArt, Array] = {}
	for placement: ClusterPlan.Placement in _placements:
		var art: SceneryArt = stones[placement.piece] if placement.stone else plants[placement.piece]
		if not by_art.has(art):
			by_art[art] = []
		by_art[art].append(placement)
	var lean: Basis = SceneryLook.lean_basis()
	for art: SceneryArt in by_art:
		var size: Vector2 = art.size_metres() + Vector2(2.0 * PAD / SceneryArt.PIXELS_PER_METRE, 0.0)
		var multi: MultiMesh = _multimesh(SceneryLook.quad(size), by_art[art].size(), true)
		var i: int = 0
		for placement: ClusterPlan.Placement in by_art[art]:
			multi.set_instance_transform(i, Transform3D(lean, Vector3(placement.at.x, 0.0, placement.at.y)))
			# A phase that differs between neighbours.
			var phase: float = placement.at.x * 2.3 + placement.at.y * 3.7
			multi.set_instance_custom_data(i, Color(context.infection_at(placement.at), phase,
					0.0 if placement.stone else 1.0, 0.0))
			i += 1
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"art", _sheet(art))
		material.set_shader_parameter(&"brightness", context.wall_brightness())
		material.set_shader_parameter(&"sway_pixels", rules.sway_pixels)
		material.set_shader_parameter(&"sway_speed", rules.sway_speed)
		material.set_shader_parameter(&"push_pixels", rules.push_pixels)
		material.set_shader_parameter(&"push_radius", rules.push_radius)
		_add(String(art.id).to_pascal_case(), multi, material)
	_add_shadows(plants, stones)
	_witch = context.witch
	if _witch != null:
		_witch_was = _witch.global_position
		set_process(true)


func clear() -> void:
	set_process(false)
	_witch = null
	_motion = 0.0
	_placements.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


## Where the drawings of the loaded room stand.
func get_placements() -> Array[ClusterPlan.Placement]:
	return _placements


## Draws one of each of its materials under [param holder], so their shaders are compiled ahead of play. Returns the
## materials to keep.
static func warm_up(holder: Node3D, at: Vector3, facing: Basis) -> Array[Material]:
	var art := SceneryArt.new()
	art.size_px = Vector2i(8, 8)
	var sway := ShaderMaterial.new()
	sway.shader = SHADER
	sway.set_shader_parameter(&"art", SceneryLook.texture_of(art))
	var shadow: StandardMaterial3D = _shadow_material(SceneryLook.texture_of(art))
	var kept: Array[Material] = [sway, shadow]
	for material: Material in kept:
		var multi: MultiMesh = _multimesh(SceneryLook.quad(Vector2.ONE * 0.2), 1, material == sway)
		multi.set_instance_transform(0, Transform3D.IDENTITY)
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(node)
		node.global_transform = Transform3D(facing, at)
	return kept


func _process(delta: float) -> void:
	if not is_instance_valid(_witch) or delta <= 0.0:
		return
	var at: Vector3 = _witch.global_position
	var walking: float = clampf(at.distance_to(_witch_was) / delta / RUSTLE_SPEED, 0.0, 1.0)
	_witch_was = at
	# The rustle dies away after she stops.
	_motion = maxf(walking, _motion - delta * 1.5)
	for child: Node in get_children():
		var material := (child as MultiMeshInstance3D).material_override as ShaderMaterial
		if material != null:
			material.set_shader_parameter(&"witch_at", at)
			material.set_shader_parameter(&"witch_motion", _motion)


func _add(node_name: String, multi: MultiMesh, material: Material) -> void:
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## The smallest ground shadow under every drawing wide enough, one MultiMesh for the room.
func _add_shadows(plants: Array[SceneryArt], stones: Array[SceneryArt]) -> void:
	var shaded: Array[ClusterPlan.Placement] = _placements.filter(func(p: ClusterPlan.Placement) -> bool:
			return (stones if p.stone else plants)[p.piece].pixel_size().x >= MIN_SHADOW_WIDTH)
	if shaded.is_empty():
		return
	var texture: Texture2D = GroundShadow.TEXTURES[0]
	var size: Vector2 = texture.get_size() / GroundShadow.PIXELS_PER_METRE
	var mesh := QuadMesh.new()
	mesh.size = size
	mesh.orientation = PlaneMesh.FACE_Y
	var multi: MultiMesh = _multimesh(mesh, shaded.size(), false)
	for i: int in shaded.size():
		var at: Vector2 = shaded[i].at
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(at.x, GroundShadow.HEIGHT, at.y)))
	_add("Shadows", multi, _shadow_material(texture))


static func _multimesh(mesh: Mesh, count: int, custom: bool) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = custom
	multi.mesh = mesh
	multi.instance_count = count
	return multi


## As [GroundShadow] draws its own.
static func _shadow_material(sheet: Texture2D) -> StandardMaterial3D:
	var material: StandardMaterial3D = SceneryLook.flat_material(sheet)
	material.vertex_color_use_as_albedo = false
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.render_priority = GroundShadow.PRIORITY
	return material


static func _low(arts: Array[SceneryArt]) -> Array[SceneryArt]:
	var found: Array[SceneryArt] = []
	found.assign(arts.filter(func(art: SceneryArt) -> bool:
			return art != null and not art.is_placeholder() and art.pixel_size().y <= MAX_HEIGHT))
	return found


static func _sheet(art: SceneryArt) -> Texture2D:
	if _sheets.has(art):
		return _sheets[art]
	var size: Vector2i = art.pixel_size()
	var width: int = size.x + 2 * PAD
	var sheet := Image.create_empty(width * 3, size.y, false, Image.FORMAT_RGBA8)
	for infection: int in 3:
		var image: Image = SceneryLook.image_of(art.texture_at(infection))
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, size), Vector2i(width * infection + PAD, 0))
	_sheets[art] = ImageTexture.create_from_image(sheet)
	return _sheets[art]


## Walls, and the way in front of each door.
static func _blocked(context: SceneryContext) -> Array[Rect2]:
	return context.walls + ways_and_finds(context)


## The way in front of each door, and the walk-in finds.
static func ways_and_finds(context: SceneryContext) -> Array[Rect2]:
	var blocked: Array[Rect2] = []
	for door: ExitDoor in context.doors:
		blocked.append(door.plug_rect().grow(DOOR_CLEAR))
	if context.layout != null:
		for found: Node in context.layout.find_all(WalkInFind):
			blocked.append_array((found as WalkInFind).world_covers())
	return blocked


## What a small drawing keeps clear of: spawn, spots, enemies, features and props (x, z, radius).
static func clear_circles(context: SceneryContext) -> Array[Vector3]:
	var circles: Array[Vector3] = [Vector3(context.spawn.x, context.spawn.y, SPAWN_CLEAR)]
	for spot: GatheringSpot in context.spots:
		circles.append(_circle(spot, SPOT_CLEAR))
	for enemy: WorldEnemy in context.enemies:
		circles.append(_circle(enemy, ENEMY_CLEAR))
	if context.well != null:
		circles.append(_circle(context.well, WELL_CLEAR))
	if context.centrepiece != null:
		circles.append(_circle(context.centrepiece, CENTREPIECE_CLEAR))
	if context.pentagram != null:
		circles.append(_circle(context.pentagram, PENTAGRAM_CLEAR))
	# No tuft across the foot of a prop.
	if context.layout != null:
		for found: Node in context.layout.find_all(PlaceholderBillboard):
			var prop := found as PlaceholderBillboard
			circles.append(_circle(prop, prop.block_size.x * prop.art_scale * 0.5))
	return circles


static func _circle(node: Node3D, radius: float) -> Vector3:
	return Vector3(node.global_position.x, node.global_position.z, radius)
