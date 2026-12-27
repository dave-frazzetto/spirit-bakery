# First pastry story

Scene ids (`SceneRouter.SCENES`): `first_pastry_story`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## What it owns

- Narrative beat 4: once per save (flag `StoryFacts.FIRST_PASTRY_STORY_FLAG`, set when it opens; the debug end game
  and Jump to day set it) the results screen of a first pastry time routes here instead of the bakery: timeline
  `beat_pastry_first_storyboard` over eight pencil sketches (`assets/art/story/first_pastry/`, drawn by
  `tools/art/storyboard/build_pastry.sh` from `pastry.js`, apart from the intro's),
- Skip button, then the bakery
- registered with `SaveScenes` as `continue_as` the bakery (ADR
  `the-first-pastry-time-ends-in-a-storyboard-scene-routed-by-a-save-flag-not-a-story-beat`)
