class_name InnerWalls
extends Node3D
## Draws a room's low walls and giant columns as flat cut-outs facing the camera, over the walls' undrawn boxes: a row of
## pieces along x, one narrow piece per half metre along z, a row on the far edge of the floor, and each column as a foot,
## drawings stacked far past the view and a second trunk behind. A column is drawn as a true screen-facing cut-out about
## its foot (the material's billboard: the whole drawing lies at the foot's depth), so it stands straight up on screen in
## every camera. Every stretch and every column is one mesh that [PillarSight] can fade; walls and columns each share one
## material over one sheet, so a room costs few draw calls. Looks only: built at load, never saved.

## Pulls every corner this many pixels inside its drawing, so a neighbour on the sheet never shows through.
const UV_INSET := 0.02
## Metres between the depths of two neighbouring pieces, so they never flicker.
const DEPTH_STEP := 0.01


## One thing that can turn see-through: a stretch of low wall or a whole column.
class Unit:
	extends RefCounted
	var mesh: MeshInstance3D
	## A column's second trunk, a child of [member mesh] so it fades with it; [PillarSight] hides it while the column is
	## see-through, or the two drawings show through each other as a lattice.
	var back: MeshInstance3D
	## The space its drawings fill: in the world for a wall, and for a column in the screen's own axes about [member foot]
	## (x to the right, y up the screen).
	var boxes: Array[AABB] = []
	## True for a column: what stands right against it is hidden by it too.
	var column: bool = false
	## Where a column's drawing stands (world).
	var foot: Vector3 = Vector3.ZERO
	## What it takes up in the world: a wall's drawings, a column's square.
	var solid: AABB = AABB()


## One drawing to put down.
class _Piece:
	extends RefCounted
	var art: SceneryArt
	var infection: int = 0
	## Where the bottom middle of the whole drawing stands.
	var at: Vector3
	## The pixel rows shown, from the drawing's bottom.
	var from_px: int = 0
	var to_px: int = 0
	var shade: Color = Color.WHITE


var _set: InnerWallSet
var _context: SceneryContext
var _seed: int = 0
var _material: StandardMaterial3D
var _column_material: StandardMaterial3D
var _sheet_size: Vector2 = Vector2.ONE
## Where each drawing (texture) starts on the sheet, in pixels from its top.
var _sheet_rows: Dictionary[Texture2D, int] = {}
var _units: Array[Unit] = []
var _far: MeshInstance3D

# The mesh being built.
var _points := PackedVector3Array()
var _uvs := PackedVector2Array()
var _colors := PackedColorArray()


func _init() -> void:
	top_level = true


## Replaces what is drawn: [param walls] are the walls inside the room, [param far] those on the far edge of the floor
## (world x/z). [param seed_value] picks the variants; [param context] tells how infected each piece is (null: clean).
## The columns round a place of [param tall_round] (the shopkeeper's) are never the short ones of [member InnerWallSet.short_share].
func build(walls: Array[Rect2], art: InnerWallSet, seed_value: int, far: Array[Rect2] = [],
		context: SceneryContext = null, tall_round: Array[Vector2] = []) -> void:
	clear()
	var rounds: Array[RoundFloor] = context.rounds if context != null else ([] as Array[RoundFloor])
	if art == null or not art.is_complete() or (walls.is_empty() and far.is_empty() and rounds.is_empty()):
		return
	_set = art
	_seed = seed_value
	_context = context
	var plan: InnerWallPlan = InnerWallPlan.plan(walls, art.pillar_min_side, far)
	# The pieces come first, so the sheet holds only the drawings this room shows.
	var far_pieces: Array[_Piece] = []
	for run: InnerWallPlan.Run in plan.far_runs:
		far_pieces.append_array(_run_pieces(run))
	for round_floor: RoundFloor in rounds:
		far_pieces.append_array(_arc_pieces(round_floor))
	var chunks: Array[Array] = []
	for run: InnerWallPlan.Run in plan.runs:
		_chunk(chunks, _run_pieces(run), func(piece: _Piece) -> float: return piece.at.x)
	_chunk_posts(chunks, plan.posts)
	var columns: Array[Array] = []
	for rect: Rect2 in plan.pillars:
		columns.append(_column_pieces(rect, InnerWallPlan.stays_tall(rect, tall_round)))
	var all: Array[_Piece] = far_pieces.duplicate()
	for list: Array in chunks + columns:
		all.append_array(list)
	if all.is_empty():
		return
	_make_sheet(all)
	var lean: Basis = SceneryLook.lean_basis()
	if not far_pieces.is_empty():
		_far = _finish_mesh("FarRow", far_pieces, lean, null)
	for list: Array in chunks:
		var unit := Unit.new()
		unit.mesh = _finish_mesh("Wall%d" % _units.size(), list, lean, unit)
		_units.append(unit)
	for i: int in columns.size():
		var unit := Unit.new()
		unit.column = true
		_column_unit(unit, plan.pillars[i], columns[i], i)
		_units.append(unit)


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_units.clear()
	_far = null
	_sheet_rows.clear()
	_material = null
	_column_material = null
	_set = null
	_context = null


## Everything that can turn see-through: the stretches of low wall first, then the columns.
func get_units() -> Array[Unit]:
	return _units


func get_walls() -> Array[MeshInstance3D]:
	return _meshes(false)


func get_columns() -> Array[MeshInstance3D]:
	return _meshes(true)


## The row on the far edge of the floor (null without one); nothing stands behind it, so it never fades.
func get_far_row() -> MeshInstance3D:
	return _far


## Gives [param block] a round collision inside its square: a column's foot is round.
static func round_off(block: WallBlock) -> void:
	for child: Node in block.get_children(true):
		var collision := child as CollisionShape3D
		if collision == null or not collision.shape is BoxShape3D:
			continue
		var box := collision.shape as BoxShape3D
		var cylinder := CylinderShape3D.new()
		cylinder.radius = minf(box.size.x, box.size.z) * 0.5
		cylinder.height = box.size.y
		collision.shape = cylinder


## Draws one cut-out solid and one faded under [param holder] so both are compiled ahead of play.
static func warm_up(holder: Node3D, at: Vector3, facing: Basis) -> Array[Material]:
	var art := SceneryArt.new()
	art.size_px = Vector2i(8, 8)
	var solid: StandardMaterial3D = _cutout(SceneryLook.texture_of(art))
	var faded: StandardMaterial3D = _cutout(SceneryLook.texture_of(art))
	faded.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	faded.albedo_color.a = 0.5
	var kept: Array[Material] = [solid, faded]
	# The columns' billboards are other shaders.
	for mat: StandardMaterial3D in [solid, faded]:
		var turned: StandardMaterial3D = mat.duplicate() as StandardMaterial3D
		turned.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		kept.append(turned)
	for mat: Material in kept:
		var mesh := MeshInstance3D.new()
		mesh.mesh = SceneryLook.quad(Vector2.ONE * 0.2)
		mesh.material_override = mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mesh)
		mesh.global_transform = Transform3D(facing, at)
	return kept


func _meshes(columns: bool) -> Array[MeshInstance3D]:
	var list: Array[MeshInstance3D] = []
	for unit: Unit in _units:
		if unit.column == columns:
			list.append(unit.mesh)
	return list


#region Pieces
func _piece(art: SceneryArt, at: Vector3, infection: int) -> _Piece:
	var piece := _Piece.new()
	piece.art = art
	piece.infection = infection
	piece.at = at
	piece.to_px = art.pixel_size().y
	return piece


func _infection_at(at: Vector2) -> int:
	return _context.infection_at(at) if _context != null else InfectionPick.CLEAN


## A piece of wall at [param x], [param z], moved, sunk and darkened a little by the set's jitters so a row never repeats
## itself evenly.
func _wall_piece(art: SceneryArt, x: float, z: float) -> _Piece:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, roundi(x * 100.0), roundi(z * 100.0), "wall"])
	var at := Vector3(x + rng.randf_range(-1.0, 1.0) * _set.jitter_side, 0.0,
			z + _set.wall_forward + rng.randf_range(-1.0, 1.0) * _set.jitter_depth)
	var piece: _Piece = _piece(art, at, _infection_at(Vector2(x, z)))
	# Sunk: the lowest rows are left out and the rest stands on the floor.
	piece.from_px = rng.randi_range(0, mini(_set.sink_px, piece.to_px - 1))
	var shade: float = _set.low_wall_brightness * (1.0 - rng.randf() * _set.shade_jitter)
	piece.shade = Color(shade, shade, shade)
	return piece


func _run_pieces(run: InnerWallPlan.Run) -> Array[_Piece]:
	var widths := PackedFloat32Array()
	for art: SceneryArt in _set.low_walls:
		widths.append(art.size_metres().x)
	var narrow := PackedFloat32Array()
	for art: SceneryArt in _set.low_walls_narrow:
		narrow.append(art.size_metres().x)
	var end_width: float = _set.low_wall_end.size_metres().x if _set.low_wall_end != null else 0.0
	var pieces: Array[_Piece] = []
	for placed: InnerWallPlan.Placed in InnerWallPlan.fill(run.from, run.to, widths, narrow, end_width,
			_set.piece_overlap, _set.overhang, hash([_seed, roundi(run.z * 100.0)])):
		var art: SceneryArt = _set.low_wall_end
		if placed.kind == InnerWallPlan.Placed.Kind.WIDE:
			art = _set.low_walls[placed.index]
		elif placed.kind == InnerWallPlan.Placed.Kind.NARROW:
			art = _set.low_walls_narrow[placed.index]
		pieces.append(_wall_piece(art, placed.x, run.z))
		pieces[-1].at.z += DEPTH_STEP * (pieces.size() % 2)
	return pieces


## The far row of a round floor, along its edge.
func _arc_pieces(round_floor: RoundFloor) -> Array[_Piece]:
	var step: float = INF
	for art: SceneryArt in _set.low_walls:
		step = minf(step, art.size_metres().x - _set.piece_overlap)
	var pieces: Array[_Piece] = []
	var last: int = -1
	for place: Vector3 in round_floor.far_places(maxf(step, 0.5)):
		var list: Array[SceneryArt] = _set.low_walls if place.z > 0.5 else _set.low_walls_narrow
		var index: int = posmod(hash([_seed, roundi(place.x * 100.0), roundi(place.y * 100.0), "arc"]), list.size())
		if index == last:
			index = (index + 1) % list.size()
		last = index
		pieces.append(_wall_piece(list[index], place.x, place.y))
		pieces[-1].at.z += DEPTH_STEP * (pieces.size() % 2)
	return pieces


## Cuts [param pieces] (in order along [param place]) into stretches of about [member InnerWallSet.chunk_metres].
func _chunk(chunks: Array[Array], pieces: Array[_Piece], place: Callable) -> void:
	var chunk: Array[_Piece] = []
	for piece: _Piece in pieces:
		if not chunk.is_empty() and float(place.call(piece)) - float(place.call(chunk[0])) >= _set.chunk_metres - 0.01:
			chunks.append(chunk)
			chunk = []
		chunk.append(piece)
	if not chunk.is_empty():
		chunks.append(chunk)


## The pieces of the walls along z: each line of squares is cut into stretches, far to near.
func _chunk_posts(chunks: Array[Array], posts: Array[Vector2]) -> void:
	var lines: Dictionary[float, Array] = {}
	for post: Vector2 in posts:
		lines.get_or_add(post.x, []).append(post)
	for x: float in lines:
		var line: Array[_Piece] = []
		var last: float = -INF
		for post: Vector2 in lines[x]:
			if post.y - last > InnerWallPlan.CELL + 0.01 and not line.is_empty():
				_chunk(chunks, line, func(piece: _Piece) -> float: return piece.at.z)
				line = []
			var index: int = posmod(hash([_seed, roundi(post.x * 100.0), roundi(post.y * 100.0)]), _set.low_walls_narrow.size())
			line.append(_wall_piece(_set.low_walls_narrow[index], post.x, post.y))
			last = post.y
		_chunk(chunks, line, func(piece: _Piece) -> float: return piece.at.z)


## One column, back to front: the second trunk, the foot, and the drawings stacked on the foot's top. They share one
## infection, so a vein runs on from one to the next.
func _column_pieces(rect: Rect2, stays_tall: bool) -> Array[_Piece]:
	var wide: bool = minf(rect.size.x, rect.size.y) >= _set.wide_min_side - 0.001
	var foot: SceneryArt = _set.column_wide_foot if wide else _set.column_foot
	var shaft: SceneryArt = _set.column_wide_shaft if wide else _set.column_shaft
	var centre: Vector2 = rect.get_center()
	var at := Vector3(centre.x, 0.0, centre.y + _set.column_forward)
	var infection: int = _infection_at(centre)
	var roll: int = posmod(hash([_seed, roundi(centre.x * 100.0), roundi(centre.y * 100.0)]), 1000)
	var foot_px: int = foot.pixel_size().y
	var is_short: bool = not stays_tall and float(roll) < _set.short_share * 1000.0
	var top_px: int = foot_px + roundi((_set.short_height if is_short else _set.shaft_height) * SceneryArt.PIXELS_PER_METRE)
	var pieces: Array[_Piece] = []
	if _set.column_back != null:
		var offset: float = _set.back_offset_px * (1.5 if wide else 1.0) / SceneryArt.PIXELS_PER_METRE
		_stack(pieces, _set.column_back, null, -1, at + Vector3(offset, 0.0, -0.05), 0, top_px, infection)
	pieces.append(_piece(foot, at, infection))
	var knot: SceneryArt = null
	if not wide and _set.column_shaft_knot != null and float((roll / 7) % 100) < _set.knot_share * 100.0:
		knot = _set.column_shaft_knot
	_stack(pieces, shaft, knot, roll % 3, at, foot_px, top_px, infection)
	return pieces


## [param art] again and again from [param from_px] up to [param top_px] above [param at]; drawing number [param knot_at]
## is [param knot] instead.
func _stack(pieces: Array[_Piece], art: SceneryArt, knot: SceneryArt, knot_at: int, at: Vector3, from_px: int,
		top_px: int, infection: int) -> void:
	var y: int = from_px
	var number: int = 0
	while y < top_px:
		var drawing: SceneryArt = knot if knot != null and number == knot_at else art
		var piece: _Piece = _piece(drawing, at + Vector3.UP * (float(y) / SceneryArt.PIXELS_PER_METRE), infection)
		piece.to_px = mini(piece.to_px, top_px - y)
		piece.shade = _shade_at(float(y) / SceneryArt.PIXELS_PER_METRE)
		pieces.append(piece)
		y += drawing.pixel_size().y
		number += 1


func _shade_at(height: float) -> Color:
	return Color.WHITE.lerp(_set.dark_color, clampf(inverse_lerp(_set.dark_from, maxf(_set.dark_to, _set.dark_from + 0.01), height), 0.0, 1.0))


## The mesh of one column about its foot, and what it fills on screen: the foot (low and wide) and the trunks (tall).
func _column_unit(unit: Unit, rect: Rect2, pieces: Array, number: int) -> void:
	var centre: Vector2 = rect.get_center()
	unit.foot = Vector3(centre.x, 0.0, centre.y + _set.column_forward)
	var top: float = 0.0
	var foot := Vector2.ZERO
	var left: float = 0.0
	var right: float = 0.0
	for piece: _Piece in pieces:
		piece.at -= unit.foot
		var size: Vector2 = Vector2(piece.art.pixel_size()) / SceneryArt.PIXELS_PER_METRE
		top = maxf(top, piece.at.y + float(piece.to_px) / SceneryArt.PIXELS_PER_METRE)
		if piece.art == _set.column_foot or piece.art == _set.column_wide_foot:
			foot = size
		else:
			left = minf(left, piece.at.x - size.x * 0.5)
			right = maxf(right, piece.at.x + size.x * 0.5)
	unit.boxes = [AABB(Vector3(-foot.x * 0.5, 0.0, -0.05), Vector3(foot.x, foot.y, 0.1)),
			AABB(Vector3(left, foot.y, -0.05), Vector3(right - left, maxf(top - foot.y, 0.0), 0.1))]
	unit.solid = AABB(Vector3(rect.position.x, 0.0, rect.position.y), Vector3(rect.size.x, top, rect.size.y))
	var front: Array = pieces.filter(func(piece: _Piece) -> bool: return piece.art != _set.column_back)
	var behind: Array = pieces.filter(func(piece: _Piece) -> bool: return piece.art == _set.column_back)
	unit.mesh = _finish_mesh("Column%d" % number, front, Basis.IDENTITY, null)
	unit.mesh.position = unit.foot
	unit.mesh.material_override = _column_material
	var eyes := unit.mesh.get_node_or_null(NodePath(ParasiteEyes.NODE_NAME)) as MeshInstance3D
	# The drawing turns about its foot, so up on screen leans away in the world: the box for culling takes it all in.
	var half: float = maxf(foot.x * 0.5, maxf(-left, right)) + 0.5
	unit.mesh.custom_aabb = AABB(Vector3(-half, -half, -top), Vector3(half * 2.0, top + half, top + half))
	# A faded column is sorted by its foot, not by the middle of that box.
	unit.mesh.sorting_use_aabb_center = false
	if eyes != null:
		eyes.material_override = ParasiteEyes.materials()[1]
		eyes.custom_aabb = unit.mesh.custom_aabb
		# The pieces were placed about the foot; all of the column stands there.
		var places: PackedVector2Array = eyes.get_meta(ParasiteEyes.PLACES_META)
		places.fill(Vector2(unit.foot.x, unit.foot.z))
		eyes.set_meta(ParasiteEyes.PLACES_META, places)
	if behind.is_empty():
		return
	unit.back = _finish_mesh("Back", behind, Basis.IDENTITY, null)
	unit.back.reparent(unit.mesh, false)
	unit.back.material_override = _column_material
	unit.back.custom_aabb = unit.mesh.custom_aabb
	unit.back.sorting_use_aabb_center = false
#endregion


#region Mesh
## The drawings of [param pieces] under each other in one texture, so everything is one material.
func _make_sheet(pieces: Array[_Piece]) -> void:
	var textures: Array[Texture2D] = []
	var width: int = 1
	var height: int = 0
	for piece: _Piece in pieces:
		var texture: Texture2D = SceneryLook.texture_of(piece.art, piece.infection)
		if _sheet_rows.has(texture):
			continue
		_sheet_rows[texture] = height
		textures.append(texture)
		width = maxi(width, texture.get_width())
		height += texture.get_height()
	var sheet := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	for texture: Texture2D in textures:
		var image: Image = SceneryLook.image_of(texture)
		if image == null:
			push_warning("InnerWalls: no image for '%s'" % texture.resource_path)
			continue
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(0, _sheet_rows[texture]))
	_sheet_size = Vector2(sheet.get_size())
	_material = _cutout(ImageTexture.create_from_image(sheet))
	var brightness: float = _context.biome.wall_brightness if _context != null else 1.0
	_material.albedo_color = Color(brightness, brightness, brightness)
	_column_material = _material.duplicate() as StandardMaterial3D
	_column_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED


static func _cutout(sheet: Texture2D) -> StandardMaterial3D:
	var mat: StandardMaterial3D = SceneryLook.flat_material(sheet)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	return mat


## A mesh of its own for [param pieces], far to near (a faded mesh is drawn in this order), leaning by [param lean]. Adds
## the space they fill to [param unit].
func _finish_mesh(node_name: String, pieces: Array, lean: Basis, unit: Unit) -> MeshInstance3D:
	var ordered: Array = pieces.duplicate()
	if unit != null or node_name == "FarRow":
		ordered.sort_custom(func(a: _Piece, b: _Piece) -> bool: return a.at.z < b.at.z)
	var box := AABB()
	var eyes := ParasiteEyes.new()
	var light: float = _context.wall_brightness() if _context != null else 1.0
	for piece: _Piece in ordered:
		var texture: Texture2D = SceneryLook.texture_of(piece.art, piece.infection)
		var size: Vector2i = Vector2i(texture.get_size())
		var half: float = size.x * 0.5 / SceneryArt.PIXELS_PER_METRE
		var height: float = float(piece.to_px - piece.from_px) / SceneryArt.PIXELS_PER_METRE
		var corners: Array[Vector3] = []
		for corner: Vector2 in [Vector2(-half, height), Vector2(half, height), Vector2(half, 0.0), Vector2(-half, 0.0)]:
			corners.append(piece.at + lean * Vector3(corner.x, corner.y, 0.0))
		var pixel: float = 1.0 / SceneryArt.PIXELS_PER_METRE
		# BossGloom darkens a wall by the middle of its drawing: the lids take the same place, so they get the same step.
		var middle: Vector3 = (corners[0] + corners[2]) * 0.5
		eyes.add(piece.art, piece.infection, corners[0], lean.x * pixel, -lean.y * pixel,
				Rect2(0, size.y - piece.to_px, size.x, piece.to_px - piece.from_px), piece.shade, light, Vector2(middle.x, middle.z))
		var top: float = _sheet_rows[texture] + size.y - piece.to_px
		var bottom: float = _sheet_rows[texture] + size.y - piece.from_px
		var from: Vector2 = (Vector2(0.0, top) + Vector2.ONE * UV_INSET) / _sheet_size
		var to: Vector2 = (Vector2(size.x, bottom) - Vector2.ONE * UV_INSET) / _sheet_size
		var uvs: Array[Vector2] = [from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			_points.append(corners[i])
			_uvs.append(uvs[i])
			_colors.append(piece.shade)
		var filled := AABB(corners[3], Vector3.ZERO)
		for corner: Vector3 in corners:
			filled = filled.expand(corner)
		box = filled if box.size == Vector3.ZERO else box.merge(filled)
	if unit != null:
		unit.boxes = [box]
		unit.solid = box
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = _material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	var blinking: MeshInstance3D = eyes.finish()
	if blinking != null:
		instance.add_child(blinking)
	_points = PackedVector3Array()
	_uvs = PackedVector2Array()
	_colors = PackedColorArray()
	return instance
#endregion
