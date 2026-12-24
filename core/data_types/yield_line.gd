class_name YieldLine
extends RefCounted
## One results line: one filled recipe slot of the plan and the zone its timing bar landed on (PRD bake-plan-slots,
## PRD pastry-time-timing-bar).

var recipe: RecipeData
## Pastries planned in the slot.
var base: int = 0
## Bonus pastries from a Good or Perfect press.
var bonus: int = 0
## Pastries added by bakery upgrades (BakeryModifiers.extra_pastries_per_slot).
var upgrade_bonus: int = 0
## Where the slot's bar was stopped ([enum TimingBarData.Zone]).
var zone: TimingBarData.Zone = TimingBarData.Zone.NORMAL


func _init(p_recipe: RecipeData = null, p_base: int = 0, p_bonus: int = 0,
		p_zone: TimingBarData.Zone = TimingBarData.Zone.NORMAL) -> void:
	recipe = p_recipe
	base = p_base
	bonus = p_bonus
	zone = p_zone


## Pastries added to the inventory for this line.
func total() -> int:
	return base + bonus + upgrade_bonus


## True when the whole line is jinxed (the bar stopped on the red zone), upgrade pastries included.
func is_jinxed() -> bool:
	return zone == TimingBarData.Zone.JINXED
