class_name ShotPlan
extends RefCounted
## Which camera shot a combat event asks for (SDD 9, enemy-turn shots). Node-free: the combat scene fills a
## [Context] per event, asks [method plan] and hands the result to [method CombatStage.play_shot]. Every number
## comes from [FightCameraSettings].

const NONE := -1


class Result extends RefCounted:
	## A [enum CombatStage.Shot], or [constant ShotPlan.NONE].
	var shot: int = ShotPlan.NONE
	var slot: int = CombatStage.WITCH
	var intensity: float = 0.0
	var duration: float = 0.0

	func is_none() -> bool:
		return shot == ShotPlan.NONE


class Context extends RefCounted:
	var slots: Dictionary[Combatant, int] = {}
	var witch: Combatant
	var speed: float = 1.0
	## Instant playback or no beat at all: no camera moves.
	var instant: bool = false
	## The player's "Disable camera movements" setting.
	var motion_disabled: bool = false
	## The fight is staged in depth (push-ins and the victory ease exist); false in the flat-row fallback, which still
	## re-frames for spawns and deaths.
	var depth: bool = false
	## An enemy turn is being played.
	var enemy_turn: bool = false
	## An ENEMY_ACT was issued since the enemy turn started.
	var acted_this_turn: bool = false
	## The living group changed (an enemy spawned or died): the home shot must re-frame.
	var frame_dirty: bool = false
	## Seconds of the Victory banner; the victory ease needs a banner to play under.
	var banner_seconds: float = 0.0
	var settings: FightCameraSettings


static func plan(event: CombatEvent, ctx: Context) -> Result:
	var result := Result.new()
	var settings: FightCameraSettings = ctx.settings
	if settings == null:
		return result
	# A spawn or a death re-frames at once, in every formation and at every speed (instant snaps): whenever the
	# player can act, every living enemy is on screen.
	if ctx.frame_dirty and (event.type == CombatEvent.Type.ENEMY_SPAWNED or event.type == CombatEvent.Type.ENEMY_DIED):
		return _home(result, ctx, settings)
	if ctx.instant:
		return result
	match event.type:
		CombatEvent.Type.ACTIVATION:
			var source: Combatant = event.source
			if source == null or source == ctx.witch or event.action == null:
				return result
			if not ctx.depth or ctx.motion_disabled or not ctx.slots.has(source):
				return result
			var strength: float = settings.push_scale(ctx.speed)
			if not action_attacks(event.action):
				strength *= settings.non_attack_push_fraction
			result.shot = CombatStage.Shot.ENEMY_ACT
			result.slot = ctx.slots[source]
			result.intensity = strength
			result.duration = settings.push_in_seconds * settings.time_scale(ctx.speed)
		CombatEvent.Type.DAMAGE:
			var source: Combatant = event.source
			if not ctx.enemy_turn or ctx.motion_disabled or event.status != null:
				return result
			if event.target == null or event.target != ctx.witch:
				return result
			if source == null or source == ctx.witch or source == event.target or not ctx.slots.has(source):
				return result
			var size: float = kick_size(event.amount, event.blocked, settings, ctx.speed)
			if size <= 0.0:
				return result
			result.shot = CombatStage.Shot.KICK
			result.slot = ctx.slots[source]
			result.intensity = size
			result.duration = settings.kick_seconds * settings.time_scale(ctx.speed)
		CombatEvent.Type.FIGHT_ENDED:
			if event.text != "won" or not ctx.depth or ctx.motion_disabled or ctx.banner_seconds <= 0.0:
				return result
			result.shot = CombatStage.Shot.VICTORY
			result.slot = CombatStage.WITCH
			result.intensity = settings.victory_push_fraction
			result.duration = minf(settings.victory_ease_seconds * settings.time_scale(ctx.speed), ctx.banner_seconds * settings.victory_max_banner_fraction)
		CombatEvent.Type.PLAYER_TURN_STARTED:
			# The safety net after an enemy turn: back home from a push-in (depth only), or a re-frame still pending.
			if not ((ctx.acted_this_turn and ctx.depth) or ctx.frame_dirty):
				return result
			if ctx.motion_disabled and not ctx.frame_dirty:
				return result
			return _home(result, ctx, settings)
	return result


## The HOME shot: a short ease scaled by the playback speed, a snap when instant or with camera movements disabled.
static func _home(result: Result, ctx: Context, settings: FightCameraSettings) -> Result:
	result.shot = CombatStage.Shot.HOME
	result.slot = CombatStage.WITCH
	result.intensity = 1.0
	if ctx.instant or ctx.motion_disabled:
		result.duration = 0.0
	else:
		result.duration = minf(settings.home_ease_seconds * settings.time_scale(ctx.speed), settings.max_added_seconds * settings.time_scale(ctx.speed))
	return result


## True when the action hurts: it has a damage effect, else its intent says so.
static func action_attacks(action: EnemyActionData) -> bool:
	for effect: CardEffect in action.effects:
		if effect is DamageEffect:
			return true
	return action.intent == EnemyActionData.Intent.ATTACK


## Kick amplitude of a hit that took [param damage] health and had [param blocked] absorbed; 0 when neither.
static func kick_size(damage: int, blocked: int, settings: FightCameraSettings, speed: float) -> float:
	var scale: float = settings.kick_scale(speed)
	if damage <= 0:
		return settings.kick_clank_size * scale if blocked > 0 else 0.0
	var t: float = clampf(float(damage) / float(maxi(settings.kick_full_damage, 1)), 0.0, 1.0)
	return lerpf(settings.kick_min_size, settings.kick_max_size, t) * scale
