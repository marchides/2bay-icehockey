extends Node
var checks=0
var errors=0
func verify(ok,msg):
	checks+=1
	if not ok:
		push_error(msg)
		errors+=1
func _ready():
	call_deferred("run")
func game():
	var g=load("res://src/scenes/game.tscn").instantiate()
	g.testing=true
	add_child(g)
	g.phase="live"
	return g
func physics(g):
	g.testing=false
	g._physics_process(1.0/60)
	g.testing=true
func run():
	GameData.SAVE_PATH="user://bays_net_pause_test.json"
	GameData.mode="Exhibition"
	GameData.sides=[27,1]
	GameData.humans=[0,1,-1,-1]
	InputManager.reset_sources()
	var h=game()
	var g=game()
	NetMatch.playing=true
	NetMatch.connected=true
	NetMatch.status="playing"
	NetMatch.role="guest"
	NetMatch.queue_local(13)
	NetMatch.queue_local(4)
	InputManager.touch_vector=Vector2.RIGHT
	InputManager.touch_down[4]=true
	InputManager.touch_taps[4]=true
	g.pad.fingers[1]=4
	g.testing=false
	g._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	g.testing=true
	var pause_intent=NetMatch.local_taps.duplicate()
	verify(pause_intent==[11],"guest focus loss queues pause command")
	verify(InputManager.touch_vector==Vector2.ZERO and InputManager.touch_down.is_empty() and InputManager.touch_taps.is_empty() and g.pad.fingers.is_empty(),"focus loss clears guest movement and charge")
	NetMatch.role="host"
	NetMatch.last_received=NetMatch.now()-.75
	var p=h.players.filter(func(x):return x.human==1)[0]
	p.charge=.6
	physics(h)
	var clock=h.clock
	var score=h.score.duplicate()
	verify(h.paused and p.charge==0,"host watchdog pauses and clears charged shot")
	NetMatch.handle({"type":"input","seq":1,"move":[0,0],"down":[],"taps":pause_intent})
	physics(h)
	verify(h.paused and h.clock==clock and h.score==score and p.charge==0,"late automatic pause must be idempotent and not advance play")
	print("DELAYED_PAUSE: paused=",h.paused," clock=",h.clock," expected=",clock)
	# A repeated pause is never a Resume; explicit Resume requires a different command.
	NetMatch.handle({"type":"input","seq":2,"move":[0,0],"down":[],"taps":[11]})
	physics(h)
	verify(h.paused and h.clock==clock,"duplicate pause intent cannot toggle")
	NetMatch.role="guest"
	NetMatch.local_taps.clear()
	g.paused=true
	g.touch_resume()
	var resume_intent=NetMatch.local_taps.duplicate()
	verify(resume_intent==[13],"resume has explicitly distinct intent")
	NetMatch.role="host"
	NetMatch.handle({"type":"input","seq":3,"move":[0,0],"down":[],"taps":resume_intent})
	physics(h)
	verify(not h.paused and h.clock<clock,"explicit resume restarts clock once")
	var live_clock=h.clock
	NetMatch.handle({"type":"input","seq":4,"move":[0,0],"down":[],"taps":[13]})
	physics(h)
	verify(not h.paused and h.clock<live_clock,"duplicate Resume cannot pause")
	NetMatch.handle({"type":"input","seq":5,"move":[1,0],"down":[4],"taps":[13,11,4]})
	physics(h)
	verify(h.paused and p.charge==0 and NetMatch.remote_move==Vector2.ZERO and NetMatch.remote_down.is_empty(),"pause wins coalesced conflicting intents and neutralises input")
	# P1 touchscreen host loses focus before releasing either finger. A
	# neutral movement vector alone is insufficient: the skater stores charge.
	InputManager.touch_mode=true
	InputManager.touch_first=true
	InputManager.reset_sources()
	h.assign()
	var local=h.players.filter(func(x):return x.human==0)[0]
	h.testing=false
	h.touch_resume()
	h.phase="live"
	h.puck.carry(local)
	local.charge=0
	local.vel=Vector2.ZERO
	h.pad.fingers[0]=0
	h.pad.fingers[1]=4
	InputManager.touch_vector=Vector2.RIGHT
	InputManager.touch_down[4]=true
	InputManager.touch_taps[4]=true
	h.human(local,.25)
	verify(local.charge>.3 and local.vel.x>0,"mobile host can charge while skating")
	var shots=h.stats[local.team][0]
	h._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	verify(h.paused and InputManager.move(0)==Vector2.ZERO and not InputManager.pressed(0,4) and h.pad.fingers.is_empty(),"host focus loss neutralises both fingers")
	verify(local.charge==0,"host focus loss cancels pending shot")
	h.touch_resume()
	var velocity_before=local.vel.length()
	h.human(local,1.0/60)
	verify(not h.paused and h.puck.owner==local and h.stats[local.team][0]==shots and local.charge==0,"Explicit resume must not fire a ghost shot")
	verify(local.vel.length()<velocity_before,"host resumes with neutral input and normal deceleration")
	# After resuming, a deliberately held new shot must still work.
	h.puck.carry(local)
	InputManager.touch_down[4]=true
	h.human(local,.25)
	verify(local.charge>.3,"new deliberate shot charges")
	InputManager.touch_down.erase(4)
	h.human(local,1.0/60)
	verify(h.stats[local.team][0]==shots+1,"new deliberate release shoots exactly once")
	h.testing=true
	NetMatch.close_room()
	h.queue_free()
	g.queue_free()
	print("PAUSE CHECKS ",checks," failures ",errors)
	get_tree().quit(1 if errors else 0)
