---
type: Architecture Decision Record
title: 'License: GPL-3.0 for code, CC BY-SA 4.0 for assets'
description: The code is licensed under the GNU GPL v3.0 or later (LICENSE) and the non-code assets (art, audio, fonts, story and dialogue, design docs) under CC BY-SA 4.0 (LICENSE-ASSETS.md); vendored addons keep their MIT licenses.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T15:09:23Z
status: stable
lifecycle: accepted
deciders: []
---

# License: GPL-3.0 for code, CC BY-SA 4.0 for assets

## Status

Accepted

## Context

The repository was made public (also so the web build can be served from GitHub Pages) and had no license, which means
nobody could legally reuse anything. The owner wants a simple copyleft license: anyone who distributes the game or a
modified version must keep it open. Code licenses fit media (art, music, writing) poorly, and the game mixes code with
generated audio, placeholder art, Dialogic timelines and design documents.

## Decision

- Code: GNU General Public License v3.0, "or any later version" (`LICENSE`, SPDX `GPL-3.0-or-later`). Chosen over
  AGPL-3.0 (its network clause is stricter than needed) and MPL-2.0 (weak, per-file copyleft).
- Non-code assets: Creative Commons Attribution-ShareAlike 4.0 International (`LICENSE-ASSETS.md`, `CC-BY-SA-4.0`), the
  share-alike counterpart for media: art and images, `assets/audio/` music and sounds, fonts made for the game, story and
  dialogue in `features/dialogue/`, and the design documents in `SDDs/` and `docs/`.
- Third-party addons (`addons/dialogic/`, `addons/gut/`) keep their own MIT licenses, which are GPL-compatible.

## Consequences

- Anyone can play, study, modify and redistribute the game; redistributed or modified versions must stay open under the
  same terms, with credit for the assets.
- Hosting a modified build on a website without sharing its source is allowed by the GPL (no network clause).
- Third-party assets added later must be compatible (e.g. CC0, CC BY, CC BY-SA, MIT) and be listed with their license in
  `LICENSE-ASSETS.md`.
