## Rink sound effects, crowd ambience and looping background music.
## Effects are synthesised by tools/generate-sfx.py and shipped as short WAVs.
extends Node

const MAX_PLAYERS := 14
const MATCH_PAUSE_GAIN := 0.15
const SFX_DIR := "res://audio/sfx/"
# Sounds with several takes never play the same take twice in a row.
const TAKES := {"shot":3,"pass":3,"receive":3,"board":3,"hit":3,"slap":2,"save":2,"punch":2,"skate":4,"stop":2}
const SINGLES := ["hit_big","post","net","stick_break","whoosh","whistle","whistle_stop","horn","buzzer","tick","fever","cheer","ooh","groan","ui_move","ui_ok","ui_back","ui_deny"]
# Minimum seconds between two plays of one sound, so pile-ups stay readable.
const GAPS := {"skate":0.09,"stop":0.16,"board":0.07,"receive":0.05,"ui_move":0.03,"ooh":2.2,"groan":2.0,"hit":0.04}

var audio_players: Array[AudioStreamPlayer] = []
var music_player: AudioStreamPlayer
var crowd_player: AudioStreamPlayer
var menu_track := ""
var match_tracks: Array[String] = []
var music_context := "none"
var current_music_path := ""
var last_match_track := ""
var match_paused := false
var music_rng := RandomNumberGenerator.new()
# Variation must never disturb the match's own random numbers.
var sfx_rng := RandomNumberGenerator.new()
var sound_cache: Dictionary = {}
var last_take := {}
var last_played := {}
var crowd_level := 0.0
var crowd_target := 0.0
var silent := false

func _ready() -> void:
	silent=DisplayServer.get_name()=="headless"
	sfx_rng.seed=7216
	setup_buses()
	for i in MAX_PLAYERS:
		var player := AudioStreamPlayer.new()
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(player)
		audio_players.append(player)
	load_sounds()

	music_player=AudioStreamPlayer.new()
	music_player.name="BackgroundMusic"
	music_player.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
	add_child(music_player)
	crowd_player=AudioStreamPlayer.new()
	crowd_player.name="Crowd"
	crowd_player.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
	crowd_player.bus="Effects"
	add_child(crowd_player)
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
	refresh_effects_volume()

# One effects bus feeds the master; two more place sounds gently left or right.
func setup_buses() -> void:
	for entry in [["Effects","Master",0.0],["EffectsLeft","Effects",-0.42],["EffectsRight","Effects",0.42]]:
		if AudioServer.get_bus_index(entry[0])>=0:continue
		var index=AudioServer.bus_count
		AudioServer.add_bus(index)
		AudioServer.set_bus_name(index,entry[0])
		AudioServer.set_bus_send(index,entry[1])
		if entry[2]!=0.0:
			var pan=AudioEffectPanner.new()
			pan.pan=entry[2]
			AudioServer.add_bus_effect(index,pan)

func load_sounds() -> void:
	var names=SINGLES.duplicate()
	for sound in TAKES:
		for i in TAKES[sound]:names.append("%s_%d"%[sound,i+1])
	for id in names:
		var stream=load(SFX_DIR+id+".wav") if ResourceLoader.exists(SFX_DIR+id+".wav") else null
		if stream is AudioStream:sound_cache[id]=stream
		else:push_warning("[AudioManager] Missing effect: "+id)
	var bed=load(SFX_DIR+"crowd.wav") if ResourceLoader.exists(SFX_DIR+"crowd.wav") else null
	if bed is AudioStreamWAV:
		bed.loop_mode=AudioStreamWAV.LOOP_FORWARD
		bed.loop_begin=0
		bed.loop_end=int(round(bed.get_length()*bed.mix_rate))
		sound_cache["crowd"]=bed

# One autoload player survives navigation across all menu screens.
func enter_menu() -> void:
	if music_context=="menu":return
	music_context="menu"
	match_paused=false
	stop_crowd()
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
	crowd_level=0.0
	crowd_target=0.3
	if sound_cache.has("crowd"):
		crowd_player.stream=sound_cache.crowd
		refresh_crowd()
		if not silent:crowd_player.play()

func stop_crowd() -> void:
	crowd_target=0.0
	crowd_level=0.0
	if is_instance_valid(crowd_player):crowd_player.stop()

func set_match_paused(value: bool) -> void:
	if music_context!="match" or match_paused==value:return
	match_paused=value
	refresh_music_volume()
	refresh_crowd()
	for player in audio_players:
		player.volume_db=linear_to_db(0.2) if match_paused else 0.0

func refresh_music_volume() -> void:
	if not is_instance_valid(music_player):return
	var volume=GameData.config.menu_music_volume if music_context=="menu" else GameData.config.match_music_volume
	var gain=clampf(float(volume)/100.0,0.0,1.0)
	if music_context=="match" and match_paused:gain*=MATCH_PAUSE_GAIN
	music_player.volume_db=linear_to_db(maxf(gain,0.0001))

func refresh_effects_volume() -> void:
	var bus=AudioServer.get_bus_index("Effects")
	if bus>=0:AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(clampf(float(GameData.config.get("effects_volume",80))/100.0,0.0,1.0),0.0001)))

# How loud the building is, from 0 (a quiet warm-up) to 1 (a goal at the horn).
func set_crowd(level: float) -> void:crowd_target=clampf(level,0.0,1.0)

func refresh_crowd() -> void:
	if not is_instance_valid(crowd_player):return
	crowd_player.volume_db=linear_to_db(maxf(crowd_level*crowd_level*0.75*(0.12 if match_paused else 1.0),0.0001))

func _process(dt: float) -> void:
	if music_context!="match" or match_paused:return
	if is_equal_approx(crowd_level,crowd_target):return
	# The building rises quickly and settles slowly.
	crowd_level=move_toward(crowd_level,crowd_target,dt*(1.7 if crowd_target>crowd_level else 0.28))
	refresh_crowd()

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
	if not silent:music_player.play()
	print("[AudioManager] ",music_context," music: ",path)

func _get_free_player() -> AudioStreamPlayer:
	var oldest=audio_players[0]
	for player in audio_players:
		if not player.playing:return player
		# Steal whichever voice is nearest its end, never the goal horn.
		if player.stream!=sound_cache.get("horn") and player.get_playback_position()>oldest.get_playback_position():oldest=player
	return oldest

func take(sound: String) -> String:
	if not TAKES.has(sound):return sound
	var pick=sfx_rng.randi_range(1,TAKES[sound])
	if pick==last_take.get(sound,0):pick=1+pick%int(TAKES[sound])
	last_take[sound]=pick
	return "%s_%d"%[sound,pick]

## Play an effect. side is -1 (left of the picture) to 1 (right of it).
func play(sound: String, gain := 1.0, pitch := 1.0, side := 0.0) -> void:
	if silent or GameData.muted or gain<=0.0:return
	var now=Time.get_ticks_msec()/1000.0
	if now-float(last_played.get(sound,-9.0))<float(GAPS.get(sound,0.0)):return
	var id=take(sound)
	if not sound_cache.has(id):return
	last_played[sound]=now
	var player := _get_free_player()
	player.stop()
	player.stream=sound_cache[id]
	player.bus="EffectsLeft" if side<-0.33 else ("EffectsRight" if side>0.33 else "Effects")
	player.volume_db=linear_to_db(clampf(gain,0.01,1.4)*(0.2 if match_paused else 1.0))
	player.pitch_scale=clampf(pitch*(1.0 if sound.begins_with("ui_") or sound in ["horn","buzzer","whistle","whistle_stop","tick"] else sfx_rng.randf_range(0.94,1.06)),0.5,2.0)
	player.play()

func ui(sound: String) -> void:play("ui_"+sound)

## Buzz the phone or the player's own gamepad. The Vibration option turns it off.
func rumble(user: int, strength: float, seconds: float) -> void:
	if silent or not GameData.config.get("vibration",true) or user<0 or user>3:return
	if user==NetMatch.local_slot() and InputManager.touch_enabled():
		Input.vibrate_handheld(int(seconds*1000.0*clampf(strength+0.25,0.3,1.0)))
	elif InputManager.devices[user]>=0 and not NetMatch.playing:
		Input.start_joy_vibration(InputManager.devices[user],strength*0.7,strength,seconds)

func _exit_tree():
	for p in [music_player,crowd_player]:
		if is_instance_valid(p):
			p.stop()
			p.stream=null
	for p in audio_players:
		p.stop()
		p.stream=null
	sound_cache.clear()
