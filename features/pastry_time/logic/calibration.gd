class_name Calibration
extends RefCounted
## Measures the player's timing offset during the calibration bars (Night Shift
## SDD 12.3): one expected press per beat on song beats [0, calibration_beats).
## Each press is matched to the nearest calibration beat (only the first press
## per beat counts; presses more than half a beat outside the calibration bars
## are ignored). Presses further than max_offset_ms from their beat are outliers and
## discarded. The offset is the mean of press_time - beat_time, clamped to
## +/- max_offset_ms.

var _spb: float = 0.5
var _beats: int = 8
var _min_presses: int = 4
var _max_offset: float = 0.15
## Beat index -> press time minus beat time.
var _deltas: Dictionary[int, float] = {}


## [param max_offset_ms] is RhythmBalance.max_calibration_offset_ms.
func _init(song: SongData = null, min_presses: int = 4, max_offset_ms: float = 150.0) -> void:
	if song != null:
		_spb = song.seconds_per_beat()
		_beats = SongClock.calibration_beats(song)
	_min_presses = min_presses
	_max_offset = maxf(0.0, max_offset_ms / 1000.0)


## Records a press at song time [param song_time_sec]; returns true when it counted.
func add_press(song_time_sec: float) -> bool:
	if _spb <= 0.0:
		return false
	var beat: int = roundi(song_time_sec / _spb)
	if beat < 0 or beat >= _beats or _deltas.has(beat):
		return false
	var delta: float = song_time_sec - beat * _spb
	if absf(delta) > _max_offset:
		return false
	_deltas[beat] = delta
	return true


## Presses that counted.
func count() -> int:
	return _deltas.size()


## True when enough presses were made for a reliable offset.
func is_valid() -> bool:
	return count() >= _min_presses and count() > 0


## Mean offset in seconds, or [param fallback] when too few presses counted; either is clamped to +/- max_offset_ms.
func offset(fallback: float = 0.0) -> float:
	if not is_valid():
		return clampf(fallback, -_max_offset, _max_offset)
	var total: float = 0.0
	for beat: int in _deltas:
		total += _deltas[beat]
	return clampf(total / _deltas.size(), -_max_offset, _max_offset)


func reset() -> void:
	_deltas.clear()
