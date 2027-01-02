class_name RenamedIds
extends RefCounted
## Ids that were renamed after they had been written into save games (rule "internal names match player-facing names",
## ADR internal-names-match-player-facing-names-and-renamed-saved-ids-are-mapped-on-load): old id -> id now. The save
## readers pass every saved content id through [method current], so an old bakery loads unchanged and is written back
## with the new names. No [constant SaveFile.SAVE_VERSION] bump: the shape of the save stays the same.
##
## Renaming a saved id (ingredient, recipe, drink, upgrade, star) adds a line here, and changes the older lines that
## end at the renamed id. Never give a new thing an old id of this list.

const CURRENT: Dictionary[StringName, StringName] = {
	# Ingredients
	&"flour": &"ghostwheat",
	&"sugar": &"cobweb_sugar",
	&"butter": &"larva_milk",
	&"bat_wings": &"deep_cave_bat_wings",
	&"frog_eyes": &"toad_eyes",
	&"spirit_essence": &"cursed_wisps",
	# Recipes
	&"frog_eye_tart": &"toad_eye_tart",
	&"substance_souffle": &"cobweb_souffle",
	# Drinks
	&"espresso_single": &"espresso",
	&"espresso_double": &"double_espresso",
	&"cappuccino_single": &"cappuccino",
	&"cappuccino_double": &"double_cappuccino",
	# Bakery upgrades
	&"coffee_machine": &"espresso_machine",
	&"fancy_drinks": &"milk_steamer",
	# Obi's stars
	&"lantern_wick": &"warm_wick",
	&"lantern_glow": &"kindly_glow",
	&"lantern_shelter": &"shelter_of_light",
	&"might_desperation": &"moonstruck",
	&"might_shellbreaker": &"shellbreaker",
	&"might_blaze": &"blaze",
}


## The id [param saved] has today: itself unless it was renamed.
static func current(saved: StringName) -> StringName:
	return CURRENT.get(saved, saved)
