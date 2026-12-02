---
type: Architecture Decision Record
title: Web release to GitHub Pages with GitHub Actions
description: Every push to main runs a GitHub Actions workflow that imports the project with Godot 4.7.2, runs the unit tests, exports the threads-off Web preset through scripts/build_web.sh and deploys it to one GitHub Pages site; the build-date tagged zip is kept as a workflow artifact.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T14:55:48Z
status: stable
lifecycle: accepted
deciders: []
---

# Web release to GitHub Pages with GitHub Actions

## Status

Accepted

## Context

The quality-of-life SDD (`SDDs/5_quality_of_life.md`) asks for a web build of the game that is released automatically
whenever main changes, on a single page that every build overwrites, so the latest prototype can always be played in a
browser. The SDD named GitLab CI and GitLab Pages, but the repository lives on GitHub, so the user chose GitHub Actions and
GitHub Pages instead. GitHub Pages cannot send custom headers, so a build that needs `SharedArrayBuffer` (COOP/COEP
headers, i.e. Godot's threaded web template) would not start there. `.claude/CLAUDE.md` requires every build artifact to
carry its build date and time (`YYYYMMDD-HHMMSS`) and names `scripts/build_web.sh` as the build entry point, which did not
exist yet.

## Decision

- `.github/workflows/web-release.yml` runs on every push to `main` and on `workflow_dispatch`; pull requests into main run the build job only, without deploying. A `build` job checks out the
  repo (LFS objects restored from an `actions/cache` keyed on their ids, then `git lfs pull`), downloads the official Godot
  4.7.2 stable Linux binary and only the `web_nothreads_*` templates from the export template archive (both cached by
  version), imports the project twice (Dialogic's `project.godot` quirk), runs the fast unit tests
  (`tests/run_tests.sh`), exports through `scripts/build_web.sh`, uploads the tagged zip as a workflow artifact (30 days)
  and the site folder with `actions/upload-pages-artifact`. A `deploy` job publishes it with `actions/deploy-pages` to the
  `github-pages` environment: one site, https://dave-frazzetto.github.io/spirit-bakery/, overwritten by each build.
- A `concurrency` group `web-release` serialises releases without cancelling a run in progress, so a deploy is never cut
  off and the newest queued run follows.
- The `Web` preset in `export_presets.cfg` keeps `variant/thread_support=false`, so the page runs without COOP/COEP headers
  and no service-worker shim (coi-serviceworker) is needed.
- `scripts/build_web.sh [OUT_DIR]` is the one export path, for CI and for local builds (default output
  `../spirit-bakery-builds`, outside the repo). It exports the preset into `OUT_DIR/web/`, checks the exported files exist
  (Godot can exit 0 after a failed export), writes `version.txt` (build tag and commit) into the site and zips it as
  `spirit-bakery-web-<YYYYMMDD-HHMMSS>.zip`. The tag is shown in the workflow run summary.
- `tests/run_tests.sh` uses a portable `mktemp` template so it runs on Linux as well as macOS.

## Consequences

- Every merge to main is playable in the browser a few minutes later, with no manual export; the tag in `version.txt` and
  the run summary tell which build is live, and older builds stay downloadable as workflow artifacts for 30 days.
- A failing unit test or a failed export blocks the release, so the live page never moves to a broken build of that kind
  (integration tests are not run in CI; they stay a pre-merge step).
- Pages needs to be enabled with "GitHub Actions" as its source. A private repository on the free plan cannot use Pages:
  the repository has to be public or on a paid plan, otherwise the `deploy` job fails while the build and its artifact still
  succeed.
- The first run downloads the full 1.3 GB export template archive; later runs hit the cache. LFS bandwidth is spent only
  when LFS objects change.
- Upgrading Godot means changing `GODOT_VERSION` / `GODOT_RELEASE` in the workflow together with the local editor.
- Turning web threads on later would need the coi-serviceworker approach or another host that sends COOP/COEP headers.
