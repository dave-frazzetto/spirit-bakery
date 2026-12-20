class_name TemptStatus
extends StatusEffect
## Tempted (ADR tempt-hits-the-witch-and-a-second-target-at-half): the witch lures the spirit inside the enemy, which rebels
## against the parasite for one action. That action still hits the witch, and every hit also strikes a second target (another
## living enemy at random, itself when alone), each lowered by 50%; Weak, Frail and Poison aimed at the witch land on both at
## 50%, rounded up; its block does nothing; heal, shield, buffs, spawns, spores and on-death effects work as usual. The witch's
## cards still target it like any enemy. The rules live in [EffectContext] (its [member EffectContext.tempted] flag).


func describe() -> String:
	return "Its next attack also hits another enemy, each lowered by 50%"
