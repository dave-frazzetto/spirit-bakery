class_name ChartData
extends Resource
## Scored notes of the night shift song (Night Shift SDD 13.4). Written by
## `tools/music`; designers may edit it by hand. Positions are beats, so the
## chart stays valid when the BPM changes.

## Beat positions from the start of ONE loop (0 = bar 1 beat 1), sorted ascending,
## each below the loop length in beats. Repeated for every scored loop.
@export var note_beats: PackedFloat32Array = PackedFloat32Array()
