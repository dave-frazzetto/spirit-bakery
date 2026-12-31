class_name CombatEvent
extends RefCounted
## One recorded happening in a fight. The engine resolves everything instantly and appends these to its
## event log; the scene plays them back as animations (SDD 7.6 "Logic vs presentation").

enum Type {
	FIGHT_STARTED,
	PLAYER_TURN_STARTED, ## amount = turn number.
	ENEMY_TURN_STARTED,
	TURN_AUTO_ENDED, ## The player turn ends by itself: no hand card can be played any more. text = reason.
	CARDS_DRAWN, ## target = witch, amount = count drawn, cards = the cards.
	HAND_DISCARDED, ## End of the player turn: the whole hand goes to the discard pile. target = witch, cards = the discarded cards, amount = count.
	PILE_RESHUFFLED, ## Discard shuffled into the draw pile.
	CARD_SACRIFICED, ## card, hand_index, amount = mana gained.
	CARD_PLAYED, ## card, hand_index, amount = cost paid, target = the enemy the play aims at (the aim after this play; null when no enemy is left).
	MANA_CHANGED, ## amount = new mana total.
	MANA_LOST, ## amount = unused mana discarded at end of turn.
	SEQUENCE_BROKEN, ## text = reason; entries_removed lists the entries that vanished.
	SEQUENCE_CLEARED, ## The player turn ended: entries_removed lists the entries that vanished.
	ENTRY_ADDED, ## entry, entry_index (player cards only: enemy actions never join the sequence).
	ACTIVATION, ## An entry starts resolving: source, entry, entry_index (-1 for an enemy action, which is not in the sequence), action (enemy actions), replay (false = first resolution of that entry).
	DAMAGE, ## source, target, amount = health lost, blocked = absorbed by block. A status tick at the end of a turn (Poison) has source = target = the owner, blocked 0, status = the ticking status and text = its name. Recoil: source = the witch, target = the attacker, status = the Recoil.
	BLOCK_GAINED, ## target, amount.
	BLOCK_CLEARED, ## target, amount = block that wore off.
	HEAL, ## target, amount = health actually restored.
	STATUS_APPLIED, ## target, status, amount = stack count after applying.
	STATUS_CHANGED, ## target, status, amount = stack count now (stacks spent or changed without a new application).
	STATUS_EXPIRED, ## target, status. Every status expires at the end of its owner's turn (Recoil at the start of the next one). text = what to show, usually empty.
	ATTACK_BONUS_CHANGED, ## target, amount = total permanent attack bonus (Swell trait) now.
	EFFECT_FAILED, ## An effect could not happen (for example the target is immune). text explains, status = the blocked status.
	WOKEN, ## A sleeping target woke up: target, amount = Awakening bonus damage of the hit that woke it (0 = woken by an effect). STATUS_EXPIRED of the Sleep follows.
	TURN_SKIPPED, ## An enemy skipped its turn: target, text = why ("Asleep", "Nothing to do": the action it showed left its loop).
	PHASE_CHANGED, ## target = enemy entering phase two, text = phase name. STATUS_EXPIRED for each cleansed status follows, then FAMILIAR_SWALLOWED and its partner's ENEMY_SPAWNED if it brings one, then INTENT_CHANGED.
	SPORE_ATTACHED, ## A spore attached to a witch card: card = the spored copy, hand_index = its hand slot (-1 = in the draw pile), source = the enemy.
	SPORE_TRIGGERED, ## A spored card was played: card, source = witch. The spore's effect events follow.
	CARDS_ADDED, ## Cards made by an effect: cards, amount = count, text = "draw" or "discard" (the pile they went to).
	ENEMY_DIED, ## target = the fallen enemy.
	INTENT_CHANGED, ## target = enemy, action = what it will do next turn.
	FIGHT_ENDED, ## text = "won" or "lost".
	AIM_CHANGED, ## The witch's aim moved: target = the newly aimed enemy (null when none is left). After an explicit aim, or when the aimed enemy died (falls back to the front enemy).
	DISCOUNT_CHANGED, ## The discount on the next card played changed (Moonrise sets it, a play uses it up, the turn end drops it): amount = discount now.
	CARDS_EXILED, ## Ethereal cards left the sequence for good (after SEQUENCE_BROKEN / SEQUENCE_CLEARED): cards, amount = count.
	MOON_PHASE_FIZZLED, ## A Moon-phase card could not pay its Moonlight: entry, entry_index, amount = the cost, text. The card played after it breaks the sequence and starts a new one (nothing was spent).
	SHIELD_CHANGED, ## target, amount = shield charges now, text = "spent" (a hit spent one and dealt 0) or "gained".
	ON_DEATH_TRIGGERED, ## target = the dead enemy whose on-death effects resolve now (their events follow). After its ENEMY_DIED.
	PAW_CHANGED, ## Obi's Paw: amount = uses left (not counting an armed one), text = "armed", "disarmed" or "spent".
	SECOND_WIND, ## A lethal hit left the witch standing: target = witch, amount = her health now (Second Wind, once per run).
	ENEMY_SPAWNED, ## target = the new enemy, source = the spawner (alive or just dead), amount = its index in CombatEngine.enemies. INTENT_CHANGED for it follows.
	GATE_RESOLVED, ## A spend gate was evaluated, once, when its card was played, right after ENTRY_ADDED and before the replay (PRD new-moonlight-meter FR-4): entry, entry_index, amount = the Moonlight it asks, text = "lit" (paid; its STATUS_CHANGED and MOONLIGHT_LOCKED came just before) or "unlit". Never recorded again for that entry.
	MOONLIGHT_LOCKED, ## The reserve meter's LOCKED Moonlight changed: amount = locked now (a payment locked its cost, after its STATUS_CHANGED; 0 when a break frees the locked room (the free Moonlight stays) and when the end of the turn empties the meter, right after the free Moonlight's STATUS_EXPIRED), entry = the paying entry (null when freed or emptied).
	MOONLIGHT_WASTED, ## Moonlight gained with no room left in the meter was lost: target = witch, amount = lost.
	FEAR_CHANGED, ## The witch's Fear changed: target = witch, amount = Fear now.
	HEALTH_SACRIFICED, ## The witch paid health for mana (not a hit): target = witch, amount = health paid. MANA_CHANGED follows.
	SACRIFICE_PRICE_CHANGED, ## amount = the health the next sacrifice costs.
	RECENT_LOSS_CHANGED, ## The healable (grey) part of the witch's health bar changed: target = witch, amount = its size now.
	STUNNED, ## target = an enemy that reached its phase two and waits for its next turn to change. INTENT_CHANGED (action null) follows.
	FAMILIAR_SWALLOWED, ## The familiar is gone and its resource cannot be spent: source = the enemy that swallowed it. After its PHASE_CHANGED, before its partner's ENEMY_SPAWNED.
	FAMILIAR_FREED, ## The familiar is back: spend cards played from now on can be lit. After the ENEMY_DIED that freed it.
}

var type: Type = Type.FIGHT_STARTED
var source: Combatant
var target: Combatant
var amount: int = 0
var blocked: int = 0
var text: String = ""
var card: CardData
var action: EnemyActionData
var entry: SequenceEntry
## Position of [member entry] in the sequence when the event happened (-1 when not applicable).
var entry_index: int = -1
## True when an ACTIVATION / effect event belongs to a replay of an entry that already resolved earlier.
var replay: bool = false
var status: StatusEffect
var cards: Array[CardData] = []
## Hand position the card left (CARD_PLAYED / CARD_SACRIFICED), so a view can mirror the hand.
var hand_index: int = -1
var entries_removed: Array[SequenceEntry] = []


static func make(event_type: Type) -> CombatEvent:
	var event := CombatEvent.new()
	event.type = event_type
	return event


func _to_string() -> String:
	return "%s(amount=%d, text=%s)" % [Type.keys()[type], amount, text]
