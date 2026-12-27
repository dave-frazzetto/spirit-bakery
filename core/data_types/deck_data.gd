class_name DeckData
extends Resource
## A named list of cards, used for deck presets (the combat test scene, `data/decks/`). Copies are
## listed by repeating the card.

@export var display_name: String = "Deck"
@export var cards: Array[CardData] = []
## The fight rules this deck is played with; null = Obi's.
@export var rules: FamiliarRules
