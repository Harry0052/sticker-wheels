class_name CarSim
extends RefCounted
## One run of a sticker car over a course, on a fixed step so the same build
## and the same taps always drive the same way (SimpleWheelPhysics). The body
## is one rigid box; each wheel is a circle fixed at its socket, pressing on
## the track through a stiff spring (a little suspension) and pushing forward
## with the motor, as hard as its grip allows. Big wheels roll over steps that
## catch small ones. The booster fires once per run (BoosterAction, T04): the
## spring jumps, the rocket pushes, the balloon floats.
## A run ends once: finished at the flag, or failed - upside down for two
## seconds, stuck, out of fuel and stopped, or fallen in the water. After a
## fail, nothing can finish it (T05). reset() puts everything back exactly as
## a fresh run (T03).

var t: Dictionary            # tuning
var track: Dictionary
var ground: PackedVector2Array
var body: Dictionary
var wheels: Array = []       # [{"part", "socket": Vector2}]
var booster: Dictionary = {}
var assist: bool = false
var mass: float = 1.0
var inertia: float = 1.0
var events: Array[Dictionary] = []

# the state (all of it - reset() rebuilds it)
var pos: Vector2
var angle: float
var vel: Vector2
var omega: float
var time: float
var fuel: float
var boost_used: bool
var boost_left: float
var status: String           # ready | driving | won | failed
var reason: String           # flipped | stuck | fuel | splash | slow
var upside_t: float
var stall_t: float
var contact: bool
var _acc: float = 0.0


func _init(tuning: Dictionary, p_track: Dictionary, parts: Dictionary, build: Dictionary, p_assist: bool = false) -> void:
	t = tuning
	track = p_track
	for p in track["ground"]:
		ground.append(Vector2(float(p[0]), float(p[1])))
	body = parts.get(str(build.get("body", "")), {})
	assist = p_assist
	var sockets: Dictionary = body.get("sockets", {})
	mass = float(body.get("mass", 4.0))
	for key in ["front", "back"]:
		var w: Dictionary = parts.get(str(build.get(key, "")), {})
		if not w.is_empty() and sockets.has(key):
			wheels.append({"part": w, "socket": Vector2(float(sockets[key][0]), float(sockets[key][1]))})
			mass += float(w.get("mass", 0.5))
	booster = parts.get(str(build.get("booster", "")), {})
	var sz := _size()
	inertia = mass * (sz.x * sz.x + sz.y * sz.y) / 12.0 * 1.6
	reset()


func _size() -> Vector2:
	var s: Array = body.get("size", [90, 40])
	return Vector2(float(s[0]), float(s[1]))


## A fresh run: on the start line, still, full of fuel, booster ready (T03).
func reset() -> void:
	var sz := _size()
	var lowest := 0.0
	for w in wheels:
		lowest = maxf(lowest, (w["socket"] as Vector2).y + float(w["part"]["radius"]))
	if wheels.is_empty():
		lowest = sz.y * 0.5
	pos = Vector2(0.0, ground_y(0.0) - lowest - 1.0)
	angle = 0.0
	vel = Vector2.ZERO
	omega = 0.0
	time = 0.0
	fuel = float(body.get("fuel", 6.0))
	boost_used = false
	boost_left = 0.0
	status = "ready"
	reason = ""
	upside_t = 0.0
	stall_t = 0.0
	contact = false
	_acc = 0.0
	events.clear()


## The whole state, for comparing a reset run with a fresh one.
func snapshot() -> Dictionary:
	return {"pos": pos, "angle": angle, "vel": vel, "omega": omega, "time": time, "fuel": fuel, "boost_used": boost_used,
		"boost_left": boost_left, "status": status, "reason": reason, "upside_t": upside_t, "stall_t": stall_t}


func can_drive() -> bool:
	return wheels.size() == 2 and not body.is_empty()


func go() -> bool:
	if status != "ready" or not can_drive():
		return false
	status = "driving"
	events.append({"type": "go"})
	return true


func fuel_full() -> float:
	return float(body.get("fuel", 6.0))


## The booster: once per run, only while driving (T04). Returns true if it fired.
func boost() -> bool:
	if status != "driving" or boost_used or booster.is_empty():
		return false
	boost_used = true
	match str(booster.get("id", "")):
		"spring":
			var imp: Array = booster["impulse"]
			vel += Vector2(float(imp[0]), float(imp[1]))
			boost_left = 0.2
		"rocket", "balloon":
			boost_left = float(booster.get("secs", 1.0))
	events.append({"type": "boost", "kind": str(booster.get("id", ""))})
	return true


func boosting() -> bool:
	return boost_left > 0.0


# ---- the ground --------------------------------------------------------------------------------

func ground_y(x: float) -> float:
	for i in range(ground.size() - 1):
		var a := ground[i]
		var b := ground[i + 1]
		if x >= a.x and x <= b.x and b.x > a.x:
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return ground[ground.size() - 1].y


## The track's contact with a circle at p of radius r: {"pen": how deep, "n": the push-out direction} or {} when
## clear. Works from either side of the surface: a centre that has sunk below the track is pushed back up, never
## through (each segment's "up" side is the one facing the sky, or the approaching car for a step).
func touch(p: Vector2, r: float) -> Dictionary:
	var best := {}
	var bd := INF
	for i in range(ground.size() - 1):
		var a := ground[i]
		var b := ground[i + 1]
		if maxf(a.x, b.x) < p.x - r - 2.0 or minf(a.x, b.x) > p.x + r + 2.0:
			continue
		var ab := b - a
		var len2 := ab.length_squared()
		if len2 < 0.0001:
			continue
		var k := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
		var q := a + ab * k
		var d := p.distance_to(q)
		var up := Vector2(ab.y, -ab.x).normalized()
		var side := (p - a).dot(up)
		# behind a surface counts only when actually overlapping it (a centre that has just sunk through)
		var pen := r - d if side >= 0.0 else (r + d if d < r else 0.0)
		if pen <= 0.0:
			continue
		if d < bd:
			bd = d
			var n := (p - q) / d if d > 0.0001 else up
			if side < 0.0:
				n = -n if d > 0.0001 else up
			best = {"pen": pen, "n": n}
	return best


# ---- stepping ----------------------------------------------------------------------------------

## Advances by real time `delta`, in fixed steps (the same at any frame rate).
func advance(delta: float) -> void:
	_acc += delta
	var dt := float(t["dt"])
	var guard := 0
	while _acc >= dt and guard < 40:
		_acc -= dt
		step()
		guard += 1


func step() -> void:
	if status != "driving":
		return
	var dt := float(t["dt"])
	time += dt
	var g := float(t["gravity"])
	var force := Vector2(0.0, mass * g)
	var torque := 0.0
	var fwd := Vector2.from_angle(angle)
	var motor := fuel > 0.0
	var speed := float(body.get("speed", 200))
	contact = false
	# wheels
	for w in wheels:
		var part: Dictionary = w["part"]
		var r := float(part["radius"])
		var arm := (w["socket"] as Vector2).rotated(angle)
		var c := pos + arm
		var hit := touch(c, r)
		if hit.is_empty():
			continue
		contact = true
		var n: Vector2 = hit["n"]
		var tan := Vector2(-n.y, n.x)
		if tan.x < 0.0:
			tan = -tan
		var vp := vel + Vector2(-omega * arm.y, omega * arm.x)
		var vn := vp.dot(n)
		var fn := maxf(0.0, mass * 0.5 * (float(t["spring_k"]) * float(hit["pen"]) - float(t["spring_damp"]) * vn))
		var vt := vp.dot(tan)
		var ft := 0.0
		# grip comes from the wheel's share of the weight; a hard knock on a step doesn't turn into a launch
		var grip := float(part.get("grip", 0.8)) * minf(fn, mass * 0.5 * g * float(t["grip_load"]))
		if motor:
			var target := speed + float(part.get("speed", 0))
			ft = clampf(float(t["drive_gain"]) * mass * 0.5 * (target - vt), -grip, grip)
		else:
			ft = clampf(-float(t["drive_gain"]) * mass * 0.5 * vt, -float(t["roll_resist"]) * fn, float(t["roll_resist"]) * fn)
		var f := n * fn + tan * ft
		force += f
		# the push acts through the wheel's axle: a hard start lifts the nose a little, but doesn't flip the car
		torque += arm.x * f.y - arm.y * f.x
	# the body's corners (it can land on its roof and slide)
	var sz := _size()
	for corner in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		var arm2: Vector2 = (corner * sz).rotated(angle)
		var c2 := pos + arm2
		var hit2 := touch(c2, 3.0)
		if hit2.is_empty():
			continue
		var n2: Vector2 = hit2["n"]
		var vp2 := vel + Vector2(-omega * arm2.y, omega * arm2.x)
		var fn2 := maxf(0.0, mass * 0.5 * (float(t["spring_k"]) * float(hit2["pen"]) - float(t["spring_damp"]) * vp2.dot(n2)))
		var tan2 := Vector2(-n2.y, n2.x)
		var ft2 := clampf(-float(t["drive_gain"]) * mass * vp2.dot(tan2), -float(t["body_grip"]) * fn2, float(t["body_grip"]) * fn2)
		var f2 := n2 * fn2 + tan2 * ft2
		force += f2
		torque += arm2.x * f2.y - arm2.y * f2.x
	# the booster
	if boost_left > 0.0:
		match str(booster.get("id", "")):
			"rocket":
				force += fwd * float(booster.get("thrust", 1.5)) * mass * g
			"balloon":
				force += Vector2(0, -float(booster.get("lift", 1.0)) * mass * g)
		boost_left = maxf(0.0, boost_left - dt)
	# toy cars carry their weight low: a gentle pull back towards upright (only a big knock or a wild rig flips)
	var a := wrapf(angle, -PI, PI)
	if absf(a) < 1.4:
		torque += -sin(a) * mass * g * float(t["low_weight"])
	# assist drive: a stronger hand that keeps the car upright
	if assist:
		torque += -float(t["assist_torque"]) * a * inertia - float(t["assist_damp"]) * omega * inertia
	vel += force / mass * dt
	omega += torque / inertia * dt
	omega = clampf(omega, -12.0, 12.0)
	pos += vel * dt
	angle += omega * dt
	if motor:
		fuel = maxf(0.0, fuel - dt)
		if fuel == 0.0:
			events.append({"type": "fuel_out"})
	_rules(dt)


## Finish and fail, each at most once (T05: nothing finishes a failed run).
func _rules(dt: float) -> void:
	if status != "driving":
		return
	var a := absf(wrapf(angle, -PI, PI))
	if pos.y > float(track["kill_y"]):
		_fail("splash")
		return
	if a > float(t["flip_angle"]):
		upside_t += dt
		if upside_t >= float(t["flip_secs"]):
			_fail("flipped")
			return
	else:
		upside_t = 0.0
	if pos.x >= float(track["finish"]):
		status = "won"
		events.append({"type": "won"})
		return
	if absf(vel.x) < float(t["stall_speed"]) and boost_left <= 0.0:
		stall_t += dt
		if stall_t >= float(t["stall_secs"]):
			_fail("fuel" if fuel <= 0.0 else "stuck")
			return
	else:
		stall_t = 0.0
	if time >= float(t["max_secs"]):
		_fail("slow")


func _fail(why: String) -> void:
	if status != "driving":
		return
	status = "failed"
	reason = why
	events.append({"type": "failed", "reason": why})


## Plays a whole run without drawing: GO, the booster at `boost_at` seconds (or never if < 0). Returns the status.
func run(boost_at: float = -1.0) -> String:
	reset()
	if not go():
		return "failed"
	var fired := false
	var guard := 0
	while status == "driving" and guard < 100000:
		if not fired and boost_at >= 0.0 and time >= boost_at:
			boost()
			fired = true
		step()
		guard += 1
	return status


## How far along the course the car is, 0..1.
func progress() -> float:
	return clampf(pos.x / maxf(float(track["finish"]), 1.0), 0.0, 1.0)
