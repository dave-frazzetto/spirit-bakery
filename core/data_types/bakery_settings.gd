class_name BakerySettings
extends Resource
## Every tunable of the cafe, the shop-wide popularity and the espresso mini game (PRD cafe-and-popularity FR-3,
## ADR bakerysettings-replaces-shopconfig). Edit `data/bakery/bakery_settings.tres`; read it through
## [method DayCycle.bakery_settings]. Rules over these numbers live in [Popularity] (core/day).

@export_group("Guests")
## Spirit names drawn for the cafe guests ("Guest" when empty).
@export var guest_names: Array[String] = []
## Placeholder portrait colours drawn for the cafe guests (white when empty).
@export var guest_colors: Array[Color] = []

@export_group("Popularity")
## Popularity of a new game.
@export_range(0, 100) var popularity_start: int = 10
## Lowest popularity: changes clamp here.
@export_range(0, 100) var popularity_min: int = 0
## Highest popularity: changes clamp here.
@export_range(0, 100) var popularity_max: int = 100
## Popularity gained by a correct serve.
@export_range(0, 50) var serve_win_popularity: int = 4
## An expired bubble or a hated jinxed pastry loses serve_win_popularity times this (rounded).
@export_range(0.0, 2.0, 0.05) var serve_fail_factor: float = 0.5

@export_group("Cafe session")
## Seconds the shop stays open once the witch opens it (the shift clock, ADR
## the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock): at zero the shop closes, guests still in leave with no
## penalty. The clock runs only while the session does (the game menu and the onboarding freeze it). 0: no clock.
@export_range(0.0, 900.0, 5.0) var cafe_shift_seconds: float = 120.0
## A pastry delivered at a table pays its walk-in price times (1 + this), rounded down.
@export_range(0.0, 3.0, 0.05) var table_service_money_bonus: float = 0.5
## A jinxed pastry served to a guest who asked for that pastry (PRD pastry-time-timing-bar): the chance the guest hates
## it (leaves it unpaid, the bubble fails, popularity drops like an expired bubble). Otherwise the guest loves it.
@export_range(0.0, 1.0, 0.05) var jinx_hate_chance: float = 0.7
## A loved jinxed pastry pays its walk-in price times this (no table bonus).
@export_range(0.0, 10.0, 0.25) var jinx_love_price_multiplier: float = 2.0
## Seconds a guest's pastry bubble waits before it fails.
@export_range(1.0, 600.0, 1.0) var pastry_patience_seconds: float = 60.0
## Seconds a guest's drink bubble waits before it fails.
@export_range(1.0, 600.0, 1.0) var drink_patience_seconds: float = 75.0
## Longest walk to a chair: a guest sits down (and its patience clocks start) after this many seconds even if the
## scene has not reported it at the chair yet.
@export_range(0.5, 30.0, 0.5) var guest_walk_max_seconds: float = 8.0
## Seconds a served guest eats before leaving the chair.
@export_range(0.0, 60.0, 0.5) var eating_seconds: float = 4.0
## Guests per session at popularity 0 (the count rises linearly up to the max at popularity 100). Never more than the
## pastries on sale come.
@export_range(0, 100) var customers_per_session_base: int = 8
## Guests per session at popularity 100.
@export_range(0, 100) var customers_per_session_max: int = 16
## Seconds between two counter guests at popularity 0 (the seated ones all come when the shop opens).
@export_range(0.1, 120.0, 0.1) var arrival_interval_seconds_low: float = 14.0
## Seconds between two counter guests at popularity 100.
@export_range(0.1, 120.0, 0.1) var arrival_interval_seconds_high: float = 6.0
## Seconds the familiar takes for one counter guest (from the moment it is first in line). Keep guests x this well
## under the shift clock: 12 guests x 6 s is 72 s.
@export_range(0.0, 60.0, 0.5) var counter_serving_seconds: float = 6.0
## Once the last seated guest has left: seconds between two counter guests, coming and served.
@export_range(0.0, 20.0, 0.1) var counter_quick_seconds: float = 1.0

@export_group("Guest mix")
## Relative weight of a guest asking for a pastry only.
@export_range(0, 100) var guest_mix_pastry_only: int = 45
## Relative weight of a guest asking for a drink only.
@export_range(0, 100) var guest_mix_drink_only: int = 25
## Relative weight of a guest asking for a pastry and a drink.
@export_range(0, 100) var guest_mix_both: int = 30

@export_group("Espresso (placeholders)")
## Lowest fill of the milk jug (0 empty, 1 full) inside the target zone.
@export_range(0.0, 1.0, 0.01) var milk_fill_target_min: float = 0.6
## Highest fill of the milk jug inside the target zone.
@export_range(0.0, 1.0, 0.01) var milk_fill_target_max: float = 0.8
## Share of the jug the oat milk fills per second while the carton pours; above the target zone it spills (redo).
@export_range(0.01, 2.0, 0.01) var milk_fill_per_second: float = 0.25
## Temperature (Celsius) of fresh milk in the jug, where the thermometer starts.
@export_range(0.0, 100.0, 0.5) var milk_start_celsius: float = 5.0
## Lowest steamed milk temperature (Celsius) inside the target range.
@export_range(0.0, 100.0, 0.5) var steam_target_min_celsius: float = 60.0
## Highest steamed milk temperature (Celsius) inside the target range; above it the milk must be redone.
@export_range(0.0, 100.0, 0.5) var steam_target_max_celsius: float = 70.0
## Degrees the thermometer rises per second while steaming.
@export_range(0.1, 100.0, 0.1) var steam_rise_per_second: float = 8.0
## Seconds the espresso pour takes once brewing starts.
@export_range(0.1, 30.0, 0.1) var brew_pour_seconds: float = 3.0

@export_group("Bake plan")
## Recipe slots of tonight's bake plan before upgrades (PRD bake-plan-slots; the Second Oven adds one).
@export_range(1, 8) var plan_slots: int = 3

@export_group("Spell book tabs")
## First day the Familiars tab can be revealed (one tab or tour a day, see BookTabs).
@export_range(1, 99) var familiars_tab_day: int = 2
## First day the Upgrades tab can be revealed (after Familiars).
@export_range(1, 99) var upgrades_tab_day: int = 3
## First day the Hexes tab can be revealed (after Upgrades).
@export_range(1, 99) var hexes_tab_day: int = 4

@export_group("Go to sleep")
## Seconds without input, once the day is spent (expedition used, cauldron cold, shop done or nothing to sell), before
## the Go to sleep moon lights its ring (SleepHint; placeholder, tune in play).
@export_range(1.0, 300.0, 1.0) var sleep_hint_idle_seconds: float = 20.0
