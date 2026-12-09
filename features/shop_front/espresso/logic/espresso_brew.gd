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
## drink and finds its [DrinkData] in the menu by shots and milk. [method trash] throws the cup away (cup, grounds in
## the portafilter, the cup's milk; never the jug) and the brew starts over from NONE.
##
## [br][br]Stage 4 (milk, PRD FR-25), only when built with [code]milk_steamer[/code] (the Milk Steamer upgrade owned;
## without it every milk command does nothing and the brew plays exactly as stage 3): a jug beside the cup goes
## through the [enum Milk] states, independently of the cup.
## [br]- EMPTY: [method start_fill] pours oat milk from the carton (POURING); [method advance] raises
## [method fill_level] by [member BakerySettings.milk_fill_per_second]. Passing
## [member BakerySettings.milk_fill_target_max] spills it at once (RUINED, overfilled). [method stop_fill] inside
## [code][milk_fill_target_min, milk_fill_target_max][/code] makes FILLED; below the min the jug stays EMPTY with
## its milk, to be topped up.
## [br]- FILLED: [method start_steam] (STEAMING) raises [method temperature] from
## [member BakerySettings.milk_start_celsius] by [member BakerySettings.steam_rise_per_second] on [method advance].
## Passing [member BakerySettings.steam_target_max_celsius] is overshoot (RUINED, scalded). [method stop_steam]
## inside the target range makes STEAMED; below it the jug stays FILLED, warm, to steam again.
## [br]- STEAMED: [method pour_milk] onto a BREWED cup without milk gives the cup its milk ([method has_milk]; the
## result now matches a milk drink) and opens the latte art step ([method is_art_pending]); the jug is empty again.
## The latte art is unscored: [method confirm_art] only ends the step (a finished cup with milk is a finished drink
## either way, FR-26).
## [br]- RUINED: only [method trash_jug] helps. [method trash_jug] empties the jug at any state but POURING or
## STEAMING (back to EMPTY) and never touches the cup; [method trash] (the cup) throws the cup's milk away with it but
## leaves the jug alone.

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

## The milk jug (stage 4), see the class doc.
enum Milk {
	EMPTY, ## No milk, or too little to steam (below the fill target zone).
	POURING, ## Oat milk flows from the carton into the jug.
	FILLED, ## Fill inside the target zone; cold or not hot enough yet.
	STEAMING, ## The steam wand heats the milk.
	STEAMED, ## Steamed inside the target range: ready to pour onto a brewed cup.
	RUINED, ## Overfilled or scalded: trash the jug and redo.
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
## Stage 4: true once steamed milk was poured onto the brewed cup. Always false without the steamer.
var _milk: bool = false
## Stage 4: the latte art step is open (milk just poured, not confirmed yet).
var _art_pending: bool = false
var _milk_steamer: bool = false
var _jug: Milk = Milk.EMPTY
var _fill: float = 0.0
var _temperature: float = 0.0


## [param settings]: the tunables (null: BakerySettings defaults). [param menu]: the drinks a finished cup is matched
## against (null: an empty menu, so no cup matches a drink). [param milk_steamer]: the Milk Steamer is owned (stage 4:
## the jug works); false plays stage 3.
func _init(settings: BakerySettings = null, menu: DrinkMenu = null, milk_steamer: bool = false) -> void:
	_settings = settings if settings != null else BakerySettings.new()
	_menu = menu if menu != null else DrinkMenu.new()
	_milk_steamer = milk_steamer
	_temperature = _settings.milk_start_celsius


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


## True when the milk station works (the Milk Steamer is owned).
func has_milk_steamer() -> bool:
	return _milk_steamer


## The jug's state (EMPTY without the steamer).
func jug() -> Milk:
	return _jug


## Milk in the jug, 0 empty to 1 full.
func fill_level() -> float:
	return _fill


## The jug's milk temperature in Celsius.
func temperature() -> float:
	return _temperature


## True when the jug was ruined by overfilling (false when it was scalded, or is not ruined).
func is_overfilled() -> bool:
	return _jug == Milk.RUINED and _fill > _settings.milk_fill_target_max


## True while the latte art step is open (milk poured, art not confirmed).
func is_art_pending() -> bool:
	return _art_pending


## True when the jug may be dragged (to the cup or the trash): the steamer is owned and the milk is not flowing or
## steaming.
func can_drag_jug() -> bool:
	return _milk_steamer and _jug != Milk.POURING and _jug != Milk.STEAMING


## True when steamed milk can go onto the cup now: a BREWED cup without milk and a STEAMED jug.
func can_pour_milk() -> bool:
	return _milk_steamer and _jug == Milk.STEAMED and _stage == Stage.BREWED and not _milk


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
	_art_pending = false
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


## Runs the espresso pour and the milk (carton pouring, steaming) by [param delta] seconds. Returns true when a
## state changed by itself during this call (the espresso pour finished, the jug overflowed or the milk scalded).
func advance(delta: float) -> bool:
	var step: float = maxf(delta, 0.0)
	var changed: bool = _advance_milk(step)
	if _stage != Stage.BREWING:
		return changed
	_pour_left -= step
	if _pour_left > 0.0:
		return changed
	_pour_left = 0.0
	_stage = Stage.BREWED
	return true


func _advance_milk(step: float) -> bool:
	match _jug:
		Milk.POURING:
			_fill = minf(_fill + _settings.milk_fill_per_second * step, 1.0)
			if _fill > _settings.milk_fill_target_max:
				_jug = Milk.RUINED
				return true
		Milk.STEAMING:
			_temperature += _settings.steam_rise_per_second * step
			if _temperature > _settings.steam_target_max_celsius:
				_jug = Milk.RUINED
				return true
	return false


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
	_art_pending = false
	return true


## Stage 4: the oat milk carton starts pouring into the jug. Only from EMPTY (a first fill or a top-up).
func start_fill() -> bool:
	if not _milk_steamer or _jug != Milk.EMPTY:
		return false
	_jug = Milk.POURING
	return true


## Stage 4: the carton stops pouring: FILLED inside the target zone, EMPTY (top up) below it. False when it was not
## pouring (e.g. it already overflowed).
func stop_fill() -> bool:
	if _jug != Milk.POURING:
		return false
	_jug = Milk.FILLED if _fill >= _settings.milk_fill_target_min else Milk.EMPTY
	return true


## Stage 4: the steam wand starts heating the jug. Only from FILLED.
func start_steam() -> bool:
	if _jug != Milk.FILLED:
		return false
	_jug = Milk.STEAMING
	return true


## Stage 4: the steam wand stops: STEAMED inside the target range, FILLED (steam again) below it. False when it was
## not steaming (e.g. the milk already scalded).
func stop_steam() -> bool:
	if _jug != Milk.STEAMING:
		return false
	_jug = Milk.STEAMED if _temperature >= _settings.steam_target_min_celsius else Milk.FILLED
	return true


## Stage 4: the steamed jug was dropped on the cup: the cup gets its milk and the latte art step opens; the jug is
## empty again. Only when [method can_pour_milk].
func pour_milk() -> bool:
	if not can_pour_milk():
		return false
	_milk = true
	_art_pending = true
	_empty_jug()
	return true


## Stage 4: the latte art is done (unscored). Only while the step is open.
func confirm_art() -> bool:
	if not _art_pending:
		return false
	_art_pending = false
	return true


## Stage 4: the jug went into the trash bin: its milk is thrown away (EMPTY, fresh and cold); the cup is untouched.
## False with nothing to throw away, or while the milk flows or steams.
func trash_jug() -> bool:
	if not can_drag_jug() or (_jug == Milk.EMPTY and _fill <= 0.0):
		return false
	_empty_jug()
	return true


func _empty_jug() -> void:
	_jug = Milk.EMPTY
	_fill = 0.0
	_temperature = _settings.milk_start_celsius
#endregion
