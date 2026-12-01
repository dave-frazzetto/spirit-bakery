class_name SongClock
extends RefCounted
## Beat maths for the night shift song (Night Shift SDD 13.5 and the slice
## contract). "Song time" is seconds since song beat 0 (the first calibration
## beat) and only grows while the audio loops; it is derived from the audio
## playback position plus a loop counter, never from frame time.
##
## Timeline in beats: [0, calibration_beats) calibration, then loop_count loops
## of loop_beats beats, scored. The audio is one seamless loop: song beat b
## plays at audio position first_beat_offset_sec + fmod(b * spb, loop_length_sec).

var song: SongData
var _loops: int = 0
var _last_position: float = -1.0


func _init(p_song: SongData = null) -> void:
	song = p_song


#region Static beat maths
static func calibration_beats(s: SongData) -> int:
	return s.calibration_bars * s.beats_per_bar


static func loop_beats(s: SongData) -> int:
	return s.loop_bars * s.beats_per_bar


static func loop_length_sec(s: SongData) -> float:
	return loop_beats(s) * s.seconds_per_beat()


## First scored beat (end of calibration).
static func scored_start_beat(s: SongData) -> float:
	return float(calibration_beats(s))


## Beat where the scored part ends (the song ends here).
static func scored_end_beat(s: SongData) -> float:
	return float(calibration_beats(s) + s.loop_count * loop_beats(s))


static func beat_to_time(s: SongData, beat: float) -> float:
	return beat * s.seconds_per_beat()


static func time_to_beat(s: SongData, time_sec: float) -> float:
	var spb: float = s.seconds_per_beat()
	return time_sec / spb if spb > 0.0 else 0.0


## Audio playback position (seconds into the looping stream) where song beat [param beat] plays.
static func audio_position_for_beat(s: SongData, beat: float) -> float:
	var loop_len: float = loop_length_sec(s)
	var t: float = beat_to_time(s, beat)
	return s.first_beat_offset_sec + (fposmod(t, loop_len) if loop_len > 0.0 else t)


## Start of the bar that contains [param beat] (pause rewinds there, SDD 12.6b).
static func bar_start_beat(s: SongData, beat: float) -> float:
	return floorf(beat / s.beats_per_bar) * s.beats_per_bar


## Song beats of every scored note, in order: C + loop * loop_beats + note_beat.
static func scored_note_beats(s: SongData) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	if s.chart == null:
		return result
	var start: float = scored_start_beat(s)
	var per_loop: int = loop_beats(s)
	for loop_index: int in s.loop_count:
		for note_beat: float in s.chart.note_beats:
			result.append(start + loop_index * per_loop + note_beat)
	return result
#endregion


#region Playback tracking
## Song time for the audio [param playback_position]: counts a loop each time
## the position wraps back to the start. Call it every frame while playing.
func sync(playback_position: float) -> float:
	var loop_len: float = loop_length_sec(song)
	if _last_position >= 0.0 and playback_position < _last_position - loop_len * 0.5:
		_loops += 1
	_last_position = playback_position
	return _loops * loop_len + playback_position - song.first_beat_offset_sec


## Current song time in beats for [param playback_position] (same as [method sync]).
func sync_beat(playback_position: float) -> float:
	return time_to_beat(song, sync(playback_position))


## Prepares the clock to continue from song beat [param beat] (start of play, or
## a rewind after pause) and returns the audio position to seek the player to.
func seek_beat(beat: float) -> float:
	var loop_len: float = loop_length_sec(song)
	var t: float = beat_to_time(song, beat)
	_loops = floori(t / loop_len) if loop_len > 0.0 else 0
	var position: float = audio_position_for_beat(song, beat)
	_last_position = position
	return position


## Loops completed so far.
func loops() -> int:
	return _loops
#endregion
