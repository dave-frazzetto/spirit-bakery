class_name TickSound
extends RefCounted
## Synthesises the placeholder countdown tick (Night Shift SDD 12.6b) at runtime: a short decaying sine blip, so
## no audio file is needed. Replace it with a real sound by assigning a stream to the scene's Tick player.


static func make(frequency_hz: float = 1320.0, duration_sec: float = 0.07, mix_rate: int = 22050) -> AudioStreamWAV:
	var frames: int = maxi(1, roundi(duration_sec * mix_rate))
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i: int in frames:
		var t: float = float(i) / mix_rate
		var envelope: float = exp(-t * 55.0) * minf(1.0, i / 40.0)
		var sample: float = sin(TAU * frequency_hz * t) * envelope * 0.6
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	return stream
