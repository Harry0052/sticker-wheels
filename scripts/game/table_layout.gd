class_name TableLayout
extends RefCounted
## Where everything goes, as plain rectangles, so the layouts can be tested at
## any screen size (blueprint T06: large hit boxes, none overlapping, all in
## the safe area). The craft table: the car on the left with its snap circles,
## the sticker tray on the right, GO under the car. The test drive: pause and
## the craft-table button at the top, the big booster button bottom right.

const M := 12.0
const GAP := 10.0
const BAR := 56.0
const SOCKET_MIN := 76.0       # a snap circle is at least this wide
const CARD_MIN := 72.0


static func _safe_rect(view: Vector2, safe: Dictionary) -> Rect2:
	var l := M + float(safe.get("left", 0.0))
	var t := 8.0 + float(safe.get("top", 0.0))
	var r := view.x - M - float(safe.get("right", 0.0))
	var b := view.y - 8.0 - float(safe.get("bottom", 0.0))
	return Rect2(l, t, r - l, b - t)


## The craft table. `car_size`: the body's size in px (its sockets scale with it); `sockets`: socket -> local px.
static func table(view: Vector2, safe: Dictionary, car_size: Vector2, sockets: Dictionary) -> Dictionary:
	var a := _safe_rect(view, safe)
	var out := {}
	out["back"] = Rect2(a.position, Vector2(BAR, BAR))
	out["save"] = Rect2(a.end.x - BAR, a.position.y, BAR, BAR)
	out["assist"] = Rect2(a.end.x - 2.0 * BAR - GAP, a.position.y, BAR, BAR)
	out["title"] = Rect2(a.position.x + BAR + GAP, a.position.y, a.size.x - 4.0 * BAR - 3.0 * GAP, BAR)
	var body_top := a.position.y + BAR + GAP
	var body_h := a.end.y - body_top
	# the tray: 45% of the width (at least 3 cards), tabs on top, two rows of cards
	var tray_w := clampf(a.size.x * 0.45, maxf(3.0 * CARD_MIN + 2.0 * GAP, 4.0 * BAR + 3.0 * GAP), 520.0)
	var tray := Rect2(a.end.x - tray_w, body_top, tray_w, body_h)
	out["tray"] = tray
	var tab_h := BAR
	var tabs: Array = []
	var tw := (tray_w - 3.0 * GAP) / 4.0
	for i in 4:
		tabs.append(Rect2(tray.position.x + i * (tw + GAP), tray.position.y, tw, tab_h))
	out["tabs"] = tabs
	var grid_top := tray.position.y + tab_h + GAP
	var cols := 3
	var cw := (tray_w - GAP * (cols - 1)) / cols
	var ch := clampf((tray.end.y - grid_top - GAP) / 2.0, CARD_MIN, 120.0)
	var cards: Array = []
	for i in 6:
		cards.append(Rect2(tray.position.x + (i % cols) * (cw + GAP), grid_top + (i / cols) * (ch + GAP), cw, ch))
	out["cards"] = cards
	# the car stage, and GO below it
	var stage := Rect2(a.position.x, body_top, tray.position.x - GAP - a.position.x, body_h - 64.0 - GAP)
	out["stage"] = stage
	out["clear"] = Rect2(stage.position.x, stage.end.y + GAP, 64.0, 64.0)
	# GO: as wide as fits (up to 180 px) in the space right of the album button, centred under the car
	var go_left := stage.position.x + 64.0 + GAP
	var go_w := minf(180.0, stage.end.x - go_left)
	var go_x := clampf(stage.get_center().x - go_w * 0.5, go_left, stage.end.x - go_w)
	out["go"] = Rect2(go_x, stage.end.y + GAP, go_w, 64.0)
	# the car: as big as fits, with room for the snap circles around it
	# from the top of a balloon or spring to the bottom of a big wheel, a car is about 120 px tall in its own pixels
	var scale := clampf(minf(stage.size.x * 0.5 / maxf(car_size.x, 1.0), stage.size.y / maxf(car_size.y + 100.0, 1.0)), 0.8, 2.4)
	var center := stage.get_center() + Vector2(0, stage.size.y * 0.03)
	out["car_center"] = center
	out["car_scale"] = scale
	var socket_rects := {}
	for sk in sockets:
		var p: Vector2 = center + Vector2(float(sockets[sk][0]), float(sockets[sk][1])) * scale
		socket_rects[sk] = Rect2(p - Vector2(SOCKET_MIN, SOCKET_MIN) * 0.5, Vector2(SOCKET_MIN, SOCKET_MIN))
	out["sockets"] = socket_rects
	out["body"] = Rect2(center - car_size * scale * 0.5, car_size * scale)
	return out


## The buttons a finger presses on the craft table (for the T06 checks; snap circles separately).
static func table_targets(l: Dictionary) -> Array:
	var out: Array = [l["back"], l["save"], l["assist"], l["go"], l["clear"]]
	out.append_array(l["tabs"])
	out.append_array(l["cards"])
	return out


## The test drive's buttons.
static func drive(view: Vector2, safe: Dictionary) -> Dictionary:
	var a := _safe_rect(view, safe)
	var out := {}
	out["pause"] = Rect2(a.position, Vector2(BAR, BAR))
	out["garage"] = Rect2(a.end.x - BAR, a.position.y, BAR, BAR)
	out["fuel"] = Rect2(a.position.x + BAR + GAP, a.position.y, a.size.x - 2.0 * (BAR + GAP), BAR)
	var bd := clampf(minf(a.size.x, a.size.y) * 0.34, 110.0, 170.0)
	out["boost"] = Rect2(a.end - Vector2(bd, bd), Vector2(bd, bd))
	return out


static func drive_targets(l: Dictionary) -> Array:
	return [l["pause"], l["garage"], l["boost"]]
