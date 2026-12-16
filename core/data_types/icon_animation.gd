class_name IconAnimation
extends Resource
## A tiny idle animation for an item icon (the substance's eye): it rests on the open frame, now and then blinks
## or glances. Played by [BlinkFrames]; one `.tres` per animated icon, assigned to an item's `icon_animation`.

## Frame 0 is the resting (open) frame; the rest is the blink going down (for example half, closed). The blink plays
## them in order, then back up again (all but the last), then rests.
@export var frames: Array[Texture2D] = []
## Optional frames to glance at: one is picked at random and held for [member glance_duration].
@export var glance_frames: Array[Texture2D] = []
## Seconds of rest before the next blink or glance, picked at random between the two (each icon rolls its own).
@export_range(0.2, 30.0, 0.1) var min_interval: float = 2.0
@export_range(0.2, 30.0, 0.1) var max_interval: float = 5.0
## Seconds one whole blink takes (down and up).
@export_range(0.05, 1.0, 0.01) var blink_duration: float = 0.15
## Chance (0..1) that the next break from rest is a glance instead of a blink.
@export_range(0.0, 1.0, 0.05) var glance_chance: float = 0.25
## Seconds a glance is held.
@export_range(0.1, 3.0, 0.05) var glance_duration: float = 0.6


## The blink as a frame list: down in order, then back up (so [half, closed] plays half, closed, half).
func blink_sequence() -> Array[Texture2D]:
	var seq: Array[Texture2D] = []
	if frames.size() < 2:
		return seq
	for i: int in range(1, frames.size()):
		seq.append(frames[i])
	for i: int in range(frames.size() - 2, 0, -1):
		seq.append(frames[i])
	return seq


## Which of [param count] sequence frames shows [param elapsed] seconds into a blink of [param duration]
## (frames share the time evenly); -1 once the blink is over (back to rest).
static func sequence_index(elapsed: float, duration: float, count: int) -> int:
	if count <= 0 or duration <= 0.0 or elapsed < 0.0 or elapsed >= duration:
		return -1
	return mini(int(elapsed / duration * count), count - 1)
