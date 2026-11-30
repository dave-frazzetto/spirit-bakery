class_name DungeonTestEffect
extends CardEffect
## Minimal concrete effect for dungeon tests (the real effect library belongs to combat).

@export var amount: int = 1


func apply(_ctx: Object) -> void:
	pass


func describe() -> String:
	return "Test %d" % amount
