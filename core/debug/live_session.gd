class_name LiveSession
extends RefCounted
## Registry of the live things the debug menu can reach (ADR debug-menu-reaches-the-live-run-through-a-core-contract):
## the dungeon run and the running fight register their control here while they exist and remove it when they end.
## Static state, no node; null means "none right now".

static var run: LiveRunControl = null
static var fight: LiveFightControl = null


static func register_run(control: LiveRunControl) -> void:
	run = control


## Removes [param control] only when it is still the registered one (a newer run may have replaced it).
static func unregister_run(control: LiveRunControl) -> void:
	if run == control:
		run = null


static func register_fight(control: LiveFightControl) -> void:
	fight = control


static func unregister_fight(control: LiveFightControl) -> void:
	if fight == control:
		fight = null


## The registered fight when it still takes changes, else null.
static func active_fight() -> LiveFightControl:
	return fight if fight != null and fight.is_active() else null


static func clear() -> void:
	run = null
	fight = null
