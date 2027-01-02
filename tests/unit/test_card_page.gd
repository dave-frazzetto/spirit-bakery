extends GutTest
## The spell page face of a school's cards (ADR dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind).

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule
const ArtPalette := preload("res://tools/art/art_palette.gd")


func _view(card: CardData) -> CardView:
	var view: CardView = (load("res://core/ui/card_view.tscn") as PackedScene).instantiate()
	view.card = card
	add_child_autofree(view)
	return view


func _dreams(effects: Array[CardEffect], rule: Targeting.Rule = R.OPPONENT_FRONT) -> CardData:
	var card: CardData = K.card(1, effects, rule)
	card.school = CardData.School.DREAMS
	return card


## The kind is told by shape: every role but the curse has a symbol of its own.
func test_every_kind_has_its_own_symbol() -> void:
	var seen: Dictionary[Texture2D, bool] = {}
	for role: CardKindPalette.Role in CardKindPalette.Role.values():
		var symbol: Texture2D = CardKindSymbols.get_default().symbol_of(role)
		if role == CardKindPalette.Role.CURSE:
			assert_null(symbol, "the Spore has no symbol")
			continue
		assert_not_null(symbol, "role %d" % role)
		assert_false(seen.has(symbol), "role %d shares a symbol" % role)
		seen[symbol] = true


## Only a school with a page look wears it; a view can change face when its card changes.
func test_the_face_follows_the_school() -> void:
	var view: CardView = _view(_dreams([K.dmg(3)]))
	assert_true((view.get_node("%Page") as Control).visible, "Dreams: the spell page")
	assert_false((view.get_node("%Inset") as Control).visible)
	var other: CardData = K.card(1, [K.dmg(3)])
	other.display_name = "Plain"
	view.card = other
	assert_false((view.get_node("%Page") as Control).visible, "no school: the older face")
	assert_true((view.get_node("%Inset") as Control).visible)
	assert_eq((view.get_node("%NameLabel") as Label).text, "Plain")


## A normal card says a long text shorter and shows the full one in its tooltip; the card never grows.
func test_a_long_text_gets_the_short_wording_and_a_full_text_entry() -> void:
	var view: CardView = _view(_dreams([K.dmg(3)]))
	assert_null(view.full_text_entry(), "a text that fits is the full text")
	var wording := CardShortWording.new()
	wording.phrases = {"Deal (\\d+) damage": "$1"} as Dictionary[String, String]
	assert_eq(wording.shorten("Deal 12 damage to every enemy", false), "12 to every enemy")
	wording.sweep_phrases = {" to every enemy": ""} as Dictionary[String, String]
	assert_eq(wording.shorten("Deal 12 damage to every enemy", true), "12")
	var effects: Array[CardEffect] = []
	for i: int in 9:
		effects.append(K.dmg(i + 1))
	var long_card: CardData = _dreams(effects)
	long_card.sweep = true
	view.card = long_card
	assert_not_null(view.full_text_entry())
	assert_string_contains(view.full_text_entry().description, long_card.get_rules_text())
	assert_eq(view.get_combined_minimum_size(), CardView.SIZE)


## A long text gets smaller; the card and its text panel keep their size.
func test_a_long_text_shrinks_and_the_card_does_not_grow() -> void:
	var card: CardData = _dreams([K.dmg(3)])
	var view: CardView = _view(card)
	var rules: RichTextLabel = view.get_node("%PageRules")
	var normal: int = rules.get_theme_font_size(&"normal_font_size")
	var place: Vector2 = rules.size
	var long_card: CardData = _dreams([K.dmg(3)])
	long_card.rules_text = "Deal three damage to the enemy in front of you. ".repeat(3)
	view.card = long_card
	assert_lt(rules.get_theme_font_size(&"normal_font_size"), normal)
	assert_eq(rules.size, place)
	assert_eq(view.get_combined_minimum_size(), CardView.SIZE)


## A clause that can be paid differs from one that cannot by its moon and its weight, not only by colour.
func test_a_payable_clause_is_told_without_colour() -> void:
	var view: CardView = _view(_dreams([K.spend(2), K.paid(K.dmg(5))]))
	var rules: RichTextLabel = view.get_node("%PageRules")
	var look: CardPageLook = CardFaceLook.get_default().page_of(view.card)
	view.spend_preview = 1
	assert_string_contains(rules.text, "[b]")
	assert_string_contains(rules.text, look.moon_filled.resource_path)
	view.spend_preview = 0
	assert_false(rules.text.contains("[b]"))
	assert_string_contains(rules.text, look.moon_empty.resource_path)


## Words and symbols name the same kinds, and a spender's crescent shows by its shape whether it was paid.
func test_kind_names_and_the_paid_crescent_differ() -> void:
	var names: Dictionary[String, bool] = {}
	for role: CardKindPalette.Role in CardKindPalette.Role.values():
		names[CardKindPalette.get_default().name_of_role(role)] = true
	assert_eq(names.size(), CardKindPalette.Role.size())
	var symbols: CardKindSymbols = CardKindSymbols.get_default()
	assert_not_null(symbols.spender_unpaid)
	assert_ne(symbols.spender_unpaid, symbols.spender)


## Every kind has placeholder art of its own, so a card without art still differs from the next.
func test_every_kind_has_its_own_placeholder_art() -> void:
	var look: CardPageLook = CardFaceLook.get_default().page_of(_dreams([K.dmg(3)]))
	var seen: Dictionary[Texture2D, bool] = {}
	for role: CardKindPalette.Role in CardKindPalette.Role.values():
		if role == CardKindPalette.Role.CURSE:
			assert_not_null(look.placeholder_of(role), "a curse borrows one")
			continue
		var art: Texture2D = look.placeholder_of(role)
		assert_not_null(art, "role %d" % role)
		assert_false(seen.has(art), "role %d shares its placeholder" % role)
		seen[art] = true


## The cost stands in the middle of the gem whatever its size: the label may be bigger than the gem, never off by a line.
func test_the_cost_is_centred_in_the_gem() -> void:
	var view: CardView = _view(_dreams([K.dmg(3)]))
	var cost: Label = view.get_node("%PageCost")
	for text: String in ["0", "1", "3", "X+1"]:
		cost.text = text
		view._fit_page_cost()
		var font: Font = cost.get_theme_font(&"font")
		var px: int = cost.get_theme_font_size(&"font_size")
		var middle: Vector2 = cost.position + cost.size * 0.5 - view._ink_offset(font, text, px)
		assert_almost_eq(middle, CardView.PAGE_GEM.get_center(), Vector2.ONE, text)
		assert_lte(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, CardView.PAGE_COST_WIDTH, text)


## The ribbon repeats the symbol in colour: one colour for a kind, two for a double kind, from the palette and never red.
func test_the_ribbon_wears_the_kind_s_colours() -> void:
	var look: CardPageLook = CardFaceLook.get_default().page_of(_dreams([K.dmg(3)]))
	var shades: Dictionary[int, Dictionary] = ArtPalette.new().shades()
	var seen: Dictionary[String, bool] = {}
	for role: CardKindPalette.Role in CardKindPalette.Role.values():
		var colors: Array[Color] = look.ribbon_colors_of(role)
		assert_eq(colors.size(), 1 if CardKindPalette.is_single_colour(role) else 2, "role %d" % role)
		assert_false(seen.has(str(colors)), "role %d shares its ribbon" % role)
		seen[str(colors)] = true
		for color: Color in colors:
			var shade: Dictionary = shades.get(color.to_rgba32() >> 8, {})
			assert_false(shade.is_empty(), "role %d: a palette colour" % role)
			assert_ne(shade.get("ramp", ""), "Parasite red", "role %d" % role)
