class_name MoonlightStatus
extends StatusEffect
## Moonlight (PRD new-moonlight-meter): the witch's meter, kept as a stacking self status. It has no passive effect (no
## bonus to hits or block): its stacks are the FREE Moonlight of the reserve meter. The engine adds to it after every
## resolution of her cards (up to the room left: the cap minus free and locked), spenders pay it once through
## [SpendMoonlightEffect] and Moon-phase links pay it too, which moves the cost to
## [member CombatEngine.moonlight_locked]. A sequence break frees the locked room and keeps the free Moonlight; only the
## end of her turn empties the meter (never a sacrifice).
## Gained and spent only through [method CombatEngine.gain_moonlight] / [method CombatEngine.spend_moonlight].


func describe() -> String:
	return "Gain 1 each time one of your cards resolves, replays included, while the meter has room. A Spend card locks what it pays while it stays in the sequence; a break frees the locked room and keeps the rest. The end of the turn empties it"
