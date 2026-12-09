class_name EspressoBrew
extends RefCounted
## The espresso mini game's rules (PRD cafe-and-popularity FR-24, FR-26; ADR
## live-cafe-session-replaces-the-pre-resolved-shop-opening): node-free, no autoloads, the tunables
## ([BakerySettings]) and the drinks ([DrinkMenu]) injected. The overlay ([EspressoGame]) only shows the state and
## forwards the player's clicks and drops.
##
## One cup at a time goes through the [enum Stage]s: [method take_cup] puts a clean cup under the grinder (EMPTY);
## [method grind] fills it with grounds: the first click makes a single, the second a double; further clicks do
## nothing (the grinder caps at [constant MAX_SHOTS], it never wraps back to a single, so an extra click can never
## undo a double by surprise). Dropping the cup on the machine first loads its grounds into the portafilter
## ([method load_into_machine]: the empty cup waits on the machine's cup warmer), then places it under the
## portafilter ([method place_under_portafilter]). [method brew] starts the pour, which lasts
## [member BakerySettings.brew_pour_seconds] of [method advance] and ends by itself. [method result] then describes the
## drink and finds its [DrinkData] in the menu by shots and milk. [method trash] throws everything away (cup, grounds in
## the portafilter; in stage 4 the milk too) and the brew starts over from NONE.
##
## Stage 4 (milk, PRD FR-25) adds a jug beside the cup: fill, steam, pour onto a BREWED cup. The extension points are
## marked "Stage 4" below; nothing of it is implemented yet, so every result has no milk.

## Where the cup is.
enum Stage {
	NONE, ## No cup out (start, or after the trash).
	EMPTY, ## A clean cup under the grinder.
	GROUND, ## The cup holds grounds under the grinder: grounds() 1 (single) or 2 (double).
	LOADED, ## The grounds are in the portafilter; the empty cup waits on the cup warmer.
	PLACED, ## The cup stands under the portafilter, ready to brew.
	BREWING, ## The espresso pours ([method pour_ratio]).
	BREWED, ## The espresso is in the cup.
}

## Most grinds (shots) one cup takes: the second click makes a double, more clicks are ignored.
const MAX_SHOTS := 2


## A finished cup: its shots, its milk and the menu drink it matches (null when the menu has none).
class Result:
	extends RefCounted
	var shots: int = 0
	var milk: bool = false
	var drink: DrinkData = null

	## The matching drink's id, &"" when no menu drink matches.
	func drink_id() -> StringName:
		return drink.id if drink != null else &""


var _settings: BakerySettings
var _menu: DrinkMenu
var _stage: Stage = Stage.NONE
## Grounds in the cup (GROUND) or in the portafilter (LOADED onwards).
var _grounds: int = 0
var _pour_left: float = 0.0
var _pour_total: float = 0.0
## Stage 4: true once steamed milk was poured onto the brewed cup. Always false in stage 3.
var _milk: bool = false


## [param settings]: the tunables (null: BakerySettings defaults). [param menu]: the drinks a finished cup is matched
## against (null: an empty menu, so no cup matches a drink).
func _init(settings: BakerySettings = null, menu: DrinkMenu = null) -> void:
	_settings = settings if settings != null else BakerySettings.new()
	_menu = menu if menu != null else DrinkMenu.new()


#region Queries
func stage() -> Stage:
	return _stage


## Grounds of this cup: in the cup while GROUND, in the portafilter from LOADED on, the shots once brewed.
func grounds() -> int:
	return _grounds


## True while a cup is out (any stage but NONE).
func has_cup() -> bool:
	return _stage != Stage.NONE


## True when the player may drag the cup (to the machine or the trash): a cup is out and not pouring.
func can_drag_cup() -> bool:
	return _stage != Stage.NONE and _stage != Stage.BREWING


## True when the grinder takes another click (a cup can be taken, or the cup holds fewer than MAX_SHOTS grinds).
func can_grind() -> bool:
	return _stage == Stage.NONE or _stage == Stage.EMPTY or (_stage == Stage.GROUND and _grounds < MAX_SHOTS)


## True when the brew button works (the cup under a loaded portafilter).
func can_brew() -> bool:
	return _stage == Stage.PLACED


func is_brewing() -> bool:
	return _stage == Stage.BREWING


func is_finished() -> bool:
	return _stage == Stage.BREWED


## Share of the pour done, 0 before brewing to 1 brewed.
func pour_ratio() -> float:
	match _stage:
		Stage.BREWED:
			return 1.0
		Stage.BREWING:
			return clampf(1.0 - _pour_left / _pour_total, 0.0, 1.0) if _pour_total > 0.0 else 1.0
	return 0.0


## Seconds the pour lasts (from the settings).
func pour_seconds() -> float:
	return maxf(_settings.brew_pour_seconds, 0.0)


## Stage 4: true once milk was poured onto the cup (never in stage 3).
func has_milk() -> bool:
	return _milk


## The finished cup (shots, milk, the matching menu drink), null while nothing is brewed.
func result() -> Result:
	if _stage != Stage.BREWED:
		return null
	var out := Result.new()
	out.shots = _grounds
	out.milk = _milk
	out.drink = _menu.matching(_grounds, _milk)
	return out
#endregion


#region Commands
## Puts a clean cup under the grinder. Only when no cup is out.
func take_cup() -> bool:
	if _stage != Stage.NONE:
		return false
	_stage = Stage.EMPTY
	_grounds = 0
	_milk = false
	return true


## One click on the grinder: with no cup out it takes one first; then adds one grind (1 single, 2 double). False when
## nothing changed (the cup already holds MAX_SHOTS grinds, or it is not under the grinder any more).
func grind() -> bool:
	if _stage == Stage.NONE:
		take_cup()
	if _stage == Stage.EMPTY:
		_stage = Stage.GROUND
		_grounds = 1
		return true
	if _stage == Stage.GROUND and _grounds < MAX_SHOTS:
		_grounds += 1
		return true
	return false


## The cup with grounds was dropped on the machine: the grounds go into the portafilter, the empty cup waits on the
## cup warmer. Only from GROUND.
func load_into_machine() -> bool:
	if _stage != Stage.GROUND:
		return false
	_stage = Stage.LOADED
	return true


## The empty cup was put under the loaded portafilter. Only from LOADED.
func place_under_portafilter() -> bool:
	if _stage != Stage.LOADED:
		return false
	_stage = Stage.PLACED
	return true


## The cup was dropped anywhere on the machine: the next machine step (load from GROUND, place from LOADED). False
## when the machine has nothing to do with the cup now.
func drop_cup_on_machine() -> bool:
	if _stage == Stage.GROUND:
		return load_into_machine()
	if _stage == Stage.LOADED:
		return place_under_portafilter()
	return false


## The brew button: the pour starts. Only from PLACED.
func brew() -> bool:
	if _stage != Stage.PLACED:
		return false
	_pour_total = pour_seconds()
	_pour_left = _pour_total
	_stage = Stage.BREWING
	if _pour_total <= 0.0:
		_stage = Stage.BREWED
	return true


## Runs the pour by [param delta] seconds. Returns true when the pour finished during this call.
func advance(delta: float) -> bool:
	if _stage != Stage.BREWING:
		return false
	_pour_left -= maxf(delta, 0.0)
	if _pour_left > 0.0:
		return false
	_pour_left = 0.0
	_stage = Stage.BREWED
	return true


## The cup went into the trash bin: the cup, its grounds and the portafilter's grounds are thrown away (stage 4:
## the cup's milk too) and the brew is back to NONE. False when no cup is out or the cup is still pouring (it cannot
## move then, see [method can_drag_cup]).
func trash() -> bool:
	if _stage == Stage.NONE or _stage == Stage.BREWING:
		return false
	_stage = Stage.NONE
	_grounds = 0
	_pour_left = 0.0
	_pour_total = 0.0
	_milk = false
	return true

# Stage 4 extension points (PRD FR-25), not implemented yet:
# - the jug: fill_jug(amount) into [milk_fill_target_min, milk_fill_target_max]; steam(delta) raising the
#   temperature by steam_rise_per_second; stop_steaming() inside [steam_target_min_celsius, steam_target_max_celsius],
#   overshoot means redo; trash_jug() empties it.
# - pour_milk(): only on a BREWED cup with a steamed jug; sets _milk = true (latte art is unscored).
#endregion
