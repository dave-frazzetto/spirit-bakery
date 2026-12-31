class_name SpendFearEffect
extends SpendMoonlightEffect
## The spend gate of Oni's Fear meter. Everything about paying once on play and staying lit on replays is
## [SpendMoonlightEffect]'s; only the meter differs: spent Fear is gone, with no locked room and no refund.


func pay(engine: CombatEngine, entry: SequenceEntry) -> bool:
	return engine.spend_fear(cost, entry)


func would_pay(info: Dictionary) -> bool:
	return not info.get("spend_locked", false) and int(info.get("fear", 0)) >= cost


func clause_prefix() -> String:
	return "Spend %d Fear:" % cost


func describe() -> String:
	return "Spend %d Fear" % cost


func _short_text() -> String:
	return "Not enough Fear"
