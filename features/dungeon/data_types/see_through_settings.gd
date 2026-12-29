class_name SeeThroughSettings
extends Resource
## When a giant pillar of the dungeon turns see-through, and how much. Its foot always stays solid.

## How solid a see-through pillar still is (0 = gone, 1 = solid).
@export_range(0.0, 1.0, 0.01) var alpha: float = 0.22
## How solid a gathering spot still is while it covers the witch.
@export_range(0.0, 1.0, 0.01) var spot_alpha: float = 0.4
## A spot covers her when it stands nearer to the camera than this many times its height (metres of ground), and no
## farther to the side than half its width.
@export_range(0.2, 3.0, 0.05) var spot_reach: float = 1.0
## Seconds it takes to turn see-through, and to come back.
@export_range(0.0, 2.0, 0.01) var fade_out_seconds: float = 0.2
@export_range(0.0, 2.0, 0.01) var fade_in_seconds: float = 0.4
## Seconds a pillar stays see-through after it hides nothing any more (against flicker).
@export_range(0.0, 3.0, 0.05) var hold_seconds: float = 0.3
## Seconds between two looks at what is hidden. Higher = cheaper, later to react.
@export_range(0.02, 1.0, 0.01) var check_seconds: float = 0.1
## An enemy, a gathering spot, a feature or a door counts only while the witch is this near to it, in metres.
@export_range(0.0, 40.0, 0.5) var near_metres: float = 7.0
## Metres a pillar is grown by when testing whether it hides something.
@export_range(0.0, 1.0, 0.01) var inflate: float = 0.1
## How many of a thing's nine sample points must be hidden for the pillar to turn see-through.
@export_range(1, 9) var min_samples: int = 2
## A pillar this close to the camera turns see-through too, in metres: it would fill the view.
@export_range(0.0, 5.0, 0.1) var camera_clearance: float = 0.8
## A giant column is drawn flat at its foot's distance from the camera: nearer than this (metres along the view) it would
## fill the view and turns see-through...
@export_range(0.0, 15.0, 0.25) var column_near_depth: float = 4.0
## ...when it is also no farther to the side than this times that distance.
@export_range(0.1, 2.0, 0.05) var column_near_spread: float = 0.8
## In a depth fight a column that stands this many metres behind the nearest fighter, or anywhere nearer to the camera,
## leaves completely, as does one that hides a fighter.
@export_range(0.0, 6.0, 0.25) var column_fight_margin: float = 1.0
