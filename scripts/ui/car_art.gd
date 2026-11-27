class_name CarArt
extends RefCounted
## The sticker parts and the cars made from them. Every part is drawn as a
## sticker: its shape with a thick white edge and a soft shadow. Bodies: a box
## car, a bathtub, a banana, a big shoe. Wheels: a button, a donut, a monster
## tyre, a roller-skate wheel, a gear. Boosters: a spring, a rocket (with its
## flame while it fires), a balloon (that inflates). Toppers: a rubber duck, a
## crown, cool shades. Parts are drawn in their own pixels; callers set the
## transform.

const EDGE := Color(1, 1, 1, 1)


## A whole car at `at`, turned by `angle`, scaled. `roll`: how far the wheels have turned (radians).
static func car(ci: CanvasItem, parts: Dictionary, build: Dictionary, at: Vector2, angle: float, scale: float, t: float, roll: float = 0.0, boost_active: bool = false, calm: bool = false) -> void:
	var body: Dictionary = parts.get(str(build.get("body", "")), {})
	if body.is_empty():
		return
	var sockets: Dictionary = body["sockets"]
	ci.draw_set_transform(at, angle, Vector2(scale, scale))
	# the balloon floats behind and above, on its string
	var bo := str(build.get("booster", ""))
	if bo == "balloon":
		var sp := Vector2(float(sockets["booster"][0]), float(sockets["booster"][1]))
		booster(ci, parts[bo], sp, boost_active, t, calm)
	body_shape(ci, body)
	for key in ["front", "back"]:
		var wid := str(build.get(key, ""))
		if wid != "" and parts.has(wid):
			wheel(ci, parts[wid], Vector2(float(sockets[key][0]), float(sockets[key][1])), roll)
	if bo != "" and bo != "balloon" and parts.has(bo):
		booster(ci, parts[bo], Vector2(float(sockets["booster"][0]), float(sockets["booster"][1])), boost_active, t, calm)
	var tp := str(build.get("topper", ""))
	if tp != "" and parts.has(tp):
		topper(ci, parts[tp], Vector2(float(sockets["topper"][0]), float(sockets["topper"][1])), t, calm)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One part on its own, centred at `at`, fitted into `size` px.
static func icon(ci: CanvasItem, part: Dictionary, at: Vector2, size: float, t: float = 0.0, grey: bool = false) -> void:
	var p := part
	if grey:
		p = part.duplicate()
		p["color"] = "C9C0B2"
	match str(p.get("kind", "")):
		"body":
			var sz := Vector2(float(p["size"][0]), float(p["size"][1]))
			var k := size / maxf(sz.x, sz.y) * 0.9
			ci.draw_set_transform(at, 0.0, Vector2(k, k))
			body_shape(ci, p)
		"wheel":
			var k2 := size * 0.45 / float(p["radius"])
			ci.draw_set_transform(at, 0.0, Vector2(k2, k2))
			wheel(ci, p, Vector2.ZERO, 0.0)
		"booster":
			var k3 := size / 70.0
			ci.draw_set_transform(at + Vector2(0, size * 0.1), 0.0, Vector2(k3, k3))
			booster(ci, p, Vector2.ZERO, false, t, true, true)
		"topper":
			var k4 := size / 46.0
			ci.draw_set_transform(at + Vector2(0, size * 0.15), 0.0, Vector2(k4, k4))
			topper(ci, p, Vector2.ZERO, t, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _sticker(ci: CanvasItem, pts: PackedVector2Array, col: Color, edge: float = 4.0) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, Color(0, 0, 0, 0.12), edge * 2.0 + 3.0, true)
	ci.draw_polyline(closed, EDGE, edge * 2.0, true)
	ci.draw_colored_polygon(pts, EDGE)
	ci.draw_colored_polygon(pts, col)


static func _round_rect(r: Rect2, rad: float) -> PackedVector2Array:
	return Draw.rounded_points(r, rad, 5)


static func body_shape(ci: CanvasItem, b: Dictionary) -> void:
	var col := Color(str(b.get("color", "EBC96B")))
	var sz := Vector2(float(b["size"][0]), float(b["size"][1]))
	var r := Rect2(-sz * 0.5, sz)
	match str(b.get("id", "")):
		"box":
			_sticker(ci, _round_rect(r, 8.0), col)
			Draw.rounded_rect(ci, Rect2(r.position + Vector2(sz.x * 0.52, 5), Vector2(sz.x * 0.36, sz.y * 0.42)), Color("CFE6F7"), 5.0)
			ci.draw_line(Vector2(-sz.x * 0.05, r.position.y + 6), Vector2(-sz.x * 0.05, r.end.y - 6), Draw.darken(col, 0.2), 2.0)
			ci.draw_circle(Vector2(r.end.x - 6, r.end.y - 12), 4.0, Color("FFF6C8"))
			Draw.rounded_rect(ci, Rect2(r.position + Vector2(8, 8), Vector2(sz.x * 0.3, 6)), Draw.lighten(col, 0.3), 3.0)
		"tub":
			var pts := PackedVector2Array()
			pts.append(Vector2(r.position.x, r.position.y))
			pts.append(Vector2(r.end.x, r.position.y))
			for i in 13:
				var a := PI * i / 12.0
				pts.append(Vector2(cos(a) * sz.x * 0.5, r.position.y + sz.y * 0.35 + sin(a) * sz.y * 0.65))
			_sticker(ci, pts, Color("F4F8FC"))
			Draw.rounded_rect(ci, Rect2(r.position + Vector2(-3, -3), Vector2(sz.x + 6, 9)), col, 4.0)
			for i in 4:
				ci.draw_circle(Vector2(-sz.x * 0.25 + i * sz.x * 0.17, r.position.y - 6 - (i % 2) * 4), 5.0, Color(1, 1, 1, 0.9))
			Draw.capsule(ci, Vector2(r.position.x + 8, r.position.y - 4), Vector2(r.position.x + 8, r.position.y - 16), 4.0, Color("B9C3CE"))
		"banana":
			var pts2 := PackedVector2Array()
			for i in 17:
				var a := PI + PI * i / 16.0
				pts2.append(Vector2(cos(a) * sz.x * 0.5, sz.y * 0.3 + sin(a) * sz.y * 0.9))
			for i in range(16, -1, -1):
				var a2 := PI + PI * i / 16.0
				pts2.append(Vector2(cos(a2) * sz.x * 0.42, sz.y * 0.3 + sin(a2) * sz.y * 0.35))
			_sticker(ci, pts2, col)
			ci.draw_circle(Vector2(-sz.x * 0.47, sz.y * 0.28), 4.0, Color("6B4A2B"))
			ci.draw_circle(Vector2(sz.x * 0.47, sz.y * 0.28), 4.0, Color("6B4A2B"))
			ci.draw_line(Vector2(-sz.x * 0.3, -sz.y * 0.2), Vector2(sz.x * 0.3, -sz.y * 0.2), Draw.darken(col, 0.15), 2.0, true)
		"shoe":
			var pts3 := PackedVector2Array([Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y), Vector2(r.position.x + sz.x * 0.38, r.position.y),
				Vector2(r.position.x + sz.x * 0.5, r.position.y + sz.y * 0.35), Vector2(r.end.x - 8, r.position.y + sz.y * 0.48), Vector2(r.end.x, r.end.y - 10), Vector2(r.end.x, r.end.y)])
			_sticker(ci, pts3, col)
			Draw.rounded_rect(ci, Rect2(Vector2(r.position.x - 2, r.end.y - 10), Vector2(sz.x + 4, 10)), Color("FFFFFF"), 4.0)
			for i in 3:
				ci.draw_line(Vector2(r.position.x + sz.x * (0.42 + i * 0.09), r.position.y + sz.y * (0.32 + i * 0.07)), Vector2(r.position.x + sz.x * (0.5 + i * 0.09), r.position.y + sz.y * (0.24 + i * 0.07)), Color.WHITE, 3.0, true)
		_:
			_sticker(ci, _round_rect(r, 8.0), col)


static func wheel(ci: CanvasItem, w: Dictionary, at: Vector2, roll: float) -> void:
	var r := float(w.get("radius", 18))
	var col := Color(str(w.get("color", "777777")))
	ci.draw_circle(at, r + 3.5, EDGE)
	match str(w.get("id", "")):
		"button":
			ci.draw_circle(at, r, col)
			Draw.ring(ci, at, r * 0.78, Draw.darken(col, 0.18), 2.0, 24)
			for k in 4:
				ci.draw_circle(at + Vector2.from_angle(roll + k * PI / 2 + PI / 4) * r * 0.32, r * 0.13, Draw.darken(col, 0.35))
		"donut":
			ci.draw_circle(at, r, col)
			ci.draw_circle(at, r * 0.82, Color("F29CB8"))
			for k in 7:
				var a := roll + k * TAU / 7.0
				var p := at + Vector2.from_angle(a) * r * 0.62
				ci.draw_line(p, p + Vector2.from_angle(a + 1.2) * r * 0.16, [Pal.BLUE, Pal.YELLOW, Pal.MINT][k % 3], 2.5, true)
			ci.draw_circle(at, r * 0.3, Color("FBF3E4"))
		"monster":
			for k in 12:
				var a := roll + k * TAU / 12.0
				var p := at + Vector2.from_angle(a) * r * 0.95
				Draw.rounded_rect(ci, Rect2(p - Vector2(4, 4), Vector2(8, 8)), col, 2.0)
			ci.draw_circle(at, r * 0.92, col)
			ci.draw_circle(at, r * 0.45, Color("B9C0CC"))
			for k in 5:
				ci.draw_circle(at + Vector2.from_angle(roll + k * TAU / 5.0) * r * 0.28, 2.5, Color("7D8592"))
		"skate":
			ci.draw_circle(at, r, col)
			ci.draw_circle(at, r * 0.5, Color.WHITE)
			ci.draw_line(at + Vector2.from_angle(roll) * r * 0.5, at - Vector2.from_angle(roll) * r * 0.5, Draw.darken(col, 0.3), 2.0)
		"gear":
			var pts := PackedVector2Array()
			for k in 20:
				var a := roll + k * TAU / 20.0
				var rr := r if k % 2 == 0 else r * 0.78
				pts.append(at + Vector2.from_angle(a) * rr)
			ci.draw_colored_polygon(pts, col)
			ci.draw_circle(at, r * 0.35, Draw.darken(col, 0.3))
			ci.draw_circle(at, r * 0.18, Color.WHITE)
		_:
			ci.draw_circle(at, r, col)


static func booster(ci: CanvasItem, b: Dictionary, at: Vector2, active: bool, t: float, calm: bool, as_icon: bool = false) -> void:
	var col := Color(str(b.get("color", "95C5A2")))
	match str(b.get("id", "")):
		"spring":
			var h := 30.0 if active else 16.0
			var pts := PackedVector2Array()
			for k in 9:
				pts.append(at + Vector2(-8.0 if k % 2 == 0 else 8.0, -k * h / 8.0))
			ci.draw_polyline(pts, EDGE, 7.0, true)
			ci.draw_polyline(pts, col, 3.5, true)
			Draw.rounded_rect(ci, Rect2(at + Vector2(-12, -h - 6), Vector2(24, 7)), Draw.darken(col, 0.2), 3.0)
			Draw.rounded_rect(ci, Rect2(at + Vector2(-12, -2), Vector2(24, 6)), Draw.darken(col, 0.2), 3.0)
		"rocket":
			var pts2 := PackedVector2Array([at + Vector2(-20, -7), at + Vector2(8, -7), at + Vector2(20, 0), at + Vector2(8, 7), at + Vector2(-20, 7)])
			_sticker(ci, pts2, col, 3.0)
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-20, -7), at + Vector2(-26, -13), at + Vector2(-14, -7)]), Draw.darken(col, 0.2))
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-20, 7), at + Vector2(-26, 13), at + Vector2(-14, 7)]), Draw.darken(col, 0.2))
			ci.draw_circle(at + Vector2(2, 0), 3.5, Color("CFE6F7"))
			if active:
				var fl := 1.0 if calm else 0.8 + 0.3 * sin(t * 40.0)
				ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-20, -5), at + Vector2(-20 - 26 * fl, 0), at + Vector2(-20, 5)]), Color("F7B731"))
				ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-20, -3), at + Vector2(-20 - 14 * fl, 0), at + Vector2(-20, 3)]), Color("FFF3B0"))
		"balloon":
			var up := 70.0 if active else 26.0
			var rr := 26.0 if active else 10.0
			if as_icon:
				up = 20.0
				rr = 14.0
			var top := at + Vector2(0, -up)
			var sway := 0.0 if calm else sin(t * 2.0) * 4.0
			ci.draw_line(at, top + Vector2(sway, rr), Color("6B7280"), 1.5, true)
			ci.draw_circle(top + Vector2(sway, 0), rr + 3.0, EDGE)
			Draw.ellipse(ci, top + Vector2(sway, 0), Vector2(rr * 0.88, rr), col, 24)
			ci.draw_circle(top + Vector2(sway - rr * 0.35, -rr * 0.35), rr * 0.22, Color(1, 1, 1, 0.6))


static func topper(ci: CanvasItem, tp: Dictionary, at: Vector2, t: float, calm: bool) -> void:
	var col := Color(str(tp.get("color", "EBC96B")))
	match str(tp.get("id", "")):
		"duck":
			var bob := 0.0 if calm else sin(t * 3.0) * 1.5
			var c := at + Vector2(0, -10 + bob)
			ci.draw_circle(c, 13.0, EDGE)
			Draw.ellipse(ci, c + Vector2(0, 3), Vector2(13, 8), col, 20)
			ci.draw_circle(c + Vector2(6, -6), 7.5, EDGE)
			ci.draw_circle(c + Vector2(6, -6), 6.5, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(11, -7), c + Vector2(18, -5), c + Vector2(11, -3)]), Color("F08A24"))
			ci.draw_circle(c + Vector2(8, -8), 1.5, Pal.INK)
		"crown":
			var pts := PackedVector2Array([at + Vector2(-12, 0), at + Vector2(-12, -16), at + Vector2(-6, -8), at + Vector2(0, -18), at + Vector2(6, -8), at + Vector2(12, -16), at + Vector2(12, 0)])
			_sticker(ci, pts, col, 2.5)
			ci.draw_circle(at + Vector2(0, -5), 2.5, Pal.CORAL)
		"shades":
			for sd in [-1.0, 1.0]:
				Draw.rounded_rect(ci, Rect2(at + Vector2(sd * 9 - 8, -10), Vector2(16, 10)), EDGE, 4.0)
				Draw.rounded_rect(ci, Rect2(at + Vector2(sd * 9 - 7, -9), Vector2(14, 8)), col, 3.0)
			ci.draw_line(at + Vector2(-2, -6), at + Vector2(2, -6), col, 2.0)
