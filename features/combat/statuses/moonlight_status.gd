class_name MoonlightStatus
extends StatusEffect
## Moonlight (PRD new-moonlight-meter): the witch's meter, kept as a stacking self status. It has no passive effect (no
## bonus to hits or block): the engine adds to it after every resolution of her cards (up to the cap), spenders pay it
## once through [SpendMoonlightEffect] and Moon-phase links pay it too. Like every status it expires at the end of her turn (never on a break or a sacrifice). Gained and
## spent only through [method CombatEngine.gain_moonlight] / [method CombatEngine.spend_moonlight].


func describe() -> String:
	return "A meter that fills by 1 each time one of your cards resolves (every replay too), up to 15. Cards that ask for Moonlight pay from it once, when played, and keep the effect on every replay. It empties at the end of your turn"
