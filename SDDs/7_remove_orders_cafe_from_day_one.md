# 7. Remove spirits' orders, café open from day one, icons instead of text (SDD)

## Summary

The bakery's daily spirits' orders are removed entirely. The café (tables, chairs, seated guests with pastry and drink
bubbles) is open from the first day instead of being unlocked by the **Open Cafe** upgrade. The shop front's only
customers are café guests, whose number and arrival pace keep following popularity exactly as today.

Unsold pastries still go to the compost at bedtime (storage across days is left to the future Fridge upgrade). Permanent
"quest" orders are a possible later feature and are explicitly out of scope here.

Second part (section "Icons instead of text" below): every ingredient and recipe gets a small icon, and a thorough pass
across the whole game replaces ingredient / recipe / pastry text with those icons, with the name only in a tooltip
(hover with the mouse, tap or long press on touch).

## Why

- Orders and the café are two half-overlapping economies; the order system is not designed far enough to keep.
- Before Open Cafe the shop had no gameplay: order spirits collected automatically. Opening the café from day one makes
  the bakery's shop an active game from the start.
- The serving loop and popularity rules already exist and are tested; they are only locked behind the upgrade.

## Gameplay after the change

1. Morning: the wake-up summary shows yesterday's café results. No orders board, no orders.
2. Night shift planning: plan freely. No "ordered: N" ribbons, no "fills X of Y orders" hint.
3. Shop front: open at the sign as today. Guests arrive (count and pace from `Popularity.guests_for()` /
   `arrival_interval_for()`), queue, sit at the tables, show bubbles. Serving, failing, patience, drinks, espresso, table
   bonus and the happy customers bonus all work exactly as now.
4. Popularity: only café events move it: + `order_win_popularity` per correct serve, - fail amount per wrong item or
   expired bubble, + `happy_bonus_popularity` for a happy session. (Consider renaming `order_win_popularity` /
   `order_fail_factor` to `serve_win_popularity` / `serve_fail_factor`; values unchanged. Rebalancing is not part of this
   change.)
5. Go to sleep: no orders to fill. Every unsold pastry goes to the compost, the day advances.

## Code changes

### Remove completely

- `core/day/order_generator.gd`, `core/day/shop_opening.gd`
- `core/data_types/customer_order.gd`, `core/data_types/orders_config.gd`, `data/bakery/orders_config.tres`
- `features/bakery/orders_board_panel.gd` + `.tscn`, `features/bakery/order_card.gd` (and its scene, if any), and their nodes /
  spot in `features/bakery/bakery.tscn`
- `tests/unit/test_order_generator.gd`, `tests/unit/test_shop_opening.gd`

### `core/day/day_cycle.gd`

- Drop `ORDERS_CONFIG_PATH`, `orders_config_override`, `orders_config()`, `_reroll` / the regeneration counter,
  `regenerate_orders()`, `_generate_orders()`, `is_order_collected()`, `order_entry()`, `uncollected_orders()`,
  `collected_order_indices()`, `orders_filled_by()`, `stock_after_uncollected_orders()`.
- `start_day()`: no orders, no `orders_board_seen_today`.
- `record_shop_entry()`: no ORDER-specific branch.
- `sleep()`: remove the "fill uncollected orders from stock" loop; the rest (summary, compost, garden, next day) stays.

### `core/autoload/game_state.gd`

- Remove `current_orders` and `orders_board_seen_today` (and their reset in the new-game reset).

### Save (`core/save/game_state_codec.gd`, `core/save/save_reader.gd`, `core/save/save_file.gd`)

- Stop encoding / decoding orders and the regeneration counter. Remove the order validation (unknown recipe, order index
  out of range).
- Bump `SaveFile.SAVE_VERSION` (3 -> 4). Old saves are discarded with the existing notice (no migration needed; prototype).

### `core/data_types/shop_customer.gd`, `core/data_types/day_summary.gd`

- Remove `Kind.ORDER` and order-only fields (`order_index`, `missing`, and anything only orders use). Remove
  `orders_filled` / `orders_failed` from summaries.

### `core/data_types/recipe_data.gd`

- Remove `order_price` (the walk-in price stays and still sets the cost tier). Strip `order_price = …` from every recipe
  `.tres` under `data/`.

### Café open by default

- `data/bakery/upgrades/open_cafe.tres`: delete it and remove it from `data/bakery/upgrade_catalog.tres`.
- `data/bakery/upgrades/coffee_machine.tres`: `requires` currently lists `open_cafe`; clear it (or point it at another
  upgrade if a chain is wanted).
- `core/data_types/bakery_upgrade.gd`: remove `unlocks_cafe_tables`. `core/day/bakery_modifiers.gd`: remove
  `cafe_tables`.
- `features/shop_front/shop_front.gd`: `%CafeTables` is always visible (drop the `mods.cafe_tables` check around line 1190
  and `has_cafe_tables()` or make it return true).
- `features/shop_front/logic/cafe_bridge.gd`: stop reading `cafe_tables`; always start the session with the café on.

### `features/shop_front/logic/cafe_session.gd`

- Remove the `orders` and `cafe_owned` parameters of the session start, `_cafe_owned`, `_order_spirits`,
  `_order_spirits_total`, `order_spirits_total()`, `order_spirits_left()`, `_arrive_order_spirit()`, `_fill_order_event()`,
  stock reservation for order spirits, and the event kinds `ORDER_SPIRIT_ARRIVED`, `ORDER_COLLECTED`, `ORDER_FAILED`.
- `_guests_total` = `Popularity.guests_for(...)` whenever `_seat_count > 0`.
- Arrivals schedule guests only. Check that the session still ends naturally (all guests done) and that the happy bonus
  condition (`_successes > 0`, no failures) still makes sense with guests only.

### `features/shop_front/shop_front.gd` (scene side)

- Remove the order spirits flow: `OrderVisit`, `_visits`, `_line`, `_on_order_arrived`, `_on_order_outcome`,
  `_update_line`, `_serve_visit`, `_record_visit`, `_settle_orders_now`, `serve_orders_now()` (test API), `_orders_phase()`,
  and the fast forward (F) that only sped up order spirits (keep F only if it still does something useful for guests; else
  remove it and its touch button).
- `world/shopper.gd` stays only if guests use it; otherwise remove it.

### `features/bakery/`

- `bakery.gd`: remove `open_orders_board()`, `orders_panel()`, the orders board spot, and "show the orders board once a day
  after waking". On waking show only the `DaySummaryPopup`.
- `planning_panel.gd`: remove `ordered_today()`, `plan_fills_orders()`, `orders_hint_text()` and the hint label.
  `recipe_row.gd`: remove `set_ordered()` / `ordered_text()` and the "ordered: N" ribbon.
- `day_summary_popup.gd`: remove `order_line_texts()` / `_order_line()`; show café results only.
- `onboarding_tour.gd` and `data/story` beats / tour steps that mention orders or the orders board: remove or reword.
- `garden_panel.gd`: remove its order references.

### `features/debug_menu/debug_menu.gd`

- Remove "Regenerate today's orders" and the Open Cafe toggle (it disappears with the upgrade).

### Popularity wording

- `core/day/popularity.gd` comments: "a filled order" -> "a correct serve".

## Icons instead of text

### Goal

Less text everywhere. Ingredients, recipes (pastries) and drinks are shown as small icons, the same icon for the same
thing in every screen. The name appears only in a tooltip: hover with the mouse, tap / long press in touch mode (through
the existing `InputMode` / `TouchTooltip` path). Numbers stay as small numbers next to the icon ("x3"), not words.

Yields are kept (the rhythm game's grade still adds bonus pastries); this is a UI simplification, not a rules change.

### Icon assets

- `IngredientData.icon` and `RecipeData.icon` already exist but no ingredient or recipe has one. Add offline builders
  like `tools/art/build_drink_icons.gd`: `tools/art/build_ingredient_icons.gd` and `tools/art/build_pastry_icons.gd`,
  drawing one simple, readable placeholder PNG per `data/ingredients/*.tres` (flour, sugar, butter, bat wings, frog eyes,
  glowing mushroom, spirit essence, substance) and per `data/recipes/*.tres` (plain bun, bat wing biscuits, frog eye
  tart, dream cake, substance soufflé) into `assets/art/ingredients/` and `assets/art/pastries/`, and assign them to
  each `.tres`. Each icon must be readable at about 48 px and distinct by shape AND colour (not colour alone).
- **Substance gets its own identity.** Substance is the parasite goo dropped by defeated enemies (spirits controlled by
  the parasite), so its icon is a living thing: a glossy blob of dark, inky purple goo (deep purple body, lighter purple
  highlights, a slightly drippy, uneven outline) with ONE eye in it. The eye is animated and blinks: open most of the
  time, a quick blink (lid closes and opens, about 0.15 s) at random intervals of roughly 2 to 5 s, so it never feels
  looped; optionally the pupil glances around now and then and the blob wobbles very slightly. Drawn by the builder as
  frames (eye open, half closed, closed, and a couple of pupil positions) into `assets/art/ingredients/substance/`; the
  `ItemIcon` plays them through a small reusable blink component (an exported frame list plus min / max blink interval
  and blink duration, designer-tunable, each instance with its own random timer so several blobs never blink together).
  It blinks everywhere substance appears: inventory, gathering floats, recipe costs, results. The still `icon` texture
  (eye open) stays assigned on the `.tres` as the fallback.
- A resource whose `icon` is null still draws its `placeholder_color` swatch, so a missing icon never crashes.
- Final art can replace the PNGs later with no code change.

### One shared icon widget

- Add `core/ui/item_icon.gd` + `.tscn` (`ItemIcon`): takes an `IngredientData`, a `RecipeData` or a `DrinkData`, plus an
  optional count; draws the icon (or the placeholder colour) with a small "xN" badge; its tooltip is the display name
  (plus the description for recipes); works in touch mode through `touch_long_pressed` / tap like other touch controls.
  Size from a small exported preset (small / medium / large), keeping the minimum touch target.
- Every place below uses `ItemIcon`; no screen draws its own coloured box with a name any more.

### Thorough pass: replace text with icons

Go through every screen; at least these (search for `display_name` of ingredients / recipes / drinks and for coloured
placeholder boxes to find the rest):

- **Inventory** (`core/ui/inventory_view.gd`: the bakery pantry and the dungeon `I` inventory): a grid of `ItemIcon`s with
  counts, no name lists. Bones / Obols keep their icon + number.
- **Dungeon gathering** (`features/dungeon/world/gathering_spot.gd`, `room_world.gd`, `run/dungeon_run.gd`): a gathering
  spot shows the icon of what it gives; the gathered float shows icon + "+N" instead of the name; the run summary lists
  icons.
- **Spell book recipes** (`features/bakery/recipe_row.gd`, `planning_panel.gd`, `plan_line.gd`): each recipe row is the
  pastry icon (name in the tooltip), ingredient cost as icons with numbers, yield as the pastry icon "xN". No ingredient
  sentences, no "makes N" text, no bonus-yield text (the bonus shows on the results screen). The "ordered: N" ribbon and
  the orders hint go with part 1. Reserved ingredients on the stage: icons.
- **Night shift results** (`features/pastry_time/shift_results.gd`, `scenes/yield_row.gd`): pastry icon + count; bonus
  pastries pop in as "+N" on the icon; ingredients used as icons.
- **Shop front**: the counter tray (`ui/counter_tray.gd`, `TraySlot`), the display shelf, the held item badge
  (`ui/HeldItemBadge`), the guest bubbles (`ui/guest_bubble.gd`, `BubbleItem`: icon + patience clock, no name text) and
  the ticket rail. The current coloured recipe boxes become the pastry icons.
- **Compost and garden** (`compost_panel.gd`, `garden_panel.gd`): icons with counts.
- **Day summary popup** (`day_summary_popup.gd`): café results as icons and numbers, minimal text.
- **Debug menu**: may keep text (developer tool).

### Rules

- Icons come from the data resources only (`.icon`, else `placeholder_color`); no hard-coded textures per screen.
- Text that remains (numbers, tooltips) follows the readability rules in `CLAUDE.md` (no font under 22).
- Touch: every icon's name is reachable by tap / long press; desktop by hover.
- Check every changed screen with a windowed screenshot, desktop and `--touch`.

## Tests

- Delete the order-only tests listed above.
- Update `test_day_cycle.gd`: new day has no orders; sleep composts everything; drop the order-fill tests.
- Update `test_cafe_session.gd`, `test_cafe_session_fuzz.gd`, `test_cafe_bridge.gd`, `test_cafe_drinks.gd`,
  `test_upgrade_hooks.gd`, `test_bakery_data.gd`, `test_game_state_save.gd` (remove order cases, café always on).
- Update integration: `test_bakery_flow.gd` (waking shows the summary only), `test_cafe_session_playthrough.gd`,
  `test_cafe_espresso_playthrough.gd`, `test_shop_front_soak.gd`, `tests/support/playthrough_test.gd` (no
  `serve_orders_now`), `test_full_loop_win.gd`.
- Add one test: on day one with no upgrades, a café session brings `Popularity.guests_for(start popularity)` guests.
- Add a data invariant test: every `data/ingredients` and `data/recipes` resource has a non-null `icon`.
- Icons are presentation: check them with screenshots, no new UI tests.
- Run `tests/run_tests.sh`, then `tests/run_tests.sh full` before merging.

## Docs

- New ADR (arkouda): "Orders removed; the café is open from day one", superseding the order parts of
  `day-cycle-rules-in-core-day` and `live-cafe-session-replaces-the-pre-resolved-shop-opening`. Update
  `docs/prd/bakery-day-loop.md` (FR-4, FR-6, FR-7 orders parts marked removed) and `cafe-and-popularity`. `arkouda check`.
- Update the root `CLAUDE.md` (layout, feature table, game loop, popularity paragraph) and the README ADR table.

## Acceptance

- A new game has no orders anywhere: no board, no planning ribbons or hint, no order lines in the summary, nothing in the
  debug menu.
- On day one, opening the shop brings seated guests at popularity 10, with no upgrade bought.
- Open Cafe is gone from the upgrades book; Espresso Machine can be bought without it.
- Serving right / wrong / expiry / happy bonus change popularity as before; guests and pace follow popularity.
- Going to sleep composts every unsold pastry; the day advances.
- An old save is discarded with the existing notice.
- Every ingredient and recipe has an icon; inventory, gathering, spell book, results, counter tray, shelf, guest bubbles,
  compost, garden and day summary show icons (with counts) instead of names, and the name shows on hover / tap.
- Fast and full test suites pass.

## Suggested slices

1. Remove orders + café from day one.
2. Icon assets + the `ItemIcon` widget.
3. The icon pass across every screen, with screenshots.

## Out of scope

- Permanent / quest orders (every N dungeon runs), and their rewards.
- Carrying pastries over days (Fridge upgrade).
- Rebalancing popularity gains now that orders no longer give any.
- Changing yields or the rhythm game's bonus rules.
- Final (non-placeholder) icon art.
