## Audio manager - generates and plays all audio procedurally
## Caches generated sounds to avoid memory leaks
extends Node

var audio_players: Array[AudioStreamPlayer] = []
const MAX_PLAYERS := 8

# Sound cache
var sound_cache: Dictionary = {}

func _ready() -> void:
	for i in MAX_PLAYERS:
		var player := AudioStreamPlayer.new()
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(player)
		audio_players.append(player)
	
	# Pre-generate common sounds
	_pre_generate_sounds()
	print("[AudioManager] Ready with %d players" % MAX_PLAYERS)

func _pre_generate_sounds() -> void:
	sound_cache["hit"] = generate_noise(0.15, 0.6)
	sound_cache["skate"] = generate_noise(0.05, 0.1)
	sound_cache["board"] = generate_noise(0.05, 0.2)
	sound_cache["whistle"] = generate_tone(880.0, 0.4, 0.5)
	sound_cache["goal_low"] = generate_tone(440.0, 0.3, 0.7)
	sound_cache["goal_high"] = generate_tone(660.0, 0.3, 0.7)
	sound_cache["shot"] = generate_tone(300.0, 0.1, 0.4)

func _get_free_player() -> AudioStreamPlayer:
	for player in audio_players:
		if not player.playing:
			return player
	return audio_players[0]

## Generate a simple tone as an AudioStreamWAV
func generate_tone(freq: float, duration: float, volume: float = 0.5) -> AudioStreamWAV:
	var sample_rate: int = 22050
	var num_samples: int = int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(num_samples * 2)  # 16-bit mono
	
	for i in num_samples:
		var t: float = float(i) / sample_rate
		var envelope: float = 1.0 - (t / duration)  # simple decay
		var sample_val: float = sin(t * freq * TAU) * envelope * volume
		var sample_16: int = int(sample_val * 32767.0)
		sample_16 = clampi(sample_16, -32768, 32767)
		data[i * 2] = sample_16 & 0xFF
		data[i * 2 + 1] = (sample_16 >> 8) & 0xFF
	
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream

## Generate a noise burst (for hits, checks)
func generate_noise(duration: float, volume: float = 0.3) -> AudioStreamWAV:
	var sample_rate: int = 22050
	var num_samples: int = int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	
	for i in num_samples:
		var t: float = float(i) / sample_rate
		var envelope: float = 1.0 - (t / duration)
		var sample_val: float = (randf() * 2.0 - 1.0) * envelope * volume
		var sample_16: int = int(sample_val * 32767.0)
		sample_16 = clampi(sample_16, -32768, 32767)
		data[i * 2] = sample_16 & 0xFF
		data[i * 2 + 1] = (sample_16 >> 8) & 0xFF
	
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream

func play_cached(sound_name: String) -> void:
	if DisplayServer.get_name()=="headless" or GameData.muted:return
	if sound_name in sound_cache:
		var player := _get_free_player()
		player.stream = sound_cache[sound_name]
		player.play()

func play_tone(freq: float, duration: float = 0.1, volume: float = 0.5) -> void:
	# Use cached sounds for common frequencies
	if freq == 300.0 and duration == 0.1:
		play_cached("shot")
		return
	if freq == 200.0 and duration == 0.05:
		play_cached("board")
		return
	# For unique tones, generate on the fly (these are rare)
	var player := _get_free_player()
	player.stream = generate_tone(freq, duration, volume)
	player.play()

func play_hit() -> void:
	play_cached("hit")

func play_goal() -> void:
	play_cached("goal_low")
	# Schedule second tone
	var timer := get_tree().create_timer(0.15)
	timer.timeout.connect(func(): play_cached("goal_high"))

func play_whistle() -> void:
	play_cached("whistle")

func play_skate() -> void:
	play_cached("skate")

func _exit_tree():
	for p in audio_players:
		p.stop()
		p.stream=null
	sound_cache.clear()
