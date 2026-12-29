extends RefCounted
# Render-only state. The guest never runs game simulation, commits results, or creates skaters from input.
const Skater=preload("res://src/scenes/player.gd")
const Disc=preload("res://src/scenes/puck.gd")
const Fx=preload("res://src/scenes/fx.gd")
const PHASES=["drop","live","offer","fight","penalty","verdict","declined","goal","replay","break","attempt","final"]
func vec(v):return [v.x,v.y]
func player(p):
	return [p.team,p.slot,p.human,int(p.data.number),str(p.data.last_name).left(24),p.pos.x,p.pos.y,p.face.x,p.face.y,p.dir,p.stamina,p.charge,p.broken,p.aim,p.frame()]
func encode(g):
	var r=g.rules
	var boxes=[[],[]]
	for t in 2:
		for b in r.box[t]:boxes[t].append([int(b.entry.number),b.reason,b.time,b.minor])
	var replay=[]
	if g.phase=="replay" and not g.tape.is_empty():
		var snap=g.tape[clampi(g.replay,0,g.tape.size()-1)]
		for p in snap[0]:replay.append([vec(p[0]),p[1],p[2],p[3],p[4],p[5],p[6]])
		replay=[replay,vec(snap[1]),snap[2]]
	var state={"score":g.score,"stats":g.stats,"period":g.period,"clock":g.clock,"phase":g.phase,
		"timer":g.timer,"paused":g.paused,"finished":g.finished,"elapsed":g.elapsed,"flash":g.flash,
		"slow":g.slow,"callout":g.callout,"fever":g.fever,"last_goal":g.last_goal,"turn":g.turn,"attempts":g.attempts,
		"arena":g.arena,"camera":g.camera.left,
		"players":g.players.map(func(p):return player(p)),"puck":vec(g.puck.pos),
		"owner":g.players.find(g.puck.owner) if g.puck.owner!=null else -1,
		"trail":g.puck.trail.map(func(p):return vec(p)),
		"particles":g.particles.slice(0,80).map(func(p):return [p[0].x,p[0].y,p[3]]),
		"replay":replay,"rules":{"size":r.size,"box":boxes,"pulled":r.pulled,"penalty_count":r.penalty_count,
		"power_goals":r.power_goals,"reason":r.reason,"offender":r.offender,
		"sticks":r.sticks.map(func(s):return vec(s.pos)),"fighters":r.fighters.map(func(p):return player(p)),
		"controls":r.controls,"health":r.health,"guarding":r.guarding,"swing":r.swing,"dodge":r.dodge,"loser":r.loser}}
	# Optional extras for sound and presentation. Protocol 2 clients that do not
	# know them ignore them, and a snapshot without them is still complete.
	state.events=g.events.map(func(e):return [e[0],Fx.KINDS.find(e[1]),snappedf(e[2],.1),snappedf(e[3],.1),snappedf(e[4],.01)])
	if g.phase in ["goal","break","final"]:
		state.log=g.goals.slice(-GOAL_LOG).map(func(q):return [q.team,q.period,snappedf(q.time,.1),q.number,str(q.name).left(24),q.helper_number,str(q.helper).left(24),q.kind])
	if g.phase=="final":state.stars=g.stars()
	if g.phase=="replay":state.slowmo=g.replay_slow()
	if r.extra_foul!="" and g.phase=="verdict":state.extra_foul=r.extra_foul
	return state

const GOAL_LOG=24
func extras_ok(s):
	if s.has("events"):
		if not bounded(s.events,16):return false
		for e in s.events:
			if not arr(e,5) or not whole(e[0],0,1e9) or not whole(e[1],0,Fx.KINDS.size()-1) or not num(e[2],-200,900) or not num(e[3],-200,900) or not num(e[4],0,1):return false
	if s.has("log"):
		if not bounded(s.log,GOAL_LOG):return false
		for q in s.log:
			if not arr(q,8) or not whole(q[0],0,1) or not whole(q[1],1,5) or not num(q[2],0,400) or not whole(q[3],-1,99) or not text(q[4],24) or not whole(q[5],-1,99) or not text(q[6],24) or q[7] not in ["","PP","SH","EN","OT"]:return false
	if s.has("stars"):
		if not bounded(s.stars,3):return false
		for q in s.stars:
			if not arr(q,4) or not whole(q[0],0,1) or not whole(q[1],0,99) or not text(q[2],40) or not text(q[3],40):return false
	if s.has("slowmo") and not s.slowmo is bool:return false
	if s.has("extra_foul") and not text(s.extra_foul,32):return false
	return true

func num(v,lo,hi):
	return (v is int or v is float) and is_finite(float(v)) and float(v)>=lo and float(v)<=hi
func whole(v,lo,hi):return num(v,lo,hi) and float(v)==floor(float(v))
func arr(v,n):return v is Array and v.size()==n
func bounded(v,limit):return v is Array and v.size()<=limit
func pair(v,lo,hi):return arr(v,2) and num(v[0],lo,hi) and num(v[1],lo,hi)
func boolean_pair(v):return arr(v,2) and v[0] is bool and v[1] is bool
func integers(v,n,lo,hi):return arr(v,n) and v.all(func(a):return whole(a,lo,hi))
func as_ints(v):return v.map(func(a):return int(a))
func text(v,maxlen):return v is String and v.length()<=maxlen
func v2(v):return Vector2(float(v[0]),float(v[1]))
func player_ok(p):
	return arr(p,15) and whole(p[0],0,1) and whole(p[1],0,6) and whole(p[2],-1,3) and whole(p[3],0,99) and text(p[4],24) and num(p[5],-50,750) and num(p[6],-50,320) and num(p[7],-1.1,1.1) and num(p[8],-1.1,1.1) and whole(p[9],-1,1) and int(p[9])!=0 and num(p[10],0,1.01) and num(p[11],0,1.01) and num(p[12],0,20) and num(p[13],-1.1,1.1) and whole(p[14],0,19)
func read_player(p):
	var a=Skater.new()
	a.team=int(p[0]);a.slot=int(p[1]);a.human=int(p[2]);a.data={"number":int(p[3]),"last_name":p[4]}
	a.pos=Vector2(p[5],p[6]);a.face=Vector2(p[7],p[8]);a.dir=int(p[9])
	a.stamina=float(p[10]);a.charge=float(p[11]);a.broken=float(p[12]);a.aim=float(p[13]);a.network_pose=int(p[14])
	return a

func valid(s):
	if not s is Dictionary or not s.has_all(["score","stats","period","clock","phase","timer","paused","finished","elapsed","flash","slow","callout","fever","last_goal","turn","attempts","arena","camera","players","puck","owner","trail","particles","replay","rules"]):return false
	if not integers(s.score,2,0,9999) or not arr(s.stats,2) or not integers(s.stats[0],3,0,99999) or not integers(s.stats[1],3,0,99999):return false
	if not whole(s.period,1,5) or not num(s.clock,0,300) or s.phase not in PHASES or not num(s.timer,-10000,100) or not s.paused is bool or not s.finished is bool:return false
	if not num(s.elapsed,0,10000) or not num(s.flash,0,2) or not num(s.slow,0,2) or not text(s.callout,60) or not whole(s.fever,-1,1) or not whole(s.last_goal,-1,1) or not whole(s.turn,0,10000):return false
	if s.phase=="goal" and s.last_goal<0:return false
	if not arr(s.attempts,2):return false
	for a in s.attempts:
		if not bounded(a,500) or not a.all(func(x):return whole(x,0,1)):return false
	if s.phase=="attempt" and (s.turn<1 or s.attempts[(int(s.turn)-1)%2].is_empty()):return false
	if not whole(s.arena,0,3) or not num(s.camera,0,192):return false
	if not bounded(s.players,14) or not s.players.all(player_ok) or not whole(s.owner,-1,s.players.size()-1) or not pair(s.puck,-60,750):return false
	if not bounded(s.trail,5) or not s.trail.all(func(v):return pair(v,-60,750)):return false
	if not bounded(s.particles,80):return false
	for p in s.particles:
		if not arr(p,3) or not num(p[0],-200,900) or not num(p[1],-200,900) or not whole(p[2],0,3):return false
	if not bounded(s.replay,3):return false
	if not s.replay.is_empty():
		if not arr(s.replay,3) or not bounded(s.replay[0],14) or not pair(s.replay[1],-60,750) or not whole(s.replay[2],0,192):return false
		for p in s.replay[0]:
			if not arr(p,7) or not pair(p[0],-60,750) or not whole(p[1],0,19) or not p[2] is bool or not whole(p[3],0,1) or not whole(p[4],0,99) or not p[5] is bool or not whole(p[6],-1,3):return false
	var r=s.rules
	if not r is Dictionary or not r.has_all(["size","box","pulled","penalty_count","power_goals","reason","offender","sticks","fighters","controls","health","guarding","swing","dodge","loser"]):return false
	if not whole(r.size,3,5) or int(r.size)==4 or not arr(r.box,2) or not boolean_pair(r.pulled) or not integers(r.penalty_count,2,0,99999) or not integers(r.power_goals,2,0,99999):return false
	for side in r.box:
		if not bounded(side,2):return false
		for b in side:
			if not arr(b,4) or not whole(b[0],0,99) or not text(b[1],32) or not num(b[2],-1,40) or not b[3] is bool:return false
	if not text(r.reason,40) or not text(r.offender,60) or not bounded(r.sticks,20) or not r.sticks.all(func(v):return pair(v,-60,750)):return false
	if not bounded(r.fighters,2) or not r.fighters.all(player_ok) or not integers(r.controls,2,-1,3) or not pair(r.health,0,100) or not boolean_pair(r.guarding) or not pair(r.swing,0,2) or not pair(r.dodge,0,2) or not whole(r.loser,-1,1):return false
	if s.phase in ["offer","fight","verdict"] and r.fighters.size()!=2:return false
	if s.phase=="verdict" and r.loser<0:return false
	return extras_ok(s)

func apply(g,s):
	if not valid(s):return false
	var previous=g.phase
	g.score=as_ints(s.score);g.stats=[as_ints(s.stats[0]),as_ints(s.stats[1])]
	for k in ["period","fever","last_goal","turn","arena"]:g.set(k,int(s[k]))
	for k in ["clock","timer","elapsed","flash","slow"]:g.set(k,float(s[k]))
	g.phase=s.phase;g.finished=s.finished;g.callout=s.callout
	if g.paused!=s.paused:g.paused=s.paused
	g.attempts=[as_ints(s.attempts[0]),as_ints(s.attempts[1])]
	g.camera.left=float(s.camera)
	g.players=s.players.map(read_player)
	g.puck=Disc.new();g.puck.pos=v2(s.puck);g.puck.trail=s.trail.map(v2)
	if s.owner>=0:g.puck.owner=g.players[int(s.owner)]
	g.particles=s.particles.map(func(p):return [Vector2(p[0],p[1]),Vector2.ZERO,0.1,int(p[2])])
	g.tape=[];g.replay=0
	if not s.replay.is_empty():
		var poses=[]
		for p in s.replay[0]:poses.append([v2(p[0]),int(p[1]),p[2],int(p[3]),int(p[4]),p[5],int(p[6])])
		g.tape=[[poses,v2(s.replay[1]),int(s.replay[2])]]
	var r=g.rules;var q=s.rules
	r.size=int(q.size);r.pulled=q.pulled;r.box=[[],[]]
	for t in 2:
		for b in q.box[t]:r.box[t].append({"entry":{"number":int(b[0])},"reason":b[1],"time":float(b[2]),"minor":b[3]})
	r.penalty_count=as_ints(q.penalty_count);r.power_goals=as_ints(q.power_goals)
	r.reason=q.reason;r.offender=q.offender;r.sticks=q.sticks.map(func(v):return {"pos":v2(v)})
	r.fighters=q.fighters.map(read_player);r.controls=as_ints(q.controls);r.health=q.health;r.guarding=q.guarding;r.swing=q.swing;r.dodge=q.dodge;r.loser=int(q.loser)
	r.extra_foul=s.get("extra_foul","")
	g.guest_slowmo=s.get("slowmo",false)
	if s.has("log"):
		g.goals=s.log.map(func(q):return {"team":int(q[0]),"period":int(q[1]),"time":float(q[2]),"number":int(q[3]),"name":q[4],"helper_number":int(q[5]),"helper":q[6],"kind":q[7]})
	if s.has("stars"):g.guest_stars=s.stars.map(func(q):return [int(q[0]),int(q[1]),q[2],q[3]])
	if s.has("events"):
		for e in s.events:
			if int(e[0])<=g.event_serial:continue
			g.event_serial=int(e[0])
			g.fx.react(g,Fx.KINDS[int(e[1])],Vector2(e[2],e[3]),float(e[4]))
	elif previous!=g.phase:
		# A host from before the event list: fall back to the phase change.
		var kind={"goal":"goal","live":"faceoff","break":"buzzer","final":"final","penalty":"whistle"}.get(g.phase,"")
		if kind!="":g.fx.react(g,kind,g.puck.pos,1.0)
	return true
