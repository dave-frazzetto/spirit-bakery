class_name WitchLook
extends Resource
## How the walking witch is drawn and turned ([WorldWitch]); instance `data/world/witch_look.tres`.

## Animations "idle_<direction>" and "walk_<direction>" of the eight drawn directions ([constant Facing8.DRAWN]), built by
## `tools/art/character_frames/build.sh witch`. Its frames are as wide as the witch's block (32 px per metre).
@export var sprite_frames: SpriteFrames
@export_range(1.0, 30.0, 0.5) var idle_fps: float = 4.0
@export_range(1.0, 30.0, 0.5) var walk_fps: float = 8.0
## Above this speed (metres per second) she plays the walk.
@export_range(0.0, 5.0, 0.05) var walk_speed_threshold: float = 0.5
## Degrees her facing's sector is widened on each side before she turns (no flicker on a stick or touch).
@export_range(0.0, 22.0, 0.5) var stickiness_degrees: float = 8.0
## Seconds one half of a diagonal must be held alone before she turns to it: letting go of two keys a few frames apart
## leaves her facing the diagonal.
@export_range(0.0, 0.3, 0.01) var diagonal_release_seconds: float = 0.08
