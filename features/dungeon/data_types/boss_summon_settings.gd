class_name BossSummonSettings
extends Resource
## How the boss comes up out of the pentagram (`data/dungeon/boss_summon.tres`): the moments of the scene [method RoomWorld.play_summon]
## plays, in seconds from the press, and the shake that ends it.

@export_group("Moments")
## The witch and Obi hop back to their places in the fight.
@export_range(0.0, 3.0, 0.05) var step_back_at: float = 0.25
@export_range(0.05, 3.0, 0.05) var step_back_seconds: float = 0.6
## The camera glides with them until they and the whole boss fit this part of the screen (below the HUD's bar).
@export_range(0.05, 3.0, 0.05) var view_seconds: float = 0.8
@export var view_rect: Rect2 = Rect2(0.2, 0.16, 0.6, 0.62)
## The dark circle opens under the pentagram.
@export_range(0.0, 3.0, 0.05) var circle_at: float = 0.5
@export_range(0.05, 3.0, 0.05) var circle_seconds: float = 0.7
## The boss floats up out of it.
@export_range(0.0, 5.0, 0.05) var rise_at: float = 1.2
@export_range(0.05, 5.0, 0.05) var rise_seconds: float = 3.4
## The dark closes in round him ([BossGloom]).
@export_range(0.0, 5.0, 0.05) var dark_at: float = 1.4
@export_range(0.05, 5.0, 0.05) var dark_seconds: float = 3.2

@export_group("Floating")
## He never touches the floor: how high his lower edge floats above it, from the rise until he is beaten, in metres.
@export_range(0.0, 6.0, 0.05) var float_height: float = 3.0
## He drifts this far up and down round that height, once in so many seconds.
@export_range(0.0, 1.0, 0.01) var bob_height: float = 0.12
@export_range(0.5, 20.0, 0.1) var bob_seconds: float = 4.0

@export_group("Shake")
## Once he is up the view shakes and the boss track starts: how far the camera moves, in metres (the UI never moves), for
## how long, and how often it goes to and fro.
@export_range(0.0, 1.0, 0.01) var shake_size: float = 0.3
@export_range(0.0, 2.0, 0.05) var shake_seconds: float = 1.2
@export_range(1.0, 20.0, 0.5) var shake_cycles: float = 12.0

@export_group("Scream")
## His scream, played once as the shake begins (empty: none). A placeholder built by `tools/sfx/generate_boss_sfx.py`.
@export var scream: AudioStream
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var scream_volume_db: float = 0.0

@export_group("Dark circle")
## Its frames side by side, each a square: first the ones it grows through, the smallest first, then the ones it lives in.
@export var circle: Texture2D
@export_range(1, 32) var grow_frames: int = 1
@export_range(1, 32) var live_frames: int = 1
## Seconds a frame shows while it is open.
@export_range(0.05, 2.0, 0.01) var live_frame_seconds: float = 0.16
@export_range(0.05, 3.0, 0.05) var circle_close_seconds: float = 0.4


## When the boss is up and the shake begins.
func risen_at() -> float:
	return maxf(rise_at + rise_seconds, maxf(circle_at + circle_seconds, step_back_at + step_back_seconds))
