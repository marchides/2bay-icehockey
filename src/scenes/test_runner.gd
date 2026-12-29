extends Node
const Ice=preload("res://src/scenes/ice.gd")
var errors=0
var checks=0
func verify(ok,msg):
	checks+=1
	if not ok:
		push_error(msg)
		errors+=1
func snap(name):
	if OS.get_environment("BAYS_CAPTURE")!="":
		Pixel.frame.save_png(OS.get_environment("BAYS_CAPTURE")+"/"+name+".png")
func _ready():
	call_deferred("run")
func run():
	seed(411)
	var d=GameData
	d.SAVE_PATH="user://bays_test_v2.json"
	var l=SeasonManager
	verify(d.error=="" and d.clubs.size()==55,"data")
	for club in d.clubs:
		verify(club.full_name==club.name+" "+club.nickname,"club full name matches location and nickname: "+club.name)
	verify(d.clubs[53].full_name=="The Pines Punishers" and d.clubs[53].area=="Frankston" and d.clubs[54].full_name=="Brompton Brave" and d.clubs[54].area=="Casey","new clubs")
	verify(d.club_order[7]==53 and d.club_order[-1]==54 and d.club_order.size()==55,"area ordered club selection")
	for id in [53,54]:
		verify(d.lineup(id,1).size()==6 and d.lineup(id,1)[0].is_goalie,"new club six-player lineup")
	var menu=load("res://src/scenes/main_menu.tscn").instantiate()
	add_child(menu)
	verify(Pixel.images.cover_rivalry.get_size()==Vector2i(480,270) and Pixel.images.cover_logo.get_size()==Vector2i(221,86),"new title artwork is loaded at native pixel dimensions")
	for band in 6:
		verify(menu.title_band_width(0.0,band)==0 and menu.title_band_width(menu.TITLE_ENTRANCE_DURATION,band)==480,"title shutters start closed and finish open")
		var last=0
		for step in 30:
			var width=menu.title_band_width(step/29.0*menu.TITLE_ENTRANCE_DURATION,band)
			verify(width>=last and width<=480,"title shutter is monotonic without flashing")
			last=width
	menu.title_entrance_time=0.0
	menu.render()
	verify(menu.buttons.is_empty(),"title reveal has not drawn menu rows yet")
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=Vector2(40,102)
	menu._input(click)
	verify(menu.page=="pick" and menu.title_entrance_time==menu.TITLE_ENTRANCE_DURATION,"early click skips reveal and activates actual row")
	menu.go("main")
	menu.render()
	verify(menu.buttons.size()==menu.MENU.size() and menu.title_entrance_time==menu.TITLE_ENTRANCE_DURATION,"return to title is immediate and all rows remain available")
	var old_shake=d.config.reduce_shake
	var old_seen=Pixel.title_entrance_seen
	d.config.reduce_shake=true
	Pixel.title_entrance_seen=false
	var reduced_menu=load("res://src/scenes/main_menu.tscn").instantiate()
	add_child(reduced_menu)
	verify(reduced_menu.title_entrance_time==reduced_menu.TITLE_ENTRANCE_DURATION and reduced_menu.buttons.size()==reduced_menu.MENU.size(),"reduce shake skips title entrance")
	reduced_menu.free()
	d.config.reduce_shake=old_shake
	Pixel.title_entrance_seen=old_seen
	menu.go("pick",6)
	menu.handle(KEY_DOWN)
	verify(menu.sel==53,"Pines follows Skye in picker")
	menu.handle(KEY_DOWN)
	verify(menu.sel==7,"next area begins after Pines")
	menu.go("pick",52)
	menu.handle(KEY_DOWN)
	verify(menu.sel==54,"Brompton follows Warneet")
	menu.handle(KEY_DOWN)
	verify(menu.sel==0,"Brompton wraps back to Frankston")
	menu.go("main")
	menu.editing={"first_name":"","number":9,"position":"C","team_id":53,"is_goalie":false}
	menu.open_name_entry()
	for index in [12,14,13,19,24]:
		menu.sel=index
		menu.handle(KEY_ENTER)
	verify(menu.editing.first_name=="MONTY","touch/gamepad name keyboard enters letters")
	menu.sel=39;menu.handle(KEY_ENTER)
	verify(menu.editing.first_name=="MONT","name keyboard backspace")
	menu.sel=41;menu.handle(KEY_ENTER)
	verify(menu.page=="edit" and menu.editing.first_name=="","name keyboard cancel restores previous value")
	menu.open_name_entry()
	for i in 20:
		menu.sel=0;menu.handle(KEY_ENTER)
	verify(menu.editing.first_name.length()==16,"name keyboard respects 16 character limit")
	menu.sel=40;menu.handle(KEY_ENTER)
	verify(menu.page=="edit" and menu.sel==1,"name keyboard Done returns to edit")
	menu.go("main")
	var saved_controls=d.control_slots.duplicate()
	var saved_ports=InputManager.ports.duplicate()
	InputManager.ports=[-1,-1,-1,-1]
	InputManager.reset_sources()
	verify(InputManager.source(0)=="keys1" and InputManager.source(1)=="keys2","old desktop controller defaults")
	InputManager.connect_pad(42,true);InputManager.connect_pad(43,true)
	verify(InputManager.devices==[-1,-1,42,43],"first two pads map to existing P3/P4 defaults")
	menu.go("options",11);menu.handle(KEY_ENTER)
	verify(menu.page=="player_controls","Player Controls reachable in Options")
	menu.handle(KEY_ENTER)
	verify(menu.page=="control_source","device chooser opens")
	menu.sel=InputManager.options_for(0).find("pad1");menu.handle(KEY_ENTER)
	verify(InputManager.source(0)=="pad1" and InputManager.devices[0]==42,"P1 can select the first gamepad")
	verify(InputManager.source(1)=="keys2" and InputManager.source(2)=="keys1","device assignments swap uniquely")
	verify(d.read_json(d.SAVE_PATH).control_slots==d.control_slots,"control preferences persisted")
	var pad_shoot=InputEventJoypadButton.new()
	pad_shoot.device=42;pad_shoot.button_index=JOY_BUTTON_A;pad_shoot.pressed=true
	verify(InputMap.event_is_action(pad_shoot,InputManager.action(0,4)),"P1 gamepad shoot event mapped")
	verify(not InputMap.event_is_action(pad_shoot,InputManager.action(1,4)) and not InputMap.event_is_action(pad_shoot,InputManager.action(3,4)),"gamepad only maps to its assigned slot")
	var old_key=InputEventKey.new()
	old_key.keycode=KEY_SPACE;old_key.pressed=true
	verify(not InputMap.event_is_action(old_key,InputManager.action(0,4)) and InputMap.event_is_action(old_key,InputManager.action(2,4)),"keyboard follows swapped assignment")
	Input.action_press(InputManager.action(2,4))
	InputManager.connect_pad(43,false)
	verify(InputManager.pressed(2,4) and InputManager.devices[0]==42,"unrelated pad removal leaves P1 and keyboard intact")
	Input.action_release(InputManager.action(2,4))
	InputManager.connect_pad(42,false)
	verify(not InputManager.available(0) and InputManager.source(0)=="pad1","disconnected preference survives")
	InputManager.connect_pad(42,true)
	verify(InputManager.available(0) and InputManager.devices[0]==42,"assigned pad reconnects")
	verify(InputManager.validated_slots(["keys1","keys1","off","off"])==InputManager.default_slots(),"duplicate save assignments safely default")
	verify(InputManager.validated_slots(["off","keys2","pad1","pad2"])==InputManager.default_slots(),"invalid P1 off defaults")
	menu.sel=4;menu.handle(KEY_ENTER)
	verify(d.control_slots==InputManager.default_slots(),"reset assignments")
	d.control_slots=saved_controls
	InputManager.ports=saved_ports
	InputManager.sync_devices([0,1,2,3])
	d.save()
	menu.go("main")
	# Music defaults, continuity, four actual tracks, independent controls and ducking.
	verify(AudioManager.music_context=="menu" and AudioManager.current_music_path=="res://audio/menu.mp3","menu track selected")
	verify(AudioManager.music_player.stream is AudioStreamMP3 and AudioManager.music_player.stream.loop,"menu music loops")
	verify(AudioManager.music_player.stream.get_length()>50.0,"attached menu track imported")
	var song=AudioManager.music_player.stream
	AudioManager.enter_menu()
	verify(AudioManager.music_player.stream==song,"menu transition preserves track")
	verify(d.config.menu_music_volume==55 and d.config.match_music_volume==20,"music defaults")
	menu.go("options",7)
	menu.handle(KEY_RIGHT)
	verify(d.config.menu_music_volume==60,"menu music option increases")
	verify(is_equal_approx(AudioManager.music_player.volume_db,linear_to_db(0.6)),"menu music option applied")
	menu.go("options",8)
	menu.handle(KEY_LEFT)
	verify(d.config.match_music_volume==15,"match music independently configurable")
	verify(d.read_json(d.SAVE_PATH).config.match_music_volume==15,"music settings persisted")
	d.config.menu_music_volume=55
	d.config.match_music_volume=20
	AudioManager.enter_match()
	verify(AudioManager.match_tracks.size()==4,"all four match tracks loaded")
	verify(AudioManager.music_context=="match" and AudioManager.current_music_path in AudioManager.match_tracks,"match track selected instead of menu")
	verify(AudioManager.music_player.stream is AudioStreamMP3 and AudioManager.music_player.stream.loop,"match track loops")
	verify(is_equal_approx(AudioManager.music_player.volume_db,linear_to_db(0.2)),"default match gain 20 percent")
	var seen_tracks={}
	var previous_track=AudioManager.current_music_path
	for n in range(64):
		AudioManager.enter_match()
		verify(AudioManager.current_music_path!=previous_track,"match selection avoids immediate repeats")
		verify(AudioManager.music_player.stream is AudioStreamMP3 and AudioManager.music_player.stream.get_length()>120.0,"match stream has actual audio duration")
		seen_tracks[AudioManager.current_music_path]=true
		previous_track=AudioManager.current_music_path
	verify(seen_tracks.size()==4,"all four match tracks selected over repeated games")
	var normal_music_db=AudioManager.music_player.volume_db
	AudioManager.set_match_paused(true)
	verify(AudioManager.music_player.volume_db<normal_music_db-15.0,"paused match music is ducked considerably")
	AudioManager.set_match_paused(false)
	verify(is_equal_approx(AudioManager.music_player.volume_db,normal_music_db),"resume restores music volume")
	var pending_tracks=AudioManager.match_tracks.duplicate()
	AudioManager.match_tracks.assign(["test-a","test-b"])
	AudioManager.last_match_track="test-a"
	verify(AudioManager.choose_match_track()=="test-b","multiple match tracks avoid immediate repeats")
	AudioManager.match_tracks.clear()
	AudioManager.enter_match()
	verify(AudioManager.current_music_path=="" and AudioManager.music_player.stream==null,"empty playlist fails gracefully")
	AudioManager.match_tracks.assign(pending_tracks)
	AudioManager.last_match_track=""
	AudioManager.enter_menu()
	verify(AudioManager.music_context=="menu" and AudioManager.current_music_path=="res://audio/menu.mp3","return to menu restarts menu music")
	menu.go("main")
	snap("cover")
	menu.handle(KEY_ENTER)
	menu.render()
	snap("pick")
	menu.handle(KEY_ENTER)
	menu.handle(KEY_ENTER)
	menu.render()
	snap("line")
	for page in ["options","custom","keys","season","guide"]:
		menu.go(page)
		menu.render()
		snap(page)
	menu.go("main",1)
	menu.handle(KEY_ENTER)
	menu.handle(KEY_DOWN)
	menu.handle(KEY_ENTER)
	menu.handle(KEY_ENTER)
	var start_key=InputEventKey.new()
	start_key.keycode=KEY_R
	start_key.pressed=true
	menu._input(start_key)
	verify(menu.page=="table" and l.managed.size()==1,"start one-club season via keyboard")
	menu.go("custom")
	menu.handle(KEY_ENTER)
	menu.render()
	menu.editing.first_name="Rookie"
	menu.handle(KEY_UP)
	menu.handle(KEY_ENTER)
	verify(d.lineup(27,1)[1].last_name=="Rookie","create")
	d.custom[0]={}
	for n in range(8,23,2):
		d.config.season_length=n
		d.config.finals_size=8 if n==8 else 16
		l.start([27,42,0,23])
		verify(l.schedule.size()==d.clubs.size()*n/2,"schedule")
		var home=Array()
		home.resize(d.clubs.size())
		home.fill(0)
		for f in l.schedule:
			verify(f[0]!=f[1],"self game")
			home[f[0]]+=1
		verify(home.min()==n/2 and home.max()==n/2,"balance")
		if n==14:
			menu.go("table")
			menu.render()
			snap("season-table")
			menu.go("stand")
			menu.render()
			snap("stand")
			var expected=l.index
			d.season=d.read_json(d.SAVE_PATH).season
			verify(l.resume_season() and l.index==expected,"resume")
			var valid=d.season.duplicate(true)
			for bad in [{"winner":76},{"start":-1},{"index":"oops"},{"stage":"Bad"},{"managed":[0,0]},{"table":[]},{"fixtures":[]}]:
				d.season=valid.merged(bad,true)
				verify(not l.resume_season(),"reject damaged save")
			d.season=valid
			verify(l.resume_season(),"restore valid save")
		while l.champion<0:
			l.simulate()
			l.advance()
		for row in l.table:verify(row[1]==n,"games per team")
		var q=l.qualifiers()
		verify(q.size()==d.config.finals_size,"finals size")
		for a in d.areas:verify(l.ranked(a)[0] in q,"leader")
		verify(l.schedule.size()==d.clubs.size()*n/2+d.config.finals_size-1,"bracket")
	verify(l.resume_season() and l.champion>=0,"champion resume")
	# Old 53-club saves retain their original fixture set and ranks.
	var current=d.season.duplicate(true)
	var old_table=[]
	var old_fixtures=[]
	for id in 53:
		old_table.append([0,0,0,0])
		for stride in range(1,5):old_fixtures.append([id,(id+stride)%53,-1,-1])
	d.season={"fixtures":old_fixtures,"table":old_table,"stage":"Season","managed":[0],"index":0,"start":0,"winner":-1,"size":8}
	verify(l.resume_season() and l.ranked().size()==53 and l.ranked("Frankston").size()==7,"legacy season resume preserves clubs")
	while l.champion<0:
		l.simulate()
		l.advance()
	verify(l.schedule.size()==53*4+7 and l.resume_season() and l.champion>=0,"legacy season finishes and resumes")
	d.season=current
	verify(l.resume_season() and l.table.size()==55,"new season restored")
	var saved=d.season.duplicate(true)
	l.start([3],true)
	while l.champion<0:
		l.simulate()
		l.advance()
	verify(l.schedule.size()==15 and d.season==saved,"cup and save isolation")
	menu.go("stand")
	menu.render()
	snap("cup")
	menu.go("options",10)
	menu.handle(KEY_RIGHT)
	verify(d.config.skaters==3 and d.read_json(d.SAVE_PATH).config.skaters==3,"classic setting saved")
	menu.handle(KEY_LEFT)
	verify(d.config.skaters==5,"five skaters restored")
	menu.go("guide")
	menu.handle(KEY_ENTER)
	menu.render()
	snap("help-rules")
	menu.queue_free()
	await check_rules()
	check_camera()
	d.sides=[27,1]
	d.mode="Exhibition"
	d.humans=[0,0,-1,-1]
	var g=load("res://src/scenes/game.tscn").instantiate()
	g.testing=true
	add_child(g)
	var p=g.players[1]
	var q=g.players[2]
	g.phase="live"
	g.view.render(g)
	snap("duo")
	Input.action_press(InputManager.action(0,3))
	g.tick(1.0/60)
	Input.action_release(InputManager.action(0,3))
	verify(p.vel.x>0 and q.vel.x==0,"P2 separate")
	g.puck.carry(p)
	p.aim=-1
	p.charge=.7
	verify(g.aim_y(p)==133,"aim top shelf")
	g.view.render(g)
	snap("charge")
	verify(Pixel.frame.get_pixel(Ice.VIEW-15,133)==Pixel.gold,"offscreen net keeps shot reticle")
	p.charge=0
	g.pass_to(p,q)
	verify(g.puck.receiver==q and q.human==1 and p.human==0,"pass")
	for side in 2:
		var dir=1-2*side
		var line=Ice.LINE+2*Ice.GOAL*side
		var disc=g.Disc.new()
		disc.pos=Vector2(line+dir*3,146)
		disc.vel=Vector2(-dir*510,0)
		verify(disc.step(1.0/60)==1-side,"fast goal")
		disc.pos=Vector2(line+dir*3,161)
		disc.vel=Vector2(-dir*510,0)
		verify(disc.step(1.0/60)==-1 and disc.vel.x*dir>0,"post")
		disc.pos=Vector2(line-dir*20,146)
		disc.vel=Vector2.ZERO
		for i in 30:verify(disc.step(1.0/60)==-1,"no back-door goal")
		verify(absf(disc.pos.y-146)>23,"stuck puck")
	g.paused=true
	var old=g.clock
	g.tick(.1)
	verify(g.clock==old,"pause")
	g.paused=false
	g.replay=294
	g.remember()
	g.goal(0)
	g.tick(g.GOAL_TIME+.05)
	g.view.render(g)
	verify(g.phase=="replay" and g.replay==0,"short replay after long goal")
	g.tick(.01,true)
	g.score=[0,0]
	g.streak=[0,0]
	for i in 4:
		g.phase="live"
		g.goal(0)
		g.goal(0)
		g.tick(.02,true)
	verify(g.score==[4,0] and g.fever==0,"fever")
	g.phase="live"
	g.goal(1)
	verify(g.fever==-1,"reset")
	g.period=4
	g.phase="live"
	g.goal(1)
	g.tick(.02,true)
	verify(g.finished,"sudden death")
	g.queue_free()
	g=load("res://src/scenes/game.tscn").instantiate()
	g.testing=true
	add_child(g)
	g.period=4
	g.phase="live"
	g.clock=.001
	g.tick(.02)
	verify(g.period==5,"shootout entry")
	for i in 8:
		g.phase="live"
		g.attempt(i==6)
		g.tick(.01,true)
	verify(g.finished and g.score==[1,0],"paired shootout")
	g.queue_free()
	d.humans=[-1,-1,-1,-1]
	for j in 3:
		d.sides=[[27,1],[1,41],[43,33]][j]
		g=load("res://src/scenes/game.tscn").instantiate()
		g.testing=true
		add_child(g)
		var frames=0
		while not g.finished and frames<48000:
			g.tick(1.0/60)
			frames+=1
			if frames==185 or frames%2000==0:g.view.render(g)
			if frames==185:snap("match"+str(j))
			if frames%60==0:
				verify(g.puck.pos.is_finite() and g.puck.pos.x>=0 and g.puck.pos.x<=Ice.WIDTH,"puck bounds")
				var on_screen=g.puck.pos.x-g.camera.offset()
				verify(on_screen>=0 and on_screen<Ice.VIEW,"puck stays visible in play")
		g.view.render(g)
		snap("result"+str(j))
		print("BOT ",j," frames ",frames," scores ",g.score," stats ",g.stats," period ",g.period," penalties ",g.rules.penalty_count," bouts ",g.rules.bout_count," broken ",g.rules.breaks)
		verify(g.finished and g.score[0]!=g.score[1],"bot match")
		for t in 2:verify(g.stats[t][2]<=g.stats[1-t][0],"saves bounded by shots")
		g.queue_free()
	check_regional_rinks()
	check_presentation()
	check_controls_and_saves()
	check_god_mode()
	await check_infernal()
	await check_network_codec()
	await check_network_clubs()
	print("CHECKS ",checks," failures ",errors)
	get_tree().quit(1 if errors else 0)

func new_match(size):
	GameData.config.skaters=size
	GameData.mode="Exhibition"
	GameData.sides=[27,1]
	GameData.humans=[0,1,-1,-1]
	var g=load("res://src/scenes/game.tscn").instantiate()
	g.testing=true
	add_child(g)
	g.phase="live"
	return g

func check_camera():
	var g=new_match(5)
	var c=g.camera
	verify(Ice.WIDTH>Ice.VIEW and c.offset()==Ice.NEUTRAL,"face-off starts centred")
	verify(Pixel.frame.get_width()==Ice.VIEW,"screen remains fixed")
	for arena in GameData.RINK_NAMES.size():
		verify(Pixel.images["arena"+str(arena)].get_width()==Ice.WIDTH,"arena covers both ends")
	verify(Pixel.images.kits.get_size()==Vector2i(20*32,GameData.clubs.size()*64),"all skater and keeper poses")
	var palettes=[]
	for team in GameData.clubs:
		verify(team.colors.size()==3 and not team.colors in palettes,"distinct three-colour palette")
		palettes.append(team.colors)
	c.follow(Ice.MID-12,.5)
	verify(c.offset()==Ice.NEUTRAL,"stickhandling in centre does not shake camera")
	g.view.render(g)
	verify(g.view.markers.is_empty(),"no markers for CPU goalies outside frame")
	var users=[g.players[1],g.players[2],g.players[7],g.players[8]]
	for i in users.size():
		users[i].human=i
		users[i].pos=Vector2(55+i*20,121+i*3)
	g.puck.pos=Vector2(Ice.WIDTH-78,152)
	c.follow(g.puck.pos.x,1.0/60)
	verify(c.offset()>Ice.NEUTRAL and c.offset()<Ice.END,"camera eases to the right")
	for i in 90:c.follow(g.puck.pos.x,1.0/60)
	g.view.render(g)
	verify(g.view.crop_x==Ice.END and g.view.markers.size()==4,"four human markers")
	for m in g.view.markers:verify(m.side==-1,"left pointers")
	snap("left-markers")
	g.remember()
	g.paused=true
	g.tick(.5)
	verify(c.offset()==Ice.END,"pause locks camera")
	g.paused=false
	for p in users:p.pos.x=Ice.WIDTH-p.pos.x
	g.puck.pos=Vector2(80,150)
	c.follow(g.puck.pos.x,1.0/60)
	verify(g.puck.pos.x-c.offset()>=32,"fast change of end keeps puck in frame")
	for i in 90:c.follow(g.puck.pos.x,1.0/60)
	g.view.render(g)
	verify(g.view.crop_x==0 and g.view.markers.size()==4,"camera stops at left boards")
	for m in g.view.markers:verify(m.side==1,"right pointers")
	snap("right-markers")
	g.remember()
	g.phase="replay"
	g.view.render(g)
	verify(g.view.crop_x==Ice.END and g.view.markers.size()==4 and g.view.markers[0].side==-1,"replay uses recorded camera and humans")
	g.replay=1
	g.view.render(g)
	verify(g.view.crop_x==0 and g.view.markers.size()==4 and g.view.markers[0].side==1,"replay switches ends")
	g.faceoff()
	g.view.render(g)
	verify(g.view.markers.is_empty() and g.view.crop_x==Ice.NEUTRAL,"face-off clears old markers")
	for t in 2:
		g.turn=t
		g.start_attempt()
		verify(c.offset()==Ice.END*(1-t),"shootout frames target goal")
	g.queue_free()

func touch(g,index,point,down):
	var event=InputEventScreenTouch.new()
	event.index=index
	event.position=point
	event.pressed=down
	g.pad.handle(g,event)

func roster_check(g):
	for t in 2:
		var seen=[]
		for p in g.players:
			if p.team!=t:continue
			verify(not p.data.id in seen,"distinct skaters on each side")
			seen.append(p.data.id)
			verify(not g.rules.banned(t,p.data),"nobody injured or in box on rink")
		verify(seen.size()==g.rules.count(t)+int(not g.rules.pulled[t]),"strength agrees with roster")

func check_rules():
	var g=new_match(5)
	var r=g.rules
	verify(g.players.size()==12 and r.count(0)==5 and r.count(1)==5,"five skaters plus two keepers")
	roster_check(g)
	g.view.render(g)
	snap("five")
	var p=g.players[1]
	g.puck.carry(p)
	r.toggle_goalie(g,0)
	verify(g.keeper_for(0)==null and r.count(0)==6 and g.players.size()==12,"sixth attacker replaces keeper")
	roster_check(g)
	g.view.render(g)
	snap("empty")
	var sixth=g.players.back()
	g.puck.carry(sixth)
	r.toggle_goalie(g,0)
	verify(g.keeper_for(0)!=null and sixth in g.players and g.puck.owner==sixth,"goalie return preserves carrier")
	roster_check(g)
	r.toggle_goalie(g,0)
	g.puck.owner=null
	g.puck.pos=Vector2(44,146)
	g.puck.vel=Vector2(-300,0)
	g.tick(1.0/60)
	verify(g.score==[0,1] and g.phase=="goal","empty net goal scores for opponent")
	g.tick(.01,true)
	verify(g.keeper_for(0)!=null and not r.pulled[0],"goalie reset after goal")
	g.phase="live"
	p=g.players[1]
	g.puck.carry(p)
	r.break_stick(g,p)
	verify(p.broken>0 and g.puck.owner==null,"broken stick dislodges puck")
	g.puck.pos=p.pos
	g.puck.lock=0
	g.collect()
	verify(g.puck.owner!=p,"broken stick prevents pickup")
	g.view.render(g)
	snap("stick")
	p.tick(4.1)
	g.collect()
	verify(g.puck.owner==p,"stick restored")
	g.puck= g.Disc.new()
	var q=g.players[7]
	p.pos=Vector2(130,100)
	q.pos=Vector2(145,100)
	p.face=Vector2.RIGHT
	g.check(p)
	verify(g.phase=="penalty" and r.box[0][0].reason=="INTERFERENCE","referee calls off-puck contact")
	g.view.render(g)
	snap("minor")
	g.tick(2.2)
	verify(r.advantage(1)==1 and g.players.size()==11,"minor starts power play")
	roster_check(g)
	g.view.render(g)
	snap("power")
	g.paused=true
	g.tick(4)
	g.paused=false
	verify(r.box[0][0].time==r.MINOR,"box clock stops on pause")
	g.phase="live"
	g.goal(0)
	g.tick(0,true)
	verify(r.box[0].size()==1,"shorthanded goal leaves minor in effect")
	g.phase="live"
	g.goal(1)
	g.tick(0,true)
	verify(r.box[0].is_empty() and g.players.size()==12 and r.power_goals==[0,1],"power play goal releases minor")
	g.phase="live"
	r.penalty(g,g.players[1],"BOARDING")
	g.tick(3)
	g.phase="live"
	r.penalty(g,g.players[1],"INTERFERENCE")
	g.tick(3)
	verify(r.count(0)==3 and not r.capacity(0),"double minor strength floor")
	roster_check(g)
	g.period=2
	g.begin_period()
	verify(r.count(0)==3 and g.players.size()==10,"penalties carry across periods")
	r.tick_live(g,r.MINOR)
	roster_check(g)
	verify(g.players.size()==12,"both penalties expire")
	g.queue_free()
	for opt in [0,1]:
		g=new_match(5)
		r=g.rules
		p=g.players[1]
		q=g.players[7]
		p.pos=Vector2(Ice.MID-20,146)
		q.pos=Vector2(Ice.MID-4,146)
		g.puck.carry(q)
		q.face=Vector2.LEFT
		g.check(p,true)
		verify(g.phase=="offer" and r.controls==[0,1],"turbo check offers a fight")
		g.view.render(g)
		snap("offer")
		var clock_before=g.clock
		g.tick(1.8)
		Input.action_press(InputManager.action(opt,4))
		g.tick(.02)
		Input.action_release(InputManager.action(opt,4))
		verify(g.phase=="declined" and g.clock==clock_before,"either skater can decline")
		g.tick(1)
		verify(g.phase=="drop" and r.penalty_count==[0,0] and r.injured==[[],[]],"declining clean challenge has no penalty")
		g.queue_free()
	# Run beyond the input edge in a second physics frame in the test scene.
	await get_tree().physics_frame
	await get_tree().physics_frame
	g=new_match(5)
	r=g.rules
	p=g.players[1]
	q=g.players[7]
	r.offer(g,p,q)
	g.tick(2.1)
	verify(g.phase=="fight" and r.bout_count==1,"no opt out starts bout")
	g.tick(.4)
	var original_touch_mode=InputManager.touch_mode
	var original_slots=GameData.control_slots.duplicate()
	InputManager.touch_mode=true
	InputManager.set_source(0,"touch")
	InputManager.touch_taps[4]=true
	g.tick(.01)
	InputManager.clear_touch()
	verify(r.health[1]<100 and r.health[0]==100,"punch deals damage")
	g.view.render(g)
	snap("fight")
	g.tick(.4)
	InputManager.touch_down[5]=true
	g.tick(.016)
	verify(r.guarding[0],"guard works")
	InputManager.clear_touch()
	InputManager.touch_taps[7]=true
	g.tick(.016)
	verify(r.dodge[0]>0,"dodge works")
	InputManager.clear_touch()
	g.tick(8.1)
	verify(g.phase=="verdict" and r.loser==1 and r.penalty_count==[1,1],"fight completion penalises both")
	verify(r.injured[1]==[q.data.id] and r.injured[0].is_empty(),"loser alone injured")
	g.view.render(g)
	snap("verdict")
	g.tick(3)
	verify(r.count(0)==4 and r.count(1)==4 and r.advantage(0)==0,"coincidental fighting penalties")
	roster_check(g)
	g.phase="live"
	r.penalty(g,g.players[1],"BOARDING")
	g.tick(3)
	g.phase="live"
	g.goal(1)
	g.tick(0,true)
	verify(r.box[0].size()==1 and not r.box[0][0].minor and r.box[1].size()==1,"power play only releases minor")
	r.tick_live(g,r.MAJOR+.1)
	verify(g.players.size()==12 and r.box==[[],[]],"full strength after fight")
	roster_check(g)
	g.period=3
	g.begin_period()
	roster_check(g)
	g.phase="live"
	r.toggle_goalie(g,1)
	roster_check(g)
	g.start_attempt()
	verify(g.keeper_for(1)!=null and not r.toggle_goalie(g,1),"shootout forces goalie")
	for j in 6:
		g.turn=j*2+1
		g.start_attempt()
		verify(g.players[0].data.id!=q.data.id,"injury also excludes shootout")
	g.queue_free()
	g=new_match(3)
	r=g.rules
	verify(g.players.size()==8 and r.size==3,"classic 3v3 available")
	r.penalty(g,g.players[1],"BOARDING")
	g.tick(3)
	verify(g.players.size()==7 and not r.capacity(0),"classic penalty kill")
	roster_check(g)
	g.queue_free()
	g=new_match(5)
	var pad=g.pad
	pad.layout(g.get_viewport_rect().size)
	touch(g,1,pad.stick+Vector2(30,0),true)
	touch(g,2,pad.keys[4][0],true)
	verify(InputManager.move(0).x>0 and InputManager.pressed(0,4) and InputManager.tap(0,4),"simultaneous touch move and shoot")
	touch(g,2,pad.keys[4][0],false)
	verify(InputManager.move(0).x>0 and not InputManager.pressed(0,4),"independent finger release")
	touch(g,1,pad.stick,false)
	verify(InputManager.move(0)==Vector2.ZERO,"stick release recentres")
	touch(g,0,pad.keys[11][0],true)
	verify(g.rules.pulled[0],"touch goalie pull")
	touch(g,0,pad.keys[11][0],true)
	verify(not g.rules.pulled[0],"touch goalie return")
	pad.clear()
	g.rules.offer(g,g.players[1],g.players[6])
	touch(g,0,pad.keys[4][0],true)
	g.tick(.02)
	verify(g.phase=="declined","touch opt out")
	pad.clear()
	g.queue_free()
	InputManager.touch_mode=original_touch_mode
	GameData.control_slots=original_slots
	InputManager.sync_devices([0,1,2,3])

func clear_infernal_scenes():
	var c=InfernalManager
	var count=0
	while c.stage() in ["intro","pre","post","retry"] and count<5:
		var stage=c.stage()
		var queue=c.scenes_for_stage()
		verify(not queue.is_empty(),"campaign stage has story: "+stage)
		for id in queue:
			var scene=c.story_scene(id)
			verify(not scene.lines.is_empty() and ResourceLoader.exists(scene.art),"campaign scene asset available: "+id)
		verify(c.finish_story(stage),"campaign stage advances after story")
		count+=1
	verify(count<5,"story sequence terminates")

func check_god_mode():
	var d=GameData
	var c=InfernalManager
	var old_mode=d.mode
	var old_sides=d.sides.duplicate()
	var old_humans=d.humans.duplicate()
	var old_path=c.save_path
	var old_checkpoint=c.checkpoint.duplicate(true)
	var old_error=c.save_error
	var old_active=[c.active_match,c.active_club,c.active_token]
	var real_save_hash=FileAccess.get_sha256(d.SAVE_PATH)
	c.save_path="user://bays_god_practice_test.json"
	c.reload_checkpoint()
	verify(c.start(27),"create synthetic normal campaign before God Mode")
	var saved_hash=FileAccess.get_sha256(c.save_path)
	var saved_checkpoint=c.checkpoint.duplicate(true)
	d.mode="Exhibition"
	d.sides=[1,24]
	d.humans=[0,-1,-1,-1]
	d.god_set_all(false)
	var original=d.rosters[1].duplicate(true)
	var base=d.match_lineup(0,1).duplicate(true)
	var other=d.match_lineup(1,1).duplicate(true)
	# Each switch works in isolation; the unaffected roster remains exact.
	for key in d.GOD_BUFFS:
		d.god_set_all(false)
		d.god_buffs[key]=true
		var team=d.match_lineup(0,1)
		var skater=team[1]
		var expected_flags={"speed":"god_speed","shot":"god_shot","skill":"god_skill","checking":"god_checking","goalie":"god_goalie","stamina":"god_stamina"}
		for flag_key in d.GOD_BUFFS:
			var row=team[0] if flag_key=="goalie" else skater
			verify(bool(row.get(expected_flags[flag_key],false))==(key==flag_key),"God buffs independently applied: "+key+" / "+flag_key)
		verify(d.rosters[1]==original and d.match_lineup(1,1)==other,"isolated boosts preserve base and opponent roster")
	d.god_set_all(true)
	var boosted=d.match_lineup(0,1)
	verify(boosted[0].stats.reflexes==99 and boosted[0].stats.positioning==99 and boosted[0].god_goalie,"boosted goalie")
	verify(boosted[1].stats=={"speed":99,"shot":99,"passing":99,"checking":99,"puck_control":99},"all five skater stats are 99")
	var skater_script=load("res://src/scenes/player.gd")
	var a=skater_script.new()
	var b=skater_script.new()
	a.reset(0,1,boosted[1])
	b.reset(0,1,base[1])
	a.stamina=.01
	b.stamina=.01
	a.skate(Vector2.RIGHT,.1,true,false)
	b.skate(Vector2.RIGHT,.1,true,false)
	verify(a.stamina==1.0 and b.stamina<.02,"endless stamina measured on actual skate")
	a.vel=Vector2.ZERO;b.vel=Vector2.ZERO
	for i in 40:
		a.skate(Vector2.RIGHT,1.0/60.0,true,false)
		b.skate(Vector2.RIGHT,1.0/60.0,false,false)
	verify(a.vel.length()>b.vel.length(),"boosted team reaches higher sustained skating speed")
	var game=load("res://src/scenes/game.gd").new()
	game.testing=true
	game.rules.setup()
	verify(game.rules.squads[0][6].stats.speed==99 and game.rules.squads[0][6].god_stamina,"reserve inherits selected boosts")
	a.reset(0,1,boosted[1]);b.reset(0,1,base[1]);a.human=0;b.human=0
	game.puck.carry(a);game.shoot(a,.5)
	var shot_speed=game.puck.vel.length()
	game.puck.carry(b);game.shoot(b,.5)
	verify(shot_speed>game.puck.vel.length()*1.18,"actual boosted shot is faster than the ordinary shot")
	game.free()
	d.humans=[1,-1,-1,-1]
	verify(d.match_lineup(0,1)==base and d.match_lineup(1,1)[1].god_speed,"P1 away receives boosts only on its team")
	d.humans=[0,-1,-1,-1]
	for ordinary in ["Season","Quick Cup",InfernalManager.MODE]:
		d.mode=ordinary
		verify(not d.god_team(0) and d.match_lineup(0,1)==base,"ordinary competitive progress unaffected")
	d.mode="Exhibition"
	var menu=load("res://src/scenes/main_menu.tscn").instantiate()
	add_child(menu)
	var k=InputEventKey.new()
	k.keycode=KEY_G;k.pressed=true
	menu._input(k)
	verify(menu.page=="god","G on title opens hidden menu")
	menu.sel=8;menu.handle(KEY_ENTER)
	verify(not d.god_active(),"menu reset clears boosts")
	menu.sel=6;menu.handle(KEY_ENTER)
	verify(d.god_all_enabled(),"menu all boosts")
	menu.sel=7;menu.handle(KEY_ENTER)
	menu.sel=16;menu.handle(KEY_ENTER)
	verify(menu.page=="god_entry","select any story opponent")
	menu.sel=1;menu.handle(KEY_ENTER)
	verify(menu.page=="pick","choose club for story practice")
	menu.sel=53;menu.handle(KEY_ENTER)
	verify(menu.page=="infernal_hub" and c.practice_mode and c.club_id()==53 and c.match_index()==15 and c.stage()=="ready","jump directly to the final opponent")
	verify(c.practice_origin==15 and c.practice_loss_origin==0,"skipped opponents counted separately from practice victories")
	verify(c.begin_match() and d.match_lineup(0,1)[1].god_speed and not d.match_lineup(1,1)[1].get("god_speed",false),"practice match only buffs local chosen club")
	var token=c.active_token
	verify(c.result(4,1,token) and c.stage()=="post" and c.match_index()==16,"practice final victory advances in memory")
	verify(not c.result(4,1,token),"duplicate practice result rejected")
	verify(c.finish_story("post") and c.complete(),"practice final ending is viewable")
	menu.handle(KEY_ESCAPE)
	verify(menu.page=="main" and not c.practice_mode and c.checkpoint==saved_checkpoint,"leaving practice restores real checkpoint")
	menu.free()
	for point in range(1,17):
		for entry in ["pre","ready","post","retry"]:
			verify(c.start_practice(27,point,entry) and c.stage()==entry and c.match_index()==point-1+int(entry=="post"),"all campaign points selectable")
			verify(c.valid_save(c.checkpoint),"practice keeps existing checkpoint invariants")
			if entry!="ready":verify(not c.scenes_for_stage().is_empty(),"jump has authored scene")
			verify(FileAccess.get_sha256(c.save_path)==saved_hash,"practice never writes original checkpoint")
	verify(c.start_practice(27,0,"pre") and c.stage()=="intro","opening jump")
	verify(c.start_practice(27,17,"pre") and c.complete(),"ending jump")
	verify(not c.start_practice(27,18,"pre") and c.opponent(16).is_empty(),"secret alien team remains locked")
	c.end_practice()
	verify(c.checkpoint==saved_checkpoint and FileAccess.get_sha256(c.save_path)==saved_hash,"real campaign bytes unchanged")
	verify(FileAccess.get_sha256(d.SAVE_PATH)==real_save_hash,"regular league and settings save unchanged")
	c.save_path=old_path
	c.checkpoint=old_checkpoint
	c.save_error=old_error
	c.active_match=old_active[0];c.active_club=old_active[1];c.active_token=old_active[2]
	d.mode=old_mode;d.sides=old_sides;d.humans=old_humans
	d.god_set_all(false)

func check_infernal():
	var c=InfernalManager
	var d=GameData
	# Never touch the real user checkpoint. Existing test_runner itself uses separate local league data.
	c.save_path="user://bays_infernal_test_v1.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(c.save_path))
	c.reload_checkpoint()
	verify(c.ready_to_play(),"campaign art and story loaded")
	if not c.ready_to_play():return
	var local_ids=d.clubs.map(func(club):return club.id)
	var original_season=d.season.duplicate(true)
	var original_custom=d.custom.duplicate(true)
	var regular_save=FileAccess.get_sha256(d.SAVE_PATH)
	verify(local_ids.size()==55 and d.club_order.size()==55,"campaign not appended to local club index")
	verify(c.art.teams.size()==17 and c.opponent(16).is_empty() and c.roster(16,1).is_empty(),"secret Alien Abductors locked")
	# Every local club, including both additions, can create a valid campaign.
	for id in 55:
		verify(c.start(id) and c.club_id()==id and c.stage()=="intro","any local club enters campaign")
	verify(c.start(53),"Pines campaign")
	var pines_intro=JSON.stringify(c.story_scene("3").lines)
	verify("penalty box" in pines_intro and "extension" in pines_intro,"Pines dialogue appears only for chosen club")
	verify("The Pines Punishers" in c.substitute("{CLUB_NAME}"),"chosen club token resolves")
	verify(c.start(54),"Brompton campaign")
	verify("extension" not in JSON.stringify(c.story_scene("3").lines),"Pines dialogue absent for Brompton")
	verify(c.start(53),"restore Pines test campaign")
	var menu=load("res://src/scenes/main_menu.tscn").instantiate()
	add_child(menu)
	menu.go("infernal_start")
	menu.render()
	snap("infernal-start")
	menu.handle(KEY_ENTER)
	verify(menu.page=="infernal_hub","resume menu with existing campaign")
	menu.handle(KEY_ENTER)
	verify(menu.page=="infernal_story","opening scene accessible")
	menu.render()
	snap("infernal-opening")
	var taps=0
	while menu.page=="infernal_story" and taps<200:
		menu.handle(KEY_ENTER)
		taps+=1
	verify(menu.page=="infernal_hub" and c.stage()=="ready" and taps<200,"opening and first pregame advance through every line")
	menu.render()
	snap("infernal-match1")
	menu.queue_free()
	# Join through the actual key-event handler, including over-capacity controllers.
	verify(c.begin_match(),"controller regression fixture starts")
	var device_fixture=InputManager.devices.duplicate()
	InputManager.devices=[-1,-1,12,13]
	var joining=load("res://src/scenes/game.tscn").instantiate()
	joining.testing=true
	add_child(joining)
	joining.phase="live"
	for key in [KEY_F2,KEY_F3,KEY_F4]:
		var e=InputEventKey.new()
		e.keycode=key
		e.pressed=true
		joining.testing=false
		joining._input(e)
		joining.testing=true
		verify(d.humans==[0,0,-1,-1],"campaign never assigns a human to fantasy opposition")
	for key in [KEY_F2,KEY_F3]:
		var e=InputEventKey.new()
		e.keycode=key
		e.pressed=true
		joining.testing=false
		joining._input(e)
		joining.testing=true
	verify(d.humans==[0,-1,0,-1],"third slot can join when home vacancy opens")
	joining.queue_free()
	InputManager.devices=device_fixture
	await get_tree().process_frame
	verify(c.start(53),"fresh test campaign after controller fixture")
	clear_infernal_scenes()
	# Real 60 Hz bot-v-bot matches of the existing game, not injected scores.
	# Use deterministic seeds, one-minute periods, and full hockey rule loop;
	# after each start, force the test controller lineup to CPU so the runner can
	# execute at high speed. Outcomes must advance/stay via Game.finish().
	d.config.period_minutes=1
	d.config.skaters=5
	d.difficulty=0
	var saw_win=false
	var saw_loss=false
	for trial in 8:
		if saw_win and saw_loss:break
		if c.match_index()!=0:
			verify(c.start(53),"reset isolated campaign for second outcome")
			clear_infernal_scenes()
		if c.stage() in ["retry","pre","intro","post"]:clear_infernal_scenes()
		verify(c.begin_match(),"start Goblin fixture through real checkpoint")
		var token=c.active_token
		d.humans=[-1,-1,-1,-1]
		seed([100,131,162,193,224,255,286,317][trial])
		var g=load("res://src/scenes/game.tscn").instantiate()
		g.testing=true
		add_child(g)
		verify(g.arena==0 and d.match_club(1).full_name=="Goblin Geargrinders" and g.players.size()==12,"Goblin lineup and arena")
		verify(g.players[6].data.last_name=="Cog" and g.players[6].data.is_goalie,"fantasy goalie distinct")
		g.view.render(g)
		snap("infernal-goblins")
		var frames=0
		while not g.finished and frames<48000:
			g.tick(1.0/60)
			frames+=1
		verify(g.finished and g.score[0]!=g.score[1],"Goblin full hockey match concludes")
		var score=g.score.duplicate()
		print("INFERNAL FULL BOT MATCH trial=",trial," frames=",frames," score=",score," stage=",c.stage())
		if g.finished:
			var won=score[0]>score[1]
			saw_win=saw_win or won
			saw_loss=saw_loss or not won
			verify(c.stage()==("post" if won else "retry") and c.match_index()==int(won),"real game result applies once")
			verify(not c.result(score[0],score[1],token),"duplicate result rejected")
			verify(not c.result(score[0],score[1],"wrong-token"),"stale fixture rejected")
			var expected=c.checkpoint.duplicate(true)
			c.checkpoint={}
			c.reload_checkpoint()
			verify(c.checkpoint==expected,"persisted campaign resumes at actual result")
			g.view.render(g)
			snap("infernal-goblins-"+("won" if won else "lost"))
			clear_infernal_scenes()
			verify(c.stage()=="ready","result scene returns to playable campaign")
		g.queue_free()
		await get_tree().process_frame
	verify(saw_win and saw_loss,"full hockey simulations produced both a loss and a win")
	verify(c.match_index()==1 and c.opponent(1).full_name=="Orc Iron Outlaws" and c.checkpoint.losses==1,"real loss and retry win advances same campaign to Orcs")
	# Every ladder fixture uses a campaign-only descriptor and the original real
	# game result endpoint. Later score outcomes are controlled test fixtures,
	# not claimed as completed human/CPU matches.
	verify(c.start(53),"start complete ladder fixture")
	clear_infernal_scenes()
	for i in 16:
		verify(c.match_index()==i and c.begin_match(),"next fixed opponent")
		var old_token=c.active_token
		var g=load("res://src/scenes/game.tscn").instantiate()
		g.testing=true
		add_child(g)
		verify(g.arena==int(i/4) and d.match_club(1).id==i,"fixed realm and opponent")
		verify(d.match_lineup(1,1).size()==6 and d.match_lineup(1,1)[0].is_goalie,"fantasy roster and goalie")
		verify(d.match_lineup(1,1)[1].id!=d.match_lineup(0,1)[1].id,"opponent independent roster IDs")
		if i%4==0:
			g.view.render(g)
			snap("infernal-realm-"+str(i/4))
		if i==0:
			g.phase="live"
			g.rules.offer(g,g.players[1],g.players[7])
			g.timer=0
			g.rules.offer_tick(g)
			g.view.render(g)
			snap("infernal-fight")
		g.start_attempt()
		verify(g.keeper_for(1).data.is_goalie and g.keeper_for(1).team==1,"campaign shootout uses fantasy goalie")
		if i==0:
			g.score=[0,1]
			g.finish()
			verify(c.match_index()==0 and c.stage()=="retry","loss retains first opponent")
			clear_infernal_scenes()
			g.queue_free()
			await get_tree().process_frame
			verify(c.begin_match() and c.active_token!=old_token,"retry creates a fresh attempt identity")
			verify(not c.result(3,0,old_token),"old loss token cannot advance")
			g=load("res://src/scenes/game.tscn").instantiate()
			g.testing=true
			add_child(g)
		g.score=[3,1]
		g.finish()
		verify(c.match_index()==i+1 and c.stage()=="post","single win advances exactly one fixture")
		var after=c.checkpoint.duplicate(true)
		g.finish()
		verify(c.checkpoint==after,"repeat finish harmless")
		verify(d.match_club(1).id==i,"result still shows played opponent")
		clear_infernal_scenes()
		g.queue_free()
		await get_tree().process_frame
	verify(c.complete() and c.match_index()==16 and not c.begin_match(),"campaign finale; no secret unlock")
	c.reload_checkpoint()
	verify(c.complete(),"completed campaign persists")
	verify(not c.valid_save(c.checkpoint.merged({"next_match":17},true)),"reject out-of-range checkpoint")
	verify(not c.valid_save(c.checkpoint.merged({"version":99},true)),"reject incompatible save version")
	verify(not c.valid_save(c.checkpoint.merged({"club_id":55},true)),"reject non-local hero")
	verify(not c.valid_save(c.checkpoint.merged({"stage":"post","next_match":16,"attempt":1,"losses":0},true)),"reject impossible campaign wins")
	verify(not c.valid_save(c.checkpoint.merged({"stage":"in_match","next_match":3,"attempt":4,"losses":1},true)),"active match requires unrecorded attempt")
	verify(not c.valid_save(c.checkpoint.merged({"stage":"retry","next_match":3,"attempt":4,"losses":0},true)),"retry requires loss")
	verify(d.season==original_season and d.custom==original_custom and FileAccess.get_sha256(d.SAVE_PATH)==regular_save,"campaign never writes regular save")
	verify(d.clubs.map(func(club):return club.id)==local_ids and d.club_order.size()==55,"campaign preserves all local data")
	# Regular game cannot modify the independent checkpoint.
	var campaign_hash=FileAccess.get_sha256(c.save_path)
	d.mode="Exhibition"
	d.sides=[27,1]
	d.humans=[-1,-1,-1,-1]
	var regular=load("res://src/scenes/game.tscn").instantiate()
	regular.testing=true
	add_child(regular)
	InputManager.touch_down[4]=true
	InputManager.touch_taps[4]=true
	InputManager.touch_vector=Vector2.RIGHT
	regular.pad.fingers[1]=4
	regular.testing=false
	regular._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	regular.testing=true
	verify(regular.paused and InputManager.touch_down.is_empty() and InputManager.touch_taps.is_empty() and InputManager.touch_vector==Vector2.ZERO and regular.pad.fingers.is_empty(),"focus loss clears held touch")
	regular.paused=false
	var disconnected_device_fixture=InputManager.devices.duplicate()
	Input.action_press(InputManager.action(0,4))
	InputManager.devices=[-1,-1,99,-1]
	InputManager.connect_pad(99,false)
	verify(InputManager.pressed(0,4),"unrelated pad disconnect keeps keyboard shoot held")
	Input.action_release(InputManager.action(0,4))
	InputManager.devices=disconnected_device_fixture
	regular.score=[1,0]
	regular.finish()
	verify(FileAccess.get_sha256(c.save_path)==campaign_hash and d.match_club(1).full_name==d.clubs[1].full_name,"regular mode leaves campaign save untouched")
	regular.queue_free()
	c.active_match=-1
	c.active_club=-1
	c.active_token=""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(c.save_path))

func check_regional_rinks():
	var d=GameData
	var original_sides=d.sides.duplicate()
	var original_humans=d.humans.duplicate()
	var original_mode=d.mode
	var totals=[0,0,0,0]
	for club in d.clubs:
		var rink=d.home_rink(int(club.id))
		verify(rink>=0 and rink<4,"all clubs resolve to a regional home rink")
		totals[rink]+=1
		if club.area=="Frankston":verify(rink==0,"Frankston's eight clubs share its rink")
		elif club.area=="Casey":verify(rink==2,"Casey's clubs share Cranbourne Rink")
		else:verify(rink in [1,3],"Peninsula clubs have their own two rinks")
	verify(totals==[8,24,12,11],"regional rink distribution")
	verify(d.home_rink(-1)==0 and d.home_rink(55)==0,"invalid rink lookup stays in bounds")
	verify(Pixel.images.fans.get_size()==Vector2i(Ice.WIDTH,4*96),"four independent animated crowd banks")
	var prior=[]
	for i in 4:
		var image=Pixel.images["arena"+str(i)]
		verify(image.get_size()==Vector2i(Ice.WIDTH,270),"every regional rink shares match geometry")
		verify(not image.get_data() in prior,"regional arena art is distinct")
		prior.append(image.get_data())
		d.mode="Exhibition"
		d.sides=[[1,24],[24,43],[43,37],[37,1]][i]
		d.humans=[-1,-1,-1,-1]
		var g=load("res://src/scenes/game.tscn").instantiate()
		g.testing=true
		add_child(g)
		verify(g.arena==i,"home club selects the expected venue "+d.RINK_NAMES[i])
		g.phase="live"
		g.view.render(g)
		snap("regional-rink-"+str(i))
		g.free()
	d.sides=original_sides
	d.humans=original_humans
	d.mode=original_mode


func check_network_codec():
	var d=GameData
	var original_save=FileAccess.get_sha256(d.SAVE_PATH)
	var source=new_match(5)
	var mirror=new_match(5)
	var codec=source.net_codec
	var raw=JSON.stringify(codec.encode(source))
	verify(raw.length()<65536 and codec.apply(mirror,JSON.parse_string(raw)),"network snapshot round trip")
	var normal_arena=source.arena
	for venue in 4:
		source.arena=venue
		verify(codec.apply(mirror,JSON.parse_string(JSON.stringify(codec.encode(source)))) and mirror.arena==venue,"network regional rink "+str(venue))
		mirror.view.render(mirror)
	source.arena=4
	verify(not codec.apply(mirror,JSON.parse_string(JSON.stringify(codec.encode(source)))) and mirror.arena==3,"invalid network rink rejected")
	source.arena=normal_arena
	# God Mode is single-device practice only; keep the user's toggles but do not apply network buffs.
	var boosts=d.god_buffs.duplicate()
	d.god_set_all(true)
	NetMatch.playing=true
	verify(not d.god_team(0) and not d.god_team(1),"network exhibition disables God Mode boosts")
	NetMatch.playing=false
	verify(d.god_team(0) and d.god_all_enabled(),"session boosts remain available offline after network match")
	d.god_buffs=boosts
	verify(mirror.players.size()==source.players.size() and mirror.players[1].human==source.players[1].human,"network render identity")
	var bad=JSON.parse_string(raw)
	bad.players[0][2]=999
	verify(not codec.apply(mirror,bad) and mirror.players[0].human==-1,"malformed render state rejected without mutation")
	source.phase="live"
	source.rules.toggle_goalie(source,0)
	verify(codec.apply(mirror,JSON.parse_string(JSON.stringify(codec.encode(source)))) and mirror.rules.pulled[0],"network empty net")
	source.rules.toggle_goalie(source,0)
	d.humans=[-1,-1,-1,-1]
	source.assign()
	source.rules.offer(source,source.players[1],source.players[7])
	verify(codec.apply(mirror,JSON.parse_string(JSON.stringify(codec.encode(source)))) and mirror.rules.fighters.size()==2,"network fight offer")
	mirror.view.render(mirror)
	source.tick(2.1)
	verify(codec.apply(mirror,JSON.parse_string(JSON.stringify(codec.encode(source)))) and mirror.phase=="fight","network fight display")
	mirror.view.render(mirror)
	source.tick(8.2)
	verify(codec.apply(mirror,JSON.parse_string(JSON.stringify(codec.encode(source)))) and mirror.phase=="verdict","network fight verdict")
	mirror.view.render(mirror)
	source.queue_free()
	await get_tree().process_frame
	source=new_match(5)
	source.start_attempt()
	verify(codec.apply(mirror,JSON.parse_string(JSON.stringify(codec.encode(source)))) and mirror.period==5 and mirror.players.size()==2,"network shootout drop")
	source.phase="live";source.attempt(true)
	verify(codec.apply(mirror,JSON.parse_string(JSON.stringify(codec.encode(source)))) and mirror.phase=="attempt" and mirror.attempts[0]==[1],"network shootout result")
	mirror.view.render(mirror)
	source.queue_free()
	await get_tree().process_frame
	source=new_match(5)
	d.humans=[-1,-1,-1,-1]
	source.assign()
	d.config.period_minutes=1
	d.difficulty=1
	source.begin_period()
	seed(229)
	var frames=0
	var phase_set=[]
	var all_valid=true
	while not source.finished and frames<48000:
		source.tick(1.0/60)
		frames+=1
		if frames%30==0 or source.phase not in phase_set or source.finished:
			var novel=source.phase not in phase_set
			if novel:phase_set.append(source.phase)
			var encoded=JSON.stringify(codec.encode(source))
			if encoded.length()>65536 or not codec.apply(mirror,JSON.parse_string(encoded)):
				all_valid=false;print("NETWORK CODEC REJECT ",source.phase," at ",frames);break
			if novel:mirror.view.render(mirror)
	verify(all_valid and source.finished and mirror.finished and source.score==mirror.score,"full match render snapshots and final score match")
	print("NET CODEC FULL MATCH ",frames," frames ",phase_set," score ",source.score)
	verify(FileAccess.get_sha256(d.SAVE_PATH)==original_save,"network exhibition snapshots do not save season or settings")
	source.queue_free();mirror.queue_free()
	await get_tree().process_frame


func picker_touch(menu,x,y):
	var event=InputEventScreenTouch.new()
	event.pressed=true
	event.position=Vector2(x,y)
	menu._input(event)

func check_network_clubs():
	var d=GameData
	var original_sides=d.sides.duplicate()
	var original_save=FileAccess.get_sha256(d.SAVE_PATH)
	d.sides=[27,1]
	var menu=load("res://src/scenes/network_menu.tscn").instantiate()
	add_child(menu)
	menu.go("host")
	picker_touch(menu,240,70)
	verify(menu.page=="clubs" and menu.home==27 and menu.away==1,"touch enters home club selection without assignment")
	picker_touch(menu,240,231)
	verify(menu.page=="clubs" and menu.club_page_offset()==35 and menu.home==27 and menu.away==1,"touch next browses without assignment")
	picker_touch(menu,390,231)
	verify(menu.page=="host" and menu.selected==0 and menu.home==27 and menu.away==1,"touch back cancels browsing")
	picker_touch(menu,240,70)
	picker_touch(menu,240,231)
	verify(menu.club_page_offset()==35,"Sorrento page reachable by touch")
	var sorrento=d.club_order[38]
	picker_touch(menu,240,42+3*24+10)
	verify(menu.page=="host" and menu.home==sorrento and menu.away==1,"touch commits Sorrento only")
	picker_touch(menu,240,107)
	verify(menu.club_page_offset()==0,"away opens first page")
	picker_touch(menu,90,231)
	verify(menu.club_page_offset()==0 and menu.away==1,"first page previous disabled")
	var visible=[]
	for n in 8:
		for b in menu.buttons:
			if b[1]>=0:visible.append(b[1])
		picker_touch(menu,240,231)
	verify(visible==range(55),"every club appears exactly once across pages")
	verify(menu.club_page_offset()==49 and menu.selected==49 and menu.away==1,"last page next disabled and no assignment")
	picker_touch(menu,240,42+5*24+10)
	verify(menu.page=="host" and menu.away==54 and menu.home==sorrento,"touch selects Brompton on short final page")
	menu.go("host",1)
	menu.handle(KEY_ENTER)
	var key=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_DOWN
	menu._input(key)
	verify(menu.selected==0 and menu.club_page_offset()==0,"keyboard wraps last to first")
	var joy=InputEventJoypadButton.new()
	joy.pressed=true
	joy.button_index=JOY_BUTTON_DPAD_UP
	menu._input(joy)
	verify(menu.selected==54 and menu.club_page_offset()==49,"controller wraps first to last")
	joy.button_index=JOY_BUTTON_B
	menu._input(joy)
	verify(menu.page=="host" and menu.away==54,"controller Back cancels")
	menu.handle(KEY_ENTER)
	key.keycode=KEY_UP
	menu._input(key)
	key.keycode=KEY_ENTER
	menu._input(key)
	verify(menu.away==d.club_order[53] and menu.home==sorrento,"keyboard selection commits highlighted club")
	menu.go("host",0)
	menu.handle(KEY_ENTER)
	var mouse=InputEventMouseButton.new()
	mouse.pressed=true
	mouse.button_index=MOUSE_BUTTON_LEFT
	mouse.position=Vector2(390,231)
	menu._input(mouse)
	verify(menu.page=="host" and menu.home==sorrento,"desktop click Back preserves club")
	verify(d.sides==[27,1] and FileAccess.get_sha256(d.SAVE_PATH)==original_save,"club browsing never modifies global or saved selections")
	d.sides=original_sides
	menu.queue_free()
	await get_tree().process_frame

# Goal credit, replay pacing, the fight foul, and pictures of every new screen.
func check_presentation():
	var d=GameData
	d.config.period_minutes=2
	var g=new_match(5)
	var a=g.players[1]
	var b=g.players[2]
	var foe=g.players[7]
	g.touched(foe);g.touched(b);g.touched(a);g.touched(a)
	verify(g.touches.size()==3,"repeated touches count once")
	g.puck.shot_team=0
	var shots=g.stats[0][0]
	g.clock=83.0
	g.goal(0)
	var entry=g.goals[-1]
	verify(entry.number==int(a.data.number) and entry.helper_number==int(b.data.number) and entry.kind=="" and is_equal_approx(entry.time,37.0),"goal credits scorer, assist and time")
	verify(g.stats[0][0]==shots,"a real shot is not counted twice")
	verify(g.events.any(func(e):return e[1]=="goal"),"goal is announced")
	g.tick(g.GOAL_TIME*.6)
	g.view.render(g)
	snap("show-goal")
	g.tick(0,true)
	verify(g.touches.is_empty(),"face-off clears the last touches")
	g.phase="live"
	g.touched(b);g.touched(foe);g.touched(a)
	g.puck.shot_team=-1
	shots=g.stats[0][0]
	g.rules.pulled[1]=true
	g.goal(0)
	verify(g.goals[-1].helper_number==-1 and g.goals[-1].kind=="EN","an opponent's touch breaks up the assist; empty net noted")
	verify(g.stats[0][0]==shots+1,"a goal always counts as a shot")
	g.tick(0,true)
	var best=g.stars()
	verify(best.size()==2 and best[0][1]==int(a.data.number) and best[0][3]=="2 G","stars rank the scorer first")
	# Replays keep the end of the tape and slow down for the finish.
	for size in [1,30,46,47,140,260]:
		var length=g.replay_length(size)
		var last=-1
		var ordered=true
		for i in range(int(length*60)+1):
			var at=g.replay_frame(length-i/60.0,size)
			ordered=ordered and at>=last and at<size and at>=maxi(0,size-g.REPLAY_FRAMES)
			last=at
		verify(ordered and last>=size-2,"replay runs forward to the goal: %d frames"%size)
	verify(g.replay_frame(g.replay_length(260),260)==40,"long replays skip the early build-up")
	verify(g.replay_length(260)<6.0,"replay stays short")
	g.queue_free()
	# Bots play until a goal, then the replay and intermission are drawn.
	g=new_match(5)
	d.humans=[-1,-1,-1,-1]
	g.assign()
	seed(77)
	var frames=0
	while g.phase!="goal" and frames<40000:
		if g.phase=="break":g.tick(0,true)
		g.tick(1.0/60);frames+=1
		if frames%3==0 and g.phase=="live":g.view.render(g)
	verify(g.phase=="goal","bots score")
	var there=g.puck.pos.x
	for i in 24:g.tick(1.0/60)
	verify(g.period>3 or absf(g.puck.pos.x-Ice.MID)>=absf(there-Ice.MID),"puck settles into the net")
	while g.phase=="goal":g.tick(1.0/60)
	for i in 40:g.tick(1.0/60)
	g.view.render(g)
	snap("show-replay")
	while g.phase=="replay" and not g.replay_slow():g.tick(1.0/60)
	for i in 50:g.tick(1.0/60)
	g.view.render(g)
	snap("show-slowmo")
	while g.phase=="replay":g.tick(1.0/60)
	g.phase="live";g.period=1;g.clock=.001
	g.tick(.02)
	verify(g.phase=="break" and is_equal_approx(g.timer,g.BREAK_TIME),"period ends in an intermission")
	var scuffed=0
	for y in range(80,210,3):
		for x in range(120,560,3):scuffed+=int(g.fx.base.get_pixel(x,y)!=g.fx.fresh.get_pixel(x,y))
	verify(scuffed>40,"skates mark the ice: %d"%scuffed)
	for i in 180:
		g.tick(1.0/60)
		if i%6==0:g.view.render(g)
	snap("show-break")
	g.tick(0,true)
	g.view.render(g)
	verify(g.fx.base.get_data()==g.fx.fresh.get_data(),"a new period starts on clean ice")
	g.period=3;g.score=[4,2];g.phase="live"
	g.finish()
	for i in 150:
		g.tick(1.0/60)
		g.view.render(g)
	snap("show-final")
	g.queue_free()
	# The opening shot of a match, and skipping it.
	g=new_match(5)
	g.faceoff()
	g.timer=g.FACEOFF+g.OPENING
	g.tick(1.4)
	g.view.render(g)
	snap("show-opening")
	verify(g.phase=="drop","opening holds the face-off")
	g.tick(0,true)
	verify(g.phase=="drop" and is_equal_approx(g.timer,g.FACEOFF),"opening skips to the normal face-off")
	g.tick(1.2)
	verify(g.phase=="live","play starts on time after the opening")
	g.paused=true
	g.view.render(g)
	snap("show-pause")
	g.paused=false
	g.queue_free()
	# A fight started by a foul: both majors stand and so does the minor.
	for size in [5,3]:
		g=new_match(size)
		var r=g.rules
		r.offer(g,g.players[1],g.players[size+3],"BOARDING")
		g.tick(2.1)
		r.health=[50,0]
		g.tick(.01)
		verify(g.phase=="verdict","fight decided")
		verify(r.box[0].size()==(2 if size==5 else 1) and r.box[1].size()==1,"the foul is served as well when the box has room")
		verify((r.extra_foul=="BOARDING")==(size==5),"verdict names the extra penalty")
		g.tick(3)
		roster_check(g)
		g.phase="live"
		r.tick_live(g,r.MINOR+.1)
		roster_check(g)
		r.tick_live(g,r.MAJOR)
		roster_check(g)
		verify(g.players.size()==size*2+2,"full strength once everything is served")
		g.queue_free()
	# Sound and picture extras are optional on the wire and checked when present.
	g=new_match(5)
	var mirror=new_match(5)
	g.touched(g.players[1])
	g.goal(0)
	var state=JSON.parse_string(JSON.stringify(g.net_codec.encode(g)))
	var before=mirror.event_serial
	verify(mirror.net_codec.apply(mirror,state) and mirror.event_serial==g.event_serial and mirror.event_serial>before,"guest hears each event once")
	verify(mirror.goals.size()==1 and mirror.goals[0].number==g.goals[0].number,"guest sees who scored")
	mirror.view.render(mirror)
	var plain=state.duplicate(true)
	for key in ["events","log","stars","slowmo","extra_foul"]:plain.erase(key)
	verify(mirror.net_codec.valid(plain),"snapshot from an older host still works")
	for bad in [{"events":[[1,99,0,0,0]]},{"events":[[1,2,"x",0,0]]},{"log":[[0,1,2]]},{"stars":[[0,1,2,3]]},{"slowmo":1}]:
		verify(not mirror.net_codec.valid(state.merged(bad,true)),"bad extras rejected")
	g.queue_free();mirror.queue_free()

func check_controls_and_saves():
	var d=GameData
	var slots=d.control_slots.duplicate()
	var mode=InputManager.touch_mode
	var first=InputManager.touch_first
	var ports=InputManager.ports.duplicate()
	InputManager.ports=[-1,-1,-1,-1]
	# A laptop with a touch screen starts on the keyboard and follows a tap.
	InputManager.touch_mode=true;InputManager.touch_first=false
	InputManager.reset_sources()
	verify(InputManager.source(0)=="keys1","touch-screen laptop gives P1 the keyboard")
	verify(InputManager.follow("touch") and InputManager.touch_enabled(),"first tap hands P1 the touch controls")
	verify(InputManager.follow("keys1") and InputManager.source(0)=="keys1","a key press hands them back")
	InputManager.set_source(0,"keys2")
	verify(not InputManager.follow("touch"),"a chosen assignment is left alone")
	InputManager.touch_first=true
	InputManager.reset_sources()
	verify(InputManager.source(0)=="touch","phones still start on touch")
	InputManager.touch_mode=false;InputManager.touch_first=false
	InputManager.reset_sources()
	InputManager.connect_pad(7,true)
	d.humans=[0,-1,-1,-1]
	verify(InputManager.claim_pad(7) and InputManager.devices[0]==7,"the pad that starts the match plays P1")
	InputManager.connect_pad(7,false)
	InputManager.ensure_player_one()
	verify(InputManager.available(0),"an unplugged pad does not lock P1 out")
	InputManager.reset_sources()
	InputManager.connect_pad(7,true)
	d.humans=[0,-1,1,-1]
	verify(not InputManager.claim_pad(7),"a pad already playing P3 keeps its seat")
	InputManager.ports=ports
	InputManager.touch_mode=mode;InputManager.touch_first=first
	d.control_slots=slots
	InputManager.sync_devices([0,1,2,3])
	d.humans=[0,-1,-1,-1]
	# Menus: WASD steers the club list, Shift jumps, options keep their ids.
	var menu=load("res://src/scenes/main_menu.tscn").instantiate()
	add_child(menu)
	d.mode="Exhibition"
	menu.go("pick",d.club_order[0])
	var key=InputEventKey.new()
	key.pressed=true;key.keycode=KEY_S
	menu._input(key)
	verify(menu.sel==d.club_order[1],"S moves down the club list")
	key.shift_pressed=true
	menu._input(key)
	verify(d.clubs[menu.sel].name.begins_with("S"),"Shift+S jumps to S")
	key.shift_pressed=false;key.keycode=KEY_M
	menu._input(key)
	verify(d.clubs[menu.sel].name.begins_with("M"),"other letters still jump")
	var order=menu.OPTION_ORDER.duplicate();order.sort()
	verify(order==range(menu.settings.size()),"every option is reachable once")
	menu.go("options",12)
	menu.handle(KEY_LEFT)
	verify(d.config.effects_volume==75 and d.read_json(d.SAVE_PATH).config.effects_volume==75,"effects volume saved")
	menu.handle(KEY_RIGHT)
	menu.render()
	verify(menu.buttons.size()==menu.settings.size(),"every option has a target")
	for i in menu.buttons.size():
		for j in i:verify(not menu.buttons[i][0].intersects(menu.buttons[j][0]),"option targets do not overlap")
	# Two team-mates never share a number.
	var used=int(d.rosters[27][2].number)
	menu.slot=3
	menu.editing={"first_name":"Clash","number":used,"position":"C","team_id":27,"is_goalie":false}
	menu.page="edit";menu.sel=4
	menu.handle(KEY_ENTER)
	verify(menu.page=="edit" and d.custom[3].is_empty() and "taken" in menu.hint,"a used shirt number is refused")
	var free=0
	while d.number_holder(27,free)!="":free+=1
	menu.editing.number=free
	menu.handle(KEY_ENTER)
	verify(menu.page=="custom" and int(d.custom[3].number)==free,"a free number is accepted")
	menu.go("edit");menu.editing=d.custom[3].duplicate();menu.sel=4
	menu.handle(KEY_ENTER)
	verify(menu.page=="custom","a player keeps their own number")
	d.custom[3]={}
	d.save()
	# Names: ten letters fit every strip, and no club has the same last name twice.
	var rules=load("res://src/scenes/match_rules.gd")
	for roster in d.rosters:
		var worn={}
		for q in roster:
			verify(q.last_name.length()>1 and q.last_name.length()<=10 and not q.last_name in worn and not q.last_name in rules.RESERVES,"last name fits and is one of a kind at the club: "+q.last_name)
			worn[q.last_name]=true
	for club in d.clubs:
		var f=menu.form(int(club.id))
		verify(f[0].all(func(v):return v>=40 and v<=99) and f[1]!=null,"club card figures: "+club.name)
	menu.queue_free()
	verify(AudioManager.sound_cache.size()==46,"every effect loads: %d"%AudioManager.sound_cache.size())
