class_name CampfireScene
extends PerkScene
## Campfire perk (SDD 8.4): rest to heal a fraction of max health, once per
## visit; resting announces [constant StoryTriggers.CAMPFIRE_RESTED] (Obi's short line is a story beat).

## Share of max health restored by resting (one third: 13 of 40).
@export_range(0.0, 1.0, 0.01) var heal_fraction: float = 1.0 / 3.0

@onready var _rest_button: Button = %RestButton
@onready var _leave_button: Button = %LeaveButton
@onready var _health_label: Label = %HealthLabel
@onready var _message_label: Label = %MessageLabel


func _setup() -> void:
	_rest_button.pressed.connect(rest)
	_leave_button.pressed.connect(leave)
	_refresh()


func _prepare_standalone_run() -> void:
	run.health = int(run.max_health * 0.5)


## Heals, then plays the campfire's story beats. Only the first call per visit does anything.
func rest() -> void:
	if is_used() or _busy:
		return
	mark_used()
	var healed: int = run.heal(RunState.heal_amount_for(run.max_health, heal_fraction))
	_message_label.text = "You rest by the fire and recover %d health." % healed
	_busy = true
	_refresh()
	await StoryDirector.fire(StoryTriggers.CAMPFIRE_RESTED, story_context)
	if not is_inside_tree():
		return
	_busy = false
	_refresh()


func _refresh() -> void:
	_health_label.text = "Health %d / %d" % [run.health, run.max_health]
	_rest_button.disabled = is_used() or _busy
	_leave_button.disabled = _busy
	if not is_used():
		var amount: int = RunState.heal_amount_for(run.max_health, heal_fraction)
		_rest_button.text = "Rest (heal up to %d)" % amount
		_message_label.text = "A quiet clearing. Tea and pastries are waiting."
	else:
		_rest_button.text = "Rested"
