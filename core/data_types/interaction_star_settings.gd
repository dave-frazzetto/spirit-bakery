@tool
class_name InteractionStarSettings
extends Resource
## The look and timing of the star on everything the witch can use ([InteractionStar]). One for the whole game: edit
## `data/world/interaction_star.tres`.

const DEFAULT_PATH := "res://data/world/interaction_star.tres"
const PIXELS_PER_METRE := 32.0

@export_group("Drawings")
## The small star that always shows.
@export var rest: Texture2D
## The full star of a flash, and the glow behind it.
@export var full: Texture2D
@export var glow: Texture2D

@export_group("Look")
## Whole number of times the drawings are enlarged (1 = 32 pixels per metre, like all pixel art of the world).
@export_range(1, 4) var size: int = 1
## How strong the glow of a flash is, on top of the drawing's own opacity.
@export_range(0.0, 1.0, 0.05) var glow_strength: float = 1.0

@export_group("Timing")
## How long a flash lasts.
@export_range(0.05, 2.0, 0.01, "suffix:s") var flash_seconds: float = 0.22
## Shortest and longest rest between two flashes; every star draws its own each time.
@export_range(0.1, 20.0, 0.1, "suffix:s") var pause_min: float = 1.6
@export_range(0.1, 20.0, 0.1, "suffix:s") var pause_max: float = 3.0

@export_group("Place")
## Where on a drawing the star's middle sits, as a share of its size from the left and from the top.
@export var offset: Vector2 = Vector2(0.86, 0.1)
## How far it is moved from there towards the camera, so the thing it sits on never cuts it off.
@export_range(0.0, 1.0, 0.05, "suffix:m") var towards_camera: float = 0.3


static func load_default() -> InteractionStarSettings:
	var loaded: InteractionStarSettings = load(DEFAULT_PATH) as InteractionStarSettings
	return loaded if loaded != null else InteractionStarSettings.new()


## Size in metres [param drawing] is shown at.
func size_metres(drawing: Texture2D) -> Vector2:
	return drawing.get_size() * size / PIXELS_PER_METRE


## Seconds until the next flash, for a [param share] (0 to 1) of the range.
func pause(share: float) -> float:
	return lerpf(pause_min, maxf(pause_max, pause_min), share)
