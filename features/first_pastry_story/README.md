# First pastry story

Scene ids (`SceneRouter.SCENES`): `first_pastry_story`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## Narrative beat 4

- It plays once per save: the results screen of a first Pastry Time routes here instead of the bakery.
- The flag is `StoryFacts.FIRST_PASTRY_STORY_FLAG`, set when the scene opens.
- The debug menu's end game and Jump to day also set it.
- It plays the timeline `beat_pastry_first_storyboard` over eight pencil sketches (`assets/art/story/first_pastry/`).
- `tools/art/storyboard/build_pastry.sh` draws the sketches from `pastry.js`, apart from the intro's.
- It has a Skip button, and the bakery follows.
- It is registered with `SaveScenes` with the bakery as `continue_as` (ADR
  `the-first-pastry-time-ends-in-a-storyboard-scene-routed-by-a-save-flag-not-a-story-beat`).
