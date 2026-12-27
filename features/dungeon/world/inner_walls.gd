class_name InnerWalls
extends Node3D
## Draws the walls inside a room (floor on every side) as flat pixel pieces over the walls' undrawn boxes: a top and the
## faces the camera can see, never the far one, unlit. Low walls are one mesh per [InnerWallPlan.Group]; a giant pillar
## is a foot (all feet share one mesh, always solid) and a shaft of its own that [PillarSight] can fade. All meshes share
## one material over one sheet, so a room costs few draw calls. Looks only: built at load, never saved.

## How far a pillar's shaft stands inside its foot on every side, in metres.
const SHAFT_INSET := 0.25
const CELL := InnerWallPlan.CELL
## Pixels of a wall square, and of half of one.
const CELL_PX := 16
const HALF_PX := 8
const SHEET_WIDTH := 64
## Height of one step of the shaft's darkening, in metres.
const SHADE_STEP := 0.5
## Pulls every corner this many pixels inside its piece, so a neighbouring piece never shows through.
const UV_INSET := 0.02

var _set: InnerWallSet
var _material: StandardMaterial3D
var _sheet_size: Vector2 = Vector2.ONE
## Where each drawing starts on the sheet, in pixels from its top.
var _sheet_rows: Dictionary[SceneryArt, int] = {}
var _walls: Array[MeshInstance3D] = []
var _wall_boxes: Array[Array] = []
var _shafts: Array[MeshInstance3D] = []
var _shaft_boxes: Array[AABB] = []

# The mesh being built.
var _points := PackedVector3Array()
var _uvs := PackedVector2Array()
var _colors := PackedColorArray()


func _init() -> void:
	top_level = true


## Replaces what is drawn with pieces over [param walls] (world x/z). [param seed_value] picks the short pillars.
func build(walls: Array[Rect2], art: InnerWallSet, seed_value: int) -> void:
	clear()
	if art == null or walls.is_empty():
		return
	_set = art
	_make_sheet()
	var plan: InnerWallPlan = InnerWallPlan.plan(walls, art.pillar_min_side)
	var wall_height: float = art.wall_front.size_metres().y
	for group: InnerWallPlan.Group in plan.groups:
		_add_block(group.cells, Vector2.ZERO, wall_height, [art.wall_front, art.wall_west, art.wall_east])
		_walls.append(_finish_mesh("Wall%d" % _walls.size()))
		var boxes: Array[AABB] = []
		for wall: Rect2 in group.walls:
			boxes.append(_box(wall, 0.0, wall_height))
		_wall_boxes.append(boxes)
	var foot_height: float = art.foot_front.size_metres().y
	for foot: Rect2 in plan.pillars:
		_add_block(_local_cells(foot), foot.position, foot_height, [art.foot_front, art.foot_west, art.foot_east])
	if not plan.pillars.is_empty():
		_finish_mesh("Feet")
	for foot: Rect2 in plan.pillars:
		var shaft: Rect2 = foot.grow(-SHAFT_INSET)
		var is_short: bool = float(absi(hash([seed_value, foot.position])) % 1000) < art.short_share * 1000.0
		var top: float = foot_height + (art.short_height if is_short else art.shaft_height)
		_add_shaft(shaft, foot_height, top, is_short)
		_shafts.append(_finish_mesh("Shaft%d" % _shafts.size()))
		_shaft_boxes.append(_box(shaft, foot_height, top))


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_walls.clear()
	_wall_boxes.clear()
	_shafts.clear()
	_shaft_boxes.clear()
	_sheet_rows.clear()
	_material = null
	_set = null


## The low walls, one mesh per group of touching walls.
func get_walls() -> Array[MeshInstance3D]:
	return _walls


## The boxes (world space) of the walls in the group [param index] of [method get_walls].
func get_wall_boxes(index: int) -> Array[AABB]:
	var boxes: Array[AABB] = []
	boxes.assign(_wall_boxes[index])
	return boxes


## The pillars' shafts, the part that turns see-through.
func get_shafts() -> Array[MeshInstance3D]:
	return _shafts


## The shafts' boxes (world space), in the order of [method get_shafts].
func get_shaft_boxes() -> Array[AABB]:
	return _shaft_boxes


#region Sheet
## All drawings under each other in one texture, so everything is one material.
func _make_sheet() -> void:
	var pieces: Array[SceneryArt] = _set.pieces()
	var height: int = 0
	for art: SceneryArt in pieces:
		_sheet_rows[art] = height
		height += art.size_px.y
	var sheet := Image.create_empty(SHEET_WIDTH, height, false, Image.FORMAT_RGBA8)
	for art: SceneryArt in pieces:
		var image: Image = SceneryLook.texture_of(art).get_image()
		if image == null or (image.is_compressed() and image.decompress() != OK):
			push_warning("InnerWalls: no image for '%s'" % art.id)
			continue
		if image.get_size() != art.size_px:
			push_warning("InnerWalls: '%s' is %s, expected %s: it is cut, never rescaled" % [art.id, image.get_size(), art.size_px])
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, art.size_px), Vector2i(0, _sheet_rows[art]))
	_sheet_size = Vector2(sheet.get_size())
	_material = SceneryLook.flat_material(ImageTexture.create_from_image(sheet))
#endregion


#region Pieces
## A low block over [param cells] (moved by [param origin]): its flat top and the faces to the front, left and right
## ([param faces]), only where no other square of the block stands.
func _add_block(cells: Array[Vector2i], origin: Vector2, height: float, faces: Array[SceneryArt]) -> void:
	var taken: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		taken[cell] = true
	for cell: Vector2i in cells:
		_add_top(cell, taken, origin, height, Color.WHITE)
		_add_faces(cell, taken, origin, Vector2(0.0, height), faces, Vector2i(0, faces[0].size_px.y), Color.WHITE)


## The top of one square in four quarters, each picked by the three squares next to it.
func _add_top(cell: Vector2i, taken: Dictionary[Vector2i, bool], origin: Vector2, height: float, shade: Color) -> void:
	for quarter: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var side: Vector2i = quarter * 2 - Vector2i.ONE
		var beside: bool = taken.has(cell + Vector2i(side.x, 0))
		var along: bool = taken.has(cell + Vector2i(0, side.y))
		var art: SceneryArt = _set.wall_top
		var tile := Vector2i(_middle(cell.x) if beside else quarter.x * 3, _middle(cell.y) if along else quarter.y * 3)
		if beside and along and not taken.has(cell + side):
			art = _set.wall_bend
			tile = Vector2i.ZERO
		var from: Vector2 = origin + (Vector2(cell) + Vector2(quarter) * 0.5) * CELL
		var to: Vector2 = from + Vector2.ONE * CELL * 0.5
		_add_quad([Vector3(from.x, height, from.y), Vector3(to.x, height, from.y), Vector3(to.x, height, to.y),
				Vector3(from.x, height, to.y)], art, Rect2i(tile * CELL_PX + quarter * HALF_PX, Vector2i.ONE * HALF_PX), shade)


## The upright faces of one square between the heights [param span], showing the rows [param rows] (from, to) of
## [param faces] (front, left, right).
func _add_faces(cell: Vector2i, taken: Dictionary[Vector2i, bool], origin: Vector2, span: Vector2, faces: Array[SceneryArt],
		rows: Vector2i, shade: Color) -> void:
	var near: Vector2 = origin + Vector2(cell) * CELL
	var far: Vector2 = near + Vector2.ONE * CELL
	if not taken.has(cell + Vector2i.LEFT):
		_add_face(Vector2(near.x, near.y), Vector2(near.x, far.y), taken.has(cell + Vector2i.UP), taken.has(cell + Vector2i.DOWN),
				cell.y, span, faces[1], rows, shade)
	if not taken.has(cell + Vector2i.RIGHT):
		_add_face(Vector2(far.x, far.y), Vector2(far.x, near.y), taken.has(cell + Vector2i.DOWN), taken.has(cell + Vector2i.UP),
				cell.y, span, faces[2], rows, shade)
	if not taken.has(cell + Vector2i.DOWN):
		_add_face(Vector2(near.x, far.y), Vector2(far.x, far.y), taken.has(cell + Vector2i.LEFT), taken.has(cell + Vector2i.RIGHT),
				cell.x, span, faces[0], rows, shade)


## One upright square from [param left] to [param right] as seen when looking at it, in two halves: an end of the
## drawing where the wall ends, else its repeating middle.
func _add_face(left: Vector2, right: Vector2, goes_on_left: bool, goes_on_right: bool, along: int, span: Vector2,
		art: SceneryArt, rows: Vector2i, shade: Color) -> void:
	var middle: Vector2 = (left + right) * 0.5
	for half: int in 2:
		var from: Vector2 = middle if half == 1 else left
		var to: Vector2 = right if half == 1 else middle
		var tile: int = _middle(along) if (goes_on_right if half == 1 else goes_on_left) else half * 3
		_add_quad([Vector3(from.x, span.y, from.y), Vector3(to.x, span.y, to.y), Vector3(to.x, span.x, to.y),
				Vector3(from.x, span.x, from.y)], art,
				Rect2i(tile * CELL_PX + half * HALF_PX, rows.x, HALF_PX, rows.y - rows.x), shade)


## The shaft from [param bottom] to [param top], its drawing repeated upwards and darker step by step.
func _add_shaft(rect: Rect2, bottom: float, top: float, with_top: bool) -> void:
	var faces: Array[SceneryArt] = [_set.shaft_front, _set.shaft_west, _set.shaft_east]
	var cells: Array[Vector2i] = _local_cells(rect)
	var taken: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		taken[cell] = true
	var art_height: int = _set.shaft_front.size_px.y
	var step_px: int = roundi(SHADE_STEP * SceneryArt.PIXELS_PER_METRE)
	var y: float = bottom
	var row: int = art_height
	while y < top - 0.001:
		# Small steps while it darkens, whole drawings above.
		var rows: int = mini(step_px if y < _set.dark_to else art_height, row)
		var next: float = y + float(rows) / SceneryArt.PIXELS_PER_METRE
		for cell: Vector2i in cells:
			_add_faces(cell, taken, rect.position, Vector2(y, next), faces, Vector2i(row - rows, row), _shade_at(y))
		row -= rows
		if row <= 0:
			row = art_height
		y = next
	if with_top:
		for cell: Vector2i in cells:
			_add_top(cell, taken, rect.position, y, _shade_at(y))


func _shade_at(height: float) -> Color:
	return Color.WHITE.lerp(_set.dark_color, clampf(inverse_lerp(_set.dark_from, maxf(_set.dark_to, _set.dark_from + 0.01), height), 0.0, 1.0))


## Which of the two squares of a drawing's repeating middle stands at [param along].
static func _middle(along: int) -> int:
	return 1 + posmod(along, 2)


## The squares of a pillar counted from its own corner: it may stand off the walls' grid.
static func _local_cells(rect: Rect2) -> Array[Vector2i]:
	return InnerWallPlan.cells_of(Rect2(Vector2.ZERO, rect.size))


static func _box(rect: Rect2, bottom: float, top: float) -> AABB:
	return AABB(Vector3(rect.position.x, bottom, rect.position.y), Vector3(rect.size.x, top - bottom, rect.size.y))
#endregion


#region Mesh
## [param corners]: top left, top right, bottom right, bottom left as seen from the front. [param region]: pixels of
## [param art].
func _add_quad(corners: Array[Vector3], art: SceneryArt, region: Rect2i, shade: Color) -> void:
	var from: Vector2 = (Vector2(region.position) + Vector2(0, _sheet_rows[art]) + Vector2.ONE * UV_INSET) / _sheet_size
	var to: Vector2 = (Vector2(region.end) + Vector2(0, _sheet_rows[art]) - Vector2.ONE * UV_INSET) / _sheet_size
	var uvs: Array[Vector2] = [from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		_points.append(corners[i])
		_uvs.append(uvs[i])
		_colors.append(shade)


## Everything added since the last mesh, as a node of its own.
func _finish_mesh(node_name: String) -> MeshInstance3D:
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
	_points = PackedVector3Array()
	_uvs = PackedVector2Array()
	_colors = PackedColorArray()
	return instance
#endregion
