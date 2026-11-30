class_name CombatAction
extends RefCounted
## One legal player action, returned by [method CombatEngine.legal_actions].

enum Type { PLAY, SACRIFICE, END_TURN }

var type: Type = Type.END_TURN
## Index into the hand (PLAY / SACRIFICE); -1 for END_TURN.
var hand_index: int = -1


static func make(action_type: Type, index: int = -1) -> CombatAction:
	var action := CombatAction.new()
	action.type = action_type
	action.hand_index = index
	return action
