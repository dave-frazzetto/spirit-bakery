extends Node
## EventBus autoload: a small set of global signals so UI and systems can react
## without scenes knowing about each other (SDD 5.3).
##
## EventBus is the canonical channel for cross-feature listeners; the same-named
## signals on SceneRouter / DialogueManager are for their direct callers.
## Rules: only declare signals here, no state and no logic. Signals are named in
## the past tense. Emitters are documented next to each signal.

## Emitted by GameState when the Obols (permanent currency) change.
signal obols_changed(new_obols: int)
## Emitted by Popularity (core/day) when the shop-wide popularity (GameState.popularity) moves: the new value and the
## delta actually applied after clamping (PRD cafe-and-popularity FR-1). New Game emits it with delta 0.
signal popularity_changed(new_popularity: int, delta: int)
## Emitted by GameState when the ingredient inventory changes.
signal ingredients_changed()
## Emitted by GameState (after ingredients_changed) the first time an ingredient is added in this save
## (GameState.discovered_ingredients). The dungeon shows its first-time reveal.
signal ingredient_discovered(id: StringName)
## Emitted by GameState when the crafted goods inventory changes.
signal crafted_goods_changed()
## Emitted by GameState when the persistent deck changes.
signal deck_changed()
## Emitted by GameState when a story flag is set.
signal story_flag_changed(flag: StringName, value: bool)
## Emitted by the dungeon when a run starts / ends (win, defeat, abandon or going home early).
## GameState listens to run_started to lock the door for the rest of the day.
signal run_started()
signal run_ended(won: bool)
## Emitted by GameState when the compost bin changes (ingredients spoiled after a shift).
signal compost_changed()
## Emitted by GameState when the one-preparation-per-day lock changes.
signal shift_lock_changed(locked: bool)
## Emitted by GameState when the one-expedition-per-day door lock changes.
signal door_lock_changed(locked: bool)
## Emitted by UpgradeShop when the owned bakery upgrades (GameState.bakery_upgrades) change.
signal bakery_upgrades_changed()
## Emitted by GameState when the stars of a familiar change: stars bought or ranks spent (GameState.familiar_stars,
## familiar_stars_bought; StarChart buys, spends and respecs; New Game clears them).
signal familiar_stars_changed(familiar_id: StringName)
## Emitted by SceneRouter after a new scene became current.
signal scene_changed(scene_id: StringName)
## Emitted by DialogueManager when a timeline starts / ends.
signal dialogue_started(timeline: StringName)
signal dialogue_finished(timeline: StringName)
## Emitted by StoryDirector when a story beat starts / ends (its id). Finished is emitted even when the beat was
## cut short by StoryDirector.cancel().
signal story_beat_started(beat_id: StringName)
signal story_beat_finished(beat_id: StringName)
## Emitted by StoryDirector at the peak of a teleport flash: the host hides the witch and Obi.
signal story_teleported
## Emitted by the GameMenu autoload when the in-game menu opens (the tree is paused).
signal game_menu_opened()
## Emitted by the GameMenu autoload when the in-game menu closes: [param resumed] is true for Resume / Esc, false when
## it closes for a scene switch or a scene action (the scene must not restart its clock).
signal game_menu_closed(resumed: bool)
## Emitted by SaveGame after the save file was written / when writing it failed (the reason names the autosave moment,
## for example &"fight_end"), and when the save was deleted (New Game, the debug menu, or a discarded old save).
signal game_saved(reason: StringName)
signal save_failed(reason: StringName)
signal save_deleted()
