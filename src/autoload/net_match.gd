extends Node
# Private two-device exhibition transport. Host owns all hockey simulation.
signal changed
# Version 2 makes guest pause/resume idempotent and supports four regional arenas.
const PROTOCOL=2
# Explicit idempotent pause intents, not a shared toggle.
const PAUSE_REQUEST=11
const RESUME_REQUEST=13
var socket: WebSocketPeer
var role=""
var status="idle"
var code=""
var message=""
var connected=false
var playing=false
var pending={}
var deadline=0.0
var last_received=0.0
var remote_move=Vector2.ZERO
var remote_down=[]
var remote_taps=[]
var remote_seq=-1
var outgoing_seq=0
var state_seq=-1
var latest={}
var local_taps=[]
var elapsed_send=0.0
var saved_settings={}

func endpoint():
	if OS.has_feature("web"):
		var browser=JavaScriptBridge.get_interface("window")
		var override=JavaScriptBridge.eval("(()=>{const v=new URLSearchParams(location.search).get('relay');if(!v)return null;try{const u=new URL(v);return ['localhost','127.0.0.1'].includes(location.hostname)&&['localhost','127.0.0.1'].includes(u.hostname)&&u.protocol==='ws:'?u.href:null}catch{return null}})()",true)
		if override is String and (override.begins_with("ws://") or override.begins_with("wss://")):return override
		return str(JavaScriptBridge.eval("(()=>{const u=new URL('relay',location.href);u.protocol=location.protocol==='https:'?'wss:':'ws:';return u.href})()",true))
	var value=OS.get_environment("BAYS_RELAY")
	return value if not value.is_empty() else "wss://kubasek.vip/HockeyLabV2/relay"

func now():return Time.get_ticks_msec()/1000.0

func request(action,room=""):
	close_room()
	role="host" if action=="create" else "guest"
	pending={"type":action,"protocol":PROTOCOL}
	if action=="join":pending.code=room.to_upper()
	socket=WebSocketPeer.new()
	if socket.connect_to_url(endpoint())!=OK:
		status="error";message="Cannot open relay";changed.emit();return false
	status="connecting";message="Connecting...";deadline=now()+10.0;changed.emit()
	return true

func send_packet(data):
	if socket==null or socket.get_ready_state()!=WebSocketPeer.STATE_OPEN:return false
	return socket.send_text(JSON.stringify(data))==OK

func fail(msg):
	print("[NetMatch] ",msg)
	message=msg
	status="error"
	connected=false
	remote_move=Vector2.ZERO;remote_down.clear();remote_taps.clear();local_taps.clear()
	if socket!=null:socket.close()
	# Game notices this status and freezes; it remains until the player exits.
	changed.emit()

func close_room():
	if socket!=null:
		if socket.get_ready_state()==WebSocketPeer.STATE_OPEN:send_packet({"type":"leave"})
		socket.close()
	socket=null;connected=false;playing=false;status="idle";role="";code="";message=""
	pending={};latest={};remote_seq=-1;state_seq=-1;outgoing_seq=0
	remote_move=Vector2.ZERO;remote_down.clear();remote_taps.clear();local_taps.clear()
	restore_settings()

func restore_settings():
	for key in saved_settings:
		GameData.config[key]=saved_settings[key]
	saved_settings.clear()

func _process(_dt):
	if socket==null:return
	socket.poll()
	var state=socket.get_ready_state()
	if status=="connecting":
		if state==WebSocketPeer.STATE_OPEN:
			if not send_packet(pending):fail("Could not request room");return
			status="waiting";deadline=now()+10.0;pending={}
		elif state==WebSocketPeer.STATE_CLOSED or now()>deadline:fail("Relay unavailable");return
	if status=="error":return
	if state==WebSocketPeer.STATE_CLOSED or state==WebSocketPeer.STATE_CLOSING:
		fail("Connection ended");return
	if status=="waiting" and now()>deadline:fail("Room request timed out");return
	if state!=WebSocketPeer.STATE_OPEN:return
	while socket.get_available_packet_count()>0:
		var packet=socket.get_packet()
		if packet.size()>65536:fail("Invalid relay packet");return
		var data=JSON.parse_string(packet.get_string_from_utf8())
		if not data is Dictionary:fail("Invalid relay packet");return
		handle(data)
		if status=="error":return
	if playing and now()-last_received>4.0:
		fail("Other device stopped responding")

func handle(data):
	var kind=str(data.get("type",""))
	match kind:
		"created":
			if role!="host" or status!="waiting":return
			if data.get("protocol",0)!=PROTOCOL:fail("Incompatible relay version");return
			code=str(data.get("code",""))
			status="room";message="Waiting for Player 2";changed.emit()
		"joined":
			if role!="guest" or status!="waiting":return
			if data.get("protocol",0)!=PROTOCOL:fail("Incompatible relay version");return
			code=str(data.get("code",""));status="room";connected=true;message="Waiting for host";changed.emit()
		"peer":
			if not bool(data.get("connected",false)):fail("Other player disconnected");return
			connected=true;last_received=now();message="Player 2 connected";changed.emit()
		"start":
			if role!="guest" or status!="room":return
			if not valid_start(data):fail("Invalid match setup");return
			begin(data)
		"input":
			if role!="host" or not playing:return
			var seq=int(data.get("seq",-1))
			if seq<=remote_seq:return
			var movement=data.get("move",[])
			if not movement is Array or movement.size()!=2:return
			if not data.get("down") is Array or not data.get("taps") is Array:return
			remote_seq=seq;remote_move=Vector2(float(movement[0]),float(movement[1])).limit_length(1)
			remote_down=data.down.map(func(n):return int(n))
			for tap in data.taps:
				if int(tap) not in remote_taps:remote_taps.append(int(tap))
			last_received=now()
		"snapshot":
			if role!="guest" or not playing:return
			var seq=int(data.get("seq",-1))
			if seq<=state_seq or not data.get("state") is Dictionary:return
			state_seq=seq;latest=data.state;last_received=now()
		"error":
			if not playing:fail(str(data.get("message","Room error")).left(100))

func valid_start(d):
	for k in ["home","away"]:
		var v=d.get(k)
		if not (v is int or v is float) or not is_finite(float(v)) or v!=floor(v) or v<0 or v>=GameData.CLUB_COUNT:return false
	return d.home!=d.away and d.get("coop") is bool and d.get("settings") is Dictionary

func start_match(home,away,coop):
	if role!="host" or not connected or status!="room":return false
	var d={"type":"start","home":home,"away":away,"coop":coop,"settings":{"period_minutes":int(GameData.config.period_minutes),"skaters":int(GameData.config.skaters),"shootout_rounds":int(GameData.config.shootout_rounds)}}
	if not valid_start(d) or not send_packet(d):return false
	begin(d);return true

func begin(d):
	for key in ["period_minutes","skaters","shootout_rounds"]:saved_settings[key]=GameData.config[key]
	var s=d.settings
	GameData.config.period_minutes=clampi(int(s.get("period_minutes",2)),1,5)
	GameData.config.skaters=3 if int(s.get("skaters",5))==3 else 5
	GameData.config.shootout_rounds=clampi(int(s.get("shootout_rounds",3)),1,10)
	GameData.mode="Exhibition";GameData.sides=[int(d.home),int(d.away)]
	GameData.humans=[0,0 if d.coop else 1,-1,-1]
	playing=true;connected=true;status="playing";last_received=now()
	remote_move=Vector2.ZERO;remote_down.clear();remote_taps.clear();local_taps.clear()
	remote_seq=-1;state_seq=-1;outgoing_seq=0;latest={};elapsed_send=0
	get_tree().change_scene_to_file("res://src/scenes/game.tscn")

func host():return playing and role=="host"
func guest():return playing and role=="guest"
# Each device plays one skater: the host's P1 or the guest's P2.
func local_slot():return 1 if guest() else 0
func input_for_remote(n):return host() and n==1

func remote_fresh():return connected and now()-last_received<0.5
func take_remote(action):
	if action in remote_taps:
		remote_taps.erase(action);return true
	return false

func queue_local(action):
	# If focus is lost, pending gameplay/resume edges are no longer valid.
	if action==PAUSE_REQUEST:local_taps.clear()
	elif action==RESUME_REQUEST:local_taps.erase(PAUSE_REQUEST)
	if action not in local_taps:local_taps.append(action)

func send_input(dt):
	if not guest() or not connected:return
	# Sample taps on every physics tick, send at 30Hz so a single-tick edge survives.
	for j in 11:
		if InputManager.tap(0,j):queue_local(j)
	elapsed_send+=dt
	if elapsed_send<0.033:return
	elapsed_send=0.0
	var v=InputManager.move(0)
	var down=[]
	for j in 11:
		if InputManager.pressed(0,j):down.append(j)
	outgoing_seq+=1
	if send_packet({"type":"input","seq":outgoing_seq,"move":[v.x,v.y],"down":down,"taps":local_taps}):local_taps.clear()

func send_snapshot(dt,game):
	if not host() or not connected:return
	elapsed_send+=dt
	if elapsed_send<0.05:return
	elapsed_send=0.0;outgoing_seq+=1
	send_packet({"type":"snapshot","seq":outgoing_seq,"state":game.net_codec.encode(game)})
