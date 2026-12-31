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
	var flour: IngredientData = load("res://data/ingredients/ghostwheat.tres")
	var a := IngredientAmount.new()
	a.ingredient = flour
	a.amount = 2
	var b := IngredientAmount.new()
	b.ingredient = flour
	b.amount = 1
	var bundle: Dictionary[StringName, int] = GameState.amounts_to_bundle([a, b] as Array[IngredientAmount])
	assert_eq(bundle.get(&"ghostwheat", 0), 3)


func test_card_view_shows_no_kind_name() -> void:
	var view: CardView = (load("res://core/ui/card_view.tscn") as PackedScene).instantiate()
	var card := CardData.new()
	card.kind = CardData.Kind.DEFENSE
	card.rarity = CardData.Rarity.RARE
	view.card = card
	add_child_autofree(view)
	assert_null(view.get_node_or_null("%RarityLabel"), "no kind label on the face")
	for label: Label in view.find_children("*", "Label", true, false):
		assert_false(label.text.contains("Defense"), "%s does not name the kind" % label.name)


func test_card_kind_palette_names_and_colours_differ() -> void:
	var palette: CardKindPalette = CardKindPalette.get_default()
	assert_eq(palette.resource_path, CardKindPalette.DEFAULT_PATH, "project palette loaded")
	var kinds: Array[CardData.Kind] = [CardData.Kind.ATTACK, CardData.Kind.DEFENSE, CardData.Kind.UTILITY, CardData.Kind.LINKER]
	var colours: Dictionary[Color, bool] = {}
	var names: Dictionary[String, bool] = {}
	for k: CardData.Kind in kinds:
		colours[palette.color_of(k)] = true
		names[palette.name_of(k)] = true
	assert_eq(colours.size(), kinds.size())
	assert_eq(names.size(), kinds.size())
	assert_eq(palette.color_of(CardData.Kind.LINKER), palette.link_color, "a Linker is the link pink")
