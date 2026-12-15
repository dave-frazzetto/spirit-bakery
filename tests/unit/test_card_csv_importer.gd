extends GutTest
## CardCsvImporter rules on temporary folders (never on data/): parsing, validation, conflicts and writing.

const ROOT := "user://card_import_test"
const CARDS := ROOT + "/cards"
const STATUSES := ROOT + "/statuses"
const HEADER := "name,kind,rarity,cost,target,effects,description\n"

var _importer: CardCsvImporter


func before_each() -> void:
	_wipe(ROOT)
	DirAccess.make_dir_recursive_absolute(CARDS)
	DirAccess.make_dir_recursive_absolute(STATUSES)
	var status: DamageUpStatus = DamageUpStatus.new()
	status.id = &"rally"
	status.display_name = "Rally"
	ResourceSaver.save(status, STATUSES + "/test_rally.tres")
	_importer = _make_importer()


func after_all() -> void:
	_wipe(ROOT)


func _make_importer() -> CardCsvImporter:
	var importer: CardCsvImporter = CardCsvImporter.new()
	importer.cards_dir = CARDS
	importer.statuses_dir = STATUSES
	return importer


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _codes(row: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	for e: Dictionary in row["errors"]:
		out.append(e["code"])
	return out


func _import(csv: String, approved: PackedStringArray = []) -> Array[Dictionary]:
	var rows: Array[Dictionary] = _importer.plan(csv)
	_importer.apply(rows, approved)
	return rows


func test_parse_csv_handles_quotes_newlines_and_semicolons() -> void:
	var rows: Array[PackedStringArray] = CardCsvImporter.parse_csv("a,b\n\"x, y\",\"say \"\"hi\"\"\nthere\"\n")
	assert_eq(rows.size(), 2)
	assert_eq(rows[1][0], "x, y")
	assert_eq(rows[1][1], "say \"hi\"\nthere")
	var semi: Array[PackedStringArray] = CardCsvImporter.parse_csv("name;cost\nA;1\n")
	assert_eq(semi[1], PackedStringArray(["A", "1"]))


func test_make_id_from_name() -> void:
	assert_eq(CardCsvImporter.make_id("Obi's Lullaby"), "obis_lullaby")
	assert_eq(CardCsvImporter.make_id("  Sugar -- Rush 2 "), "sugar_rush_2")


func test_new_card_is_planned_then_written() -> void:
	var rows: Array[Dictionary] = _import(HEADER + "Honey Slam,attack,rare,2,opponent_all,\"damage(6, target=opponent_back); gain_mana(1, timing=once)\",Sticky.\n")
	assert_eq(rows[0]["status"], CardCsvImporter.STATUS_NEW)
	var card: CardData = ResourceLoader.load(CARDS + "/honey_slam.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
	assert_not_null(card)
	assert_eq(card.display_name, "Honey Slam")
	assert_eq(card.kind, CardData.Kind.ATTACK)
	assert_eq(card.rarity, CardData.Rarity.RARE)
	assert_eq(card.cost, 2)
	assert_eq(card.target_rule, Targeting.Rule.OPPONENT_ALL)
	assert_eq(card.description, "Sticky.")
	assert_eq(card.effects.size(), 2)
	assert_true(card.effects[0] is DamageEffect)
	assert_eq((card.effects[0] as DamageEffect).amount, 6)
	assert_eq(card.effects[0].target, Targeting.Rule.OPPONENT_BACK)
	assert_true(card.effects[1] is GainManaEffect)
	assert_eq(card.effects[1].timing, CardEffect.Timing.ONCE)
	assert_string_contains(card.get_rules_text(), "Once: Gain 1 mana")


func test_same_csv_again_is_unchanged() -> void:
	var csv: String = HEADER + "Honey Slam,attack,common,2,,damage(6),\n"
	_import(csv)
	var again: Array[Dictionary] = _make_importer().plan(csv)
	assert_eq(again[0]["status"], CardCsvImporter.STATUS_UNCHANGED)


func test_changed_card_needs_approval_and_keeps_unlisted_fields() -> void:
	_import(HEADER + "Honey Slam,attack,common,2,,damage(6),Sticky.\n")
	_importer = _make_importer()
	var csv: String = "name,cost\nHoney Slam,3\n"
	var rows: Array[Dictionary] = _importer.plan(csv)
	assert_eq(rows[0]["status"], CardCsvImporter.STATUS_UPDATE)
	assert_eq((rows[0]["changes"] as Array).size(), 1)
	assert_eq(rows[0]["changes"][0]["field"], "cost")
	var results: Array[Dictionary] = _importer.apply(rows, [])
	assert_eq(results[0]["action"], "skipped")
	assert_eq((ResourceLoader.load(CARDS + "/honey_slam.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as CardData).cost, 2, "not approved: untouched")
	results = _importer.apply(rows, ["honey_slam"])
	assert_eq(results[0]["action"], "updated")
	var card: CardData = ResourceLoader.load(CARDS + "/honey_slam.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
	assert_eq(card.cost, 3)
	assert_eq(card.description, "Sticky.", "empty cells keep the current value")
	assert_eq(card.effects.size(), 1)


func test_dash_clears_rules_text() -> void:
	_import("name,kind,cost,effects,rules_text\nHoney Slam,attack,2,damage(6),Hits hard\n")
	_importer = _make_importer()
	var rows: Array[Dictionary] = _importer.plan("name,rules_text\nHoney Slam,-\n")
	assert_eq(rows[0]["status"], CardCsvImporter.STATUS_UPDATE)
	_importer.apply(rows, ["honey_slam"])
	var card: CardData = ResourceLoader.load(CARDS + "/honey_slam.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as CardData
	assert_eq(card.rules_text, "")


func test_errors_are_reported_per_row() -> void:
	var rows: Array[Dictionary] = _importer.plan(HEADER
		+ "Freeze,attack,common,1,,freeze(2),\n"
		+ "Odd,heroic,common,12,,\"damage(amount=3, power=2)\",\n"
		+ "Missing,,,,,,\n"
		+ "Bad Status,utility,common,1,,apply_status(nope),\n")
	assert_has(_codes(rows[0]), "unknown_effect")
	assert_has(_codes(rows[1]), "bad_value")
	assert_has(_codes(rows[1]), "unknown_param")
	assert_has(_codes(rows[2]), "missing_field")
	assert_has(_codes(rows[3]), "unknown_status")
	for row: Dictionary in rows:
		assert_eq(row["status"], CardCsvImporter.STATUS_ERROR)
	_importer.apply(rows, ["all"])
	assert_eq(DirAccess.get_files_at(CARDS).size(), 0, "rows with errors are never written")


func test_duplicates_and_name_clashes() -> void:
	_import(HEADER + "Honey Slam,attack,common,2,,damage(6),\n")
	_importer = _make_importer()
	var rows: Array[Dictionary] = _importer.plan("id,name,kind,cost,effects\n"
		+ "other_slam,Honey Slam,attack,1,damage(1)\n"
		+ "twin,Twin,attack,1,damage(1)\n"
		+ "twin,Twin Two,attack,1,damage(1)\n")
	assert_has(_codes(rows[0]), "name_taken")
	assert_has(_codes(rows[1]), "duplicate_id", "every copy of a duplicated card is a problem")
	assert_has(_codes(rows[2]), "duplicate_id")


func test_status_is_found_by_id_and_effect_text_round_trips() -> void:
	var rows: Array[Dictionary] = _importer.plan(HEADER + "Rally Cry,utility,common,1,,\"apply_status(rally, target=ally_all); block(4)\",\n")
	assert_eq(rows[0]["status"], CardCsvImporter.STATUS_NEW)
	var card: CardData = rows[0]["card"]
	assert_eq((card.effects[0] as ApplyStatusEffect).status.id, &"rally")
	var text: String = _importer.effects_to_text(card.effects)
	assert_eq(text, "apply_status(rally, target=ally_all); block(4)")
	assert_ne(_importer.rules_preview(card), "")


func test_catalog_lists_the_effect_library() -> void:
	var cat: Dictionary = _importer.catalog()
	var names: Array = (cat["effects"] as Array).map(func(e: Dictionary) -> String: return e["name"])
	for expected: String in ["damage", "block", "apply_status"]:
		assert_has(names, expected)
	assert_does_not_have(names, "dungeon_test", "test effects are not offered")


func test_unreadable_existing_file_is_never_overwritten() -> void:
	# A file that does not load as a CardData (here another resource type; a broken file takes the same path).
	ResourceSaver.save(DamageUpStatus.new(), CARDS + "/broken.tres")
	var before: String = FileAccess.get_file_as_string(CARDS + "/broken.tres")
	var rows: Array[Dictionary] = _importer.plan("name,kind,cost,effects\nBroken,attack,1,damage(3)\n")
	assert_has(_codes(rows[0]), "unreadable_existing")
	_importer.apply(rows, ["all"])
	assert_eq(FileAccess.get_file_as_string(CARDS + "/broken.tres"), before)


func test_file_created_after_the_plan_is_not_overwritten() -> void:
	var rows: Array[Dictionary] = _importer.plan("name,kind,cost,effects\nLate,attack,1,damage(3)\n")
	assert_eq(rows[0]["status"], CardCsvImporter.STATUS_NEW)
	var f: FileAccess = FileAccess.open(CARDS + "/late.tres", FileAccess.WRITE)
	f.store_string("someone else's card")
	f.close()
	var results: Array[Dictionary] = _importer.apply(rows, [])
	assert_eq(results[0]["action"], "failed")
	assert_eq(FileAccess.get_file_as_string(CARDS + "/late.tres"), "someone else's card")


func test_flag_columns_are_parsed_and_bad_ones_rejected() -> void:
	var csv: String = "name,kind,cost,effects,ethereal,moon_phase,moon_phase_cost,fits_anywhere,dynamic_cost,sweep\n" \
		+ "Flags,attack,1,damage(3),yes,yes,4,y,true,no\n"
	var rows: Array[Dictionary] = _import(csv)
	var card: CardData = load(CARDS + "/flags.tres") as CardData
	assert_true(card.ethereal and card.moon_phase and card.fits_anywhere and card.dynamic_cost)
	assert_false(card.sweep)
	assert_false(card.token)
	assert_eq(card.moon_phase_cost, 4)
	assert_eq(rows[0]["status"], CardCsvImporter.STATUS_NEW)
	var bad: Array[Dictionary] = _importer.plan("name,kind,cost,effects,ethereal,moon_phase_cost\nBad,attack,1,damage(3),maybe,12\n")
	assert_eq(bad[0]["errors"].size(), 2, "a bad flag and a bad moon-phase cost")


func test_effects_none_makes_a_card_without_effects() -> void:
	_import("name,kind,cost,effects\nQuiet,utility,0,none\n")
	var card: CardData = load(CARDS + "/quiet.tres") as CardData
	assert_not_null(card)
	assert_true(card.effects.is_empty())


func test_token_rows_go_to_the_tokens_folder_and_are_found_there() -> void:
	_import("name,kind,cost,effects,token\nWisp,attack,0,damage(1),yes\n")
	assert_true(FileAccess.file_exists(CARDS + "/tokens/wisp.tres"))
	assert_false(FileAccess.file_exists(CARDS + "/wisp.tres"))
	assert_true((load(CARDS + "/tokens/wisp.tres") as CardData).token)
	var again: Array[Dictionary] = _make_importer().plan("name,kind,cost,effects,token\nWisp,attack,0,damage(1),yes\n")
	assert_eq(again[0]["status"], CardCsvImporter.STATUS_UNCHANGED)
	var clash: Array[Dictionary] = _make_importer().plan("id,name,kind,cost,effects\nother_wisp,Wisp,attack,1,damage(2)\n")
	assert_has(_codes(clash[0]), "name_taken", "names clash across the cards and tokens folders")


func test_card_reference_to_a_token_in_the_same_csv_is_an_external_reference() -> void:
	# The referencing card comes first: the token must still be saved first and linked as a file.
	var csv: String = "name,kind,cost,effects,token\n" \
		+ "Maker,defense,1,\"block(2); add_cards(wisp, 1)\",\n" \
		+ "Wisp,attack,0,damage(1),yes\n"
	var results: Array[Dictionary] = _importer.apply(_importer.plan(csv), [])
	assert_eq(results[0]["action"], "created")
	assert_eq(results[1]["action"], "created")
	var text: String = FileAccess.get_file_as_string(CARDS + "/maker.tres")
	assert_true(text.contains(CARDS + "/tokens/wisp.tres"), "the effect points at the token file")
	assert_false(text.contains("display_name = \"Wisp\""), "the token is not embedded")
	var maker: CardData = load(CARDS + "/maker.tres") as CardData
	var made: Resource = (maker.effects[1] as AddCardsEffect).card
	assert_eq(made.resource_path, CARDS + "/tokens/wisp.tres")


func test_unknown_card_reference_is_an_error() -> void:
	var rows: Array[Dictionary] = _importer.plan("name,kind,cost,effects\nMaker,defense,1,\"add_cards(nothing, 1)\"\n")
	assert_has(_codes(rows[0]), "unknown_card")


func test_hexed_rows_go_to_the_hexed_folder_and_may_share_their_base_name() -> void:
	_import("name,kind,cost,effects\nPunch,attack,1,damage(4)\n")
	_import("id,name,kind,cost,effects,hexed_of\npunch_hexed,Punch,attack,1,damage(6),punch\n")
	var hexed: CardData = load(CARDS + "/hexed/punch_hexed.tres") as CardData
	assert_not_null(hexed)
	assert_true(hexed.hexed, "hexed_of implies hexed")
	assert_eq(hexed.hexed_of, &"punch")
	assert_eq(hexed.display_name, "Punch")
	assert_false(FileAccess.file_exists(CARDS + "/punch_hexed.tres"))
	var again: Array[Dictionary] = _make_importer().plan("id,name,kind,cost,effects,hexed_of\npunch_hexed,Punch,attack,1,damage(6),punch\n")
	assert_eq(again[0]["status"], CardCsvImporter.STATUS_UNCHANGED)
	var clash: Array[Dictionary] = _make_importer().plan("id,name,kind,cost,effects\nother_punch,Punch,attack,1,damage(2)\n")
	assert_has(_codes(clash[0]), "name_taken", "a plain card still cannot reuse a name")


func test_a_hexed_row_needs_a_known_base_card() -> void:
	var rows: Array[Dictionary] = _importer.plan("id,name,kind,cost,effects,hexed\nlost_hexed,Lost,attack,1,damage(6),yes\n")
	assert_has(_codes(rows[0]), "missing_field")
	rows = _importer.plan("id,name,kind,cost,effects,hexed_of\nlost_hexed,Lost,attack,1,damage(6),nobody\n")
	assert_has(_codes(rows[0]), "unknown_card")
	rows = _importer.plan("id,name,kind,cost,effects\nbase,Base,attack,1,damage(2)\nbase_hexed,Base,attack,1,damage(3)\n")
	assert_eq(rows[1]["status"], CardCsvImporter.STATUS_ERROR, "without hexed_of the shared name is a clash")
	rows = _importer.plan("id,name,kind,cost,effects,hexed_of\nbase,Base,attack,1,damage(2),\nbase_hexed,Base,attack,1,damage(3),base\n")
	assert_eq(rows[1]["status"], CardCsvImporter.STATUS_NEW, "a base card created in the same CSV is a valid base")
