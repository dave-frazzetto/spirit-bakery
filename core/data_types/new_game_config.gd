class_name NewGameConfig
extends Resource
## Starting values applied by GameState.start_new_game(). Edit `data/new_game.tres`.

## The deck a new game starts with (`data/decks/starter.tres`).
@export var starting_deck: DeckData
@export_range(1, 999, 1, "or_greater") var max_health: int = 40
## Obols a new game starts with.
@export var starting_obols: int = 0
## Familiars the player starts with, as id -> bond level.
@export var starting_familiars: Dictionary[StringName, int] = {&"obi": 1}


## A fresh copy of the starting deck's active cards (empty when no deck is set): an inactive card never starts a game
## ([method CardData.is_active]).
func get_starting_cards() -> Array[CardData]:
	var cards: Array[CardData] = []
	if starting_deck != null:
		cards.assign(starting_deck.cards.filter(func(card: CardData) -> bool: return card != null and card.is_active()))
	return cards
