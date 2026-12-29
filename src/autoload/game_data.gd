extends Node
var SAVE_PATH = "user://bays_test_v2.json" if "res://src/scenes/test_runner.tscn" in OS.get_cmdline_args() else "user://bays_arcade_v2.json"
var config = {}
const CLUB_COUNT=55
var clubs = []
var club_order = []
var rosters = []
var areas = []
var custom = []
var mode = "Exhibition"
var sides = [27,1]
var humans = [0,-1,-1,-1]
var difficulty = 1
var error = ""
var season = {}
var muted = false
var bindings = []
var control_slots = []
# Deliberate local-only cheats, never written to the settings or season save.
const GOD_BUFFS=["speed","shot","skill","checking","goalie","stamina"]
var god_buffs={"speed":false,"shot":false,"skill":false,"checking":false,"goalie":false,"stamina":false}

func god_set_all(enabled):
	for key in GOD_BUFFS:god_buffs[key]=enabled

func god_all_enabled():
	return GOD_BUFFS.all(func(key):return god_buffs[key])

func god_active():
	return GOD_BUFFS.any(func(key):return god_buffs[key])

func god_team(t):
	# No cheating ordinary league results or the real Infernal Cup checkpoint.
	return not NetMatch.playing and god_active() and t==humans[0] and (mode=="Exhibition" or (mode==InfernalManager.MODE and InfernalManager.practice_mode and t==0))


func read_json(path):
	var f = FileAccess.open(path,FileAccess.READ)
	if f == null: return null
	return JSON.parse_string(f.get_as_text())

func _ready():
	var settings = read_json("res://data/config.json")
	if settings is Dictionary: config=settings
	for pair in [["skaters",5],["season_length",14],["finals_size",16],["period_minutes",2],["shootout_rounds",3],["reduce_shake",false],["reduce_flashing",false],["menu_music_volume",55],["match_music_volume",20],["effects_volume",80],["vibration",true]]:
		if not config.has(pair[0]): config[pair[0]]=pair[1]
	var teams = read_json("res://data/teams.json")
	var players = read_json("res://data/players.json")
	var league = read_json("res://data/league.json")
	error="Check data files - expected 55 clubs"
	if not teams is Array or teams.size()!=CLUB_COUNT or not players is Array or not league is Dictionary or not league.get("areas") is Dictionary:return
	areas=league.areas.keys()
	for i in teams.size():
		var t=teams[i]
		if not t is Dictionary or t.get("id")!=i or not t.has_all(["area","name","nickname","full_name"]) or not t.area in areas or not t.name in league.areas[t.area].teams:return
		# Avoid duplicating the location when it is also part of a nickname.
		if t.nickname.begins_with(t.name+" "):t.full_name=t.nickname
		rosters.append([])
	clubs=teams
	for a in areas:
		for club in clubs:
			if club.area==a:club_order.append(int(club.id))
	error="Check players.json - invalid roster"
	for p in players:
		if not p is Dictionary or not p.has_all(["team_id","stats","is_goalie","number","last_name","first_name"]):return
		if int(p.team_id)<0 or int(p.team_id)>=clubs.size():return
		if not p.stats is Dictionary or not p.stats.has_all(["reflexes","positioning"] if p.is_goalie else ["speed","shot","passing","checking","puck_control"]):return
		if p.is_goalie:rosters[int(p.team_id)].push_front(p)
		else:rosters[int(p.team_id)].append(p)
	for roster in rosters:
		if roster.size()!=6 or not roster[0].is_goalie or roster[1].is_goalie:return
	error=""
	for i in 20: custom.append({})
	var saved=read_json(SAVE_PATH) if not SAVE_PATH.ends_with("test_v2.json") else null
	if saved is Dictionary:
		if saved.get("season") is Dictionary: season=saved.season
		if saved.get("config") is Dictionary:
			for key in ["skaters","season_length","period_minutes","finals_size","shootout_rounds","menu_music_volume","match_music_volume","effects_volume"]:
				var value=saved.config.get(key)
				if (value is int or value is float) and is_finite(float(value)):config[key]=int(value)
			for key in ["reduce_flashing","reduce_shake","vibration"]:
				if saved.config.get(key) is bool:config[key]=saved.config[key]
		if saved.get("bindings") is Array:bindings=saved.bindings
		if saved.get("control_slots") is Array:control_slots=saved.control_slots
		if saved.get("custom") is Array:
			for i in mini(20,saved.custom.size()):
				var p=saved.custom[i]
				if not p is Dictionary or not p.has_all(["first_name","team_id","number","position","is_goalie"]):continue
				if not p.first_name is String or not p.position in ["C","LW","RW","LD","RD","G"]:continue
				if not (p.team_id is float or p.team_id is int) or p.team_id<0 or p.team_id>=clubs.size():continue
				if not (p.number is float or p.number is int):continue
				custom[i]={"first_name":p.first_name.left(16),"position":p.position,"number":clampi(int(p.number),0,99),"team_id":int(p.team_id),"is_goalie":p.position=="G"}
		if saved.get("difficulty") is float or saved.get("difficulty") is int:difficulty=clampi(int(saved.difficulty),0,2)
		# A damaged save can hold anything here; only a real true mutes the game.
		muted=saved.get("muted") is bool and saved.muted
	config.season_length=clampi(int(config.season_length),8,22)&~1
	config.finals_size=8 if config.finals_size==8 else 16
	config.skaters=3 if config.skaters==3 else 5
	config.period_minutes=clampi(int(config.period_minutes),1,5)
	config.shootout_rounds=clampi(int(config.shootout_rounds),1,10)
	config.menu_music_volume=clampi(int(config.menu_music_volume),0,100)
	config.match_music_volume=clampi(int(config.match_music_volume),0,100)
	config.effects_volume=clampi(int(config.effects_volume),0,100)
	AudioServer.set_bus_mute(0,muted)

func save():
	var tmp=SAVE_PATH+".tmp"
	var f=FileAccess.open(tmp,FileAccess.WRITE)
	if f==null:push_error("Cannot write save");return false
	f.store_string(JSON.stringify({"season":season,"config":config,"custom":custom,"difficulty":difficulty,"muted":muted,"bindings":bindings,"control_slots":control_slots}))
	f.flush()
	var err=f.get_error()
	f.close()
	if err!=OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(SAVE_PATH))!=OK:
		push_error("Cannot replace save")
		return false
	return true

# Keep the competition areas unchanged: the Mornington Peninsula uses two
# home rinks rather than splitting the league table or the club identifiers.
const RINK_NAMES=["Frankston Rink","Mornington Rink","Cranbourne Rink","Sorrento Rink"]
const SOUTHERN_PENINSULA=[
	"Blairgowrie","Boneo","Cape Schanck","Capel Sound","Fingal",
	"Portsea","Rosebud","Rye","Sorrento","St Andrews Beach","Tootgarook"
]
func home_rink(club_id:int)->int:
	if club_id<0 or club_id>=clubs.size():return 0
	var club=clubs[club_id]
	match str(club.area):
		"Frankston":return 0
		"Casey":return 2
		"Mornington Peninsula":return 3 if club.name in SOUTHERN_PENINSULA else 1
	return 0


# Who already wears this number at a club, or "" if it is free.
func number_holder(id:int,number:int,ignore_slot:=-1)->String:
	for p in rosters[id]:
		if int(p.number)==number:return str(p.last_name)
	for i in custom.size():
		var p=custom[i]
		if i!=ignore_slot and not p.is_empty() and int(p.team_id)==id and int(p.number)==number:return str(p.first_name)
	return ""

func lineup(id,period):
	var team=rosters[id]
	var result=[team[0]]
	for i in 5:result.append(team[1+(i+period-1)%5])
	var slot=1
	for p in custom:
		if p.is_empty() or int(p.team_id)!=id:continue
		var idx=0 if p.is_goalie else slot
		if idx>3:continue
		var v=result[idx].duplicate(true)
		v.merge(p,true)
		v.last_name=p.first_name
		result[idx]=v
		if idx>0:slot+=1
	return result

# Only the active match sees a fantasy opponent; the local club index is unchanged.
func infernal_match():return mode==InfernalManager.MODE and InfernalManager.active_match>=0
func match_club(t):
	return InfernalManager.opponent(InfernalManager.active_match) if infernal_match() and t==1 else clubs[sides[t]]
func match_lineup(t,period):
	if infernal_match() and t==1:return InfernalManager.roster(InfernalManager.active_match,period)
	var original=lineup(sides[t],period)
	if not god_team(t):return original
	# Buff a detached fixture roster, never the club's base players or custom records.
	var boosted=original.duplicate(true)
	for entry in boosted:
		if entry.is_goalie:
			if god_buffs.goalie:
				entry.stats.reflexes=99
				entry.stats.positioning=99
				entry.god_goalie=true
		else:
			if god_buffs.speed:entry.stats.speed=99;entry.god_speed=true
			if god_buffs.shot:entry.stats.shot=99;entry.god_shot=true
			if god_buffs.skill:entry.stats.passing=99;entry.stats.puck_control=99;entry.god_skill=true
			if god_buffs.checking:entry.stats.checking=99;entry.god_checking=true
			if god_buffs.stamina:entry.god_stamina=true
	return boosted
func match_id(t):
	return CLUB_COUNT+InfernalManager.active_match if infernal_match() and t==1 else sides[t]
