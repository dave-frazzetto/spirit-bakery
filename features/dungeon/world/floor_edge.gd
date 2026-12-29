class_name FloorEdge
extends Node3D
## The soil, rock or grass hanging where a room's floor ends, and the plants and stones on its rim ([FloorTileSet], group
## Floor edge; placed by the node-free [FloorEdgePlan]). Only to look at: the floor's rects stay the walk and fight data.
## Past the near and side borders the floor's own drawing runs out a little, with a ragged, outlined lip
## ([method lay_lip]).
## Where the biome's left and right sides sink into fog ([method EdgeFogSettings.has_side_fog]) only the near side has a drop:
## no lip or piece is drawn at the sides, the near ones darken towards the fogged corners, and a few plants and stones
## stick out of the fog along the left, right and far side.
## The hanging pieces and the lip are one mesh each and stay in a fight; what stands on the rim, with its shadows, is fight decoration
## ([constant FightFader.DECOR_GROUP]).

## Metres a hanging piece's foot stands out from the floor's side, clear of the rock's face.
const OUT := 0.02
## The most it stands out farther, so the depths differ.
const OUT_JITTER := 0.08
## The most its top stands out: flush with the floor's edge (no line of rock shows between), yet never two tops in one
## plane.
const TOP_OUT := 0.006
## Metres of floor from the edge in which the rim's pieces stand (the edge walls, which the witch cannot enter).
const STRIP := Vector2(0.18, 0.34)
## Pulls every corner this many pixels inside its drawing, so a neighbour on the sheet never shows through.
const UV_INSET := 0.02
## The share of the side spacing from one side piece to the next, smallest and largest.
const SIDE_STEP := Vector2(0.6, 1.35)
## The darkest a side piece gets beside its neighbours, as a share of the set's shade.
const SIDE_SHADE_JITTER := 0.8
## The most of a side piece's width that is tucked under, on top of the set's share.
const SIDE_TUCK_JITTER := 0.3
## Metres from a fogged corner over which the near side's drop comes out of the dark, and how bright it is at the corner.
const CORNER_FADE := 1.6
const CORNER_SHADE := 0.08

var _hanging: MeshInstance3D
var _strip: Node3D
var _lip: MeshInstance3D
## The floor's own material, which the lip continues.
var _floor_material: ShaderMaterial
var _runs: Array[FloorEdgePlan.Run] = []
## The lip's widths of each of [member _runs] ([method FloorEdgePlan.lip_widths]).
var _lips: Array[PackedFloat32Array] = []


## One drawing to put down.
class _Piece:
	extends RefCounted
	var texture: Texture2D
	## Its corners in the world: top left, top right, bottom right, bottom left.
	var corners: PackedVector3Array
	## The share of the drawing's width that is shown.
	var shown: float = 1.0
	## Multiplies the drawing's colours (1 = as drawn), at its left and right end.
	var shade: Vector2 = Vector2.ONE


func _init() -> void:
	name = &"FloorEdge"


## Replaces what the last room had with [param context]'s.
func build(context: SceneryContext) -> void:
	clear()
	var tiles: FloorTileSet = context.biome.floor_tiles if context.biome != null else null
	if tiles == null or context.floors.is_empty():
		return
	var gates: Array[Rect2] = []
	for door: ExitDoor in context.doors:
		if door.has_gate():
			gates.append(door.plug_rect())
	var fog: EdgeFogSettings = context.biome.edge_fog
	var fogged: bool = fog != null and fog.has_side_fog()
	var runs: Array[FloorEdgePlan.Run] = FloorEdgePlan.runs(context.floors, gates)
	# The near side's corners that lie in the fog.
	var dark: Array[Vector3] = []
	if fogged:
		dark = FloorEdgePlan.corners(runs)
		runs = runs.filter(func(run: FloorEdgePlan.Run) -> bool: return run.side == FloorEdgePlan.Edge.NEAR)
	_runs = runs
	for run: FloorEdgePlan.Run in runs:
		var near: bool = run.side == FloorEdgePlan.Edge.NEAR
		_lips.append(FloorEdgePlan.lip_widths(run.to - run.from, tiles.edge_lip_near if near else tiles.edge_lip_side,
				hash([context.seed_value, run.side, roundi(run.line * 100.0), roundi(run.from * 100.0)])))
		if not dark.is_empty():
			for i: int in _lips[-1].size():
				# No lit lip under the fog.
				if _corner_shade(run.point(run.from + i * FloorEdgePlan.LIP_STEP), dark) < 0.6:
					_lips[-1][i] = 0.0
	_build_lip()
	var rng := RandomNumberGenerator.new()
	rng.seed = context.seed_value
	var hanging: Array[_Piece] = _hanging_pieces(context, tiles, runs, dark, rng)
	if not hanging.is_empty():
		_hanging = _mesh_of("Hanging", hanging, SceneryLook.flat_material)
		add_child(_hanging)
		SceneryLook.set_brightness(_hanging, context.floor_brightness())
	var spots: PackedVector2Array = _rim_spots(context, tiles, runs, rng)
	if fogged:
		var into_fog: Array[FloorEdgePlan.Run] = FloorEdgePlan.runs(context.floors, gates,
				[FloorEdgePlan.Edge.LEFT, FloorEdgePlan.Edge.RIGHT, FloorEdgePlan.Edge.FAR])
		spots.append_array(FloorEdgePlan.through_fog(into_fog, context.floors,
				context.inner_walls + ClusterField.ways_and_finds(context), ClusterField.clear_circles(context),
				fog.plant_inward, fog.plant_spacing, fog.plant_chance, rng))
	_build_strip(context, tiles, spots, rng)


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_hanging = null
	_strip = null
	_lip = null
	_runs = []
	_lips = []


## The mesh of everything hanging below the floor (null without any).
func get_hanging() -> MeshInstance3D:
	return _hanging


## The floor drawn past its borders (null without a drawn floor).
func get_lip() -> MeshInstance3D:
	return _lip


## Continues [param material] (the drawn floor's, [method FloorDressing.get_material]) past the borders; null takes the
## lip away.
func lay_lip(material: ShaderMaterial) -> void:
	_floor_material = material
	_build_lip()


## What stands on the rim (null without any).
func get_strip() -> Node3D:
	return _strip


## Draws one of each of its materials under [param holder], so their shaders are compiled ahead of play. Returns the
## materials to keep.
static func warm_up(holder: Node3D, at: Vector3, facing: Basis) -> Array[Material]:
	var art := SceneryArt.new()
	art.size_px = Vector2i(8, 8)
	var cut: StandardMaterial3D = _cutout(SceneryLook.texture_of(art))
	var faded: StandardMaterial3D = _cutout(SceneryLook.texture_of(art))
	faded.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var shadow: StandardMaterial3D = _shadow_material(SceneryLook.texture_of(art))
	var kept: Array[Material] = [cut, faded, shadow]
	for material: Material in kept:
		var mesh := MeshInstance3D.new()
		mesh.mesh = SceneryLook.quad(Vector2.ONE * 0.2)
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mesh)
		mesh.global_transform = Transform3D(facing, at)
	return kept


## One flat quad per step of each border: the floor shader draws the ground, its outline and its rim from how far out a
## point lies (UV.x), how far along its step (UV.y) and the widths of this step and its neighbours (UV2, COLOR.r).
func _build_lip() -> void:
	if _lip != null:
		remove_child(_lip)
		_lip.queue_free()
		_lip = null
	if _floor_material == null:
		return
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var widths_here := PackedVector2Array()
	var colors := PackedColorArray()
	for index: int in _runs.size():
		var run: FloorEdgePlan.Run = _runs[index]
		var widths: PackedFloat32Array = _lips[index]
		for i: int in widths.size():
			var wide: float = widths[i]
			if wide <= 0.0:
				continue
			var from: float = run.from + i * FloorEdgePlan.LIP_STEP
			var to: float = minf(from + FloorEdgePlan.LIP_STEP, run.to)
			var before: float = widths[i - 1] if i > 0 else 0.0
			var after: float = widths[i + 1] if i + 1 < widths.size() else 0.0
			# x0, x1, z0, z1
			var box: Vector4 = Vector4(from, to, run.line, run.line + wide)
			if run.side == FloorEdgePlan.Edge.LEFT:
				box = Vector4(run.line - wide, run.line, from, to)
			elif run.side == FloorEdgePlan.Edge.RIGHT:
				box = Vector4(run.line, run.line + wide, from, to)
			var corners: Array[Vector2] = [Vector2(box.x, box.z), Vector2(box.y, box.z), Vector2(box.y, box.w),
					Vector2(box.x, box.w)]
			for corner: int in [0, 1, 2, 0, 2, 3]:
				var at: Vector2 = corners[corner]
				points.append(Vector3(at.x, 0.0, at.y))
				match run.side:
					FloorEdgePlan.Edge.NEAR:
						uvs.append(Vector2(at.y - run.line, at.x - from))
					FloorEdgePlan.Edge.LEFT:
						uvs.append(Vector2(run.line - at.x, at.y - from))
					_:
						uvs.append(Vector2(at.x - run.line, at.y - from))
				widths_here.append(Vector2(wide, before))
				colors.append(Color(after, 0.0, 0.0))
	if points.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = widths_here
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_lip = MeshInstance3D.new()
	_lip.name = &"Lip"
	_lip.mesh = mesh
	var material: ShaderMaterial = _floor_material.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"lip", true)
	_lip.material_override = material
	_lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lip)


## The lip's width of run [param index] at [param along].
func _lip_at(index: int, along: float) -> float:
	var widths: PackedFloat32Array = _lips[index]
	if widths.is_empty():
		return 0.0
	return widths[clampi(floori((along - _runs[index].from) / FloorEdgePlan.LIP_STEP), 0, widths.size() - 1)]


## How bright the near side's drop is at [param at]: dark at a corner of [param dark] ([method FloorEdgePlan.corners]).
static func _corner_shade(at: Vector2, dark: Array[Vector3]) -> float:
	var shade: float = 1.0
	for corner: Vector3 in dark:
		var away: float = at.distance_to(Vector2(corner.x, corner.y))
		shade = minf(shade, lerpf(CORNER_SHADE, 1.0, smoothstep(0.0, CORNER_FADE, away)))
	return shade


## [param dark]: the corners that lie in fog; without any, the sides and corners have pieces too.
func _hanging_pieces(context: SceneryContext, tiles: FloorTileSet, runs: Array[FloorEdgePlan.Run], dark: Array[Vector3],
		rng: RandomNumberGenerator) -> Array[_Piece]:
	var pieces: Array[_Piece] = []
	var front: Array[SceneryArt] = FloorTileSet.drawn(tiles.edge_front)
	var sides: Array[Array] = [FloorTileSet.drawn(tiles.edge_left), FloorTileSet.drawn(tiles.edge_right)]
	for index: int in runs.size():
		var run: FloorEdgePlan.Run = runs[index]
		var last: int = -1
		if run.side == FloorEdgePlan.Edge.NEAR:
			if front.is_empty():
				continue
			for start: float in FloorEdgePlan.tile_starts(run.from, run.to):
				last = _other(front.size(), last, rng)
				var width: float = minf(_width(front[last]), run.to - run.from)
				pieces.append(_hang(context, front[last], start, width, run.line + rng.randf_range(0.001, TOP_OUT),
						OUT + rng.randf() * OUT_JITTER))
				pieces[-1].shade = Vector2(_corner_shade(Vector2(start, run.line), dark),
						_corner_shade(Vector2(start + width, run.line), dark))
			continue
		var right: bool = run.side == FloorEdgePlan.Edge.RIGHT
		var drawings: Array = sides[1 if right else 0]
		if drawings.is_empty():
			continue
		# A few pieces in uneven bunches, each tucked under the lip by its own share.
		var z: float = run.from + rng.randf() * tiles.edge_side_spacing
		while z < run.to:
			last = _other(drawings.size(), last, rng)
			var art: SceneryArt = drawings[last]
			var tucked: float = _width(art) * minf(tiles.edge_side_tuck + rng.randf() * SIDE_TUCK_JITTER, 0.85)
			var out: float = _lip_at(index, z)
			var x: float = run.line + out - tucked if right else run.line - out - _width(art) + tucked
			var side: _Piece = _hang(context, art, x, _width(art), z)
			side.shade *= tiles.edge_side_shade * rng.randf_range(SIDE_SHADE_JITTER, 1.0)
			pieces.append(side)
			z += tiles.edge_side_spacing * rng.randf_range(SIDE_STEP.x, SIDE_STEP.y)
	for corner: Vector3 in FloorEdgePlan.corners(runs):
		var art: SceneryArt = tiles.edge_corner_left if corner.z < 0.0 else tiles.edge_corner_right
		if art == null or art.is_placeholder():
			continue
		var tucked: float = _width(art) * tiles.edge_side_tuck
		var x: float = corner.x - _width(art) + tucked if corner.z < 0.0 else corner.x - tucked
		var piece: _Piece = _hang(context, art, x, _width(art), corner.y + TOP_OUT + 0.001, OUT + OUT_JITTER + 0.01)
		piece.shade *= tiles.edge_side_shade
		pieces.append(piece)
	return pieces


## [param art] hanging from the floor's height, from [param x] on, [param width] metres of it, at depth [param z]; its
## foot [param out] metres nearer to the camera.
static func _hang(context: SceneryContext, art: SceneryArt, x: float, width: float, z: float,
		out: float = 0.0) -> _Piece:
	var piece := _Piece.new()
	piece.texture = art.texture_at(context.infection_at(Vector2(x + width * 0.5, z)))
	piece.shown = width / _width(art)
	var height: float = art.size_metres().y
	piece.corners = PackedVector3Array([Vector3(x, 0, z), Vector3(x + width, 0, z),
			Vector3(x + width, -height, z + out), Vector3(x, -height, z + out)])
	return piece


## Where the plants and stones on the rim of [param runs] stand: in the edge walls, which the witch cannot enter.
func _rim_spots(context: SceneryContext, tiles: FloorTileSet, runs: Array[FloorEdgePlan.Run],
		rng: RandomNumberGenerator) -> PackedVector2Array:
	var spots := PackedVector2Array()
	for run: FloorEdgePlan.Run in runs:
		for along: float in FloorEdgePlan.spread(run.from, run.to, tiles.edge_plant_spacing, 0.4, rng):
			var at: Vector2 = run.point(along, rng.randf_range(STRIP.x, STRIP.y))
			if rng.randf() < tiles.edge_plant_chance \
					and context.walls.any(func(wall: Rect2) -> bool: return wall.has_point(at)):
				spots.append(at)
	return spots


## The drawings standing at [param spots], one mesh, and their ground shadows, one mesh a shadow size.
func _build_strip(context: SceneryContext, tiles: FloorTileSet, spots: PackedVector2Array,
		rng: RandomNumberGenerator) -> void:
	var plants: Array[SceneryArt] = FloorTileSet.drawn(tiles.edge_plants)
	if plants.is_empty():
		return
	var lean: Basis = SceneryLook.lean_basis()
	var standing: Array[_Piece] = []
	## Shadow drawing -> its quads.
	var shadows: Dictionary[Texture2D, Array] = {}
	var last: int = -1
	for at: Vector2 in spots:
		last = _other(plants.size(), last, rng)
		var size: Vector2 = plants[last].size_metres()
		var foot := Vector3(at.x, 0.0, at.y)
		var side: Vector3 = lean.x * (size.x * 0.5)
		var up: Vector3 = lean.y * size.y
		var piece := _Piece.new()
		piece.texture = plants[last].texture_at(context.infection_at(at))
		piece.corners = PackedVector3Array([foot - side + up, foot + side + up, foot + side, foot - side])
		standing.append(piece)
		var shadow: Texture2D = GroundShadow.texture_for(size.x)
		var half: Vector2 = shadow.get_size() * 0.5 / GroundShadow.PIXELS_PER_METRE
		var flat := _Piece.new()
		flat.texture = shadow
		var low: float = GroundShadow.HEIGHT
		flat.corners = PackedVector3Array([Vector3(at.x - half.x, low, at.y - half.y),
				Vector3(at.x + half.x, low, at.y - half.y), Vector3(at.x + half.x, low, at.y + half.y),
				Vector3(at.x - half.x, low, at.y + half.y)])
		if not shadows.has(shadow):
			shadows[shadow] = []
		shadows[shadow].append(flat)
	if standing.is_empty():
		return
	_strip = Node3D.new()
	_strip.name = &"Strip"
	_strip.add_to_group(FightFader.DECOR_GROUP)
	add_child(_strip)
	var drawn: MeshInstance3D = _mesh_of("Plants", standing, SceneryLook.flat_material)
	_strip.add_child(drawn)
	SceneryLook.set_brightness(drawn, context.wall_brightness())
	for texture: Texture2D in shadows:
		var list: Array[_Piece] = []
		list.assign(shadows[texture])
		_strip.add_child(_mesh_of("Shadows%d" % texture.get_width(), list, _shadow_material))


## One mesh of [param pieces] over one sheet of their drawings, with the material [param make] gives for the sheet (a
## [method SceneryLook.flat_material] is made a cut-out).
static func _mesh_of(mesh_name: String, pieces: Array[_Piece], make: Callable) -> MeshInstance3D:
	var rows: Dictionary[Texture2D, int] = {}
	var images: Array[Image] = []
	var sheet_size := Vector2i.ZERO
	for piece: _Piece in pieces:
		if rows.has(piece.texture):
			continue
		var image: Image = SceneryLook.image_of(piece.texture)
		rows[piece.texture] = sheet_size.y
		images.append(image)
		sheet_size = Vector2i(maxi(sheet_size.x, image.get_width()), sheet_size.y + image.get_height())
	var sheet := Image.create_empty(sheet_size.x, sheet_size.y, false, Image.FORMAT_RGBA8)
	var row: int = 0
	for image: Image in images:
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(0, row))
		row += image.get_height()

	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for piece: _Piece in pieces:
		var size: Vector2 = piece.texture.get_size()
		var from := Vector2(UV_INSET, rows[piece.texture] + UV_INSET) / Vector2(sheet_size)
		var to := Vector2(size.x * piece.shown - UV_INSET, rows[piece.texture] + size.y - UV_INSET) / Vector2(sheet_size)
		var uv: Array[Vector2] = [from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			points.append(piece.corners[i])
			uvs.append(uv[i])
			var shade: float = piece.shade.x if i in [0, 3] else piece.shade.y
			colors.append(Color(shade, shade, shade))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = mesh_name
	node.mesh = mesh
	var material: StandardMaterial3D = make.call(ImageTexture.create_from_image(sheet))
	if material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		_cut(material)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _cutout(sheet: Texture2D) -> StandardMaterial3D:
	var material: StandardMaterial3D = SceneryLook.flat_material(sheet)
	_cut(material)
	return material


static func _cut(material: StandardMaterial3D) -> void:
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.cull_mode = BaseMaterial3D.CULL_DISABLED


## As [GroundShadow] draws its own.
static func _shadow_material(sheet: Texture2D) -> StandardMaterial3D:
	var material: StandardMaterial3D = SceneryLook.flat_material(sheet)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.render_priority = GroundShadow.PRIORITY
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _width(art: SceneryArt) -> float:
	return art.size_metres().x


## A seeded index below [param count], not [param last] when there is a choice.
static func _other(count: int, last: int, rng: RandomNumberGenerator) -> int:
	if count <= 1 or last < 0:
		return rng.randi_range(0, count - 1)
	return (last + 1 + rng.randi_range(0, count - 2)) % count
