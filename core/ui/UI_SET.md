# The pixel-art UI set

Every frame, button, slot, bar and small icon of the game's UI comes from one set of small pixel drawings. It is baked into the
project theme, so a plain `Button` or `PanelContainer` already wears it. ADR `the-ui-is-one-pixel-art-set-baked-into-the-project-theme`.

## Building a screen with it

1. Use plain controls. `PanelContainer`, `Button`, `ProgressBar`, `HSlider`, `CheckBox`, `CheckButton`, `LineEdit`, `OptionButton`,
   `TabContainer`, `ScrollContainer` and the tooltip need nothing.
2. Need another kind? Set its name as `theme_type_variation` (tables below). Never make a `StyleBoxFlat` of your own.
3. Text takes its role from `TextStyle` (`TextHeading`, `TextSmall`...); never type a font or a size.
4. Put sizes and gaps on multiples of 4: one drawn pixel is 4 screen pixels (`UiSetBaker.PIXEL`). Never scale a piece.
5. A shape that changes while playing (a meter, a clock, a line between stars) is drawn with `PixelBatch`, below.

### Panels (`PanelContainer` or `Panel`)

| Kind | For |
| --- | --- |
| (none) | the normal wooden panel: popups, menus |
| `PanelLarge` | the same with wide edges, for a menu in the middle of the screen |
| `PanelSmall` | the same with narrow edges: HUD parts, tooltips |
| `PanelPage` | light paper, for what is read (dark text) |
| `PanelPageSlot`, `PanelPageSlotSelected` | a field on a page (solid paper, hides a drawing behind it), and the one something may be dropped on |
| `PanelPageRow`, `PanelPageRowSelected` | a line of a list on a page, with a rule under it |
| `PanelNight` | dark blue instead of paper: star map, hexes |
| `PanelSlot`, `PanelSlotSelected` | a place for one item, and the chosen one |
| `PanelCell`, `PanelCellSelected`, `PanelCellShort` | an icon in a row of icons: nothing round it, lit, or red because there is too little |
| `PanelBubble`, `PanelBubbleHappy`, `PanelBubbleSad` | speech bubbles; `SpeechBubble` in the cafe adds the tail |
| `PanelPlate` | see-through dark plate behind text that lies on the game |
| `PanelBadge` | the small see-through plate behind a number, an icon or a tag in a fight |
| `PanelBadgeSolid` | the same, not see-through: a number that must read over anything (what a play would do) |
| `PanelRing` | a white frame with nothing inside, tinted by who draws it (the sequence column's verdict) |
| `PanelHighlight` | a golden frame with nothing inside, round what a tour shows |

### Buttons

| Kind | For |
| --- | --- |
| (none), `ButtonSmall`, `ButtonHeading`... | calm: nearly every button; the name is the size of its text |
| `ButtonWarning` | cannot be undone, such as the "Yes" of `ConfirmPanel` |
| `ButtonGo` | the one thing to do next on this screen |
| `ButtonSmallWarning`, `ButtonTitleGo`... | size and kind together |

Every kind has normal, hover, pressed, disabled and focus.

### Bars (`ProgressBar`)

Plain is gold. `BarHealth` red, `BarExp` purple, `BarPopularity`, `BarGood` green, `BarMana` blue.

### Icons

`data/ui/ui_set/icons/<name>.tres`: pause, heart, ankh, bone, bag, coin, moon, clock, sequence, shield, more, tick, cross, blood_drop, and the rooms of the map (24x24): room_start, room_cauldron,
room_campfire, room_altar, room_shop, room_miniboss, room_final. Use one as the `icon` of a
`Button` or the `texture` of a `TextureRect` with `stretch_mode` Keep Centered, at its own size.

### Text on the game

A hint along the bottom is a `Label` in a `PanelPlate`; a prompt at a thing ("E: kitchen") is one in a `PanelSmall`. `WorldControls` has both.

### Shapes drawn in code

`PixelBatch` (`core/ui/pixel_batch.gd`) draws rects, frames, discs, rings, pies, polygons and lines in hard pixels of the same 4, all
of a control in one draw call: add the shapes in `_draw`, back to front, then `draw_on(self)`. Colours come by their palette name,
`PixelBatch.colour("Bakery warm dark")`; export the name (`*_colour`), not a `Color`. Redraw only when a whole pixel changes. A drawing
that only grows (latte art) adds each new piece to an `Image` with `stamp_on(image)` instead of drawing all of it again. ADR
`shapes-drawn-in-code-are-hard-pixels-in-one-batch-with-colours-by-palette-name`.

## The familiar's colours (fights)

A kind whose name ends in `Familiar` wears the colours of the familiar: `PanelFamiliar`, `PanelSmallFamiliar`, `PanelTightFamiliar` (upright columns), `PanelSlotFamiliar`,
`PanelSlotSelectedFamiliar`, `ButtonFamiliar`, `Button<Role>Familiar`, `BarFamiliar`. Set
`theme = FamiliarColours.theme_of(familiar_id)` on the root of the fight; everything else under it stays brown. Without that line
they show the colours of Obi.

A new familiar is one file, `data/ui/familiar_colours/<id>.tres` (`FamiliarColours`: the name of a palette ramp, the colour of
button text, the ramp of his cards and the colour of the number on them), then `tools/ui_set/bake.sh`.

The balls of health and mana (`LiquidBall`) and the two piles (`FightPile`) are loose drawings, not boxes: theme icons of the types
`FightBall` and `FightPile`, listed in `UiSetBaker.FIGHT_ICONS`. The liquids stay red and blue for every familiar.

## The pause button

`PauseButton` (`core/ui/pause_button/`) belongs to the `GameMenu` autoload: 80x72, 24 from the top, 36 from the right, in every
scene with the game menu. No scene places its own and nothing stands under it. What belongs in the top right corner ends at
`offset_right = -144` (`PauseButton.NEIGHBOUR_RIGHT`) and spans 24 to 96 from the top. The save cauldron
(`SaveIndicator`) shows below it, 176 to 280 from the top in the last 128 pixels, its bubbles rising in the gap: keep that free too. ADR
`one-pause-button-at-one-place-top-right`; `tests/integration/test_pause_button.gd` walks through the scenes.

## Changing the set

- The pieces are true-size drawings in `assets/art/ui/set/` and `assets/art/ui/icons/`, drawn by `tools/ui_set/draw_ui_set.gd`.
- `tools/ui_set/bake.sh` draws them, packs them enlarged into `assets/art/ui/atlas/<colours>.png`, imports, and writes
  `data/ui/base_theme.tres`, `data/ui/ui_set/` and the text style. Run it after any change; `test_ui_set` fails on a stale bake.
- A new piece: its drawing, its margins in `UiSetBaker.MARGINS`, and a kind in `apply_to_theme`.
- `UiSetBaker` owns the style boxes, icons and colours of the theme, `TextStyleBaker` the fonts and sizes. Either can run alone.
- The bake also writes the palette into the theme (type `Palette`) and the ink colours of the spell book's own theme
  (`features/bakery/grimoire/grimoire_theme.tres`), which holds text kinds only.
- Never draw in `assets/art/ui/atlas/` or edit `data/ui/ui_set/` and `base_theme.tres` by hand: they are generated.
- Hard pixels come from a `CanvasTexture` with nearest filtering inside each style box, so the text of the same control stays smooth.
