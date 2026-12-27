# Dialogue

No scene id (`SceneRouter.SCENES`).
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## What it owns

- `DialogueManager` over Dialogic: timelines, characters, portraits:
  - `PlaceholderPortrait`: a coloured block plus the `PortraitFeatures` of its `look` (eyes, hats, hair, ears, tail),
    an export override in the `.dch`
  - with a `texture` it draws the art,
  - `pixel_scale` draws pixel art at a whole multiple with nearest filtering: the witch's six 64x80 expressions
    (`assets/art/characters/witch/portraits/`, portraits neutral / happy / surprised / angry / sad / smug of `witch`
    and `witch_early`, named per line in the timelines, `witch (sad): ...`) at 8x
- style (Dialogic on canvas layer 20).
- Which timeline plays when is decided by story beats in `data/story`, played by the `StoryDirector` autoload
