class_name BleedStatus
extends StatusEffect
## Bleed (PRD nightmare-build): every hit the owner takes from a damage effect also costs it health equal to its
## stacks, ignoring block and Shield (the bleeding is not a hit: no Frail, bonuses or shield charge). A shield charge
## that eats the hit does not stop the bleeding. It ends with its owner's turn like every status; replays stack it.
## Read through [method EffectContext.deal_damage].


func is_debuff() -> bool:
	return true


func damage_per_hit_taken() -> int:
	return stacks


func describe() -> String:
	return "Each hit it takes costs it that much more health, ignoring block and Shield"
