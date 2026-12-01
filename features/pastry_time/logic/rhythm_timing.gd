class_name RhythmTiming
extends RefCounted
## Pure timing maths of the Pastry Time scene (Night Shift SDD 12.4, 12.6b): converging-line progress, the
## pause rewind and its beat-timed countdown, and the instant play-through used by automated tests. All times are
## song seconds / song beats as in [SongClock].


## How far the two lines of a note at [param note_beat] have travelled at [param now_beat]: 0 when they enter
## at the screen edges ([param lead_beats] before the note), 1 exactly on the note (they meet at the croissant),
## above 1 after it. Constant speed, so it is linear in the beat.
static func lane_progress(note_beat: float, now_beat: float, lead_beats: float) -> float:
	if lead_beats <= 0.0:
		return 1.0 if now_beat >= note_beat else 0.0
	return 1.0 - (note_beat - now_beat) / lead_beats


## Beat where play continues after a pause at [param paused_beat] (SDD 12.6b): calibration restarts from its
## first beat; the scored part rewinds to the start of the current bar, never back into calibration. A pause
## during a count-in (before [param current_resume_beat], the beat that count-in leads into) resumes at that same
## beat, so pausing again and again never rewinds further.
static func resume_beat(song: SongData, paused_beat: float, in_calibration: bool,
		current_resume_beat: float = -INF) -> float:
	if in_calibration:
		return 0.0
	if paused_beat < current_resume_beat:
		return current_resume_beat
	return maxf(SongClock.scored_start_beat(song), SongClock.bar_start_beat(song, maxf(0.0, paused_beat)))


## First beat of the countdown that leads into [param resume_at]: the music starts here.
static func countdown_start_beat(resume_at: float, countdown_beats: int) -> float:
	return resume_at - countdown_beats


## Countdown number showing at [param now_beat] (countdown_beats .. 1, one per song beat), or 0 outside it.
static func countdown_number(now_beat: float, resume_at: float, countdown_beats: int) -> int:
	var start: float = countdown_start_beat(resume_at, countdown_beats)
	if countdown_beats <= 0 or now_beat < start or now_beat >= resume_at:
		return 0
	return countdown_beats - floori(now_beat - start)


## True when a press at [param now_sec] counts: presses during the countdown are ignored, except within one hit
## window of the resume time (so an early press on the first note after it still lands).
static func accepts_press(now_sec: float, resume_sec: float, window_sec: float) -> bool:
	return now_sec >= resume_sec - window_sec


## Music volume during the countdown: it fades in from [param duck_db] at the countdown start to 0 dB on the
## resume beat, so the replayed bar is heard softly and the song "picks up" after the countdown.
static func countdown_volume_db(now_beat: float, resume_at: float, countdown_beats: int, duck_db: float) -> float:
	if countdown_beats <= 0 or now_beat >= resume_at:
		return 0.0
	var start: float = countdown_start_beat(resume_at, countdown_beats)
	var t: float = clampf((now_beat - start) / countdown_beats, 0.0, 1.0)
	return lerpf(duck_db, 0.0, t)


## Which of [param note_count] notes an instant play-through hits for [param hit_fraction] of them, spread evenly
## over the song (hits and misses interleaved, like a real player), with exactly roundi(count * fraction) hits.
static func hit_pattern(note_count: int, hit_fraction: float) -> Array[bool]:
	var fraction: float = clampf(hit_fraction, 0.0, 1.0)
	var total: int = roundi(note_count * fraction)
	var out: Array[bool] = []
	var given: int = 0
	for i: int in note_count:
		var due: int = roundi(float(i + 1) * total / maxf(1.0, note_count))
		var hit: bool = due > given
		if hit:
			given += 1
		out.append(hit)
	return out


## Final meter level of an instant play-through following [param pattern].
static func meter_after(pattern: Array[bool], balance: RhythmBalance) -> float:
	var meter := BakingMeter.new(balance)
	for hit: bool in pattern:
		if hit:
			meter.hit()
		else:
			meter.miss()
	return meter.level
