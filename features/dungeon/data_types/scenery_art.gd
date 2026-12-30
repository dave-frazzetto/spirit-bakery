@tool
class_name SceneryArt
extends Resource
## One replaceable drawing of the dungeon's flat scenery, at a fixed size in pixels. With no [member texture] it
## is drawn as a plain labelled placeholder box; setting the texture (Inspector) is all it takes to replace it.
## Whose the drawing is (the owner's or Claude's) is `tools/art/claude_art.txt`, never where it is kept.

## Pixel density of every dungeon drawing: a floor square of 1 m is 32x32 pixels.
const PIXELS_PER_METRE := 32

## Stable id, the file name of the resource (and, by convention, of the drawing).
@export var id: StringName
## Name written on the placeholder.
@export var display_name: String
## The drawing. Empty = placeholder.
@export var texture: Texture2D
## The witch can use it (it carries the star), it is part of something she can use, or it is a gate: always free of the
## parasite, so it has no infected drawings and no eye, and none would be shown.
@export var usable: bool = false
## The same drawing attacked by the parasite, lightly (file name `..._infected_1`) and heavily (`..._infected_2`): same size
## and outline as [member texture]. Empty = the clean drawing is shown instead.
@export var infected_1: Texture2D
@export var infected_2: Texture2D
## Size in pixels the drawing should have (also the placeholder's size).
@export var size_px: Vector2i = Vector2i(32, 32)
## The pixel of the drawing that is tied to something (x from its left, y from its top): the cut end of a long root of
## the parasite, which [BossGloom] tucks under the mass round the boss. Unused by other drawings.
@export var anchor_px: Vector2i = Vector2i.ZERO
## The parasite's eyes in the most infected drawing there is ([member infected_2], or [member texture] of a growth that is
## the parasite itself): x and y of the middle pixel from the upper left, z the size (0 small, 1 medium, 2 large). Written
## by `tools/art/scenery/write_eyes.gd`, which finds them in the drawing; [ParasiteEyes] makes them blink.
@export var eyes: Array[Vector3i] = []
## How far behind the drawing's lowest row the middle of its ground shadow lies, in pixels on the ground. For wide round
## things seen from above (the well), whose lowest row is only their front edge; 0 for everything else.
@export_range(0, 64) var shadow_back_px: int = 0
## Fill colour of the placeholder box.
@export var color: Color = Color.WHITE
## How much the drawing glows by itself (0 = only lit by the room).
@export_range(0.0, 2.0, 0.05) var emission: float = 0.0


## True while there is no drawing.
func is_placeholder() -> bool:
	return texture == null


## The drawing at [param infection] ([InfectionPick]: 0 clean, 1 light, 2 heavy), the clean one where that is not drawn
## and always for something [member usable]. Null for a placeholder.
func texture_at(infection: int) -> Texture2D:
	var infected: Texture2D = null
	if usable:
		return texture
	if texture != null and infection == InfectionPick.LIGHT:
		infected = infected_1
	elif texture != null and infection == InfectionPick.HEAVY:
		infected = infected_2
	return infected if infected != null else texture


## The eyes ([member eyes]) in the drawing [method texture_at] gives for [param infection].
func eyes_at(infection: int) -> Array[Vector3i]:
	if usable or eyes.is_empty() or texture_at(infection) != eyed_texture():
		return []
	return eyes


## The drawing [member eyes] belong to.
func eyed_texture() -> Texture2D:
	return infected_2 if infected_2 != null else texture


## The drawing's own size, or [member size_px] for a placeholder. Pixel art is never rescaled.
func pixel_size() -> Vector2i:
	return Vector2i(texture.get_size()) if texture != null else size_px


## Size on the ground and up, in metres.
func size_metres() -> Vector2:
	return Vector2(pixel_size()) / float(PIXELS_PER_METRE)


## [member shadow_back_px] in metres.
func shadow_back_metres() -> float:
	return shadow_back_px / float(PIXELS_PER_METRE)
