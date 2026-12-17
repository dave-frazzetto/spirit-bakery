class_name MoonlightStatus
extends StatusEffect
## Moonlight (PRD new-moonlight-meter): the witch's meter, kept as a stacking self status. It has no passive effect (no
## bonus to hits or block): the engine adds to it after every resolution of her cards (up to the cap), spenders pay it
## once through [SpendMoonlightEffect] and Moon-phase links pay it too. Like every status it expires at the end of her turn (never on a break or a sacrifice). Gained and
## spent only through [method CombatEngine.gain_moonlight] / [method CombatEngine.spend_moonlight].


func describe() -> String:
	return "A currency for this turn: cards that ask for Moonlight spend it. It does nothing by itself and fades at the end of your turn"
