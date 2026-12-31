class_name FindData
extends Resource
## One walk-in find (`data/dungeon/finds/*.tres`): a place the witch can walk into, built of several drawings, that a
## stitched room may put round one of its gathering spots ([FindPicker]). Only to look at: its small collision boxes are
## all it does to the room. Never saved: it comes from the room's seed.

## Its kind: the value of the story context key [code]find[/code] ([constant StoryTriggers.FIND]).
@export var id: StringName
## A [WalkInFind] scene, authored with the gathering spot it stands round at its origin.
@export var scene: PackedScene
## The biomes it may stand in ([enum DungeonBiome.Kind]); tick at least one. The boss room never has a find.
@export_flags("Sunken forest:1", "Caves:2", "Sunlit depths:4") var biomes: int = 0
## How likely it is next to the other finds of its biome: the rare one has the smallest. Where the weights of a biome
## add up to less than 1, the rest of its rooms go without (0.35 alone = 35% of the rooms that try).
@export_range(0.0, 10.0, 0.05) var weight: float = 1.0
## Where the scene's origin is meant to stand, in metres off the gathering spot (x east, y south). Tried in order, then
## the places round each ([member FindLibrary.search], nearest first) until one fits.
@export var offsets: Array[Vector2] = [Vector2.ZERO]

## What [member scene] takes up on the ground, in metres round its origin (read once).
var _covers: Array[Rect2] = []
var _boxes: Array[Rect2] = []
var _read: bool = false


## Every place to try off the spot: the [member offsets], then ever further from each, up to [param search] metres
## along x and y in steps of [param step].
func places(search: float, step: float) -> Array[Vector2]:
	var around: Array[Vector2] = []
	var steps: int = floori(search / step + 0.001) if step > 0.0 else 0
	for x: int in range(-steps, steps + 1):
		for y: int in range(-steps, steps + 1):
			if x != 0 or y != 0:
				around.append(Vector2(x, y) * step)
	around.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		var la: float = a.length_squared()
		var lb: float = b.length_squared()
		return la < lb if not is_equal_approx(la, lb) else (a.x < b.x if a.x != b.x else a.y < b.y))
	var out: Array[Vector2] = offsets.duplicate()
	for move: Vector2 in around:
		for offset: Vector2 in offsets:
			out.append(offset + move)
	return out


func fits_biome(biome: DungeonBiome.Kind) -> bool:
	return (biomes & biome) != 0


## The floor under each of its drawings (x, z; relative to the origin).
func covers() -> Array[Rect2]:
	_read_scene()
	return _covers


## Its collision boxes (x, z; relative to the origin).
func boxes() -> Array[Rect2]:
	_read_scene()
	return _boxes


## Sets the footprint by hand, instead of reading [member scene] (tests).
func set_footprint(new_covers: Array[Rect2], new_boxes: Array[Rect2]) -> void:
	_covers = new_covers
	_boxes = new_boxes
	_read = true


func _read_scene() -> void:
	if _read or scene == null:
		return
	_read = true
	var find := scene.instantiate() as WalkInFind
	if find == null:
		push_error("FindData %s: its scene has no WalkInFind root" % id)
		return
	_covers = find.local_covers()
	_boxes = find.local_boxes()
	find.free()
