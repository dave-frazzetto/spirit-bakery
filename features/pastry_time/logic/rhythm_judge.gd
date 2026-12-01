class_name RhythmJudge
extends RefCounted
## Judges the scored notes of one shift (Night Shift SDD 12.5, contract "Song
## timeline"). Times are song times in seconds (see [SongClock]). A press is
## judged at press_time - offset; a hit is within +/- hit_window_ms of a note
## not judged yet (the nearest one wins). A note becomes a miss once
## now - offset is past note_time + window. A press matching no pending note is
## a stray press (SDD 12.7: every scored press is a hit or a miss): it returns
## [constant STRAY] and counts in [method strays], and the scene lowers the meter
## for it. Notes are unaffected, so the melody gate stays per note.
## It emits nothing: the scene drives the [BakingMeter] from the results.
## After a pause rewind, judged notes stay judged and pending ones are judged
## when the song replays them.

enum NoteState { PENDING, HIT, MISS }

## [method press] result for a press that matches no pending note.
const STRAY := -1

var _times: PackedFloat32Array = PackedFloat32Array()
var _beats: PackedFloat32Array = PackedFloat32Array()
var _states: PackedInt32Array = PackedInt32Array()
var _window: float = 0.14
var _offset: float = 0.0
## Index of the first note that may still be pending.
var _cursor: int = 0
var _hits: int = 0
var _misses: int = 0
var _strays: int = 0


## [param offset_sec] is the calibration offset (see [Calibration]).
func _init(song: SongData = null, balance: RhythmBalance = null, offset_sec: float = 0.0) -> void:
	if balance != null:
		_window = balance.hit_window_ms / 1000.0
	_offset = offset_sec
	if song != null:
		_beats = SongClock.scored_note_beats(song)
		for beat: float in _beats:
			_times.append(SongClock.beat_to_time(song, beat))
	_states.resize(_times.size())
	_states.fill(NoteState.PENDING)


## Song times (seconds) of every scored note, in order.
func note_times() -> PackedFloat32Array:
	return _times


## Song beats of every scored note, in order (for spawning the converging lines).
func note_beats() -> PackedFloat32Array:
	return _beats


func note_count() -> int:
	return _times.size()


func state_of(index: int) -> NoteState:
	return _states[index] as NoteState


func offset() -> float:
	return _offset


func window_sec() -> float:
	return _window


func hits() -> int:
	return _hits


func misses() -> int:
	return _misses


## Presses that matched no pending note (each one is penalised like a miss).
func strays() -> int:
	return _strays


## Judges a press at song time [param song_time_sec]: returns the index of the
## note it hit, or [constant STRAY] when it matches no pending note (a stray
## press: the caller penalises it like a miss).
func press(song_time_sec: float) -> int:
	var judged: float = song_time_sec - _offset
	var best: int = -1
	var best_distance: float = INF
	for i: int in range(_cursor, _times.size()):
		if _times[i] - _window > judged:
			break
		if _states[i] != NoteState.PENDING:
			continue
		var distance: float = absf(judged - _times[i])
		if distance <= _window and distance < best_distance:
			best = i
			best_distance = distance
	if best >= 0:
		_states[best] = NoteState.HIT
		_hits += 1
		_advance_cursor()
	else:
		_strays += 1
	return best


## Marks every pending note whose window closed by [param song_time_sec] as a
## miss and returns their indices (in order).
func advance(song_time_sec: float) -> Array[int]:
	var missed: Array[int] = []
	var judged: float = song_time_sec - _offset
	for i: int in range(_cursor, _times.size()):
		if _times[i] + _window >= judged:
			break
		if _states[i] == NoteState.PENDING:
			_states[i] = NoteState.MISS
			_misses += 1
			missed.append(i)
	_advance_cursor()
	return missed


## True when every note is judged.
func is_done() -> bool:
	return _cursor >= _times.size()


func _advance_cursor() -> void:
	while _cursor < _states.size() and _states[_cursor] != NoteState.PENDING:
		_cursor += 1
