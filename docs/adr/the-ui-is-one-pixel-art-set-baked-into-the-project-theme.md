---
type: Architecture Decision Record
title: The UI is one pixel-art set baked into the project theme
description: Every frame, button, slot, bar and small UI icon is a true-size pixel drawing in Bakery warm, enlarged 4 times into one atlas per set of colours and baked by UiSetBaker into base_theme.tres as plain controls and named kinds; fights recolour the kinds named Familiar from a FamiliarColours resource; TextStyleBaker keeps fonts and sizes
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-01T22:49:18Z
status: stable
lifecycle: accepted
deciders: []
---

# The UI is one pixel-art set baked into the project theme

## Status

Accepted. Builds on `text-style-is-one-resource-baked-into-the-project-theme`, which keeps every font and size.

## Context

The screens drew their own flat rounded boxes: about 40 scenes each typed a `StyleBoxFlat` with its own colours and corners. The
owner (Trello #200) wants the whole UI in pixel art, bakery brown everywhere, with fights in the colours of the familiar. Several
PRs restyle the screens one after another, so they need one shared contract first.

## Decision

- **Pieces** are true-size drawings (`assets/art/ui/set/`, `assets/art/ui/icons/`) in the palette's "Bakery warm" and a few accents,
  light from the top left, hard pixels. Frames are nine-patches. One drawn pixel is always 4 screen pixels of the 1920x1080 view.
- **The bake** (`tools/ui_set/bake.sh`, `UiSetBaker`) enlarges them into one atlas per set of colours and writes style boxes, icons
  and colours into `data/ui/base_theme.tres`. `TextStyleBaker` writes only fonts and sizes there, so each can be baked alone.
- **Plain controls already wear the set.** Other looks are theme type variations: panels (`PanelSmall`, `PanelPage`, `PanelSlot`...),
  buttons (`ButtonWarning`, `ButtonGo`, also per text role), bars (`BarHealth`, `BarExp`...). The list is `core/ui/UI_SET.md`.
- **Fights:** kinds ending in `Familiar` take a ramp of the palette named by a `FamiliarColours` resource
  (`data/ui/familiar_colours/<id>.tres`). Each familiar gets a small baked theme that overrides only those kinds; the root of the
  fight sets `theme = FamiliarColours.theme_of(id)`. Everything else under it stays brown.
- **Hard pixels beside smooth text:** the style boxes point to a `CanvasTexture` with nearest filtering, so the control's own filter,
  which its letters need, stays linear.

## Consequences

- A new screen needs no style of its own; a screen that still has one looks half old until its PR.
- Another familiar is one `.tres` and a bake. Another look of the whole UI is another set of drawings and a bake.
- The atlases and `data/ui/ui_set/` are generated and committed. `tests/unit/test_ui_set.gd` fails on a stale bake, a colour outside the
  palette, or a kind that does not exist.
- All pieces of one set share one picture, so boxes next to each other can be drawn together.
- Alternative not taken: small textures enlarged by the style box itself. `StyleBoxTexture` draws its margins at the size of the
  texture, so the corners would stay tiny.
