class_name RecoilStatus
extends StatusEffect
## Recoil: an enemy whose hit is stopped, even partly, by the owner's block or shield takes the stacks as damage. Lasts until the
## owner's next turn ([member StatusEffect.until_next_turn]) and stops at [member StatusEffect.max_stacks]. Applied by
## [method EffectContext.deal_damage]; a Recoil hit never causes another one.


func describe() -> String:
	return "An enemy takes that much damage when you stop its hit"
