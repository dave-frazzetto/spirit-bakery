class_name SequenceEntry
extends RefCounted
## One card in the sequence: a player card (with the cost it was played at) or an enemy action.

## What a spend gate shows (the column's icon, the drag preview): none (no gate, or not resolved yet), unlit or lit.
const GATE_NONE: int = -1
const GATE_UNLIT: int = 0
const GATE_LIT: int = 1

var card: CardData
var action: EnemyActionData
## Who resolves it: the witch for player entries, the acting enemy for enemy entries.
var owner: Combatant
## CHAIN COST (player entries only; enemy entries have none): the cost the next card is judged against, fixed when
## the card entered the sequence (SDD 6 FR-17, FR-18). The card's cost, 0 for a Fits anywhere card, the previous chain
## cost + 1 for a dynamic cost card (R.E.M.). Discounts never change it (see [member mana_paid]).
var cost: int = 0
## Mana actually paid for the play (after the Moonrise discount; SDD 6 FR-19).
var mana_paid: int = 0
## How many times this entry has resolved so far (0 = its next resolution is the first one).
var times_resolved: int = 0
## The spend gate ([SpendMoonlightEffect]) is evaluated once, when the card is played (before the replay), and never again (PRD
## new-moonlight-meter FR-4, FR-5): [member gate_evaluated] once it was, [member gate_paid] whether it paid (the entry is
## LIT). Replays read them.
var gate_evaluated: bool = false
var gate_paid: bool = false
## Moonlight this entry LOCKED in the reserve meter (its spend gate, or the Moon-phase link the next card paid it): the
## room stays taken while the entry is in the sequence ([member CombatEngine.moonlight_locked]).
var locked: int = 0
## Other cards left in the hand when this card was played (the HAND_OTHER counter: a snapshot, so every replay agrees).
var hand_others: int = 0


## A player entry for [param played] with [param chain_cost] ([method SequenceTracker.chain_cost_for]; -1 = the card's
## own cost).
static func of_card(played: CardData, witch: Combatant, chain_cost: int = -1) -> SequenceEntry:
	var e := SequenceEntry.new()
	e.card = played
	e.owner = witch
	e.cost = chain_cost if chain_cost >= 0 else played.cost
	return e


static func of_action(act: EnemyActionData, enemy: Combatant) -> SequenceEntry:
	var e := SequenceEntry.new()
	e.action = act
	e.owner = enemy
	return e


func is_enemy() -> bool:
	return action != null


## Kind of a player entry as Obi casts it ([method CardData.cast_kind]: a Linker follows what it does); enemy entries
## have none and report ATTACK, they never take part in combinations.
func kind() -> CardData.Kind:
	return card.cast_kind() if card != null else CardData.Kind.ATTACK


## Whether this is a Wildcard player card (links to anything, see [SequenceTracker]).
func is_wildcard() -> bool:
	return card != null and card.wildcard


func display_name() -> String:
	return action.display_name if is_enemy() else card.display_name


func effects() -> Array[CardEffect]:
	return action.effects if is_enemy() else card.effects


func default_rule() -> Targeting.Rule:
	return action.target_rule if is_enemy() else card.effective_target_rule()


func rules_text() -> String:
	return action.get_rules_text() if is_enemy() else card.get_rules_text()


## [constant GATE_NONE], [constant GATE_UNLIT] or [constant GATE_LIT] from the live gate fields (the view state keeps its
## own copy, learnt in playback order).
func gate_state() -> int:
	if not gate_evaluated:
		return GATE_NONE
	return GATE_LIT if gate_paid else GATE_UNLIT
