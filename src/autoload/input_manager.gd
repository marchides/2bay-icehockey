extends Node
const ACTIONS=["up","down","left","right","shoot","pass","check","deke","turbo","switch","goalie"]
const KEYS=[[KEY_W,KEY_S,KEY_A,KEY_D,KEY_SPACE,KEY_E,KEY_Q,KEY_F,KEY_SHIFT,KEY_TAB,KEY_G],[KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_K,KEY_J,KEY_L,KEY_I,KEY_O,KEY_U,KEY_P]]
const PAD=[JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_A,JOY_BUTTON_X,JOY_BUTTON_B,JOY_BUTTON_Y,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_BACK]
const DEFAULT_SLOTS=["keys1","keys2","pad1","pad2"]
const SOURCES=["keys1","keys2","pad1","pad2","pad3","pad4","touch","off"]
var devices=[-1,-1,-1,-1]
# Numbered gamepads are stable until disconnected; removing one cannot shift
# every other player's assignment or release another player's held controls.
var ports=[-1,-1,-1,-1]
# touch_mode: the screen can be touched. touch_first: touch is the main way in,
# as on a phone. A laptop with a touch screen is only the first of these.
var touch_mode=false
var touch_first=false
var touch_down={}
var touch_taps={}
var touch_vector=Vector2.ZERO
func clear_touch():
	touch_down.clear()
	touch_taps.clear()
	touch_vector=Vector2.ZERO

func _ready():
	touch_mode=DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	touch_first=touch_mode
	if OS.has_feature("web"):
		touch_mode=touch_mode or JavaScriptBridge.eval("navigator.maxTouchPoints > 0",true)
		# A mouse or trackpad as the primary pointer means there is a keyboard too.
		touch_first=touch_mode and (OS.has_feature("web_android") or OS.has_feature("web_ios") or JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches",true))
	if touch_mode:
		get_window().content_scale_stretch=Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	if GameData.bindings.size()!=2 or not GameData.bindings.all(func(row):return row is Array and row.size() in [10,11]):
		GameData.bindings=KEYS.duplicate(true)
	for i in 2:
		# Old saves have ten bindings. Preserve any remapped G or P key.
		if GameData.bindings[i].size()==10:
			for candidate in [KEYS[i][10],KEY_H,KEY_B,KEY_N,KEY_M,KEY_R,KEY_T,KEY_V,KEY_X,KEY_Z,KEY_C,KEY_Y,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0]:
				if candidate not in GameData.bindings[0] and candidate not in GameData.bindings[1]:
					GameData.bindings[i].append(candidate)
					break
		for j in ACTIONS.size():
			var key=GameData.bindings[i][j]
			if not (key is int or key is float) or key<1 or key>0x7fffff:
				GameData.bindings[i][j]=KEYS[i][j]
			else:GameData.bindings[i][j]=int(key)
	GameData.control_slots=validated_slots(GameData.control_slots)
	Input.joy_connection_changed.connect(connect_pad)
	for device in Input.get_connected_joypads():connect_pad(device,true)
	rebuild()

func default_slots():
	var result=DEFAULT_SLOTS.duplicate()
	if touch_first:result[0]="touch"
	return result

# Untouched defaults follow whatever P1 is really using: a first tap on a
# touch-screen laptop, or a keyboard plugged into a tablet. A choice made in
# Player controls is left alone.
func follow(value):
	if value not in ["touch","keys1"] or source(0)==value or not touch_mode:return false
	var other="keys1" if value=="touch" else "touch"
	if GameData.control_slots!=[other,"keys2","pad1","pad2"]:return false
	return set_source(0,value)

# The pad that starts the match should be the one that plays it. If nobody is
# using it and P1 is still on default controls, it becomes P1's.
func claim_pad(device):
	var port=ports.find(device)
	if port<0:return false
	var slot=devices.find(device)
	if slot==0 or (slot>0 and GameData.humans[slot]>=0):return false
	if source(0) not in ["keys1","touch"]:return false
	return set_source(0,"pad%d"%(port+1))

# A pad that has since been unplugged should not lock P1 out of the next match.
func ensure_player_one():
	if available(0):return
	var fallback="touch" if touch_first else "keys1"
	if fallback in GameData.control_slots:
		for candidate in ["keys1","keys2","touch"]:
			if candidate in options_for(0) and candidate not in GameData.control_slots:fallback=candidate;break
	set_source(0,fallback)

func validated_slots(value):
	if not value is Array or value.size()!=4:return default_slots()
	var used=[]
	for i in 4:
		var source=value[i]
		if not source is String or source not in SOURCES:return default_slots()
		if (source=="touch" and (i!=0 or not touch_mode)) or (source=="off" and i==0):return default_slots()
		if source!="off":
			if source in used:return default_slots()
			used.append(source)
	return value.duplicate()

func source(i):return str(GameData.control_slots[i])

func touch_enabled():return touch_mode and source(0)=="touch"

func options_for(i):
	var choices=SOURCES.duplicate()
	if i!=0 or not touch_mode:choices.erase("touch")
	if i==0:choices.erase("off")
	return choices

func source_label(i):return device_label(source(i))

func device_label(s):
	match s:
		"keys1":return "Keyboard 1"
		"keys2":return "Keyboard 2"
		"touch":return "Touch"
		"off":return "Off"
	return "Gamepad "+s.right(1)+(" (connected)" if ports[int(s.right(1))-1]>=0 else " (not connected)")

func set_source(i,value):
	if value not in options_for(i):return false
	var old=source(i)
	if old==value:return true
	var changed=[i]
	var other=GameData.control_slots.find(value) if value!="off" else -1
	if other>=0:
		# Prefer a reversible swap. Touch is P1-only and P1 cannot be Off.
		var replacement=old
		if (replacement=="touch" and other!=0) or (replacement=="off" and other==0):
			replacement="off" if other!=0 else ""
		if replacement=="":
			for candidate in options_for(other):
				if candidate not in GameData.control_slots and candidate!=value:
					replacement=candidate;break
			if replacement=="":return false
		GameData.control_slots[other]=replacement
		changed.append(other)
	GameData.control_slots[i]=value
	clear_touch()
	sync_devices(changed)
	return true

func cycle_source(i,direction):
	var options=options_for(i)
	return set_source(i,options[posmod(options.find(source(i))+direction,options.size())])

func reset_sources():
	GameData.control_slots=default_slots()
	clear_touch()
	sync_devices([0,1,2,3])

func connect_pad(device,connected):
	if not connected:
		var port=ports.find(device)
		if port>=0:ports[port]=-1
	elif device not in ports:
		var port=ports.find(-1)
		if port>=0:ports[port]=device
	sync_devices()

func sync_devices(changed=[]):
	var slots=changed.duplicate()
	for i in 4:
		var s=source(i)
		var device=ports[int(s.right(1))-1] if s.begins_with("pad") else -1
		if devices[i]!=device:
			devices[i]=device
			if i not in slots:slots.append(i)
	if not slots.is_empty():rebuild(slots)

func rebuild(slots=[0,1,2,3]):
	for i in slots:
		for j in ACTIONS.size():
			var a=action(i,j)
			if not InputMap.has_action(a):InputMap.add_action(a,0.2)
			Input.action_release(a)
			InputMap.action_erase_events(a)
			if source(i).begins_with("keys"):
				var key=InputEventKey.new()
				key.keycode=int(GameData.bindings[int(source(i).right(1))-1][j])
				InputMap.action_add_event(a,key)
			if devices[i]>=0:
				var button=InputEventJoypadButton.new()
				button.device=devices[i]
				button.button_index=PAD[j]
				InputMap.action_add_event(a,button)
				if j<4:
					var axis=InputEventJoypadMotion.new()
					axis.device=devices[i]
					axis.axis=JOY_AXIS_LEFT_Y if j<2 else JOY_AXIS_LEFT_X
					axis.axis_value=-1.0 if j%2==0 else 1.0
					InputMap.action_add_event(a,axis)

func action(i,j):return "bays%d_%s"%[i,ACTIONS[j]]
func pressed(i,j):
	if NetMatch.input_for_remote(i):return NetMatch.remote_fresh() and j in NetMatch.remote_down
	return (i==0 and touch_enabled() and touch_down.has(j)) or Input.is_action_pressed(action(i,j))
func tap(i,j):
	if NetMatch.input_for_remote(i):return NetMatch.remote_fresh() and j in NetMatch.remote_taps
	return (i==0 and touch_enabled() and touch_taps.has(j)) or Input.is_action_just_pressed(action(i,j))
func move(i):
	if NetMatch.input_for_remote(i):return NetMatch.remote_move if NetMatch.remote_fresh() else Vector2.ZERO
	if i==0 and touch_enabled() and touch_vector!=Vector2.ZERO:return touch_vector
	return Input.get_vector(action(i,2),action(i,3),action(i,0),action(i,1),0.22)
func available(i):
	if NetMatch.input_for_remote(i):return NetMatch.connected
	return source(i).begins_with("keys") or (i==0 and touch_enabled()) or devices[i]>=0
