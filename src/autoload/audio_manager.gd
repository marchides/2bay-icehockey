## Procedural sound effects and looping background music
## Caches generated sounds to avoid memory leaks
extends Node

var audio_players: Array[AudioStreamPlayer] = []
const MAX_PLAYERS := 8
const MATCH_PAUSE_GAIN := 0.15
var music_player: AudioStreamPlayer
var menu_track := ""
var match_tracks: Array[String] = []
var music_context := "none"
var current_music_path := ""
var last_match_track := ""
var match_paused := false
var music_rng := RandomNumberGenerator.new()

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

	music_player=AudioStreamPlayer.new()
	music_player.name="BackgroundMusic"
	music_player.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
	add_child(music_player)
	music_rng.randomize()
	var music=GameData.read_json("res://data/music.json")
	if music is Dictionary:
		var menu=music.get("menu","")
		if menu is String and ResourceLoader.exists(menu):menu_track=menu
		var tracks=music.get("match_tracks",[])
		if tracks is Array:
			for path in tracks:
				if path is String and ResourceLoader.exists(path) and not path in match_tracks and path!=menu_track:
					match_tracks.append(path)

# One autoload player survives navigation across all menu screens.
func enter_menu() -> void:
	if music_context=="menu":return
	music_context="menu"
	match_paused=false
	_play_music(menu_track)
	# The web opening credits may start only after the menu stream is loaded.
	if OS.has_feature("web"):
		JavaScriptBridge.get_interface("window").hockeyMenuMusicReady = "ready" if not current_music_path.is_empty() else "unavailable"

func choose_match_track() -> String:
	if match_tracks.is_empty():return ""
	var choices=match_tracks.duplicate()
	if choices.size()>1:choices.erase(last_match_track)
	return choices[music_rng.randi_range(0,choices.size()-1)]

func enter_match() -> void:
	music_context="match"
	match_paused=false
	var track=choose_match_track()
	if not track.is_empty():last_match_track=track
	_play_music(track)

func set_match_paused(value: bool) -> void:
	if music_context!="match" or match_paused==value:return
	match_paused=value
	refresh_music_volume()
	for player in audio_players:
		player.volume_db=linear_to_db(0.2) if match_paused else 0.0

func refresh_music_volume() -> void:
	if not is_instance_valid(music_player):return
	var volume=GameData.config.menu_music_volume if music_context=="menu" else GameData.config.match_music_volume
	var gain=clampf(float(volume)/100.0,0.0,1.0)
	if music_context=="match" and match_paused:gain*=MATCH_PAUSE_GAIN
	music_player.volume_db=linear_to_db(maxf(gain,0.0001))

func _play_music(path: String) -> void:
	music_player.stop()
	music_player.stream=null
	current_music_path=""
	for player in audio_players:player.volume_db=0.0
	refresh_music_volume()
	if path.is_empty():return
	var stream=load(path) as AudioStreamMP3
	if stream==null:
		push_warning("[AudioManager] Cannot load music: "+path)
		return
	stream.loop=true
	music_player.stream=stream
	current_music_path=path
	if DisplayServer.get_name()!="headless":music_player.play()
	print("[AudioManager] ",music_context," music: ",path)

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
	if is_instance_valid(music_player):
		music_player.stop()
		music_player.stream=null
	for p in audio_players:
		p.stop()
		p.stream=null
	sound_cache.clear()
