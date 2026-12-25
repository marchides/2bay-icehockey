extends Node

# Campaign data never enters GameData.clubs, its roster index, or its save.
const MODE="Infernal Cup"
const VERSION=1
const MATCHES=16
const PRE=["3","5","7","9","12","14","16","18","21","23","25","27","30","32","34","36"]
const POST=[["4"],["6"],["8"],["10","11"],["13"],["15"],["17"],["19","20"],["22"],["24"],["26"],["28","29"],["31"],["33"],["35"],["37","38","39"]]
# The ordinary hockey stat scale is unchanged. A faction has its own mix, not new powers.
# speed, shot, passing, checking, puck control, goalie reflexes, goalie positioning
const RATINGS=[
	[88,65,85,55,77,68,70],[68,78,65,91,68,71,73],[56,92,65,94,63,73,76],[88,77,78,74,81,75,75],
	[75,77,79,80,82,83,84],[80,78,76,90,78,78,80],[79,91,82,74,83,80,82],[75,82,80,91,84,87,88],
	[92,80,91,66,88,80,82],[82,87,82,94,84,85,86],[93,85,91,75,91,83,85],[68,96,83,96,86,86,88],
	[93,91,90,88,91,87,89],[88,90,91,89,93,94,95],[89,91,94,94,94,95,95],[96,96,96,96,96,97,97]]
const NICKNAMES=["Geargrinders","Iron Outlaws","Overkill","Fangpack","Reckoning","Bonebreak","Impalers","Doombringers","Inferno","Hellfire","Wraiths","Smashers","Berserkers","Assault","Eternal Guard","Infernal Kings"]
const POSITIONS=["G","C","LW","RW","LD","RD"]
const PLAYER_NAMES=[["Cog","Rivet","Snag","Nip","Grind","Bolt"],["Gruk","Thokk","Murg","Brak","Gorr","Krag"],["Boulder","Crush","Thud","Maw","Bash","Rumble"],["Howl","Fang","Rake","Claw","Snarl","Prowl"],["Shroud","Echo","Pale","Dusk","Hush","Chill"],["Marrow","Rattle","Skull","Spine","Tibia","Clack"],["Shard","Rime","Boreal","Glaze","Spire","Hail"],["Grave","Doom","Sable","Crypt","Oath","Dirge"],["Cinder","Spark","Ash","Singe","Scorch","Smoke"],["Brand","Pyre","Ember","Blaze","Char","Flare"],["Null","Veil","Shade","Rift","Grim","Wisp"],["Slate","Flint","Granite","Shale","Basalt","Quartz"],["Sear","Talon","Rage","Crimson","Raze","Scar"],["Tide","Abyss","Surge","Deep","Trench","Coral"],["Aegis","Ward","Vow","Sentinel","Pledge","Valor"],["Crown","Malice","Ruin","Throne","Wrath","Dread"]]

var save_path="user://bays_infernal_v1.json"
var art={}
var story={}
var checkpoint={}
var data_error=""
var save_error=""
var active_match=-1
var active_club=-1
var active_token=""
var return_to_hub=false
# Story jumps are a temporary practice campaign. The real checkpoint and its
# current fixture identity are restored when the player leaves practice.
var practice_mode=false
var practice_origin=0
var practice_loss_origin=0
var practice_original={}

func start_practice(club,point,entry):
	if not ready_to_play() or not whole(club,0,GameData.CLUB_COUNT-1) or not whole(point,0,MATCHES+1):return false
	var next={"version":VERSION,"run_id":"practice-"+str(Time.get_ticks_usec()),"club_id":int(club),"next_match":0,"stage":"intro","attempt":0,"losses":0}
	if point==MATCHES+1:
		next.next_match=MATCHES;next.attempt=MATCHES;next.stage="complete"
	elif point>0:
		if entry not in ["pre","ready","post","retry"]:return false
		next.next_match=int(point)-1;next.attempt=next.next_match;next.stage=entry
		if entry=="post":next.next_match+=1;next.attempt+=1
		elif entry=="retry":next.losses=1;next.attempt+=1
	if not valid_save(next):return false
	if not practice_mode:
		practice_original={"checkpoint":checkpoint.duplicate(true),"save_error":save_error,"active_match":active_match,"active_club":active_club,"active_token":active_token,"sides":GameData.sides.duplicate(),"humans":GameData.humans.duplicate()}
	practice_mode=true
	practice_origin=next.next_match
	practice_loss_origin=next.losses
	checkpoint=next
	save_error=""
	active_match=-1
	active_club=-1
	active_token=""
	return_to_hub=false
	GameData.mode=MODE
	return true

func end_practice():
	if not practice_mode:return
	checkpoint=practice_original.checkpoint
	save_error=practice_original.save_error
	active_match=practice_original.active_match
	active_club=practice_original.active_club
	active_token=practice_original.active_token
	GameData.sides=practice_original.sides
	GameData.humans=practice_original.humans
	GameData.mode="Exhibition"
	practice_mode=false
	practice_origin=0
	practice_loss_origin=0
	practice_original={}
	return_to_hub=false


func _ready():
	if "res://src/scenes/test_runner.tscn" in OS.get_cmdline_args():save_path="user://bays_infernal_test_v1.json"
	art=GameData.read_json("res://data/infernal_campaign_art.json")
	story=GameData.read_json("res://data/infernal_story.json")
	if not valid_art():
		data_error="Infernal Cup art unavailable"
		return
	if not valid_story():
		data_error="Infernal Cup story unavailable"
		return
	for i in range(4):load_image("infernal_arena"+str(i),"res://"+str(art.arenas[i].asset))
	for key in ["kits","crests","fans","strips"]:load_image("infernal_"+key,"res://"+str(art.assets[key]))
	if data_error!="":return
	reload_checkpoint()

func valid_art():
	if not art is Dictionary or art.get("schema_version")!=1:return false
	if not art.get("teams") is Array or art.teams.size()!=17 or not art.get("arenas") is Array or art.arenas.size()!=5:return false
	if not art.get("assets") is Dictionary or not art.assets.has_all(["kits","crests","fans","strips"]):return false
	for i in 17:
		var t=art.teams[i]
		if not t is Dictionary or not t.has_all(["id","full_name","colors","style","arena","key"]):return false
		if t.id!=i or t.colors.size()!=3:return false
		if i<MATCHES:
			if t.get("secret",false) or t.get("order")!=i+1 or t.arena!=art.arenas[int(i/4)].id:return false
		elif not t.get("secret",false) or t.get("order")!=null:return false
	return true

func valid_story():
	if not story is Dictionary or story.get("schema_version")!=1 or not story.get("scenes") is Dictionary or not story.get("retry") is Array:return false
	for i in range(1,40):
		var id=str(i)
		var scene=story.scenes.get(id)
		if not scene is Dictionary or not scene.has_all(["title","lines","art"]) or not scene.lines is Array or scene.lines.is_empty():return false
		if not ResourceLoader.exists(scene.art):return false
		for line in scene.lines:
			if not line is Dictionary or not line.get("speaker") is String or not line.get("text") is String:return false
	return not story.retry.is_empty()

func load_image(id,path):
	if Pixel.images.has(id):return true
	if not ResourceLoader.exists(path):data_error="Missing Infernal Cup art";return false
	var resource=load(path)
	if resource==null or not resource is Texture2D:data_error="Invalid Infernal Cup art";return false
	var img=resource.get_image()
	if img.is_compressed():img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	Pixel.images[id]=img
	return true

func ready_to_play():return data_error.is_empty()

func whole(v,lo,hi):
	return (v is int or v is float) and is_finite(float(v)) and v==floor(v) and v>=lo and v<=hi

func valid_save(s):
	if not s is Dictionary or s.get("version")!=VERSION:return false
	if not whole(s.get("club_id"),0,GameData.CLUB_COUNT-1) or not whole(s.get("next_match"),0,MATCHES):return false
	if not whole(s.get("attempt"),0,99999999) or not whole(s.get("losses"),0,99999999) or s.losses>s.attempt:return false
	# Completed wins and losses cannot outnumber attempts. An active match also needs an unrecorded attempt.
	if s.next_match+s.losses>s.attempt:return false
	if s.get("stage")=="in_match" and s.next_match+s.losses>=s.attempt:return false
	if s.get("stage")=="retry" and s.losses==0:return false
	if not s.get("run_id") is String or s.run_id.is_empty() or s.run_id.length()>64:return false
	if not s.get("stage") in ["intro","pre","ready","in_match","post","retry","complete"]:return false
	if s.stage=="intro":return s.next_match==0 and s.attempt==0
	if s.stage=="post":return s.next_match>0 and s.attempt>0
	if s.stage=="complete":return s.next_match==MATCHES and s.attempt>=MATCHES
	if s.stage in ["in_match","retry"] and s.attempt==0:return false
	return s.next_match<MATCHES and s.attempt>=s.next_match

func reload_checkpoint():
	if practice_mode:end_practice()
	checkpoint={}
	save_error=""
	if not FileAccess.file_exists(save_path):return
	var data=GameData.read_json(save_path)
	if not valid_save(data):
		save_error="Invalid campaign checkpoint. New campaign replaces it."
		return
	checkpoint=data
	for key in ["version","club_id","next_match","attempt","losses"]:checkpoint[key]=int(checkpoint[key])

func save_state(next):
	if not valid_save(next):
		save_error="Invalid campaign checkpoint"
		return false
	if practice_mode:
		checkpoint=next
		save_error=""
		return true
	var tmp=save_path+".tmp"
	var file=FileAccess.open(tmp,FileAccess.WRITE)
	if file==null:save_error="Campaign save unavailable. Try again.";return false
	file.store_string(JSON.stringify(next))
	file.flush()
	var err=file.get_error()
	file.close()
	if err!=OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(save_path))!=OK:
		save_error="Campaign save failed. Try again."
		return false
	checkpoint=next
	save_error=""
	return true

func start(club_id):
	if practice_mode:end_practice()
	if not ready_to_play() or not whole(club_id,0,GameData.CLUB_COUNT-1):return false
	var id=str(Time.get_unix_time_from_system())+"-"+str(Time.get_ticks_usec())+"-"+str(randi())
	var next={"version":VERSION,"run_id":id,"club_id":int(club_id),"next_match":0,"stage":"intro","attempt":0,"losses":0}
	if not save_state(next):return false
	active_match=-1
	active_club=-1
	active_token=""
	return true

func stage():return str(checkpoint.get("stage",""))
func club_id():return int(checkpoint.get("club_id",-1))
func match_index():return int(checkpoint.get("next_match",0))
func complete():return stage()=="complete"

func scenes_for_stage():
	match stage():
		"intro":return ["1","2"]
		"pre":return [PRE[match_index()]]
		"post":return POST[match_index()-1].duplicate()
		"retry":return ["retry"]
	return []

func finish_story(expected):
	if stage()!=expected:return false
	var next=checkpoint.duplicate(true)
	match expected:
		"intro":next.stage="pre"
		"pre","retry":next.stage="ready"
		"post":next.stage="complete" if match_index()==MATCHES else "pre"
		_:return false
	return save_state(next)

func begin_match():
	if stage() not in ["ready","in_match"] or match_index()>=MATCHES:return false
	var next=checkpoint.duplicate(true)
	next.stage="in_match"
	next.attempt+=1
	if not save_state(next):return false
	active_match=match_index()
	active_club=club_id()
	active_token=next.run_id+":"+str(next.attempt)
	GameData.mode=MODE
	GameData.sides[0]=active_club
	GameData.humans=[0,-1,-1,-1]
	return true

func result(home_score,away_score,token):
	# Token, current stage and immutable fixture identity are checked together.
	# Repeating finish after a result cannot skip the next opponent.
	if stage()!="in_match" or token!=active_token or active_match!=match_index() or active_club!=club_id() or token!=checkpoint.run_id+":"+str(checkpoint.attempt):return false
	if not whole(home_score,0,9999) or not whole(away_score,0,9999) or home_score==away_score:return false
	var next=checkpoint.duplicate(true)
	if home_score>away_score:
		next.next_match+=1
		next.stage="post"
	else:
		next.losses+=1
		next.stage="retry"
	return save_state(next)

func opponent(index):
	if not whole(index,0,MATCHES-1):return {}
	var t=art.teams[int(index)].duplicate(true)
	t.name=NICKNAMES[int(index)]
	t.nickname=t.name
	t.area=art.arenas[int(index/4)].name
	return t

func roster(index,period):
	if not whole(index,0,MATCHES-1):return []
	var out=[]
	var r=RATINGS[index]
	for slot in 6:
		var j=0 if slot==0 else 1+posmod(slot-1+period-1,5)
		var stats={"reflexes":r[5],"positioning":r[6]} if j==0 else {"speed":clampi(r[0]+[0,0,3,1,-3,-2][j],52,99),"shot":clampi(r[1]+[0,2,0,1,-2,-1][j],52,99),"passing":clampi(r[2]+[0,1,2,0,-1,-2][j],52,99),"checking":clampi(r[3]+[0,-2,-3,-1,3,2][j],52,99),"puck_control":clampi(r[4]+[0,2,1,0,-2,-1][j],52,99)}
		out.append({"id":10000+int(index)*6+j,"team_id":-100-int(index),"first_name":art.teams[index].faction,"last_name":PLAYER_NAMES[index][j],"number":[30,9,14,18,4,6][j],"position":POSITIONS[j],"is_goalie":j==0,"stats":stats})
	return out

func story_scene(id):
	if id=="retry":
		var retry={}
		var realm=int(match_index()/4)
		var same=[]
		for item in story.retry:
			var key=item.get("realm")
			if whole(key,0,3) and int(key)==realm:same.append(item)
			elif key is String and key=="any":retry=item
		if not same.is_empty():retry=same[posmod(int(checkpoint.losses)-1,same.size())]
		return {"title":"One more shift","lines":retry.get("lines",[{"speaker":"CAPTAIN","text":"Regroup. We can win the next game."}]),"art":story.scenes[PRE[match_index()]].art}
	var raw=story.scenes.get(id,{})
	var scene=raw.duplicate(true)
	# Show authored visual/narrative captions and dialogue in the declared beat order.
	if scene.get("beats") is Array and not scene.beats.is_empty():
		var ordered=[]
		for beat in scene.beats:
			if beat.get("visual") is String:
				ordered.append({"speaker":"STORY","text":str(beat.visual).replace("Hold on this.","").strip_edges()})
			elif whole(beat.get("line"),0,scene.lines.size()-1):ordered.append(scene.lines[int(beat.line)])
		if not ordered.is_empty():scene.lines=ordered
	for extra in scene.get("optional",[]):
		if extra.get("club")==GameData.clubs[club_id()].full_name:scene.lines.append_array(extra.get("lines",[]))
	return scene

func substitute(value):
	if club_id()<0:return str(value)
	var club=GameData.clubs[club_id()]
	return str(value).replace("{CLUB_NAME}",club.full_name).replace("{CLUB_NICKNAME}",club.nickname).replace("’","'").replace("‘","'").replace("“","\"").replace("”","\"").replace("—"," - ").replace("–","-").replace("…","...")

func wrap(line,width):
	var lines=[]
	var text=str(line).replace("\n"," ").strip_edges()
	var part=""
	for word in text.split(" ",false):
		while word.length()>width:
			if not part.is_empty():lines.append(part);part=""
			lines.append(word.left(width))
			word=word.substr(width)
		if not part.is_empty() and part.length()+1+word.length()>width:lines.append(part);part=""
		part+=(" " if not part.is_empty() else "")+word
	if not part.is_empty():lines.append(part)
	if lines.is_empty():lines.append("")
	return lines
