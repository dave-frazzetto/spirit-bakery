class_name FloorEdge
extends Node3D
## The soil, rock or grass hanging where a room's floor ends, and the plants and stones on its rim ([FloorTileSet], group
## Floor edge; placed by the node-free [FloorEdgePlan]). Only to look at: the floor's rects stay the walk and fight data.
## Past the near and side borders the floor's own drawing runs out a little, with a ragged, outlined lip
## ([method lay_lip]).
## Where the biome's left and right sides sink into fog ([method EdgeFogSettings.has_side_fog]) only the near side has a drop:
## no lip or piece is drawn at the sides, the fog melts over the near one's corners, and a few plants and stones stick out
## of it along the left, right and far side.
## A biome with a thick platform ([member FloorTileSet.edge_thickness]) has a band of soil under the near border and its
## ragged pieces below that; the band is part of the hanging mesh.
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
## Metres the thick band leans out for each metre down, clear of the rock's face; its ragged foot is in the same plane, a hair
## before it and a few pixels up over it, so no gap shows between them.
const BAND_LEAN := 0.012
const FOOT_BEFORE := 0.003
const FOOT_TUCK := 3
## Pixels of a foot piece that rise together where the underside climbs towards a corner, and how much wider each strip is
## drawn, so no crack shows beside the next.
const FOOT_SLICE := 4
const FOOT_LAP := 0.25
## Pulls every corner this many pixels inside its drawing, so a neighbour on the sheet never shows through.
const UV_INSET := 0.02
## The share of the side spacing from one side piece to the next, smallest and largest.
const SIDE_STEP := Vector2(0.6, 1.35)
## The darkest a side piece gets beside its neighbours, as a share of the set's shade.
const SIDE_SHADE_JITTER := 0.8
## The most of a side piece's width that is tucked under, on top of the set's share.
const SIDE_TUCK_JITTER := 0.3

var _hanging: MeshInstance3D
var _strip: Node3D
var _lip: MeshInstance3D
## The floor's own material, which the lip continues.
var _floor_material: ShaderMaterial
var _runs: Array[FloorEdgePlan.Run] = []
## The lip's widths of each of [member _runs] ([method FloorEdgePlan.lip_widths]).
var _lips: Array[PackedFloat32Array] = []


## The arcs of round floors open to the camera.
var _arcs: Array[_Arc] = []


## One of them, with the lip's widths along it.
class _Arc:
	extends RefCounted
	var shape: RoundFloor
	## Radians from due south.
	var from: float
	var to: float
	var widths: PackedFloat32Array

	static func make(p_shape: RoundFloor, span: Vector2, lip: float, seed_value: int) -> _Arc:
		var arc := _Arc.new()
		arc.shape = p_shape
		arc.from = span.x
		arc.to = span.y
		arc.widths = FloorEdgePlan.lip_widths((span.y - span.x) * p_shape.edge_radius(), lip,
				hash([seed_value, roundi(span.x * 100.0), &"arc"]))
		return arc


## One drawing to put down.
class _Piece:
	extends RefCounted
	var texture: Texture2D
	## What the drawing is of, for its eyes (null: it has none).
	var art: SceneryArt
	var infection: int = InfectionPick.CLEAN
	## Its corners in the world: top left, top right, bottom right, bottom left.
	var corners: PackedVector3Array
	## The place in the drawing of each of the corners, as shares of its width and height.
	var shown := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	## Multiplies the drawing's colours (1 = as drawn).
	var shade: float = 1.0

	func show_art(drawing: SceneryArt, how_infected: int) -> void:
		art = drawing
		infection = how_infected
		texture = drawing.texture_at(how_infected)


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
	var runs: Array[FloorEdgePlan.Run] = FloorEdgePlan.without_rows(FloorEdgePlan.runs(context.floors, gates), context.round_rows)
	if fogged:
		runs = runs.filter(func(run: FloorEdgePlan.Run) -> bool: return run.side == FloorEdgePlan.Edge.NEAR)
	_runs = runs
	for run: FloorEdgePlan.Run in runs:
		var near: bool = run.side == FloorEdgePlan.Edge.NEAR
		_lips.append(FloorEdgePlan.lip_widths(run.to - run.from, tiles.edge_lip_near if near else tiles.edge_lip_side,
				hash([context.seed_value, run.side, roundi(run.line * 100.0), roundi(run.from * 100.0)])))
	for round_floor: RoundFloor in context.rounds:
		for arc: Vector2 in round_floor.near_arcs():
			_arcs.append(_Arc.make(round_floor, arc, tiles.edge_lip_near, context.seed_value))
	_build_lip()
	var rng := RandomNumberGenerator.new()
	rng.seed = context.seed_value
	var hanging: Array[_Piece] = _hanging_pieces(context, tiles, runs, rng)
	if tiles.has_band():
		var sides: Array[FloorEdgePlan.Edge] = [FloorEdgePlan.Edge.LEFT, FloorEdgePlan.Edge.RIGHT]
		hanging.append_array(_band_pieces(context, tiles, runs,
				FloorEdgePlan.without_rows(FloorEdgePlan.runs(context.floors, gates, sides), context.round_rows)
				if fogged else ([] as Array[FloorEdgePlan.Run])))
	if not hanging.is_empty():
		_hanging = _mesh_of("Hanging", hanging, SceneryLook.flat_material)
		add_child(_hanging)
		SceneryLook.set_brightness(_hanging, context.floor_brightness())
		var eyes: MeshInstance3D = _eyes_of(hanging, context.floor_brightness())
		if eyes != null:
			_hanging.add_child(eyes)
	var spots: PackedVector2Array = _rim_spots(context, tiles, runs, rng)
	if fogged:
		var into_fog: Array[FloorEdgePlan.Run] = FloorEdgePlan.without_rows(FloorEdgePlan.runs(context.floors, gates,
				[FloorEdgePlan.Edge.LEFT, FloorEdgePlan.Edge.RIGHT, FloorEdgePlan.Edge.FAR]), context.round_rows)
		spots.append_array(FloorEdgePlan.through_fog(into_fog, context.floors,
				context.inner_walls + ClusterField.ways_and_finds(context), ClusterField.clear_circles(context),
				fog.plant_inward, fog.plant_spacing, fog.plant_chance, rng))
	for round_floor: RoundFloor in context.rounds:
		for arc: Vector2 in round_floor.near_arcs():
			spots.append_array(_arc_spots(round_floor, arc, tiles.edge_plant_spacing, tiles.edge_plant_chance, STRIP, rng))
		if fogged:
			spots.append_array(_arc_spots(round_floor, round_floor.fogged_arc(), fog.plant_spacing, fog.plant_chance,
					fog.plant_inward, rng))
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
	_arcs = []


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
	for arc: _Arc in _arcs:
		var turn: float = (arc.to - arc.from) / maxi(arc.widths.size(), 1)
		for i: int in arc.widths.size():
			var wide: float = arc.widths[i]
			if wide <= 0.0:
				continue
			var before: float = arc.widths[i - 1] if i > 0 else 0.0
			var after: float = arc.widths[i + 1] if i + 1 < arc.widths.size() else 0.0
			# (outwards, along the step), seen from above in the order of the straight ones: left to right, far to near.
			for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
				var at: Vector2 = arc.shape.at(arc.from + turn * (i + corner.y), -wide * corner.x)
				points.append(Vector3(at.x, 0.0, at.y))
				uvs.append(Vector2(wide * corner.x, FloorEdgePlan.LIP_STEP * corner.y))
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


func _hanging_pieces(context: SceneryContext, tiles: FloorTileSet, runs: Array[FloorEdgePlan.Run],
		rng: RandomNumberGenerator) -> Array[_Piece]:
	var pieces: Array[_Piece] = []
	var front: Array[SceneryArt] = FloorTileSet.drawn(tiles.edge_front) if not tiles.has_band() else ([] as Array[SceneryArt])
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


## The thick ground under the near ones of [param runs]: a band of soil and the ragged pieces at its foot, both picked by a
## generator of their own. Towards the corners with [param fogged_sides] the underside rises, a few pixels at a time.
func _band_pieces(context: SceneryContext, tiles: FloorTileSet, runs: Array[FloorEdgePlan.Run],
		fogged_sides: Array[FloorEdgePlan.Run]) -> Array[_Piece]:
	var pieces: Array[_Piece] = []
	var bands: Array[SceneryArt] = FloorTileSet.drawn(tiles.edge_band)
	var feet: Array[SceneryArt] = FloorTileSet.drawn(tiles.edge_foot)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([context.seed_value, &"band"])
	var ends: Array[Vector3] = FloorEdgePlan.corners(runs + fogged_sides)
	var last_band: int = -1
	var last_foot: int = -1
	for run: FloorEdgePlan.Run in runs:
		if run.side != FloorEdgePlan.Edge.NEAR:
			continue
		var fog_from: bool = ends.has(Vector3(run.from, run.line, -1.0))
		var fog_to: bool = ends.has(Vector3(run.to, run.line, 1.0))
		for span: Vector2 in FloorEdgePlan.band_spans(run.from, run.to):
			last_band = _other(bands.size(), last_band, rng)
			var band: SceneryArt = bands[last_band]
			var foot: SceneryArt = null
			if not feet.is_empty():
				last_foot = _other(feet.size(), last_foot, rng)
				foot = feet[last_foot]
			var infection: int = context.infection_at(Vector2((span.x + span.y) * 0.5, run.line))
			var wide: float = (span.y - span.x) * SceneryArt.PIXELS_PER_METRE
			# How many pixels thick the band is at the piece's left and right end.
			var thick := Vector2.ZERO
			for side: int in 2:
				thick[side] = clampf(roundf(tiles.edge_thickness * FloorEdgePlan.band_share(span[side], run, fog_from, fog_to,
						tiles.edge_band_rise, tiles.edge_band_end) * SceneryArt.PIXELS_PER_METRE), 1.0, band.pixel_size().y)
			var corner := Vector3(span.x, 0.0, run.line + TOP_OUT)
			pieces.append(_below(band, infection, Vector2(0.0, wide), Vector2.ZERO, thick, corner))
			if foot == null:
				continue
			corner.z += FOOT_BEFORE
			var step: float = wide if thick.x == thick.y else float(FOOT_SLICE)
			var from: float = 0.0
			while from < wide:
				var to: float = minf(from + step, wide)
				var top: float = roundf(lerpf(thick.x, thick.y, (from + to) * 0.5 / wide)) - FOOT_TUCK
				var tall: float = foot.pixel_size().y
				pieces.append(_below(foot, infection, Vector2(from, to if to == wide else to + FOOT_LAP), Vector2(top, top),
						Vector2(tall, tall), corner))
				from = to
	for arc: _Arc in _arcs:
		_arc_band(pieces, context, tiles, arc, bands, feet, rng)
	return pieces


## The band under a round floor's edge: the same drawings, cut into strips a few pixels wide that follow the curve.
func _arc_band(pieces: Array[_Piece], context: SceneryContext, tiles: FloorTileSet, arc: _Arc, bands: Array[SceneryArt],
		feet: Array[SceneryArt], rng: RandomNumberGenerator) -> void:
	var run := FloorEdgePlan.Run.new()
	run.side = FloorEdgePlan.Edge.NEAR
	run.from = arc.shape.at(arc.from).x
	run.to = arc.shape.at(arc.to).x
	var last_band: int = -1
	var last_foot: int = -1
	for span: Vector2 in FloorEdgePlan.band_spans(run.from, run.to):
		last_band = _other(bands.size(), last_band, rng)
		last_foot = _other(feet.size(), last_foot, rng) if not feet.is_empty() else -1
		var middle: float = (span.x + span.y) * 0.5
		var infection: int = context.infection_at(Vector2(middle, arc.shape.near_z(middle)))
		var wide: float = (span.y - span.x) * SceneryArt.PIXELS_PER_METRE
		var from: float = 0.0
		while from < wide:
			var to: float = minf(from + FOOT_SLICE, wide)
			var ends := Vector2(span.x + from / SceneryArt.PIXELS_PER_METRE, span.x + to / SceneryArt.PIXELS_PER_METRE)
			var thick: float = clampf(roundf(tiles.edge_thickness * SceneryArt.PIXELS_PER_METRE * FloorEdgePlan.band_share(
					(ends.x + ends.y) * 0.5, run, true, true, tiles.edge_band_rise, tiles.edge_band_end)), 1.0,
					bands[last_band].pixel_size().y)
			var corner := Vector3(span.x, 0.0, TOP_OUT)
			_curve(pieces, _below(bands[last_band], infection, Vector2(from, to), Vector2.ZERO, Vector2(thick, thick), corner),
					arc.shape, ends)
			if last_foot >= 0:
				corner.z += FOOT_BEFORE
				var tall: float = feet[last_foot].pixel_size().y
				_curve(pieces, _below(feet[last_foot], infection, Vector2(from, to), Vector2.ONE * (thick - FOOT_TUCK),
						Vector2(tall, tall), corner), arc.shape, ends)
			from = to


## Moves the two ends of [param piece] (x from [param ends].x to .y) to the edge of [param shape].
static func _curve(pieces: Array[_Piece], piece: _Piece, shape: RoundFloor, ends: Vector2) -> void:
	for i: int in 4:
		piece.corners[i].z += shape.near_z(ends.x if i in [0, 3] else ends.y)
	pieces.append(piece)


## Spots for plants and stones along the edge of [param shape] from [param arc].x to .y (radians), [param inward] metres
## (least, most) onto the floor.
static func _arc_spots(shape: RoundFloor, arc: Vector2, spacing: float, chance: float, inward: Vector2,
		rng: RandomNumberGenerator) -> PackedVector2Array:
	var spots := PackedVector2Array()
	var long: float = shape.edge_radius()
	for along: float in FloorEdgePlan.spread(arc.x * long, arc.y * long, spacing, 0.4, rng):
		var at: Vector2 = shape.at(along / long, rng.randf_range(inward.x, inward.y))
		if rng.randf() < chance:
			spots.append(at)
	return spots


## A part of [param art] in the band's plane, in pixels: its [param columns] (from, to), drawn from [param top] below the
## floor on, [param rows] of it from its upper side, both at its left and right end. [param corner] is where column 0
## meets the floor's height.
static func _below(art: SceneryArt, infection: int, columns: Vector2, top: Vector2, rows: Vector2, corner: Vector3) -> _Piece:
	var piece := _Piece.new()
	piece.show_art(art, infection)
	var size: Vector2 = art.pixel_size()
	piece.shown = PackedVector2Array([Vector2(columns.x, 0) / size, Vector2(columns.y, 0) / size,
			Vector2(columns.y, rows.y) / size, Vector2(columns.x, rows.x) / size])
	piece.corners = PackedVector3Array()
	for at: Vector2 in [Vector2(columns.x, top.x), Vector2(columns.y, top.y), Vector2(columns.y, top.y + rows.y),
			Vector2(columns.x, top.x + rows.x)]:
		var metres: Vector2 = at / float(SceneryArt.PIXELS_PER_METRE)
		piece.corners.append(corner + Vector3(metres.x, -metres.y, metres.y * BAND_LEAN))
	return piece


## [param art] hanging from the floor's height, from [param x] on, [param width] metres of it, at depth [param z]; its
## foot [param out] metres nearer to the camera.
static func _hang(context: SceneryContext, art: SceneryArt, x: float, width: float, z: float,
		out: float = 0.0) -> _Piece:
	var piece := _Piece.new()
	piece.show_art(art, context.infection_at(Vector2(x + width * 0.5, z)))
	piece.shown[1].x = width / _width(art)
	piece.shown[2].x = piece.shown[1].x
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


## The eyes on [param pieces], which are drawn as they are or cut straight at a side or below; null without any.
static func _eyes_of(pieces: Array[_Piece], light: float) -> MeshInstance3D:
	var eyes := ParasiteEyes.new()
	for piece: _Piece in pieces:
		if piece.art == null:
			continue
		var size: Vector2 = piece.art.pixel_size()
		var from: Vector2 = piece.shown[0] * size
		var to := Vector2(piece.shown[1].x, minf(piece.shown[2].y, piece.shown[3].y)) * size
		var right: Vector3 = (piece.corners[1] - piece.corners[0]) / (to.x - from.x)
		var down: Vector3 = (piece.corners[3] - piece.corners[0]) / (piece.shown[3].y * size.y - from.y)
		var middle: Vector3 = (piece.corners[0] + piece.corners[1] + piece.corners[2] + piece.corners[3]) * 0.25
		eyes.add(piece.art, piece.infection, piece.corners[0], right, down, Rect2(from, to - from),
				Color(piece.shade, piece.shade, piece.shade), light, Vector2(middle.x, middle.z))
	return eyes.finish()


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
		var inward: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
		var uv: Array[Vector2] = []
		for i: int in 4:
			uv.append((Vector2(0.0, rows[piece.texture]) + size * piece.shown[i] + inward[i] * UV_INSET) / Vector2(sheet_size))
		for i: int in [0, 1, 2, 0, 2, 3]:
			points.append(piece.corners[i])
			uvs.append(uv[i])
			colors.append(Color(piece.shade, piece.shade, piece.shade))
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
