class_name Calibration
extends RefCounted
## Measures the player's timing offset during the calibration bars (Night Shift
## SDD 12.3): one expected press per beat on song beats [0, calibration_beats).
## Each press is matched to the nearest calibration beat (only the first press
## per beat counts; presses more than half a beat outside the calibration bars
## are ignored). The offset is the mean of press_time - beat_time.

var _spb: float = 0.5
var _beats: int = 8
var _min_presses: int = 4
## Beat index -> press time minus beat time.
var _deltas: Dictionary[int, float] = {}


func _init(song: SongData = null, min_presses: int = 4) -> void:
	if song != null:
		_spb = song.seconds_per_beat()
		_beats = SongClock.calibration_beats(song)
	_min_presses = min_presses


## Records a press at song time [param song_time_sec]; returns true when it counted.
func add_press(song_time_sec: float) -> bool:
	if _spb <= 0.0:
		return false
	var beat: int = roundi(song_time_sec / _spb)
	if beat < 0 or beat >= _beats or _deltas.has(beat):
		return false
	_deltas[beat] = song_time_sec - beat * _spb
	return true


## Presses that counted.
func count() -> int:
	return _deltas.size()


## True when enough presses were made for a reliable offset.
func is_valid() -> bool:
	return count() >= _min_presses and count() > 0


## Mean offset in seconds, or [param fallback] when too few presses counted.
func offset(fallback: float = 0.0) -> float:
	if not is_valid():
		return fallback
	var total: float = 0.0
	for beat: int in _deltas:
		total += _deltas[beat]
	return total / _deltas.size()


func reset() -> void:
	_deltas.clear()
