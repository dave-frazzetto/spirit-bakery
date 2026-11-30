extends Control
## Intro narrative scene (SDD 6.2): a night-street backdrop with the `intro`
## Dialogic timeline on top and a Skip button. When the timeline ends (or is
## skipped) the intro is marked seen and the scene hands off to the bakery.

const TIMELINE := &"intro"

var _finished: bool = false

@onready var _skip_button: Button = %SkipButton


func _ready() -> void:
	_skip_button.pressed.connect(skip)
	_play()


## Ends the dialogue early and leaves the intro.
func skip() -> void:
	finish()


## Marks the intro as seen and routes to the bakery. Runs only once, so a skip
## followed by the timeline ending cannot route twice.
func finish() -> void:
	if _finished:
		return
	_finished = true
	# Stops the overlay if the intro is left early (skip button), so it cannot linger over the bakery.
	DialogueManager.skip()
	GameState.set_flag(&"intro_seen")
	SceneRouter.goto(&"bakery")


func _play() -> void:
	await DialogueManager.play(TIMELINE)
	if is_instance_valid(self) and is_inside_tree():
		finish()
