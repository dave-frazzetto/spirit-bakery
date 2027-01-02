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

## The end of a run

- The final room holds the boss: the Abyss Devourer.
- He is not there at first: the pentagram glows like the way home. Pressing "Go home" on it summons him out of it.
- Once he is beaten, pressing it again ends the run.
- She can also stop earlier: from the second room to the last one before the boss, a small yellow pentagram lies where she arrives.
  Pressing it outside a fight asks first, then takes her home with everything she gathered and won, without the boss's rewards and
  without any line about a defeat. Today's expedition is used up (ADR `a-small-pentagram-at-the-entrance-of-rooms-2-to-6-takes-the-witch-home`).
- The summary follows, then the bakery.
- Ingredients and Substance go to `GameState` as they are gathered or won.
- The deck is unchanged after a run.
- Substance never spoils (PRD `explorable-abyss`).

## Baking

### The bake plan

- The cauldron opens the spell book.
- The bake plan is recipe slots with pastry counts, which reserve ingredients.
- One pastry takes its recipe's ingredients once.

### Pastry Time

- There is one bake per filled slot, with its own numbers per recipe.
- The player holds Heat and Stir in their zones until the ring fills.
- About a second too high jinxes the slot's pastries.
- Jinxed pastries are their own stack, `GameState.jinxed_goods`.
- They are shown with one shared red smoke overlay (`ItemIcon.jinxed`).
- There is no clock and there are no bonus pastries.

### Results

- The results screen has one row per slot.
- The plan's ingredients are consumed there.
- Every leftover spoils to the compost bin, and the cauldron goes cold.
- `DayCycle.open_shop()` makes today's shop session available; nothing is resolved in advance.
- The player then returns to the bakery.

## The cafe shift

### Guests

- There is one live `CafeSession` a day (ADR `live-cafe-session-replaces-the-pre-resolved-shop-opening`).
- `Popularity.guests_with_stock()` guests come, from day one: the smaller of what popularity brings (`guests_for()`) and the
  pastries on sale. Guests who only want a drink count too, so drinks alone bring nobody.
- A jinxed pastry is only served at a table, so at most one jinxed pastry per chair counts. The counter never gets more
  guests than the plain pastries the tables left over.
- One guest per chair sits, all when the shop opens; a chair that becomes free is not taken again.
- The chairs fill first; all other guests buy at the counter ("The counter" below).
- A seated guest asks for a pastry only, a drink only, or both.
- Pastries are rolled by `RecipeData.demand_weight`.
- Drinks are among those unlocked by the Espresso Machine and the Milk Steamer, whatever the popularity.
- Seated guests have patience clocks.

### Serving

- The witch opens the shop at its sign, which starts a two-minute shift clock.
- She takes pastries from the counter's trays, and drinks brewed in the espresso mini game, to the tables.
- She carries two items at a time.
- One interaction at a table serves everything that fits.
- A wrong item cannot be served.
- An expired patience clock fails its bubble.
- A pastry pays 50% more at a table (`table_service_money_bonus`).
- A drink pays its price, with no table bonus.
- A jinxed pastry served to a guest who asked for it is hated 70% of the time: unpaid, and failed like an expired bubble.
- It is loved the other 30%: double price, with no table bonus (`BakerySettings.jinx_*`).

### The counter

- The witch's familiar (Obi) stands behind the counter during the shift and sells by himself (ADR
  `guests-without-a-chair-buy-at-the-counter-from-the-familiar`).
- Each counter guest buys one pastry at its normal price: no drinks, no popularity.
- He never sells a jinxed pastry, nor one a seated guest asked for.
- He sells the kind with the most left first; between equals the cheaper one.
- With nothing left to sell a counter guest leaves without buying, with no penalty.
- Once the last seated guest has left, the rest of the line is served quickly and the shift ends.

### End of the shift

- At zero on the clock the shop closes, and guests leave with no penalty.
- Close shop, or leaving through the kitchen door (with a confirm), ends the shift early without penalty.
- `CafeBridge` records Obols and popularity into `GameState.shop_log`.
- There is no end bonus.
- An end card sums up the shift, tables and counter apart.

## Sleep

- Go to sleep is the moon in the `DayHud`.
- Unsold pastries go to the compost, and the day advances.
- The next morning opens with a wake-up summary.

## Days

- The bakery runs on days (PRD `bakery-day-loop`, ADR `day-cycle-rules-in-core-day`).
- Each day has one dungeon expedition: the door locks for the day once a run starts, whatever its outcome.
- Each day has one bake: the cauldron goes cold once Pastry Time is done.
- Only sleeping unlocks both.
- The Night Shift SDD is `SDDs/3_rhythm_game/` (PRD `night-shift`); Pastry Time is PRD `pastry-time-heat-and-stir`.

## Popularity

- Popularity is the shop-wide score, from 0 to 100, and starts at 10 (PRD `cafe-and-popularity`).
- Each order served at a table gives `serve_win_popularity`.
- Each failed order loses half of that.
- The counter never changes it.
- Popularity only scales the cafe's guests (never more than the pastries on sale) and the pace of those at the counter, never what they order (ADR
  `popularity-only-scales-cafe-guests-it-never-gates-what-they-order`).
- Every number is in `data/bakery/bakery_settings.tres` (ADR `bakerysettings-replaces-shopconfig`).

## Upgrades, Obols and Substance

- The cafe is open from day one and needs no upgrade.
- Only three upgrades are on sale: the Espresso Machine, the Fridge and the Second Oven.
- The Espresso Machine brings the espresso mini game behind the counter, and guests then order espressos.
- The Second Oven gives one more recipe slot in the bake plan.
- `BakeryUpgrade.active` hides three others: the Milk Steamer, the Stand Mixer and Open Garden.
- The Milk Steamer is the espresso mini game's milk station: with it guests order cappuccinos too.
- A hidden upgrade is out of the shop and the debug end game, and is dropped from saves.
- The debug menu still grants hidden upgrades (ADR `bakery-upgrades-have-an-active-switch`).
- Obols are the permanent currency: they buy bakery upgrades and the stars of Obi's star chart.
- Substance, the non-spoiling abyss drop, is only for recipes.

## Familiar stars

### The currency

- Stars are a point currency with a rising price and a cap, spent on star ranks (ADR
  `familiar-stars-are-a-capped-point-currency-bought-with-obols`).
- Respec is free in the bakery.
- The chart header shows the Obols and the stars.
- PRD `familiar-constellations`.

### Effects

- Stars are ranked 1 to 3, with effects per rank, and permanently boost the witch in the dungeon.
- Every effect is a per-rank `StarData` field.
- The root star, Obi's Heart, unlocks sacrificing cards for mana; until then it is locked in dungeon fights (ADR
  `substance-lights-the-familiar-stars`).
- The stars' max HP is added on top of the base at run start.
- The heal after each won fight and the start Block go through `CombatRequest.witch_passives`.
- The prologue and the Combat Test ignore the stars.
- ADR `familiar-star-charts-as-data-and-witch-passives-through-the-combat-request`.

### Obi's chart

- Obi's chart is the Heart and the Lantern's two branches of three stars each.
- The defense branch starts with Warm Wick, which adds max HP.
- Kindly Glow, on the defense branch, heals after a won fight.
- Shelter of Light, on the defense branch, gives start Block.
- The attack branch has Moonstruck: max Moonlight +2 / +3 / +4 by rank for the fight
  (`CombatEngine.moonlight_cap()`, ADR `obi-s-moonstruck-star-raises-the-moonlight-cap-per-fight-through-witchpassives`).
- Shellbreaker, on the attack branch, adds damage against Block.
- Shellbreaker is a factor in `DamageCalc.hit`, shown by `CombatEngine.damage_notes` in "Damage now".
- Blaze, on the attack branch, gives Moonlight each turn.
- ADR
  `obi-s-star-effects-are-per-rank-stardata-fields-summed-into-witchpassives-per-run-state-lives-in-the-saved-runstate`
  (PRD `familiar-constellations` FR-3).

### Stars taken off the chart

- The code of the stars taken off the chart stays.
- One is the low-health damage percent `StarData` field.
- Bone Hoard gives bones per enemy.
- Lucky Basket gives a gather bonus.
- Keen Eye gives rerolls through `RunState.use_reroll`.
- Second Wind is `CombatEngine._try_second_wind`.
- Obi's Paw is `arm_paw` and the `PawButton`.
- A saved star that is no longer on the chart is dropped on load, and its ranks return unspent.

## Lost and abandoned runs

- A lost fight plays `obi_defeat` and sends the witch home.
- The first lost fight of a save instead plays `beat_defeat_first`, then a blue-light teleport.
- `beat_bakery_after_defeat` then plays at home, and the cauldron glows until it is used.
- After the line she picks what to carry home on the bring-home screen (scene `bring_home`): up to
  `GameState.carry_home_kinds` kinds (3) of what this run gathered, each in full.
- Substance is always kept, and so is what was in the pantry before the run, also of the same kind.
- The screen is skipped when the run gathered nothing but Substance.
- Quitting there and pressing Continue comes back to it.
- The lost fight gives nothing.
- Abandoning a run is not a defeat: the run never happened. The pause menu asks first.
- Everything is again as before the run, and the day's expedition is open again. Only lines that were heard stay heard.
- A run that is already lost cannot be abandoned.
- The first abandoned run, if she has neither lost nor baked yet, plays `beat_bakery_after_abandon` at home with the
  same glow, which waits until a recipe is known.
- The first defeat still plays in full later (ADR
  `abandoning-the-first-run-teaches-the-cauldron-through-a-flag-only-story-beat-fired-at-once`).
- ADR `a-lost-run-brings-home-three-kinds-and-an-abandoned-run-never-happened`.

## Card rarity

- Rarity tiers are common, uncommon and rare, plus Legendary.
- A Legendary card is only made by the dungeon cauldron's merge, and is never merged again.
- Legendary cards are never in offers, shop stock or rolls.
- A Legendary card has an iridescent purple frame, tunable in `CardFaceLook`.
- A merged card is named by both full names, such as "Pillow Punch Dreamcatcher".
- A long card name drops to 22 px and wraps.
- How offers roll their rarity is in [features/dungeon/README.md](../features/dungeon/README.md), "Encounters".

## Moonlight

- Moonlight is a reserve meter in a fight: it starts empty.
- It gains 1 after every resolution of a player card, replays included.
- The cap is 6, or up to 10 with Obi's Moonstruck star, counting free and locked Moonlight together.
- A spender card pays from the free Moonlight when played.
- What it paid stays locked while the card is in the sequence.
- A sequence break frees the locked room and keeps the free Moonlight.
- Only the end of her turn empties the meter.
- The meter is hidden in the dungeon until it is revealed once per save.
- The full rules are in [features/combat/README.md](../features/combat/README.md), "Rules decisions worth knowing".
- The reveal and the forced first offer are in [features/dungeon/README.md](../features/dungeon/README.md), "Bones and
  the shop".
- `MoonlightOnboarding` is described in [core/README.md](../core/README.md).
