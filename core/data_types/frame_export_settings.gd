class_name FrameExportSettings
extends Resource
## How the animations of a hand-drawn enemy play, read by `tools/art/character_frames/build.sh`; one per enemy:
## `data/enemies/sprites/<id>_export.tres`. Run the build again after changing it.

## Animation name (a tag of the enemy's Pixelorama project) -> frames per second. Each listed animation is exported;
## a frame's own duration in Pixelorama still counts. PlaceholderBillboard plays idle, attack, hit and death.
@export var animation_fps: Dictionary[StringName, float] = {&"idle": 6.0, &"attack": 12.0, &"hit": 12.0, &"death": 10.0}
## The animations that loop; the others play once.
@export var looping: Array[StringName] = [&"idle"]
