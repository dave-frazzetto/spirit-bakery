class_name RunUndo
extends RefCounted
## Abandon run: the game goes back to how it was before the run, as if the run had not happened (ADR
## `a-lost-run-brings-home-three-kinds-and-an-abandoned-run-never-happened`). Node-free. The snapshot is the save's own
## shape of GameState ([method GameState.to_dict]), so a new saved field is covered without a line here.

## Part of the snapshot that is not taken back: a line of Obi's that was heard stays heard.
const HEARD := "story_flags"


## The state to come back to, taken before the run changes anything (the door lock included).
static func snapshot(state: Node) -> Dictionary:
	return state.call(&"to_dict")


## Puts [param before] back into [param state]. Returns "" or why it could not (the state is then untouched).
static func restore(before: Dictionary, state: Node) -> String:
	var back: Dictionary = before.duplicate(true)
	back[HEARD] = (state.call(&"to_dict") as Dictionary)[HEARD]
	return state.call(&"from_dict", back)
