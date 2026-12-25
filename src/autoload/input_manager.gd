extends Node
const ACTIONS=["up","down","left","right","shoot","pass","check","deke","turbo","switch","goalie"]
const KEYS=[[KEY_W,KEY_S,KEY_A,KEY_D,KEY_SPACE,KEY_E,KEY_Q,KEY_F,KEY_SHIFT,KEY_TAB,KEY_G],[KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_K,KEY_J,KEY_L,KEY_I,KEY_O,KEY_U,KEY_P]]
const PAD=[JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_A,JOY_BUTTON_X,JOY_BUTTON_B,JOY_BUTTON_Y,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_BACK]
var devices=[-1,-1,-1,-1]
var touch_mode=false
var touch_down={}
var touch_taps={}
var touch_vector=Vector2.ZERO
func clear_touch():
	touch_down.clear()
	touch_taps.clear()
	touch_vector=Vector2.ZERO

func _ready():
	touch_mode=DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	if OS.has_feature("web"):
		touch_mode=touch_mode or JavaScriptBridge.eval("navigator.maxTouchPoints > 0",true)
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
	Input.joy_connection_changed.connect(connect_pad)
	for device in Input.get_connected_joypads():connect_pad(device,true)
	rebuild()

func connect_pad(device,connected):
	var changed=-1
	if not connected:
		var i=devices.find(device)
		if i>=0:
			devices[i]=-1
			changed=i
	elif device not in devices:
		for i in [2,3,0,1]:
			if devices[i]<0:
				devices[i]=device
				changed=i
				break
	# Connecting or removing someone else's controller must not release a
	# keyboard player's held-shot, movement or fight controls.
	if changed>=0:rebuild([changed])

func rebuild(slots=[0,1,2,3]):
	for i in slots:
		for j in ACTIONS.size():
			var a=action(i,j)
			if not InputMap.has_action(a):InputMap.add_action(a,0.2)
			Input.action_release(a)
			InputMap.action_erase_events(a)
			if i<2:
				var key=InputEventKey.new()
				key.keycode=int(GameData.bindings[i][j])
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
func pressed(i,j):return (i==0 and touch_down.has(j)) or Input.is_action_pressed(action(i,j))
func tap(i,j):return (i==0 and touch_taps.has(j)) or Input.is_action_just_pressed(action(i,j))
func move(i):
	if i==0 and touch_vector!=Vector2.ZERO:return touch_vector
	return Input.get_vector(action(i,2),action(i,3),action(i,0),action(i,1),0.22)
func available(i):return i<2 or devices[i]>=0
