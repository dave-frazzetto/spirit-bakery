class_name TemptStatus
extends StatusEffect
## Tempted (ADR tempt-hits-the-witch-and-a-second-target-at-half): the witch lures the spirit inside the enemy, which rebels
## against the parasite for one action. That action still hits the witch, and every hit also strikes a second target (another
## living enemy at random, itself when alone), each lowered by 50%; Weak, Frail and Poison aimed at the witch land on both at
## 50%, rounded up; its block does nothing; heal, shield, buffs, spawns, spores and on-death effects work as usual. The witch's
## cards still target it like any enemy. The rules live in [EffectContext] (its [member EffectContext.tempted] flag).

## Factor on every hit of a Tempted enemy's action, on the witch and on its second target (0.5 = lowered by 50%),
## multiplied with Weak and rounded down once ([method DamageCalc.hit]).
@export_range(0.0, 1.0, 0.05) var hit_factor: float = 0.5
## Factor on each debuff (Weak, Frail, Poison) a Tempted enemy's action aims at the witch: that many stacks, rounded up,
## land on the witch and on its second target ([method CombatEngine.tempted_stacks]).
@export_range(0.0, 1.0, 0.05) var debuff_factor: float = 0.5


func describe() -> String:
	return "Its next attack also hits another enemy, each lowered by 50%"
