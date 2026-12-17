class_name LevelReveal
extends Control
## The screen of Obi's level-up offers (PRD `level-up-crystal-ball-reveal`): it covers the dungeon, deals the offer's
## cards face down and turns them over one by one in ascending rarity; then the player picks on the same cards
## ([RewardPicker], a child of this scene). It stays up for a whole batch of levels.
##
## The host ([DungeonRun]) owns the offers: it calls [method play] for each one, [method redeal] after a reroll,
## [method show_ready] for an offer restored from a save and [method close] when none is left, and listens to the
## picker's signals. Offers come in already sorted ([method LevelRevealPlan.sorted]).

## The cards are face up and can be picked.
signal revealed()

@export var settings: LevelRevealSettings

@onready var _backdrop: ColorRect = %Backdrop
@onready var _picker: RewardPicker = %RewardPicker

## Counts the sequences started: one that finds a newer number after a wait has been replaced and stops.
var _sequence: int = 0
var _tween: Tween
## The card just taken (it leaves last); -1 when the offer was skipped.
var _taken: int = -1


func _ready() -> void:
	_picker.card_chosen.connect(func(card: CardData) -> void: _taken = _picker.get_offer().find(card))
	_picker.skipped.connect(func() -> void: _taken = -1)
	cancel()


func get_picker() -> RewardPicker:
	return _picker


## Deals [param offer] face down and reveals it; the first offer of a batch opens the screen. [param instant]
## (tests): the cards lie face up at once.
func play(offer: Array[CardData], rerolls_left: int = -1, instant: bool = false) -> void:
	if instant:
		show_ready(offer, rerolls_left)
		return
	var sequence: int = _begin()
	var already_open: bool = visible and _backdrop.modulate.a >= 1.0
	_open_screen()
	if already_open:
		if not await _clear_table(sequence):
			return
	else:
		_picker.clear()
		_new_tween().tween_property(_backdrop, ^"modulate:a", 1.0, settings.fade_in_seconds)
		if not await _tween_done(sequence):
			return
	await _deal_and_flip(sequence, offer, rerolls_left, false)


## A reroll: new backs in place of the cards, then quick flips that are the same for every rarity.
func redeal(offer: Array[CardData], rerolls_left: int = -1, instant: bool = false) -> void:
	if instant:
		show_ready(offer, rerolls_left)
		return
	await _deal_and_flip(_begin(), offer, rerolls_left, true)


## Shows [param offer] face up, with no reveal (an offer restored from a save).
func show_ready(offer: Array[CardData], rerolls_left: int = -1) -> void:
	_begin()
	_open_screen()
	_backdrop.modulate.a = 1.0
	_picker.show_offer(offer, rerolls_left)
	revealed.emit()


## No offer is left: the cards leave and the screen fades out. The pointer reaches the dungeon again at once.
func close(instant: bool = false) -> void:
	if not visible:
		return
	if instant:
		cancel()
		return
	var sequence: int = _begin()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not await _clear_table(sequence):
		return
	_new_tween().tween_property(self, ^"modulate:a", 0.0, settings.fade_out_seconds)
	if await _tween_done(sequence):
		cancel()


## Takes the screen down at once, from any step (the run was abandoned).
func cancel() -> void:
	_begin()
	_picker.clear()
	_backdrop.modulate.a = 0.0
	hide()


func _open_screen() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 1.0
	show()


func _deal_and_flip(sequence: int, offer: Array[CardData], rerolls_left: int, plain: bool) -> void:
	_picker.deal(offer, rerolls_left)
	if plain:
		_picker.get_buttons().modulate.a = 1.0  # They stay put (disabled) while the new cards turn.
	else:
		var tween: Tween = _new_tween().set_parallel()
		for view: RewardCard in _picker.get_cards():
			view.get_turn().modulate.a = 0.0
			tween.tween_property(view.get_turn(), ^"modulate:a", 1.0, settings.backs_fade_seconds)
		if not await _tween_done(sequence) or not await _wait(sequence, settings.backs_pause_seconds):
			return
	for step: LevelRevealPlan.Step in LevelRevealPlan.steps(offer, settings, plain):
		_picker.get_cards()[step.index].add_flip(_new_tween(), step.flip_seconds)
		if not await _tween_done(sequence) or not await _wait(sequence, step.pause_seconds):
			return
	if not await _wait(sequence, settings.pick_guard_seconds):
		return
	_picker.open(settings.leave_seconds)
	revealed.emit()


## The cards not taken fade out, then the taken one rises and goes.
func _clear_table(sequence: int) -> bool:
	var cards: Array[RewardCard] = _picker.get_cards()
	if cards.is_empty():
		return true
	var tween: Tween = _new_tween().set_parallel()
	tween.tween_property(_picker.get_buttons(), ^"modulate:a", 0.0, settings.leave_seconds)
	for i: int in cards.size():
		var turn: Control = cards[i].get_turn()
		var delay: float = settings.leave_seconds if i == _taken else 0.0
		tween.tween_property(turn, ^"modulate:a", 0.0, settings.leave_seconds).set_delay(delay)
		if i == _taken:
			tween.tween_property(turn, ^"position:y", turn.position.y - 60.0, settings.leave_seconds * 2.0)
	if not await _tween_done(sequence):
		return false
	_picker.clear()
	return true


#region Sequencing
## Starts a new sequence: whatever was playing stops.
func _begin() -> int:
	_sequence += 1
	if _tween != null:
		_tween.kill()
	_tween = null
	return _sequence


func _new_tween() -> Tween:
	_tween = create_tween()
	return _tween


## Waits for the running tween. False when another sequence replaced this one.
func _tween_done(sequence: int) -> bool:
	if _tween != null and _tween.is_valid():
		await _tween.finished
	return sequence == _sequence and is_inside_tree()


func _wait(sequence: int, seconds: float) -> bool:
	if seconds <= 0.0:
		return sequence == _sequence
	_new_tween().tween_interval(seconds)
	return await _tween_done(sequence)
#endregion
