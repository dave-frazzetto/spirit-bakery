class_name BakeryUpgrade
extends Resource
## One bakery upgrade bought with Obols (PRD bakery-day-loop FR-12, FR-15). One `.tres` per upgrade in
## `data/bakery/upgrades/`, listed in `data/bakery/upgrade_catalog.tres`. Each is bought once; owned ids live in
## `GameState.bakery_upgrades`. Effects of every owned upgrade are summed by [BakeryModifiers].

## Stable id stored in GameState.bakery_upgrades. Never change after release.
@export var id: StringName = &""
@export var display_name: String = "Upgrade"
## Off: the upgrade never reaches players: hidden from the spell book's Upgrades pages and the debug menu's end game,
## and dropped from a save on load. The debug menu still lists it as "(inactive)" and can grant it; while owned its
## effects apply. Mirrors [member CardData.active] (ADR cards-have-an-active-switch).
@export var active: bool = true
@export_multiline var description: String = ""
## Card icon; the placeholder colour is shown when empty.
@export var icon: Texture2D
@export var placeholder_color: Color = Color(0.8, 0.7, 0.5)
## Price in Obols.
@export_range(0, 9999) var cost: int = 100
## Upgrade ids that must all be owned before this one is shown in the shop.
@export var requires: Array[StringName] = []

@export_group("Effects")
## Recipe slots added to tonight's bake plan (PRD bake-plan-slots: the Second Oven).
@export_range(0, 6) var extra_plan_slots: int = 0
## Pastries added to every filled recipe slot of a bake (the Stand Mixer, switched off: a placeholder effect until it
## gets a new one).
@export_range(0, 20) var extra_pastries_per_slot: int = 0
## Ingredients no longer spoil into the compost after the night shift.
@export var ingredients_never_spoil: bool = false
## The espresso machine stands behind the shop front's counter: the witch brews drinks in its mini game (PRD
## cafe-and-popularity FR-23).
@export var unlocks_espresso_machine: bool = false
## The milk station of the espresso mini game works: fill, steam and pour oat milk for cappuccinos (PRD
## cafe-and-popularity FR-25).
@export var unlocks_milk_steamer: bool = false
## The kitchen garden appears: each morning it turns compost into ingredients (GardenConfig).
@export var unlocks_garden: bool = false


func is_active() -> bool:
	return active
