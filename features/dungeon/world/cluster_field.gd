class_name ClusterField
extends Node3D
## The low clusters of grass, mushrooms and pebbles on a room's floor ([ClusterSet], placed by the node-free
## [ClusterPlan]), and in a biome that has a [TallGrassSet] the patches of tall grass ([TallGrassPlan]) that cover the witch
## up to her hat. Only to look at: no collision, and enemies see over it. One MultiMesh per drawing, whose tips sway and bend
## away from the witch where she touches them and stand still elsewhere, and one for the ground shadows of each kind; all of
## it leaves in a fight ([constant FightFader.DECOR_GROUP]).

## The tallest low drawing shown, in pixels: below knee height.
const MAX_HEIGHT := 12
## Clear columns at each side of a drawing for its swaying rows (the shader's PAD).
const PAD := 3
## The same for tall grass: its tallest drawing (she stands about 36 pixels high, her hat stays clear) and its clear columns.
const MAX_TALL_HEIGHT := 26
const TALL_PAD := 7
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
## How much harder than under her steps the blades shake at a [method rustle]; it dies away in under two seconds.
const FOUND_RUSTLE := 2.5
const SHADER: Shader = preload("res://features/dungeon/world/cluster_sway.gdshader")

## A drawing -> its sheet of the three infections.
static var _sheets: Dictionary[SceneryArt, Texture2D] = {}

var _witch: Node3D
var _witch_was := Vector3.ZERO
var _motion: float = 0.0
## The drawings' own materials. A [FightFader] shows a copy for a while, then these again.
var _swaying: Array[ShaderMaterial] = []
var _placements: Array[ClusterPlan.Placement] = []
var _patches: Array[TallGrassPlan.Patch] = []


func _init() -> void:
	name = &"ClusterField"
	add_to_group(FightFader.DECOR_GROUP)
	set_process(false)


## Replaces what the last room had with [param context]'s.
func build(context: SceneryContext) -> void:
	clear()
	if context.biome == null:
		return
	var low: ClusterSet = context.biome.clusters
	var plants: Array[SceneryArt] = _drawn(low.pieces, MAX_HEIGHT) if low != null else ([] as Array[SceneryArt])
	var stones: Array[SceneryArt] = _drawn(low.stones, MAX_HEIGHT) if low != null else ([] as Array[SceneryArt])
	if low != null:
		_placements = ClusterPlan.plan(context.floors, _blocked(context), clear_circles(context), low, plants.size(),
				stones.size(), context.seed_value)
	var tall: TallGrassSet = context.biome.tall_grass
	if tall != null and (context.layout == null or context.layout.tall_grass):
		var blades: Array[SceneryArt] = _drawn(tall.pieces, MAX_TALL_HEIGHT)
		_patches = TallGrassPlan.plan(context.floors, context.walls, ways_and_finds(context), clear_circles(context), tall,
				blades.size(), plants.size(), context.seed_value + (context.layout.tall_grass_seed if context.layout != null else 0))
		_add_tall(blades, tall, context)
	if not _placements.is_empty():
		_add_low(plants, stones, low, context)
	_witch = context.witch
	if _witch != null and get_child_count() > 0:
		_witch_was = _witch.global_position
		_tell_drawings()
		set_process(true)


## The low clusters, those round the tall grass included; none among the tall blades.
func _add_low(plants: Array[SceneryArt], stones: Array[SceneryArt], rules: ClusterSet, context: SceneryContext) -> void:
	for patch: TallGrassPlan.Patch in _patches:
		_placements = _placements.filter(func(p: ClusterPlan.Placement) -> bool: return not patch.contains(p.at))
	for patch: TallGrassPlan.Patch in _patches:
		_placements.append_array(patch.rim)
	var art_of: Callable = func(p: ClusterPlan.Placement) -> SceneryArt: return (stones if p.stone else plants)[p.piece]
	_add_drawings(_placements, art_of, PAD, context, {&"sway_pixels": rules.sway_pixels, &"sway_speed": rules.sway_speed,
			&"push_pixels": rules.push_pixels, &"push_radius": rules.push_radius})
	_add_shadows(_placements.filter(func(p: ClusterPlan.Placement) -> bool:
			return (art_of.call(p) as SceneryArt).pixel_size().x >= MIN_SHADOW_WIDTH), &"Shadows")


## One mesh per tall drawing for all the patches of the room, and one for their shadows.
func _add_tall(blades: Array[SceneryArt], rules: TallGrassSet, context: SceneryContext) -> void:
	var placements: Array[ClusterPlan.Placement] = []
	for patch: TallGrassPlan.Patch in _patches:
		placements.append_array(patch.blades)
	if placements.is_empty():
		return
	# Nearest to the camera first: what stands behind them is then skipped, not painted over.
	placements.sort_custom(func(a: ClusterPlan.Placement, b: ClusterPlan.Placement) -> bool: return a.at.y > b.at.y)
	_add_drawings(placements, func(p: ClusterPlan.Placement) -> SceneryArt: return blades[p.piece], TALL_PAD, context,
			{&"sway_pixels": rules.sway_pixels, &"sway_speed": rules.sway_speed, &"push_pixels": rules.push_pixels,
			&"push_radius": rules.push_radius})
	# The shadows are see-through: only as many as lie side by side, or they would add up to black.
	var apart: Vector2 = GroundShadow.TEXTURES[0].get_size() / GroundShadow.PIXELS_PER_METRE
	var shaded: Array[ClusterPlan.Placement] = []
	for placement: ClusterPlan.Placement in placements:
		if not shaded.any(func(other: ClusterPlan.Placement) -> bool:
				var away: Vector2 = (other.at - placement.at).abs()
				return away.x < apart.x and away.y < apart.y):
			shaded.append(placement)
	_add_shadows(shaded, &"TallShadows")


## One MultiMesh for each drawing [param art_of] gives [param placements], swaying as [param movement] (shader uniforms) says.
func _add_drawings(placements: Array[ClusterPlan.Placement], art_of: Callable, pad: int, context: SceneryContext,
		movement: Dictionary[StringName, float]) -> void:
	## Drawing -> its placements.
	var by_art: Dictionary[SceneryArt, Array] = {}
	for placement: ClusterPlan.Placement in placements:
		var art: SceneryArt = art_of.call(placement)
		if not by_art.has(art):
			by_art[art] = []
		by_art[art].append(placement)
	var lean: Basis = SceneryLook.lean_basis()
	for art: SceneryArt in by_art:
		var size: Vector2 = art.size_metres() + Vector2(2.0 * pad / SceneryArt.PIXELS_PER_METRE, 0.0)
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
		material.set_shader_parameter(&"art", _sheet(art, pad))
		material.set_shader_parameter(&"pad", float(pad))
		material.set_shader_parameter(&"brightness", context.wall_brightness())
		for uniform: StringName in movement:
			material.set_shader_parameter(uniform, movement[uniform])
		_swaying.append(material)
		_add(String(art.id).to_pascal_case(), multi, material)


func clear() -> void:
	set_process(false)
	_witch = null
	_motion = 0.0
	_swaying.clear()
	_placements.clear()
	_patches = []
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


## Where the low drawings of the loaded room stand.
func get_placements() -> Array[ClusterPlan.Placement]:
	return _placements


## The patches of tall grass of the loaded room, always the same for the same room (empty outside the forest).
func get_tall_patches() -> Array[TallGrassPlan.Patch]:
	return _patches


## The blades round the witch shake hard for a moment (she found something in them).
func rustle() -> void:
	_motion = FOUND_RUSTLE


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
	# She stands and the rustle is over: the drawings already know where she is.
	if _motion == 0.0 and at.is_equal_approx(_witch_was):
		return
	var walking: float = clampf(at.distance_to(_witch_was) / delta / RUSTLE_SPEED, 0.0, 1.0)
	_witch_was = at
	# The rustle dies away after she stops.
	_motion = maxf(walking, _motion - delta * 1.5)
	_tell_drawings()


## Where the witch is and how hard she shakes what she touches, for every drawing's shader.
func _tell_drawings() -> void:
	for material: ShaderMaterial in _swaying:
		_tell(material)
	for child: Node in get_children():
		var shown := (child as MultiMeshInstance3D).material_override as ShaderMaterial
		if shown != null and not _swaying.has(shown):
			_tell(shown)


func _tell(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"witch_at", _witch_was)
	material.set_shader_parameter(&"witch_motion", _motion)


func _add(node_name: String, multi: MultiMesh, material: Material) -> void:
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## The smallest ground shadow under each of [param shaded], one MultiMesh.
func _add_shadows(shaded: Array[ClusterPlan.Placement], node_name: String) -> void:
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
	_add(node_name, multi, _shadow_material(texture))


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


## [param arts] that have a drawing of at most [param highest] pixels; a taller one is left out with a warning.
static func _drawn(arts: Array[SceneryArt], highest: int) -> Array[SceneryArt]:
	var found: Array[SceneryArt] = []
	for art: SceneryArt in arts:
		if art == null or art.is_placeholder():
			continue
		if art.pixel_size().y > highest:
			push_warning("ClusterField: %s is %d px high, more than %d, and is not shown" % [art.id, art.pixel_size().y, highest])
			continue
		found.append(art)
	return found


static func _sheet(art: SceneryArt, pad: int) -> Texture2D:
	if _sheets.has(art):
		return _sheets[art]
	var size: Vector2i = art.pixel_size()
	var width: int = size.x + 2 * pad
	var sheet := Image.create_empty(width * 3, size.y, false, Image.FORMAT_RGBA8)
	for infection: int in 3:
		var image: Image = SceneryLook.image_of(art.texture_at(infection))
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, size), Vector2i(width * infection + pad, 0))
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
	if context.way_home_at != Vector2.INF:
		circles.append(Vector3(context.way_home_at.x, context.way_home_at.y, WayHome.GROUND_CLEAR))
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
