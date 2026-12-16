---
type: Architecture Decision Record
title: Web previews of branches under preview on GitHub Pages
description: Open PRs labelled preview are published at /spirit-bakery/preview/<name>/ next to main by a Web deploy workflow that runs from main and reassembles the whole Pages site from the Web release zips; previews keep their own save file
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-16T14:50:26Z
status: stable
lifecycle: accepted
deciders: []
---

# Web previews of branches under preview on GitHub Pages

## Status

Accepted

## Context

The owner plays the game on a phone through the web build. A design experiment (Moonlight as a currency) lives on a
branch that must not merge into `main` yet, but it needs the same phone-playable build. GitHub Pages hosts one site per
repository, and `actions/deploy-pages` replaces the whole site on every deploy, so a second workflow deploying a branch
would wipe main (and main's deploy would wipe the branch). The `github-pages` environment also only allows deployments
from `main`.

## Decision

- `Web release` (`.github/workflows/web-release.yml`) only builds now: on pushes to `main`, pull requests into `main` and
  `workflow_dispatch` it exports the tagged zip as a workflow artifact (90 days for main builds, 30 for PR builds). It no
  longer uploads a Pages artifact or deploys (this amends web-release-to-github-pages-with-github-actions).
- A new `Web deploy` workflow (`.github/workflows/web-deploy.yml`) runs after every `Web release` run and on
  `workflow_dispatch`. It always runs from `main`'s copy of the file, so it may deploy to `github-pages`. Adding the
  `preview` label triggers a PR build (`Web release` listens to `labeled`, building only for that label), whose
  completion deploys; `pull_request_target` is not used (it failed to start, and it needs no PR trust at all this way).
  The deploy publishes the exact run that triggered it (the run list can lag behind a run that has just finished). It reassembles the whole site each time: the latest successful main build at the
  root, and the latest successful build of each open same-repo PR labelled `preview` under `preview/<name>/` (`<name>`
  is the branch without its `slice-N-` / `fix-` prefix), plus `preview/index.html` listing them. It skips runs that
  change nothing (failed builds, builds of unlabelled PRs).
- The `preview` label is the gate; PR code never runs in the deploy workflow, only its exported files are published.
- Every page of the origin shares one browser storage, so `SaveFile.path()` on the web reads the page URL once: under
  `/preview/<name>/` the save is `user://save_<name>.json`, so a preview never reads or overwrites the main save.

## Consequences

- To try a branch on a phone: open a PR into `main` (a draft is fine), add the `preview` label; it appears at
  https://dave-frazzetto.github.io/spirit-bakery/preview/<name>/ after its build. Closing the PR or removing the label
  removes it at the next deploy (any build of main or of a labelled PR, or `Web deploy` run by hand).
- A preview build must keep the root's relative asset paths (the Godot export does) and stay under the 1 GB Pages limit
  together with main (about 60 MB per build).
- If main has no unexpired build zip (no push to main for 90 days), the deploy fails instead of wiping the site; push to
  main or run `Web release` on main.
- A PR whose build fails keeps no preview until a build succeeds.
