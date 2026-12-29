---
type: Architecture Decision Record
title: One shared camera settings resource with editor previews
description: Every FollowCamera reads data/world/camera_settings.tres (lens, tilt, distance, follow speed, fight framing); scenes add only an extra distance and focus shift; the camera is a @tool script that previews the game view in the editor, and each room layout holds an editor-only preview camera on its Spawn.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-09T13:58:55Z
status: stable
lifecycle: accepted
deciders: []
---

# One shared camera settings resource with editor previews

## Status

Accepted. Amended 2026-12-18 by the same ADR (slice 1): fights in the depth formation use a separate runtime `FightCameraRig` and `data/world/fight_camera_settings.tres`; `camera_settings.tres` still drives exploring, the shop front and the previews, which stay follow only. `FollowCamera` gained glides of rotation and field of view for the rig.

Amended 2026-12-28: the dungeon's cameras (`FollowCamera.exploring`) have their own group in the same file. They stand 10 m away on
desktop and 8 m in touch mode (the witch would be too small on a phone), and aim ahead of the witch when she walks up or down the
screen, more so down: the tilted camera sees little floor below her, and trailing behind her put her on the bottom edge. The
bakery and the shop front keep the shared `distance`. So the previews no longer all show one distance.

Amended 2026-12-29: the look-ahead down is the same as up (`look_ahead_down_seconds` = `look_ahead_up_seconds` = 0.25 s), no
longer 0.55 s; this replaces "more so down" above. The longer lead had to be given back when she stopped, and the view
slid back far enough to cause motion sickness. The owner chose to make south behave like the other directions, with no
fixed framing offset and no other follow speed. The cost: walking down she sees less floor below her than with the longer
lead, as much as when standing still. The two values stay separate tunables.

## Context

The 3D world camera (`FollowCamera`, `core/world/`) is used by every dungeon room (and the prologue, which runs in
`RoomWorld`) and by the shop front. Its tunables (pitch, distance, follow speed, focus offset, fight framing) were
`@export`s on the camera node, and `fov` was set per scene, so the game's camera lived in two `.tscn` files with the
shop overriding some values. The room layouts (`data/dungeon/rooms/*.tscn`) hold no camera at all: they are loaded
inside `RoomWorld` at runtime, so a designer editing a level could not see the game view without running the game.

## Decision

- `CameraSettings` (`core/data_types/camera_settings.gd`) holds the lens (fov, far), the follow view (pitch,
  distance, follow speed, focus offset) and the fight framing (frame rect, closest / farthest distance). The one
  instance is `data/world/camera_settings.tres`; `FollowCamera.settings` left empty means that file. The follow
  position formula lives on the resource (`follow_position`), so the game camera and the previews share it.
- A scene may only add its own difference on top: `FollowCamera.extra_distance` and `focus_shift` (the shop front:
  +2 m, focus 3.7 m further toward the room's front). Changing the shared values therefore moves every scene together.
- `FollowCamera` is a `@tool` script. In the editor it places itself where it would be with the witch standing on
  `editor_focus` (the floor point under it), and re-reads the settings every frame, so editing the `.tres` in the
  Inspector updates the view live. Select it and tick "Preview" in the 3D viewport to look through it.
- Every room layout has a `CameraPreview` child (a `FollowCamera` with `editor_only = true`, focus `Spawn`) that
  frees itself when the game runs; `RoomWorld`'s camera previews over the witch and the shop's over `WitchSpawn`.
- `PlaceholderBillboard` leans by the shared pitch when no camera is current (the editor), instead of its own copy.

## Consequences

- One file tunes the camera for the whole game, and a designer sees the result in any level without running it.
- A new room layout should get a `CameraPreview` too (copy it from another room); without one nothing breaks, it just
  has no preview.
- The editor preview shows the follow view at the spawn only; the fight framing still needs the game (or the Combat
  Test) to check, since it depends on where the fighters stand. The preview uses the editor viewport's aspect ratio,
  not the game's 16:9.
- Edits to the `.tres` while the game is running are not pushed into the running game: restart it.
- Moving the focus node (or changing the settings) moves the preview camera, so its saved transform in the `.tscn`
  changes on the next save; that transform is never used at runtime.
