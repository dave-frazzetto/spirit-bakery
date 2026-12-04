class_name ContextCondition
extends BeatCondition
## Met when the trigger's context has [member value] under [member key] (or does not, with [member negate]).
## Keys and their values are documented in [StoryTriggers]. A missing key never equals a value.
## StringName and String values compare equal (&"prologue" == "prologue").

## The context key, for example &"run_mode" or &"encounter".
@export var key: StringName = &""
## The value to compare with, for example &"prologue", &"abyss_edge" or true.
@export var value: Variant
## Met when the context does NOT have this value instead.
@export var negate: bool = false


func is_met(context: Dictionary, _facts: StoryFacts) -> bool:
	var equal: bool = context.has(key) and _same(context[key], value)
	return equal != negate


static func _same(a: Variant, b: Variant) -> bool:
	var a_text: bool = a is String or a is StringName
	var b_text: bool = b is String or b is StringName
	if a_text and b_text:
		return String(a) == String(b)
	if typeof(a) != typeof(b):
		return false
	return a == b
