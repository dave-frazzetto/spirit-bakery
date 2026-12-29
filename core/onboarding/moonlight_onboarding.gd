class_name MoonlightOnboarding
extends RefCounted
## Node-free rules of the Moonlight meter onboarding, once per save (one story flag). While the flag is unset the
## meter is hidden in every dungeon fight (the prologue included) and the first level-up offer of a run is a fixed
## list with no Skip and no Reroll; the first fight that starts with a Moonlight card in the deck reveals the meter
## (Obi explains it) and sets the flag. Standalone combat (Combat Test, sims) has no host and always shows the meter.
##
## The dungeon host decides and passes [method meter_mode] to the combat scene (payload key [constant KEY_METER]).

enum Mode { VISIBLE, HIDDEN, REVEAL }

## Story flag: the reveal has played (or the save is past it).
const FLAG := &"moonlight_meter_revealed"
## The once flag of the story beat that holds Obi's lines (cleared by [method reset] so the onboarding replays).
const BEAT_ONCE_FLAG := &"obi_moonlight_meter"
## The once flag of the story beat about the first locked Moonlight (`data/story/obi_first_moonlight_spent.tres`).
const SPENT_ONCE_FLAG := &"first_moonlight_spent_seen"
## The combat payload key for the [enum Mode] (an int); absent means VISIBLE.
const KEY_METER := &"combat_moonlight_meter"
const FIRST_OFFER_PATH := "res://data/dungeon/moonlight_first_offer.tres"


static func is_done() -> bool:
	return GameState.get_flag(FLAG)


static func mark_done() -> void:
	GameState.set_flag(FLAG)


## Back to a save that never met the meter (debug menu).
static func reset() -> void:
	GameState.set_flag(FLAG, false)
	GameState.set_flag(BEAT_ONCE_FLAG, false)
	GameState.set_flag(SPENT_ONCE_FLAG, false)


## Whether [param card] puts Moonlight to use: a spender (a spend gate) or a Moon-phase card.
static func is_moonlight_card(card: CardData) -> bool:
	return card != null and (card.spend_cost() >= 0 or card.moon_phase)


static func deck_has_moonlight_card(deck: Array[CardData]) -> bool:
	for card: CardData in deck:
		if is_moonlight_card(card):
			return true
	return false


# Onboarding: moonlight_reveal (data/onboarding/catalogue.tres)
## What a dungeon fight does with the meter: VISIBLE once the onboarding is done, HIDDEN in the prologue and while
## the deck has no Moonlight card, REVEAL at the first fight of a deck that has one.
static func meter_mode(deck: Array[CardData], is_prologue: bool) -> Mode:
	if is_done():
		return Mode.VISIBLE
	if is_prologue or not deck_has_moonlight_card(deck):
		return Mode.HIDDEN
	return Mode.REVEAL


# Onboarding: moonlight_first_offer (data/onboarding/catalogue.tres)
## Whether the offer for the run's level number [param levels_offered] (0 = the first of the run) is the fixed one.
static func fixed_offer_due(levels_offered: int) -> bool:
	return not is_done() and levels_offered == 0


## The active cards of [param list] (the designer's resource when null), in order.
static func fixed_offer(list: MoonlightFirstOffer = null) -> Array[CardData]:
	if list == null:
		list = load(FIRST_OFFER_PATH) as MoonlightFirstOffer
	var out: Array[CardData] = []
	if list == null:
		return out
	for card: CardData in list.cards:
		if card != null and card.is_active():
			out.append(card)
	return out
