extends SceneTree

const Feedback := preload("res://scripts/low_health_feedback.gd")
const GameAudio := preload("res://scripts/audio.gd")

var feedback: TextureRect
var beats: Array[float] = []
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func run() -> void:
	feedback = Feedback.new()
	root.add_child(feedback)
	feedback.play_heartbeat = func(id: String, volume: float):
		if id == "heartbeat":
			beats.append(volume)
	var pcm: AudioStreamWAV
	var audio := GameAudio.new()
	pcm = audio._make_heartbeat()
	audio.free()
	check(pcm.get_length() > 0.27 and pcm.get_length() < 0.31, "heartbeat has two short thumps")
	var peak := 0
	for index in range(pcm.data.size()/2):
		peak = maxi(peak, absi(pcm.data.decode_s16(index*2)))
	check(peak > 0 and peak < 16000, "heartbeat sample has headroom")

	feedback.update_feedback(0.5, true, 1.0)
	check(beats.is_empty() and not feedback.visible, "exactly half health has no warning")
	var slow_beats := play_for(0.49)
	var light_tint := feedback.self_modulate.a
	feedback.update_feedback(0.49, false, 0.1)
	check(not feedback.visible and beats.size() == slow_beats, "opening a menu or pausing silences the cue")

	var fast_beats := play_for(0.05)
	check(fast_beats > slow_beats and beats[-1] < -28.0, "very low health has a faster, quiet heartbeat")
	check(feedback.visible and feedback.self_modulate.a > light_tint and feedback.self_modulate.a < 0.26, "only a subdued edge tint gets stronger")
	var before_heal := beats.size()
	feedback.update_feedback(0.6, true, 0.5)
	check(beats.size() == before_heal and not feedback.visible, "healing above half fades the tint without playing another beat")
	feedback.update_feedback(0.0, true, 0.5)
	check(beats.size() == before_heal and not feedback.visible, "settlement at zero health has no warning")

	feedback.queue_free()
	await process_frame
	print("LOW_HEALTH 8 checks / %d failures" % failures)
	quit(1 if failures else 0)

func play_for(health_fraction: float) -> int:
	beats.clear()
	for index in range(180):
		feedback.update_feedback(health_fraction, true, 1.0/60.0)
	return beats.size()
