# Shop front

Scene ids (`SceneRouter.SCENES`): `shop_front`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## The room

- Walkable 2.5D shop room built from `core/world` pieces:
  - a big counter with the shop sign,
  - the sink and the espresso spot (`core/world/WorldSpot`s) and one `world/PastryTray` per pastry stack in stock
    (`world/CounterTrays`: the recipe icon piled by how many are left, the exact count; a jinxed stack its own tray
    under red smoke), entrance,
  - kitchen door back to `bakery`, witch and Obi, `DayHud`
- PRD `cafe-and-popularity` FR-12..FR-30: closed until the witch opens it at the sign (once a day after Pastry Time;
  otherwise the sign says why), which starts today's live session.

## Rules: `CafeSession`

- Rules: the node-free `CafeSession`:
  - `logic/`: guest arrivals, FIFO seat queue, chairs, bubbles with patience clocks (guest mix pastry only / drink
    only / both; any pastry in stock, any unlocked drink)
  - the sign refuses to open with nothing to sell,
  - two hands (`HANDS`, right then left, pastry or drink in any mix): pick up / hold a drink / put back (one, by tray
    or last taken) / pour away (one drink, last taken first) / deliver (everything held that the guest asked for,
    right hand first; nothing fits: `DELIVERY_REFUSED`, no penalty; a wrong item can never be served),
  - table bonus (pastries only), drink correctness by id or shots + milk, `open_drink_bubbles` oldest first,
    popularity (lost only by an expired bubble or a hated jinxed pastry),
  - the shift clock (`BakerySettings.cafe_shift_seconds`, 120, run down inside `advance` so the game menu and
    onboarding freeze it; at zero `TIME_UP`: held items back, guests leave with no penalty), no end bonus
  - ADR `the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock`
  - `advance(delta)` and commands return events
- `CafeBridge` (`logic/`: starts today's session from `GameState`, records each event through
  `DayCycle.record_shop_entry`).

## The scene

- The scene animates the events: guests (`world/Shopper`) stand in a seat queue inside the entrance and sit at the
  `world/CafeTable` seats (one `Marker3D` per chair), each with a `ui/GuestBubble` (one `BubbleItem` per pastry or
  drink: an `ItemIcon`, no name, `PatienceClock`)
- interact (or a click) at a tray takes one pastry into a free hand (a pastry's jinxed stack is its own tray, so the
  player chooses which to serve, PRD `pastry-time-timing-bar` FR-13; a hated jinxed pastry sends its guest away
  unpaid), with both hands full it puts one of that pastry back
- what she carries floats at her right and left (one `ui/HeldItemBadge` per hand, with the wisp when jinxed), serving
  happens at a table (nearer matching chair)
- the HUD's small `ui/ShiftClock` shows the time left under Close shop
- Close shop and the leave-through-the-door confirm (`ShopHud`) end it early
- every session ends with `ui/SessionEndCard` (its title says closed, closed early or time's up).

## Espresso

- Espresso (PRD FR-23..FR-27, stages 3 and 4: espresso and cappuccino): with the Espresso Machine owned
  (`BakeryUpgrade.unlocks_espresso_machine`) the machine stands on the counter (`EspressoSpot`)
- with a free hand during a session it opens `espresso/EspressoGame`,
- a full-screen `CanvasLayer` overlay (cup stack, grinder, machine, milk station, trash, the ticket and its guest's
  patience clock, Done; the shop keeps running, the witch stands still) over the node-free
  `espresso/logic/EspressoBrew` (grind 1 = single, 2 = double, capped; load, place, brew, pour, trash; `result()`
  matched in the `DrinkMenu` by shots and milk)

## Milk and latte art

- the milk station works only with the Milk Steamer (`BakeryUpgrade.unlocks_milk_steamer`,
  `BakeryModifiers.milk_steamer`; otherwise a locked shelf): hold the oat milk carton to fill the jug into the target
  zone (`MilkGauge`, past it spills),
- steam and stop inside the thermometer band (past it scalds), a ruined jug goes in the trash, drag the jug onto the
  brewed cup, then unscored latte art (`LatteArtCanvas`) with Confirm (`EspressoBrew.Milk` states, tunables in
  `BakerySettings`)

## Onboarding demo

- no text explains the steps: the first use plays the wordless onboarding demo `espresso/EspressoTour`:
  - a `GhostHand` drives the real bench through the overlay's player API
  - espresso part, then the milk part once the Milk Steamer is owned
  - flags `espresso_tour_seen` / `milk_tour_seen` picked by the node-free `espresso/logic/EspressoTourPlan`
  - Skip or Esc
  - the whole cafe is frozen while it plays
- and failures show on the items (jug overflowing or scorched, a red cross on a drink nobody orders, the trash bin
  pulsing)
- `espresso/EspressoCup` and `espresso/MilkJug` drag themselves with mouse or touch

## Drink orders

- Drink orders (stage 5, FR-23, FR-26, FR-29): at the machine with a free hand, no open drink bubble opens the game
  with no ticket, one opens it on that ticket, several show `ui/TicketRail` (tickets oldest first, `TraySlot`s
  numbered 1, 2, ...) to pick one
- `drink_finished(drink)` puts the drink in a free hand (`CafeSession.hold_item`), not bound to the ticket's guest
- she serves it at a table like a pastry (its price, no table bonus; a drink with other shots or milk cannot be
  served)
- a drink nobody wants is poured away at the sink (or the machine with both hands full).

## Touch and test API

- Touch: the interact button names the action (open shop, take, put back, serve, espresso, pour away, kitchen).
- Test API: `open_shop`, `step_session`, `pick_up`, `put_back`, `pour_away`, `use_tray`, `get_trays` / `tray_of`,
  `held_item_names`, `shift_clock_text`, `deliver_at`, `open_espresso`, `pick_ticket`, `close_ticket_rail`,
  `close_shop`, `go_to_kitchen` (and `EspressoGame.ticket_drink_id` / `ticket_patience`)
- screenshots `tools/cafe/cafe_probe.gd`
