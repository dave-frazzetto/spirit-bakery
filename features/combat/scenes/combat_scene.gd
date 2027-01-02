class_name CombatScene
extends Control
## The combat scene (SDD 7.8): presents a [CombatEngine] and forwards input to it. The engine resolves
## every action instantly and records [CombatEvent]s; this scene plays them back one beat at a time
## (a [CombatViewState] mirrors what is shown so far) and blocks input meanwhile. Logic never waits on
## presentation.
##
## Test API (same code paths as the UI): [method play_hand_card], [method sacrifice_hand_card],
## [method end_turn], [method begin_drag] / [method drag_to] / [method drop_at], [method get_engine],
## [method is_animating], [method wait_until_idle], [method set_instant], [method get_outcome_preview],
## [method get_mana_pool], [method get_aimed_enemy], [method get_enemy_drop_point], [method touch_tap_intent_at].
##
## Chain aim (PRD dream-deck): dragging a hand card out of the hand shows an [AimArrow] (one fixed colour) from
## the card, which stays lifted in its slot, to the pointer; over an enemy (its body, or its badge column and actor
## in overlay mode) the arrowhead snaps to it and releasing aims the play, and so the whole replay, at that enemy.
## Releasing on the sequence column or double clicking keeps the current aim, which a small chevron in the arrow
## colour shows over the aimed enemy (from the playback, never ahead of it).
## Payload (SceneRouter): KEY_COMBAT_REQUEST, optional [constant KEY_INSTANT], [constant KEY_AUTO_RETURN],
## [constant KEY_SETTINGS] and [constant KEY_STAGE].
##
## Overlay mode (Explorable Abyss SDD 7): with a [CombatStage] in the payload the scene is an overlay over the
## live world (the caller gets it from [method SceneRouter.instantiate]). It draws no background and no
## battlefield: every combatant gets a badge-only [CombatantView] that follows [method CombatStage.get_screen_anchor]
## each frame, and attacks, hits and deaths are acted out by the stage. The card UI is unchanged. At the end
## it shows a short Victory / Defeat banner, emits [signal combat_finished] and never routes.

## Emitted once when the fight is over and the banner has been dealt with, with the result for the caller.
signal combat_finished(result: CombatResult)
## Emitted once when the rules have settled the fight as lost (a win at 0 health counts as a loss), before any of it is
## shown: the host makes the defeat final here, so nothing done during the playback or the banner can undo it.
signal fight_lost
## The hit that kills the witch just landed on screen, before the rest of the playback and the Defeat banner.
signal witch_fell
## Emitted each time a batch of events has been fully played back.
signal playback_finished

## Payload key (bool): play back instantly, no tweens or waiting (tests).
const KEY_INSTANT := &"combat_instant"
## Payload key (bool): when false the scene stays after the fight instead of routing back (tests).
const KEY_AUTO_RETURN := &"combat_auto_return"
## Payload key ([CombatSettings]): rules to fight with instead of `data/combat/combat_settings.tres` (tests, debug).
const KEY_SETTINGS := &"combat_settings"
## Payload key ([CombatStage]): play as an overlay over a world that acts the fight out (see the class doc).
const KEY_STAGE := &"combat_stage"
## Optional [CardFlightSettings] payload key (scene tests pass their own; default: data/combat/card_flight_settings.tres).
## Optional payload: true / false forces the "Disable camera movements" setting (tests); else [PlayerSettings].
const KEY_CAMERA_MOTION_DISABLED := &"combat_camera_motion_disabled"
const KEY_FLIGHT_SETTINGS := &"combat_flight_settings"
## Payload key (Dictionary, the host's story context: [StoryTriggers] keys): when present, a play that links a
## card to the previous one announces [constant StoryTriggers.SEQUENCE_LINKED] to the StoryDirector with it, a play
## that locks Moonlight announces [constant StoryTriggers.MOONLIGHT_SPENT] after it, and input waits for their beats.
## Absent (tests, combat test, debug): combat fires nothing.
const KEY_STORY_CONTEXT := &"combat_story_context"
## Payload key (int, a [enum MoonlightOnboarding.Mode]): whether the Moonlight meter is shown (VISIBLE = 0), hidden
## (HIDDEN = 1) or revealed with Obi's lines at the start of the fight (REVEAL = 2; the scene calls
## [method MoonlightOnboarding.mark_done] when the reveal ends). Absent (tests, combat test, sims): VISIBLE.
const KEY_MOONLIGHT_METER := MoonlightOnboarding.KEY_METER
const MOONLIGHT_REVEAL_SETTINGS: MoonlightRevealSettings = preload("res://data/combat/moonlight_reveal_settings.tres")
const HAND_CARD_SCENE: PackedScene = preload("res://features/combat/scenes/hand_card.tscn")
const COMBATANT_SCENE: PackedScene = preload("res://features/combat/scenes/combatant_view.tscn")
## Obi's copy of the sequence-length VFX (same tiers as the sequence column).
const PAW_BUTTON_SCENE: PackedScene = preload("res://features/combat/scenes/paw_button.tscn")
const OBI_JUICE_SCENE: PackedScene = preload("res://features/combat/scenes/juice/sequence_juice.tscn")
## The mana pool: dropping a hand card there sacrifices it for mana.
const ZONE_SACRIFICE := &"sacrifice"
const ZONE_SEQUENCE := &"sequence"
## Prefix of the per-enemy drop zones ("aim_0", "aim_1", ... by encounter index): dropping there aims the play.
const ZONE_AIM_PREFIX := "aim_"
## Playback speed choices cycled by the speed button; 0 means instant.
const SPEED_CHOICES: Array[float] = [1.0, 2.0, 4.0, 0.0]

## Seconds one animation beat lasts at speed 1 (SDD 7.8: about 0.2 s).
@export_range(0.0, 2.0) var beat_seconds: float = 0.2
## Multiplier on playback speed (2 = twice as fast).
@export_range(0.25, 16.0) var playback_speed: float = 1.0
## Skip all tweens and waits (automated tests, fast simulation).
@export var instant: bool = false
## How long the Victory / Defeat banner stays before the scene returns (a click skips it).
@export_range(0.0, 10.0) var banner_seconds: float = 1.6
## How many beats the "turn over" notice stays when the turn ends by itself (no playable cards).
@export_range(0.0, 40.0) var turn_notice_beats: float = 7.0
## How many beats a damage/heal/status popup stays on screen.
@export_range(0.5, 20.0) var popup_beats: float = 4.0
## Route back to the caller when the fight is over.
@export var auto_return: bool = true
## Fight used when no payload arrives (F6) or the request has no encounter.
@export var default_encounter: EncounterData
@export_group("Hand")
## The peeking hand (FR-35): the fraction of a hand card's height on screen at rest (its top band: cost and name).
@export_range(0.1, 1.0, 0.01) var hand_peek_fraction: float = 0.65
## Scale of a raised hand card (hovered, focused by a click or dragged), grown from its bottom edge. Touch mode uses
## the touch settings' selected card scale instead.
@export_range(1.0, 2.5, 0.05) var hand_raised_scale: float = 1.25
## Gap (pixels) between a raised card's bottom edge and the bottom of the screen. Keep 0: with a gap the pointer at
## the very bottom edge leaves the raised card and it flickers between raised and resting.
@export_range(0.0, 80.0) var hand_raise_margin: float = 0.0
## Seconds a hand card takes to rise or sink.
@export_range(0.0, 1.0, 0.01) var hand_raise_seconds: float = 0.12
## How many pixels each hand card overlaps its neighbour (the hand squeezes further when it would not fit).
@export_range(0.0, 200.0) var hand_overlap: float = 70.0
## The fanned hand: how many degrees each card leans more than its neighbour toward the hand's ends.
@export_range(0.0, 20.0, 0.5) var hand_fan_degrees: float = 5.0
## The most a card of the fanned hand leans (degrees), however many cards are held.
@export_range(0.0, 45.0, 0.5) var hand_fan_max_degrees: float = 16.0
## The fanned hand's arc: a card sits this many pixels lower per (steps from the middle) squared.
@export_range(0.0, 60.0, 0.5) var hand_fan_arc: float = 9.0
## How far (pixels) the cards beside the raised card slide outward (left ones left, right ones right) to uncover it.
@export_range(0.0, 120.0) var hand_spread_pixels: float = 40.0
## Dealing: seconds between one card leaving the draw pile and the next (also between discarded cards at the end of the turn).
@export_range(0.0, 0.5, 0.01) var hand_deal_stagger: float = 0.08
## Dealing: seconds a card takes to fly from the draw pile into the fan.
@export_range(0.05, 1.5, 0.01) var hand_deal_seconds: float = 0.35
## Dealing: the scale a card has at the draw pile (it grows to full size as it lands).
@export_range(0.05, 1.0, 0.01) var hand_deal_start_scale: float = 0.3
## End of turn: seconds a card takes to fly to the discard pile.
@export_range(0.05, 1.5, 0.01) var hand_discard_seconds: float = 0.3
## End of turn: the scale a card shrinks to as it reaches the discard pile.
@export_range(0.05, 1.0, 0.01) var hand_discard_end_scale: float = 0.3
## How far (pixels) the mouse may move between press and release on a hand card for the click to focus it.
@export_range(0.0, 40.0) var hand_click_slop: float = 8.0
@export_group("Overlay")
## Seconds the card UI takes to fade in over the world (overlay mode only).
@export_range(0.0, 3.0) var overlay_fade_seconds: float = 0.35
## How far (pixels) an enemy's drop zone (aiming a card) reaches beyond its badge column in overlay mode.
@export_range(0.0, 200.0) var overlay_aim_zone_padding: float = 30.0
## How far (pixels) that drop zone also reaches from the badge column over the actor (down when the badges sit
## above the actor, up when they sit under its feet), so a card can be dropped on the actor itself.
@export_range(0.0, 600.0) var overlay_aim_zone_actor_reach: float = 170.0
## Where the aim arrow snaps on an enemy in overlay mode: this far (pixels) from its badge anchor toward the
## actor (down when the badges sit above it, up when they hang under its feet).
@export_range(0.0, 400.0) var overlay_aim_snap_offset: float = 90.0
## Where the aim arrow snaps on an enemy's body in standalone mode, as a fraction of the body height from its top
## (below the middle, so the arrowhead leaves the name drawn on the body readable).
@export_range(0.0, 1.0) var aim_snap_body_height: float = 0.8
## Nearest-enemy aim (mouse and touch): once a dragged aiming card points at an enemy, another enemy takes over
## only when the pointer is at least this fraction nearer to it (0.15 = 15% nearer), so the arrow does not
## flicker between two enemies standing close ([AimPicker]).
@export_range(0.0, 0.9, 0.01) var aim_stickiness: float = 0.15
## How long the Victory / Defeat banner stays in overlay mode before [signal combat_finished] (a click skips it).
@export_range(0.0, 10.0) var overlay_banner_seconds: float = 1.0
## Opacity of the full-screen dim behind the Victory / Defeat banner in overlay mode (the actors stay visible).
@export_range(0.0, 1.0) var overlay_banner_dim: float = 0.3
## Size (pixels) of the area Obi's sequence VFX surround in overlay mode, standing on Obi's screen anchor.
@export var overlay_obi_juice_size: Vector2 = Vector2(150, 190)
## Obi's Paw button: pixels it floats over Obi's head (or under his feet).
@export_range(0, 400) var paw_lift: float = 8.0
# Onboarding: sacrifice_hints (data/onboarding/catalogue.tres)
## Shown on the mana pool while a card hovers it and sacrificing is locked (no lit star unlocks it yet).
@export var sacrifice_locked_hint: String = "Sacrifice is locked:\nlight Obi's Heart"
@export_group("Colours")
## The one colour of the aim arrow and of the chevron over the aimed enemy (never changes with the outcome).
@export var aim_color: Color = Color(1.0, 0.84, 0.3)
@export var damage_color: Color = Color(1.0, 0.4, 0.35)
@export var block_color: Color = Color(0.55, 0.78, 1.0)
@export var heal_color: Color = Color(0.5, 0.95, 0.55)
## Popups for the dream statuses (falling asleep, waking, a Rude Awakening hit, Tempted).
@export var dream_color: Color = Color(0.75, 0.7, 1.0)
@export var status_color: Color = Color(1.0, 0.85, 0.4)
@export var extend_color: Color = Color(0.4, 0.95, 0.5)
@export var break_color: Color = Color(1.0, 0.6, 0.25)
@export var blocked_color: Color = Color(0.9, 0.35, 0.35)
## Popup of a Poison tick on the witch: Parasite red shadow, darker than ordinary damage.
@export var poison_color: Color = Color(0.639, 0.122, 0.2)
## The light rim that keeps the dark poison number readable (Parasite red light).
@export var poison_outline_color: Color = Color(1.0, 0.541, 0.4)
## Haunt damage numbers (witch purple, never green).
@export var haunt_color: Color = Color8(195, 155, 240)
## The mana ball lights up in this colour when mana comes in.
@export var mana_gain_color: Color = Color8(143, 211, 246)
## How far (left, top, right, bottom pixels) a card may be dropped beside the mana ball.
@export var mana_drop_margins: Vector4 = Vector4(24, 24, 0, 8)
## End Turn while there is mana left: see-through, but it can always be pressed.
@export_range(0.1, 1.0, 0.05) var end_turn_idle_alpha: float = 0.5
## Popups for spores attaching to a card and bursting when it is played.
@export var spore_color: Color = Color(1.0, 0.541, 0.4)

@onready var _flight_layer: CardFlightLayer = %CardFlightLayer
@onready var _witch_view: CombatantView = %WitchView
@onready var _obi_view: CombatantView = %ObiView
@onready var _enemy_row: HBoxContainer = %EnemyRow
@onready var _badge_layer: Control = %BadgeLayer
@onready var _hand_shade: Control = %HandShade
@onready var _background: Control = $Background
@onready var _floor: Control = $Floor
@onready var _banner_dim: ColorRect = $Banner/Dim
@onready var _hand_row: HBoxContainer = %HandRow
@onready var _sequence_column: SequenceColumn = %SequenceColumn
@onready var _health_ball: HealthBall = %HealthBall
@onready var _mana_pool: ManaPool = %ManaPool
@onready var _moonlight_meter: MoonlightMeter = %MoonlightMeter
@onready var _fear_meter: FearMeter = %FearMeter
@onready var _drag: DragController = %DragController
@onready var _sfx: CombatSfx = %CombatSfx
@onready var _aim_arrow: AimArrow = %AimArrow
@onready var _turn_label: Label = %TurnLabel
@onready var _draw_pile: FightPile = %DrawPile
@onready var _discard_pile: FightPile = %DiscardPile
@onready var _exile_label: Label = %ExileLabel
@onready var _end_turn_button: Button = %EndTurnButton
@onready var _speed_button: Button = %SpeedButton
@onready var _message_label: Label = %MessageLabel
@onready var _pile_viewer: PileViewer = %PileViewer
@onready var _turn_notice: Control = %TurnNotice
@onready var _turn_notice_label: Label = %TurnNoticeLabel
@onready var _banner: Control = %Banner
@onready var _banner_title: Label = %BannerTitle
@onready var _banner_detail: Label = %BannerDetail
@onready var _banner_button: Button = %BannerButton

var _request: CombatRequest
var _engine: CombatEngine
var _state: CombatViewState
var _views: Dictionary[Combatant, CombatantView] = {}
var _hand_views: Array[HandCard] = []
var _dragged: HandCard
## The hand card whose neighbours are slid aside (see [method _refresh_hand_spread]).
var _spread_card: HandCard
## The hand changed since the spread was last applied.
var _hand_spread_stale: bool = false
var _busy: bool = false
var _finished: bool = false
var _fight_control: CombatFightControl
var _result: CombatResult
var _return_options: Dictionary = {}
var _settings: CombatSettings
## The play preview shown while a hand card hovers over the sequence column (null otherwise).
var _outcome_preview: PlayOutcomePreview
## The hand card under the pointer (null when none); while idle it shows the link preview and the skull.
var _hovered_card: HandCard
## Obi's sequence VFX: the same tiers as the sequence column, around Obi (standalone) or Obi's actor (overlay).
var _obi_juice: SequenceJuice
var _obi_shake_time: float = 0.0
## Standalone Combat Test: the 2D cast effects (built on the first cast) and the tunables of every cast.
var _cast_fx: CastFx2D
var _cast_settings_cache: CastSettings
## The tunables of the card flights (SDD 9): payload [constant KEY_FLIGHT_SETTINGS], else the default resource.
var _flight_settings: CardFlightSettings
## Overlay mode: where the fight is acted out (null = standalone battlefield).
var _stage: CombatStage
## Overlay mode: the stage slot of every combatant ([constant CombatStage.WITCH], enemies 0..n-1 at the start).
var _slots: Dictionary[Combatant, int] = {}
## Camera shots (SDD 9): an enemy turn is being played, an enemy has been pushed in on since it began, and a shot
## or ease was issued since the last settle.
var _enemy_turn: bool = false
var _acted_this_turn: bool = false
var _camera_touched: bool = false
var _motion_override: int = -1
var _shot_context := ShotPlan.Context.new()
## The next free enemy slot (enemies spawned mid-fight take the slots after the starting ones).
var _next_enemy_slot: int = 0
## The batch being played back and the position in it (lets an ACTIVATION look ahead for its target).
var _playing: Array[CombatEvent] = []
var _playing_index: int = -1
## The drop zone of every enemy (aiming a play at it), by zone id.
var _aim_zones: Dictionary[StringName, Combatant] = {}
## The enemy the dragged aiming card points at (the sticky pick of [method _resolve_aim]; null when none).
var _aim_pick: Combatant
## Touch mode: the hand card the player tapped (selected: grown, previewed; a tap on a zone plays it).
var _touch_selected: HandCard
## Touch mode: where the current finger went down (INF when none) and the hand card under it (null when none).
var _touch_tap_start: Vector2 = Vector2.INF
var _touch_press_card: HandCard
## Mouse mode: the hand card a click keeps raised (null when none) and where the mouse pressed a hand card.
var _focused_card: HandCard
var _press_point: Vector2 = Vector2.INF
## The host's story context (see [constant KEY_STORY_CONTEXT]).
var _story_context: Dictionary = {}
## The meter mode of the host ([constant KEY_MOONLIGHT_METER]), a [enum MoonlightOnboarding.Mode] value.
var _meter_mode: int = MoonlightOnboarding.Mode.VISIBLE
var _moonlight_reveal: MoonlightReveal
## The payload had a story context: combat announces linked plays.
var _announces_story: bool = false
## The batch being played back linked a card to the one before it.
var _sequence_linked: bool = false
## The batch being played back locked Moonlight (a paid Spend card or Moon-phase link).
var _moonlight_spent: bool = false
## The familiar was swallowed in the events being shown: announced with [constant StoryTriggers.FAMILIAR_SWALLOWED].
var _swallow_to_tell: bool = false
## Obi's Paw button (null without the star), placed by Obi each frame.
var _paw_button: PawButton


func receive_payload(payload: Dictionary) -> void:
	_request = payload.get(SceneRouter.KEY_COMBAT_REQUEST) as CombatRequest
	_return_options = payload
	if payload.has(KEY_INSTANT):
		instant = bool(payload[KEY_INSTANT])
	if payload.has(KEY_AUTO_RETURN):
		auto_return = bool(payload[KEY_AUTO_RETURN])
	_settings = payload.get(KEY_SETTINGS) as CombatSettings
	_stage = payload.get(KEY_STAGE) as CombatStage
	_flight_settings = payload.get(KEY_FLIGHT_SETTINGS) as CardFlightSettings
	if payload.has(KEY_CAMERA_MOTION_DISABLED):
		_motion_override = 1 if bool(payload[KEY_CAMERA_MOTION_DISABLED]) else 0
	_announces_story = payload.get(KEY_STORY_CONTEXT) is Dictionary
	_story_context = payload.get(KEY_STORY_CONTEXT, {}) as Dictionary if _announces_story else {}
	_meter_mode = int(payload.get(KEY_MOONLIGHT_METER, MoonlightOnboarding.Mode.VISIBLE))


func _ready() -> void:
	if _flight_settings == null:
		_flight_settings = CardFlightSettings.load_default()
	_flight_layer.setup(_screen_point, _flight_settings)
	_aim_arrow.color = aim_color
	_aim_arrow.hide_arrow()
	_moonlight_reveal = MoonlightReveal.new()
	_moonlight_reveal.setup(_moonlight_meter, MOONLIGHT_REVEAL_SETTINGS)
	add_child(_moonlight_reveal)
	_moonlight_meter.moonlight_locked.connect(func(_amount: int) -> void:
		if not _moonlight_meter.is_concealed():
			_sfx.play(CombatSfx.Sound.LOCK))
	_drag.moved.connect(func(_i: int, pointer: Vector2) -> void: _update_aim_arrow(pointer))
	_drag.register_zone(ZONE_SACRIFICE, _mana_pool, mana_drop_margins)
	_drag.register_zone(ZONE_SEQUENCE, _sequence_column)
	_drag.exclude_area(_hand_row)
	for hud_button: Control in [_end_turn_button, _draw_pile, _discard_pile, _health_ball]:
		_drag.cancel_area(hud_button)
	_mana_pool.health_sacrifice_pressed.connect(func() -> void: sacrifice_health())
	_drag.cancel_area(_mana_pool.get_health_button())
	_drag.hovered_zone_changed.connect(_on_hovered_zone_changed)
	_drag.dropped.connect(_on_dropped)
	_draw_pile.pressed.connect(_open_pile.bind(true))
	_discard_pile.pressed.connect(_open_pile.bind(false))
	_end_turn_button.pressed.connect(end_turn)
	_speed_button.pressed.connect(_cycle_speed)
	_banner_button.pressed.connect(return_to_caller)
	_banner.visible = false
	_turn_notice.visible = false
	_message_label.text = ""
	_layout_peeking_hand()
	if is_overlay():
		_apply_overlay_look()
	_start_fight()
	if is_overlay():
		_follow_anchors(0.0, true)
		_fade_in()


func _process(delta: float) -> void:
	if is_overlay():
		_follow_anchors(delta, instant)
	if _drag.is_dragging():
		# Enemies move on screen (the fight camera reframes, spawns join): the nearest one is picked again
		# against where they stand now.
		_drag.refresh()
		_update_aim_arrow(_drag.get_pointer())
	_update_obi_juice(delta)
	_place_paw_button()
	_refresh_hand_spread()


## Public so a debug caller can force a result without playing (placeholder-era contract).
func finish(won: bool) -> void:
	var forced := CombatResult.new()
	forced.won = won
	forced.health = _request.health if won else 0
	forced.turns = _engine.turn if _engine != null else 0
	_result = forced
	_finished = true
	if _stage != null:
		_stage.clear_shots()
	return_to_caller()


func _exit_tree() -> void:
	if _stage != null:
		_stage.clear_shots()
	if _flight_layer != null:
		_flight_layer.clear()
	if _fight_control != null:
		LiveSession.unregister_fight(_fight_control)


## True while the debug menu may still change the fight (it is on).
func can_debug_edit() -> bool:
	return _engine != null and not _finished and not _engine.is_over()


## Debug (through [CombatFightControl]): sets the witch's health in the live fight now. At 0 the engine records
## the loss and the next [method _on_game_menu_closed] plays it out.
func debug_set_witch_health(value: int) -> void:
	if not can_debug_edit():
		return
	_engine.set_witch_health(value)
	var shown: CombatViewState.Shown = _state.shown.get(_engine.witch)
	if shown != null:
		shown.health = _engine.witch.health
		shown.max_health = _engine.witch.max_health
	_refresh_combatant(_engine.witch)
	_announce_loss()


## Debug (through [CombatFightControl]): wins the live fight; the next [method _on_game_menu_closed] plays it out.
func debug_win() -> void:
	if can_debug_edit():
		_engine.win_now()


## The game menu closed: when the debug menu ended the fight (won it or killed the witch) the end plays now (events,
## banner, result), through the same path as any fight; mid-playback the end of the playback finishes it.
func _on_game_menu_closed(resumed: bool) -> void:
	if not resumed:
		return
	if _engine != null and _engine.is_over() and not _finished and not _busy:
		_present(_engine.take_events())


#region Obi's Paw
## The Paw button stands by Obi when the witch has the star (uses > 0 at the start). Clicking Obi's body in the standalone
## battlefield does the same.
func _build_paw_button() -> void:
	var passives: WitchPassives = _engine.witch_passives
	if passives == null or passives.paw_uses <= 0:
		return
	_paw_button = PAW_BUTTON_SCENE.instantiate()
	add_child(_paw_button)
	_paw_button.pressed.connect(_on_paw_pressed)
	if not is_overlay():
		_obi_view.mouse_filter = Control.MOUSE_FILTER_STOP
		_obi_view.gui_input.connect(_on_obi_view_input)
	_refresh_paw()


func _on_obi_view_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
		_on_paw_pressed()


## Where the button stands: just above Obi (below his feet when the stage hangs his badges below).
func _place_paw_button() -> void:
	if _paw_button == null:
		return
	var anchor: Vector2
	var below: bool = false
	if is_overlay():
		anchor = _stage.get_screen_anchor(CombatStage.FAMILIAR)
		below = _stage.is_anchor_below(CombatStage.FAMILIAR)
	else:
		var body: Rect2 = _obi_view.get_global_rect()
		anchor = Vector2(body.get_center().x, body.position.y)
	_paw_button.visible = anchor.is_finite()
	if not anchor.is_finite():
		return
	var spot := Vector2(anchor.x - _paw_button.size.x * 0.5, anchor.y - (0.0 if below else _paw_button.size.y + paw_lift))
	if below:
		spot.y = anchor.y + paw_lift
	_paw_button.global_position = spot


## A click or tap on Obi (the paw): arms the Paw, or takes the armed one back. Player turn only.
func _on_paw_pressed() -> void:
	toggle_paw()


## Arms Obi's Paw, or disarms it when armed (the UI click and the test API). False when nothing changed.
func toggle_paw() -> bool:
	if not _can_act() or _paw_button == null:
		return false
	var changed: bool = _engine.disarm_paw() if _engine.paw_armed else _engine.arm_paw()
	if changed:
		_present(_engine.take_events())
	return changed


func _refresh_paw() -> void:
	if _paw_button == null or _engine == null:
		return
	_paw_button.show_state(_engine.paw_charges, _engine.paw_armed, not _finished and not _engine.is_over())


## The Paw button (null without the star), for tests and screenshots.
func get_paw_button() -> PawButton:
	return _paw_button
#endregion


#region Test API
## True when the scene plays as an overlay over a [CombatStage] (see [constant KEY_STAGE]).
func is_overlay() -> bool:
	return _stage != null


## Overlay mode: the stage slot of [param who] (-1000 when unknown).
func get_stage_slot(who: Combatant) -> int:
	return _slots.get(who, -1000)


func get_engine() -> CombatEngine:
	return _engine


func get_view_state() -> CombatViewState:
	return _state


func get_result() -> CombatResult:
	return _result


## True while a batch of events is being played back (input is blocked).
func is_animating() -> bool:
	return _busy


func is_finished() -> bool:
	return _finished


func set_instant(value: bool) -> void:
	instant = value
	if value and _flight_layer != null:
		_flight_layer.clear()
	if value and _moonlight_reveal != null:
		_moonlight_reveal.skip()
	_update_speed_button()


## Waits until playback has finished (returns at once when idle).
func wait_until_idle() -> void:
	while _busy:
		await playback_finished


## Plays the hand card at [param index], aimed at [code]engine.enemies[target_index][/code] (-1 keeps the current
## aim). False when input is blocked or the play is illegal (unaffordable, no such living enemy).
func play_hand_card(index: int, target_index: int = -1) -> bool:
	var target: Combatant = null
	if target_index >= 0:
		if _engine == null or target_index >= _engine.enemies.size():
			return false
		target = _engine.enemies[target_index]
	return _play_card_at(index, target)


## The enemy the witch's plays aim at as shown right now (the engine's aim once playback is idle; null when none).
func get_aimed_enemy() -> Combatant:
	return _state.aim if _state != null else null


## A point inside [param enemy]'s drop zone (global pixels; INF when it has none), for dragging a card onto it.
func get_enemy_drop_point(enemy: Combatant) -> Vector2:
	for zone_id: StringName in _aim_zones:
		if _aim_zones[zone_id] == enemy:
			return _drag.get_zone_rect(zone_id).get_center()
	return Vector2.INF


func _play_card_at(index: int, target: Combatant) -> bool:
	if not _can_act():
		return false
	if not _engine.can_play(index):
		_show_message("Not enough mana (%d needed, you have %d)" % [_engine.live_cost(_engine.hand[index]) if index >= 0 and index < _engine.hand.size() else 0, _engine.mana])
		return false
	if not _engine.can_aim(target):
		_show_message("%s cannot be aimed at" % target.display_name if target != null else "Cannot aim there")
		return false
	_clear_drag_visuals()
	_engine.play_card(index, target)
	_present(_engine.take_events())
	return true


## Sacrifices the hand card at [param index] for mana.
func sacrifice_hand_card(index: int) -> bool:
	if not _can_act() or not _engine.can_sacrifice(index):
		return false
	_clear_drag_visuals()
	_engine.sacrifice_card(index)
	_present(_engine.take_events())
	return true


## Buys mana with health (Oni's rules; the button by the mana pool). False when that is not possible now.
func sacrifice_health() -> bool:
	if not _can_act() or not _engine.can_sacrifice_health():
		return false
	_select_touch_card(null)
	_clear_hover_preview()
	_engine.sacrifice_health()
	_present(_engine.take_events())
	return true


## Ends the player turn (enemies act, then the next turn starts). The engine also ends the turn by itself
## after a play or sacrifice that leaves no playable card; check [member CombatEngine.turn] before calling this.
func end_turn() -> bool:
	if not _can_act():
		return false
	_clear_drag_visuals()
	_engine.end_turn()
	_present(_engine.take_events())
	return true


## Starts dragging hand card [param index] as the UI does; the pointer starts on the card.
func begin_drag(index: int) -> bool:
	if not _can_act() or index < 0 or index >= _hand_views.size():
		return false
	_start_drag(_hand_views[index], _hand_views[index].get_global_rect().get_center())
	return true


## Moves the dragged card to [param pointer] (global position), updating the zone hints.
func drag_to(pointer: Vector2) -> void:
	_drag.move_to(pointer)


## Releases the dragged card at [param pointer]; dropping on a zone plays or sacrifices it.
func drop_at(pointer: Vector2) -> void:
	_drag.drop_at(pointer)


## Hovers hand card [param index] as the pointer would (false ends the hover): link preview and skull button.
func hover_hand_card(index: int, hovered: bool = true) -> bool:
	if index < 0 or index >= _hand_views.size():
		return false
	_hand_views[index].simulate_hover(hovered)
	return true


## What a right click on hand card [param index] (or a click on its skull button) does.
func request_sacrifice_from_hand(index: int) -> bool:
	if index < 0 or index >= _hand_views.size() or _drag.is_dragging():
		return false
	return sacrifice_hand_card(index)


## Global centre of a drop zone ([constant ZONE_SACRIFICE] or [constant ZONE_SEQUENCE]).
func get_zone_center(zone_id: StringName) -> Vector2:
	return (_mana_pool if zone_id == ZONE_SACRIFICE else _sequence_column).get_global_rect().get_center()


## The hint shown on a zone right now ("" when none).
func get_zone_hint(zone_id: StringName) -> String:
	return _mana_pool.get_hint() if zone_id == ZONE_SACRIFICE else _sequence_column.get_hint()


## The play-outcome preview on the battlefield right now (null when none is shown).
func get_outcome_preview() -> PlayOutcomePreview:
	return _outcome_preview


func get_mana_pool() -> ManaPool:
	return _mana_pool


## The ball with the witch's health and block (tests, screenshots).
func get_health_ball() -> HealthBall:
	return _health_ball


## The Moonlight meter beside the sequence column (tests, screenshots).
func get_moonlight_meter() -> MoonlightMeter:
	return _moonlight_meter


## True while a card is being dragged.
func get_drag_active() -> bool:
	return _drag.is_dragging()


func get_hand_views() -> Array[HandCard]:
	return _hand_views


func get_sequence_column() -> SequenceColumn:
	return _sequence_column


func get_sfx() -> CombatSfx:
	return _sfx


func get_pile_viewer() -> PileViewer:
	return _pile_viewer


func get_combatant_view(who: Combatant) -> CombatantView:
	return _views.get(who)


## Opens the draw (true) or discard (false) pile viewer, as the pile buttons do.
func open_pile(draw: bool) -> void:
	_open_pile(draw)
#endregion


#region Setup
func _start_fight() -> void:
	if _request == null:
		_request = CombatRequest.new()
	if _request.encounter == null:
		_request.encounter = default_encounter
	if _request.deck.is_empty():
		_request.deck = _starter_deck()
	theme = FamiliarColours.theme_of(_request.familiar)
	_engine = CombatEngine.new()
	# Also carries the lit familiar stars (empty for the prologue, null for the combat test), applied by start().
	_engine.setup_from_request(_request, _settings)
	_state = CombatViewState.from_engine(_engine)
	_sequence_column.rules = _engine.sequence
	_moonlight_meter.set_cap(_engine.moonlight_cap())
	if _engine.uses_fear():
		# Oni's meter takes the Moonlight meter's place; the once-per-save Moonlight reveal is Obi's.
		_meter_mode = MoonlightOnboarding.Mode.VISIBLE
		_moonlight_meter.visible = false
		_fear_meter.visible = true
		_fear_meter.set_cap(_engine.rules.fear_cap, _engine.rules.fear_per_sacrifice)
	_build_battlefield()
	_build_obi_juice()
	_build_paw_button()
	_mana_pool.idle_hint = ("Drop a card here: +%d mana" % _engine.settings.sacrifice_mana
			if _engine.sacrifice_unlocked() else "")
	_mana_pool.clear_hint()
	_update_speed_button()
	_refresh_all()
	# Debug contract: the debug menu may set the witch's health in this live fight (LiveSession).
	_fight_control = CombatFightControl.new(self)
	LiveSession.register_fight(_fight_control)
	EventBus.game_menu_closed.connect(_on_game_menu_closed)
	_engine.start()
	if _meter_mode != MoonlightOnboarding.Mode.VISIBLE:
		_moonlight_reveal.conceal()
	await _present(_engine.take_events(), _meter_mode == MoonlightOnboarding.Mode.REVEAL)
	if _meter_mode == MoonlightOnboarding.Mode.REVEAL and not _finished and not _engine.is_over():
		await _reveal_moonlight_meter()


## The first fight with a Moonlight card (once per save): the opening hand is dealt, input stays blocked, the meter
## grows into view, Obi explains it (the story beat) and the glow settles. The flag is set only when all that is done,
## so quitting mid-reveal replays it. Instant (tests) shows the meter at once.
func _reveal_moonlight_meter() -> void:
	_busy = true
	_refresh_buttons()
	if instant:
		_moonlight_reveal.show_now()
	else:
		await _moonlight_reveal.play()
	if _announces_story:
		await StoryDirector.fire(StoryTriggers.MOONLIGHT_REVEALED, _story_context)
	if instant:
		_moonlight_reveal.show_now()
	else:
		await _moonlight_reveal.settle_glow()
	MoonlightOnboarding.mark_done()
	_meter_mode = MoonlightOnboarding.Mode.VISIBLE
	_busy = false
	_refresh_buttons()
	_refresh_hand_live()
	_refresh_hover_preview()
	playback_finished.emit()
	if _engine.is_over() and not _finished:
		await _finish_fight()


func _starter_deck() -> Array[CardData]:
	var config: NewGameConfig = load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig
	return config.get_starting_cards() if config != null else ([] as Array[CardData])


## Obi gets the sequence column's VFX tiers (glow, fire, fireworks and the top-tier shake), synced in
## [method _sync_obi_juice] whenever the shown sequence changes.
func _build_obi_juice() -> void:
	_obi_juice = OBI_JUICE_SCENE.instantiate()
	var column_juice: SequenceJuice = _sequence_column.get_juice()
	_obi_juice.glow_min_length = column_juice.glow_min_length
	_obi_juice.fire_min_length = column_juice.fire_min_length
	_obi_juice.fireworks_min_length = column_juice.fireworks_min_length
	_obi_view.add_sibling(_obi_juice)
	_obi_juice.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_update_obi_juice(0.0)


func _sync_obi_juice() -> void:
	if _obi_juice != null:
		_obi_juice.set_length(_sequence_column.get_entry_count())


## Keeps Obi's VFX on Obi: around Obi's body on the standalone battlefield, over Obi's actor in the world
## in overlay mode (a [member overlay_obi_juice_size] box standing on the anchor under its feet, or hanging
## under the anchor over its head). Standalone, Obi wobbles at the top tier like the sequence cards.
func _update_obi_juice(delta: float) -> void:
	if _obi_juice == null:
		return
	if _state != null and _state.familiar_swallowed:
		_obi_juice.visible = false
		return
	if not is_overlay():
		_obi_juice.visible = true
		var body: Rect2 = _obi_view.get_body_global_rect()
		_obi_juice.global_position = body.position
		_obi_juice.size = body.size
		if _obi_juice.is_shaking():
			_obi_shake_time += delta
			_obi_view.pivot_offset = Vector2(_obi_view.size.x * 0.5, _obi_view.size.y)
			_obi_view.rotation = _obi_juice.shake_angle(0, _obi_shake_time)
		elif _obi_view.rotation != 0.0:
			_obi_view.rotation = 0.0
		return
	var anchor: Vector2 = _stage.get_screen_anchor(CombatStage.FAMILIAR)
	_obi_juice.visible = anchor.is_finite()
	if not anchor.is_finite():
		return
	var box: Vector2 = overlay_obi_juice_size
	var top: float = anchor.y - box.y if _stage.is_anchor_below(CombatStage.FAMILIAR) else anchor.y
	_obi_juice.global_position = Vector2(anchor.x - box.x * 0.5, top)
	_obi_juice.size = box


## Obi's VFX (tests and screenshots).
func get_obi_juice() -> SequenceJuice:
	return _obi_juice


func _build_battlefield() -> void:
	_witch_view.set_look("Witch", Color(0.55, 0.4, 0.8))
	_views[_engine.witch] = _witch_view
	_slots[_engine.witch] = CombatStage.WITCH
	# Sequence Might is a witch passive, not a status: one trait line under her.
	var passives: WitchPassives = _engine.witch_passives
	if passives != null and not passives.sequence_damage.is_empty():
		_witch_view.show_traits(passives.describe(_engine.settings.sequence_might_name))
	_obi_view.set_look(String(_request.familiar).capitalize(), Color(0.3, 0.3, 0.38))
	for i: int in _engine.enemies.size():
		_add_enemy_view(_engine.enemies[i], i)
	_next_enemy_slot = _engine.enemies.size()
	_enemy_row.add_theme_constant_override(&"separation", 24 if _engine.enemies.size() <= 3 else 8)
	if is_overlay():
		_obi_view.set_badge_only(true)
		for who: Combatant in _views:
			_views[who].set_badge_only(true)


## Instantiates the view of [param enemy] standing in [param slot] (the starting line-up and spawns).
func _add_enemy_view(enemy: Combatant, slot: int) -> CombatantView:
	var view: CombatantView = COMBATANT_SCENE.instantiate()
	view.shows_intent = true
	(_badge_layer if is_overlay() else _enemy_row).add_child(view)
	view.set_look(enemy.display_name, enemy.enemy_data.placeholder_color, enemy.enemy_data.sprite)
	view.show_on_death(enemy.enemy_data.on_death_text())
	view.aim_color = aim_color
	_views[enemy] = view
	_slots[enemy] = slot
	if is_overlay():
		view.set_badge_only(true)
		# The intent and the health bar over the head, what the enemy carries under its feet.
		view.set_split_badges(_stage.splits_badges(slot))
	var zone_id := StringName(ZONE_AIM_PREFIX + str(slot))
	_aim_zones[zone_id] = enemy
	# Resolvable: for a card that aims, the nearest enemy decides ([method _resolve_aim]), not this rect.
	_drag.register_zone(zone_id, view.get_drop_area(), _aim_zone_margins(slot), true)
	view.set_hover_margins(_aim_zone_margins(slot))
	return view


## The drop zone margins of enemy slot [param slot]: none on the standalone battlefield (the view covers the
## body); around the badge column and over the actor in overlay mode.
func _aim_zone_margins(slot: int) -> Vector4:
	if not is_overlay():
		return Vector4.ZERO
	var pad: float = overlay_aim_zone_padding
	if _stage.splits_badges(slot):
		# The area spans from the head column to the foot column, the actor is inside it.
		return Vector4(pad, pad, pad, pad)
	var reach: float = pad + overlay_aim_zone_actor_reach
	return Vector4(pad, reach, pad, pad) if _stage.is_anchor_below(slot) else Vector4(pad, pad, pad, reach)


## Overlay mode: no background, floor or battlefield art; a soft shade behind the hand band only.
func _apply_overlay_look() -> void:
	_background.visible = false
	_floor.visible = false
	_enemy_row.visible = false
	_badge_layer.visible = true
	_hand_shade.visible = true
	_banner_dim.color.a = overlay_banner_dim


## Overlay mode: every badge column sits on its actor's anchor in the world (above it, or below it when the
## stage says so); an enemy's badges are two columns, intent and health over its head, the rest under its feet.
func _follow_anchors(delta: float = 0.0, snap: bool = false) -> void:
	var sizes: Dictionary[int, Vector2] = {}
	for who: Combatant in _views:
		var slot: int = _slots.get(who, CombatStage.WITCH)
		sizes[slot] = _views[who].get_badge_size()
		if _views[who].is_split():
			sizes[CombatStage.feet_key(slot)] = _views[who].get_feet_size()
	sizes[CombatStage.FAMILIAR] = _obi_view.get_badge_size()
	# The stage may slide overlapping badges apart (SDD 9, D8); the base stage returns the raw anchors.
	var anchors: Dictionary[int, Vector2] = _stage.resolve_badge_anchors(sizes, delta, snap)
	for who: Combatant in _views:
		_place_view(_views[who], _slots.get(who, CombatStage.WITCH), anchors)
	_obi_view.place_at_anchor(anchors.get(CombatStage.FAMILIAR, Vector2.INF), _stage.is_anchor_below(CombatStage.FAMILIAR))


## Puts [param view] of [param slot] on its resolved [param anchors].
func _place_view(view: CombatantView, slot: int, anchors: Dictionary[int, Vector2]) -> void:
	if view.is_split():
		view.place_split(anchors.get(slot, Vector2.INF), anchors.get(CombatStage.feet_key(slot), Vector2.INF))
	else:
		view.place_at_anchor(anchors.get(slot, Vector2.INF), _stage.is_anchor_below(slot))


func _fade_in() -> void:
	if instant or overlay_fade_seconds <= 0.0 or not is_inside_tree():
		return
	modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 1.0, overlay_fade_seconds)


## The slot an ACTIVATION lunges toward: the first DAMAGE of the same source before the next ACTIVATION;
## else the aimed enemy for the witch and the witch for an enemy.
func _lunge_target_slot(event: CombatEvent) -> int:
	for i: int in range(_playing_index + 1, _playing.size()):
		var next: CombatEvent = _playing[i]
		if next.type == CombatEvent.Type.ACTIVATION:
			break
		if next.type == CombatEvent.Type.DAMAGE and next.source == event.source and _slots.has(next.target):
			return _slots[next.target]
	if event.source != null and event.source.is_witch:
		var aimed: Combatant = _state.aim if _state.aim != null and _state.enemies.has(_state.aim) else null
		if aimed == null and not _state.enemies.is_empty():
			aimed = _state.enemies[0]
		return _slots.get(aimed, CombatStage.WITCH) if aimed != null else CombatStage.WITCH
	return CombatStage.WITCH


## Every enemy slot the witch's activation hits: each DAMAGE target of the same source before the next
## ACTIVATION (a Sweep card fans one per enemy); else the single aimed slot.
func _cast_target_slots(event: CombatEvent) -> Array[int]:
	var slots: Array[int] = []
	for i: int in range(_playing_index + 1, _playing.size()):
		var next: CombatEvent = _playing[i]
		if next.type == CombatEvent.Type.ACTIVATION:
			break
		if next.type == CombatEvent.Type.DAMAGE and next.source == event.source and _slots.has(next.target) \
				and next.target != null and not next.target.is_witch:
			var slot: int = _slots[next.target]
			if not slots.has(slot):
				slots.append(slot)
	if slots.is_empty():
		slots.append(_lunge_target_slot(event))
	return slots


## Obi's cast for the card of an ACTIVATION (playtest 13/12): the overlay's stage plays it with Obi's actor, the
## standalone Combat Test draws the same spell from the witch's view. Same full cast on every resolution.
## [param landing_delay]: the Defense ward blooms when the flying card lands.
func _play_cast(event: CombatEvent, landing_delay: float = 0.0) -> void:
	var duration: float = 0.0 if instant else _cast_settings().duration / playback_speed
	var kind: int = event.entry.kind()
	var tier: int = _obi_juice.tier if _obi_juice != null else 0
	var slots: Array[int] = []
	if kind == CardData.Kind.ATTACK:
		slots = _cast_target_slots(event)
	if is_overlay():
		_stage.play_cast(kind, slots, tier, duration, landing_delay)
		return
	if duration <= 0.0:
		return
	if _cast_fx == null:
		_cast_fx = CastFx2D.new(_cast_settings())
		add_child(_cast_fx)
	var witch_center: Vector2 = _witch_view.get_body_global_rect().get_center()
	_cast_fx.cast(witch_center, kind, tier, duration, landing_delay)
	if kind != CardData.Kind.ATTACK:
		_witch_view.play_flash(_flight_settings.kind_color(kind).lightened(0.4), duration)


## Where the actor in [param slot] is on the screen now (global pixels), [constant Vector2.INF] when unknown:
## the card flights aim at it every frame.
func _screen_point(slot: int) -> Vector2:
	if is_overlay():
		var point: Vector2 = _stage.get_screen_point(slot)
		return point if point.is_finite() else _stage.get_screen_anchor(slot)
	if slot == CombatStage.WITCH:
		return _witch_view.get_body_global_rect().get_center()
	if slot == CombatStage.FAMILIAR:
		return _obi_view.get_body_global_rect().get_center()
	for enemy: Combatant in _slots:
		if _slots[enemy] == slot and _views.has(enemy):
			return _views[enemy].get_body_global_rect().get_center()
	return Vector2.INF


## The flight of a witch card's ACTIVATION (SDD 9): empty when instant, when the beat is zero (every other wait
## vanishes too) or when its target has no screen point.
func _plan_flight(event: CombatEvent) -> CardFlightPlan:
	var kind: int = event.entry.kind()
	var aimed: Array[int] = []
	var living: Array[int] = []
	for enemy: Combatant in _state.enemies:
		if _slots.has(enemy):
			living.append(_slots[enemy])
	if kind == CardData.Kind.ATTACK:
		aimed = _cast_target_slots(event)
	var plan: CardFlightPlan = CardFlightPlan.build(kind, event.replay, aimed, living, event.entry.card.sweep,
			playback_speed, instant or _beat() <= 0.0, _flight_settings)
	if plan.is_empty():
		return plan
	var leg: CardFlightPlan.Leg = plan.legs[0]
	if leg.slot != CardFlightPlan.NO_SLOT and not _screen_point(leg.slot).is_finite():
		return CardFlightPlan.new()
	return plan


func _launch_flight(event: CombatEvent, plan: CardFlightPlan) -> void:
	if plan.is_empty():
		return
	var from: Rect2 = _sequence_column.get_entry_global_rect(event.entry)
	if not from.has_area():
		from = _sequence_column.get_global_rect()
		from = Rect2(from.get_center(), Vector2.ZERO)
	var page: CardPageLook = CardFaceLook.get_default().page_of(event.entry.card)
	var colors: Array[Color] = page.flight_colors if page != null else CardKindPalette.get_default().colors_of(event.entry.card)
	if colors.is_empty():
		colors = [_flight_settings.kind_color(event.entry.kind())]
	var tier: int = _obi_juice.tier if _obi_juice != null else 0
	_flight_layer.launch(plan, from, colors, tier, page, CardKindPalette.role_of(event.entry.card))


func _cast_settings() -> CastSettings:
	if _cast_settings_cache == null:
		_cast_settings_cache = CastSettings.load_default()
	return _cast_settings_cache
#endregion


#region Input
func _can_act() -> bool:
	return _engine != null and not _busy and not _finished and not _engine.is_over() and not _pile_viewer.visible


func _on_hand_pressed(hand_card: HandCard) -> void:
	if _can_act():
		_start_drag(hand_card, get_global_mouse_position())
		_press_point = get_global_mouse_position()


func _on_hand_double_clicked(hand_card: HandCard) -> void:
	if not _can_act():
		return
	_drag.cancel()
	play_hand_card(hand_card.index)


func _start_drag(hand_card: HandCard, pointer: Vector2) -> void:
	_drag.cancel()
	_select_touch_card(null)
	_clear_hover_preview()
	_press_point = Vector2.INF
	_dragged = hand_card
	hand_card.set_dragging(true)
	_mana_pool.set_card_held(true)
	_drag.fallback_zone = &"" if _card_aims(hand_card.index) else ZONE_SEQUENCE
	_aim_pick = null
	_drag.resolver = _resolve_aim if _card_aims(hand_card.index) else Callable()
	_set_intent_tooltips_suppressed(true)
	_drag.begin(hand_card.index, pointer, hand_card.get_card_control())


## Whether hand card [param hand_index] hits a single enemy, so dragging it shows the aim arrow. Cards that target
## no enemy (block, draw, self buffs) and Sweep cards just play wherever they are released outside the hand.
func _card_aims(hand_index: int) -> bool:
	return hand_index >= 0 and hand_index < _engine.hand.size() and _engine.hand[hand_index].hits_aimed_enemy()


## Hides (or restores) the enemies' intent tooltips: none while a card is dragged.
func _set_intent_tooltips_suppressed(on: bool) -> void:
	if _state == null:
		return
	var who_list: Array[Combatant] = [_engine.witch]
	who_list.append_array(_state.enemies)
	for enemy: Combatant in who_list:
		if _views.has(enemy):
			_views[enemy].set_tooltips_suppressed(on)


func _clear_drag_visuals() -> void:
	if _dragged != null and is_instance_valid(_dragged):
		_dragged.set_dragging(false)
		_dragged.clear_link_hint()
	_dragged = null
	_mana_pool.set_card_held(false)
	_aim_pick = null
	_set_intent_tooltips_suppressed(false)
	_mana_pool.clear_hint()
	_sequence_column.clear_hint()
	_clear_outcome_preview()
	_aim_arrow.hide_arrow()


## Points the aim arrow from the dragged card to the enemy it aims at (the nearest one, [method _resolve_aim]), or
## to [param pointer] (on touch the point above the finger) when none can be aimed. Hidden while the pointer is
## still over the hand.
func _update_aim_arrow(pointer: Vector2) -> void:
	if _dragged == null or not is_instance_valid(_dragged) or not _drag.is_dragging() or _drag.is_excluded(pointer) \
			or not _card_aims(_dragged.index):
		_aim_arrow.hide_arrow()
		return
	var tip: Vector2 = _aim_measure_point(pointer)
	var zone_id: StringName = _drag.get_hover_zone()
	if _aim_zones.has(zone_id) and _engine.can_aim(_aim_zones[zone_id]):
		tip = _aim_snap_point(_aim_zones[zone_id])
	_aim_arrow.point_at(_dragged.get_arrow_origin(), tip)


## The drag's [member DragController.resolver] for a card that aims: the zone of the living, aimable enemy nearest
## the pointer anywhere on the battlefield (on touch measured from a point above the finger), sticky to the enemy
## picked before ([member aim_stickiness]); empty when no enemy can be aimed.
func _resolve_aim(pointer: Vector2) -> StringName:
	var zone_ids: Array[StringName] = []
	var points: Array[Vector2] = []
	_aim_candidates(zone_ids, points)
	var current: int = -1
	for i: int in zone_ids.size():
		if _aim_zones[zone_ids[i]] == _aim_pick:
			current = i
	var picked: int = AimPicker.pick(_aim_measure_point(pointer), points, current, aim_stickiness)
	_aim_pick = _aim_zones[zone_ids[picked]] if picked >= 0 else null
	return zone_ids[picked] if picked >= 0 else &""


## Fills [param zone_ids] and [param points] with every living, aimable enemy's zone and its aim point.
func _aim_candidates(zone_ids: Array[StringName], points: Array[Vector2]) -> void:
	for zone_id: StringName in _aim_zones:
		var enemy: Combatant = _aim_zones[zone_id]
		if enemy == null or not _engine.enemies.has(enemy) or not _engine.can_aim(enemy) or not _views.has(enemy) \
				or not is_instance_valid(_views[enemy]):
			continue
		var point: Vector2 = _aim_snap_point(enemy)
		if point.is_finite():
			zone_ids.append(zone_id)
			points.append(point)


## The point a dragged card's aim is measured from: the pointer itself, or on touch a point
## [member TouchSettings.aim_thumb_offset] above the finger, so the thumb does not cover the enemy.
func _aim_measure_point(pointer: Vector2) -> Vector2:
	if not InputMode.is_touch():
		return pointer
	return AimPicker.thumb_point(pointer, InputMode.settings.aim_thumb_offset)


## Where the arrowhead snaps on [param enemy]: low on its body ([member aim_snap_body_height]), or in overlay mode a point on its actor (from
## the badge anchor toward the actor).
func _aim_snap_point(enemy: Combatant) -> Vector2:
	var view: CombatantView = _views[enemy]
	if not is_overlay():
		var body: Rect2 = view.get_body_global_rect()
		return Vector2(body.get_center().x, body.position.y + body.size.y * aim_snap_body_height)
	var slot: int = _slots.get(enemy, 0)
	var anchor: Vector2 = _stage.get_screen_anchor(slot)
	if view.is_split():
		# Between the two columns stands the actor itself.
		var body: Vector2 = _stage.get_screen_point(slot)
		if body.is_finite():
			return body
	if not anchor.is_finite():
		return view.get_global_rect().get_center()
	return anchor + Vector2(0.0, -overlay_aim_snap_offset if _stage.is_anchor_below(slot) else overlay_aim_snap_offset)


## The aim arrow (tests and screenshots).
func get_aim_arrow() -> AimArrow:
	return _aim_arrow


func _on_hovered_zone_changed(hand_index: int, zone_id: StringName) -> void:
	_mana_pool.clear_hint()
	_sequence_column.clear_hint()
	_clear_outcome_preview()
	if _dragged != null and is_instance_valid(_dragged):
		_dragged.clear_link_hint()
	if hand_index < 0 or hand_index >= _engine.hand.size():
		return
	if zone_id == ZONE_SACRIFICE and _engine.sacrifices_health():
		pass  # Cards cannot be sacrificed under these rules: dropping one here puts it back.
	elif zone_id == ZONE_SACRIFICE and not _engine.sacrifice_unlocked():
		_mana_pool.set_hint(sacrifice_locked_hint, blocked_color)
	elif zone_id == ZONE_SACRIFICE:
		var gain: int = _engine.settings.sacrifice_mana
		_mana_pool.set_hint("Sacrifice: +%d mana" % gain, extend_color)
		_mana_pool.show_gain(gain)
	elif zone_id == ZONE_SEQUENCE or (_aim_zones.has(zone_id) and not _card_aims(hand_index)):
		_show_verdict(_dragged, _show_play_preview(hand_index))
	elif _aim_zones.has(zone_id) and _engine.can_aim(_aim_zones[zone_id]):
		_show_verdict(_dragged, _show_play_preview(hand_index, _aim_zones[zone_id]))


## The tag over a hovered or dragged hand card: what [method _show_play_preview] answered.
func _show_verdict(hand_card: HandCard, verdict: Array) -> void:
	if hand_card != null and is_instance_valid(hand_card) and not verdict.is_empty():
		hand_card.show_link_hint(verdict[0], verdict[1])


## Puts the aim chevron on the enemy the shown state aims at; none once the fight is over ([param over], or the
## engine's fight is over and its playback has finished, so the marker never shows the future).
func _refresh_aim_marker(over: bool = false) -> void:
	var hidden: bool = over or _finished or _state.enemies.is_empty() or (_engine.is_over() and not _busy)
	for enemy: Combatant in _aim_zones.values():
		_views[enemy].set_aimed(not hidden and enemy == _state.aim)


## The play preview of hand card [param hand_index]: the sequence column hint (extends / breaks /
## unaffordable) and the outcome badges on the battlefield. Shared by dragging a card over the sequence column
## and hovering it in the hand; returns the short verdict and its colour for the tag over the card. A second line there
## says what the player cannot see elsewhere while the pointer is on the card: the Moonlight a break lacks, a won fight.
## [param target] (a living enemy) previews the play aimed at it ("AIM <name>: ..."); null keeps the current aim.
func _show_play_preview(hand_index: int, target: Combatant = null) -> Array:
	var card: CardData = _engine.hand[hand_index]
	var verdict: Array = []
	var aim: String = "AIM %s: " % target.display_name if target != null else ""
	match _engine.preview_play(card):
		CombatEngine.PlayPreview.EXTEND:
			var combos: String = SequenceTracker.combination_names(_engine.preview_combinations(card))
			if not _engine.sequence.has_player_entries():
				_sequence_column.set_hint("%s\n%sSTARTS your chain (any card)" % [_card_tag(card), aim], extend_color)
				verdict = ["STARTS", extend_color]
			else:
				_sequence_column.set_hint("%s\n%sEXTENDS: %s" % [_card_tag(card), aim, combos], extend_color)
				verdict = ["EXTENDS", extend_color]
		CombatEngine.PlayPreview.BREAK:
			var why: String = "not enough Moonlight (needs %d), restarts" % _moon_phase_need() if _engine.moon_phase_short(card) else "does not link, restarts"
			if _engine.moonlight_locked > 0:
				why += " (locked Moonlight frees)"
			_sequence_column.set_hint("%s\n%sBREAKS: %s" % [_card_tag(card), aim, why], break_color)
			verdict = ["BREAKS", break_color]
			if _engine.moon_phase_short(card):
				verdict[0] = "BREAKS\nneeds %d Moonlight" % _moon_phase_need()
		CombatEngine.PlayPreview.UNAFFORDABLE:
			_sequence_column.set_hint("Cost %d: UNAFFORDABLE (mana %d)" % [_engine.live_cost(card), _engine.mana], blocked_color)
			verdict = ["UNAFFORDABLE", blocked_color]
	var outcome: PlayOutcomePreview = _engine.preview_play_outcome(hand_index, target)
	_show_outcome_preview(outcome)
	if outcome != null and outcome.fight_won and not verdict.is_empty():
		verdict[0] += "\nWINS THE FIGHT"
	return verdict


func _on_hand_hover_changed(hand_card: HandCard, hovered: bool) -> void:
	if hovered:
		_hovered_card = hand_card
	elif _hovered_card == hand_card:
		_hovered_card = null
	_refresh_hand_pointer_order()
	_refresh_hover_preview()


## The hovered card is drawn on top (z_index) but Godot picks controls by tree order, so in a squeezed hand
## (negative separation) the next cards would take the pointer over its right edge and its skull button.
## While a card is hovered the cards after it ignore the pointer; everything takes it again when the hover ends.
func _refresh_hand_pointer_order() -> void:
	var hovered: HandCard = _hovered_card if _hovered_card != null and is_instance_valid(_hovered_card) else null
	for hand_card: HandCard in _hand_views:
		# Touch mode picks hand cards by where they are drawn (see _touch_card_at): every card takes the finger.
		hand_card.set_pointer_enabled(InputMode.is_touch() or hovered == null or hand_card.index <= hovered.index)


## Shows the hovered hand card's link preview (as if it were dragged over the sequence column) and its
## skull button. Only while idle (no drag, no playback), so the engine state is the shown state.
func _refresh_hover_preview() -> void:
	if _drag.is_dragging():
		return
	_clear_hover_preview()
	var hand_card: HandCard = _hovered_card
	if hand_card == null or not is_instance_valid(hand_card) or not hand_card.is_hovered() or not _can_act():
		return
	if hand_card.index < 0 or hand_card.index >= _engine.hand.size():
		return
	hand_card.set_sacrifice_available(_engine.can_sacrifice(hand_card.index))
	_show_verdict(hand_card, _show_play_preview(hand_card.index))


func _clear_hover_preview() -> void:
	for hand_card: HandCard in _hand_views:
		hand_card.clear_link_hint()
		hand_card.set_sacrifice_available(false)
	_sequence_column.clear_hint()
	_clear_outcome_preview()


#region Peeking hand
## The peeking hand (FR-35): the hand row stands on the bottom edge with only [member hand_peek_fraction] of a
## card above it; the rest of the card hangs below the screen until it is raised.
func _layout_peeking_hand() -> void:
	var visible_band: float = roundf(CardView.SIZE.y * hand_peek_fraction)
	_hand_row.anchor_top = 1.0
	_hand_row.anchor_bottom = 1.0
	_hand_row.offset_top = -visible_band
	_hand_row.offset_bottom = CardView.SIZE.y - visible_band


func _configure_peek(hand_card: HandCard) -> void:
	var visible_band: float = roundf(CardView.SIZE.y * hand_peek_fraction)
	hand_card.configure_peek(CardView.SIZE.y - visible_band + hand_raise_margin, hand_raised_scale,
			0.0 if instant else hand_raise_seconds)


## Mouse mode: a click on a hand card (released where it was pressed, no drop zone) keeps it raised.
func focus_hand_card(index: int) -> bool:
	if index < 0 or index >= _hand_views.size():
		return false
	_set_focused_card(_hand_views[index])
	return true


## The hand card a click keeps raised (null when none; tests).
func get_focused_card() -> HandCard:
	return _focused_card if _focused_card != null and is_instance_valid(_focused_card) else null


func _set_focused_card(hand_card: HandCard) -> void:
	if get_focused_card() == hand_card:
		return
	if get_focused_card() != null:
		_focused_card.set_focused(false)
	_focused_card = hand_card
	if hand_card != null:
		hand_card.set_focused(true)


## Mouse mode: a press anywhere but on the focused card puts it back (a press on another card then focuses that
## one when it is released in place).
func _mouse_unfocus_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or get_focused_card() == null:
		return
	if not _focused_card.has_card_point(button.position):
		_set_focused_card(null)
#endregion


#region Touch
## Touch mode reads the finger here rather than on the cards (overlapping cards are picked in tree order, not in
## the order they are drawn, and the selected card is drawn grown over its neighbours). A tap on a hand card selects
## it (the hover of touch: grown, link hint, outcome preview, skull); a tap on the selected card puts it back; a
## finger sliding off a card drags it as the mouse does. With a card selected, a tap on the sequence column or an
## enemy plays it there (a card that aims: at the enemy nearest the tap, gaps between enemies included) and a tap
## on the mana pool sacrifices it; a tap anywhere else puts it back. Playing is a
## second, deliberate gesture, so reading a card never plays it; a long press (inspect, tooltip) never plays.
func _input(event: InputEvent) -> void:
	if not InputMode.is_touch():
		_mouse_unfocus_input(event)
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _touch_press_card != null and is_instance_valid(_touch_press_card) and not _drag.is_dragging() \
				and _touch_tap_start.is_finite() and motion.position.distance_to(_touch_tap_start) > InputMode.settings.tap_slop \
				and _can_act() and not InputMode.gesture_consumed():
			var card: HandCard = _touch_press_card
			_touch_press_card = null
			_start_drag(card, motion.position)
		return
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_touch_tap_start = button.position
		_touch_press_card = null if InputMode.is_inspector_open() else _touch_card_at(button.position)
		return
	var start: Vector2 = _touch_tap_start
	var pressed_card: HandCard = _touch_press_card
	_touch_tap_start = Vector2.INF
	_touch_press_card = null
	if not start.is_finite() or button.position.distance_to(start) > InputMode.settings.tap_slop \
			or InputMode.gesture_consumed() or InputMode.is_inspector_open() or _drag.is_dragging():
		return
	if pressed_card != null and is_instance_valid(pressed_card):
		tap_hand_card(pressed_card.index)
	elif _is_over_hand(button.position):
		return
	elif get_touch_selected() != null or not touch_tap_intent_at(button.position):
		touch_tap_at(button.position)


## The hand card a finger at [param point] means: the selected card wherever it is drawn, else the topmost card
## under it (later cards are drawn over earlier ones). Null over its skull button (the button takes the tap).
func _touch_card_at(point: Vector2) -> HandCard:
	var selected: HandCard = get_touch_selected()
	if selected != null and selected.has_card_point(point):
		return null if selected.is_on_sacrifice_button(point) else selected
	for i: int in range(_hand_views.size() - 1, -1, -1):
		if _hand_views[i].has_card_point(point):
			return _hand_views[i]
	return null


func _is_over_hand(point: Vector2) -> bool:
	return _touch_card_at(point) != null or _drag.is_excluded(point) \
			or (get_touch_selected() != null and get_touch_selected().has_card_point(point))


## A tap on hand card [param index] in touch mode: selects it, or puts it back when it was selected.
func tap_hand_card(index: int) -> bool:
	if not _can_act() or _drag.is_dragging() or index < 0 or index >= _hand_views.size():
		return false
	var hand_card: HandCard = _hand_views[index]
	_select_touch_card(null if _touch_selected == hand_card else hand_card)
	return true


func _select_touch_card(hand_card: HandCard) -> void:
	if _touch_selected == hand_card:
		return
	if _touch_selected != null and is_instance_valid(_touch_selected):
		_touch_selected.set_touch_selected(false)
	_touch_selected = hand_card
	_mana_pool.set_card_held(hand_card != null)
	if hand_card != null:
		hand_card.set_touch_selected(true)


## The selected hand card in touch mode (null when none; tests).
func get_touch_selected() -> HandCard:
	return _touch_selected if _touch_selected != null and is_instance_valid(_touch_selected) else null


## A tap on an enemy's intent icon with no hand card selected shows its tooltip bubble; true when it did.
## (With a card selected the tap plays it instead, see [method touch_tap_at].)
func touch_tap_intent_at(point: Vector2) -> bool:
	if get_touch_selected() != null:
		return false
	var who_list: Array[Combatant] = [_engine.witch]
	who_list.append_array(_state.enemies)
	for enemy: Combatant in who_list:
		if not _views.has(enemy):
			continue
		var view: CombatantView = _views[enemy]
		var tip: String = view.intent_tooltip_at(point)
		if not tip.is_empty():
			# A second tap on the same badge closes its bubble (the press already hid it) instead of reopening it.
			if not InputMode.was_hidden_by_press(view, tip):
				InputMode.show_tooltip(tip, point, view)
			return true
	return false


## What a tap at [param point] (global pixels, outside the hand) does while a card is selected; true when it played
## or sacrificed the card.
func touch_tap_at(point: Vector2) -> bool:
	var hand_card: HandCard = get_touch_selected()
	if hand_card == null or not _can_act():
		return false
	# The health sacrifice button takes its own tap: it is not a tap on the mana pool or the battlefield.
	var health_button: Button = _mana_pool.get_health_button()
	if health_button.is_visible_in_tree() and health_button.get_global_rect().has_point(point):
		return false
	var zone_id: StringName = _drag.zone_at(point)
	var index: int = hand_card.index
	_select_touch_card(null)
	if zone_id == ZONE_SACRIFICE:
		return sacrifice_hand_card(index)
	if zone_id == &"" and _drag.is_cancel_area(point):
		return false
	if zone_id != ZONE_SEQUENCE and _card_aims(index):
		# The nearest enemy to the tap point itself, anywhere on the battlefield as a drag release (no thumb offset,
		# no stickiness: a tap draws no arrow); the HUD buttons only put the card back.
		var target: Combatant = _tap_aim_target(point)
		return _play_card_at(index, target) if target != null else false
	if zone_id == ZONE_SEQUENCE or _aim_zones.has(zone_id):
		return play_hand_card(index)
	return false
#endregion


## The enemy a tap at [param point] aims a selected card at: the nearest living, aimable one; null when none.
func _tap_aim_target(point: Vector2) -> Combatant:
	var zone_ids: Array[StringName] = []
	var points: Array[Vector2] = []
	_aim_candidates(zone_ids, points)
	var picked: int = AimPicker.pick(point, points)
	return _aim_zones[zone_ids[picked]] if picked >= 0 else null


## Right click on a hand card or its skull button: the same sacrifice as dropping it on the mana pool.
func _on_hand_sacrifice_requested(hand_card: HandCard) -> void:
	if _drag.is_dragging() or not is_instance_valid(hand_card):
		return
	sacrifice_hand_card(hand_card.index)


## Shows on the battlefield what playing the hovered card would do (damage, deaths, the witch's block and heal).
## Only called while the player can act (no playback running), so the engine state is the shown state.
func _show_outcome_preview(preview: PlayOutcomePreview) -> void:
	_clear_outcome_preview()
	if preview == null:
		return
	_outcome_preview = preview
	# What the play does to the reserve meter (locks, needs, a break freeing the locked room) and whether the held spender would light.
	_moonlight_meter.show_play_preview(preview)
	_fear_meter.show_play_preview(preview)
	if preview.hand_index >= 0 and preview.hand_index < _hand_views.size():
		_hand_views[preview.hand_index].set_spend_preview(preview.gate_state)
	for outcome: PlayOutcomePreview.EnemyOutcome in preview.enemies:
		var view: CombatantView = _views.get(outcome.enemy)
		if view != null:
			view.show_outcome_preview(outcome.total_damage(), outcome.dies, outcome.block_gained, 0)
	_health_ball.get_outcome_badge().show_outcome(preview.witch_health_lost + preview.witch_block_lost, preview.fight_lost,
			preview.witch_block_gained, preview.witch_healed)
	if preview.fight_won:
		_sequence_column.set_hint("%s\nWINS THE FIGHT" % _sequence_column.get_hint(), extend_color)


## The Moonlight the last Moon-phase card in the sequence asks of the next card.
func _moon_phase_need() -> int:
	var last: SequenceEntry = SequenceTracker.last_player_in(_engine.sequence.entries)
	return last.card.moon_phase_cost if last != null and last.card != null and last.card.moon_phase else 0


func _clear_outcome_preview() -> void:
	if _outcome_preview == null:
		return
	_outcome_preview = null
	_moonlight_meter.clear_prediction()
	_fear_meter.show_play_preview(null)
	_health_ball.get_outcome_badge().clear()
	for hand_card: HandCard in _hand_views:
		if is_instance_valid(hand_card):
			hand_card.set_spend_preview(SequenceEntry.GATE_NONE)
	for who: Combatant in _views:
		_views[who].clear_outcome_preview()


## "Cost 2 Attack": what the combinations look at.
func _card_tag(card: CardData) -> String:
	# The chain cost decides the link (a dynamic cost card links by what it would cost in the chain, a discount does not
	# change it); the unaffordable hint names the live cost.
	var chain_cost: int = _engine.sequence.chain_cost_for(card) if card.dynamic_cost else card.cost
	return "Cost %d %s" % [chain_cost, CardKindPalette.get_default().name_of_role(CardKindPalette.role_of(card))]


func _on_dropped(hand_index: int, zone_id: StringName) -> void:
	var clicked: HandCard = _dragged
	_clear_drag_visuals()
	if zone_id == &"" and not _drag.was_cancelled and clicked != null and is_instance_valid(clicked) \
			and _press_point.is_finite() \
			and get_global_mouse_position().distance_to(_press_point) <= hand_click_slop:
		_set_focused_card(clicked)
	_press_point = Vector2.INF
	if hand_index >= 0:
		if zone_id == ZONE_SACRIFICE:
			sacrifice_hand_card(hand_index)
		elif zone_id == ZONE_SEQUENCE:
			play_hand_card(hand_index)
		elif _aim_zones.has(zone_id) and not _card_aims(hand_index):
			play_hand_card(hand_index)
		elif _aim_zones.has(zone_id):
			_play_card_at(hand_index, _aim_zones[zone_id])
	_refresh_hover_preview()


func _open_pile(draw: bool) -> void:
	if not _can_act():
		return
	var cards: Array[CardData] = _engine.draw_pile.duplicate() if draw else _engine.discard_pile.duplicate()
	if draw:
		# The draw order is hidden information: show the pile sorted.
		cards.sort_custom(func(a: CardData, b: CardData) -> bool: return a.cost < b.cost or (a.cost == b.cost and a.display_name < b.display_name))
	_pile_viewer.open("Draw pile (unordered)" if draw else "Discard pile", cards)


func _cycle_speed() -> void:
	var current: int = SPEED_CHOICES.size() - 1 if instant else maxi(0, SPEED_CHOICES.find(playback_speed))
	var next: float = SPEED_CHOICES[(current + 1) % SPEED_CHOICES.size()]
	instant = next == 0.0
	if not instant:
		playback_speed = next
	_update_speed_button()


func _update_speed_button() -> void:
	if _speed_button != null:
		_speed_button.text = "Speed: instant" if instant else "Speed: x%d" % int(playback_speed)


func _show_message(text: String) -> void:
	_message_label.text = text
	_message_label.modulate = Color.WHITE
	if instant or not is_inside_tree():
		return
	var tween: Tween = create_tween()
	tween.tween_interval(1.0)
	tween.tween_property(_message_label, "modulate:a", 0.0, 0.4)
#endregion


#region Playback
func _beat() -> float:
	if instant or beat_seconds <= 0.0:
		return 0.0
	return beat_seconds / playback_speed


func _wait(fraction: float) -> void:
	await _wait_seconds(_beat() * fraction)


## A wait of absolute [param seconds] (already divided by the playback speed).
func _wait_seconds(seconds: float) -> void:
	if seconds <= 0.0 or not is_inside_tree():
		return
	var tween: Tween = create_tween()
	tween.tween_interval(seconds)
	await tween.finished


## [param hold_busy]: the opening deal before the Moonlight reveal keeps input blocked (no idle gap, no playback_finished).
func _present(events: Array[CombatEvent], hold_busy: bool = false) -> void:
	_busy = true
	_announce_loss()
	_refresh_buttons()
	_playing = events
	for i: int in events.size():
		_playing_index = i
		await _play_event(events[i])
	_playing = []
	_playing_index = -1
	_sequence_column.highlight(null)
	_refresh_all()
	await _announce_play()
	if hold_busy and not _engine.is_over():
		return
	await _settle_camera()
	_busy = false
	_refresh_buttons()
	_refresh_hand_live()
	_refresh_hover_preview()
	playback_finished.emit()
	if _engine.is_over() and not _finished:
		await _finish_fight()


## Tells the host as soon as the fight is lost ([signal fight_lost]), once.
func _announce_loss() -> void:
	if _loss_announced or not _engine.is_over():
		return
	var result: CombatResult = _engine.make_result()
	if result.won and result.health > 0:
		return
	_loss_announced = true
	fight_lost.emit()


## What the play just shown did, announced to the StoryDirector one after the other: it linked (Obi's sequence tip),
## then it locked Moonlight (the witch asks about the silver). Input stays blocked while the beats play. Nothing when
## the payload had no story context or the fight is over.
func _announce_play() -> void:
	var linked: bool = _sequence_linked
	var spent: bool = _moonlight_spent
	_sequence_linked = false
	_moonlight_spent = false
	var swallowed: bool = _swallow_to_tell
	_swallow_to_tell = false
	if not _announces_story or _engine.is_over():
		return
	if swallowed:
		await StoryDirector.fire(StoryTriggers.FAMILIAR_SWALLOWED, _story_context)
	# The familiar is not there to explain anything: those beats wait for a play after it is back.
	if _state.familiar_swallowed:
		return
	if linked:
		await StoryDirector.fire(StoryTriggers.SEQUENCE_LINKED, _story_context)
	# The player may have left for the main menu during the first dialogue; a hidden meter has no silver to talk about.
	if spent and is_inside_tree() and not _moonlight_meter.is_concealed():
		await StoryDirector.fire(StoryTriggers.MOONLIGHT_SPENT, _story_context)


## Input opens only with the camera exactly at home: waits for a running home ease, then snaps home and clears any
## kick. Does nothing when no shot was issued since the last settle (card plays, the opening deal).
func _settle_camera() -> void:
	if not is_overlay() or not _camera_touched:
		return
	var ease_tween: Tween = _stage.camera_ease()
	if ease_tween != null and ease_tween.is_valid() and not instant and _beat() > 0.0 and is_inside_tree():
		await _stage.eased_home
	_stage.clear_shots()
	_camera_touched = false


## Names the camera moment of [param event] to the stage ([ShotPlan] decides which, if any).
func _shot(event: CombatEvent) -> void:
	if not is_overlay():
		return
	var settings: FightCameraSettings = _stage.get_shot_settings()
	if settings == null:
		return
	var ctx: ShotPlan.Context = _shot_context
	ctx.slots = _slots
	ctx.witch = _engine.witch
	ctx.speed = playback_speed
	ctx.instant = instant or _beat() <= 0.0
	ctx.motion_disabled = (_motion_override == 1) if _motion_override >= 0 else PlayerSettings.disable_camera_movements
	ctx.enemy_turn = _enemy_turn
	ctx.acted_this_turn = _acted_this_turn
	ctx.depth = _stage.is_depth_staged()
	ctx.frame_dirty = _stage.is_frame_dirty()
	ctx.banner_seconds = overlay_banner_seconds
	ctx.settings = settings
	var result: ShotPlan.Result = ShotPlan.plan(event, ctx)
	if result.is_none():
		return
	_stage.play_shot(result.shot, result.slot, result.intensity, result.duration)
	if result.shot == CombatStage.Shot.VICTORY:
		# The victory pose is held by the stage until the host releases the camera: nothing to settle.
		return
	_camera_touched = true
	if result.shot == CombatStage.Shot.ENEMY_ACT:
		_acted_this_turn = true


func _play_event(event: CombatEvent) -> void:
	# A play that also ended the turn: its lines come before the enemies act (and before the silver frees).
	if event.type == CombatEvent.Type.TURN_AUTO_ENDED or event.type == CombatEvent.Type.ENEMY_TURN_STARTED:
		await _announce_play()
	# The event carries the total, also when room frees: only more than before is a payment.
	if event.type == CombatEvent.Type.MOONLIGHT_LOCKED and event.amount > _state.moonlight_locked:
		_moonlight_spent = true
	_state.apply(event)
	var popup_time: float = _beat() * popup_beats
	var target_view: CombatantView = _views.get(event.target) if event.target != null else null
	match event.type:
		CombatEvent.Type.PLAYER_TURN_STARTED:
			_turn_label.text = "Turn %d" % _state.turn
			_shot(event)
			_enemy_turn = false
		CombatEvent.Type.TURN_AUTO_ENDED:
			await _show_turn_notice(event.text)
		CombatEvent.Type.ENEMY_TURN_STARTED:
			_turn_label.text = "Enemy turn"
			_enemy_turn = true
			_acted_this_turn = false
			await _wait(0.5)
		CombatEvent.Type.CARDS_DRAWN:
			var dealt: Array[HandCard] = _add_hand_cards(event.cards)
			_refresh_piles()
			if _hand_animated():
				await _deal_hand_cards(dealt)
			else:
				await _wait(0.4)
		CombatEvent.Type.PILE_RESHUFFLED:
			_show_message("Discard pile shuffled into the draw pile")
			_refresh_piles()
		CombatEvent.Type.HAND_DISCARDED:
			await _discard_hand_views()
			_refresh_piles()
		CombatEvent.Type.CARD_SACRIFICED, CombatEvent.Type.CARD_PLAYED:
			_remove_hand_card(event.hand_index)
			_refresh_piles()
			await _wait(0.3)
		CombatEvent.Type.MANA_CHANGED, CombatEvent.Type.MANA_LOST:
			_refresh_mana()
		CombatEvent.Type.SEQUENCE_BROKEN, CombatEvent.Type.SEQUENCE_CLEARED:
			# Ethereal entries are exiled: they fade out of the column before they go.
			var exiled: Array[SequenceEntry] = event.entries_removed.filter(
					func(e: SequenceEntry) -> bool: return not e.is_enemy() and e.card.ethereal)
			if not exiled.is_empty() and not instant and is_inside_tree() and _beat() > 0.0:
				await _sequence_column.fade_entries(exiled, _beat() * 0.5)
			for removed: SequenceEntry in event.entries_removed:
				_sequence_column.remove_entry(removed)
			_sync_obi_juice()
			_refresh_piles()
			await _wait(0.3)
		CombatEvent.Type.CARDS_EXILED:
			await _exile_counter_pulse()
			_refresh_piles()
		CombatEvent.Type.MOON_PHASE_FIZZLED:
			_show_message("Not enough Moonlight for %s: the link fizzles" % event.entry.display_name())
			var moon_view: CombatantView = _views.get(_engine.witch)
			if moon_view != null:
				moon_view.spawn_popup("Moon-phase fizzles", blocked_color, popup_time)
			await _wait(0.4)
		CombatEvent.Type.PAW_CHANGED:
			_refresh_paw()
			match event.text:
				"armed":
					_show_message("Obi's Paw: the next card costs 0 mana")
				"disarmed":
					_show_message("")
		CombatEvent.Type.SECOND_WIND:
			_refresh_combatant(event.target)
			_flash_health(event.target, Color(1.0, 0.95, 0.7))
			_pop_health(event.target, "Second Wind!", heal_color, popup_time)
			_show_message("Second Wind keeps you on your feet" if _state.familiar_swallowed else "Second Wind: Obi keeps you on your feet")
			await _wait(0.8)
		CombatEvent.Type.GATE_RESOLVED:
			# A spender was played: its entry shows lit or unlit from now on; a paid gate flashes the meter.
			var lit: bool = event.text == "lit"
			_sequence_column.set_gate(event.entry, SequenceEntry.GATE_LIT if lit else SequenceEntry.GATE_UNLIT, not instant)
			if lit:
				_moonlight_meter.flash_paid(not instant)
		CombatEvent.Type.MOONLIGHT_LOCKED:
			_refresh_moonlight(true)
		CombatEvent.Type.FEAR_CHANGED:
			_refresh_fear(true)
		CombatEvent.Type.SACRIFICE_PRICE_CHANGED:
			_refresh_health_button()
		CombatEvent.Type.RECENT_LOSS_CHANGED:
			_refresh_combatant(event.target)
		CombatEvent.Type.HEALTH_SACRIFICED:
			_refresh_combatant(event.target)
			_flash_health(event.target, Color(1.0, 0.35, 0.3))
			_pop_health(event.target, "-%d" % event.amount, damage_color, popup_time)
			await _wait(0.3)
		CombatEvent.Type.MOONLIGHT_WASTED:
			_moonlight_meter.shake_room(not instant)
		CombatEvent.Type.DISCOUNT_CHANGED:
			_show_message("Next card -%d" % event.amount if event.amount > 0 else "")
		CombatEvent.Type.ENTRY_ADDED:
			_sequence_column.add_entry(event.entry)
			_sync_obi_juice()
			if event.entry_index >= 1:
				_sequence_linked = true
			await _wait(0.3)
		CombatEvent.Type.ACTIVATION:
			_sequence_column.highlight(event.entry)
			if not instant:
				_sfx.play_activation(event)
			var source_view: CombatantView = _views.get(event.source)
			var casts: bool = event.source != null and event.source.is_witch and event.entry != null and event.entry.card != null
			var flight: CardFlightPlan = null
			if casts:
				# The witch does not lunge: Obi casts a spell for the card's kind, every resolution (replays too),
				# and the card flies; the hit lands when it lands. This is the only place flights start (the drag
				# preview runs on an engine clone and never gets here; enemy turns have no card).
				flight = _plan_flight(event)
				_play_cast(event, flight.land_time() if event.entry.kind() == CardData.Kind.DEFENSE else 0.0)
				_launch_flight(event, flight)
			elif is_overlay() and _slots.has(event.source):
				_shot(event)
				_stage.play_lunge(_slots[event.source], _lunge_target_slot(event), _beat())
			if source_view != null:
				if not is_overlay() and not casts:
					source_view.play_lunge(1.0 if event.source.is_witch else -1.0, _beat())
				if event.action != null:
					# Enemy actions are not in the sequence: name the move over the enemy instead.
					source_view.spawn_popup(event.action.display_name, status_color, popup_time)
			if flight != null and not flight.is_empty():
				await _wait_seconds(flight.land_time())
			else:
				await _wait(0.5)
		CombatEvent.Type.SHIELD_CHANGED:
			_refresh_combatant(event.target)
			if event.text == "spent":
				if is_overlay() and _slots.has(event.target):
					_stage.play_hit(_slots[event.target], _beat())
				if target_view != null:
					target_view.play_flash(Color(0.6, 0.8, 1.0), _beat())
					target_view.spawn_popup("Shield", block_color, popup_time)
			elif target_view != null:
				target_view.spawn_popup("+%d Shield" % event.amount if event.amount > 0 else "Shield gone", block_color, popup_time)
			await _wait(0.4)
		CombatEvent.Type.ON_DEATH_TRIGGERED:
			if target_view != null:
				target_view.spawn_popup("On death!", blocked_color, popup_time)
			else:
				_show_message("%s bursts" % event.target.display_name)
			await _wait(0.4)
		CombatEvent.Type.ENEMY_SPAWNED:
			await _play_spawn(event)
		CombatEvent.Type.DAMAGE:
			_refresh_combatant(event.target)
			if event.target == _engine.witch and _state.shown[event.target].health <= 0:
				witch_fell.emit()
			_shot(event)
			if is_overlay() and _slots.has(event.target):
				_stage.play_hit(_slots[event.target], _beat())
			_flash_health(event.target, Color(1.0, 0.35, 0.3))
			if event.amount == 0 and event.blocked > 0:
				_pop_health(event.target, "Blocked %d" % event.blocked, block_color, popup_time)
			elif event.status != null:
				var haunt: bool = event.status is HauntStatus
				_pop_health(event.target, "%s -%d" % [event.status.display_name, event.amount], haunt_color if haunt else poison_color,
						popup_time, NumberPopup.DEFAULT_OUTLINE if haunt else poison_outline_color)
			else:
				var blocked: String = " (%d blocked)" % event.blocked if event.blocked > 0 else ""
				_pop_health(event.target, "-%d%s" % [event.amount, blocked], damage_color, popup_time)
			await _wait(0.5)
		CombatEvent.Type.BLOCK_GAINED:
			_refresh_combatant(event.target)
			_flash_health(event.target, Color(0.6, 0.8, 1.0))
			_pop_health(event.target, "+%d block" % event.amount, block_color, popup_time)
			await _wait(0.4)
		CombatEvent.Type.BLOCK_CLEARED:
			_refresh_combatant(event.target)
		CombatEvent.Type.HEAL:
			_refresh_combatant(event.target)
			_flash_health(event.target, Color(0.6, 1.0, 0.65))
			_pop_health(event.target, "+%d" % event.amount, heal_color, popup_time)
			await _wait(0.4)
		CombatEvent.Type.WOKEN:
			_refresh_combatant(event.target)
			if target_view != null:
				target_view.spawn_popup("Rude awakening! +%d" % event.amount if event.amount > 0 else "Woke up", dream_color, popup_time)
			await _wait(0.3)
		CombatEvent.Type.TURN_SKIPPED:
			if target_view != null:
				target_view.spawn_popup("Zzz" if event.text == "Asleep" else event.text, dream_color, popup_time)
			await _wait(0.5)
		CombatEvent.Type.PHASE_CHANGED:
			_refresh_combatant(event.target)
			_show_message("%s: %s" % [event.target.display_name, event.text] if not event.text.is_empty() else "%s changes!" % event.target.display_name)
			if target_view != null:
				target_view.play_flash(Color(0.8, 0.3, 1.0), _beat() * 2.0)
				target_view.spawn_popup(event.text if not event.text.is_empty() else "Phase two", blocked_color, popup_time)
			await _wait(1.0)
		CombatEvent.Type.STUNNED:
			_refresh_combatant(event.target)
			_show_message("%s is stunned" % event.target.display_name)
			if target_view != null:
				target_view.play_flash(Color(1.0, 0.85, 0.35), _beat() * 2.0)
				target_view.spawn_popup("Stunned!", heal_color, popup_time)
			await _wait(1.0)
		CombatEvent.Type.FAMILIAR_SWALLOWED:
			_swallow_to_tell = true
			_show_message("%s swallows %s!" % [event.source.display_name, _familiar_name()])
			_show_familiar(false, _beat() * 2.0)
			_refresh_spend_lock()
			await _wait(1.6)
		CombatEvent.Type.FAMILIAR_FREED:
			_show_message("%s is free!" % _familiar_name())
			_show_familiar(true, _beat() * 1.6)
			_refresh_spend_lock()
			await _wait(1.2)
		CombatEvent.Type.SPORE_ATTACHED:
			if event.hand_index >= 0 and event.hand_index < _hand_views.size():
				_hand_views[event.hand_index].bind(event.hand_index, event.card)
			_show_message("Spores on %s (%s)" % [event.card.display_name, "in your hand" if event.hand_index >= 0 else "in your draw pile"])
			var spored_view: CombatantView = _views.get(event.source)
			if spored_view != null:
				spored_view.spawn_popup("Spores", spore_color, popup_time)
			await _wait(0.4)
		CombatEvent.Type.SPORE_TRIGGERED:
			var witch_view: CombatantView = _views.get(_engine.witch)
			if witch_view != null:
				witch_view.play_flash(spore_color, _beat() * 2.0)
				witch_view.spawn_popup("Spores!", spore_color, popup_time)
			_show_message("The spores on %s burst" % event.card.display_name)
			await _wait(0.5)
		CombatEvent.Type.CARDS_ADDED:
			_refresh_piles()
			if not event.cards.is_empty():
				_show_message("%d %s added to your %s pile" % [event.amount, event.cards[0].display_name, event.text])
			await _wait(0.4)
		CombatEvent.Type.STATUS_APPLIED:
			_refresh_combatant(event.target)
			if _is_moonlight_event(event):
				_refresh_moonlight(true)
			elif target_view != null and event.status != null:
				target_view.spawn_popup(event.status.display_name, status_color, popup_time)
			await _wait(0.3)
		CombatEvent.Type.STATUS_CHANGED, CombatEvent.Type.STATUS_EXPIRED:
			_refresh_combatant(event.target)
			if _is_moonlight_event(event):
				_refresh_moonlight(true)
			elif target_view != null and not event.text.is_empty():
				target_view.spawn_popup(event.text, dream_color, popup_time)
				await _wait(0.4)
		CombatEvent.Type.ATTACK_BONUS_CHANGED:
			_refresh_combatant(event.target)
			if target_view != null:
				var bonus_text: String = "%+d" % event.amount if event.amount != 0 else "gone"
				target_view.spawn_popup("%s %s" % [target_view.attack_bonus_label, bonus_text], status_color, popup_time)
			await _wait(0.3)
		CombatEvent.Type.EFFECT_FAILED:
			var failed_view: CombatantView = target_view if target_view != null else _views.get(event.source)
			if failed_view != null:
				failed_view.spawn_popup(event.text.get_slice(" to ", 0) if event.text.begins_with("Immune") else "Fizzled", blocked_color, popup_time)
			await _wait(0.3)
		CombatEvent.Type.ENEMY_DIED:
			if is_overlay() and _slots.has(event.target):
				_stage.play_death(_slots[event.target], _beat() * 2.0)
				_shot(event)  # the group shrank: the camera comes back in at once
			if target_view != null:
				target_view.play_death(_beat() * 2.0)
			await _wait(1.0)
		CombatEvent.Type.INTENT_CHANGED:
			if target_view != null and event.target != null:
				_show_intent(event.target, event.action)
		CombatEvent.Type.AIM_CHANGED:
			_refresh_aim_marker()
		CombatEvent.Type.FIGHT_ENDED:
			_refresh_aim_marker(true)
			_shot(event)
		CombatEvent.Type.FIGHT_STARTED:
			pass
		_:
			pass


## Lights up who was hit, healed or shielded; the witch's ball lights up with her.
func _flash_health(who: Combatant, color: Color) -> void:
	var view: CombatantView = _views.get(who)
	if view != null:
		view.play_flash(color, _beat())
	if who != null and who.is_witch:
		_health_ball.flash(color, _beat())


## A number about health or block: out of the witch's ball, or over the enemy.
func _pop_health(who: Combatant, text: String, color: Color, seconds: float, outline: Color = NumberPopup.DEFAULT_OUTLINE) -> void:
	if who != null and who.is_witch:
		_health_ball.spawn_popup(text, color, seconds, outline)
	elif _views.has(who):
		_views[who].spawn_popup(text, color, seconds, outline)


## The UI signal that the turn ended by itself: a "TURN OVER" notice over the battlefield and a pulse on End Turn.
func _show_turn_notice(reason: String) -> void:
	_turn_notice_label.text = "TURN OVER\n%s" % reason.get_slice(":", 0)
	_turn_notice.visible = true
	_turn_notice.modulate = Color.WHITE
	_end_turn_button.modulate = Color(1.0, 0.85, 0.5)
	var seconds: float = _beat() * turn_notice_beats
	if seconds <= 0.0 or not is_inside_tree():
		_turn_notice.visible = false
		_end_turn_button.modulate = Color.WHITE
		return
	var tween: Tween = create_tween()
	tween.tween_interval(seconds * 0.75)
	tween.tween_property(_turn_notice, "modulate:a", 0.0, seconds * 0.25)
	tween.parallel().tween_property(_end_turn_button, "modulate", Color.WHITE, seconds * 0.25)
	await tween.finished
	_turn_notice.visible = false


## Whether the "turn over" notice is showing (tests).
func is_turn_notice_visible() -> bool:
	return _turn_notice.visible


func _finish_fight() -> void:
	_finished = true
	_refresh_aim_marker()
	_result = _engine.make_result()
	_banner_title.text = "VICTORY" if _result.won else "DEFEAT"
	_banner_title.add_theme_color_override(&"font_color", extend_color if _result.won else blocked_color)
	_banner_detail.text = "Turns: %d   Health left: %d / %d\nClick to continue" % [_result.turns, _result.health, _engine.witch.max_health]
	_banner.visible = true
	if is_overlay():
		# The overlay always reports back (the host decides what follows) and never routes.
		_banner_detail.text = "Turns: %d   Health left: %d / %d" % [_result.turns, _result.health, _engine.witch.max_health]
		if not instant and overlay_banner_seconds > 0.0 and is_inside_tree():
			var overlay_tween: Tween = create_tween()
			overlay_tween.tween_interval(overlay_banner_seconds)
			await overlay_tween.finished
		return_to_caller()
		return
	if not instant and banner_seconds > 0.0 and is_inside_tree() and auto_return:
		var tween: Tween = create_tween()
		tween.tween_interval(banner_seconds)
		await tween.finished
	if auto_return and is_inside_tree():
		return_to_caller()


## Reports the result to the caller and routes back (overlay mode: only reports). Safe to call more than once.
func return_to_caller() -> void:
	if _result == null:
		_result = _engine.make_result() if _engine != null else CombatResult.new()
	if _returned:
		return
	_returned = true
	combat_finished.emit(_result)
	if is_overlay():
		return
	SceneRouter.return_to_caller({SceneRouter.KEY_COMBAT_RESULT: _result}, &"main_menu")


var _returned: bool = false
var _loss_announced: bool = false
#endregion


#region Refresh
## Adds a hand view per card and returns them. Animated, they start hidden until [method _deal_hand_cards] flies them in.
func _add_hand_cards(cards: Array[CardData]) -> Array[HandCard]:
	var added: Array[HandCard] = []
	for card: CardData in cards:
		var hand_card: HandCard = HAND_CARD_SCENE.instantiate()
		_hand_row.add_child(hand_card)
		hand_card.bind(_hand_views.size(), card)
		hand_card.pressed.connect(_on_hand_pressed)
		hand_card.double_clicked.connect(_on_hand_double_clicked)
		hand_card.hover_changed.connect(_on_hand_hover_changed)
		hand_card.sacrifice_requested.connect(_on_hand_sacrifice_requested)
		_configure_peek(hand_card)
		_hand_views.append(hand_card)
		added.append(hand_card)
		if _hand_animated():
			hand_card.prepare_deal()
	_update_hand_layout()
	_refresh_hand_pointer_order.call_deferred()
	return added


func _remove_hand_card(index: int) -> void:
	if index < 0 or index >= _hand_views.size():
		return
	var hand_card: HandCard = _hand_views[index]
	_hand_views.remove_at(index)
	_hand_row.remove_child(hand_card)
	hand_card.queue_free()
	if _dragged == hand_card:
		_dragged = null
	if _hovered_card == hand_card:
		_hovered_card = null
	if _touch_selected == hand_card:
		_touch_selected = null
	if _focused_card == hand_card:
		_focused_card = null
	_refresh_hand_pointer_order.call_deferred()
	for i: int in _hand_views.size():
		_hand_views[i].index = i
	_update_hand_layout()


## The hand is a fan: the cards overlap by [member hand_overlap] (more when many cards are held; there is no maximum
## hand size), lean out from the middle and sit lower toward the ends on an arc.
func _update_hand_layout() -> void:
	var count: int = _hand_views.size()
	var gap: int = -int(hand_overlap)
	if count > 1:
		var available: float = _hand_row.size.x if _hand_row.size.x > 0.0 else 1320.0
		gap = mini(gap, int((available - count * CardView.SIZE.x) / float(count - 1)))
	_hand_row.add_theme_constant_override(&"separation", gap)
	var middle: float = (count - 1) * 0.5
	for hand_card: HandCard in _hand_views:
		var steps: float = hand_card.index - middle
		hand_card.set_fan(clampf(steps * hand_fan_degrees, -hand_fan_max_degrees, hand_fan_max_degrees),
				hand_fan_arc * steps * steps)
	_hand_spread_stale = true
	_refresh_affordability()


func _refresh_affordability() -> void:
	for hand_card: HandCard in _hand_views:
		hand_card.set_affordable(_engine.live_cost(hand_card.card) <= _state.mana)


## Whenever the player can act the shown state equals the engine, so every hand card shows its live cost and live
## numbers (SDD 6 FR-13, FR-18, FR-19). During a playback the engine is ahead, so cards keep what they showed.
func _refresh_hand_live() -> void:
	if _busy or _engine == null:
		return
	for hand_card: HandCard in _hand_views:
		hand_card.set_live(_engine.live_cost(hand_card.card), _engine.live_info(hand_card.card))
	_refresh_affordability()


## Whether the hand's deal and discard are animated (not instant, in the tree, a real beat).
func _hand_animated() -> bool:
	return not instant and is_inside_tree() and _beat() > 0.0


## Seconds of a hand animation at the current playback speed.
func _hand_seconds(seconds: float) -> float:
	return seconds / maxf(playback_speed, 0.01)


## Dealing: the new cards fly from the draw pile into their place in the fan, one after another
## ([member hand_deal_stagger] apart), small at the pile and full size as they land. Returns when the last has landed.
func _deal_hand_cards(cards: Array[HandCard]) -> void:
	if cards.is_empty():
		return
	# The hand row places its children deferred: wait for the layout before measuring where they rest.
	await get_tree().process_frame
	var from: Vector2 = _draw_pile.get_global_rect().get_center()
	var stagger: float = _hand_seconds(hand_deal_stagger)
	var seconds: float = _hand_seconds(hand_deal_seconds)
	for i: int in cards.size():
		if is_instance_valid(cards[i]):
			cards[i].fly_in(from, hand_deal_start_scale, seconds, i * stagger)
	await get_tree().create_timer((cards.size() - 1) * stagger + seconds, false).timeout


## End of turn: the hand flies to the discard pile one card after another (left to right), shrinking, then
## the views are removed.
func _discard_hand_views() -> void:
	var views: Array[HandCard] = _hand_views.duplicate()
	if _hand_animated() and not views.is_empty():
		var to: Vector2 = _discard_pile.get_global_rect().get_center()
		var stagger: float = _hand_seconds(hand_deal_stagger)
		var seconds: float = _hand_seconds(hand_discard_seconds)
		for i: int in views.size():
			views[i].fly_out(to, hand_discard_end_scale, seconds, i * stagger)
		await get_tree().create_timer((views.size() - 1) * stagger + seconds, false).timeout
	for i: int in range(_hand_views.size() - 1, -1, -1):
		_remove_hand_card(i)
	await _wait(0.1)


## The card the hand makes room for: dragged first, then touch-selected, hovered, focused (null when none).
func _raised_hand_card() -> HandCard:
	for candidate: HandCard in [_dragged, _touch_selected, _hovered_card, _focused_card]:
		if candidate != null and is_instance_valid(candidate) and candidate.is_raised() \
				and _hand_views.has(candidate):
			return candidate
	return null


## The cards beside the raised card slide [member hand_spread_pixels] outward to uncover it (each side as a whole).
## Cheap enough to run every frame: it only acts when the raised card or the hand changes.
func _refresh_hand_spread() -> void:
	var raised: HandCard = _raised_hand_card()
	if raised == _spread_card and not _hand_spread_stale:
		return
	_spread_card = raised
	_hand_spread_stale = false
	for hand_card: HandCard in _hand_views:
		var offset: float = 0.0
		if raised != null and hand_card != raised:
			offset = -hand_spread_pixels if hand_card.index < raised.index else hand_spread_pixels
		hand_card.set_spread(offset)


## The exile counter counts the cards that just left the sequence for good and flashes.
func _exile_counter_pulse() -> void:
	_refresh_exile()
	if instant or not is_inside_tree() or _beat() <= 0.0:
		return
	_exile_label.modulate = Color(1.0, 0.9, 0.5)
	create_tween().tween_property(_exile_label, "modulate", Color.WHITE, _beat() * 0.8)
	await _wait(0.2)


func _refresh_exile() -> void:
	_exile_label.visible = _state.exile_count > 0
	_exile_label.text = "Exiled %d" % _state.exile_count


func _refresh_mana() -> void:
	var gained: bool = _state.mana > _mana_pool.get_shown_mana()
	_mana_pool.show_mana(_state.mana, _engine.settings.mana_per_turn, _busy and not instant)
	if gained and _busy:
		_mana_pool.flash(mana_gain_color, _beat())
	_end_turn_button.self_modulate.a = end_turn_idle_alpha if _state.mana > 0 else 1.0
	_refresh_affordability()


## The witch's Moonlight changed (gained, locked, freed, emptied): the meter beside the sequence column and the spend clauses on
## the hand cards follow the SHOWN values (free and locked), also in the middle of a replay. A hand card lights its
## clause by FREE Moonlight only.
func _refresh_moonlight(animate: bool = false) -> void:
	var shown_moonlight: int = _state.moonlight()
	_moonlight_meter.show_meter(shown_moonlight, _state.moonlight_locked, animate and not instant)
	for hand_card: HandCard in _hand_views:
		hand_card.set_moonlight(shown_moonlight)


## The SHOWN Fear on the meter and on the hand cards' spend clauses.
func _refresh_fear(animate: bool = false) -> void:
	_fear_meter.show_fear(_state.fear, animate and not instant)
	for hand_card: HandCard in _hand_views:
		hand_card.set_fear(_state.fear)


func _familiar_name() -> String:
	return String(_request.familiar).capitalize()


## The familiar leaves the stage or comes back, whoever draws it.
func _show_familiar(present: bool, seconds: float) -> void:
	if instant:
		seconds = 0.0
	if is_overlay():
		_stage.show_familiar(present, seconds)
	else:
		_obi_view.show_present(present, seconds)


## While the SHOWN familiar is swallowed the meter carries a padlock and no hand card lights its spend clause.
func _refresh_spend_lock() -> void:
	var reason: String = ""
	if _state.familiar_swallowed:
		var holder: String = "the enemy in front"
		for enemy: Combatant in _state.enemies:
			if enemy.enemy_data.phase_two_swallows_familiar and enemy.enemy_data.phase_two_partner != null:
				holder = enemy.enemy_data.phase_two_partner.display_name
		reason = "%s is swallowed: no card can spend %s until you defeat %s." % [
				_familiar_name(), "Fear" if _engine.uses_fear() else "Moonlight", holder]
	_moonlight_meter.set_spend_lock(reason)
	_fear_meter.set_spend_lock(reason)
	for hand_card: HandCard in _hand_views:
		hand_card.set_spend_locked(_state.familiar_swallowed)


func _refresh_health_button() -> void:
	if _engine == null or not _engine.sacrifices_health():
		return
	_mana_pool.show_health_sacrifice(_state.sacrifice_price, _engine.rules.mana_per_sacrifice,
			_engine.rules.fear_per_sacrifice if _engine.uses_fear() else 0,
			not _busy and not _finished and _engine.can_sacrifice_health())


## Whether [param event] changes the witch's Moonlight status.
func _is_moonlight_event(event: CombatEvent) -> bool:
	return event.target != null and event.target.is_witch and event.status != null and event.status.id == &"moonlight"


func _refresh_piles() -> void:
	_draw_pile.show_count(_state.draw_count)
	_discard_pile.show_count(_state.discard_count)
	_refresh_exile()


## An enemy spawned: its actor (overlay) or view (standalone row, right after the spawner) appears. One that comes in
## front of its living spawner (a phase-two partner) stands on the witch's side of it.
func _play_spawn(event: CombatEvent) -> void:
	var enemy: Combatant = event.target
	var slot: int = _next_enemy_slot
	_next_enemy_slot += 1
	var in_front: bool = _state.enemies.has(event.source) and event.amount <= _state.enemies.find(event.source)
	if is_overlay():
		_stage.add_enemy_actor(slot, _slots.get(event.source, CombatStage.WITCH), enemy.enemy_data, in_front)
		_shot(event)  # re-frame at once (pull back until everyone fits), even mid player turn
	var view: CombatantView = _add_enemy_view(enemy, slot)
	if not is_overlay():
		var spawner_view: CombatantView = _views.get(event.source)
		if spawner_view != null and spawner_view.get_parent() == _enemy_row:
			_enemy_row.move_child(view, spawner_view.get_index() + (0 if in_front else 1))
		var living: int = _engine.enemies.filter(func(e: Combatant) -> bool: return e.is_alive()).size()
		_enemy_row.add_theme_constant_override(&"separation", 24 if living <= 3 else 8)
	else:
		_place_view(view, slot, {slot: _stage.get_screen_anchor(slot), CombatStage.feet_key(slot): _stage.get_feet_anchor(slot)})
	_refresh_combatant(enemy)
	view.play_flash(Color(1, 1, 1), _beat())
	view.spawn_popup("Appears" if in_front else "Spawned", status_color, _beat() * popup_beats)
	await _wait(0.4)


func _refresh_combatant(who: Combatant) -> void:
	var view: CombatantView = _views.get(who)
	var shown: CombatViewState.Shown = _state.shown.get(who)
	if view == null or shown == null:
		return
	if who.is_witch:
		_health_ball.show_health(shown.health, shown.max_health, _state.recent_loss, _busy and not instant)
		_health_ball.show_block(shown.block)
	else:
		view.show_health(shown.health, shown.max_health)
		view.show_block(shown.block)
	view.show_statuses(_badge_statuses(who, shown), shown.attack_bonus, shown.shield_charges)
	if not who.is_witch:
		var note: String = ""
		view.set_stunned(shown.stunned)
		if shown.find_status(&"sleep") >= 0:
			note = "Asleep: skips its turn"
		elif shown.find_status(&"tempted") >= 0:
			note = "Tempted: also hits another enemy" if _state.enemies.size() > 1 else "Tempted: also hits itself"
		view.set_intent_note(note)


## The status badges of a combatant: the witch's Moonlight has its own meter, so it gets no badge.
func _badge_statuses(who: Combatant, shown: CombatViewState.Shown) -> Array[Dictionary]:
	if not who.is_witch:
		return shown.statuses
	var out: Array[Dictionary] = []
	for status: Dictionary in shown.statuses:
		if status["id"] != &"moonlight":
			out.append(status)
	return out


func _refresh_buttons() -> void:
	_refresh_paw()
	_refresh_health_button()
	_end_turn_button.disabled = _busy or _finished or (_engine != null and _engine.is_over())


## Shows [param enemy]'s intent icons. The numbers are computed from the live engine: mid-playback they may
## already include later events of the same batch; _refresh_all at the end of every batch (when the shown state
## equals the engine) makes them exact.
func _show_intent(enemy: Combatant, action: EnemyActionData) -> void:
	if _views.has(enemy):
		_views[enemy].show_intent(action, IntentForecast.parts(_engine, enemy, action))


func _refresh_all() -> void:
	for who: Combatant in _views:
		_refresh_combatant(who)
	for enemy: Combatant in _state.enemies:
		_show_intent(enemy, _state.intents.get(enemy))
	_refresh_mana()
	_refresh_moonlight()
	_refresh_fear()
	_refresh_spend_lock()
	_refresh_health_button()
	_refresh_piles()
	_refresh_aim_marker()
	_turn_label.text = "Turn %d" % _state.turn
#endregion
