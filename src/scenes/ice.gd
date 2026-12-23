extends RefCounted

# Simulation coordinates are always in rink space. Only the final crop and
# player locators use screen space. tools/generate-ice-art.cjs reads WIDTH.
const WIDTH = 672
const VIEW = 480
const MID = WIDTH / 2
const END = WIDTH - VIEW
const NEUTRAL = END / 2
const LINE = 42
const GOAL = MID - LINE
const KEEPER = GOAL - 13
const CENTRE = Vector2(MID, 146)
const CARRY_MIN = Vector2(LINE + 1, 59)
const CARRY_MAX = Vector2(WIDTH - LINE - 1, 233)

var left := float(NEUTRAL)
var attack := 0

func reset(direction := 0):
	attack = direction
	left = float(NEUTRAL + attack * NEUTRAL)

func follow(x: float, dt: float):
	# Soft centre and damping prevent little stickhandling motions shaking the view.
	var delta = x - MID
	var shift = signf(delta) * maxf(0, absf(delta) - 18.0) * 0.82
	if attack != 0:
		# Show the net from the start of a shootout run.
		shift = attack * clampf(NEUTRAL + minf(0.0, delta * attack), -NEUTRAL, NEUTRAL)
	var target = clampf(NEUTRAL + shift, 0, END)
	left = lerpf(left, target, 1.0 - exp(-9.0 * dt))
	# Even a very fast deflection or a dropped frame must leave the puck in view.
	left = clampf(clampf(left, x - VIEW + 32, x - 32), 0.0, END)

func offset() -> int:
	return roundi(left)
