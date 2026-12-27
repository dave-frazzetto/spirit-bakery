# Bakery

Scene ids (`SceneRouter.SCENES`): `bakery`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## The room

- A small walkable 2.5D room in a wooden witch's hut:
  - ADR `the-bakery-is-a-walkable-room`: plank walls and floor (`WallBlock.planks`, `GroundPatch.planks`) and timbers
    in 3D, every prop a flat labelled `PlaceholderBillboard`
  - `core/world` pieces, `WorldSpot` / `WorldDoor` with prompts, `WorldControls` touch interact button
  - panels are overlays on a CanvasLayer, the witch stands still while one is open
  - `set_cauldron_hint(on)` pulses the cauldron
- It has a bubbling cauldron (`world/WorldCauldron`: the animated 2D `Cauldron` drawn live on a billboard; cold with a
  note once today's baking is done)

## The spell book

- The cauldron opens the spell book, one overlay (`PlanningPanel`, ADR `bakery-book-overlay-with-sections-and-a-stage`, PRD
  `spell-book-planning`): a single paged grimoire page on the left, a stage drawn in the world on the right, bookmark
  ribbons for its sections and arrows paging through the whole book.
- Sections in order Recipes, Familiars, Upgrades, Hexes

## Recipes pages

- the Recipes pages list the recipes cheapest first by selling price (`RecipeBook.recipes_by_price()`, a sorted copy,
  spell book only; ADR `the-spell-book-lists-recipes-by-selling-price-sorted-in-the-view`) and show only the known
  ones (`RecipeDiscovery`: the pantry covered one pastry of it once; a new game opens an empty book with a note),
- a newly known recipe appears on the next opening,
- one at a time with the tab reveal's unfurl (between others: the rows first slide apart, `grimoire/RowSlide`, and on
  a full page the bottom row fades out to the top of the next page; screenshots
  `tools/bakery/recipe_appearance_probe.gd`),
- It glows with a "New" mark until hovered, touched or planned
- `appeared` is emitted after those appearances, so Obi's tour and tab reveals follow them

## Tabs and their onboarding

- a new game shows only Recipes and the other tabs are absent (ribbon, pages, arrows) until their day: one onboarding
  per day, the new ribbon unfurls with a sparkle trail on the first book opening while it is due,
- then pulses until first clicked (PRD `spell-book-tab-onboarding`, ADR
  `one-onboarding-per-day-for-spell-book-tabs-unlocked-by-calendar-day`).

## Bake plan

- Recipes: tonight's bake plan as an open book of two pages (PRD `bake-plan-slots`, ADR
  `the-bake-plan-is-recipe-slots-with-counts`): the left page lists the known recipes (`RecipeRow`: pastry icon, name,
  what ONE pastry takes, price, "can make N", greyed when none),
- the right page (`GrimoirePageRight`) the cauldron as a faint underlay with the recipe slots on top (`PlanSlotView`:
  minus, count, plus, worth; 3 slots, `BakerySettings.plan_slots`, +1 per `BakeryUpgrade.extra_plan_slots`: the Second
  Oven; `DayCycle.plan_slots()`),
- the plan's total (pastries, worth) and Start baking (no confirm)
- under the book the `PantryStrip` of every discovered ingredient with what the plan leaves, hovering a recipe lights
  its ingredients there, the short ones red
- drag a recipe onto the page or a slot, or double click it (touch: tap)
- rules in the node-free `BakePlanner` (`logic/`: one pastry takes the recipe's ingredients once, plus refused when
  the pantry cannot cover one more, minus at 1 empties the slot, a recipe in one slot only)
- Obi's tour flag `night_shift_tour_seen`).

## Upgrades, Hexes, Familiars

- Upgrades (`book/UpgradesBook` of `UpgradeEntry`s, buy with Obols; `book/UpgradesStage`: owned upgrades; PRD
  `bakery-day-loop` FR-13).
- Hexes (`book/HexesBook`: the deck's copies, `book/HexesStage`: the copy normal vs hexed, Hex button, confirm popup
  and cauldron flare; PRD `hexed-cards`; open while the cauldron is cold).
- Familiars:
  - `book/FamiliarsBook` medallions from `data/familiars/familiar_roster.tres`, "Stars: U unspent · B / CAP owned"
    from `StarChart`
  - `book/FamiliarStage`: the familiar's `book/StarChartView` (header with the Buy-a-star button and a two-press Reset
    stars; one `StarButton` per star with rank pips: click a glowing star to spend a star on it, hover or long press
    to read the current and next rank) or the summoning altar
  - PRD `familiar-constellations`
- Look in the Theme `grimoire/grimoire_theme.tres` and the drawing nodes in `grimoire/` and `book/`.

## Other spots in the room

- Also: shop spot (to `shop_front`), pantry (inventory), compost bin (ingredients and unsold pastries), the door to
  the dungeon (one expedition a day), the garden's back door (`GardenPanel`, only once Open Garden is owned) and the
  `DayHud`
- on waking the `DaySummaryPopup`
- first-visit nudge (flag `bakery_nudge_seen`)
