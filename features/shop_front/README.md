# Shop front

Scene ids (`SceneRouter.SCENES`): `shop_front`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## The room

- It is a walkable 2.5D shop room built from `core/world` pieces.
- A big counter carries the shop sign (on its front, under the familiar's place), the sink and the espresso spot (`core/world/WorldSpot`s).
- The counter has one `world/PastryTray` per pastry stack in stock (`world/CounterTrays`).
- A tray shows the recipe icon piled by how many are left, and the exact count.
- A jinxed stack has its own tray under red smoke.
- Nothing in the cafe carries the `InteractionStar`: the prompts within reach say what can be used.
- An invisible wall (`EntranceBlock`) closes the entrance for the witch; guests have no collision and walk through.
- The room also has the entrance, the kitchen door back to `bakery`, the witch, Obi and the `DayHud`.

## Opening the shop (PRD `cafe-and-popularity` FR-12..FR-30)

- The shop is closed until the witch opens it at the sign.
- It opens once a day, after Pastry Time.
- When it cannot open, the sign says why.
- Opening starts today's live session.
- The sign refuses to open without a pastry to sell, also when drinks are unlocked: nobody would come.

## Rules: `CafeSession` (`logic/`, node-free)

### Guests

- It handles the seated guests, the counter's line, and bubbles with patience clocks.
- The number of guests (`guests_total`) is fixed at opening, once the tables have ordered: the smaller of what popularity brings and the pastries on sale
  (`Popularity.guests_with_stock`). Guests who only want a drink count too.
- A jinxed pastry can only be served at a table, so at most one per chair counts. The counter never gets
  more guests than the plain pastries the tables left over.
- The HUD's guest count shows this number.
- The chairs fill first. One guest per chair sits, all at opening, and a freed chair stays free (`table_guests_total`).
- The others buy at the counter (`counter_guests_total`).
- The guest mix is pastry only, drink only or both.
- A seated guest may ask for any pastry in stock and any unlocked drink.
- `open_drink_bubbles` lists the oldest first.

### The counter

- ADR `guests-without-a-chair-buy-at-the-counter-from-the-familiar`.
- The guests join a line (`counter_line`, `COUNTER_QUEUED`) as fast as `Popularity.arrival_interval_for` says.
- The front one is served after `counter_serving_seconds`: `COUNTER_SOLD`, or `COUNTER_UNSOLD` when the witch
  carries the last ones.
- `counter_sellable` leaves out jinxed pastries and those a seated guest asked for.
- `counter_choice` takes the kind with the most left; between equals the cheaper one, then book order.
- A sale pays the walk-in price and moves no popularity.
- `is_last_call`: every seated guest has left. Held items go back, `can_take` is false, and the line is served
  `counter_quick_seconds` apart until the shift ends.

### Two hands

- The witch has two hands (`HANDS`), filled right then left, with pastry or drink in any mix.
- She can pick up a pastry or hold a drink.
- Put back returns one pastry, chosen by tray or the last taken.
- Pour away discards one drink, the last taken first.
- Deliver hands over everything held that the guest asked for, right hand first.
- When nothing fits, the delivery is `DELIVERY_REFUSED`, with no penalty.
- A wrong item can never be served.

### Scoring and the clock

- The table bonus applies to pastries only.
- A drink is correct by its id, or by shots and milk.
- Popularity is lost only by an expired bubble or a hated jinxed pastry.
- The shift clock is `BakerySettings.cafe_shift_seconds` (120).
- The clock runs down inside `advance`, so the game menu and onboarding freeze it.
- At zero comes `TIME_UP`: held items go back and guests leave with no penalty.
- There is no end bonus.
- `advance(delta)` and the commands return events.
- ADR `the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock`.

### `CafeBridge`

- `CafeBridge` (`logic/`) starts today's session from `GameState`.
- It records each event through `DayCycle.record_shop_entry`.

## The scene

- The scene animates the session's events.
- Seated guests (`world/Shopper`) sit at the `world/CafeTable` seats, one `Marker3D` per chair.
- Each seated guest has a `ui/GuestBubble`, with one `BubbleItem` per pastry or drink: an `ItemIcon`, no name, a `PatienceClock`.
- Counter guests line up from the `CounterLineSpot` marker towards the entrance (`counter_line_step`).
- They show a bubble only as they leave: the pastry with a tick, or a greyed one "x0" with a cross.
- Obi hops to the `FamiliarPost` marker on top of the counter's left end at opening, and back to the witch when the shift ends.
- Interact, or click, at a tray takes one pastry into a free hand.
- With both hands full it puts one of that pastry back.
- A pastry's jinxed stack is its own tray, so the player chooses which to serve (PRD `pastry-time-timing-bar` FR-13).
- A hated jinxed pastry sends its guest away unpaid.
- What she carries floats at her right and left, one `ui/HeldItemBadge` per hand, with the wisp when jinxed.
- Serving happens at a table, on the nearer matching chair.
- The HUD's small `ui/ShiftClock` shows the time left beside Close shop, left of the pause button; Obols and popularity stand top left, Open / Closed with the guest counts on one line bottom left.
- Frames and bubbles are kinds of the UI set (`core/ui/UI_SET.md`); clocks, bubble tails, the espresso game's cup, jug, gauges,
  latte art and ghost hand are drawn with `PixelBatch`. Guests, furniture and the bench's blocks are still placeholders.
- Close shop, and the leave-through-the-door confirm (`ShopHud`), end the shift early.
- Every session ends with `ui/SessionEndCard`, whose title says closed, closed early or time's up.
- The card has a row for the tables (a table icon) and one for the counter (the `core/ui/FamiliarIcon`), then the total.

## Espresso (PRD FR-23..FR-27, stages 3 and 4: espresso and cappuccino)

- With the Espresso Machine owned (`BakeryUpgrade.unlocks_espresso_machine`) the machine stands on the counter
  (`EspressoSpot`).
- With a free hand during a session, the machine opens `espresso/EspressoGame`.
- `EspressoGame` is a full-screen `CanvasLayer` overlay with a cup stack, grinder, machine, milk station and trash.
- It also shows the ticket, its guest's patience clock and Done.
- The shop keeps running and the witch stands still while it is open.
- Its opaque backdrop covers the whole screen, so the 3D world is not drawn while it is open (`Viewport.disable_3d`).
  Keep the backdrop opaque, or drop that.
- Its rules are the node-free `espresso/logic/EspressoBrew`: load, place, brew, pour and trash.
- Grind 1 is a single and grind 2 a double, capped there.
- `result()` is matched in the `DrinkMenu` by shots and milk.
- `espresso/EspressoCup` and `espresso/MilkJug` drag themselves with mouse or touch.

## Milk and latte art

- The milk station works only with the Milk Steamer (`BakeryUpgrade.unlocks_milk_steamer`,
  `BakeryModifiers.milk_steamer`); without it, it is a locked shelf.
- Hold the oat milk carton to fill the jug into the target zone (`MilkGauge`); past it the jug spills.
- Steam and stop inside the thermometer band; past it the milk scalds.
- A ruined jug goes in the trash.
- Drag the jug onto the brewed cup.
- Unscored latte art (`LatteArtCanvas`) follows, with Confirm.
- The milk states are `EspressoBrew.Milk`, and the tunables are in `BakerySettings`.

## Onboarding demo and failures

- No text explains the steps.
- The first use plays the wordless onboarding demo `espresso/EspressoTour`.
- A `GhostHand` drives the real bench through the overlay's player API.
- The demo has an espresso part, then a milk part once the Milk Steamer is owned.
- The node-free `espresso/logic/EspressoTourPlan` picks the part by the flags `espresso_tour_seen` / `milk_tour_seen`.
- Skip or Esc ends the demo.
- The whole cafe is frozen while it plays.
- Failures show on the items: a jug overflowing or scorched, a red cross on a drink nobody orders, the trash bin pulsing.

## Drink orders (stage 5, FR-23, FR-26, FR-29)

- At the machine with a free hand, no open drink bubble opens the game with no ticket.
- One open drink bubble opens it on that ticket.
- Several show `ui/TicketRail` to pick one: tickets oldest first, `TraySlot`s numbered 1, 2, ...
- `drink_finished(drink)` puts the drink in a free hand (`CafeSession.hold_item`).
- The drink is not bound to the ticket's guest.
- She serves it at a table like a pastry, at its price with no table bonus.
- A drink with other shots or milk cannot be served.
- A drink nobody wants is poured away at the sink, or at the machine with both hands full.

## Obi's first-time lines

- `ShopOnboarding` parts, played by the `GuidedTour`: opening, serving, the counter (`shop_counter_tour`), sleep.
- The counter's line plays once, when the first guest stands at the counter and Obi's post is on screen. On day 1 there
  are as many chairs as guests, so it usually comes on a later day.

## Touch and test API

- On touch the interact button names the action: open shop, take, put back, serve, espresso, pour away or kitchen.
- The test API is `open_shop`, `step_session`, `pick_up`, `put_back`, `pour_away`, `use_tray`, `get_trays` /
  `tray_of`, `held_item_names`, `shift_clock_text`, `deliver_at`, `open_espresso`, `pick_ticket`,
  `close_ticket_rail`, `close_shop`, `counter_line`, `get_familiar` and `go_to_kitchen`.
- The overlay adds `EspressoGame.ticket_drink_id` and `ticket_patience`.
- `tools/cafe/cafe_probe.gd` takes screenshots.
