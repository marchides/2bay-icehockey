extends Node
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
	verify(d.error=="" and d.clubs.size()==53,"data")
	for club in d.clubs:
		verify(club.full_name==club.name+" "+club.nickname,"club full name matches location and nickname: "+club.name)
	var menu=load("res://src/scenes/main_menu.tscn").instantiate()
	add_child(menu)
	# Music defaults, continuity, independent controls, empty playlist and ducking.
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
	verify(AudioManager.music_context=="match" and AudioManager.current_music_path=="","no match tracks: menu music stops")
	var normal_music_db=AudioManager.music_player.volume_db
	AudioManager.set_match_paused(true)
	verify(AudioManager.music_player.volume_db<normal_music_db-15.0,"paused match music is ducked considerably")
	AudioManager.set_match_paused(false)
	verify(is_equal_approx(AudioManager.music_player.volume_db,normal_music_db),"resume restores music volume")
	var pending_tracks=AudioManager.match_tracks.duplicate()
	AudioManager.match_tracks.assign(["test-a","test-b"])
	AudioManager.last_match_track="test-a"
	verify(AudioManager.choose_match_track()=="test-b","multiple match tracks avoid immediate repeats")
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
		verify(l.schedule.size()==53*n/2,"schedule")
		var home=Array()
		home.resize(53)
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
		verify(l.schedule.size()==53*n/2+d.config.finals_size-1,"bracket")
	verify(l.resume_season() and l.champion>=0,"champion resume")
	var saved=d.season.duplicate(true)
	l.start([3],true)
	while l.champion<0:
		l.simulate()
		l.advance()
	verify(l.schedule.size()==15 and d.season==saved,"cup and save isolation")
	menu.go("stand")
	menu.render()
	snap("cup")
	menu.queue_free()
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
	p.charge=0
	g.pass_to(p,q)
	verify(g.puck.receiver==q and q.human==1 and p.human==0,"pass")
	for side in 2:
		var dir=1-2*side
		var line=42+396*side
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
	g.tick(1.0)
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
				verify(g.puck.pos.is_finite() and g.puck.pos.x>=0 and g.puck.pos.x<=480,"puck bounds")
		g.view.render(g)
		snap("result"+str(j))
		print("BOT ",j," frames ",frames," scores ",g.score," stats ",g.stats," period ",g.period)
		verify(g.finished and g.score[0]!=g.score[1],"bot match")
		for t in 2:verify(g.stats[t][2]<=g.stats[1-t][0],"saves bounded by shots")
		g.queue_free()
	print("CHECKS ",checks," failures ",errors)
	get_tree().quit(1 if errors else 0)
