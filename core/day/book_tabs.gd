class_name BookTabs
extends RefCounted
## Which spell book tabs (ribbons) are shown and when a new one is revealed. Node-free static rules over
## [member GameState.story_flags], [member GameState.day] and [member GameState.book_last_reveal_day], with the unlock
## days of [BakerySettings] (null settings read [method DayCycle.bakery_settings]).
##
## Recipes is always there. The other tabs are absent until revealed (flag [code]book_tab_<id>_revealed[/code]) and
## pulse until first clicked (flag [code]book_tab_<id>_visited[/code]). There is ONE onboarding a day: Obi's recipe
## tour and each tab reveal each record today in [member GameState.book_last_reveal_day]; a second one waits for a
## later day. A tab is due when its unlock day is reached, the tab before it in [constant ORDER] is revealed and
## nothing was onboarded today. When the recipe tour could start at the same opening the panel lets it win.

const RECIPES := &"recipes"
const FAMILIARS := &"familiars"
const UPGRADES := &"upgrades"
const HEXES := &"hexes"
# Onboarding: book_tab_familiars (data/onboarding/catalogue.tres)
# Onboarding: book_tab_upgrades (data/onboarding/catalogue.tres)
# Onboarding: book_tab_hexes (data/onboarding/catalogue.tres)
## Ribbon and page order.
const ORDER: Array[StringName] = [RECIPES, FAMILIARS, UPGRADES, HEXES]
## Story flag set when Obi's recipe tour has been shown (the tour records the day with [method record_onboarding]).
const TOUR_FLAG := &"night_shift_tour_seen"


static func revealed_flag(tab: StringName) -> StringName:
	return StringName("book_tab_%s_revealed" % tab)


static func visited_flag(tab: StringName) -> StringName:
	return StringName("book_tab_%s_visited" % tab)


## The first day [param tab] may be revealed (Recipes: 1).
static func unlock_day(tab: StringName, settings: BakerySettings = null) -> int:
	var s: BakerySettings = settings if settings != null else DayCycle.bakery_settings()
	match tab:
		FAMILIARS:
			return s.familiars_tab_day
		UPGRADES:
			return s.upgrades_tab_day
		HEXES:
			return s.hexes_tab_day
	return 1


## True when the ribbon shows: Recipes always, the others once revealed.
static func is_visible(tab: StringName) -> bool:
	if tab == RECIPES:
		return true
	return ORDER.has(tab) and GameState.get_flag(revealed_flag(tab))


## The visible tabs in ribbon order.
static func visible_tabs() -> Array[StringName]:
	var tabs: Array[StringName] = []
	for tab: StringName in ORDER:
		if is_visible(tab):
			tabs.append(tab)
	return tabs


## True when no onboarding (recipe tour or tab reveal) happened today.
static func can_onboard_today() -> bool:
	return GameState.book_last_reveal_day != GameState.day


## True when Obi's recipe tour may start now: not seen yet and nothing onboarded today.
static func tour_may_start() -> bool:
	return not GameState.get_flag(TOUR_FLAG) and can_onboard_today()


## Records that an onboarding happened today. The recipe tour calls it when it starts.
static func record_onboarding() -> void:
	GameState.book_last_reveal_day = GameState.day


## The tab to reveal now, or &"" when none is due (see the class doc).
static func due_tab(settings: BakerySettings = null) -> StringName:
	if not can_onboard_today():
		return &""
	for i: int in range(1, ORDER.size()):
		var tab: StringName = ORDER[i]
		if is_visible(tab):
			continue
		if GameState.day >= unlock_day(tab, settings) and is_visible(ORDER[i - 1]):
			return tab
		return &""  # a later tab never skips an earlier hidden one
	return &""


## Starts [param tab]'s reveal: sets its revealed flag and records today as the onboarding day.
static func mark_revealed(tab: StringName) -> void:
	if tab == RECIPES or not ORDER.has(tab):
		return
	GameState.set_flag(revealed_flag(tab))
	record_onboarding()


## The player clicked [param tab] (stops its pulse).
static func mark_visited(tab: StringName) -> void:
	if ORDER.has(tab):
		GameState.set_flag(visited_flag(tab))


## True when [param tab] is revealed but not clicked yet (it glows on every opening).
static func needs_pulse(tab: StringName) -> bool:
	return tab != RECIPES and is_visible(tab) and not GameState.get_flag(visited_flag(tab))


## Debug: every tab revealed and visited, no animation, no pulse.
static func reveal_all_quietly() -> void:
	for tab: StringName in ORDER:
		if tab != RECIPES:
			GameState.set_flag(revealed_flag(tab))
			GameState.set_flag(visited_flag(tab))
