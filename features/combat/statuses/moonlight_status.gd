class_name MoonlightStatus
extends StatusEffect
## Moonlight (SDD 6 dreams card pool FR-9): the witch's stacking self status. Each stack adds +1 to the base damage of
## every hit she deals to enemies (every hit, every Sweep target), read live at each hit, and +1 to every block she
## gains (once per gain, before Frail); never to self-damage. No hooks: [DamageCalc] reads it through [method CombatEngine.moonlight]. Like every status it expires
## at the end of her turn (never on a break or a sacrifice). Gained and spent only through
## [method CombatEngine.gain_moonlight] / [method CombatEngine.spend_moonlight].


func describe() -> String:
	return "+1 damage per stack to your hits on enemies and +1 block per stack to the block you gain this turn"
