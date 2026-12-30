class_name RoomStage
extends Resource
## One row of the generation table: how a generated room looks from map level [member from_level] on, until the next row
## of the same scenario starts (see [GenerationSettings]). Every "how many" a designer may want to move is here. Ranges
## are rolled per room from its seed (x = least, y = most).

## The first map level (progression: how many rooms deep) this row applies to.
@export_range(1, 99) var from_level: int = 1

@export_group("Fights")
## Fights in the room: the guards of all its doors count as ONE fight, every other fight is an optional enemy.
@export var fights: Vector2i = Vector2i(4, 4)

@export_group("Props")
## Gathering spots in the room in all: one at the entrance, the feature's, the rest on side paths and in dead ends. The
## well is not counted. Fewer if the layout has fewer places.
@export var gather_spots: Vector2i = Vector2i(6, 6)
## Ingredients all the spots of the room give together. Each spot can be used [member GenerationSettings.spot_uses]
## times and gives one ingredient each time.
@export var gather_total: Vector2i = Vector2i(10, 10)
## Chance the room has a sacrificial well (it takes the place of one gathering spot). At most one well per room.
@export_range(0.0, 1.0, 0.05) var well_chance: float = 0.5
## How full the room is dressed with cosmetic props: scales the chance of every cosmetic slot (looks only).
@export_range(0.0, 3.0, 0.1) var cosmetic_density: float = 1.0

@export_group("Shape")
## Connector sections between the start of an exit door leg and its door bay.
@export var door_connectors: Vector2i = Vector2i(1, 3)
## Perk rooms: connector sections of the leg to the feature chamber (one of them is always a hub, so the way has a branch).
@export var feature_connectors: Vector2i = Vector2i(3, 5)
## Extra dead-end legs (chambers with gathering spots and optional enemies), on top of what the fight count needs.
@export var extra_legs: Vector2i = Vector2i(0, 2)
## Chance a connector is a hub (a branch) rather than a corridor or corner.
@export_range(0.0, 1.0, 0.05) var hub_chance: float = 0.35
## Perk rooms: chance the way to the feature has an optional enemy standing in a gate that closes it.
@export_range(0.0, 1.0, 0.05) var blocker_chance: float = 0.5
## Chance each exit leg has such a blocker too.
@export_range(0.0, 1.0, 0.05) var exit_blocker_chance: float = 0.2


## A number from [param bounds] (either order), from [param rng].
static func roll(bounds: Vector2i, rng: RandomNumberGenerator) -> int:
	return rng.randi_range(mini(bounds.x, bounds.y), maxi(bounds.x, bounds.y))
