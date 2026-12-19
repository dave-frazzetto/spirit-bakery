class_name TeleportAction
extends BeatAction
## The witch and Obi teleport away in a flash of blue light (the host hides them at its peak), then the light
## settles into black. Instant paths just announce the teleport.

## Seconds of the whole effect.
@export_range(0.1, 5.0, 0.05) var seconds: float = 1.4


func run(director: BeatRunner) -> void:
	await director.teleport(seconds)


func run_instant(director: BeatRunner) -> void:
	await director.teleport(0.0)


func describe() -> String:
	return "teleport %.2fs" % seconds
