extends GutTest
## Shared UI components work before and after entering the tree.

const DECK_PICKER: PackedScene = preload("res://core/ui/deck_picker.tscn")


func _cards(n: int) -> Array[CardData]:
	var out: Array[CardData] = []
	for i: int in n:
		var c := CardData.new()
		c.display_name = "C%d" % i
		out.append(c)
	return out


func test_deck_picker_accepts_cards_before_ready() -> void:
	var picker: DeckPicker = DECK_PICKER.instantiate()
	picker.set_cards(_cards(3), [1])
	add_child_autofree(picker)
	assert_eq(picker.get_card_count(), 3)
	watch_signals(picker)
	picker.pick(1)
	assert_signal_not_emitted(picker, "card_picked", "disabled index not pickable")
	picker.pick(2)
	assert_signal_emitted_with_parameters(picker, "card_picked", [2, picker._cards[2]])


func test_deck_picker_rebuild_replaces_views() -> void:
	var picker: DeckPicker = DECK_PICKER.instantiate()
	add_child_autofree(picker)
	picker.set_cards(_cards(4))
	picker.set_cards(_cards(2))
	assert_eq(picker.get_node("%Grid").get_child_count(), 2)


func test_card_rules_text_prefers_explicit_text() -> void:
	var c := CardData.new()
	c.rules_text = "Deal 2 damage"
	assert_eq(c.get_rules_text(), "Deal 2 damage")


func test_amounts_to_bundle_sums_duplicates() -> void:
	var flour: IngredientData = load("res://data/ingredients/flour.tres")
	var a := IngredientAmount.new()
	a.ingredient = flour
	a.amount = 2
	var b := IngredientAmount.new()
	b.ingredient = flour
	b.amount = 1
	var bundle: Dictionary[StringName, int] = GameState.amounts_to_bundle([a, b] as Array[IngredientAmount])
	assert_eq(bundle.get(&"flour", 0), 3)
