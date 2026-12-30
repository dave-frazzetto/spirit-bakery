extends GutTest
## Rule "internal names match player-facing names" (CLAUDE.md): a content file and its id are the name the player reads,
## in snake_case. Nothing here pins a name: rename the content and the file together and the test stays green.
## A mismatch is fixed by renaming the file and the id; an id that is saved also gets a line in [RenamedIds].

## Cases the owner has not decided yet (file basenames). Remove a line once its case is renamed.
const UNDECIDED: Array[String] = [
	# Fights of one enemy, named "<short name>_lone" while the display name is the enemy's own name.
	"beetle_lone", "husk_lone", "moth_lone", "puffcap_lone", "sac_lone", "wisp_lone",
	# The first fight is named after its place; story beats know it by this id.
	"abyss_edge",
	# Placeholders for familiars that have no name yet.
	"unknown_1", "unknown_2", "unknown_3",
]
## Words that tell variants of one thing apart; they are not part of its name.
const CARD_VARIANTS: Array[String] = ["prologue_", "_hexed"]
const FIGHT_VARIANTS: Array[String] = ["miniboss_", "_prologue"]


## "Obi's Heart" -> obi_heart, "R.E.M." -> rem, "Toad-eye Tart" -> toad_eye_tart.
func _snake(shown: String) -> String:
	var text: String = shown.to_lower().replace("’", "'").replace("'s", "").replace("'", "").replace(".", "")
	var other := RegEx.create_from_string("[^a-z0-9]+")
	return other.sub(text, "_", true).trim_prefix("_").trim_suffix("_")


func _without(file: String, variants: Array[String]) -> String:
	for variant: String in variants:
		file = file.trim_prefix(variant) if variant.ends_with("_") else file.trim_suffix(variant)
	return file


## Every resource with a display name under [param dir], its subfolders included.
func _named(dir: String) -> Array[Resource]:
	var out: Array[Resource] = []
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".tres"):
			var item: Resource = load(dir.path_join(file))
			if item != null and "display_name" in item:
				out.append(item)
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_named(dir.path_join(sub)))
	return out


func _file(item: Resource) -> String:
	return item.resource_path.get_file().get_basename()


func _check(item: Resource, file: String, shown: String) -> void:
	if _file(item) not in UNDECIDED:
		assert_eq(file, shown, "%s is shown as \"%s\": rename the file" % [item.resource_path, item.get("display_name")])


func test_content_with_an_id_has_one_name() -> void:
	for dir: String in ["ingredients", "recipes", "drinks", "bakery/upgrades", "statuses", "familiars"]:
		var items: Array[Resource] = _named("res://data/%s" % dir)
		assert_false(items.is_empty(), "%s has content" % dir)
		for item: Resource in items:
			_check(item, _file(item), _snake(str(item.get("display_name"))).trim_prefix("the_"))
			assert_eq(str(item.get("id")), _file(item), "%s: the id is the file name" % item.resource_path)


func test_cards_and_enemies_are_filed_under_their_name() -> void:
	for card: Resource in _named("res://data/cards"):
		_check(card, _without(_file(card), CARD_VARIANTS), _snake(str(card.get("display_name"))))
	for enemy: Resource in _named("res://data/enemies"):
		_check(enemy, _without(_file(enemy), FIGHT_VARIANTS), _snake(str(enemy.get("display_name"))))


## "Husk, Wisp and Beetle" is husk_wisp_beetle; "Husk and Mite" is husk_and_mite: the "and" is free.
func test_encounters_are_filed_under_their_name() -> void:
	for encounter: Resource in _named("res://data/encounters"):
		_check(encounter, _without(_file(encounter), FIGHT_VARIANTS).replace("_and_", "_"),
				_snake(str(encounter.get("display_name"))).replace("_and_", "_"))


## "<short name of the enemy>_<action>": the short name's words each start a word of an enemy that uses the action.
func test_enemy_actions_are_filed_under_their_enemy_and_name() -> void:
	var users: Dictionary[String, Array] = {}
	for enemy: Resource in _named("res://data/enemies"):
		var foe := enemy as EnemyData
		if foe == null:
			continue
		for action: EnemyActionData in foe.actions + foe.phase_two_actions:
			if action != null:
				users.get_or_add(action.resource_path, []).append(_file(foe))
	for action: Resource in _named("res://data/enemy_actions"):
		var file: String = _file(action)
		var ending: String = "_" + _snake(str(action.get("display_name")))
		assert_true(file.ends_with(ending), "%s is shown as \"%s\": rename the file" % [action.resource_path, action.get("display_name")])
		for enemy_file: String in users.get(action.resource_path, []):
			for word: String in file.trim_suffix(ending).split("_"):
				assert_true(("_" + enemy_file).contains("_" + word), "%s is used by %s" % [file, enemy_file])


## An old id that came back to life would be read as something else, and a new id that is gone would lose the save.
func test_renamed_ids_lead_from_dead_ids_to_living_ones() -> void:
	var living: Dictionary[StringName, bool] = {}
	for dir: String in ["ingredients", "recipes", "drinks", "bakery/upgrades", "familiars"]:
		for item: Resource in _named("res://data/%s" % dir):
			living[item.get("id")] = true
	for old: StringName in RenamedIds.CURRENT:
		assert_false(living.has(old), "%s is not used any more" % old)
		assert_true(living.has(RenamedIds.CURRENT[old]), "%s leads to living content" % old)
