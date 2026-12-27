# Intro

Scene ids (`SceneRouter.SCENES`): `intro`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## What it owns

- `intro` timeline with a Skip button, sets flag `intro_seen`, then the bakery (reached from the prologue)
