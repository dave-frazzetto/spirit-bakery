class_name CombatAction
extends RefCounted
## One legal player action, returned by [method CombatEngine.legal_actions].

enum Type { PLAY, SACRIFICE, END_TURN, SACRIFICE_HEALTH }

var type: Type = Type.END_TURN
## Index into the hand (PLAY / SACRIFICE); -1 otherwise.
var hand_index: int = -1
## PLAY only: the living enemy the play aims at, or null to keep the current aim ([member CombatEngine.aim]).
var target: Combatant = null


static func make(action_type: Type, index: int = -1, aim_at: Combatant = null) -> CombatAction:
	var action := CombatAction.new()
	action.type = action_type
	action.hand_index = index
	action.target = aim_at
	return action
