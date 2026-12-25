@tool
class_name SceneryArt
extends Resource
## One replaceable drawing of the dungeon's flat scenery, at a fixed size in pixels. With no [member texture] it
## is drawn as a plain labelled placeholder box; setting the texture (Inspector) is all it takes to replace it.
## A drawing kept in a `placeholder` folder is a stand-in made by script, still to be drawn by hand.

## Folder name that marks a drawing as a stand-in.
const STAND_IN_FOLDER := "/placeholder/"

## Pixel density of every dungeon drawing: a floor square of 1 m is 32x32 pixels.
const PIXELS_PER_METRE := 32

## Stable id, the file name of the resource (and, by convention, of the drawing).
@export var id: StringName
## Name written on the placeholder.
@export var display_name: String
## The drawing. Empty = placeholder.
@export var texture: Texture2D
## Size in pixels the drawing should have (also the placeholder's size).
@export var size_px: Vector2i = Vector2i(32, 32)
## Fill colour of the placeholder box.
@export var color: Color = Color.WHITE
## How much the drawing glows by itself (0 = only lit by the room).
@export_range(0.0, 2.0, 0.05) var emission: float = 0.0


## True while there is no drawing.
func is_placeholder() -> bool:
	return texture == null


## True when the drawing is a stand-in made by script (it lives in a `placeholder` folder).
func is_stand_in() -> bool:
	return texture != null and texture.resource_path.contains(STAND_IN_FOLDER)


## True while a hand-made drawing is still owed: nothing drawn, or only a stand-in.
func needs_art() -> bool:
	return texture == null or is_stand_in()


## The drawing's own size, or [member size_px] for a placeholder. Pixel art is never rescaled.
func pixel_size() -> Vector2i:
	return Vector2i(texture.get_size()) if texture != null else size_px


## Size on the ground and up, in metres.
func size_metres() -> Vector2:
	return Vector2(pixel_size()) / float(PIXELS_PER_METRE)
