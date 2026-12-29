extends RefCounted
# Broadcast graphics: match intro, goal banner, replay frame, intermission,
# results and the pause menu. All of it is drawn from the match state, so both
# devices of a two-device match see the same thing.
const Ice=preload("res://src/scenes/ice.gd")

func ease_out(t):
	var q=1.0-clampf(t,0,1)
	return 1.0-q*q*q

func card(x,y,w,h,edge=Pixel.cyan):
	Pixel.box(x+3,y+3,w,h,Color("050d1c"))
	Pixel.box(x,y,w,h,Color("345774"))
	Pixel.box(x+1,y+1,w-2,h-2,Color("0f243e"))
	Pixel.box(x,y,w,2,edge)

func club_colours(t):
	var c=GameData.match_club(t).colors
	return [Pixel.backing(c[0]),Color(c[1]),Color(c[2])]

func shorten(s,n):
	s=str(s)
	return s if s.length()<=n else s.left(n-1).strip_edges()+"."

# The club's colours as slanted ribbon ends.
func ribbon(x,y,w,h,colours,side):
	Pixel.box(x,y,w,h,colours[0])
	Pixel.box(x,y,w,int(h/2),colours[0].lightened(.07))
	for j in h:
		var lean=int(j/3)
		var at=x+w-14-lean if side==0 else x+6+lean
		Pixel.box(at,y+j,4,1,colours[1])
		Pixel.box(at+(6 if side==0 else -4),y+j,2,1,colours[2])

func venue(g):
	if GameData.infernal_match():return str(GameData.match_club(1).area)
	return GameData.RINK_NAMES[g.arena]

func occasion(g):
	if NetMatch.playing:return "TWO-DEVICE MATCH"
	if GameData.infernal_match():return "INFERNAL CUP   MATCH %d OF 16"%(InfernalManager.active_match+1)
	if GameData.mode in ["Season","Quick Cup"]:
		var stage=str(SeasonManager.stage).to_upper()
		return ("QUICK CUP   " if SeasonManager.cup else "SEASON   " if stage!="SEASON" else "")+(stage if stage!="SEASON" else "SEASON FIXTURE")
	return "EXHIBITION"

# ---- Opening face-off ------------------------------------------------------
func opening(g):
	var spent=g.OPENING+g.FACEOFF-g.timer
	var leaving=clampf((spent-g.OPENING+.35)/.35,0,1)
	var slide=ease_out(spent/.45)*(1.0-leaving*leaving)
	var reduced=GameData.config.reduce_shake or GameData.config.reduce_flashing
	if reduced:slide=1.0 if leaving<1 else 0.0
	if slide<=0:return
	var out=roundi((1.0-slide)*242)
	for t in 2:
		var x=-out if t==0 else 240+out
		var club=GameData.match_club(t)
		var c=club_colours(t)
		ribbon(x,84,240,96,c,t)
		Pixel.box(x,82,240,2,c[1])
		Pixel.box(x,180,240,2,c[1])
		Pixel.box(x,150,240,30,Color("08162c"))
		var cx=x+(104 if t==0 else 136)
		Pixel.match_crest(t,cx-32,85,2)
		Pixel.txt(club.full_name,cx,155,Pixel.snow,1,true)
		Pixel.txt("HOME" if t==0 else "AWAY",cx,167,Pixel.gold if t==0 else Pixel.muted,1,true)
	if slide>.93:
		Pixel.box(222,118,36,25,Pixel.ink)
		Pixel.box(223,119,34,23,Color("18344e"))
		Pixel.txt("VS",241,124,Pixel.gold,2,true)
	var drop=roundi((1.0-slide)*60)
	Pixel.box(70,56-drop,340,22,Pixel.ink)
	Pixel.box(70,56-drop,340,1,Pixel.cyan)
	Pixel.txt(venue(g),240,60-drop,Pixel.snow,1,true)
	Pixel.txt(occasion(g),240,69-drop,Pixel.gold,1,true)

# ---- Goal ------------------------------------------------------------------
func clock_text(seconds):return "%d:%02d"%[int(seconds/60),int(seconds)%60]

func goal(g):
	var spent=g.GOAL_TIME-g.timer
	var c=club_colours(g.last_goal)
	var slide=ease_out((spent-.08)/.32)
	if GameData.config.reduce_shake:slide=1.0
	var x=roundi(-484*(1.0-slide))
	Pixel.box(x,203,480,46,Pixel.ink)
	ribbon(x,204,480,44,c,0)
	Pixel.box(x,203,480,1,c[1])
	Pixel.box(x,248,480,1,c[1])
	Pixel.match_crest(g.last_goal,x+8,210,1)
	var word="GOAL!"
	for i in word.length():
		var hop=0 if GameData.config.reduce_shake else roundi(maxf(0.0,sin(spent*9.0-i*.75))*4.0*clampf(1.4-spent,0,1))
		Pixel.txt(word[i],x+51+i*24,216-hop,Pixel.ink,4)
		Pixel.txt(word[i],x+49+i*24,213-hop,Pixel.gold,4)
	var club=GameData.match_club(g.last_goal)
	var entry=g.goals[-1] if not g.goals.is_empty() and g.goals[-1].team==g.last_goal else null
	if entry==null or entry.number<0:
		Pixel.txt(shorten(club.full_name,38),x+186,214,Pixel.snow)
		Pixel.txt("%d - %d"%[g.score[0],g.score[1]],x+186,229,Pixel.gold)
		return
	var count=g.goals.filter(func(q):return q.team==entry.team and q.number==entry.number and q.name==entry.name).size()
	Pixel.txt("#%d %s"%[entry.number,shorten(entry.name,13)],x+186,210,Pixel.snow,2)
	Pixel.txt("ASSIST  #%d %s"%[entry.helper_number,entry.helper] if entry.helper_number>=0 else "UNASSISTED",x+186,227,Pixel.muted if c[0].get_luminance()<.12 else Pixel.snow)
	var extra={"PP":"POWER PLAY","SH":"SHORT-HANDED","EN":"EMPTY NET","OT":"OVERTIME WINNER"}.get(entry.kind,"")
	if count==3:extra="HAT-TRICK!"
	elif count==2 and extra=="":extra="2ND OF THE MATCH"
	elif count>3:extra="%d GOALS!"%count
	Pixel.txt(shorten(club.name,16)+"   "+clock_text(entry.time)+("   "+extra if extra!="" else ""),x+186,238,Pixel.gold)

# ---- Replay ----------------------------------------------------------------
func replay(g):
	var slow=g.replay_slow()
	Pixel.box(0,19,480,9,Pixel.ink)
	Pixel.box(0,245,480,9,Pixel.ink)
	Pixel.box(6,32,92 if slow else 62,13,Pixel.ink)
	Pixel.box(6,32,92 if slow else 62,1,Pixel.coral)
	if GameData.config.reduce_flashing or int(g.elapsed*3)%2==0:Pixel.box(11,36,5,5,Pixel.coral)
	Pixel.txt("SLOW MOTION" if slow else "REPLAY",21,35,Pixel.snow)
	var hint="TAP NEXT TO SKIP" if InputManager.touch_enabled() else "SHOOT TO SKIP"
	Pixel.txt(hint,240,246,Pixel.muted,1,true)

# ---- Match summary ---------------------------------------------------------
func bars(g,x,y,w,rows,pitch=13):
	# Each figure sits beside its own share of a bar, split between the clubs.
	for i in rows.size():
		var label=rows[i][0]
		var a=int(rows[i][1])
		var b=int(rows[i][2])
		var yy=y+i*pitch
		var half=int(w/2)-46
		var peak=maxi(1,maxi(a,b))
		var left=roundi(float(a)/peak*(half-24))
		var right=roundi(float(b)/peak*(half-24))
		var cx=x+int(w/2)
		Pixel.txt(label,cx,yy,Pixel.muted,1,true)
		Pixel.box(cx-46-(half-24),yy+1,half-24,5,Color("1b3550"))
		Pixel.box(cx+46,yy+1,half-24,5,Color("1b3550"))
		Pixel.box(cx-46-left,yy+1,left,5,Pixel.cyan)
		Pixel.box(cx+46,yy+1,right,5,Pixel.gold)
		var text=str(a)
		Pixel.txt(text,x+18-text.length()*6,yy,Pixel.snow if a>=b else Pixel.muted)
		Pixel.txt(b,x+w-18,yy,Pixel.snow if b>=a else Pixel.muted)

func figures(g):
	var r=g.rules
	return [["SHOTS",g.stats[0][0],g.stats[1][0]],["HITS",g.stats[0][1],g.stats[1][1]],["SAVES",g.stats[0][2],g.stats[1][2]],["PENALTIES",r.penalty_count[0],r.penalty_count[1]]]

func scoreline(g,y,scale=3):
	for t in 2:
		Pixel.match_crest(t,(76 if t==0 else 372),y-6)
		var club=GameData.match_club(t)
		Pixel.txt(shorten(club.name,14),(160 if t==0 else 320),y+7,Pixel.snow,1,true)
	Pixel.txt("%d-%d"%[g.score[0],g.score[1]],240,y,Pixel.gold,scale,true)

func intermission(g):
	var spent=g.BREAK_TIME-g.timer
	var lift=roundi((1.0-ease_out(spent/.35))*-130) if not GameData.config.reduce_shake else 0
	card(62,28+lift,356,128,Pixel.cyan)
	Pixel.txt({1:"END OF THE FIRST",2:"END OF THE SECOND",3:"SUDDEN DEATH NEXT"}.get(g.period,"INTERMISSION"),240,35+lift,Pixel.gold,1,true)
	scoreline(g,50+lift)
	Pixel.box(74,78+lift,332,1,Color("2c4d69"))
	bars(g,82,84+lift,316,figures(g),12)
	var line="NO GOALS YET"
	if not g.goals.is_empty():
		var q=g.goals[-1]
		line="LAST GOAL  %s  P%d %s"%[("#%d %s"%[q.number,q.name]) if q.number>=0 else GameData.match_club(q.team).name,q.period,clock_text(q.time)]
	Pixel.txt(line,240,135+lift,Pixel.snow,1,true)
	Pixel.txt("TAP NEXT TO CONTINUE" if InputManager.touch_enabled() else "SHOOT TO CONTINUE",240,146+lift,Pixel.cyan,1,true)

func resurfacer(x,y,elapsed):
	# The rink attendant's ice resurfacer, side on, leaving wet ice behind.
	var bob=int(elapsed*6)%2
	Pixel.box(x-30,y+13,58,3,Color("9cc3da"))
	Pixel.box(x-24,y-12+bob,46,20,Pixel.ink)
	Pixel.box(x-23,y-11+bob,44,18,Color("d9434f"))
	Pixel.box(x-23,y-11+bob,44,5,Color("f4756f"))
	Pixel.box(x-23,y+1+bob,44,3,Pixel.snow)
	Pixel.box(x+3,y-17+bob,18,8,Pixel.ink)
	Pixel.box(x+4,y-16+bob,16,7,Color("e8eef4"))
	# Driver in a beanie.
	Pixel.box(x-12,y-27+bob,10,16,Pixel.ink)
	Pixel.box(x-11,y-18+bob,8,8,Color("2f6f9c"))
	Pixel.box(x-10,y-23+bob,6,5,Color("f3b080"))
	Pixel.box(x-11,y-26+bob,8,3,Pixel.gold)
	Pixel.box(x-5,y-22+bob,1,1,Pixel.ink)
	Pixel.box(x-4,y-14+bob,8,2,Color("f3b080"))
	Pixel.box(x+4,y-20+bob,2,7,Pixel.ink)
	for wheel in [-15,14]:
		Pixel.box(x+wheel-4,y+5,9,9,Pixel.ink)
		Pixel.box(x+wheel-2,y+7,5,5,Color("4a607a"))
		Pixel.box(x+wheel+(1 if bob else -1),y+8,1,2,Pixel.snow)
	# Conditioner and towel dragging at the back.
	Pixel.box(x-33,y+6+bob,10,7,Pixel.ink)
	Pixel.box(x-32,y+7+bob,8,3,Color("8fa7bd"))
	Pixel.box(x-34,y+13,10,2,Color("dfeefa"))

func result(g):
	var spent=maxf(0.0,.35-g.timer)
	var lift=roundi((1.0-ease_out(spent/.4))*-240) if not GameData.config.reduce_shake else 0
	var winner=int(g.score[1]>g.score[0])
	var c=club_colours(winner)
	card(44,22+lift,392,228,c[1])
	ribbon(45,24+lift,390,45,c,0)
	Pixel.match_crest(winner,54,30+lift)
	var ending={4:"FINAL / OVERTIME",5:"FINAL / SHOOTOUT"}.get(g.period,"FINAL")
	Pixel.txt(ending,96,30+lift,Pixel.gold)
	Pixel.txt("%s WIN"%shorten(GameData.match_club(winner).full_name,40),96,45+lift,Pixel.snow)
	if GameData.humans.max()>=0:
		var ours=GameData.humans.any(func(h):return h==winner)
		Pixel.txt("" if ours and GameData.humans.any(func(h):return h==1-winner) else "YOUR CLUB TAKES IT!" if ours else "BACK TO THE DRESSING ROOM",96,56+lift,Pixel.gold if ours else Pixel.muted)
	scoreline(g,80+lift)
	var rows=figures(g)
	rows.append(["PP GOALS",g.rules.power_goals[0],g.rules.power_goals[1]])
	bars(g,70,106+lift,340,rows,11)
	Pixel.box(56,163+lift,368,1,Color("2c4d69"))
	# Scoring on the left, three stars on the right.
	Pixel.txt("SCORING",58,168+lift,Pixel.cyan)
	var shown=g.goals.slice(-5)
	if shown.is_empty():Pixel.txt("SETTLED IN THE SHOOTOUT" if g.period==5 else "NO GOALS",58,180+lift,Pixel.muted)
	elif g.goals.size()>5:Pixel.txt("+%d EARLIER"%(g.goals.size()-5),110,168+lift,Pixel.muted)
	for i in shown.size():
		var q=shown[i]
		var y=180+i*10+lift
		Pixel.box(58,y,3,7,club_colours(q.team)[1])
		Pixel.txt("%s %s  %s %s"%[{4:"OT"}.get(q.period,"P%d"%q.period),clock_text(q.time),("#%d %s"%[q.number,shorten(q.name,11)]) if q.number>=0 else shorten(GameData.match_club(q.team).name,14),q.kind if q.kind!="OT" else ""],65,y,Pixel.snow)
	Pixel.txt("THREE STARS",252,168+lift,Pixel.gold)
	var best=g.stars()
	for i in best.size():
		if spent<.5+i*.28 and not GameData.config.reduce_flashing:break
		var q=best[i]
		var y=180+i*16+lift
		star(252,y,Pixel.gold)
		Pixel.box(266,y,3,7,club_colours(q[0])[1])
		Pixel.txt("#%d %s"%[q[1],shorten(q[2],13)],273,y+1,Pixel.snow)
		Pixel.txt(q[3],424-str(q[3]).length()*6,y+1,Pixel.muted)
	var failed=(GameData.infernal_match() and not g.infernal_saved) or not g.season_saved
	var line="SAVE FAILED - RETRY TO CONTINUE" if failed else ("TAP NEXT TO CONTINUE" if InputManager.touch_enabled() else "ENTER TO CONTINUE")
	if failed or GameData.config.reduce_flashing or int(g.elapsed*2)%3!=2:Pixel.txt(line,240,238+lift,Pixel.coral if failed else Pixel.cyan,1,true)

func star(x,y,colour):
	for row in [[4,0,1],[4,1,1],[3,2,3],[0,3,9],[1,4,7],[2,5,5],[2,6,5],[1,7,2],[6,7,2]]:Pixel.box(x+row[0],y+row[1],row[2],1,colour)

# ---- Pause -----------------------------------------------------------------
func pause_row(i):return Rect2(136+i*106,92,102,22)

func pause(g):
	var touch=InputManager.touch_enabled()
	card(72,34,336,196,Pixel.cyan)
	Pixel.txt("TIME OUT",240,43,Pixel.gold,2,true)
	Pixel.txt("%s   %s   %d - %d"%[["","1ST PERIOD","2ND PERIOD","3RD PERIOD","OVERTIME","SHOOTOUT"][g.period],clock_text(ceilf(g.clock)),g.score[0],g.score[1]],240,64,Pixel.snow,1,true)
	var stuck=GameData.infernal_match() and not InputManager.available(0)
	var note=""
	if stuck:note="RECONNECT PLAYER 1 TO RESUME"
	elif GameData.mode in ["Season","Quick Cup"] and not GameData.infernal_match():note="LEAVING NOW MEANS REPLAYING THIS FIXTURE"
	elif GameData.infernal_match():note="LEAVING NOW MEANS REPLAYING THIS MATCH"
	if note!="":Pixel.txt(note,240,77,Pixel.coral if stuck else Pixel.muted,1,true)
	if not touch:
		for i in 2:
			var r=pause_row(i)
			var on=g.pause_idx==i
			Pixel.box(r.position.x,r.position.y,r.size.x,r.size.y,Pixel.cyan if on else Color("335679"))
			Pixel.box(r.position.x+1,r.position.y+1,r.size.x-2,r.size.y-2,Color("35ccc9") if on else Color("1c3857"))
			Pixel.box(r.position.x+1,r.position.y+11,r.size.x-2,10,Color("22b8bd") if on else Color("132945"))
			Pixel.txt(["RESUME","EXIT MATCH"][i],r.get_center().x,r.position.y+8,Pixel.ink if on else Pixel.snow,1,true)
	Pixel.box(84,122,312,1,Color("2c4d69"))
	controls(g,touch)
	penalties(g)

func controls(g,touch):
	var user=-1
	for i in 4:
		if user<0 and GameData.humans[i]>=0 and not NetMatch.input_for_remote(i):user=i
	if NetMatch.guest():user=0
	if touch:
		Pixel.txt("HOLD SHOOT TO CHARGE, RELEASE TO FIRE",240,129,Pixel.muted,1,true)
		Pixel.txt("HOLD TURBO AND HIT TO CHALLENGE",240,140,Pixel.muted,1,true)
		return
	if user<0:return
	var names=["SHOOT","PASS","CHECK","DEKE","TURBO","SWITCH"]
	var source=InputManager.source(user)
	Pixel.txt("P%d  %s"%[user+1 if not NetMatch.guest() else 2,InputManager.source_label(user).trim_suffix(" (connected)")],240,128,Pixel.cyan,1,true)
	for j in 6:
		var key=["A","X","B","Y","RB","LB"][j] if source.begins_with("pad") else OS.get_keycode_string(int(GameData.bindings[int(source.right(1))-1][j+4])) if source.begins_with("keys") else "?"
		var x=92+(j%3)*102
		var y=141+int(j/3)*12
		Pixel.txt(names[j],x,y,Pixel.muted)
		Pixel.txt(key.left(7),x+44,y,Pixel.snow)

func penalties(g):
	var y=172
	Pixel.box(84,y-5,312,1,Color("2c4d69"))
	var any=false
	for t in 2:
		for j in g.rules.box[t].size():
			any=true
			var item=g.rules.box[t][j]
			var x=88+t*156
			Pixel.box(x,y+j*20,2,16,Pixel.gold if item.get("minor",true) else Pixel.coral)
			Pixel.txt("#%02d  %ds"%[item.entry.number,ceili(item.time)],x+6,y+j*20,Pixel.snow)
			Pixel.txt(item.reason,x+6,y+9+j*20,Pixel.muted)
	if not any:bars(g,96,y+2,288,figures(g),12)
