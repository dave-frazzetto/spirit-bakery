class_name MoonlightStatus
extends StatusEffect
## Moonlight (PRD moonlight-currency): the witch's per-turn currency, kept as a stacking self status. It has no passive
## effect (no bonus to hits or block): generators gain it, spenders pay it through [SpendMoonlightEffect] and Moon-phase
## links pay it too. Like every status it expires at the end of her turn (never on a break or a sacrifice). Gained and
## spent only through [method CombatEngine.gain_moonlight] / [method CombatEngine.spend_moonlight].


func describe() -> String:
	return "A currency for this turn: cards that ask for Moonlight spend it. It does nothing by itself and fades at the end of your turn"
