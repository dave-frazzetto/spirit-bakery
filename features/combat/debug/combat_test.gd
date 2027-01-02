extends Control
## Combat test scene (SDD 7.10): pick any encounter in `data/encounters/` (or a rarer monster of
## `data/enemies/variants/`, alone) and a deck (starter deck, every
## card, or a preset in `data/decks/`), then start that fight through the router. The last result is shown
## when the fight returns here.

const ENCOUNTER_DIR := "res://data/encounters"
## The picker starts on the first fight after the scripted onboarding (the first fight of the ramp).
const DEFAULT_ENCOUNTER_PATH := "res://data/encounters/mite_pair.tres"
const VARIANT_DIR := "res://data/enemies/variants"
const CARD_DIR := "res://data/cards"
const DECK_DIR := "res://data/decks"
const DECK_STARTER := 0
const DECK_ALL_CARDS := 1

@onready var _info: Label = %Info
@onready var _encounter_picker: OptionButton = %EncounterPicker
@onready var _deck_picker: OptionButton = %DeckPicker
@onready var _seed_box: SpinBox = %SeedBox
@onready var _health_box: SpinBox = %HealthBox
@onready var _paw_box: SpinBox = %PawBox
@onready var _start_button: Button = %StartButton
@onready var _menu_button: Button = %MenuButton

var _payload: Dictionary = {}
var _encounters: Array[EncounterData] = []
## Deck presets after the two built-in entries.
var _preset_decks: Array[DeckData] = []


func receive_payload(payload: Dictionary) -> void:
	_payload = payload


func _ready() -> void:
	_fill_encounters()
	_fill_decks()
	_health_box.value = GameState.max_health
	_start_button.pressed.connect(start_fight)
	_menu_button.pressed.connect(func() -> void: SceneRouter.goto(&"main_menu"))
	var result: CombatResult = _payload.get(SceneRouter.KEY_COMBAT_RESULT) as CombatResult
	if result != null:
		_info.text = "Last result: %s, health left %d, %d turns" % ["VICTORY" if result.won else "DEFEAT", result.health, result.turns]
	else:
		_info.text = "Pick an encounter and a deck, then start the fight."


## Every resource file in [param dir] (handles the `.remap` suffix of exported projects), sorted by name.
static func list_resources(dir: String) -> Array[Resource]:
	var out: Array[Resource] = []
	var names: PackedStringArray = DirAccess.get_files_at(dir)
	names.sort()
	for file_name: String in names:
		var clean: String = file_name.trim_suffix(".remap")
		if clean.ends_with(".tres"):
			var res: Resource = load("%s/%s" % [dir, clean])
			if res != null:
				out.append(res)
	return out


func _fill_encounters() -> void:
	_encounter_picker.clear()
	_encounters.clear()
	for res: Resource in list_resources(ENCOUNTER_DIR):
		var encounter: EncounterData = res as EncounterData
		if encounter != null:
			_encounters.append(encounter)
			_encounter_picker.add_item("%s (%d enemies) [%s]" % [encounter.display_name, encounter.enemies.size(), encounter.resource_path.get_file().get_basename()])
	_add_variants()
	if not _encounters.is_empty():
		var default_index: int = 0
		for i: int in _encounters.size():
			if _encounters[i].resource_path == DEFAULT_ENCOUNTER_PATH:
				default_index = i
		_encounter_picker.select(default_index)


## One entry per rarer monster: a fight built here with it alone (encounter files hold base monsters only).
func _add_variants() -> void:
	if not DirAccess.dir_exists_absolute(VARIANT_DIR):
		return
	for res: Resource in list_resources(VARIANT_DIR):
		var variant: EnemyVariantData = res as EnemyVariantData
		var monster: EnemyData = variant.resolved() if variant != null else null
		if monster == null:
			continue
		var encounter := EncounterData.new()
		encounter.display_name = variant.display_name
		encounter.enemies = [monster] as Array[EnemyData]
		_encounters.append(encounter)
		_encounter_picker.add_item("%s (variant)" % variant.display_name)


func _fill_decks() -> void:
	_deck_picker.clear()
	_preset_decks.clear()
	_deck_picker.add_item("Starter deck (new game)")
	var inactive: int = _all_cards().filter(func(card: CardData) -> bool: return not card.is_active()).size()
	# Inactive cards are in "All cards" too, so they can be tried (ADR cards-have-an-active-switch).
	_deck_picker.add_item("All cards (%d inactive)" % inactive if inactive > 0 else "All cards")
	var config: NewGameConfig = load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig
	var starter: DeckData = config.starting_deck if config != null else null
	for res: Resource in list_resources(DECK_DIR):
		var deck: DeckData = res as DeckData
		# The starter already has its own entry above.
		if deck != null and deck != starter:
			_preset_decks.append(deck)
			_deck_picker.add_item("%s (%d cards)" % [deck.display_name, deck.cards.size()])
	_deck_picker.select(0)


## The cards of the deck currently picked.
func get_selected_deck() -> Array[CardData]:
	var selected: int = _deck_picker.selected
	var cards: Array[CardData] = []
	if selected == DECK_STARTER:
		var config: NewGameConfig = load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig
		if config != null:
			cards.append_array(config.get_starting_cards())
	elif selected == DECK_ALL_CARDS:
		cards.append_array(_all_cards())
	elif selected - 2 < _preset_decks.size():
		cards.append_array(_preset_decks[selected - 2].cards)
	return cards


## The fight rules of the picked preset (null for Obi's decks).
func get_selected_rules() -> FamiliarRules:
	var preset: int = _deck_picker.selected - 2
	return _preset_decks[preset].rules if preset >= 0 and preset < _preset_decks.size() else null


## Every card of [constant CARD_DIR] for the "All cards" deck: tokens, hexed and hidden cards stay out, inactive cards
## are in.
func _all_cards() -> Array[CardData]:
	var cards: Array[CardData] = []
	for res: Resource in list_resources(CARD_DIR):
		var card: CardData = res as CardData
		if card != null and not card.token and not card.hexed and not card.hidden:
			cards.append(card)
	return cards


func get_selected_encounter() -> EncounterData:
	var selected: int = _encounter_picker.selected
	return _encounters[selected] if selected >= 0 and selected < _encounters.size() else null


func start_fight() -> void:
	var request := CombatRequest.new()
	request.encounter = get_selected_encounter()
	request.deck = get_selected_deck()
	request.rules = get_selected_rules()
	if request.rules != null:
		request.familiar = request.rules.familiar
	request.max_health = int(_health_box.value)
	request.health = request.max_health
	request.rng_seed = int(_seed_box.value)
	# The Paw is Obi's.
	if int(_paw_box.value) > 0 and request.rules == null:
		# The test ignores familiar stars, but can borrow Obi's Paw; sacrificing stays open as without passives.
		var passives := WitchPassives.new()
		passives.sacrifice_unlocked = true
		passives.paw_uses = int(_paw_box.value)
		request.witch_passives = passives
	SceneRouter.goto(&"combat", {
		SceneRouter.KEY_COMBAT_REQUEST: request,
		SceneRouter.KEY_RETURN_SCENE: &"combat_test",
	})
