class_name RoomSeed
extends RefCounted
## The seed of a generated room: derived from the run's seed and the node id, so a run keeps one layout per node
## (Continue rebuilds the same room) and a new run gets a new one. Reroll attempt [param attempt] of a room that
## failed validation derives its own seed. The hash is FNV-1a over the text, written out here so an engine update
## can never change the layouts of saved runs (String.hash() is not promised to stay the same).


static func for_node(run_seed: int, node_id: StringName, attempt: int = 0) -> int:
	return fnv1a("%d:%s:%d" % [run_seed, node_id, attempt])


## The seed of the run's map: the same run seed always gives the same map; a map that failed its checks derives the next.
static func for_map(run_seed: int, attempt: int = 0) -> int:
	return fnv1a("%d:map:%d" % [run_seed, attempt])


static func fnv1a(text: String) -> int:
	var h: int = 2166136261
	for byte: int in text.to_utf8_buffer():
		h = ((h ^ byte) * 16777619) & 0xFFFFFFFF
	return h
