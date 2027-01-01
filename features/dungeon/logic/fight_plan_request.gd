class_name FightPlanRequest
extends RefCounted
## Input of [method FightFormation.plan]. Ground positions are Vector2(x, z).

var enemy_count: int = 1
## The boss size scale (1 for a normal group): multiplies enemy spacing, row and party gaps.
var size_scale: float = 1.0
var settings: FightLayoutSettings
## Where the formation would ideally be centred.
var preferred: Vector2 = Vector2.ZERO
## Where the first enemy stands and should stay (INF: anywhere): the formation is laid round it instead of [member preferred],
## and moves it only when the floor there is not free.
var enemy_stays_at: Vector2 = Vector2.INF
## Where the witch stands now; she must glide to her slot past no solid.
var witch_xz: Vector2 = Vector2.INF
var walkable: Array[Rect2] = []
var obstacles: Array[Rect2] = []
var solids: Array[Rect2] = []
