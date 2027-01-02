# Bakery

Scene ids (`SceneRouter.SCENES`): `bakery`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## The room

- It is a small walkable 2.5D room in a wooden witch's hut (ADR `the-bakery-is-a-walkable-room`).
- The plank walls, floor and timbers are 3D (`WallBlock.planks`, `GroundPatch.planks`).
- Every prop is a flat labelled `PlaceholderBillboard`.
- It uses the `core/world` pieces, `WorldSpot` / `WorldDoor` with prompts, and the `WorldControls` touch interact button.
- Panels are overlays on a CanvasLayer, and the witch stands still while one is open.
- `set_cauldron_hint(on)` pulses the cauldron.
- Nothing in the room carries the `InteractionStar`, doors included: the prompts within reach say what can be used.

## The cauldron

- `world/WorldCauldron` is the animated 2D `Cauldron` drawn live on a billboard, bubbling.
- It is cold, with a note, once today's baking is done.
- It opens the spell book.

## The spell book

- The spell book is one overlay, `PlanningPanel` (ADR `bakery-book-overlay-with-sections-and-a-stage`, PRD
  `spell-book-planning`).
- A single paged grimoire page is on the left, and a stage drawn in the world is on the right.
- Bookmark ribbons mark its sections, and arrows page through the whole book.
- The sections, in order, are Recipes, Familiars, Upgrades and Hexes.
- Its frames, pages, slots and buttons are kinds of the UI set (`core/ui/UI_SET.md`): paper pages in a brown cover, dark blue
  behind the star map and the hexes. The Theme `grimoire/grimoire_theme.tres` adds only its text kinds (ink, stage text).
- Ribbons, medallions, stars and their lines are drawn by the nodes in `grimoire/` and `book/` with `PixelBatch`.
- The right page ends left of the pause button (`PauseGap`).

## Recipes pages

- Recipes are listed cheapest first by selling price (ADR
  `the-spell-book-lists-recipes-by-selling-price-sorted-in-the-view`).
- `RecipeBook.recipes_by_price()` returns a sorted copy, used by the spell book only.
- Only known recipes show (`RecipeDiscovery`: the pantry covered one pastry of it once).
- A new game opens an empty book with a note.
- A newly known recipe appears on the next opening, one at a time, with the tab reveal's unfurl; after the first three
  (`recipe_reveals_one_by_one`) the rest appears together.
- A recipe that lands between others first makes the rows slide apart (`grimoire/RowSlide`).
- On a full page the bottom row fades out to the top of the next page.
- `tools/bakery/recipe_appearance_probe.gd` takes screenshots of the appearance.
- A new recipe glows with a "New" mark until it is hovered, touched or planned.
- `appeared` is emitted after those appearances, so Obi's tour and tab reveals follow them.

## Tabs and their onboarding

- A new game shows only Recipes.
- The other tabs are absent (ribbon, pages and arrows) until their day.
- There is one onboarding per day.
- A due tab's ribbon unfurls with a sparkle trail on the first book opening while it is due.
- The ribbon then pulses until first clicked.
- PRD `spell-book-tab-onboarding`, ADR `one-onboarding-per-day-for-spell-book-tabs-unlocked-by-calendar-day`.

## Bake plan

### The two pages

- The Recipes section is tonight's bake plan, an open book of two pages (PRD `bake-plan-slots`, ADR
  `the-bake-plan-is-recipe-slots-with-counts`).
- The left page lists the known recipes.
- Each `RecipeRow` shows the pastry icon, name, what ONE pastry takes, price and "can make N", greyed when none.
- The right page, `GrimoirePageRight`, shows the cauldron as a faint underlay with the recipe slots on top.
- Each `PlanSlotView` has minus, count, plus and worth.
- The page also shows the plan's total (pastries and worth) and Start baking, with no confirm.
- Under the book the `PantryStrip` shows every discovered ingredient with what the plan leaves (small icons
  from `PantryStrip.small_from` kinds on, so one row holds them all).
- Hovering a recipe lights its ingredients in the strip, the short ones red.

### Slots and rules

- There are 3 slots (`BakerySettings.plan_slots`).
- `BakeryUpgrade.extra_plan_slots` adds one each: the Second Oven (`DayCycle.plan_slots()`).
- Drag a recipe onto the page or a slot, or double click it; on touch, tap it.
- The rules are in the node-free `BakePlanner` (`logic/`).
- One pastry takes the recipe's ingredients once.
- Plus is refused when the pantry cannot cover one more.
- Minus at 1 empties the slot.
- A recipe can be in one slot only.
- Obi's tour flag is `night_shift_tour_seen`.

## Upgrades

- `book/UpgradesBook` lists `UpgradeEntry`s, bought with Obols.
- `book/UpgradesStage` shows the owned upgrades.
- PRD `bakery-day-loop` FR-13.

## Hexes

- `book/HexesBook` lists the deck's copies.
- `book/HexesStage` shows the copy normal against hexed, with a Hex button, a confirm popup and a cauldron flare.
- Hexes are open while the cauldron is cold (PRD `hexed-cards`).

## Familiars

- `book/FamiliarsBook` shows medallions from `data/familiars/familiar_roster.tres`.
- It shows "Stars: U unspent · B / CAP owned", from `StarChart`.
- `book/FamiliarStage` shows the familiar's `book/StarChartView` or the summoning altar.
- The chart's header has the Buy-a-star button and a two-press Reset stars.
- There is one `StarButton` per star, with rank pips.
- Click a glowing star to spend a star on it.
- Hover or long press a star to read the current and next rank.
- PRD `familiar-constellations`.

## Other spots in the room

- The shop spot leads to `shop_front`.
- The pantry opens the inventory.
- The compost bin holds ingredients and unsold pastries.
- The door leads to the dungeon, one expedition a day.
- The garden's back door (`GardenPanel`) shows only once Open Garden is owned.
- The `DayHud` is shown in the room.
- On waking the `DaySummaryPopup` appears.
- A first-visit nudge uses the flag `bakery_nudge_seen`.
