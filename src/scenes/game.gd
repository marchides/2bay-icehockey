extends Node2D
const Ice=preload("res://src/scenes/ice.gd")
const Skater=preload("res://src/scenes/player.gd")
const Disc=preload("res://src/scenes/puck.gd")
const View=preload("res://src/scenes/rink.gd")
var view=View.new()
var net_codec=preload("res://src/scenes/net_state.gd").new()
var net_applied=-1
var camera=Ice.new()
var rules=preload("res://src/scenes/match_rules.gd").new()
var pad=preload("res://src/scenes/touch_pad.gd").new()
var players=[]
var puck=Disc.new()
var score=[0,0]
var stats=[[0,0,0],[0,0,0]]
var period=1
var clock=120.0
var phase="drop"
var timer=0.0
var paused=false:
	set(value):
		paused=value
		if not testing:
			AudioManager.set_match_paused(value)
			pad.clear()
			# A paused input is cancelled, not released into a shot on resume.
			# Guests render the host's snapshot; only authority changes charge.
			if value and not NetMatch.guest():
				for player in players:
					if player.human>=0:player.charge=0
var fever=-1
var streak=[0,0]
var tape=[]
var replay=0
var flash=0.0
var callout=""
var particles=[]
var attempts=[[],[]]
var turn=0
var last_goal=-1
var elapsed=0.0
var slow=0.0
var finished=false
var testing=false
var arena=0
var pause_idx=0
var infernal_token=""
var infernal_saved=false
var season_saved=true

func _ready():
	if not testing:AudioManager.enter_match()
	rules.setup()
	if not testing and InputManager.touch_enabled():
		get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	arena=int(InfernalManager.active_match/4) if GameData.infernal_match() else GameData.home_rink(int(GameData.sides[0]))
	infernal_token=InfernalManager.active_token if GameData.infernal_match() else ""
	begin_period()
	if not testing:view.render(self)

func begin_period():
	clock=60.0*GameData.config.period_minutes if period<4 else 60.0
	rules.pulled=[false,false]
	faceoff()

func faceoff():
	camera.reset()
	replay=0
	tape.clear()
	particles.clear()
	puck=Disc.new()
	# Small neutral toss breaks deterministic first-player ties.
	puck.vel=Vector2(randf_range(-16,16),randf_range(-26,26))
	var energy={}
	for p in players:energy[Vector2i(p.team,int(p.data.id))]=p.stamina
	rules.sticks.clear()
	rules.start_line(self)
	if phase!="break":
		for p in players:p.stamina=energy.get(Vector2i(p.team,int(p.data.id)),1.0)
	phase="drop"
	timer=1.15
	flash=0
	slow=0

func assign():
	for p in players:p.human=-1
	for i in 4:
		var t=GameData.humans[i]
		if t<0 or not InputManager.available(i):continue
		for p in players:
			if p.team==t and p.slot>0 and p.human<0:
				p.human=i
				break

func change(p,q):
	if p==q or q.human>=0 or q.slot==0 or p.team!=q.team:return
	q.human=p.human
	p.human=-1
	p.charge=0

func nearest(t,point,exclude=null,free_only=false):
	var best=null
	var d=INF
	for p in players:
		if p.team!=t or p.slot==0 or p==exclude or (free_only and p.human>=0):continue
		var dist=p.pos.distance_to(point)+p.stun*90+(600 if p.broken>0 else 0)
		if dist<d:best=p;d=dist
	return best

func spray(pos,kind,n):
	for i in n:particles.append([pos,Vector2(randf_range(-65,65),randf_range(-80,26)),randf_range(.12,.44),kind])
func note(msg):
	flash=1.1
	callout=msg

func keeper_for(t):
	for p in players:
		if p.team==t and p.slot==0:return p
	return null

func aim_y(p):
	if absf(p.aim)<0.1:return 146+(9 if p.pos.y>=146 else -9)
	return 146.0+clampf(p.aim*19,-13,13)

func shoot(p,power,one=false):
	if puck.owner!=p or p.broken>0:return
	if period!=5 and power>=.85 and randf()<.022:
		rules.break_stick(self,p)
		return
	var y=aim_y(p)
	if p.human<0:
		var goalie=keeper_for(1-p.team)
		y=146.0 if goalie==null else 146+(10 if goalie.pos.y<=146 else -10)+randf_range(-1,1)*(10-GameData.difficulty*2)
	var direction=(Vector2(Ice.MID+Ice.GOAL*p.dir,y)-p.pos).normalized()
	puck.pos=p.pos+direction*minf(6,absf(Ice.MID+Ice.GOAL*p.dir-p.pos.x)-1)
	puck.release(p,direction*(222+p.data.stats.shot*0.8+power*150)*(1.17 if fever==p.team else 1.0)*(1.18 if p.data.get("god_shot",false) else 1.0))
	puck.shot_team=p.team
	stats[p.team][0]+=1
	p.swing=.21
	p.charge=0
	AudioManager.play_cached("shot")
	if one:note("ONE TIMER!")
	spray(p.pos,1,5)

func pass_to(p,q):
	if q==null or puck.owner!=p or p.broken>0 or q.broken>0:return
	var speed=197+p.data.stats.passing
	var dest=q.pos+q.vel*minf(.32,p.pos.distance_to(q.pos)/speed)
	puck.pos=p.pos
	puck.release(p,(dest-p.pos).normalized()*speed,q)
	puck.pass_time=clampf(p.pos.distance_to(q.pos)/speed+.32,.85,1.8)
	p.swing=.13
	AudioManager.play_cached("board")
	if p.human>=0:change(p,q)

func check(p,challenge=false):
	if p.check>0 or puck.owner==p or period==5 or phase!="live":return
	p.check=.69
	p.vel=p.face*187
	for q in players:
		if p.team==q.team or q.slot==0 or q.burst>0 or q.stun>0:continue
		if p.human<0 and puck.owner!=q:continue
		var diff=q.pos-p.pos
		if diff.length()>22 or diff.normalized().dot(p.face)<-.15:continue
		q.stun=.22+p.data.stats.checking*.003
		q.vel=diff.normalized()*145
		q.charge=0
		stats[p.team][1]+=1
		var had_puck=puck.owner==q
		if had_puck:puck.release(q,q.vel*1.3)
		slow=.115
		spray(q.pos,0,10)
		AudioManager.play_hit()
		rules.on_hit(self,p,q,had_puck,challenge)
		return

func human(p,dt):
	var i=p.human
	var v=InputManager.move(i)
	p.skate(v,dt,InputManager.pressed(i,8),fever==p.team)
	if InputManager.tap(i,7) and p.cooldown<=0 and p.stamina>.18:
		p.vel=Vector2(p.dir*104,150*(signf(v.y) if absf(v.y)>.2 else (1 if p.pos.y<=146 else -1)))
		p.burst=.16
		p.cooldown=.78
		if not p.data.get("god_stamina",false):p.stamina-=.16
		spray(p.pos,0,5)
	if puck.owner==p:
		if InputManager.pressed(i,4) or InputManager.tap(i,4):p.charge=minf(1,p.charge+dt*1.8)
		elif p.charge>0:shoot(p,p.charge)
		if InputManager.tap(i,5) and period!=5:
			var target=null
			var best=-INF
			for q in players:
				if q==p or q.team!=p.team or q.slot==0 or q.broken>0:continue
				var value=(q.pos-p.pos).normalized().dot(v)*130-q.pos.distance_to(p.pos)-q.stun*60
				if value>best:best=value;target=q
			pass_to(p,target)
	elif period!=5:
		if InputManager.tap(i,6):check(p,InputManager.pressed(i,8))
		if phase!="live":return
		if InputManager.tap(i,9) or InputManager.tap(i,5):
			var q=nearest(p.team,puck.pos,p,true)
			if q!=null:change(p,q)

func bot(p,dt):
	var goal=Vector2(Ice.MID+Ice.GOAL*p.dir,146)
	var target=puck.pos+puck.vel*.08
	var dist=p.pos.distance_to(goal)
	var d=GameData.difficulty
	var carrier=puck.owner
	if p.broken>0:
		target=Vector2(Ice.MID-138*p.dir,146+45*(1 if p.slot%2 else -1))
	elif carrier==p:
		target=goal+Vector2(0,17*sin(elapsed*4))
		if p.decision<=0:
			p.decision=.09+(.05*(2-d))
			if dist<79+d*9 or (period==5 and clock<1.2) or (period!=5 and rules.pulled[1-p.team] and dist<245):
				shoot(p,randf_range(.3,1))
			elif period<5:
				var q=nearest(p.team,goal,p)
				if q!=null and (q.pos.x-p.pos.x)*p.dir>30 and randf()<.25:pass_to(p,q)
	elif puck.receiver==p:
		target=puck.pos+puck.vel*minf(.25,p.pos.distance_to(puck.pos)/240)
	elif carrier!=null and carrier.team==p.team:
		# Wings stretch wide, defenders trail at the points, extra attacker crashes the net.
		var dx=[0,58,72,72,-99,-99,118][p.slot]
		var lane=[0,0,-57,57,-38,38,15][p.slot]
		target=Vector2(clampf(carrier.pos.x+dx*p.dir,68,Ice.WIDTH-68),146+lane)
	elif nearest(p.team,puck.pos)!=p:
		var depth=[0,.66,.59,.59,.32,.32,.81][p.slot]
		var lane=[0,0,-56,56,-29,29,18][p.slot]
		target=Vector2(lerpf(Ice.MID-Ice.KEEPER*p.dir,puck.pos.x,depth),clampf(146+lane+(puck.pos.y-146)*.24,73,219))
	elif carrier!=null and p.pos.distance_to(carrier.pos)<18 and randf()<dt*(.34+.24*d):check(p)
	var move=(target-p.pos).limit_length(9)/9
	p.skate(move*(.81+.09*d),dt,false,fever==p.team)

func keeper(p,dt):
	var gap=absf(puck.pos.x-p.pos.x)
	var y=clampf((puck.pos.y-146)*.63,-12,12)
	var dest=Vector2(Ice.MID-p.dir*(Ice.KEEPER+minf(5,gap*.04)),146+y)
	p.pos=p.pos.move_toward(dest,dt*(43+p.data.stats.positioning*.48)*(1.20 if p.data.get("god_goalie",false) else 1.0))
	if p.cooldown>0 or gap>12 or p.pos.distance_to(puck.pos)>11.85:return
	if puck.owner!=null and (puck.owner.team==p.team or puck.owner.burst>0):return
	if puck.vel.x*p.dir>0 and puck.owner==null:return
	p.cooldown=.18
	var chance=.795+p.data.stats.reflexes*.002
	if puck.shot_team>=0 and puck.passer!=null and puck.passer.human>=0:
		chance-=clampf((puck.vel.length()-310)/800,0,.16)
	if puck.vel.length()>230 and not p.data.get("god_goalie",false) and randf()>chance:return
	var saved=puck.shot_team==1-p.team
	if saved:stats[p.team][2]+=1
	p.swing=.25
	p.check=.45
	if puck.owner!=null:puck.owner.charge=0
	# A clean save sets up a breakout. Hard angled shots can still rebound.
	if period!=5 and randf()<.78:
		var outlet=null
		var space=-INF
		for mate in players:
			if mate.team!=p.team or mate.slot==0 or mate.broken>0:continue
			var rating=nearest(1-p.team,mate.pos).pos.distance_to(mate.pos)-mate.stun*80-absf(mate.pos.x-p.pos.x)*.12
			if rating>space:space=rating;outlet=mate
		if outlet!=null:
			var point=outlet.pos+outlet.vel*.14
			puck.pos=p.pos+Vector2(6*p.dir,0)
			puck.release(p,(point-p.pos).normalized()*280,outlet)
			puck.pass_time=1.35
		else:puck.release(p,Vector2(p.dir*180,45))
	else:
		puck.release(p,Vector2(p.dir*randf_range(155,216),randf_range(-142,142)))
	spray(p.pos,1,5)
	if saved:note("SAVE!")
	AudioManager.play_cached("hit")
	if period==5:attempt(false)

func collect():
	if puck.owner!=null:return
	var best=null
	var radius=10.0
	for p in players:
		if p.slot==0 or p.broken>0 or p.stun>0 or (puck.passer==p and puck.lock>0):continue
		var dist=p.pos.distance_to(puck.pos)
		if dist>radius or (puck.vel.length()>215 and p!=puck.receiver):continue
		if dist<5.5+p.data.stats.puck_control*.033+(2 if p==puck.receiver else 0):best=p;radius=dist
	if best==null:return
	var q=best
	var one=puck.receiver==q and puck.passer.slot!=0 and (InputManager.pressed(q.human,4) if q.human>=0 else absf(q.pos.x-(Ice.MID+Ice.GOAL*q.dir))<150)
	puck.carry(q)
	if q.human<0 and period!=5:
		var candidate=null
		for p in players:
			if p.team==q.team and p.human>=0 and (candidate==null or p.pos.distance_to(q.pos)<candidate.pos.distance_to(q.pos)):candidate=p
		if candidate!=null:change(candidate,q)
	if one:shoot(q,1,true)
	else:AudioManager.play_cached("board")

func action_step(dt):
	var used=[]
	for p in players:
		p.tick(dt)
		if p.slot==0:continue
		if p.stun>0:p.skate(Vector2.ZERO,dt,false,false)
		elif p.human>=0:
			if p.human not in used:
				used.append(p.human)
				human(p,dt)
		else:bot(p,dt)
		if phase!="live":return
		if p.vel.length()>135 and randf()<.24:spray(p.pos,0,1)
	for i in players.size():
		var p=players[i]
		if p.slot==0:continue
		for j in range(i):
			var q=players[j]
			if q.slot==0:continue
			var diff=p.pos-q.pos
			if diff.length()>=12:continue
			var push=(diff.normalized() if diff.length()>0 else Vector2.RIGHT)*(12-diff.length())*.5
			p.pos+=push
			q.pos-=push
			p.constrain()
			q.constrain()
			if p.team!=q.team and randf()<dt*.77:
				var owner=puck.owner
				if owner in [p,q] and owner.burst<=0:
					owner.charge=0
					puck.release(owner,Vector2(randf_range(-86,86),randf_range(-68,68)))
					note("LOOSE PUCK")
	for p in players:
		if p.slot==0:keeper(p,dt)
		if phase!="live":return
	var result=puck.step(dt)
	camera.follow(puck.pos.x,dt)
	if result>=0:
		remember()
		if period==5:attempt(result==turn%2)
		else:goal(result)
		return
	collect()
	if period!=5:remember()

func remember():
	var pose=[]
	for p in players:pose.append([p.pos,p.frame(),p.face.x<0,p.team,int(p.data.number),p.broken>0,p.human])
	tape.append([pose,puck.pos,camera.offset()])
	if tape.size()>300:tape.pop_front()

func goal(t):
	if phase!="live":return
	score[t]+=1
	streak[t]+=1
	streak[1-t]=0
	fever=t if streak[t]>=3 else -1
	last_goal=t
	rules.goal(t)
	phase="goal"
	timer=.9
	AudioManager.play_goal()
	spray(puck.pos,3,25)

func start_attempt():
	phase="drop"
	timer=1.0
	clock=7.0
	period=5
	rules.pulled=[false,false]
	rules.sticks.clear()
	fever=-1
	particles.clear()
	tape.clear()
	flash=0
	var t=turn%2
	camera.reset(1-2*t)
	players=[Skater.new(),Skater.new()]
	var shooters=rules.eligible(t,1)
	players[0].reset(t,1,shooters[int(turn/2)%shooters.size()])
	players[0].pos=Vector2(Ice.MID,146)
	var users=[]
	for i in 4:
		if GameData.humans[i]==t and InputManager.available(i):users.append(i)
	if users.size()>0:players[0].human=users[int(turn/2)%users.size()]
	players[1].reset(1-t,0,GameData.match_lineup(1-t,1)[0])
	puck=Disc.new()
	puck.carry(players[0])

func attempt(made):
	if phase!="live":return
	attempts[turn%2].append(int(made))
	turn+=1
	phase="attempt"
	timer=1.0
	if made:AudioManager.play_goal()
	else:AudioManager.play_whistle()

func next_attempt():
	var a=attempts[0].count(1)
	var b=attempts[1].count(1)
	var n=GameData.config.shootout_rounds
	if (turn<=2*n and (a>b+n-attempts[1].size() or b>a+n-attempts[0].size())) or (turn>=2*n and turn%2==0 and a!=b):
		score[0 if a>b else 1]+=1
		finish()
	else:start_attempt()

func finish():
	if finished:return
	finished=true
	phase="final"
	timer=.35
	if GameData.infernal_match():
		infernal_saved=InfernalManager.result(score[0],score[1],infernal_token)
	elif GameData.mode!="Exhibition":
		SeasonManager.record(score[0],score[1])
		season_saved=SeasonManager.advance()
	AudioManager.play_whistle()

func tick(dt,skip=false):
	if paused:return
	elapsed+=dt
	flash=maxf(0,flash-dt)
	slow=maxf(0,slow-dt)
	timer-=dt
	for j in range(particles.size()-1,-1,-1):
		var part=particles[j]
		part[0]+=part[1]*dt
		part[1].y+=180*dt
		part[2]-=dt
		if part[2]<=0:particles.remove_at(j)
	match phase:
		"drop":
			if timer<=0:
				phase="live"
				AudioManager.play_whistle()
		"offer":rules.offer_tick(self)
		"fight":rules.fight_tick(self,dt)
		"penalty","verdict","declined":
			if timer<=0:faceoff()
		"live":
			if slow>0:dt*=.36
			if period!=5:
				rules.tick_live(self,dt)
				for t in 2:
					if period==3 and clock<25 and score[t]+1==score[1-t] and not rules.pulled[t] and t not in GameData.humans and puck.owner!=null and puck.owner.team==t:
						rules.toggle_goalie(self,t)
			action_step(dt)
			if phase!="live":return
			clock=maxf(0,clock-dt)
			if clock<=0:
				if period==5:attempt(false)
				elif period==4:start_attempt()
				elif period==3 and score[0]!=score[1]:finish()
				else:
					phase="break"
					timer=2.4
					AudioManager.play_whistle()
		"goal","replay":
			if skip or (phase=="replay" and timer<=0):
				if period==4:finish()
				else:faceoff()
			elif phase=="goal" and timer<=0:
				phase="replay"
				replay=0
				timer=tape.size()/60.0
			elif phase=="replay":replay=clampi(tape.size()-ceili(timer*60),0,tape.size()-1)
		"break":
			if skip or timer<=0:period+=1;begin_period()
		"attempt":
			if timer<=0 or skip:next_attempt()

func _notification(what):
	if (what==NOTIFICATION_APPLICATION_FOCUS_OUT or (OS.has_feature("web") and what==NOTIFICATION_WM_WINDOW_FOCUS_OUT)) and not testing and not finished:
		if NetMatch.guest():
			pad.clear()
			if NetMatch.connected:NetMatch.queue_local(NetMatch.PAUSE_REQUEST)
		else:paused=true

func _exit_tree():
	if not testing:
		pad.clear()
		if InputManager.touch_enabled():get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP

func local_player_slot():return 1 if NetMatch.guest() else 0

func touch_pause():
	if NetMatch.guest():
		NetMatch.queue_local(NetMatch.PAUSE_REQUEST);pad.clear()
	else:paused=true;pause_idx=0

func touch_resume():
	if NetMatch.guest():NetMatch.queue_local(NetMatch.RESUME_REQUEST)
	elif not NetMatch.playing or NetMatch.connected:paused=false

func touch_goalie():
	if NetMatch.guest():NetMatch.queue_local(10)
	else:rules.toggle_goalie(self,GameData.humans[0])

func guest_input(e):
	if NetMatch.status=="error" and e is InputEventScreenTouch and e.pressed:leave();return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		if InputManager.touch_enabled():pad.handle(self,e)
		return
	var key=0
	if e is InputEventKey and e.pressed and not e.echo:key=e.keycode
	elif e is InputEventJoypadButton and e.pressed and InputManager.devices[0]==e.device:
		key={JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}.get(e.button_index,0)
	if e.is_action_pressed(InputManager.action(0,10)):NetMatch.queue_local(10)
	if NetMatch.status=="error":
		if key in [KEY_ENTER,KEY_ESCAPE,KEY_SPACE]:leave()
		return
	if finished:
		if key in [KEY_ENTER,KEY_ESCAPE,KEY_SPACE]:leave()
		return
	if key==KEY_ESCAPE:NetMatch.queue_local(NetMatch.RESUME_REQUEST if paused else NetMatch.PAUSE_REQUEST);return
	if paused:
		if key in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:pause_idx=1-pause_idx
		if key in [KEY_ENTER,KEY_SPACE]:
			if pause_idx==1:leave()
			else:NetMatch.queue_local(NetMatch.RESUME_REQUEST)
	elif key in [KEY_ENTER,KEY_KP_ENTER] and phase in ["goal","replay","break","attempt"]:NetMatch.queue_local(12)

func _input(e):
	if testing:return
	if NetMatch.guest():guest_input(e);return
	if NetMatch.playing and NetMatch.status=="error":
		if e is InputEventKey and e.pressed and e.keycode in [KEY_ENTER,KEY_ESCAPE,KEY_SPACE]:leave()
		elif e is InputEventScreenTouch and e.pressed:leave()
		return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		if InputManager.touch_enabled():pad.handle(self,e)
		return
	if e is InputEventKey and e.echo:return
	var key=e.keycode if e is InputEventKey and e.pressed else 0
	if e is InputEventJoypadButton and e.pressed:
		var slot=InputManager.devices.find(e.device)
		if slot<0 or (NetMatch.host() and slot!=0):return
		if GameData.humans[slot]<0:
			if e.button_index!=JOY_BUTTON_START or paused or finished:return
			key=KEY_F1+slot
		elif e.button_index==JOY_BUTTON_A and not paused and phase in ["goal","replay","break","attempt"]:
			tick(0,true)
			return
		else:key={JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}.get(e.button_index,0)
	if key==KEY_ESCAPE and not finished:
		if paused and GameData.infernal_match() and not InputManager.available(0):return
		paused=!paused;pause_idx=0;return
	if not paused and period!=5:
		for user in (1 if NetMatch.host() else 4):
			if e.is_action_pressed(InputManager.action(user,10)):
				rules.toggle_goalie(self,GameData.humans[user])
				return
	if finished and timer>=0:return
	if paused:
		if key in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:pause_idx=1-pause_idx
		if key in [KEY_ENTER,KEY_SPACE]:
			if pause_idx==1:leave()
			elif not GameData.infernal_match() or InputManager.available(0):paused=false
	elif finished and timer<0 and key in [KEY_ENTER,KEY_SPACE,KEY_ESCAPE]:leave()
	elif e is InputEventKey and key in [KEY_ENTER,KEY_KP_ENTER] and phase in ["goal","replay","break","attempt"]:tick(0,true)
	elif not NetMatch.playing and key in [KEY_F1,KEY_F2,KEY_F3,KEY_F4] and period!=5 and phase not in ["offer","fight","verdict"]:
		var idx=key-KEY_F1
		if InputManager.available(idx):
			var old=GameData.humans[idx]
			var new_side=(0 if old<0 else -1) if GameData.infernal_match() else (old+2)%3-1
			if GameData.infernal_match() and idx==0:return
			if GameData.humans.count(new_side)>=2 and new_side>=0:
				new_side=1 if not GameData.infernal_match() and new_side==0 and GameData.humans.count(1)<2 else -1
			GameData.humans[idx]=new_side
			assign()

func leave():
	if NetMatch.playing:
		NetMatch.close_room()
		get_tree().change_scene_to_file("res://src/scenes/network_menu.tscn")
		return
	# The completed fixture is already recorded in memory; retry the same
	# snapshot rather than advance a second time or silently drop the result.
	if finished and not season_saved:
		season_saved=GameData.save()
		if not season_saved:return
	if GameData.infernal_match():
		if finished and not infernal_saved:
			infernal_saved=InfernalManager.result(score[0],score[1],infernal_token)
			if not infernal_saved:return
		InfernalManager.return_to_hub=true
		SeasonManager.return_to_table=false
	else:SeasonManager.return_to_table=GameData.mode!="Exhibition"
	get_tree().change_scene_to_file("res://src/scenes/main_menu.tscn")

func _physics_process(dt):
	if testing:return
	if NetMatch.guest():
		if NetMatch.status=="error":
			if not paused:paused=true
			return
		if NetMatch.state_seq>net_applied and not NetMatch.latest.is_empty():
			if not net_codec.apply(self,NetMatch.latest):NetMatch.fail("Invalid match update");return
			net_applied=NetMatch.state_seq
		NetMatch.send_input(dt)
		InputManager.touch_taps.clear()
		return
	if NetMatch.host():
		if NetMatch.status=="error":
			if not paused:paused=true
			return
		if not NetMatch.remote_fresh():
			for player in players:
				if player.human==1:player.charge=0
			if not paused:paused=true
		else:
			# Consume both edges; a pause wins if they arrive in one tick.
			var request_pause=NetMatch.take_remote(NetMatch.PAUSE_REQUEST)
			var request_resume=NetMatch.take_remote(NetMatch.RESUME_REQUEST)
			if not finished and request_pause:
				for player in players:
					if player.human==1:player.charge=0
				NetMatch.remote_move=Vector2.ZERO
				NetMatch.remote_down.clear()
				NetMatch.remote_taps.clear()
				if not paused:paused=true;pause_idx=0
			elif not finished and request_resume and paused:
				paused=false;pause_idx=0
		if NetMatch.remote_fresh() and NetMatch.take_remote(10):rules.toggle_goalie(self,GameData.humans[1])
	for p in players:
		if p.human>=0 and not InputManager.available(p.human):
			if not (GameData.infernal_match() and p.human==0):GameData.humans[p.human]=-1
			else:paused=true
			p.human=-1
			p.charge=0
	# Reconnect a campaign P1 to a free existing home skater; the assigned
	# home seat was retained on disconnect. Other users can rejoin via Start/F keys.
	if GameData.infernal_match() and period!=5 and GameData.humans[0]==0 and InputManager.available(0) and not players.any(func(p):return p.human==0):
		for p in players:
			if p.team==0 and p.slot>0 and p.human<0:p.human=0;break
	var skip=NetMatch.host() and NetMatch.take_remote(12)
	for i in 4:skip=skip or (GameData.humans[i]>=0 and InputManager.tap(i,4))
	tick(dt,skip)
	if NetMatch.host():
		NetMatch.remote_taps.clear()
		NetMatch.send_snapshot(dt,self)
	InputManager.touch_taps.clear()

var web_state=""
var web_phase=""
func _process(_dt):
	if OS.has_feature("web"):
		if web_phase!=phase:
			web_phase=phase
			JavaScriptBridge.get_interface("window").hockeyPhase=web_phase
		var current_state = ("menu" if paused or finished else "play")
		if current_state!=web_state:
			web_state=current_state
			JavaScriptBridge.get_interface("window").hockeyState=web_state
	if not testing:view.render(self)

func _draw():
	var offset=Vector2.ZERO
	if slow>0 and not paused and not GameData.config.reduce_shake:offset=Vector2(round(sin(elapsed*120)*2),0)
	if InputManager.touch_enabled():
		pad.layout(get_viewport_rect().size)
		pad.background(self)
		offset+=pad.origin
	draw_texture(Pixel.texture,offset)
	if InputManager.touch_enabled():pad.paint(self)
