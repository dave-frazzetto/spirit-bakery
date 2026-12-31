@tool
class_name SceneryLook
extends RefCounted
## How a [SceneryArt] is shown: its texture or placeholder box, materials, quad, lean and placeholder writing.

## Share of the camera pitch a standing drawing leans back by.
const LEAN := 0.6
const SHADER: Shader = preload("res://features/dungeon/world/scenery.gdshader")

## Meta of a [PlaceholderBillboard] that shows a [SceneryArt] ([method show_on]): the art, and its infection.
const ART_META := &"scenery_art"
const INFECTION_META := &"scenery_infection"

static var _boxes: Dictionary[String, Texture2D] = {}
## A texture -> its pixels ([method image_of]). The key holds the texture, so it is read once per launch.
static var _images: Dictionary[Texture2D, Image] = {}


## The pixels of [param texture] as an RGBA8 image without mipmaps, or null when they cannot be read. Kept across rooms:
## in an export every [method Texture2D.get_image] is a read back from the GPU. Shared, never change it.
static func image_of(texture: Texture2D) -> Image:
	if _images.has(texture):
		return _images[texture]
	var image: Image = texture.get_image()
	if image == null:
		return null
	image = image.duplicate() as Image
	if image.is_compressed() and image.decompress() != OK:
		return null
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	_images[texture] = image
	return image


## Shows [param art] on a standing prop at its true size, at the infection the billboard already has. Without art, or
## with an empty one, the billboard stays as it is.
static func show_on(billboard: PlaceholderBillboard, art: SceneryArt) -> void:
	if art == null or art.is_placeholder():
		return
	billboard.set_meta(ART_META, art)
	billboard.label_text = ""
	billboard.pixel_art = true
	billboard.block_size = art.size_metres()
	var infection: int = billboard.get_meta(INFECTION_META, InfectionPick.CLEAN)
	billboard.texture = art.texture_at(infection)
	billboard.lay_over(ParasiteEyes.for_drawing(art, infection, billboard.get_brightness()))


## Gives every prop under [param node] that shows a [SceneryArt] (built parts too) its share of the parasite at the
## place it stands (a [SceneryPiece] may name its own) and the room's brightness. Run once the room stands:
## props are built before its context exists.
static func dress(node: Node, context: SceneryContext) -> void:
	var billboard := node as PlaceholderBillboard
	if billboard != null and billboard.has_meta(ART_META):
		var at: Vector3 = billboard.global_position
		var infection: int = context.infection_at(Vector2(at.x, at.z))
		var by_hand := billboard as SceneryPiece
		billboard.set_meta(INFECTION_META, by_hand.infection_or(infection) if by_hand != null else infection)
		billboard.set_brightness(context.wall_brightness())
		show_on(billboard, billboard.get_meta(ART_META) as SceneryArt)
	for child: Node in node.get_children(true):
		dress(child, context)


## The fixed lean of every scenery drawing (the camera has no yaw; a fight's push-in turns at most 3 degrees).
static func lean_basis() -> Basis:
	return Basis(Vector3.RIGHT, -deg_to_rad(CameraSettings.load_default().pitch_degrees) * LEAN)


## The drawing at [param infection] ([InfectionPick]), or a plain box of its size with a darker 1 px border.
static func texture_of(art: SceneryArt, infection: int = 0) -> Texture2D:
	if art.texture != null:
		return art.texture_at(infection)
	var key: String = "%s:%s" % [art.size_px, art.color]
	if not _boxes.has(key):
		var size: Vector2i = art.size_px.maxi(1)
		var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		image.fill(art.color.darkened(0.55))
		if size.x > 2 and size.y > 2:
			image.fill_rect(Rect2i(1, 1, size.x - 2, size.y - 2), art.color)
		_boxes[key] = ImageTexture.create_from_image(image)
	return _boxes[key]


## A new unlit material showing [param art].
static func material(art: SceneryArt, infection: int = 0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"art", texture_of(art, infection))
	return mat


## Multiplies the colours of every scenery drawing under [param node] by [param value] (1 = as drawn): meshes and
## MultiMeshes with [method material], [method flat_material] or a fade stand-in. For walls and gates, never characters.
static func set_brightness(node: Node, value: float) -> void:
	var drawn := node as GeometryInstance3D
	if drawn != null:
		var shaded := drawn.material_override as ShaderMaterial
		var plain := drawn.material_override as BaseMaterial3D
		if shaded != null and shaded.shader == SHADER:
			shaded.set_shader_parameter(&"brightness", value)
			if shaded.has_meta(FightFader.FADE_STAND_IN_META):
				plain = shaded.get_meta(FightFader.FADE_STAND_IN_META) as BaseMaterial3D
		if plain != null and plain.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			plain.albedo_color = Color(value, value, value, plain.albedo_color.a)
	for child: Node in node.get_children(true):
		set_brightness(child, value)


## An upright quad of [param size_m] metres with its feet at the origin.
static func quad(size_m: Vector2) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = size_m
	mesh.center_offset = Vector3(0, size_m.y * 0.5, 0)
	return mesh


## A placeholder's name, written like the cosmetic props' ([PlaceholderBillboard]); the caller places it.
static func label(text: String, width_m: float) -> Label3D:
	var node := Label3D.new()
	node.text = text
	node.font_size = RoomAssembler.PLACEHOLDER_FONT
	node.pixel_size = 0.004
	node.outline_size = 6
	node.modulate = Color.WHITE
	node.outline_modulate = Color(0.05, 0.03, 0.08)
	node.shaded = false
	node.double_sided = true
	node.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.width = maxf(width_m * 1.3, 0.9) / node.pixel_size
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## The plain material a [FightFader] can make translucent in place of [method material].
static func fade_stand_in(art: SceneryArt, infection: int = 0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture_of(art, infection)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


## An unlit material showing [param sheet] in its own colours, times the mesh's vertex colours. A plain material, so a
## [FightFader] fades it without a stand-in.
static func flat_material(sheet: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = sheet
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	return mat


## Draws one of each scenery shader variant (mesh, MultiMesh, faded stand-in, flat piece solid and faded) under [param holder] so they are
## compiled ahead of play. Returns the materials to keep.
static func warm_up(holder: Node3D, at: Vector3, facing: Basis) -> Array[Material]:
	var art := SceneryArt.new()
	art.size_px = Vector2i(8, 8)
	var size := Vector2.ONE * 0.2
	var plain := MeshInstance3D.new()
	plain.mesh = quad(size)
	var plain_material: ShaderMaterial = material(art)
	plain.material_override = plain_material
	var batch := MultiMeshInstance3D.new()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = quad(size)
	multi.instance_count = 1
	multi.set_instance_transform(0, Transform3D.IDENTITY)
	multi.set_instance_custom_data(0, Color(0, 0, 0, 0))
	batch.multimesh = multi
	var batch_material: ShaderMaterial = material(art)
	batch.material_override = batch_material
	var faded := MeshInstance3D.new()
	faded.mesh = quad(size)
	var faded_material: StandardMaterial3D = fade_stand_in(art)
	faded_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	faded_material.albedo_color.a = 0.5
	faded.material_override = faded_material
	var flat := MeshInstance3D.new()
	flat.mesh = quad(size)
	var flat_solid: StandardMaterial3D = flat_material(texture_of(art))
	flat.material_override = flat_solid
	var flat_faded := MeshInstance3D.new()
	flat_faded.mesh = quad(size)
	var flat_through: StandardMaterial3D = flat_material(texture_of(art))
	flat_through.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flat_through.albedo_color.a = 0.5
	flat_faded.material_override = flat_through
	for node: GeometryInstance3D in [plain, batch, faded, flat, flat_faded]:
		holder.add_child(node)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.global_transform = Transform3D(facing, at)
	return [plain_material, batch_material, faded_material, flat_solid, flat_through]
