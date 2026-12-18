class_name MoonlightFirstOffer
extends Resource
## Designer data: the fixed first level-up offer of a save that has not met the Moonlight meter yet (PRD moonlight
## onboarding). Every card is a Moonlight spender, so taking one teaches the meter. See [MoonlightOnboarding].

## The cards of the forced offer, in the order they are shown. Inactive cards are left out.
@export var cards: Array[CardData] = []
