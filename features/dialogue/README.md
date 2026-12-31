# Dialogue

No scene id (`SceneRouter.SCENES`).
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## `DialogueManager`

- `DialogueManager` wraps Dialogic: timelines, characters and portraits.
- The Dialogic style draws on canvas layer 20.
- Story beats in `data/story` decide which timeline plays when, and the `StoryDirector` autoload plays them.

## Portraits

- `PlaceholderPortrait` draws a coloured block plus the `PortraitFeatures` of its `look`: eyes, hats, hair, ears, tail.
- It is an export override in the `.dch`.
- With a `texture` it draws the art instead.
- `pixel_scale` draws pixel art at a whole multiple, with nearest filtering.
- The witch has six 64x80 expressions in `assets/art/characters/witch/portraits/`, drawn at 8x.
- They are the portraits neutral, happy, surprised, angry, sad and smug of `witch` and `witch_early`.
- The timelines name the portrait per line, as in `witch (sad): ...`.
- The shopkeeper (`blind_spirit`) has one 64x80 portrait, `default`, also at 8x: `assets/art/characters/blind_spirit/portraits/`.
