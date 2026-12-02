class_name ChartData
extends Resource
## Scored notes of the night shift song (Night Shift SDD 13.4). Written by
## `tools/music`; designers may edit it by hand. Positions are beats, so the
## chart stays valid when the BPM changes.

## Beat positions from the start of the scored part (0 = first beat after calibration),
## sorted ascending, each below [member SongData.scored_bars] * beats per bar. Played once.
@export var note_beats: PackedFloat32Array = PackedFloat32Array()
