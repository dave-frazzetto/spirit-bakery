@tool
class_name GlowLook
extends Resource
## How one kind of glow looks ([GlowSprite]): a halo behind the bright thing and a pool on the floor under it. Both are
## drawings at 32 pixels per metre, never rescaled: a bigger glow is a bigger drawing. Each is a strip of [member frames]
## equal frames from the smallest glow to the largest, in the palette's colours, in two or three hard see-through steps.

enum Motion {
	## The first frame, always.
	STILL,
	## A flame: jumps between the frames at random.
	FLICKER,
	## A slow breath: the frames from the smallest to the largest and back.
	PULSE,
}

const PIXELS_PER_METRE := 32

@export var id: StringName
## The halo, a strip of [member frames] frames side by side. Empty = no halo.
@export var halo: Texture2D
## The pool of light on the floor, seen from above, a strip like [member halo].
@export var pool: Texture2D
## Shows the pool. Off for the props that still light the floor with a real light (`CosmeticProp.light_energy`): both
## together are twice as bright. Turn it on once the floor no longer takes light.
@export var show_pool: bool = false
## Frames in each strip.
@export_range(1, 8) var frames: int = 1
@export var motion: Motion = Motion.STILL
## FLICKER: how long a frame holds, about. PULSE: one whole breath. In seconds.
@export_range(0.05, 20.0, 0.05) var seconds: float = 1.0
## How strong the light is, on top of the drawing's own transparency.
@export_range(0.0, 1.0, 0.05) var strength: float = 1.0


## Size of one frame of [param strip] in metres.
func size_metres(strip: Texture2D) -> Vector2:
	return Vector2(strip.get_width() / float(maxi(frames, 1)), strip.get_height()) / float(PIXELS_PER_METRE)


## The frame of a PULSE after [param time] seconds: 0, 1 .. last .. 1, 0, each held equally long.
func pulse_frame(time: float) -> int:
	var steps: int = maxi(2 * (frames - 1), 1)
	var step: int = int(fposmod(time / maxf(seconds, 0.05), 1.0) * steps) % steps
	return step if step < frames else steps - step
