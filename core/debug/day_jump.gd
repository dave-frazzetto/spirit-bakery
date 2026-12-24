class_name DayJump
extends RefCounted
## Debug "Jump to day": a new game set to the morning of day N as a good player is assumed to reach it
## ([DayProgress], `data/balance/day_progress.tres`): that day's stars bought and spent in the buy order, Obols,
## popularity and upgrades; the starting deck and an empty pantry (every run starts from the starting deck, so only
## these carry over). From day 2 the onboarding counts as seen and every ingredient as discovered (every recipe shown); the spell book tabs that unlocked before day N are
## revealed and visited, and a tab that unlocks on day N is left to its own onboarding. Node-free over GameState.

const PROGRESS_PATH := "res://data/balance/day_progress.tres"


static func progress() -> DayProgress:
	return load(PROGRESS_PATH) as DayProgress if ResourceLoader.exists(PROGRESS_PATH) else DayProgress.new()


## Replaces the game state with day [param day]'s morning. [param start_flags]: set on every day (the prologue and
## the intro seen); [param onboarding_flags]: set from day 2 on.
static func apply(day: int, data: DayProgress, start_flags: Array[StringName], onboarding_flags: Array[StringName]) -> void:
	day = maxi(day, 1)
	if data == null:
		data = DayProgress.new()
	GameState.start_new_game()
	GameState.day = day
	for flag: StringName in start_flags:
		GameState.set_flag(flag)
	if day >= 2:
		for flag: StringName in onboarding_flags:
			GameState.set_flag(flag)
		RecipeDiscovery.discover_all_quietly(DayCycle.book().recipes)
	for tab: StringName in BookTabs.ORDER:
		if tab != BookTabs.RECIPES and BookTabs.unlock_day(tab) < day:
			GameState.set_flag(BookTabs.revealed_flag(tab))
			GameState.set_flag(BookTabs.visited_flag(tab))
	var entry: DayProgressEntry = data.entry_for(day)
	GameState.set_stars_bought(data.familiar, entry.stars)
	GameState.set_star_ranks(data.familiar, data.loadout(entry.stars))
	for id: StringName in entry.upgrades:
		UpgradeShop.grant(id)
	Popularity.set_value(entry.popularity)
	GameState.add_obols(entry.obols - GameState.obols)
