class_name RoomSeed
extends RefCounted
## The seed of a generated room: derived from the run's seed and the node id, so a run keeps one layout per node
## (Continue rebuilds the same room) and a new run gets a new one. Reroll attempt [param attempt] of a room that
## failed validation derives its own seed.


static func for_node(run_seed: int, node_id: StringName, attempt: int = 0) -> int:
	return ("%d:%s:%d" % [run_seed, node_id, attempt]).hash()
