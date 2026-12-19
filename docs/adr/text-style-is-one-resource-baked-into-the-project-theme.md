---
type: Architecture Decision Record
title: Text style is one resource baked into the project theme
description: One font family (Alegreya) and seven text size roles in data/ui/text_style.tres, edited in the editor scene tools/text_style/text_style.tscn with a live preview; saving it bakes the project theme, the spell book theme and the Dialogic style; scenes name a role through a theme type variation, never a number; letters are drawn at 2x with mipmaps instead of MSDF; amends readability-bigger-text-and-cards-on-every-platform
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T14:49:42Z
status: stable
lifecycle: accepted
deciders: []
---

# Text style is one resource baked into the project theme

## Status

Accepted

## Context

The game used two font families (Godot's built-in one, IM Fell English in the spell book and on LEVEL UP) and 28 text
sizes typed into about 70 scenes, so trying another font meant editing all of them. Dialogic ignores the project theme
and Label3D takes no theme variation. The tilted hand fan also showed that letters must survive rotation and scaling.

## Decision

- One family, Alegreya (regular, italic, bold, bold italic), and seven roles: small 22, body 24, button 28, heading 34,
  title 44, banner 64, huge 120, times one overall scale (1.15: Alegreya looks small for its size). Heading and up are
  bold. The spell book uses the italic for titles, recipe names, notes, warnings, ribbons and the cover.
- They live in one `TextStyle` resource, `data/ui/text_style.tres`, shown and edited by the `@tool` scene
  `tools/text_style/text_style.tscn`. Saving that scene bakes them (`TextStyleBaker`) into `base_theme.tres`,
  `grimoire_theme.tres` and the Dialogic style, and sets the import options of the font files.
- Scenes name a role with a theme type variation (`TextHeading`, `TextBodyBold`, `ButtonSmall`, `RichSmall`); code that
  draws text asks `TextStyle.px(role)`; 3D text is a `WorldText`. `LabelSettings` are not used: they bypass the theme.
- Fonts are drawn at twice their size with mipmaps, and the default canvas filter is linear with mipmaps.
- `tests/unit/test_text_style.gd` fails on a font or size typed into a scene or script, and on a stale bake. Labels of
  placeholder art keep their own sizes.

## Alternatives

- Filling the theme at runtime from an autoload: nothing to bake, but every other scene would show the wrong text in
  the editor.
- MSDF fonts: sharp at any scale, but they drew specks round Alegreya's serifs, limit the outline width, and
  cost several milliseconds per new letter, which is worst on phones.
- The spell book theme inheriting the fonts from the project theme: Godot's lookup stops at the project theme's default
  font before it reaches the role, so the bake writes them into that theme as well.

## Consequences

- Another font: put the files on the Text Style scene, save, look at the preview.
- A new Label needs no size; a new text that needs another size takes the nearest role.
- The size targets of `readability-bigger-text-and-cards-on-every-platform` are replaced by the roles; its card sizes stay.
