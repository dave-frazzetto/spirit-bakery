class_name FadeAction
extends BeatAction
## Fades the director's black overlay in (to black) or out, and waits for the fade. The overlay draws above the
## game's UI and below the dialogue, so a line can play over the black; it is cleared when the scene changes.

## True: fade to black. False: fade back to the game.
@export var to_black: bool = true
## Seconds of the fade (0 = cut).
@export_range(0.0, 10.0, 0.05) var seconds: float = 1.0


func run(director: BeatRunner) -> void:
	await director.fade(to_black, seconds)


func run_instant(director: BeatRunner) -> void:
	await director.fade(to_black, 0.0)


func describe() -> String:
	return "fade %s %.2fs" % ["to black" if to_black else "in", seconds]
