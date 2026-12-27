# Game loop and cross-feature rules

How the day fits together, and the rules more than one feature shares. Each feature's detail is in its
`features/<name>/README.md`; the dungeon run is in [features/dungeon/README.md](../features/dungeon/README.md),
fights in [features/combat/README.md](../features/combat/README.md).

## The loop

1. Main menu.
2. Prologue (every New Game): the witch and Obi fall into the abyss edge room and the Abyss Devourer ambushes her.
   Lost, won or skipped, then a fade to "Some time earlier..."; nothing persistent changes (PRD `prologue`).
3. Intro, then the bakery.
4. Through the door: the dungeon run, from the edge of the abyss to the final room (one expedition a day).
5. The cauldron: the spell book's bake plan, then Pastry Time and its results.
6. The shop front: one live cafe session.
7. Go to sleep, next morning.

## From the boss to the next morning

- The final room (boss: the Brood Queen, shown to the player as the Abyss Devourer, then the pentagram ends the run).
- Then summary.
- Then bakery (ingredients and substance go to `GameState` as they are gathered or won, deck unchanged; substance
  never spoils; PRD `explorable-abyss`).
- Then the cauldron opens the spell book, the bake plan (recipe slots with pastry counts reserve ingredients, one
  pastry takes its recipe once).
- Then Pastry Time:
  - one bake per filled slot, its own numbers per recipe: hold Heat and Stir in their zones until the ring fills
  - about a second too high jinxes the slot's pastries: their own stack `GameState.jinxed_goods`, shown with one
    shared red smoke overlay (`ItemIcon.jinxed`)
  - no clock, no bonus pastries
  - in the cafe a jinxed pastry served to a guest who asked for it is hated 70% (unpaid, fails like an expired bubble)
    or loved 30% (double price, no table bonus), `BakerySettings.jinx_*`
- Then results (one row per slot; the plan's ingredients are consumed there, every leftover spoils to the compost bin
  and the cauldron goes cold; `DayCycle.open_shop()` makes today's shop session available, nothing is resolved in
  advance).
- Then bakery.
- Then shop front:
  - one live `CafeSession` a day,
  - ADR `live-cafe-session-replaces-the-pre-resolved-shop-opening`: from day one `Popularity.guests_for()` guests sit
    at chairs with pastry and drink bubbles (guest mix pastry only / drink only / both; pastries rolled by
    `RecipeData.demand_weight`, drinks among those unlocked by the Espresso Machine / Milk Steamer, whatever the
    popularity),
  - patience clocks, the witch opens the shop at its sign, which starts a two-minute shift clock, takes pastries from
    the counter's trays and drinks brewed in the espresso mini game, two items at a time, to the tables,
  - where one interaction serves everything that fits (a wrong item cannot be served; an expired clock fails its
    bubble; a drink pays its price, no table bonus)
  - at zero the shop closes, guests leave with no penalty
  - Close shop or leaving through the kitchen door (confirm) ends it early without penalty
  - Obols and popularity recorded through `CafeBridge` into `GameState.shop_log`
  - no end bonus
  - an end card sums it up
- Then Go to sleep (the moon in the `DayHud`: unsold pastries go to the compost, the day advances).
- Then next morning (wake-up summary).

## Days

- The bakery runs on days (PRD `bakery-day-loop`, ADR `day-cycle-rules-in-core-day`): each day has one dungeon
  expedition (the door locks for the day once a run starts, whatever its outcome) and one bake (the cauldron goes cold
  once Pastry Time is done)
- only sleeping unlocks both (Night Shift SDD `SDDs/3_rhythm_game/`, PRD `night-shift`; Pastry Time itself: PRD
  `pastry-time-heat-and-stir`).

## Popularity, upgrades, Obols and Substance

- Popularity (PRD `cafe-and-popularity`, 0-100, starts at 10) is the shop-wide score: each guest served gives +
  `serve_win_popularity`, each failed one loses half of it
- it only scales the cafe's guests and their pace, never what they order (ADR
  `popularity-only-scales-cafe-guests-it-never-gates-what-they-order`)
- every number is in `data/bakery/bakery_settings.tres` (ADR `bakerysettings-replaces-shopconfig`).
- The cafe is open from day one (no upgrade)
- only the Espresso Machine (espresso mini game behind the counter: guests order espressos),
- the Fridge and the Second Oven (one more recipe slot in the bake plan) are on sale: `BakeryUpgrade.active` hides the
  Milk Steamer (its milk station: guests order cappuccinos too),
- Stand Mixer and Open Garden (ADR `bakery-upgrades-have-an-active-switch`: out of the shop and the debug end game,
  dropped from saves, the debug menu still grants them).
- Obols are the permanent currency: they buy bakery upgrades and the stars of Obi's star chart (ADR
  `familiar-stars-are-a-capped-point-currency-bought-with-obols`: a point currency with a rising price and a cap,
  spent on star ranks, free respec in the bakery; the chart header shows the Obols and the stars).
- Substance (the non-spoiling abyss drop) is only for recipes.

## Familiar stars

- Familiar stars (PRD `familiar-constellations`, ADRs
  `familiar-star-charts-as-data-and-witch-passives-through-the-combat-request`, `substance-lights-the-familiar-stars`
  for the sacrifice unlock): ranked stars (rank 1..3, effects per rank) permanently boost the witch in the dungeon:
  - the root star, Obi's Heart, unlocks sacrificing cards for mana, locked in dungeon fights until then
  - max HP on top of the base at run start, heal after each won fight, start Block through
    `CombatRequest.witch_passives`
  - the prologue and the Combat Test ignore them
- Obi's chart is the Heart and the Lantern's two branches of three stars each (ADR
  `obi-s-star-effects-are-per-rank-stardata-fields-summed-into-witchpassives-per-run-state-lives-in-the-saved-runstate`,
  PRD `familiar-constellations` FR-3): defense (Warm Wick +max HP, Kindly Glow heal after a won fight, Shelter of
  Light start Block) and attack
  - Moonstruck, id `might_desperation`, max Moonlight +2 / +3 / +4 by rank for the fight,
    `CombatEngine.moonlight_cap()`, ADR
    `obi-s-moonstruck-star-raises-the-moonlight-cap-per-fight-through-witchpassives`, Shellbreaker + damage vs Block,
  - a factor in `DamageCalc.hit` shown by `CombatEngine.damage_notes` in "Damage now", Blaze Moonlight each turn
- every effect is a per-rank `StarData` field.
- The code of the stars taken off the chart stays (StarData fields low-health damage percent, Bone Hoard bones per
  enemy, Lucky Basket gather bonus, Keen Eye rerolls through `RunState.use_reroll`, Second Wind
  `CombatEngine._try_second_wind`, Obi's Paw `arm_paw` and the `PawButton`)
- a saved star no longer on the chart is dropped on load and its ranks return unspent.

## Lost and abandoned fights

- A lost fight plays `obi_defeat`:
  - the first one of a save plays `beat_defeat_first`, a blue-light teleport, then `beat_bakery_after_defeat` at home,
    and the cauldron glows until it is used
  - abandoning a run is not a defeat: the first one, if she has neither lost nor baked yet, plays
    `beat_bakery_after_abandon` at home with the same glow, and the first defeat still plays in full later, ADR
    `abandoning-the-first-run-teaches-the-cauldron-through-a-flag-only-story-beat-fired-at-once`
- She goes home;
- everything gathered or won so far is kept, the lost fight gives nothing.

## Card rarity

- Rarity tiers are common / uncommon / rare, plus Legendary (only made by the dungeon cauldron's merge, never merged
  again: iridescent purple frame, tunable in `CardFaceLook`, never in offers, shop stock or rolls; a merged card is
  named by both full names, "Pillow Punch Dreamcatcher", and a long name drops to 22 px and wraps)
- How offers roll their rarity (base chance, two pity counters, a ceiling per room):
  [features/dungeon/README.md](../features/dungeon/README.md), "Encounters".

## Moonlight

- A reserve meter in a fight: it starts empty and gains 1 after every resolution of a player card, replays included.
- Cap 6, up to 10 with Obi's Moonstruck star, free plus locked.
- A spender card pays from the free Moonlight when played; what it paid stays locked while it is in the sequence.
- A sequence break frees the locked room and keeps the free Moonlight; only the end of her turn empties the meter.
- The meter is hidden in the dungeon until it is revealed once per save.
- Full rules: [features/combat/README.md](../features/combat/README.md), "Rules decisions worth knowing".
- The reveal and the forced first offer: [features/dungeon/README.md](../features/dungeon/README.md), "Bones and the shop",
  and `MoonlightOnboarding` in [core/README.md](../core/README.md).
