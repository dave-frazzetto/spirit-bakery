# Performance rules

The game must run at 60 frames a second in the browser of a simple laptop and of a phone. These rules hold for every change that
draws, moves or runs each frame. Numbers, method and history: `docs/performance/README.md`. ADR
`a-frame-has-a-budget-and-what-moves-or-covers-the-screen-pays-for-it`.

## What is dear and what is cheap (measured)

- **Dear:** anything that covers the whole screen (fog layers, bloom, noise in a shader, the 3D world under an overlay), because a
  sharp laptop screen has four times the pixels; many draw calls (every `_draw` shape can be one); a `SubViewport` redrawn every
  frame; a `_process` on every small thing.
- **Cheap:** small sprites and their frame animations. Birds, parasite eyes, stars, swaying grass and enemy frames cost next to nothing:
  never cut them for speed, look at the dear list first.

## Rules

1. **Nothing hidden works.** What cannot be seen does not animate, redraw or process: `visible = false` or alpha 0 is not enough
   while its `_process` runs. Stop it, and wake it when it shows.
2. **Nothing recomputes what did not change.** A `_process` that only places or checks something returns at once when its inputs (camera,
   owner, settings) are the same as last time; better a signal than a check every frame.
3. **A picture that fully hides the room turns the 3D off** (`Viewport.disable_3d`) and gives it back on every way out, as
   `EspressoGame` and `LevelReveal` do.
4. **A `SubViewport` is never left on `UPDATE_ALWAYS`.** A still picture is drawn once (`UPDATE_ONCE`) when it changes. The bakery's pot
   is the one moving picture drawn that way; no second one on the same screen.
5. **Many shapes, one draw.** Repeated things are a `MultiMesh` (3D) or a `ShapeBatch` (2D `_draw`), never a node or a draw call each.
6. **Full-screen see-through layers are counted:** at most 4 over each other on desktop, 3 in touch mode. A new one replaces an old one.
   Its mesh leaves out the parts where it is always clear, and its shader returns early where it draws nothing.
7. **No full-screen post effects** (bloom, blur, depth of field). A glow is a drawing (`GlowSprite`, art rules).
8. **Lights:** at most 4 lamps reaching the picture in a dungeon room (5 in a fight), 7 in the bakery, one sun, no shadows.
9. **Decorative extras have a touch-mode setting** in `TouchSettings` when they cost anything measurable.
10. **No work in the middle of play that can be done before:** first-use shaders go through the warm-up (dungeon README), room
    building keeps its per-launch caches.

## Budget

Measured with `tools/perf/web_bench.mjs` on the Intel MacBook Pro 13 (2017), the "simple laptop"; the witch standing still.

| Per frame | Laptop, 1920x1080 | Phone size, `--size 1688x780 --touch` |
| --- | --- | --- |
| Whole frame | 10 ms; 16.7 at 2880x1620 | 8 ms; 16.7 with `--throttle 4` |
| Scripts | 2 ms | 2 ms; 7 with `--throttle 4` |
| WebGL draw calls exploring / elsewhere / spell book | 200 / 280 / 410 | 160 / 320 / 410 |

What is over it today is listed in `docs/performance/README.md`: a change may not make those worse.

## When to measure

- **Measure before merging** a change that adds or changes: a shader or a layer over much of the screen, a light, a `SubViewport`, a
  `_process` on something there are many of, a new screen, or a new kind of animated thing. Build, then run the scenes it touches before and after
  (commands in `docs/performance/README.md`) and put both numbers in the PR. Other changes need no measurement.
- Compare only within one session and on mains power: the same build differs by up to 40% from day to day. Draw calls do not.
- Over the budget: make it cheaper, or let the owner choose. Never cut the look quietly.
- This Mac cannot tell a phone's frame rate. Only `?perf=1` on a real phone can.
