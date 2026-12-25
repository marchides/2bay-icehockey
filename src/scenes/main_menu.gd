extends Control
const MENU=["Exhibition","Season","Quick Cup","Create a player","Options","How to play","Story mode","Multiplayer","Quit"]
const settings=["Difficulty","Period minutes","Season games","Finals clubs","Reduce shake","Reduce flashing","Sound","Menu music","Match music","Keyboard bindings","Skaters per side","Player controls","Back"]
const NAME_KEYS=["A","B","C","D","E","F","G","H","I","J","K","L","M","N","O","P","Q","R","S","T","U","V","W","X","Y","Z","0","1","2","3","4","5","6","7","8","9","SPACE","-","'", "DEL","DONE","CANCEL"]
const POS=["C","LW","RW","LD","RD","G"]
const difficulty=["Rookie","Pro","Legend"]
var page="main"
var sel=0
var area=0
var offset=0
var pending=[]
var editing={}
var old_name=""
var slot=0
var remap=false
var keyset=0
var control_slot=0
var buttons=[]
var hint=""
var dirty=true
var league
var data
var confirm=false
var help_page=0
var story_queue=[]
var story_scene_index=0
var story_line_index=0
var story_page_index=0
var story_expected=""
var story_replay=false
const TITLE_ENTRANCE_DURATION=1.22
var title_entrance_time=TITLE_ENTRANCE_DURATION
var title_entrance_wait=false
var title_entrance_web_state=""
var god_jump_point=-1
var god_jump_entry="pre"
const GOD_LABELS=["Super skating (+20%)","Power shots (+18%)","Elite passing / puck control","Maximum checking","Super goalie","Infinite stamina"]
const GOD_STORY_ENTRIES=["pre","ready","post","retry"]



func _ready():
	Input.joy_connection_changed.connect(pad_changed)
	league=SeasonManager
	data=GameData
	AudioManager.enter_menu()
	if InfernalManager.return_to_hub:
		InfernalManager.return_to_hub=false
		league.return_to_table=false
		page="infernal_hub"
	elif league.return_to_table:
		league.return_to_table=false
		page="table"
	if page=="main" and not Pixel.title_entrance_seen:
		Pixel.title_entrance_seen=true
		if not title_motion_reduced():
			title_entrance_time=0.0
			title_entrance_wait=OS.has_feature("web") and JavaScriptBridge.get_interface("window").hockeyTitleWait==true
	publish_title_entrance()
	render()

func pad_changed(_id,_connected):
	# Device preferences and side selections survive hotplug.
	dirty=true

func _draw():draw_texture(Pixel.texture,Vector2.ZERO)

func go(where,index=0):
	if where!="main":finish_title_entrance()
	page=where
	sel=index
	offset=0
	hint=""
	confirm=false
	remap=false
	dirty=true

var web_state=""
func title_motion_reduced():
	if bool(data.config.get("reduce_flashing",false)) or bool(data.config.get("reduce_shake",false)):return true
	return OS.has_feature("web") and JavaScriptBridge.get_interface("window").hockeyTitleReducedMotion==true

func publish_title_entrance():
	if not OS.has_feature("web"):return
	var state="waiting" if title_entrance_wait else "revealing" if title_entrance_time<TITLE_ENTRANCE_DURATION else "ready"
	if title_entrance_web_state==state:return
	title_entrance_web_state=state
	JavaScriptBridge.get_interface("window").hockeyTitleEntrance=state

func finish_title_entrance():
	if title_entrance_time>=TITLE_ENTRANCE_DURATION and not title_entrance_wait:return
	title_entrance_time=TITLE_ENTRANCE_DURATION
	title_entrance_wait=false
	publish_title_entrance()
	dirty=true

func title_ease(t:float)->float:
	var q=clampf(t,0.0,1.0)
	return 1.0-pow(1.0-q,3.0)

func title_band_width(t:float,band:int)->int:
	return clampi(roundi(480.0*title_ease((t-band*0.025)/0.82)),0,480)

func _process(_dt):
	if page=="main" and title_entrance_time<TITLE_ENTRANCE_DURATION:
		if title_entrance_wait:
			if JavaScriptBridge.get_interface("window").hockeyTitleWait!=true:
				title_entrance_wait=false
				publish_title_entrance()
		else:
			title_entrance_time=minf(TITLE_ENTRANCE_DURATION,title_entrance_time+_dt)
			publish_title_entrance()
			dirty=true

	if OS.has_feature("web"):
		var current_state = (page)
		if current_state!=web_state:
			web_state=current_state
			JavaScriptBridge.get_interface("window").hockeyState=web_state
	if dirty:render()

func _input(e):
	if not data.error.is_empty():return
	if page=="main" and title_entrance_time<TITLE_ENTRANCE_DURATION:
		if title_entrance_wait:return
		# A real input skips the entrance, then acts on the fully rendered menu.
		if (e is InputEventKey or e is InputEventJoypadButton or e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
			finish_title_entrance()
			render()
	if page=="infernal_story":
		if e is InputEventScreenTouch and e.pressed:
			handle(KEY_ESCAPE if e.position.y>=246 and e.position.x<80 else KEY_ENTER)
		elif e is InputEventMouseButton and e.pressed and e.button_index==1:handle(KEY_ESCAPE if e.position.y>=246 and e.position.x<80 else KEY_ENTER)
		elif e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE]:handle(e.keycode)
		elif e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_A,JOY_BUTTON_B]:handle(KEY_ENTER if e.button_index==JOY_BUTTON_A else KEY_ESCAPE)
		return
	if e is InputEventScreenTouch and e.pressed:
		if remap:remap=false;dirty=true;return
		if e.position.y>=246 and page!="main":
			var keys=[KEY_ESCAPE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_ENTER]
			if page=="pick" and data.mode=="Season" and not pending.is_empty():keys[5]=KEY_R
			if page=="edit" and sel==0 and e.position.x>=400:
				open_name_entry();return
			handle(keys[clampi(int(e.position.x/80),0,5)])
			return
		for b in buttons:
			if b[0].has_point(e.position):
				if sel!=b[1]:confirm=false
				sel=b[1]
				if page=="edit" and sel==0:open_name_entry();return
				handle(KEY_ENTER)
				return
		if page=="guide":handle(KEY_ENTER)
		return
	if remap and not e is InputEventKey:return
	if e is InputEventMouseMotion:
		for b in buttons:
			if b[0].has_point(e.position) and sel!=b[1] and not remap:
				sel=b[1]
				confirm=false
				dirty=true
		return
	var k=0
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [4,5]:k=KEY_UP if e.button_index==4 else KEY_DOWN
		elif e.button_index==1:
			for b in buttons:
				if b[0].has_point(e.position):
					if sel!=b[1]:confirm=false
					sel=b[1];k=KEY_ENTER;break
		elif e.button_index==2:k=KEY_ESCAPE
	elif e is InputEventKey and e.pressed:
		k=e.keycode
		if e.echo and k not in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_BACKSPACE]:return
		if remap:
			if k in [KEY_F1,KEY_F2,KEY_F3,KEY_F4]:hint="F1-F4 are reserved for joining";dirty=true;return
			if k!=KEY_ESCAPE and k!=0:
				var old=data.bindings[keyset][sel]
				for m in data.bindings:
					for j in m.size():
						if int(m[j])==k:m[j]=old
				data.bindings[keyset][sel]=k
				InputManager.rebuild()
				data.save()
			remap=false
			dirty=true
			return
		if page=="edit" and sel==0 and k not in [KEY_ENTER,KEY_DOWN,KEY_UP,KEY_ESCAPE,KEY_TAB]:
			if k==KEY_BACKSPACE:editing.first_name=editing.first_name.left(-1)
			elif e.unicode>=32 and e.unicode<=126 and editing.first_name.length()<16:editing.first_name+=char(e.unicode)
			dirty=true
			return
		if page=="pick" and k>=KEY_A and k<=KEY_Z and not (data.mode=="Season" and k==KEY_R and pending.size()>0):
			for i in data.club_order.size():
				var id=data.club_order[(data.club_order.find(sel)+1+i)%data.club_order.size()]
				if data.clubs[id].name.to_upper().begins_with(char(k)):sel=id;break
			dirty=true
			return
		if k in [KEY_W,KEY_S,KEY_A,KEY_D]:k={KEY_W:KEY_UP,KEY_S:KEY_DOWN,KEY_A:KEY_LEFT,KEY_D:KEY_RIGHT}[k]
	elif e is InputEventJoypadButton and e.pressed:
		if page=="edit" and sel==0 and e.button_index==JOY_BUTTON_A:open_name_entry();return
		k={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_TAB,JOY_BUTTON_Y:KEY_R,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}.get(e.button_index,0)
	if k:handle(k)

func open_name_entry():
	old_name=editing.first_name
	go("name_entry")

func handle_name_entry(k):
	if k==KEY_ESCAPE:
		editing.first_name=old_name
		go("edit",0)
		return
	if k==KEY_LEFT:sel=posmod(sel-1,NAME_KEYS.size())
	elif k==KEY_RIGHT:sel=posmod(sel+1,NAME_KEYS.size())
	elif k==KEY_UP:sel=clampi(sel-10,0,NAME_KEYS.size()-1)
	elif k==KEY_DOWN:sel=clampi(sel+10,0,NAME_KEYS.size()-1)
	elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		match NAME_KEYS[sel]:
			"DONE":go("edit",1)
			"CANCEL":editing.first_name=old_name;go("edit",0)
			"DEL":editing.first_name=editing.first_name.left(-1) if not editing.first_name.is_empty() else ""
			_:
				if editing.first_name.length()<16:editing.first_name+=" " if NAME_KEYS[sel]=="SPACE" else NAME_KEYS[sel]

func handle(k):
	dirty=true
	hint=""
	if page=="name_entry":
		handle_name_entry(k)
		return
	if k==KEY_G and page=="main":
		finish_title_entrance()
		god_jump_point=-1
		go("god")
		return
	if k==KEY_ESCAPE:
		if page=="god":go("main");return
		if page=="god_story":god_jump_point=-1;go("god",7);return
		if page=="god_entry":go("god_story",god_jump_point);return
		if page=="pick" and god_jump_point>=0:
			data.mode="Exhibition"
			go("god_entry" if god_jump_point in range(1,17) else "god_story",0 if god_jump_point in range(1,17) else god_jump_point)
			return
		if page=="main":return
		if page=="infernal_story":
			go("infernal_hub")
			return
		if page=="infernal_hub":
			InfernalManager.end_practice()
			data.mode="Exhibition"
			go("main",6)
			return
		if page=="infernal_start":
			data.mode="Exhibition"
			go("main",6)
			return
		if page=="pick" and data.mode==InfernalManager.MODE:
			go("infernal_start",1)
			return
		if page=="pick" and pending.size()>0:sel=pending.pop_back();return
		if page=="edit":go("custom",slot)
		elif page=="guide":go("main",5)
		elif page=="keys":go("options",9)
		elif page=="player_controls":go("options",11)
		elif page=="control_source":go("player_controls",control_slot)
		elif page=="line" and data.mode!="Exhibition":go("table")
		elif page=="line":pending.clear();go("pick",data.sides[0])
		elif page=="stand":go("table")
		else:go("main")
		return
	var dy=int(k==KEY_DOWN)-int(k==KEY_UP)
	var dx=int(k==KEY_RIGHT)-int(k==KEY_LEFT)
	var ok=k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
	var count={"main":MENU.size(),"guide":1,"season":3,"pick":data.clubs.size(),"line":6,"table":3,"stand":data.clubs.size(),"options":13,"keys":11,"player_controls":6,"control_source":InputManager.options_for(control_slot).size(),"custom":20,"edit":(5 if data.custom[slot].is_empty() else 6),"infernal_start":3,"infernal_hub":infernal_buttons().size(),"infernal_story":1,"god":10,"god_story":19,"god_entry":5}[page]
	if page=="stand":count=league.ranked(data.areas[area]).size()
	if dy!=0:
		sel=data.club_order[posmod(data.club_order.find(sel)+dy,count)] if page=="pick" else posmod(sel+dy,count)
		confirm=false
		return
	match page:
		"god":
			if not ok:return
			if sel<6:
				var key=data.GOD_BUFFS[sel]
				data.god_buffs[key]=not data.god_buffs[key]
			elif sel==6:data.god_set_all(not data.god_all_enabled())
			elif sel==7:
				god_jump_point=-1
				go("god_story")
			elif sel==8:data.god_set_all(false)
			else:go("main")
		"god_story":
			if not ok:return
			if sel==18:god_jump_point=-1;go("god",7);return
			god_jump_point=sel
			if sel==0 or sel==17:
				god_jump_entry="pre"
				open_god_club_picker()
			else:go("god_entry")
		"god_entry":
			if not ok:return
			if sel==4:go("god_story",god_jump_point);return
			god_jump_entry=GOD_STORY_ENTRIES[sel]
			open_god_club_picker()
		"main":
			if not ok:return
			pending.clear()
			match sel:
				0,2:
					data.mode=MENU[sel]
					go("pick",data.sides[0])
				1:go("season")
				3:go("custom")
				4:go("options")
				5:help_page=0;go("guide")
				6:
					data.mode=InfernalManager.MODE
					go("infernal_start")
				7:get_tree().change_scene_to_file("res://src/scenes/network_menu.tscn")
				8:get_tree().quit()
		"infernal_start":
			if not ok:return
			if sel==2:
				data.mode="Exhibition"
				go("main",6)
			elif not InfernalManager.ready_to_play():hint=InfernalManager.data_error
			elif sel==0:
				if InfernalManager.checkpoint.is_empty():hint="No saved campaign"
				else:go("infernal_hub")
			else:
				if not InfernalManager.checkpoint.is_empty() and not confirm:
					confirm=true
					hint="Enter again to replace your campaign"
					return
				go("pick",data.sides[0])
		"infernal_hub":
			if not ok:return
			data.mode=InfernalManager.MODE
			var stage=InfernalManager.stage()
			if sel==0:
				if stage=="complete":start_story(["37","38","39"],true)
				elif stage in ["ready","in_match"]:
					if not InputManager.available(0):hint="Connect Player 1 device or change Options";return
					if InfernalManager.begin_match():get_tree().change_scene_to_file("res://src/scenes/game.tscn")
					else:hint=InfernalManager.save_error
				else:start_story(InfernalManager.scenes_for_stage())
			elif sel==1 and stage in ["ready","in_match","retry"]:
				start_story([InfernalManager.PRE[InfernalManager.match_index()]],true)
			else:
				InfernalManager.end_practice()
				data.mode="Exhibition"
				go("main",6)
		"infernal_story":
			if ok:advance_story()
		"guide":
			if dx:help_page=1-help_page
			elif ok:
				if help_page==0:help_page=1
				else:go("main",5)
		"season":
			if not ok:return
			if sel==2:go("main")
			elif sel==0:
				if league.resume_season():go("table")
				else:hint="No valid saved season"
			elif not data.season.is_empty() and not confirm:confirm=true;hint="Enter again to replace saved season"
			else:data.mode="Season";go("pick",data.sides[0])
		"pick":
			if dx!=0:
				var next=posmod(data.areas.find(data.clubs[sel].area)+dx,3)
				for i in data.club_order:
					if data.clubs[i].area==data.areas[next]:sel=i;return
			if k==KEY_TAB:
				sel=randi_range(0,data.clubs.size()-1)
				while sel in pending:sel=randi_range(0,data.clubs.size()-1)
			if data.mode=="Season" and k==KEY_R and pending.size()>0:
				league.start(pending);go("table");return
			if not ok:return
			if god_jump_point>=0:
				if InfernalManager.start_practice(sel,god_jump_point,god_jump_entry):
					god_jump_point=-1
					if InfernalManager.stage()=="ready":go("infernal_hub")
					elif InfernalManager.complete():start_story(["37","38","39"],true)
					else:start_story(InfernalManager.scenes_for_stage())
				else:hint="Practice jump unavailable"
				return
			if data.mode==InfernalManager.MODE:
				if InfernalManager.start(sel):start_story(InfernalManager.scenes_for_stage())
				else:hint=InfernalManager.save_error
				return
			if sel in pending:hint="Already selected";return
			pending.append(sel)
			if data.mode=="Exhibition" and pending.size()==2:
				data.sides=pending.duplicate()
				data.humans=[0,-1,-1,-1]
				go("line",5)
			elif data.mode=="Quick Cup" or pending.size()==4:
				league.start(pending,data.mode=="Quick Cup")
				go("table")
			else:sel=data.club_order[posmod(data.club_order.find(sel)+1,data.club_order.size())]
		"table":
			if not ok:return
			if sel==2:go("main")
			elif sel==1:area=0;go("stand")
			elif league.champion>=0:go("main")
			else:
				data.sides=league.schedule[league.index].slice(0,2)
				data.humans=[-1,-1,-1,-1]
				var i=0
				for t in 2:
					if data.sides[t] in league.managed:data.humans[i]=t;i+=1
				go("line",5)
		"stand":
			if dx:area=posmod(area+dx,3);sel=0
		"line":
			if not ok and not dx:return
			if sel==5:
				if ok:
					for i in 4:
						if data.humans[i]>=0 and not InputManager.available(i):hint="Connect assigned player device or switch it off";return
					get_tree().change_scene_to_file("res://src/scenes/game.tscn")
			elif sel==4:data.difficulty=posmod(data.difficulty+(dx if dx else 1),3);data.save()
			elif InputManager.available(sel):
				var next=data.humans[sel]
				for j in 3:
					next=posmod(next+1+(dx if dx else 1),3)-1
					if next==-1 or data.humans.count(next)<2:break
				data.humans[sel]=next
			elif data.humans[sel]>=0:data.humans[sel]=-1
			else:hint="Connect a device or change Player Controls"
		"options":
			if not ok and dx==0:return
			var v=dx if dx else 1
			var c=data.config
			match sel:
				0:data.difficulty=posmod(data.difficulty+v,3)
				1:c.period_minutes=1+posmod(c.period_minutes-1+v,5)
				2:c.season_length=8+posmod(c.season_length-8+2*v,16)
				3:c.finals_size=24-c.finals_size
				4:c.reduce_shake=not c.reduce_shake
				5:c.reduce_flashing=not c.reduce_flashing
				6:data.muted=not data.muted;AudioServer.set_bus_mute(0,data.muted)
				7:c.menu_music_volume=clampi(int(c.menu_music_volume)+v*5,0,100);AudioManager.refresh_music_volume()
				8:c.match_music_volume=clampi(int(c.match_music_volume)+v*5,0,100);AudioManager.refresh_music_volume()
				9:go("keys")
				10:c.skaters=3 if c.skaters==5 else 5
				11:go("player_controls")
				12:go("main")
			data.save()
		"player_controls":
			if not ok:return
			if sel==5:go("options",11)
			elif sel==4:
				InputManager.reset_sources()
				if not data.save():hint="Could not save device assignment"
			else:
				control_slot=sel
				go("control_source",InputManager.options_for(control_slot).find(InputManager.source(control_slot)))
		"control_source":
			if dx:sel=posmod(sel+dx,count)
			elif ok:
				var chosen=InputManager.options_for(control_slot)[sel]
				if InputManager.set_source(control_slot,chosen):
					go("player_controls",control_slot)
					if not data.save():hint="Could not save device assignment"
				else:hint="Cannot assign that device"
		"keys":
			if dx:keyset=1-keyset
			if ok:remap=true
		"custom":
			if k==KEY_DELETE:
				if confirm:data.custom[sel]={};data.save();confirm=false
				else:confirm=true;hint="Delete again to confirm"
			elif ok:
				slot=sel
				editing=data.custom[slot].duplicate()
				if editing.is_empty():editing={"first_name":"","number":9,"position":"C","team_id":27,"is_goalie":false}
				go("edit")
		"edit":
			if ok and sel==5 and not data.custom[slot].is_empty():
				if confirm:
					data.custom[slot]={};data.save();go("custom",slot)
				else:confirm=true;hint="Select Remove player again to confirm"
			elif ok and sel==4:
				editing.first_name=editing.first_name.strip_edges()
				if editing.first_name=="":hint="Type a name first";return
				editing.is_goalie=editing.position=="G"
				var total=0
				for i in 20:
					var q=data.custom[i]
					if i!=slot and not q.is_empty() and q.team_id==editing.team_id and q.is_goalie==editing.is_goalie:total+=1
				if total>=(1 if editing.is_goalie else 3):hint="Club custom lineup is full";return
				data.custom[slot]=editing.duplicate()
				data.save()
				go("custom",slot)
			elif ok or k==KEY_TAB:sel=(sel+1)%count
			elif dx:
				if sel==1:editing.number=posmod(int(editing.number)+dx,100)
				if sel==2:editing.position=POS[posmod(POS.find(editing.position)+dx,6)]
				if sel==3:editing.team_id=data.club_order[posmod(data.club_order.find(int(editing.team_id))+dx,data.club_order.size())]

func row(i,s,x,y,w,step=18):
	var on=sel==i
	buttons.append([Rect2(x,y,w,step),i])
	var h=step-2
	Pixel.box(x,y,w,h,Color("7af5eb") if on else Color("335679"))
	Pixel.box(x+1,y+1,w-2,h-2,Color("35ccc9") if on else Color("1c3857"))
	Pixel.box(x+1,y+int(h/2),w-2,int(h/2)-1,Color("22b8bd") if on else Color("132945"))
	Pixel.box(x,y,3,h,Pixel.gold if on else Color("7298b5"))
	Pixel.box(x+3,y+h-1,w-3,1,Color("1598a3") if on else Color("0a1a30"))
	Pixel.txt(s,x+9,y+int((step-8)/2),Pixel.ink if on else Pixel.snow)

func title(s):
	Pixel.box(0,0,480,270,Pixel.ink)
	Pixel.box(0,35,480,214,Color("0e223d"))
	# Subtle diagonal inlay worked into the menu surface, not over the labels.
	for i in 4:
		Pixel.box(457+i*4,35,2,214,Color("183651"))
		Pixel.box(6+i*4,35,1,214,Color("132c49"))
	Pixel.box(0,0,480,34,Color("234968"))
	Pixel.box(0,1,480,15,Color("1b3b58"))
	Pixel.box(0,16,480,17,Color("112945"))
	Pixel.txt(s,14,11,Color("071329"),2)
	Pixel.txt(s,13,10,Pixel.snow,2)
	Pixel.txt("2 BAYS   /   IHL",370,14,Pixel.cyan)
	Pixel.box(0,34,480,1,Pixel.cyan)
func footer(s):
	if InputManager.touch_mode:
		var nav=["BACK","UP","DOWN","<",">","OK"]
		if page=="pick" and data.mode=="Season" and not pending.is_empty():nav[5]="START"
		for i in 6:
			Pixel.box(i*80,246,79,24,Color("466b8b"))
			Pixel.box(i*80+1,247,77,22,Pixel.navy if i!=5 else Pixel.blue)
			Pixel.box(i*80+1,258,77,11,Color("0a1d34") if i!=5 else Color("173756"))
			Pixel.txt(nav[i],40+i*80,254,Pixel.cyan if i==5 else Pixel.snow,1,true)
		if hint:
			Pixel.box(0,233,480,13,Pixel.ink)
			Pixel.txt(hint,240,236,Pixel.gold,1,true)
		return
	Pixel.box(0,249,480,21,Pixel.navy)
	Pixel.box(0,249,480,1,Color("527c98"))
	Pixel.box(0,260,480,10,Color("0d2039"))
	Pixel.txt(hint if hint else s,240,256,Pixel.gold if hint else Pixel.muted,1,true)

func versus(ids):
	for i in 2:
		var x=120+i*240
		Pixel.box(x-92,38,184,52,Color("244662"))
		Pixel.box(x-91,39,182,50,Color("102842"))
		Pixel.box(x-91,39,182,1,Color(data.clubs[ids[i]].colors[1]))
		Pixel.crest(ids[i],x-16,41)
		Pixel.txt(data.clubs[ids[i]].full_name,x,78,Pixel.snow,1,true)
	Pixel.txt("VS",240,54,Pixel.gold,1,true)

func render_title_menu():
	var t=title_entrance_time
	var full=t>=TITLE_ENTRANCE_DURATION
	if full:
		Pixel.sprite("cover_rivalry",0,0)
	else:
		Pixel.box(0,0,480,270,Color("080f26"))
		# Six staggered ice shutters reveal the actual artwork without any strobe.
		for band in 6:
			var width=title_band_width(t,band)
			var y=band*45
			if width>0:Pixel.sprite("cover_rivalry",0,y,0,y,width,45)
			if width>0 and width<480:
				Pixel.box(width-1,y,1,45,Color("4aadc0"))
				if width<478:Pixel.box(width,y,2,45,Color("203b65"))
	# The previously authored pixel title is now a separately moving layer.
	var logo_x=8 if full else roundi(8-230*(1.0-title_ease((t-0.14)/0.48)))
	var cut=maxi(0,-logo_x)
	if cut<221:Pixel.sprite("cover_logo",maxi(0,logo_x),4,cut,0,221-cut,86)
	if full or t>=0.58:Pixel.txt("MONTY'S",16,8,Pixel.gold)
	if full or t>=0.42:
		var visible_rows=MENU.size() if full else clampi(1+int((t-0.45)/0.06),0,MENU.size())
		Pixel.box(16,90,159,mini(157,5+visible_rows*17),Color("08172c"))
		Pixel.box(16,90,159,1,Color("427a95"))
	for i in MENU.size():
		if full or t>=0.45+i*0.06:row(i,MENU[i],19,94+i*17,153,16)
	if full or t>=1.0:
		# Keep the puck and both sticks clear of the location caption.
		Pixel.box(8,249,184,12,Pixel.ink)
		Pixel.txt("Set in Melbourne's south east",100,251,Pixel.muted,1,true)

func open_god_club_picker():
	pending.clear()
	data.mode=InfernalManager.MODE
	go("pick",data.sides[0])

func god_story_name(point):
	if point==0:return "Opening: the invitation"
	if point==17:return "Ending: victory and homecoming"
	if point==18:return "Back"
	return "%02d   %s"%[point,InfernalManager.opponent(point-1).get("full_name","Unavailable")]

func render():
	dirty=false
	buttons.clear()
	if data.error:
		title("Data error")
		footer(data.error)
		Pixel.show_on(self)
		return
	match page:
		"main":
			render_title_menu()
		"god":
			title("God Mode")
			Pixel.txt("P1 TEAM BOOSTS / EXHIBITION & STORY PRACTICE",240,39,Pixel.gold,1,true)
			for i in 6:
				var enabled=data.god_buffs[data.GOD_BUFFS[i]]
				row(i,GOD_LABELS[i],48,51+i*18,384,17)
				Pixel.txt("ON" if enabled else "OFF",407,55+i*18,Pixel.ink if sel==i else Pixel.gold if enabled else Pixel.muted,1,true)
			row(6,"Toggle all boosts",48,159,384,17)
			row(7,"Jump to any story stage",48,177,384,17)
			row(8,"Reset all boosts",48,195,384,17)
			row(9,"Back to title",48,213,384,17)
			Pixel.txt("SESSION ONLY / NORMAL SEASON & CAMPAIGN UNCHANGED",240,235,Pixel.muted,1,true)
			footer("Enter toggle / choose   Esc back")
		"god_story":
			title("God Mode / Story jump")
			Pixel.txt("PRACTICE ONLY - YOUR SAVED CAMPAIGN IS SAFE",240,40,Pixel.gold,1,true)
			offset=clampi(sel-4,0,9)
			for i in range(offset,offset+10):row(i,god_story_name(i),40,52+(i-offset)*18,400,17)
			footer("Choose opponent or story scene   Esc back")
		"god_entry":
			title("God Mode / Jump point")
			Pixel.txt(god_story_name(god_jump_point),240,53,Pixel.gold,1,true)
			var choices=["Pre-match story","Play match now","Victory scene / realm transition","Loss and retry scene","Back"]
			for i in choices.size():row(i,choices[i],68,82+i*28,344,24)
			Pixel.txt("PRACTICE ONLY - NO SAVE WRITES",240,229,Pixel.muted,1,true)
			footer("Select point then choose your club")
		"guide":
			if help_page==1:
				title("Match rules")
				var tips=[
					"Five skaters + goalie. Change to 3v3 in Options.",
					"Goalie: %s (P1), %s (P2), pad Back."%[OS.get_keycode_string(data.bindings[0][10]),OS.get_keycode_string(data.bindings[1][10])],
					"Touch: use the stick and action buttons. II pauses.",
					"Late hits, boarding and hits from behind risk 20s.",
					"A power-play goal releases one opposing minor.",
					"Turbo + check can challenge. Big hits also build heat.",
					"Press Shoot within 2s to decline for both players.",
					"In a fight: Shoot punches, Pass guards, Deke dodges.",
					"Both serve 30s. The loser is out for the match.",
					"Broken stick? Switch skaters or wait 4s for a spare."
				]
				for i in tips.size():Pixel.txt(tips[i],32,49+19*i,Pixel.cyan if i in [1,5,7] else Pixel.snow)
				footer("Left: controls     Enter or Esc: back")
				Pixel.show_on(self)
				return
			title("How to play")
			Pixel.txt("Action             P1          P2          Gamepad",39,48,Pixel.gold)
			for j in 7:
				var a=j+3
				var p1=move_keys(0) if j==0 else OS.get_keycode_string(int(data.bindings[0][a]))
				var p2=move_keys(1) if j==0 else OS.get_keycode_string(int(data.bindings[1][a]))
				Pixel.box(29,60+j*15,422,14,Pixel.navy)
				Pixel.txt("%-18s %-11s %-11s %s"%[["Move / aim","Shoot","Pass","Body check","Deke","Turbo","Switch"][j],p1.left(10),p2.left(10),["Stick / D-pad","A","X","B","Y","RB","LB"][j]],39,63+j*15,Pixel.snow)
			Pixel.txt("Hold shoot to charge. Aim up or down and release.",39,175,Pixel.cyan)
			Pixel.txt("Hold shoot as a pass arrives for a one-timer.",39,190)
			Pixel.txt("Deke through a check. Release turbo to recover.",39,205)
			Pixel.txt("Three unanswered goals trigger Fever until they score.",39,220,Pixel.gold)
			footer("Esc / Start pause    Enter: match rules    Esc: back")
		"season":
			title("Season")
			Pixel.txt("%d CLUBS   /   %d GAMES EACH   /   %d FINALISTS"%[data.clubs.size(),data.config.season_length,data.config.finals_size],240,66,Pixel.gold,1,true)
			for i in 3:row(i,["Continue season","New season","Back"][i],124,102+24*i,232,22)
			footer("Select up to four clubs for a new season")
		"pick":
			title("God Mode / Club" if god_jump_point>=0 else "Story / Club" if data.mode==InfernalManager.MODE else data.mode+" / "+(["Home","Away"][pending.size()] if data.mode=="Exhibition" else "Clubs"))
			offset=clampi(data.club_order.find(sel)-5,0,maxi(0,data.club_order.size()-11))
			for i in range(offset,mini(data.club_order.size(),offset+11)):
				var id=data.club_order[i]
				row(id,data.clubs[id].name,12,42+18*(i-offset),162)
			var club=data.clubs[sel]
			Pixel.box(204,42,224,190,Color("375875"))
			Pixel.box(205,43,222,188,Color("142e48"))
			Pixel.box(205,43,222,1,Color(club.colors[0]))
			Pixel.box(205,164,222,67,Color("0a1c34"))
			Pixel.box(205,164,222,1,Color("466c87"))
			Pixel.crest(sel,285,46,2)
			Pixel.txt(club.name,317,119,Pixel.snow,2,true)
			Pixel.txt(club.nickname,317,141,Pixel.gold,1,true)
			Pixel.txt(club.area+" Area",317,156,Pixel.muted,1,true)
			for t in 2:
				Pixel.box(246+74*t,165,71,63,Color("1b3650"))
				Pixel.box(246+74*t,165,71,1,Color(club.colors[t]))
				Pixel.sprite("kits",250+74*t,169,32,(sel*2+t)*32,32,32,t==1,2)
			if pending.size()>0:Pixel.txt("Picked "+str(pending.size())+"   "+data.clubs[pending[-1]].name,317,236,Pixel.cyan,1,true)
			footer("Enter pick   R start season   Tab random   Esc back" if data.mode=="Season" else "Left/right Area   A-Z jump   Tab random   Enter pick   Esc back")
		"infernal_start":
			title("The Infernal Cup")
			Pixel.txt("ONE MORTAL CLUB   /   SIXTEEN CHALLENGERS",240,56,Pixel.gold,1,true)
			Pixel.txt("FOUR REALMS   /   WIN TO ADVANCE",240,72,Pixel.muted,1,true)
			for i in 3:row(i,["Continue campaign","New campaign","Back"][i],111,99+i*27,258,24)
			if InfernalManager.checkpoint.is_empty():
				Pixel.txt(InfernalManager.save_error if not InfernalManager.save_error.is_empty() else "Choose any of the 55 local clubs",240,192,Pixel.muted,1,true)
			else:
				Pixel.txt(data.clubs[InfernalManager.club_id()].full_name,240,191,Pixel.snow,1,true)
				Pixel.txt("Campaign complete" if InfernalManager.complete() else "%d / 16 defeated"%InfernalManager.match_index(),240,207,Pixel.gold,1,true)
			footer("Enter select   Esc back")
		"infernal_hub":render_infernal_hub()
		"infernal_story":render_infernal_story()
		"line":
			title("Lineup  /  %dv%d"%[data.config.skaters,data.config.skaters])
			versus(data.sides)
			for i in 4:
				var device=InputManager.source_label(i)
				row(i,"P%d   %-10s   %s"%[i+1,device,["Off","Home","Away"][data.humans[i]+1]],99,99+21*i,282,20)
			row(4,"Difficulty      "+difficulty[data.difficulty],99,183,282,20)
			row(5,"Drop the puck",99,209,282,22)
			footer("Left/right change   Enter select   F1-F4 join in play   Esc back")
		"table":
			title(league.stage)
			if league.champion>=0:
				Pixel.sprite("fx",216,43,144,0,16,16,false,3)
				Pixel.txt(data.clubs[league.champion].full_name,240,97,Pixel.gold,1,true)
			else:
				versus(league.schedule[league.index].slice(0,2))
				Pixel.txt("Fixture %d of %d"%[league.index-league.round_start+1,league.schedule.size()-league.round_start],240,99,Pixel.muted,1,true)
			for i in 3:row(i,["Play fixture" if league.champion<0 else "Finish","Bracket" if league.cup or league.stage!="Season" else "Area standings","Main menu"][i],125,126+i*27,230,24)
			footer("Quick Cup is temporary" if league.cup else "Season autosaved after each match")
		"stand":
			if league.cup or league.stage!="Season":
				title("Bracket")
				for i in range(league.round_start,league.schedule.size()):
					var f=league.schedule[i]
					var s="%d - %d"%[f[2],f[3]] if f[2]>=0 else "VS"
					Pixel.txt("%-22s %-9s %s"%[data.clubs[f[0]].name,s,data.clubs[f[1]].name],54,50+22*(i-league.round_start),Pixel.gold if i==league.index else Pixel.snow)
				footer("Esc back")
			else:
				title(data.areas[area]+" Area")
				var order=league.ranked(data.areas[area])
				Pixel.txt("CLUB                      GP   W   GF   GA   PTS",65,47,Pixel.cyan)
				offset=clampi(sel-5,0,maxi(0,order.size()-11))
				for i in range(offset,mini(order.size(),offset+11)):
					var id=order[i]
					var s=league.table[id]
					row(i,"%02d  %-21s %2d  %2d  %3d  %3d   %3d"%[i+1,data.clubs[id].name,s[1],s[0],s[2],s[3],s[0]*2],34,62+(i-offset)*16,410,16)
				footer("Left/right Area   Up/down scroll   Esc back")
		"options","keys":
			var c=data.config
			var values=[difficulty[data.difficulty],c.period_minutes,c.season_length,c.finals_size,yes(c.reduce_shake),yes(c.reduce_flashing),yes(not data.muted),str(c.menu_music_volume)+"%",str(c.match_music_volume)+"%","Enter",str(c.skaters)+" v "+str(c.skaters),"Enter",""]
			if page=="options":
				title("Options")
				for i in settings.size():row(i,"%-24s %s"%[settings[i],values[i]],86,40+i*15,309,15)
				footer("Left/right adjust   Enter select   Esc back")
			else:
				title("Keyboard "+str(keyset+1))
				for i in InputManager.ACTIONS.size():row(i,"%-20s %s"%[InputManager.ACTIONS[i],OS.get_keycode_string(int(data.bindings[keyset][i]))],90,43+i*18,300,18)
				footer("Press new key or Esc to cancel" if remap else "Left/right keyboard   Enter rebind   Esc back")
		"player_controls":
			title("Player controls")
			Pixel.txt("Assign a keyboard or gamepad to each player.",240,46,Pixel.muted,1,true)
			Pixel.txt("Gamepads are numbered in connection order.",240,58,Pixel.muted,1,true)
			for i in 4:
				row(i,"P%d    %s   >"%[i+1,InputManager.source_label(i)],42,77+i*26,396,24)
			row(4,"Reset default assignments",42,182,396,24)
			row(5,"Back",42,208,396,24)
			footer("Select a player to choose its device")
		"control_source":
			title("Player %d device"%[control_slot+1])
			var choices=InputManager.options_for(control_slot)
			for i in choices.size():
				var source=choices[i]
				var owner=data.control_slots.find(source) if source!="off" else -1
				var tag="   [CURRENT]" if owner==control_slot else ("   [P%d]"%[owner+1] if owner>=0 else "")
				row(i,InputManager.device_label(source)+tag,42,45+i*24,396,22)
			footer("Choose device. Assigned devices swap on selection.")
		"custom":
			title("Custom players")
			offset=clampi(sel-5,0,9)
			for i in range(offset,offset+11):
				var q=data.custom[i]
				row(i,"%02d   "%[i+1]+("Empty" if q.is_empty() else "%-17s #%02d %s   %s"%[q.first_name,q.number,q.position,data.clubs[int(q.team_id)].name]),36,43+(i-offset)*18,408)
			footer("Enter edit   Delete remove   Esc back")
		"name_entry":
			title("Player name")
			Pixel.box(22,43,436,26,Pixel.navy)
			Pixel.txt(editing.first_name+"_",240,52,Pixel.snow,2,true)
			for i in 40:row(i,NAME_KEYS[i],22+(i%10)*44,77+int(i/10)*30,42,28)
			row(40,"DONE",85,201,141,30)
			row(41,"CANCEL",254,201,141,30)
			footer("Choose letters. Done returns to player details.")
		"edit":
			title("Edit player")
			Pixel.crest(int(editing.team_id),208,41,2)
			var existing=not data.custom[slot].is_empty()
			for i in 5:row(i,["Name     "+editing.first_name+("_" if sel==0 else ""),"Number   "+str(int(editing.number)),"Position "+editing.position,"Club     "+data.clubs[int(editing.team_id)].name,"Save player"][i],94,(105 if existing else 115)+i*(23 if existing else 24),292,22)
			if existing:row(5,"Remove player",94,220,292,22)
			footer("Tap name to type   Left/right change   Back cancel" if InputManager.touch_mode else "Type name   Left/right change   Enter next   Esc cancel")
	Pixel.show_on(self)

func yes(v):return "On" if v else "Off"

func move_keys(i):
	var keys=""
	for j in 4:
		var name=OS.get_keycode_string(int(data.bindings[i][j]))
		keys+=name.left(1)
	if keys=="UDLR":return "Arrows"
	if keys=="WSAD":return "WASD"
	return keys

func infernal_buttons():
	var stage=InfernalManager.stage()
	if stage=="complete":return ["Replay ending","Main menu"]
	if stage in ["ready","in_match"]:return ["Play match","Replay introduction","Main menu"]
	if stage=="retry":return ["Retry dialogue","Replay introduction","Main menu"]
	if stage=="post":return ["Victory scene","Main menu"]
	return ["Continue story","Main menu"]

func render_infernal_hub():
	var c=InfernalManager
	title("Infernal Cup / Practice" if c.practice_mode else "The Infernal Cup")
	if c.checkpoint.is_empty():
		Pixel.txt("No active campaign",240,75,Pixel.gold,2,true)
		row(0,"Main menu",135,177,210,22)
		footer("Esc back")
		return
	var cleared=c.match_index()
	var index=mini(cleared,15)
	var opponent=c.opponent(index)
	Pixel.box(30,44,420,84,Color("28516a"))
	Pixel.box(31,45,418,82,Color("10233e"))
	Pixel.crest(c.club_id(),53,52,2)
	Pixel.infernal_crest(index,362,52,2)
	Pixel.txt(("PRACTICE COMPLETE" if c.practice_mode else "CAMPAIGN COMPLETE") if c.complete() else "MATCH %02d / 16"%(index+1),240,50,Pixel.gold,1,true)
	Pixel.txt(data.clubs[c.club_id()].full_name,240,66,Pixel.snow,1,true)
	Pixel.txt(("ENDING" if c.practice_mode else "VICTORIOUS") if c.complete() else "VS",240,82,Pixel.cyan,1,true)
	Pixel.txt(opponent.full_name,240,98,Pixel.gold,1,true)
	Pixel.txt(opponent.area if not c.complete() else ("VIEW THE FINALE" if c.practice_mode else "THE CUP IS YOURS"),240,113,Pixel.muted,1,true)
	if not c.complete():Pixel.txt(opponent.style,240,129,Pixel.muted,1,true)
	for i in 16:
		var x=48+i*24
		var skipped=c.practice_mode and i<c.practice_origin
		var col=Color("7a7899") if skipped else Pixel.gold if i<cleared else (Pixel.cyan if i==cleared else Color("37546d"))
		Pixel.box(x,137,21,9,col)
		Pixel.box(x+1,138,19,7,Color("454463") if skipped else Color("294a5b") if i>=cleared else Color("9b6c37"))
		Pixel.txt(str(i+1),x+10,138,Pixel.snow,1,true)
	var status="%d SKIPPED / %d WON / %d LOSSES"%[c.practice_origin,cleared-c.practice_origin,c.checkpoint.losses-c.practice_loss_origin] if c.practice_mode else "%d / 16 WON   /   %d LOSSES"%[cleared,c.checkpoint.losses]
	Pixel.txt(status,240,151,Pixel.muted,1,true)
	for i in infernal_buttons().size():row(i,infernal_buttons()[i],112,165+i*24,256,21)
	footer(("Practice only - real save unchanged" if c.practice_mode else "No changes to your local league") if c.save_error.is_empty() else c.save_error)

func start_story(queue,replay=false):
	if queue.is_empty():
		go("infernal_hub")
		return
	story_queue=queue.duplicate()
	story_scene_index=0
	story_line_index=0
	story_page_index=0
	story_expected=InfernalManager.stage()
	story_replay=replay
	go("infernal_story")

func dialogue_pages(scene):
	var line=scene.lines[story_line_index]
	var wrapped=InfernalManager.wrap(InfernalManager.substitute(line.text),70)
	var pages=[]
	for i in range(0,wrapped.size(),4):pages.append(wrapped.slice(i,i+4))
	return pages

func advance_story():
	var scene=InfernalManager.story_scene(story_queue[story_scene_index])
	story_page_index+=1
	if story_page_index>=dialogue_pages(scene).size():
		story_page_index=0
		story_line_index+=1
	if story_line_index>=scene.lines.size():
		story_line_index=0
		story_scene_index+=1
	if story_scene_index>=story_queue.size():
		if not story_replay and not InfernalManager.finish_story(story_expected):
			go("infernal_hub")
			hint=InfernalManager.save_error
			return
		# Intro and post beats are followed seamlessly by the next pre-match scene.
		if not story_replay and InfernalManager.stage()=="pre":
			start_story(InfernalManager.scenes_for_stage())
		else:go("infernal_hub")
	dirty=true

func render_infernal_story():
	var id=story_queue[story_scene_index]
	var scene=InfernalManager.story_scene(id)
	var path=scene.art
	var tex="infernal_scene_"+str(path)
	if InfernalManager.load_image(tex,path):Pixel.sprite(tex,0,0)
	else:Pixel.box(0,0,480,270,Pixel.navy)
	# Do not retain dozens of full images in the software renderer; story textures load on demand.
	for key in Pixel.images.keys():
		if str(key).begins_with("infernal_scene_") and key!=tex:Pixel.images.erase(key)
	Pixel.box(0,0,480,22,Color("0a1528"))
	Pixel.box(0,20,480,2,Pixel.gold)
	Pixel.txt(scene.title,12,7,Pixel.gold)
	Pixel.txt("PRACTICE" if InfernalManager.practice_mode else "INFERNAL CUP",468-72,7,Pixel.muted)
	Pixel.box(0,178,480,92,Color("07142c"))
	Pixel.box(0,178,480,2,Pixel.cyan)
	var line=scene.lines[story_line_index]
	Pixel.txt(InfernalManager.substitute(line.speaker),12,187,Pixel.gold)
	var pages=dialogue_pages(scene)
	var rows=pages[story_page_index]
	for i in rows.size():Pixel.txt(rows[i],12,201+i*10,Pixel.snow)
	Pixel.box(0,249,480,21,Color("19334e"))
	Pixel.txt("BACK",31,256,Pixel.muted,1,true)
	Pixel.txt("%d / %d"%[story_line_index+1,scene.lines.size()],240,256,Pixel.muted,1,true)
	Pixel.txt("CONTINUE >",434,256,Pixel.cyan,1,true)
