class_name ImmunityStatus
extends StatusEffect
## The owner cannot get the listed statuses while this lasts (for example Restless: no Sleep right after waking up).

## Status ids that are blocked.
@export var immune_to: Array[StringName] = [&"sleep"]


func describe() -> String:
	return "Immune to %s" % ", ".join(PackedStringArray(immune_to.map(func(id: StringName) -> String: return String(id))))
