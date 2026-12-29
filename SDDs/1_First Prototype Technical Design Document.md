# Spirit Bakery – Prototype Technical Design Document

## 1. Purpose and scope

This document defines the technical setup for the first, very basic prototype of **Spirit Bakery** (working title). Its goals are:

- A clean repository structure and framework that many people can work in at the same time.
- The basic scenes of the game and how they connect.
- The art and visual setup.
- A small set of reusable, data-driven components that the team can iterate on.

The prototype follows the vertical-slice plan on the Trello board: a cosy-but-strange bakery game (*Dave the Diver* meets *Slay the Spire*) with three connected parts: bakery management, dungeon exploration in the Abyss, and deck-building card combat. Scope is sized like a 48-hour game jam, with roughly one developer per part.

This version covers the architecture, scene flow, intro narrative, combat, dungeon, bakery and the repository setup.

## 2. Technology

- **Engine:** the latest stable Godot release. The path to the Godot executable is provided by the project owner when the work starts.
- **Language:** GDScript.
- **Dialogue / narrative:** Dialogic plugin.
- **Art tools (prototype):** PixelLab for sprite generation, Aseprite for cleanup and frame-by-frame animation, orchestrated through Claude Code where possible.
- **Data format:** Godot resources (`.tres`), plain text, diffable in Git, editable in the Godot inspector.

## 3. Visual direction

- **Long-term target:** 2.5D in the style of *Cult of the Lamb*: a 3D world with depth, where backgrounds and terrain are 2D drawings applied onto 3D geometry, and all characters are 2D sprites. Final art style is hand-drawn.
- **Prototype:** everything is flat 2D (bakery kitchen, dungeon map, perk scenes, combat, intro), and all art is **pixel art**, because the PixelLab pipeline is easier to automate. Art must sit behind clean sprite components so that switching to hand-drawn assets later means swapping assets, not rewriting code.
- **Exception:** no real 2.5D world exists in the prototype. A walkable 2.5D kitchen and dungeon are a later upgrade, and the scene boundaries are drawn so that upgrade replaces scenes, not game logic.
- Animations in the prototype are short and simple (idle, attack, hit).

## 4. Architecture principles

- **No ECS.** Godot is node- and scene-based. We use **composition**: small reusable component nodes (for example a health component or an intent component) attached to entities.
- **Data separate from logic.** Game content (cards, enemies, encounters, recipes, ingredients) lives in `.tres` Resource files. Designers create and tweak content in the inspector without touching code.
- **Scenes don't reach into each other.** A scene reads what it needs from the central game state when it starts, keeps its own temporary state while it runs, and writes results back only when it finishes.
- **Logic never waits on presentation.** Gameplay rules resolve instantly and emit events; the presentation layer plays those events back as animations.

## 5. Global systems (autoloads)

### 5.1 GameState

The single source of persistent data. Plain data, no gameplay logic, so saving is writing it to a file. Holds:

- Day number, gold.
- Ingredient inventory.
- Player deck (list of card resources), player max health.
- Familiars and their bond levels.
- Bakery upgrades and current orders.
- Story flags (for example `intro_seen`).

### 5.2 SceneRouter

Switches scenes and passes each one its input payload, for example "start combat with this encounter" or "return to the dungeon with this result". All scene transitions go through it.

### 5.3 EventBus

A small set of global signals (for example `gold_changed`, `order_completed`) so UI and systems can react without scenes knowing about each other.

## 6. Scenes and flow

Prototype scenes (all 2D):

1. **Main menu.**
2. **Intro narrative scene.** Plays after pressing New Game.
3. **Bakery. A 2D kitchen where the player crafts and starts dungeon runs (section 9).**
4. **Dungeon (the Abyss). A node map, plus a campfire, cauldron and altar scene (section 8).**
5. **Combat.** A single template scene, filled from encounter data.
6. **Combat test scene (debug).** See section 7.10.

Flow: Main menu → Intro → Bakery → Dungeon map → (Combat, Campfire, Cauldron or Altar) → Dungeon map → final Combat → Bakery.

The bedroom and school day are out of scope for the prototype.

### 6.1 Dialogue overlay

In-game narrative bits use a visual-novel style: a text bar at the bottom of the screen and character portraits at the sides. This is **not** a separate scene. It is a Dialogic overlay on its own canvas layer that any scene can trigger. The underlying scene stays loaded and its input pauses while dialogue plays. Conversations are Dialogic timelines (data), so writers can edit them without code.

### 6.2 Intro narrative scene

A small dedicated scene: a background, plus a Dialogic timeline on top. Being a scene makes it easy to add music, fades or a skip button later. When the timeline ends, the scene hands off to the Bakery through the SceneRouter.

**Content:** the Story overview from the Trello board, told as an introduction:

- An ordinary schoolgirl saves a small creature cornered by animals. It is Obi, the Spirit of Dreams, who can take her to the Spirit World while she sleeps.
- In the Spirit World she discovers a little spirit bakery run by an eccentric spirit grandmother, with Obi as her assistant.
- The bakery has recently become unusually busy.
- The grandmother trips down the stairs, breaks her leg and leaves for a holiday at a spirit resort, leaving the bakery to Obi and the girl.
- **Ending:** Obi tells the girl that a spirit friend has gone into the Abyss and not come back, and that they need to go and help. The intro ends here.

## 7. Combat

Combat is a turn-based deck-building card battle. The player builds a **sequence** of cards, each linked to the one before (ascending, same cost or same colour), whose effects replay every time it grows. Enemies put their own harmful cards into the same sequence.

### 7.1 Scene as a template

There is one combat scene. Every fight is described by an **encounter resource** listing its enemies (front to back) and optional background or special rules. When a fight starts, the SceneRouter gives the combat scene the encounter plus the player's deck, health and familiar from GameState. The scene builds itself from that data and, when the fight ends, reports the result (win or loss) back. Adding a fight = adding an encounter file; no new scene.

### 7.2 Turn structure

- Player and enemies take **separate turns**. The player goes first.
- **Player turn:** draw up to a full hand (5 cards). Unplayed cards stay in hand. Play as many cards as possible, then pass (by choice, or because nothing else can be played).
- **Enemy turn:** each enemy performs the action shown by its intent, by adding a card to the sequence (see 7.4).
- When the draw pile is empty, the discard pile is shuffled back into it.

### 7.3 Cards, mana and the sequence

- Each card has a **mana cost** (0 to 5) and a printed **sacrifice value** (1 to 3).
- **Mana comes only from sacrificing:** drag a card from hand into the sacrifice box to discard it and gain its sacrifice value in mana. Unused mana is lost at the end of the turn. Sacrificed cards do **not** enter the sequence (prototype).
- **Playing a card:** pay its cost. The card itself goes to the discard pile; its **effect** goes onto the sequence. So the same card can be drawn again and extend the sequence later.
- **Combination rule** (PRD `sequence-combinations`, replaces the original ascending-only rule): a card extends the sequence when it links to the previous player card by at least one combination: **ascending** (costs 1 more), **same cost**, or **same colour** (card kind: attack orange, defense blue, utility purple). Combinations mix freely along a sequence; a card with no link breaks it. A **descending** combination (costs 1 less) exists but is switched off. Each combination, and the cost step, are combat settings.
- **Replay:** every time a card is played onto the sequence, the **whole sequence replays**, in order, including enemy cards in it. This is the core reward.
- **Persistence:** the sequence carries across turns, both player and enemy. It only breaks when the player plays a card that does not fit; that card starts a new sequence.
- The trigger timing is implemented as one setting in the sequence tracker, so alternative timings can be playtested without rewriting.

### 7.4 Enemies in the sequence

- On its turn, an enemy adds an **enemy card** to the sequence. It resolves once immediately, then replays whenever the player extends the sequence.
- Enemy cards have **no mana value or colour** and do not affect the combinations; the combination continues from the player cards.
- When an enemy dies, its cards **disappear** from the sequence.
- Breaking the sequence is the player's only way to clear enemy cards from it, which creates the core tension.

### 7.5 Targeting, health and statuses

- Enemies stand in a line, front to back (Darkest Dungeon-like). Cards **auto-target the front enemy** unless the card says otherwise (for example "back enemy" or "all enemies").
- When an enemy dies, the others **shift forward**, so there is always a valid target. Effects in the sequence target a **position**, not a specific enemy.
- Only the witch has health (40 max); Obi has none and is visual only. Each enemy has its own health.
- **Block** absorbs damage and wears off at the start of its owner's turn.
- Healing cannot exceed max health.
- Each **status** (buff or debuff) defines its own duration and shows a turn counter that ticks down until it wears off.

### 7.6 Resolution system

- **Effect library:** each kind of effect is a small script (deal damage, gain block, heal, draw, gain token, apply status…) that applies itself to a target. Cards and enemy actions only list effects with values; they hold no code. Player and enemy effects use identical logic.
- **Action queue:** played cards and replays push effects into a queue processed one at a time in order. This keeps chained results predictable.
- **Status hooks:** statuses modify numbers as they pass through (for example +2 damage), instead of hardcoding rules.
- **Logic vs presentation:** the queue resolves instantly and records an event list; the presentation layer plays it back.
- A new mechanic usually means one new effect script; designers then use it on any card or enemy through data.

### 7.7 Data model (designer-facing)

All content is `.tres` resources edited in the Godot inspector:

- **Card:** name, flavor description text, art (empty for now), rarity (common, medium or rare, used by the reward generator), mana cost (0 to 5), sacrifice value (1 to 3), target rule, list of effects with values.
- **Enemy:** name, sprite, max health, ordered **action loop** that it cycles through turn after turn.
- **Enemy action:** intent icon, target rule (player, self, most damaged ally, all allies), list of effects from the shared effect library.
- **Encounter:** enemies in front-to-back order, optional background and special rules.

Designer workflow for a new enemy: duplicate an existing enemy file, tweak values, add it to an encounter, run the combat test scene. A programmer is needed only for a brand-new kind of effect.

### 7.8 UI layout

The combat scene is a flat 2D screen in the style of *Slay the Spire*.

- **Bottom:** the player's hand.
- **Bottom left:** draw pile (click to view its contents, unordered), with the **mana counter** next to it.
- **Bottom right:** discard pile (click to view), the **sacrifice box** next to it, and the **end turn** button above.
- **Far left:** the **sequence column**, a vertical stack of overlapping cards from top to bottom, scrollable when it gets long.
- **Centre right, above the hand:** the battlefield. Witch and Obi on the left, enemies on the right in a line. The witch and each enemy have a health bar beneath them. Each enemy shows an **intent icon** for what it will do on its next turn.
- **Drag and drop:** one shared drag system with drop zones. Hovering over the sacrifice box highlights the mana it will give. Hovering over the sequence column highlights the card's cost and whether it will extend or break the sequence.

### 7.9 Animation and pacing

Pillar: *lots of things happening fast is cool*. Every activation in the sequence, including each replay, plays its own very short, simple, repeatable animation (a lunge or hit flash, made with tweens) and pops up its number, at roughly a fifth of a second each. The presentation layer plays back the event list recorded by the action queue. A speed setting can shorten each beat later.

### 7.10 Combat test scene (debug)

A debug scene where a designer picks any encounter file and a deck and jumps straight into that fight, skipping the menu and dungeon.

### 7.11 Prototype content (placeholder)

One fixed example combat, meant to be challenging: about 4 to 5 turns if played well, and losable.

**Starter deck (14 cards).** Deliberately simple: a few basic cards in multiple copies, so the first fights teach the sequence rule. Theme: Sugar tokens, generated early in a sequence and spent by later cards. Cards are placeholders for balancing.

| Card | Copies | Cost | Sacrifice | Effect |
| --- | --- | --- | --- | --- |
| Pinch | 3 | 0 | 1 | Deal 2 damage |
| Flour Shield | 3 | 0 | 1 | Gain 2 block |
| Spirit Swipe | 2 | 2 | 2 | Deal 5 damage |
| Puffy Guard | 2 | 1 | 2 | Gain 4 block |
| Warm Bun | 1 | 1 | 1 | Heal 2 |
| Rummage | 1 | 1 | 1 | Draw 1 card |
| Sprinkle Sugar | 1 | 0 | 1 | Gain 1 Sugar |
| Sugar Rush | 1 | 3 | 2 | Deal 4 damage; spend 1 Sugar for +6 |

Balance watch: replayed draw cards may chain into many draws.

**Reward cards (pick one of three after each combat).** Each reward offers three cards drawn at random from the pool below. Common cards are clearly stronger than the starter cards. Three cards are marked medium (Heart Tart, Caramel Snare, Feast of Sweets). The last four, marked rare, are significantly better and only appear randomly in these offers (about one offer in three contains one). Reward cards join the deck for the rest of the run only (section 8.2).

| Card | Rarity | Cost | Sacrifice | Effect |
| --- | --- | --- | --- | --- |
| Sticky Sweep | Common | 1 | 1 | Deal 4 damage; gain 1 Sugar |
| Iced Bulwark | Common | 2 | 2 | Gain 7 block |
| Cinnamon Kick | Common | 1 | 1 | Deal 3 damage; draw 1 card |
| Heart Tart | Medium | 2 | 2 | Heal 5; gain 3 block |
| Caramel Snare | Medium | 3 | 2 | Deal 7 damage to the back enemy; gain 1 Sugar |
| Spirit Whisk | Common | 0 | 1 | Gain 2 Sugar; draw 1 card |
| Feast of Sweets | Medium | 4 | 3 | Deal 6 damage; spend all Sugar for +4 each |
| Abyssal Eclair | Rare | 3 | 2 | Deal 9 damage to the front enemy and 5 to the next enemy |
| Grandmother's Recipe | Rare | 5 | 3 | Deal 6 damage to all enemies; gain 6 block; draw 2 cards |
| Dream Sugar Storm | Rare | 4 | 3 | Gain 3 Sugar; deal 4 damage to all enemies, +4 per Sugar spent (spends all) |
| Obi's Lullaby | Rare | 2 | 2 | Gain 6 block; heal 6; draw 1 card |

All reward cards are placeholders for balancing, like the rest of the prototype content.

**Enemies (front to back).**

| Position | Enemy | Health | Action loop |
| --- | --- | --- | --- |
| Front | Husk Guardian (tank) | 45 | Harden (gain 8 block) → Slam (deal 4) |
| Middle | Thorn Imp (hard hitter) | 22 | Scratch (deal 6) → Frenzy (deal 10) |
| Back | Murmur Moth (support) | 18 | Mend (heal most damaged enemy 6) → Rally (all enemies +2 damage, 1 turn) |

These numbers are an untested starting point for playtesting.

## 8. Dungeon (the Abyss)

The dungeon is a fixed, hand-built node map that is identical every run in the prototype. Procedural generation is a later step, since the full game is a roguelike.

### 8.1 Node map

A Slay the Spire-style 2D map, drawn top to bottom with the start at the top and the final combat at the bottom, so the player goes deeper; it scrolls. Lines connect each node to the nodes reachable next. Movement is **forward-only**: the player can only click nodes connected to their current position, and a visited node cannot be revisited. Each node shows its icon in advance (swords for combat, a cauldron, a flame, an altar stone) so the player can plan a path.

Prototype tree (five levels, confirmed):

| Level | Nodes |
| --- | --- |
| 1 | Combat |
| 2 | Combat or Cauldron |
| 3 | Campfire or Altar |
| 4 | Combat or Cauldron |
| 5 | Final combat (all paths meet) |

A run is three combats plus two perk nodes (one on level 3, one on level 2 or 4, depending on the path). When the final combat is won, the run ends and the player returns to the bakery.

### 8.2 Run state

At the start of a run the dungeon makes a temporary copy of the player's deck from GameState. Merges, removals and combat reward cards change only this copy, so the real deck is untouched when the run ends. Current health also lives in the run state.

### 8.3 Combat nodes

Every combat node uses the same fixed encounter in the prototype (section 7.11). If the witch is defeated in any combat, Obi says a short line through Dialogic (for example "Not today") and the player is sent back to the bakery. The run ends and the temporary deck copy is discarded. After each win the player picks one of three reward cards (section 7.11). Each combat also drops a fixed bundle of ingredients for the bakery (section 9.3).

### 8.4 Perk nodes

Each perk node is its own scene with its own visual identity. All three share the same deck-picker component and the same entry and exit routing through the SceneRouter. Each can be used once per visit.

- **Campfire (healing).** A small campfire in a clearing of the Abyss where the witch has tea and pastries with Obi. Heals one third of max health (about 13 of 40). Obi can say a short line through Dialogic.
- **The witch's cauldron (merge).** A bubbling cauldron. The player picks two cards with two slots, a **first** and a **second** card. A live preview shows the new card, which does the first card's effects and then the second's for the **sum** of their mana costs (at most 9); the player can swap the order until satisfied. On confirm the new card joins the deck and **both source cards stay**. Tokens, Wildcard, Fits anywhere and dynamic-cost cards cannot be brewed. Each effect keeps its own card's target, so a Sweep card only widens its own effects. The new card is always **Legendary** (a rarity above Rare, drawn with a purple border; never offered as a reward, sold or rolled) and is named after both cards, e.g. "Pillow Punch Dreamcatcher".
- **The sacrifice altar (removal).** An uncanny scene: a stone altar with trickles of red blood. The player picks one card to remove from the deck for the rest of the run, with a confirm step since it cannot be undone.

## 9. Bakery

The bakery is a simple 2D kitchen where the player crafts goods from dungeon ingredients and starts each dungeon run. A walkable 2.5D kitchen is a later upgrade; the recipe, ingredient and crafting logic stays the same, so only the scene changes.

### 9.1 Kitchen scene

One illustrated 2D background with three clickable spots:

- **Working table:** opens the recipe panel.
- **Inventory button:** shows ingredient counts and crafted goods.
- **Door to the Abyss:** starts a dungeon run (section 8).

There is no walking and no customer floor in the prototype.

### 9.2 Game start

After the intro scene (section 6.2) the player arrives in the kitchen with an empty ingredient inventory and the full recipe list visible. Obi suggests going to the dungeon through a Dialogic overlay, and clicking the door starts the loop: kitchen → dungeon run → back to the kitchen, where the player crafts with what was brought back.

### 9.3 Ingredients

A mix of wholesome and spooky, in keeping with a monster bakery run by witches.

- **Common:** flour, sugar, butter.
- **Spooky:** bat wings, frog eyes, glowing mushroom.
- **Rare:** spirit essence, from the final combat.

Each combat in the dungeon drops a fixed bundle of ingredients: flour, sugar and butter every time plus one spooky item, and the final combat also drops spirit essence. The first and last combats must always give enough to craft at least a plain bun.

### 9.4 Recipes

| Recipe | Ingredients |
| --- | --- |
| Plain bun | 2 flour, 1 sugar |
| Frog-eye tart | 2 flour, 1 butter, 2 frog eyes |
| Bat-wing biscuits | 1 sugar, 1 butter, 2 bat wings |
| Dream cake | 2 flour, 2 sugar, 1 glowing mushroom, 1 spirit essence |

Recipes are `.tres` resources like the rest of the content. Recipes the player cannot afford are shown with the missing ingredients highlighted, so exotic recipes work as visible goals. Quantities are placeholders for balancing.

### 9.5 Crafting

In the recipe panel the player presses a button on any affordable recipe. The ingredients are removed from GameState and one crafted good is added to the bakery inventory. For now crafted goods only sit in the inventory as counts; they have no further effect (no gold, orders or customers yet).

## 10. Repository and team setup

The repository is organized by feature, not by file type, so each developer mostly works inside one folder and merge conflicts stay rare.

### 10.1 Folder layout

```text
spirit-bakery/
  project.godot
  CLAUDE.md                  project instructions for Claude Code
  README.md
  .gitignore  .gitattributes
  addons/                    third-party plugins (Dialogic)
  core/                      shared systems used by every feature
    autoload/                game_state.gd, scene_router.gd, event_bus.gd
    ui/                      shared components (deck picker, card view)
    data_types/              base Resource classes (card, recipe, ingredient)
  features/
    main_menu/
    intro/                   intro scene and its Dialogic timeline
    bakery/                  kitchen scene, recipe panel, crafting logic
    dungeon/                 node map, run state, campfire, cauldron, altar
    combat/
      scenes/                combat scene, card view, enemy view
      logic/                 turn manager, sequence tracker, action queue
      effects/               one script per effect (damage, block, heal...)
      statuses/              one script per status
      debug/                 combat test scene
    dialogue/                dialogue overlay and manager
  data/                      designer-editable .tres content
    cards/  enemies/  enemy_actions/  encounters/
    recipes/  ingredients/
  assets/                    art, audio, fonts (Git LFS)
    art/  audio/  fonts/
  tests/                     unit tests, mainly for combat logic
  docs/                      this document and design notes
```

### 10.2 Module boundaries

- A feature may use `core/` and `data/`. It must not load another feature's scenes or call its scripts directly.
- Features talk through three things only: **GameState** (persistent data), **SceneRouter** (switching scenes with a payload) and **EventBus** (global signals).
- Game rules never wait on presentation: logic resolves instantly and emits events; scenes animate them (see section 4).
- A feature owner can change anything inside their own folder freely. Changes to `core/` and `data/` base types need a second reviewer.

### 10.3 Ownership for the prototype

Suggested split for a small team: one person each for combat, dungeon plus perk scenes, and bakery plus intro. Core systems are agreed first and then change rarely. Content designers work only in `data/`.

### 10.4 Git workflow

- `main` always runs. Work happens on short-lived branches named `feature/<area>-<topic>`, merged through pull requests with at least one review.
- Small, frequent pull requests; no long-lived branches.
- Commit messages say what changed and why, in the imperative.

### 10.5 Merge-conflict hygiene

Godot scenes (`.tscn`) and resources (`.tres`) are text files but conflict easily.

- One person per scene at a time; say so in the team channel before editing a shared scene.
- Keep scenes small and compose them from sub-scenes.
- Put logic in scripts, not in scene files.
- Content lives in many small `.tres` files (one per card, enemy or recipe), never in one big file.

### 10.6 Large files

- Art, audio and fonts are tracked with **Git LFS** (configured in `.gitattributes`).
- A Godot-specific `.gitignore` excludes the `.godot/` cache and export output.

### 10.7 Naming and code style

- Files and folders: `snake_case`. Scene and script share a name (`combat_scene.tscn`, `combat_scene.gd`).
- Classes: `PascalCase` with `class_name`. Constants: `UPPER_SNAKE`. Signals: past tense (`card_played`).
- Typed GDScript everywhere: typed variables, parameters and return values.
- One effect per script in `combat/effects/`, one status per script in `combat/statuses/`.
- Follow the official GDScript style guide; enable the editor's untyped-declaration warnings.

### 10.8 Working with Claude Code

`CLAUDE.md` at the repository root describes the architecture (autoloads, module boundaries, data-driven content), the folder layout, the naming rules and how to run the tests and the combat test scene. Claude Code is asked to follow the same rules as human contributors, and its changes go through the same pull request review. Generated art is reviewed manually before it is committed.

### 10.9 Tests

The test plugin is GUT, a Godot testing plugin. Unit tests cover the pure rules in `combat/logic/` and `combat/effects/`: sequence ordering, combinations, replay on extension, targeting after a death, block expiry and status durations. Tests live in `tests/` and run before merging.

### 10.10 First tasks to unblock the team

1. Create the repository with the layout above, `.gitignore`, `.gitattributes` and `CLAUDE.md`.
Note: gitignore should be updated for godot development
2. Implement the three autoloads with empty but typed interfaces.
3. Define the base resource classes: card, effect, enemy, enemy action, encounter, recipe, ingredient.
4. Set up the scene router with placeholder scenes for every scene in section 6, so the full flow can be clicked through on day one.
5. Install Dialogic and the test plugin.
6. Then split: combat, dungeon and perk scenes, bakery and intro can proceed in parallel.

## 11. Implementation spec

This section settles the details that Claude Code or any developer needs to build the prototype without guessing. It adds to the earlier sections and wins where they differ.

### 11.1 Combat rules, precise

- **Sugar** is a combat-only counter on the witch. It persists until the fight ends and resets between fights. There is no cap.
- A replayed card adds and spends Sugar every time it replays.
- A card that spends Sugar has an effect flag: **optional** (the default) or **required**. If Sugar is optional and the witch has none, only the Sugar bonus is skipped and the rest of the card still happens. A required effect fails entirely without Sugar. No starter or reward card uses required Sugar yet; the flag exists so designers can add such cards later.
- **Back-enemy targeting:** a card aimed at the back enemy hits whoever is last in line when fewer enemies remain, so it never fizzles.
- **All enemies dead:** if the last enemy dies mid-sequence, the remaining effects are skipped and the fight ends at once as a win.
- **Witch at zero health:** if the witch reaches 0 health during a replay, the fight ends at once as a loss, even if the rest of the sequence would have killed the last enemy.
- **Drawing:** if the draw pile runs out mid-draw, shuffle the discard pile into it and keep drawing. If both piles are empty, draw fewer cards.
- **Hand size:** there is no maximum hand size. The only limit is the start-of-turn refill, which tops the hand up to 5 and never discards.
- **Passing:** unplayed cards stay in hand.

### 11.2 Input and screen

- Design resolution is **1920 × 1080**, and Godot stretches it to any window or screen while keeping a 16:9 aspect ratio. Art should be authored at least at this size so it stays sharp on larger screens.
- **Mouse only** in the prototype. Cards are played by drag and drop, with a **double-click** on a card as a shortcut to play it.
- Menus and map nodes use plain mouse clicks.

### 11.3 Placeholder art

Everything starts as colored rectangles with text labels, so the whole game is playable before any art exists. A card is a box showing its name, cost, sacrifice value and effect text. Characters, enemies, backgrounds and icons are labeled colored blocks. All visuals go through a single reusable sprite or view component, so replacing a placeholder with real art means pointing it at a new image, with no logic changes.

### 11.4 Remaining specification work

The implementation agent works out the typed field lists for the base resource classes (enemy, enemy action, encounter, recipe, ingredient) in stage 1 and has them reviewed before stage 2. The card fields are fixed in section 7.7. The \*\*effect library is deliberately not specified here\*\*: the agent infers the needed effects (damage, block, heal, draw, Sugar, statuses and target rules) from the card, enemy and encounter definitions in sections 7.11 and 9. The effect system must stay flexible, so that new kinds of effect can be added later as one new script each, without changing existing code. Dialogic timelines (the intro, Obi's nudge in the bakery, Obi's defeat line, the campfire line) live in \`features/dialogue/timelines/\` as one file each, named after where they play, for example \`intro.dtl\`. Writers edit them without touching code; scenes only call a timeline by name through the dialogue manager.

### 11.5 Build order and acceptance criteria

Get any godot skill and tool you need while you work automatically.
Build in five stages. Do not start a stage until the previous one passes its checks. Hand the document to Claude Code one stage at a time. The implementation agent must test each stage thoroughly and itself before calling it done: run the unit tests, launch the game headless or in the editor, and drive it through the stage's flows automatically. Automated playthroughs must cover whole combats (win and loss, including long sequences with many replays and enemy cards), every node type in the dungeon, crafting in the bakery, and the full loop from New Game through the dungeon and back. A stage is finished only when there are no blocking bugs, no script errors or warnings in the log, no soft locks (a state with no valid action and no way out), and every checklist item below is verified. The agent reports what it tested and what it found, and keeps the test scripts in \`tests/\` so they can be re-run after later changes.

**Stage 1: Skeleton**

- [ ] Repository created with the layout from section 10.1, `CLAUDE.md`, `.gitignore` and `.gitattributes`.
- [ ] The three autoloads exist with typed interfaces: GameState, SceneRouter, EventBus.
- [ ] Base resource classes exist for card, effect, enemy, enemy action, encounter, recipe and ingredient.
- [ ] Placeholder scenes exist for every scene in section 6 and the SceneRouter can move between them.
- [ ] Dialogic and the test plugin are installed.

**Stage 2: Combat (playable from the combat test scene)**

- [ ] The combat scene builds itself from an encounter resource and the player's deck.
- [ ] The placeholder UI from section 7.8 is in place: hand, draw and discard piles, mana counter, sacrifice box, sequence column, battlefield, intent icons, health bars, end turn button.
- [ ] Drag and drop and double-click work, with the hover highlights from section 7.8.
- [ ] The sequence combination rule (ascending, same cost, same colour), the replay on every play, persistence across turns and breaking the sequence all work.
- [ ] Enemy turns add cards to the sequence; their cards disappear when the enemy dies; the other enemies shift forward.
- [ ] Block, statuses with counters, Sugar and all edge cases in section 11.1 behave as specified.
- [ ] Every activation plays its own very short animation and number popup.
- [ ] The starter deck and the three example enemies from section 7.11 are playable as data files, and unit tests cover the rules listed in section 10.9.

**Stage 3: Dungeon**

- [ ] The fixed five-level node map is drawn, with node icons visible in advance and forward-only movement.
- [ ] A run copies the deck at the start and discards the copy at the end.
- [ ] The campfire, cauldron and sacrifice altar scenes work as in section 8.4, each once per visit.
- [ ] After each combat win the player picks one of three reward cards, with rare cards appearing randomly.
- [ ] Each combat drops its ingredient bundle into GameState.
- [ ] Winning the final combat returns to the bakery; losing shows Obi's line and also returns to the bakery.

**Stage 4: Bakery**

- [ ] The 2D kitchen has the working table, the inventory button and the dungeon door.
- [ ] The recipe panel shows all four recipes, highlights missing ingredients, and crafting removes ingredients and adds the crafted good.
- [ ] The first and last combats always drop enough to craft at least a plain bun.

**Stage 5: Menu, intro and full playthrough**

- [ ] The main menu has New Game, which starts the intro.
- [ ] The intro scene plays the Dialogic timeline from section 6.2 and then loads the bakery.
- [ ] On the first bakery visit Obi suggests going to the dungeon through a Dialogic overlay.
- [ ] A full loop works from New Game through the dungeon and back to the bakery, with no scene reaching into another outside the SceneRouter, GameState and EventBus.


### 11.6 Final comments
You are the best game developer in the world. Don't stop until you are cofident the game is working and the combat is ok balanced. Always test but keep tests quick and iterate often. Make me proud!