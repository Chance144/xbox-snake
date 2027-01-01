class_name Sfx
extends Node

## Tiny generated square-wave beeps. No external audio files.

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _pending: Array[Dictionary] = []
var _phase: float = 0.0
var _sample_rate: float = 22050.0


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.1
	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.volume_db = -8.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback()


func play_eat() -> void:
	_queue(880.0, 0.07, 0.22)


func play_die() -> void:
	_queue(140.0, 0.28, 0.28)


func play_ui() -> void:
	_queue(520.0, 0.05, 0.16)


func play_start() -> void:
	_queue(660.0, 0.09, 0.2)


func _queue(freq: float, seconds: float, volume: float) -> void:
	_pending.append({"freq": freq, "left": seconds, "vol": volume})


func _process(_delta: float) -> void:
	if _playback == null:
		return
	var frames := _playback.get_frames_available()
	for _i in frames:
		var sample := 0.0
		if not _pending.is_empty():
			var beep: Dictionary = _pending[0]
			var freq: float = beep["freq"]
			sample = (1.0 if _phase < 0.5 else -1.0) * float(beep["vol"])
			_phase = fmod(_phase + freq / _sample_rate, 1.0)
			beep["left"] = float(beep["left"]) - 1.0 / _sample_rate
			if float(beep["left"]) <= 0.0:
				_pending.pop_front()
				_phase = 0.0
		_playback.push_frame(Vector2(sample, sample))
