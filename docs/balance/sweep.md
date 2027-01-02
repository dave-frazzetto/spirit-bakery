# Bot playthroughs and screenshot sweep (final balance, part 3)

> 2027-01-02: measured before monsters dropped their own ingredients and Substance stopped being an item; not re-run.
> Monster, encounter and recipe names and prices below are the old ones.

> Run with the timing bar, since replaced by the two gauge bake (PRD `pastry-time-heat-and-stir`): the Pastry Time
> rows below describe the old screen.

Everything the 2026-12-24 batch changed, walked by bots and photographed after the combat retune (`combat.md`) and
the economy retune (`economy.md`, commit `ba56799`). Cards and enemies are not touched here. Godot ran headless or in
the invisible web build only (`tools/web_shots/`).

## 1. Tests and bot playthroughs

| Run | Command | Result |
| --- | --- | --- |
| Full suite (on `ba56799`, before the changes below) | `tests/run_tests.sh full` | 1220/1220 passing, 146 scripts, 629 s (includes `test_full_loop_win`, `test_full_loop_loss`, `test_no_soft_lock` 8 seeds, `test_room_layouts`, `test_bakery_flow`, `test_economy_sim`) |
| Fast suite (after the changes below) | `tests/run_tests.sh` | 1021/1021 passing |
| Cauldron tests (after the touch wording fix) | `tests/run_tests.sh -gselect=cauldron` | 23/23 passing |
| No soft lock, 40 more seeds, base health | `SOFT_LOCK_SEEDS=9-18`, `19-28`, `29-48 tests/run_tests.sh -gselect=test_no_soft_lock` (3 parallel processes) | 40/40 seeds back in the bakery, 169 real fights, 41-102 s per process; runs end on a lost fight or the 5% abandon, rooms 1-5 (the base deck at day-1 health) |
| No soft lock, deep runs | `SOFT_LOCK_SEEDS=1-20 SOFT_LOCK_MAX_HP=999 tests/run_tests.sh -gselect=test_no_soft_lock` | 20/20 back in the bakery, 230 real fights, 125 enemies spawned mid-fight (Brood Sac splits, Abyss Devourer spawns), 13 Abyss Devourer fights (12 won, the pentagram each time), 218 s |
| More deep runs | `SOFT_LOCK_SEEDS=1-10 SOFT_LOCK_MAX_HP=400`, `11-30` and `31-50` with `999` | 50/50 back in the bakery, 618 fights, 31 Abyss Devourer fights; the end reason trace (`seeds 4-12`): pentagram, abandoned, or a lost fight at 0 HP |
| Spawning fights in the dungeon overlay (new) | `tests/run_tests.sh -gselect=test_spawn_fights` | 12/12 fights end: Brood Sac x2 + Hex Moth (4 mites spawned every time, the living cap) and the Abyss Devourer (1-8 spawns), bot and random legal actions, depth staging with the camera re-framing; won fights hand the room back after the rewards, 22 s |
| Four days through every scene (new) | `tests/run_tests.sh -gselect=test_multi_day_playthrough` | passes in 42 s, onboarding left on (see below) |
| Fight fit report | `$GODOT --headless --path . -s tests/support/run_fight_fit_report.gd -- <seed>` for seeds 1, 2, 3 | 80 / 58 / 71 groups; DEPTH 61 / 41 / 48 from the south, ROW 0, NONE 18 / 16 / 22; no "does not fit at 80 m" warning |
| Onboarding report | `$GODOT --headless --path . res://tools/onboarding/report.tscn` | 26 mechanics, every one taught except `aim` (by design: no onboarding); see section 3 |

The Abyss Devourer rows are a record of those runs. Since then it lost its two Ember Mites and its Brood action: it spawns
nothing, and `test_spawn_fights` plays only the Brood Sac fight.

### The four-day playthrough (`tests/integration/test_multi_day_playthrough.gd`)

New Game -> prologue -> intro -> bakery, then every day: morning purchases at the real prices (stars first, then any
upgrade on sale), the door, a dungeon run walked to the pentagram (fights forced won: flow, not balance), the spell
book (recipe appearances, tab reveals and Obi's recipe tour clicked away), the plan filled with the dearest recipes the
pantry allows, Pastry Time, results (day 1 through the first pastry storyboard), the shop front (open at the sign, serve
from the trays with two hands, jinxed stacks too, until the session ends; day 4 leaves mid-session through the kitchen
door), Obi's sleep line, the moon. One run's log:

| Day | Bought | Tabs after the book opened | Planned / baked | Pastry Time | Shop | Obols morning -> night | Popularity |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | nothing | recipes | 7 / 11 | all Perfect | 6 served, ended naturally | 0 -> 89 | 28 |
| 2 | 3 stars | recipes, familiars | 9 / 9 | all Jinxed | 9 served, ended naturally | 17 -> 75 | 30 |
| 3 | 2 stars | + upgrades | 22 / 22 | fast forwarded (all normal) | 9 served, ended naturally | 7 -> 90 | 57 |
| 4 | 2 stars | + hexes | 8 / 8 | all Normal | left mid-session (CLOSED) | 6 -> 6 | 57 |

The hauls are a whole map path with every spot harvested and every fight won, far above a real run, so these
numbers say nothing about the economy (that is `economy.md`). The tabs appear on their days, one onboarding a day.

### Bugs and soft locks found

No soft lock in any run. Fixed:

1. **The dungeon cauldron said "Click a card" in touch mode** (`features/dungeon/perks/cauldron.gd`): it now says
   "Tap" there (project rule: text naming a click has touch wording).
2. **`tools/cafe/cafe_probe.gd` no longer showed the clock's last seconds**: with the retuned guest numbers every
   guest is served or gone long before the clock ends, so the session ended on its own (NATURAL) and shot 4 showed the
   end card. The probe now asks for 40 guests through `DayCycle.bakery_settings_override`.
3. **`test_no_soft_lock`** takes `SOFT_LOCK_SEEDS=<first>-<last>` and `SOFT_LOCK_MAX_HP=<n>` from the environment
   (defaults unchanged: seeds 1-8, the day-1 health) and prints a per-seed trace (rooms, last node, fights, enemies
   spawned, the boss fight, how the run ended), so the deep rooms and the boss can be swept on demand.

Seen, not changed:

- **"Fight camera: the group does not fit at the farthest distance (80.0 m)"** shows 11 times in the headless full
  suite (flat-row fights in the playthroughs). Headless Godot's window is 64x64, so the visible rect is 1920x1920
  (aspect 1, checked with a one-line script), far narrower than any real screen. The web build at 1920x1080,
  2400x1080, 1440x1080 and 900x420 logged no such warning, and the fit report (which sets 1920x1080) has none. A test
  artefact, not a game bug.
- The popularity "-N" float under the DayHud drifts over the shop's Close shop button for its 1.2 s while a session
  runs (`cafe_1920x1080_4_clock_last_seconds`); still readable, left as is.
- In a few depth fights a cosmetic prop stands beside the party (e.g. a Stone lantern next to the witch in
  `fight4_1440x1080`); it hides no actor, so `FightOcclusion` rightly keeps it.
- In the 900x420 touch shots (a phone-sized page at 1 pixel per point, pessimistic: phones draw at 2) the small UI
  text is tiny; that is the game's general scaling, not this batch.

## 2. Screenshot sweep

Built once with `tools/web_shots/build.sh . <out>` and shot with
`node tools/web_shots/run.mjs <out> <probe> <prefix> <WxH> [?touch=1]` at 1920x1080, 2400x1080, 1440x1080 and
900x420 with `?touch=1`. Probes: the existing `tools/bakery/plan_screen_probe.gd`, `tools/pastry/pastry_time_probe.gd`,
`tools/cafe/cafe_probe.gd`, `tools/cafe/sleep_hint_probe.gd`, and new ones in `tools/web_shots/sweep/`:
`fight4_probe.gd` (Stone Husk, Shell Beetle, Hex Moth, Lantern Wisp in depth), `fight_probe.gd` (Brood Sac + Shell
Beetle + Hex Moth: start, after the split mid-turn, after a death), `moonlight_probe.gd` (locked room, breaking spender
and breaking card previews, after the break), `reveal_probe.gd` (ingredient discovery), `cauldron_probe.gd` (greyed
partners with the reason, no valid pair). Every image was looked at.

All 148 images are on the `pr-screenshots` branch under `pr-215/` as JPEG:
`https://github.com/dave-frazzetto/spirit-bakery/blob/pr-screenshots/pr-215/<file>.jpg?raw=true`, where `<file>` is
`<probe>_<shape>_<shot>` with `<shape>` one of `1920x1080`, `2400x1080`, `1440x1080`, `touch`:

| Probe | Shots (each at the four shapes) | What to look at |
| --- | --- | --- |
| `fight4` | `fight4_0_start` | four enemies in two rows, intents and badges, the camera fits them |
| `spawn` | `spawn_0_start`, `spawn_1_after_split`, `spawn_2_after_death` | the sac splits into mites mid-turn and the camera re-frames at once; a death re-frames again |
| `moon` | `before_break`, `drag_breaking_spender`, `drag_breaking_card`, `after_break` | 7 free + 3 locked, the hatched slice and "3 -> 0" while a break is held, free Moonlight kept after the break |
| `plan` | `a_open`, `b_planned_hover_cake`, `c_hover_tart`, `d_second_oven`, `e_cold` | slots with counts, the pantry strip lighting the short ingredients red, the fourth slot, the cold cauldron |
| `pastry` | `0_title`, `1_bun_bar`, `1_bun_pop`, `2_tart_bar`, `2_tart_pop`, `3_cake_bar`, `3_cake_pop`, `4_results` | one hand-made bar per recipe, Perfect / Good / Jinxed pops, results with the wisp |
| `cafe` | `0_trays_closed`, `1_tour_bubble`, `2_tour_clock`, `3_two_hands`, `4_clock_last_seconds`, `5_time_up_card` | trays (a jinxed one), both hands full, the corner clock, the serve tour's clock line, the end card |
| `sleep` | `0_first_end_card`, `1_first_sleep_line`, `2_bakery_spent_not_idle_yet`, `3_bakery_idle_ring`, `4_shop_idle_ring` | Obi's one sleep line after the first session ("Tap the moon" on touch), then only the quiet ring |
| `reveal` | `reveal_0_room`, `reveal_1_silhouette`, `reveal_2_lit` | "New ingredient discovered", the black silhouette, then lit with its name |
| `cauldron` | `greyed`, `no_pair` | "Needs a different type" on hover / long press, "No two single-colour cards of different colours to brew" |

The `cafe_*` and `cauldron_touch_*` images were re-shot after fixes 1 and 2 (a rebuilt web build): the clock at 0:12
with guests still coming, then "Time's up! The shop is closed", and "Tap a card" in touch mode.

## 3. Onboarding against the tuned numbers

`$GODOT --headless --path . res://tools/onboarding/report.tscn` lists every onboarding by mechanic. Every line that
names a number was read against the data after both retunes:

| Onboarding | Number it names | Data now | OK |
| --- | --- | --- | --- |
| `obi_moonlight_meter.dtl`, keyword glossary "Moonlight", meter tooltip | +1 per resolution, room for 10 | `combat_settings.tres` `moonlight_cap = 10`; the gain is a rule | yes |
| `obi_first_sequence.dtl`, catalogue `sequences` | the next card costs exactly 1 more | the +1 chain rule (combat_settings) | yes |
| Mana pool hint "Drop a card here: +%d mana", catalogue `sacrifice` | 1 mana per sacrifice | formatted from `CombatSettings.sacrifice_mana` (1) | yes |
| Glossary "Wildcard" ("the next card must cost 1"), "Moon-phase" ("pay N") | rule text, N from the card | unchanged rules | yes |
| Catalogue `obi_level_offers` | 3-card offers | `RewardPool.offer_size` 3 (`reward_pool.tres` keeps the default) | yes |
| `obi_pastry_time*.dtl` | none (gold earns, red jinxes) | Good +25% / Perfect +50% are printed by the results screen from `PastryTimeSettings` | yes |
| Shop tours (`shop_open_tour`, `shop_serve_tour`), `sleep_tour` | none ("two hands", "the shop's clock") | `CafeSession.HANDS = 2`, `cafe_shift_seconds` 120 | yes |
| Night shift tour (`tour_steps.tres`) | none ("tonight's slots") | `plan_slots` | yes |
| Book tab reveals | days 2 / 3 / 4 | `BakerySettings`; the playthrough saw Familiars on day 2, Upgrades on day 3, Hexes on day 4 | yes |

The economy retune changed prices, star costs, Substance drops and guest numbers; no onboarding line names any of
them, so nothing needed rewriting.
