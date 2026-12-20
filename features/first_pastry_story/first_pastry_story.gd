class_name FirstPastryStory
extends Control
## The storyboard of the player's first pastry time (SDD "Narrative dialogue beats", beat 4): the `beat_pastry_first_storyboard`
## timeline over eight pencil sketches (`assets/art/story/first_pastry/`, drawn by `tools/art/storyboard/pastry.js`), a Skip
## button, then the bakery. The results screen routes here once per save ([constant StoryFacts.FIRST_PASTRY_STORY_FLAG]);
## it follows the intro's way (a scene owning its timeline) because it needs a scene of its own, not an overlay.
##
## The flag is set when the scene OPENS (like a story beat's once record), so a quit or a skip never replays it. The night's
## pastries were applied and saved by the results screen already; the scene registers with [SaveScenes] as `continue_as`
## the bakery, so a quit mid-scene (menu, window close) saves a Continue that lands in the bakery.
##
## Test API: [method skip], [method finish], [method is_finished].

const TIMELINE := &"beat_pastry_first_storyboard"
const BAKERY_SCENE := &"bakery"

var _finished: bool = false

@onready var _skip_button: Button = %SkipButton


func _exit_tree() -> void:
	SaveScenes.unregister(&"first_pastry_story", self)


func _ready() -> void:
	SaveScenes.register(self, &"first_pastry_story", func() -> Dictionary: return {}, BAKERY_SCENE, false)
	GameState.set_flag(StoryFacts.FIRST_PASTRY_STORY_FLAG)
	SaveGame.save_now(&"first_pastry_story")
	_skip_button.pressed.connect(skip)
	_play()


func skip() -> void:
	finish()


func is_finished() -> bool:
	return _finished


## Ends the scene and goes to the bakery. Runs once: a skip followed by the timeline ending cannot route twice.
func finish() -> void:
	if _finished:
		return
	_finished = true
	# Stops the overlay when the scene is left early (Skip), so it cannot linger over the bakery.
	DialogueManager.skip()
	SceneRouter.goto(BAKERY_SCENE)


func _play() -> void:
	await DialogueManager.play(TIMELINE)
	if is_instance_valid(self) and is_inside_tree():
		finish()
