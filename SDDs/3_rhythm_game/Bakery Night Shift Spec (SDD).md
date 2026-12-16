# Spirit Bakery: Bakery Night Shift (Spec-Driven Development Slice)

Status: Slot system, shift limit and spoilage are defined (section 11). Rhythm game mechanics, song pipeline, pause behavior and yield rounding are defined (sections 12 and 13). The results screen and the first-time tutorial are defined (sections 14 and 15). Edge cases and testing are defined (sections 16 and 17). All planned detail passes are done. A debug test scene is out of scope.



IMPORTA NOTE: when in this document it refers to a midi file provided by me, the location of the midi file is at /Users/davide/Documents/repos/spirit-bakery/SDDs/3_rhythm_game/spirit_theme_pastry.MID
## 1. Purpose

This slice upgrades the bakery from "pick a recipe and craft instantly" into a night shift loop. The player has a limited number of time slots each night and must choose which recipe batches to bake. Pressing Pastry Time then starts one standard rhythm game, and the player's overall grade increases the yield of everything baked that night.

Two objectives:

1. **Night slots**: baking consumes time slots from a fixed nightly budget, forcing meaningful choices about what to bake.
2. **Rhythm mini game**: after planning the shift, the player plays one simple standard rhythm game. The overall grade gives bonus pastries on top of the base yield of every batch.

## 2. Scope

In scope:

- A shift planning step in the bakery scene (choose recipes against a slot budget).
- One standard rhythm mini game per shift that decides the yield bonus.
- Yield calculation with grade bonuses.
- Results screen and delivery of pastries into the existing bakery inventory.
- Data-driven recipes, slot costs and the rhythm game song so designers can edit them without code.

Out of scope for this slice (later):

- Selling, gold, customers or any use for baked goods.
- Multiple difficulty modes, unlockable songs, a custom chart editor, any use for the compost bin, or a debug test scene for this slice (designers tune through the data files instead).
- Real 2.5D kitchen (the bakery stays a flat 2D scene).
- Final art and final music (placeholders are fine).

## 3. Player Experience Summary

1. The player returns from the dungeon to the bakery.
2. They click the working table to start a night shift.
3. They see a planning screen with a night of 8 slots (the eight hours of sleep) and their recipes, each showing its slot cost, ingredients required and base yield.
4. They fill the night by adding recipe batches (the same recipe can be added more than once) until slots or ingredients run out, then press Pastry Time.
5. One standard rhythm mini game plays on a simple song, the same whatever was planned. The player presses buttons in time with the notes.
6. A baking meter fills as the player hits notes. Its final level gives the shift one overall grade (Miss, Good, Perfect), and every batch yields its base amount plus a bonus depending on that grade.
7. A results screen summarizes what was baked and the bonus earned. Pastries are added to the bakery inventory. Any ingredients left over spoil and go to the compost bin, and the player must return to the dungeon before the next shift.

## 4. Feature A: Night Slots (High Level)

- Each night has a fixed slot budget, proposed default of 8 slots.
- Every recipe has a slot cost of at least 2 slots (placeholder values set by the implementing agent, see 11.8c). Simple recipes are cheaper, exotic ones take longer.
- The player cannot exceed the budget. Unused slots are allowed but wasted.
- Ingredients are reserved while planning and consumed when the shift finishes (see section 16).
- A recipe can be added more than once if slots and ingredients allow.
- The slot budget lives in data so it can be tuned or later upgraded.

Decided in the detail pass (see section 11):

- The same recipe can be baked multiple times in one night.
- One shift per dungeon trip, enforced by ingredient spoilage.
- Closing the planning screen discards the plan and spends nothing.
- Slot cost is fixed per batch and does not scale with items produced.

## 5. Feature B: Rhythm Mini Game (High Level)

- A simple, forgiving rhythm game: notes travel along a track and the player presses a button (or one of a few buttons) as they reach a hit line.
- One standard song and chart per shift, independent of the recipes planned. Slot cost does not change its length.
- Each note is simply a hit or a miss, judged against a fairly generous timing window. Hits fill a baking meter and misses lower it slightly.
- The shift's single overall grade comes from the baking meter's final level at the end of the song and applies to every batch.
- Visuals and audio are placeholders for the prototype, with charts defined as data.

Open questions for the detail pass:

- Number of lanes and input keys (single button vs multiple lanes, keyboard vs controller).
- Which song the standard rhythm game uses, and whether more songs come later.
- How hits and misses move the baking meter and set the final grade (decided, see section 12).
- Timing windows, latency calibration, and what happens on pause or focus loss.
- How charts are authored (hand-written data, beat map from BPM, or editor tool).

## 6. Yield and Bonus Rules (Proposed Defaults)

Every recipe has a base yield. The shift's single overall grade applies the same multiplier to every batch:

- Miss or failed: base yield only (100%).
- Good (baking meter ends between 50% and 70%): base yield plus 15% extra.
- Perfect (baking meter ends between 70% and 100%): base yield plus 30% extra. Below 50% is a Miss with no bonus. All thresholds and percentages are tunable data (see section 12).

Rounding rule: the bonus for each batch is rounded to the nearest whole pastry, with a minimum of 1 extra pastry per batch whenever the grade is Good or Perfect, so the bonus is always felt even on small batches. With a Miss grade there is no bonus. The player never ends up with less than the base yield, so the mini game is a bonus and not a punishment.

## 7. Integration With Existing Systems

- **Bakery scene**: the working table now opens the shift planning screen instead of the instant craft UI. The inventory button and the Abyss door stay as they are.
- **Ingredients and recipes**: existing recipe resources gain new fields for slot cost and base yield. Recipes carry no rhythm settings.
- **Inventory**: baked goods still go into the bakery inventory as counts and never spoil. Leftover ingredients spoil after each shift and go to a view-only compost bin.
- **Game flow**: one shift happens in the bakery between dungeon runs. Spoilage forces the player back to the dungeon before the next shift (see 11.8b).
- **Architecture**: follows the existing feature-based folders and module boundaries (GameState, SceneRouter, EventBus). The rhythm game is its own feature module inside the bakery area.
- **Dialogue**: Obi may introduce the night shift once, using the existing Dialogic setup.

## 8. Data-Driven Design (High Level)

- Recipes as designer-editable resources with ingredient list, slot cost (at least 2) and base yield.
- A night configuration resource holding the slot budget.
- One chart/song resource for the standard rhythm game, holding audio, BPM, offset and note timings.
- Yield bonus percentages and timing windows in one balance resource, not hard-coded.

## 9. Acceptance Criteria (High Level)

- The player can open a night shift, see 8 slots, and add recipe batches within the budget.
- Recipes that do not fit the remaining slots or lack ingredients are clearly disabled.
- Pressing Pastry Time starts one standard rhythm mini game for the whole shift.
- The overall grade, read from the final baking meter level, gives base yield on a Miss, +15% on Good, or +30% on Perfect, on every batch.
- Ingredients are consumed when the shift finishes, leftovers spoil into the compost bin, and pastries are added to the inventory correctly.
- All numbers (slots, yields, bonuses, timing windows) can be changed in data without code edits.

## 10. Detail Passes Planned

We will go through these one at a time:

1. Slot system rules and planning UI (done, section 11).
2. Recipe data changes (slot cost done in 11.8c; base yield and ingredients still to detail).
3. Rhythm game mechanics: input, calibration, timing windows, grading (done, section 12; the song itself still to detail).
4. Chart and song data format and authoring.
5. Yield calculation, rounding and results screen (done, sections 6 and 14).
6. First-time tutorial (done, section 15) and any remaining flow integration with the dungeon loop (shift limit and spoilage done in 11.8b).
7. Edge cases and unit tests (done, sections 16 and 17). A debug test scene is deliberately left out of the prototype.

## 11. Detail: Slot System and Planning UI

The working table opens one screen that holds the recipe list, the shift plan box and a cake-slice clock showing the eight night slots. The player plans by adding recipe batches until slots or ingredients run out, then presses Pastry Time.

### 11.1 Decisions Made

- The same recipe can be added more than once in a night. Each batch takes its own slots and its own ingredients.
- A recipe that does not fit in the remaining slots is greyed out in the list and cannot be added. A small shake on a blocked drag is an optional extra, not required.
- Ingredients are reserved while planning. The ingredient counts shown in the UI always reflect what is left after the current plan, so the player cannot over-plan.
- Removing a batch from the plan returns its slots and its reserved ingredients immediately.
- The big clock uses one single highlight color for all used slots. Different recipes are not color coded on the big clock.
- Each recipe shows its own mini clock icon with its slot cost highlighted, so the cost is readable at a glance in both the recipe list and the plan box.

### 11.2 Screen Layout

The screen opens when the player clicks the working table, replacing the old craft UI. It has three areas:

1. **Recipe list**: every known recipe with its name, required ingredients, base yield and a mini clock showing its slot cost.
2. **Shift plan box**: the batches chosen for tonight, one line per batch, each with the recipe name, its mini clock and a remove button (X or trash bin icon).
3. **Night clock**: a round clock divided into eight equal slices like cake slices, one per night slot. It sits next to the plan box.

The Pastry Time button sits below the plan box. A close button returns to the bakery without starting a shift.

### 11.3 The Night Clock

- Eight slices, one for each of the eight slots, drawn in a neutral base color when empty.
- Used slots are filled with one highlight color. Free slots stay in the base color.
- Slices fill in order, starting from the first slice and going clockwise, as batches are added. Slices un-fill from the end as batches are removed.
- The same clock graphic is reused as the small mini clock on each recipe, where the highlighted slices equal that recipe's slot cost.
- A small label near the clock shows used and total slots, for example 5 / 8.

### 11.4 Interactions

| Action | Result |
| --- | --- |
| Double click a recipe in the list | Adds one batch to the plan, if it fits |
| Drag a recipe from the list into the plan box | Adds one batch to the plan, if it fits |
| Click the X or trash button on a plan line | Removes that batch |
| Drag a batch line out of the plan box | Removes that batch |
| Press Pastry Time | Locks the plan and starts the pastry time scene |

A drop or double click on a recipe that does not fit does nothing. The recipe is already greyed out in the list, so no extra message is required.

### 11.5 Slot and Ingredient Rules

- A night has 8 slots by default, read from data, never hard-coded.
- A batch can be added only if its slot cost is less than or equal to the remaining slots AND every required ingredient is still available after all current reservations.
- Greyed out means the recipe fails either check. Hovering a greyed recipe can show which check failed (not enough slots, or missing ingredients).
- Ingredients are reserved during planning and while the shift runs. They are permanently consumed only when the shift finishes and the results screen opens (see section 16).
- Closing the screen without pressing Pastry Time discards the plan. Nothing is consumed and no slots are spent.
- Unused slots at the moment of pressing Pastry Time are simply lost for that night.
- Pastry Time is disabled while the plan is empty.

### 11.6 Pastry Time Transition

Pressing Pastry Time opens a new scene. It starts with a big, flashy, bouncy and glowing "Pastry Time!" title with a hot, stirring cauldron next to it, fully stylized. When the intro animation ends, the rhythm game starts. The rhythm game itself is defined in a later section.

### 11.7 Data and Implementation Notes

- Night configuration resource: total slots (default 8).
- Recipe resource gains a slot cost field (integer, 2 or more).
- A planning state object holds the list of batches and exposes remaining slots and remaining ingredients. The UI only reads from it and sends add or remove requests, so double click, drag and X button all share one code path.
- The clock is one reusable UI component that takes a total slot count and a used slot count, used both for the big clock and the mini clocks.
- The plan is passed to the pastry time scene through GameState, with its ingredients still reserved. They are consumed only when the shift finishes.

### 11.8 Acceptance Criteria

- Clicking the working table opens the planning screen with an empty plan and an empty eight-slice clock.
- Double clicking a recipe adds a batch, fills the matching number of slices and lowers the shown ingredient counts.
- Dragging a recipe into the plan box does the same as double clicking.
- Pressing X or dragging a batch out removes it and restores slices and ingredient counts.
- Adding the same recipe twice works and doubles its slot and ingredient use.
- A recipe that does not fit is greyed out and cannot be added by any method.
- Pastry Time is disabled with an empty plan and, when pressed, locks the plan and opens the pastry time scene. Ingredients are consumed when the shift finishes.
- Closing the screen without pressing Pastry Time leaves slots and ingredients untouched.

### 11.8b Shift Limit and Ingredient Spoilage

The player gets one night shift per dungeon trip, and spoilage is what enforces it: at the end of each shift, every ingredient left in the inventory spoils and moves to the compost bin. The player must go back to the dungeon to get fresh ingredients before baking again.

- **One shift per trip**: after a shift ends, the working table cannot start another shift until the player has completed a dungeon run (win or defeat, per the existing defeat rule that returns the player to the bakery).
- **Spoilage trigger**: when the shift ends, after the rhythm game results are applied, all remaining ingredients in the inventory are moved to the compost bin. Ingredients used by the shift are consumed first, so only unused ones spoil.
- **Compost bin**: a place in the bakery where the player can see the spoiled ingredients, listed as counts per ingredient type. For now it is view only and has no gameplay effect. A later slice can add uses for it.
- **Pastries are safe**: baked goods never spoil. They stay in the baked goods inventory as counts, as they do today.
- **Design intent**: ingredients become a use-it-or-lose-it resource, so planning the eight slots carries real tension, and the dungeon becomes the required source of ingredients for every shift.
- **UI hint**: the planning screen should make the rule clear, for example a short note that unused ingredients spoil after the shift.

Acceptance criteria for this rule:

- After a shift ends, the ingredient inventory is empty and the compost bin shows the ingredients that were left over.
- Baked goods inventory is unchanged by spoilage.
- Starting a second shift without a dungeon run in between is not possible.
- Completing or losing a dungeon run unlocks the next shift.

### 11.8c Recipe Slot Costs (Task for the Implementing Agent)

The design repository is not connected to this document, so exact recipe slot costs are not defined here. The implementing agent sets placeholder values for every existing recipe directly in the recipe data files.

- **Minimum cost**: every recipe costs at least 2 slots, so the player has to manage the eight-slot budget and cannot bake everything in one night.
- **Placeholder values**: the agent chooses them, with simpler recipes at the low end (2 slots) and recipes needing more exotic ingredients at the high end (3 to 4 slots). They are placeholders and will be tuned later by the designer.
- **Where they live**: in the recipe resources as the slot cost field defined in 11.7, never hard-coded.
- **Validation**: the agent adds a check that rejects any recipe with a slot cost below 2 or above the total slots in the night configuration.
- **Reporting**: when done, the agent lists the placeholder slot costs it chose so the designer can review them.

### 11.8d One Rhythm Game Per Shift

The rhythm game is one standard game per shift, fully disconnected from the recipes in the plan. Slot cost does not change its length or difficulty.

- **Single game**: pressing Pastry Time plays the same standard rhythm game whether the plan has one batch or four.
- **One overall grade**: the game ends with one overall grade for the whole shift (Miss, Good or Perfect), read from the baking meter at the end of the song.
- **Bonus applies to every batch**: that single grade sets the yield bonus for every batch in the plan. Good adds 15% and Perfect adds 30% on top of each batch's base yield, as defined in section 6. The grade comes from the final baking meter level.
- **Why**: it keeps the shift short and simple, and it keeps the slot planning and the rhythm game as two separate skills.

The rhythm game mechanics (lanes, input, timing windows, how the grade is computed) are defined in a later pass.

Acceptance criteria for this rule:

- The rhythm game runs once per shift, regardless of how many batches or slots the plan uses.
- The shift's overall grade is applied equally to every batch in the plan.

## 12. Detail: Rhythm Game Mechanics

The rhythm game is a single-button game. The player presses the space bar when two lines converging from the sides of the screen meet at a cauldron in the center, in time with the song. It opens with a short calibration phase, then plays the full song, and ends with one overall grade for the shift.

### 12.1 Decisions Made

- One standard rhythm game per shift, unrelated to the recipes planned (see 11.8d).
- A single input: the space bar on the computer keyboard.
- A calibration phase of about two bars at the start, introduced by an Obi dialogue. Calibration hits count only for calibration and never for the score.
- A visual timing cue: a static cauldron in the center (no animation, so nothing lags the beat; it only pops its scale on a hit) and two lines moving in from the left and right edges. The player presses when the lines meet at the cauldron.
- Each scored note is judged only as a hit or a miss, using a fairly generous timing window (not frame-perfect).
- A baking meter fills on every hit and drops slightly on every miss. Its level at the very end of the song sets the grade.
- Final meter between 50% and 70% is Good, giving a 15% bonus on the total baked goods. Final meter between 70% and 100% is Perfect, giving a 30% bonus. Below 50% is a Miss with no bonus.
- The meter thresholds, fill and drop amounts, and both bonus values are tunable data, not hard-coded.

### 12.2 Flow

1. The Pastry Time intro (11.6) finishes and the rhythm scene starts.
2. An Obi dialogue plays through the existing Dialogic setup. Obi starts with something like "But wait, I don't know how to bake." and then says "Let's do it together, I'll show you." The exact wording is a placeholder.
3. The calibration phase begins: the first two bars of the song play with the cauldron and converging lines, and the player presses the space bar on each beat.
4. The game measures the player's average timing offset from calibration and applies it to all scored hits.
5. The scored part of the song plays with the same visuals and input. Every note is judged.
6. When the song ends, the overall grade is computed and passed on to the yield calculation and results screen.

### 12.3 Calibration

- Purpose: compensate for input and audio lag on the player's setup, so a hit means the same thing for everyone.
- It lasts about two bars of the song, with one press expected per beat.
- Calibration presses are never scored and never affect the grade, even if the player misses all of them.
- The measured offset is the average difference between each press and its beat. It is applied to the timing of all scored hits.
- If the player presses too few times during calibration to measure a reliable offset, the game falls back to a zero offset (or the last saved one).
- The offset is measured fresh at the start of every shift and kept in GameState only for that shift. The last measured value is kept in GameState only as the fallback when a calibration has too few presses. It is not saved between sessions in this prototype.

### 12.4 Visuals and Input

- A static cauldron sits in the center of the screen as the target; it is drawn once and only pops its scale on a hit.
- Two lines start at the left and right edges and move toward the cauldron at constant speed, timed so that they meet exactly on the beat.
- The player presses the space bar at the moment the lines meet.
- Each press shows a short feedback cue (hit or miss) near the cauldron, and the baking meter reacts at the same time (see 12.5).
- Visuals are placeholders and can be restyled later.

### 12.5 Judging and Grading

- Each note is judged by how far the press (after the calibration offset) is from the exact beat time: inside the hit window is a hit, anything else, or no press, is a miss. There is no separate Good or Perfect judgment per note.
- The hit window is deliberately generous, so a player with decent rhythm hits most notes. Its width is a tunable value in the balance resource. A placeholder value is chosen by the implementing agent and tuned later.
- A baking meter runs from 0% to 100%. It starts at 0% at the start of the scored song. Each hit fills it by a small amount. Each miss lowers it by about half of a hit's fill amount. It never goes below 0% or above 100%.
- Grade rules, read from the meter level at the very end of the song (not the peak reached along the way):

| Condition | Grade | Bonus on total baked goods |
| --- | --- | --- |
| Final meter between 70% and 100% | Perfect | 30% |
| Final meter between 50% and 70% | Good | 15% |
| Final meter below 50% | Miss | None |

- The song is tuned with slack: the fill and drop amounts are set so that a player can miss a few notes and still finish in the Perfect range. Hitting every note is not required. Exact values are placeholders to tune.
- The bonus is applied to every batch in the plan, as defined in 11.8d and section 6.

### 12.5b The Baking Meter

The baking meter is the on-screen bar that shows how well the shift is going. It replaces per-note Good and Perfect judgments.

- **Placement**: a visible bar on the rhythm screen, away from the cauldron so it does not block the converging lines.
- **Behavior**: it fills smoothly on each hit and drops a little on each miss. It starts empty and is clamped between 0% and 100%.
- **Zones**: the 50% to 70% range is the Good zone and the 70% to 100% range is the Perfect zone. Faint tick marks show where the zones begin.
- **Good zone feedback**: when the meter is in the Good zone it glows.
- **Perfect zone feedback**: when the meter is in the high end of the Perfect zone it glows more strongly and shows fire effects.
- **Reused VFX**: the glow and fire effects already exist in the combat scene. The implementing agent reuses those exact effects for this meter, instead of creating new ones, and should find and share them from the existing combat code and assets.
- **Final grade**: the meter's level when the song ends sets the shift grade. The meter holds its final level for a moment so the player sees where it landed, then the game moves on to the results screen.

### 12.6 Data and Tuning

All of these live in one rhythm balance resource, editable by designers without code:

- Good threshold (default 50% final meter) and Perfect threshold (default 70% final meter).
- Good bonus (default 15%) and Perfect bonus (default 30%).
- Hit window width in milliseconds (generous), and the meter fill per hit and drop per miss.
- Number of calibration bars (default 2) and the minimum calibration presses needed for a valid offset.
- Speed of the converging lines, or how far ahead of the beat they appear.

### 12.6b Pause and Focus Loss

- The player can pause during the song, and the game pauses automatically if the window loses focus.
- Pausing stops the music and the moving lines together, so nothing drifts out of sync.
- On resume, the song rewinds to the start of the current bar. A countdown of four, three, two, one then plays on the song's own beat, so it follows the BPM and not wall-clock seconds. The song picks up right after the countdown, with the beat grid intact.
- Notes inside the rewound part are judged normally when the song replays them, and presses made during the countdown are ignored.
- Pausing during calibration restarts the calibration phase from its first bar instead of resuming mid-measure.
- The countdown uses simple on-screen numbers, with a placeholder tick sound on each beat.

### 12.7 Acceptance Criteria

- After the Pastry Time intro, an Obi dialogue plays and then the two-bar calibration starts.
- During calibration, the space bar presses are used only to compute a timing offset and never affect the grade.
- The converging lines meet at the cauldron exactly on each beat once the offset is applied.
- Each press in the scored part is judged a hit or a miss, shows feedback, and fills or lowers the baking meter.
- With a final meter of 70% or more the shift grade is Perfect, with a 30% bonus on every batch.
- With a final meter from 50% up to 70% the shift grade is Good, with a 15% bonus on every batch.
- With a final meter below 50% the grade is Miss and there is no bonus.
- Thresholds, bonuses, meter fill and drop amounts, and the hit window can be changed in data without code edits.

* Pausing or losing window focus mid-song stops music and visuals; resuming plays a four-three-two-one countdown on the song's beat before continuing.
* Calibration is re-measured at the start of every shift, not loaded from a previous session.
* A Good or Perfect shift grade always gives at least 1 extra pastry per batch, with bonuses otherwise rounded to the nearest whole pastry.

### 12.8 Still Open

- Song feel and arrangement details (the pipeline itself is defined in section 13).
- Decided: for the prototype the chart is one steady beat of simple downbeats and upbeats, with no skipped, doubled or syncopated notes. Rhythmic variation can come in a later pass.
-
-
-

## 13. Detail: Song and Chart Pipeline

The designer provides one simple MIDI file with the main theme. The implementing agent turns it into a full looping song, pre-rendered to an audio file, plus a data chart that tells the converging lines when to arrive at the cauldron. Everything is data-driven, so tempo and chart can be changed and rebuilt without touching game code.

### 13.1 Decisions Made

- Input: a simple MIDI file containing the main theme and its tempo, supplied by the designer.
- The implementing agent expands the theme into a full looping arrangement (for example drums, bass and chords as extra tracks around the main melody).
- The song ships as a pre-rendered audio file plus a chart resource. The game does not play MIDI live.
- The chart is a simple placeholder: a few main notes per loop, mostly downbeats with some upbeats. It does not need to follow the melody exactly.
- Tempo and chart are controllable data. Changing the BPM or the chart and re-running the build step regenerates the song and chart without code changes.

### 13.2 Build Pipeline

1. **Read the MIDI**: parse the supplied file to get the tempo (BPM), time signature and the notes of the main theme.
2. **Arrange**: build the full looping arrangement from the theme. Simple and placeholder quality is fine.
3. **Render**: render the arrangement to an audio file (for example OGG) using a soundfont, as an offline build step run by a script in the repository.
4. **Generate the chart**: write a chart resource from the song's beat grid, placing hit notes on chosen downbeats and upbeats.
5. **Commit outputs**: the rendered audio, the chart resource and the song config are committed so the game runs without needing the build tools.

The build script is documented and re-runnable, and accepts the MIDI file and a few parameters (BPM override, scored bars; the chart is the designed `CHART_PATTERN` table).

### 13.3 Song Resource

One song resource, editable in the Godot inspector, holds:

- The audio file reference.
- BPM and time signature.
- Offset in seconds from the start of the audio to the first beat.
- Length of one audio loop in bars, and how many bars the shift scores (independent of the loop).
- Number of calibration bars at the start (default 2, see 12.3).
- A reference to the chart resource.

### 13.4 Chart Resource

- A list of hit notes, each stored as a beat position (bar and beat, or beats from the start), not as raw seconds, so the chart stays valid if the BPM changes.
- The game converts beat positions to times using the song's BPM and offset.
- The calibration bars use a fixed one-hit-per-beat pattern defined by the song config, separate from the scored chart.
- A simple default chart: hits on beat 1 and beat 3 of each bar, plus a few chosen upbeats, to give variety without being hard.
- Designers can edit the chart by hand in the resource. A dedicated chart editor is out of scope.

### 13.5 Runtime Behavior

- The audio plays from the start of the song scene. The beat clock is driven by the audio playback position, not by frame time, so the visuals cannot drift from the music.
- Each scored note spawns two lines at the screen edges, timed to meet at the cauldron on the note's time. Lead time is a tunable value.
- The calibration offset from 12.3 is added to the timing of all scored hits.
- The song loops as many times as the song resource says. When the last loop ends, the shift grade is computed.
- Total song length should be short, about 30 to 60 seconds as a starting target, tunable through the scored bars (now 8 bars, about 23 s with warm-up).

### 13.6 Limits and Honest Caveats

- The implementing agent cannot listen to audio, so it verifies the song by structure: tempo, loop length and note timings from the data, not by ear. The designer reviews how it sounds and asks for changes.
- The arrangement and the soundfont choice are placeholders to be improved later.
- If the build tools (MIDI library, synthesizer, soundfont) are not available in the environment, the agent documents what is needed and uses the simplest available alternative.

### 13.6b Sound Style and Tools

The target sound is a Studio Ghibli style soundtrack: warm, acoustic and gentle, with a touch of nostalgia and whimsy. It should feel cozy, with a hint of spooky wonder to fit a wholesome bakery run by a witch.

- **Core instrument**: a soft piano carrying a simple, singable melody, in a mostly major key.
- **Supporting layers**: light strings, flute or woodwinds, harp, and a music box or celesta sparkle for the spooky-but-sweet touch.
- **Feel**: airy and unhurried, with rolling arpeggios and an optional lilting, waltz-like bounce. No heavy drums and no aggressive synth sounds.
- **Readable pulse**: since this is a rhythm game, the arrangement must keep a clear, steady beat. The agent adds a soft rhythmic layer, such as plucked or pizzicato strings, a gentle shaker or a quiet mallet pulse, so that every beat is easy to hear and feel.
- **Mood reference**: the designer's MIDI theme sets the melody. The arrangement serves it and does not replace it.

Tools: the implementing agent may use any existing free tool to produce the sound, such as an open-source synthesizer, a free soundfont (for example with FluidSynth), or a free VST or plugin that can run in an offline build. It may also write its own simple synthesizer script to generate the instrument sounds. It picks whichever works reliably in its environment, uses only assets whose license allows use in a game, and records the tool and license in the repository.

The result is a placeholder. The designer reviews how it sounds and asks for changes, and it can be replaced later by a real recording without changing the song or chart resources.

### 13.7 Acceptance Criteria

- Given the designer's MIDI file, one command builds the audio file, the song resource and the chart resource.
- The resulting song loops cleanly with no audible gap, according to the loop length in the data.
- Changing the BPM in the build parameters and rebuilding produces a song and chart at the new tempo with no code changes.
- The chart stores beat positions, and the converging lines hit the cauldron on the beat in the running game.
- Calibration bars, scored bars and lead time are changeable from the song resource.
- The song and chart can be swapped for different ones by pointing the song resource at other files.


## 14. Detail: Results Screen

When the song ends, a results screen shows how the shift went and what was baked, then returns the player to the bakery. It is the moment where the player sees the payoff of the baking meter.

### 14.1 Decisions Made

- The screen shows the shift grade (Miss, Good or Perfect) in large type.
- It shows the final baking meter level that produced the grade.
- It lists every pastry baked, with its base amount plus its bonus and the final total.
- It shows the total number of pastries added to the baked goods inventory.
- A short reveal animation counts each line up from the base amount to the final amount, with a small pop. The bonus part is shown in a different color, gold as a placeholder.
- The reveal takes a few seconds in total and the player can press a key to skip it.
- A single Continue button returns the player to the bakery.

### 14.2 Layout

1. **Grade banner**: the grade word in large type at the top, styled by tier. Miss is plain, Good is warm and festive, Perfect uses the glow and fire look of the baking meter and is the most festive (see 14.3b).
2. **Meter recap**: the baking meter frozen at its final level, with the Good and Perfect zones marked.
3. **Pastry list**: one line per recipe baked, each showing the pastry name and icon, the base amount, the bonus amount in gold, and the final total. Several batches of the same recipe are combined into one line.
4. **Total line**: the total pastries added to the inventory.
5. **Continue button**: at the bottom of the screen.

### 14.3 Reveal Sequence

1. The grade banner appears with a short pop.
2. The meter recap shows its final level.
3. The pastry lines appear one at a time. Each counts up from its base amount to its final total, with the bonus portion highlighted in gold.
4. The total line updates once all lines are done.
5. The Continue button becomes active when the reveal finishes.

Pressing any key or clicking during the reveal skips straight to the final state, with all numbers shown and Continue active.

### 14.3b Celebration Effects

Good and Perfect grades trigger a festive celebration on the results screen. Perfect is a bigger version of Good, so the player feels the difference.

| Grade | Visual effects | Jingle |
| --- | --- | --- |
| Miss | None | None |
| Good | Confetti and fireworks flowing around the screen | The celebratory jingle at a lower BPM |
| Perfect | The same confetti and fireworks, with noticeably more of them, so the screen feels extra festive | The same jingle at a higher BPM |

- **Same jingle, two tempos**: there is one short, happy, celebratory jingle. It is played slower for Good and faster for Perfect. The faster version should feel very fast and happy, and extra festive.
- **Starts with the banner**: the effects and the jingle start when the grade banner appears, so they land with the reveal. Skipping the reveal does not cut them off.
- **Effects stay on screen** behind the pastry list and the Continue button without blocking the numbers or the button.
- **Tunable data**: the amount of confetti, the number of fireworks, and the BPM of each jingle version for Good and Perfect are values in a balance resource, so Perfect can be made more or less intense without code changes.
- **Placeholders**: confetti and fireworks use simple particle effects. The jingle follows the same Ghibli-style approach as the song (13.6b), kept short, a few seconds long, and rendered offline at both tempos from one source, so only the BPM differs.
- **Combat reuse**: if the combat scene already has particle effects that fit, the implementing agent reuses them instead of creating new ones.
- **Pause**: the jingle plays through once and does not loop. The effects fade out when the player presses Continue.

### 14.4 Rules

- The numbers shown are exactly the amounts added to the baked goods inventory. The inventory is updated when the results screen opens, not when Continue is pressed, so quitting at this point never loses the pastries.
- Bonus amounts follow the rounding rule in section 6: nearest whole pastry, with at least 1 extra per batch on Good or Perfect.
- On a Miss grade, there is no bonus. The screen still shows the base pastries, with no gold bonus part and a plain grade banner.
- The shift's spoilage (11.8b) happens after the results are applied. The screen may show a short note that leftover ingredients went to the compost bin.
- Pressing Continue loads the bakery scene through SceneRouter, with the next shift locked until a dungeon run completes.

### 14.5 Data and Implementation Notes

- The rhythm scene passes a shift result object through GameState: the grade, the final meter level, and the list of batches from the plan.
- A yield calculator, kept separate from the UI, takes the batches and the grade and returns the base, bonus and total for each recipe, so it can be unit tested without any scene.
- Reveal timings, the bonus color and the skip behavior are tunable values, not hard-coded.
- Icons and names come from the recipe resources.

### 14.6 Acceptance Criteria

- When the song ends, the results screen opens and shows the grade, the final meter level and one line per recipe baked.
- Each line shows base, bonus and total, and the totals match what is added to the inventory.
- A Good or Perfect grade gives at least 1 extra pastry per batch, and other bonuses round to the nearest whole pastry.
- A Miss grade shows no bonus.
- Pressing a key or clicking during the reveal skips to the final state.
- Continue is available after the reveal and returns the player to the bakery.
- The inventory is already updated when the results screen opens.
- The yield calculator has unit tests covering Miss, Good and Perfect grades, rounding, and multiple batches of the same recipe.

* A Good grade shows confetti and fireworks and plays the jingle at the lower BPM.
* A Perfect grade shows more confetti and fireworks and plays the same jingle at the higher BPM.
* A Miss grade shows no celebration effects and no jingle.
* The effects and the jingle do not hide or block the pastry list or the Continue button.

### 14.7 Still Open

- Final art, sounds and animation polish for the results screen (placeholders are fine for now).

## 15. Detail: First-Time Onboarding

The first time the player opens the working table, Obi gives a short guided tour of the planning screen. It is a simple highlight sequence with Obi's lines, shown once, and skippable at any step.

### 15.1 Decisions Made

- Obi introduces the planning screen with short onboarding messages that highlight the different sections of the UI.
- It is the simple version: the player clicks to move to the next step and does not have to perform any action to advance.
- Every step has a Skip button.
- It plays only the first time the working table is opened. There is no replay in the prototype.

### 15.2 Steps

Each step dims the rest of the screen, highlights one area, and shows one short Obi line in the existing Dialogic-style dialogue box. The wording below is placeholder text and can be rewritten.

| Step | Highlighted area | Obi says (placeholder) |
| --- | --- | --- |
| 1 | Recipe list | These are the recipes we can bake. Double click one, or drag it over, to add a batch to tonight's plan. |
| 2 | Shift plan box and night clock | Everything we plan shows up here. The clock has eight slots for the night, and each batch uses some of them. Click the X to take one back. |
| 3 | Pastry Time button | When you're happy with the plan, press Pastry Time. Anything left in the pantry will spoil after the shift, so use it well! |

After step 3 the highlight disappears and the player takes control of the screen.

### 15.3 Behavior

- The tour starts automatically the first time the planning screen opens, after the screen has finished appearing.
- A click, or the Continue key, advances to the next step. Skip ends the tour immediately from any step.
- While the tour runs, the rest of the planning screen is dimmed and does not respond to input, so the player cannot change the plan by accident.
- Finishing or skipping the tour both mark it as seen, so it never plays again.
- The seen flag is stored in GameState so it survives going back to the dungeon and returning. Persisting it between game sessions follows whatever save system the prototype has, and is not needed otherwise.
- The tour does not interfere with the first-time rhythm game dialogue in 12.2. That one is separate and plays every shift.

### 15.4 Data and Implementation Notes

- The steps are data: an ordered list of entries, each with the name of a UI area to highlight and the Obi line. Designers can add, remove or reword steps without code changes.
- Each highlightable UI area is registered by a stable name, so the tour can find it and draw the highlight over it.
- The highlight is a dimming overlay with a cut-out around the target area, reusing the existing dialogue box for Obi's lines.
- The tour is a separate component that only reads from the planning screen, so it can be removed or replaced later without touching the slot logic.

### 15.5 Acceptance Criteria

- The first time the working table is opened, the tour starts with the recipe list highlighted and an Obi line.
- Each click advances to the next step, highlighting the plan box with the clock, then the Pastry Time button.
- The Skip button is available on every step and ends the tour at once.
- During the tour the rest of the planning screen is dimmed and ignores input.
- After finishing or skipping, the tour does not appear the next time the table is opened.
- Steps and Obi's lines can be changed in data without code edits.

### 15.6 Still Open

- Final Obi wording and any voice or sound for the tour (placeholders are fine for now).

## 16. Detail: Edge Cases

This section settles what happens in the awkward situations around the night shift. Where it conflicts with an earlier section, this section wins.

### 16.1 No Ingredients

- The working table always opens, even when the player has no ingredients, for example right after spoilage.
- With no ingredients, every recipe is greyed out and nothing can be added to the plan, so Pastry Time stays disabled.
- Obi shows a short hint nudging the player toward the dungeon to gather ingredients. The wording is placeholder text.

### 16.2 First Visit Before Any Dungeon Run

- On the very first bakery visit the ingredient inventory is empty, so no shift can happen yet. The table opens with every recipe greyed out, and Obi's existing hint points to the dungeon.
- The first-time onboarding tour (section 15) does not start while there is nothing to plan. It waits until the first time the player opens the table with at least one recipe available, and then plays once as usual.

### 16.3 Starting a Shift With Free Slots

- A plan that leaves slots unused is allowed.
- If, when the player presses Pastry Time, there are still free slots AND at least one recipe could still be added with the remaining slots and ingredients, a confirm popup appears.
- The popup tells the player they still have ingredients and time slots available to bake more, and asks whether to start the shift anyway. It has two buttons: one to go back to planning and one to start the shift.
- If nothing more could be added, because no recipe fits the free slots or the ingredients are not enough, the shift starts without any popup.
- The check uses the same logic as the greying out of recipes in 11.5, so the two never disagree.

### 16.4 Quitting During the Rhythm Game

- Ingredients are consumed only when the shift finishes and the results screen opens, not when Pastry Time is pressed.
- If the player quits the game or closes the window during the song, the shift counts as not started: the plan is discarded, no ingredients are consumed, and no pastries are added.
- When the player returns, the ingredients are still in the inventory and they can open the table and plan again.
- Reopening in the middle of a song is not supported. Pausing (12.6b) is the way to step away.
- The one-shift-per-trip lock (11.8b) only applies once a shift has finished and its results were applied.

### 16.5 Acceptance Criteria

- With no ingredients, the table opens, every recipe is greyed out, Pastry Time is disabled, and Obi hints at the dungeon.
- On the first visit, the onboarding tour does not play. It plays for the first time when at least one recipe is available.
- Pressing Pastry Time with free slots and a recipe that could still be added shows the confirm popup. Going back returns to planning with the plan intact.
- Pressing Pastry Time with free slots but nothing that could still be added starts the shift with no popup.
- Quitting during the rhythm game leaves all ingredients in the inventory and adds no pastries, and the next shift is not locked.
- Ingredients are consumed exactly once, when the results screen opens.

## 17. Testing

The implementing agent decides which parts of this slice get automated tests, using the project's existing test setup and its judgment about where tests are worth the effort for a prototype.

- **Required**: the yield calculator keeps the unit tests listed in 14.6 (Miss, Good and Perfect grades, rounding, and multiple batches of the same recipe).
- **Everything else**: left to the agent. Logic that is separate from the UI, such as the slot planner, the baking meter and grade thresholds, and the confirm popup check, is the natural place for tests, but none of them is mandatory.
- **Reporting**: when the work is done, the agent briefly lists which tests it wrote and which areas it left untested, so the designer knows what is covered.
- **Manual check**: the agent also describes how to play through one full shift by hand (plan, rhythm game, results, spoilage), so the designer can verify the slice in the game.
