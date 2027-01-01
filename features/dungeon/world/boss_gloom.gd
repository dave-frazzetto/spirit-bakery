class_name BossGloom
extends Node3D
## The parasite's hold on the boss room ([BossRoomSettings], [member DungeonBiome.boss_room]): the masses round the place
## where the boss rises, with their long roots over the floor, the growths and dead birds standing there (fight decoration),
## and the dark round him: hard ragged steps over the floor and walls, and the dark abyss round the platform. The growths are
## there from the start; the dark closes in when he is summoned ([method close_in]), and beating him pulls it back
## ([method lift]) and the pale fog returns. Only to look at.

## Heights of the flat growths: over the floor and its overlays, under the shadows and the pentagram.
const ROOT_HEIGHT := 0.015
const CENTRE_HEIGHT := 0.0185
const OUTER_ROOT_HEIGHT := 0.012
const OUTER_MASS_HEIGHT := 0.0173
## Metres a standing thing keeps from the floor's border, from walls, doors and the spawn.
const EDGE_CLEAR := 0.5
const WALL_CLEAR := 0.3
const DOOR_CLEAR := 1.2
const SPAWN_CLEAR := 1.5
## How far what the witch can use reaches from its middle, in metres: a gathering spot, the well or the room's centrepiece,
## the pentagram. No growth stands on it or before it, where it would hide it.
const SPOT_REACH := 0.7
const FEATURE_REACH := 1.2
const PENTAGRAM_REACH := 1.85
## Radius of the sphere the pale fog and the dark are drawn on, round the boss.
const VOID_RADIUS := 90.0
## Steps of the pull-back at which the walls' colours are set again.
const WALL_STEPS := 32
const VOID_SHADER: Shader = preload("res://features/dungeon/world/boss_void.gdshader")

var _settings: BossRoomSettings
var _centre := Vector2.ZERO
var _pale := Color.WHITE
## 1 = the dark as it is while the boss stands, 0 = none.
var _darkness: float = 0.0
var _void: MeshInstance3D
var _standing: Node3D
var _floor_materials: Array[ShaderMaterial] = []
var _void_materials: Array[ShaderMaterial] = []
var _walls: Array[_Shaded] = []
var _backdrop: AbyssBackdrop
var _cave: CaveBackdrop
var _environment: Environment
var _walls_at: int = -1
var _tween: Tween


## A wall mesh whose pieces are darkened through their vertex colours.
class _Shaded:
	extends RefCounted
	var mesh: ArrayMesh
	var arrays: Array
	var colors: PackedColorArray
	## Where each quad (6 vertices) stands on the ground.
	var places := PackedVector2Array()


func _init() -> void:
	name = &"BossGloom"


## Replaces what the last room had with [param context]'s: nothing without a boss or settings.
func build(context: SceneryContext) -> void:
	clear()
	var biome: DungeonBiome = context.biome
	if biome == null or biome.boss_room == null or not context.has_boss:
		return
	_settings = biome.boss_room
	_centre = context.boss_at
	_lay_flat(context, biome.growths_flat)
	_stand(context, biome.growths_standing)


## Puts the dark on the room: [param ground] is the drawn floor's material (null without one), [param floor_nodes] hold
## more drawings darkened by their shaders (lip, gates),
## [param wall_nodes] the wall meshes darkened by their vertex colours, [param void_nodes] what lies round the platform
## (rock, edge fog), [param backdrop] the fight's mist, [param environment] the depth fog. [param pale] is the colour of
## the room's void.
func cover(ground: ShaderMaterial, floor_nodes: Array[Node], wall_nodes: Array[Node], void_nodes: Array[Node],
		backdrop: AbyssBackdrop, environment: Environment, pale: Color) -> void:
	if _settings == null:
		return
	_pale = pale
	_backdrop = backdrop
	_environment = environment
	_add_void()
	if ground != null:
		_floor_materials.append(ground)
	for node: Node in floor_nodes:
		_collect_materials(node, _floor_materials)
	for node: Node in void_nodes:
		if node is CaveBackdrop:
			_cave = node as CaveBackdrop
	for node: Node in void_nodes + ([_void] as Array[Node]):
		_collect_materials(node, _void_materials)
	for node: Node in wall_nodes:
		_collect_walls(node)
	for material: ShaderMaterial in _floor_materials:
		_set_up(material, _settings.ragged)
		material.set_shader_parameter(&"gloom_tint",
				Vector3(_settings.tint.r, _settings.tint.g, _settings.tint.b))
	for material: ShaderMaterial in _void_materials:
		_set_up(material, _settings.ragged * 1.5)
		material.set_shader_parameter(&"gloom_color", _settings.void_color)
		material.set_shader_parameter(&"gloom_beyond", _settings.void_beyond)
	(_void.material_override as ShaderMaterial).set_shader_parameter(&"dark_color", _settings.void_color)
	_walls_at = -1
	_apply(_darkness)


## The boss is beaten: the dark pulls back over [param seconds] (< 0: the settings' time, 0: at once).
func lift(seconds: float = -1.0) -> void:
	_move_dark(0.0, _settings.lift_seconds if _settings != null and seconds < 0.0 else seconds)


## The boss is here: the dark closes in round him over [param seconds] (<= 0: at once).
func close_in(seconds: float) -> void:
	_move_dark(1.0, seconds)


func _move_dark(to: float, seconds: float) -> void:
	if _settings == null or _void == null:
		return
	if _tween != null:
		_tween.kill()
		_tween = null
	if _darkness == to:
		return
	if seconds <= 0.0 or not is_inside_tree():
		_apply(to)
		return
	_tween = create_tween()
	_tween.tween_method(_apply, _darkness, to, seconds).set_trans(Tween.TRANS_SINE)


## 1 = as dark as it gets, 0 = no dark (not summoned, beaten, or no boss here).
func get_darkness() -> float:
	return _darkness


## What stands round the boss (null without any).
func get_standing() -> Node3D:
	return _standing


func clear() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_settings = null
	_void = null
	_standing = null
	_backdrop = null
	_cave = null
	_environment = null
	_floor_materials.clear()
	_void_materials.clear()
	_walls.clear()
	_darkness = 0.0


## Draws one of each of its materials under [param holder], so their shaders are compiled ahead of play. Returns the
## materials to keep.
static func warm_up(holder: Node3D, at: Vector3, facing: Basis) -> Array[Material]:
	var art := SceneryArt.new()
	art.size_px = Vector2i(8, 8)
	var void_material := ShaderMaterial.new()
	void_material.shader = VOID_SHADER
	var flat: StandardMaterial3D = _cutout(SceneryLook.texture_of(art))
	var kept: Array[Material] = [void_material, flat]
	for material: Material in kept:
		var mesh := MeshInstance3D.new()
		# A box has faces on both sides of the camera's view: the void shader draws the far ones.
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 0.2
		mesh.mesh = box
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mesh)
		mesh.global_transform = Transform3D(facing, at)
	return kept


func _apply(darkness: float) -> void:
	_darkness = darkness
	for material: ShaderMaterial in _floor_materials:
		material.set_shader_parameter(&"gloom_radius", _settings.floor_radius * darkness)
	for material: ShaderMaterial in _void_materials:
		material.set_shader_parameter(&"gloom_radius", _settings.void_radius * darkness)
	if _void != null:
		_void.visible = darkness > 0.0
	# Pale boxes under the floors: nothing to see against the pale fog, but they cut the dark off in straight lines.
	if _cave != null:
		_cave.show_cliffs(darkness <= 0.0)
	# The fight's mist and the distance stay pale, like the fog round the dark: darkened they stand as hard boxes against
	# it (the mist walls, the rock under far floors).
	if _backdrop != null:
		_backdrop.set_color(_pale)
	if _environment != null:
		_environment.fog_light_color = _pale
	var step: int = ceili(darkness * WALL_STEPS)
	if step != _walls_at and not (step == 0 and _walls_at < 0):
		_walls_at = step
		for wall: _Shaded in _walls:
			_shade_wall(wall, _settings.floor_radius * darkness)


func _set_up(material: ShaderMaterial, ragged: float) -> void:
	material.set_shader_parameter(&"gloom_centre", _centre)
	material.set_shader_parameter(&"gloom_band", _settings.band)
	material.set_shader_parameter(&"gloom_steps", float(_settings.steps))
	material.set_shader_parameter(&"gloom_ragged", ragged)


func _add_void() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = VOID_RADIUS
	sphere.height = VOID_RADIUS * 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	var material := ShaderMaterial.new()
	material.shader = VOID_SHADER
	material.set_shader_parameter(&"pale_color", _pale)
	_void = MeshInstance3D.new()
	_void.name = &"Void"
	_void.mesh = sphere
	_void.material_override = material
	_void.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_void)
	_void.position = Vector3(_centre.x, 0.0, _centre.y)


## Every shader material under [param node] that takes the dark (it includes gloom.gdshaderinc).
func _collect_materials(node: Node, into: Array[ShaderMaterial]) -> void:
	if node == null:
		return
	var drawn := node as GeometryInstance3D
	if drawn != null:
		var material := drawn.material_override as ShaderMaterial
		if material != null and not material in into and material.shader.get_shader_uniform_list().any(
				func(u: Dictionary) -> bool: return u["name"] == "gloom_radius"):
			into.append(material)
	for child: Node in node.get_children(true):
		_collect_materials(child, into)


func _collect_walls(node: Node) -> void:
	if node == null:
		return
	var drawn := node as MeshInstance3D
	if drawn != null and drawn.mesh is ArrayMesh:
		var wall := _Shaded.new()
		wall.mesh = drawn.mesh as ArrayMesh
		wall.arrays = wall.mesh.surface_get_arrays(0)
		if wall.arrays[Mesh.ARRAY_COLOR] != null:
			wall.colors = wall.arrays[Mesh.ARRAY_COLOR]
			if drawn.has_meta(ParasiteEyes.PLACES_META):
				# As dark as the drawings they lie on.
				wall.places = drawn.get_meta(ParasiteEyes.PLACES_META)
				_walls.append(wall)
				return
			var points: PackedVector3Array = wall.arrays[Mesh.ARRAY_VERTEX]
			# A column turns about its foot (a billboard): all of it stands there.
			var material := drawn.material_override as BaseMaterial3D
			var column: bool = material != null and material.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED
			for quad: int in points.size() / 6:
				var middle := Vector3.ZERO
				for i: int in 6:
					middle += points[quad * 6 + i] / 6.0
				var at: Vector3 = drawn.global_position if column else drawn.global_transform * middle
				wall.places.append(Vector2(at.x, at.z))
			_walls.append(wall)
	for child: Node in node.get_children(true):
		_collect_walls(child)


## The floor's steps of darkness, one for each whole drawing; a little by chance where a border falls.
func _shade_wall(wall: _Shaded, radius: float) -> void:
	var colors: PackedColorArray = wall.colors.duplicate()
	for quad: int in wall.places.size():
		var at: Vector2 = wall.places[quad]
		var jitter: float = (float(hash(Vector2i((at * 4.0).round())) % 1000) / 1000.0 - 0.5) * _settings.ragged * 0.6
		var level: float = 0.0
		if radius > 0.0:
			level = clampf(ceilf((radius - at.distance_to(_centre) - jitter) / _settings.band), 0.0,
					_settings.steps) / _settings.steps
		var tone: Color = Color.WHITE.lerp(_settings.tint, level)
		for i: int in 6:
			var from: Color = wall.colors[quad * 6 + i]
			colors[quad * 6 + i] = Color(from.r * tone.r, from.g * tone.g, from.b * tone.b, from.a)
	wall.arrays[Mesh.ARRAY_COLOR] = colors
	wall.mesh.clear_surfaces()
	wall.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, wall.arrays)


## The mass under the boss (the first drawing) and the long roots from it, cut to the floor, and the ring of masses and
## roots round him. What would touch the pentagram is left out: where he rises from it, only the ring lies there.
func _lay_flat(context: SceneryContext, arts: Array[SceneryArt]) -> void:
	for index: int in arts.size():
		var art: SceneryArt = arts[index]
		if art == null or art.is_placeholder():
			continue
		var height: float = CENTRE_HEIGHT if index == 0 else ROOT_HEIGHT + index * 0.0003
		if index == 0:
			if _is_clear_of_pentagram(context, art, _centre):
				_lay(context, art, _centre, height)
			continue
		# A root leads away from its cut end, so that end lies on the root's side of the boss.
		var anchor: Vector2 = Vector2(art.anchor_px) / SceneryArt.PIXELS_PER_METRE
		var way: Vector2 = (art.size_metres() * 0.5 - anchor).normalized()
		if _is_clear_of_pentagram(context, art, _centre + way * _settings.root_distance):
			_lay(context, art, _centre + way * _settings.root_distance, height)
		if _settings.outer_distance > 0.0 and arts[0] != null and not arts[0].is_placeholder():
			var out: Vector2 = _centre + way * _settings.outer_distance
			if _is_clear_of_pentagram(context, art, out) and _is_clear_of_pentagram(context, arts[0], out):
				_lay(context, art, out, OUTER_ROOT_HEIGHT + index * 0.0003)
				_lay(context, arts[0], out, OUTER_MASS_HEIGHT + index * 0.0001)


## Where the flat [param art] lies with its tied pixel at [param tied].
static func _place_of(art: SceneryArt, tied: Vector2) -> Rect2:
	return Rect2(tied - Vector2(art.anchor_px) / SceneryArt.PIXELS_PER_METRE, art.size_metres())


static func _is_clear_of_pentagram(context: SceneryContext, art: SceneryArt, tied: Vector2) -> bool:
	if context.pentagram == null:
		return true
	var at := Vector2(context.pentagram.global_position.x, context.pentagram.global_position.z)
	var place: Rect2 = _place_of(art, tied)
	return at.distance_to(at.clamp(place.position, place.end)) >= PENTAGRAM_REACH


func _lay(context: SceneryContext, art: SceneryArt, tied: Vector2, height: float) -> void:
	var drawing: Rect2 = _place_of(art, tied)
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	for floor_rect: Rect2 in context.floors:
		var part: Rect2 = drawing.intersection(floor_rect)
		if not part.has_area():
			continue
		var corners: Array[Vector2] = [part.position, Vector2(part.end.x, part.position.y), part.end,
				Vector2(part.position.x, part.end.y)]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			points.append(Vector3(corners[corner].x, height, corners[corner].y))
			uvs.append((corners[corner] - drawing.position) / drawing.size)
	if points.is_empty():
		return
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(Color.WHITE)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.name = String(art.id).to_pascal_case()
	instance.mesh = mesh
	instance.material_override = _cutout(art.texture)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	SceneryLook.set_brightness(instance, context.floor_brightness())


func _stand(context: SceneryContext, arts: Array[SceneryArt]) -> void:
	if arts.is_empty():
		return
	_standing = Node3D.new()
	_standing.name = &"Standing"
	_standing.add_to_group(FightFader.DECOR_GROUP)
	add_child(_standing)
	for index: int in _settings.standing_at.size():
		var at: Vector2 = _centre + _settings.standing_at[index]
		var art: SceneryArt = arts[index % arts.size()]
		if art == null or art.is_placeholder() or not _is_free(context, at, art.size_metres()):
			continue
		var billboard := PlaceholderBillboard.new()
		billboard.name = "%s%d" % [String(art.id).to_pascal_case(), index]
		billboard.eyes = false
		billboard.set_meta(SceneryLook.INFECTION_META, context.infection_at(at))
		billboard.set_brightness(context.wall_brightness())
		SceneryLook.show_on(billboard, art)
		_standing.add_child(billboard)
		billboard.position = Vector3(at.x, 0.0, at.y)
		billboard.set_brightness(context.wall_brightness())
		GroundShadow.attach(billboard, art.size_metres().x)


func _is_free(context: SceneryContext, at: Vector2, size: Vector2) -> bool:
	if not context.floors.any(func(r: Rect2) -> bool: return r.grow(-EDGE_CLEAR).has_point(at)):
		return false
	if context.walls.any(func(r: Rect2) -> bool: return r.grow(WALL_CLEAR).has_point(at)):
		return false
	for door: ExitDoor in context.doors:
		if door.plug_rect().grow(DOOR_CLEAR).has_point(at):
			return false
	for spot: GatheringSpot in context.spots:
		if hides(at, size, spot, SPOT_REACH):
			return false
	if hides(at, size, context.well, FEATURE_REACH) or hides(at, size, context.centrepiece, FEATURE_REACH) \
			or hides(at, size, context.pentagram, PENTAGRAM_REACH):
		return false
	return context.spawn.distance_to(at) >= SPAWN_CLEAR


## True when a drawing of [param size] metres standing at [param at] would lie over [param thing] (null: never), which reaches
## [param reach] metres from its middle: seen from the camera an upright drawing covers about its own height of the ground
## behind it.
static func hides(at: Vector2, size: Vector2, thing: Node3D, reach: float) -> bool:
	if thing == null:
		return false
	var off: Vector2 = at - Vector2(thing.position.x, thing.position.z) if not thing.is_inside_tree() \
			else at - Vector2(thing.global_position.x, thing.global_position.z)
	return absf(off.x) < reach + size.x * 0.5 and off.y > -reach and off.y < reach + size.y


static func _cutout(sheet: Texture2D) -> StandardMaterial3D:
	var material: StandardMaterial3D = SceneryLook.flat_material(sheet)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	return material
