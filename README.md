# Spirit Bakery

A cosy-but-strange bakery game prototype (*Dave the Diver* meets *Slay the Spire*), made in Godot 4.7.
See `CLAUDE.md` for the layout, rules and how to run the game and the tests.

## Decision history

Architecture decisions are recorded with [arkouda](https://github.com/manuelmauro/arkouda) in `docs/adr/`
(product requirements in `docs/prd/`).

| Date | ADR | Decision |
| --- | --- | --- |
| 2026-11-30 | [feature-folders-and-autoloads](docs/adr/feature-folders-and-autoloads.md) | Feature folders and thin autoloads |
| 2026-11-30 | [scene-routing-payloads](docs/adr/scene-routing-payloads.md) | Scene routing with payloads and return-to-caller |
| 2026-11-30 | [effect-library-resources](docs/adr/effect-library-resources.md) | Effect library as CardEffect resources with source-relative targeting |
| 2026-11-30 | [dialogic-and-gut-plugins](docs/adr/dialogic-and-gut-plugins.md) | Dialogic 2 and GUT as pinned third-party plugins |
| 2026-11-30 | [placeholder-visuals-artview](docs/adr/placeholder-visuals-artview.md) | Placeholder visuals through ArtView |
