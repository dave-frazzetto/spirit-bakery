class_name MelodyGate
extends RefCounted
## Main theme gating (Night Shift slice, designer addition): the main-theme stem plays only while the player hits.
##
## Rule: before the scored part (calibration and its count-in) the theme is always audible. In the scored part each
## chart note k owns the theme from [code]t_k - window[/code] until [code]t_(k+1) - window[/code] (the last note
## owns it to the end of the song); the theme is audible while that note is HIT or still PENDING and muted once it
## is a MISS, so a miss mutes it until the next note's segment starts. Before the first note's segment it is audible.
## Times are song times in seconds (see [SongClock]); note times and the window come from the [RhythmJudge].


## Index of the note whose segment contains [param song_time], or -1 before the first segment.
static func owner_index(judge: RhythmJudge, song_time: float) -> int:
	var times: PackedFloat32Array = judge.note_times()
	if times.is_empty():
		return -1
	# Segment k starts at t_k - window: the owner is the last note with t_k <= song_time + window.
	return times.bsearch(song_time + judge.window_sec(), false) - 1


## True when the main theme should be heard at [param song_time]. [param scored_start_sec] is the song time where the
## scored part starts; anything before it (calibration) is always audible.
static func is_audible(judge: RhythmJudge, song_time: float, scored_start_sec: float) -> bool:
	if song_time < scored_start_sec:
		return true
	var index: int = owner_index(judge, song_time)
	if index < 0:
		return true
	return judge.state_of(index) != RhythmJudge.NoteState.MISS
