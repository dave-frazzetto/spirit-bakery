class_name WaitAction
extends BeatAction
## Waits a moment between two actions.

## Seconds to wait.
@export_range(0.0, 30.0, 0.05) var seconds: float = 0.5


func run(director: BeatRunner) -> void:
	await director.wait(seconds)


func run_instant(_director: BeatRunner) -> void:
	pass


func describe() -> String:
	return "wait %.2fs" % seconds
