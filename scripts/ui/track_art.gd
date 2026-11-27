class_name TrackArt
extends RefCounted
## The four toy courses, drawn like cardboard cut-outs: a background for each
## theme (a kitchen, a sandbox, a bathroom, a toy shelf), the track's top
## edge as a thick bold line over a filled shape, water in the bath, and the
## start and finish flags. `cam` is the world point at the top-left of the
## view.

const THEMES := {
	"kitchen": {"sky": "F6E7C8", "far": "EAD3A6", "ground": "E77C7B", "edge": "A9433F", "pattern": "check"},
	"sandbox": {"sky": "CFE6F7", "far": "A7CBE8", "ground": "EBC96B", "edge": "B8902C", "pattern": "dots"},
	"bath": {"sky": "DDEEF2", "far": "BFDDE4", "ground": "95C5A2", "edge": "3E7A55", "pattern": "tiles"},
	"shelf": {"sky": "F1E4CB", "far": "D9B98C", "ground": "7AA9D8", "edge": "355F8C", "pattern": "grain"},
}


static func theme(id: String) -> Dictionary:
	return THEMES.get(id, THEMES["kitchen"])


static func draw(ci: CanvasItem, track: Dictionary, cam: Vector2, view: Vector2, t: float, zoom: float = 1.0) -> void:
	var th := theme(str(track.get("theme", "kitchen")))
	ci.draw_rect(Rect2(Vector2.ZERO, view), Color(str(th["sky"])))
	_backdrop(ci, str(track.get("theme", "")), th, cam, view, t)
	var pts: Array = track["ground"]
	var to_px := func(p: Vector2) -> Vector2: return (p - cam) * zoom
	# water in pits, under the ground shape
	for i in range(pts.size() - 1):
		var a := Vector2(float(pts[i][0]), float(pts[i][1]))
		var b := Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))
		if absf(a.x - b.x) < 0.5 and b.y - a.y > 60.0 and i + 2 < pts.size():
			var c := Vector2(float(pts[i + 2][0]), float(pts[i + 2][1]))
			var wy := float(track.get("kill_y", 420)) - 8.0
			var wr := Rect2(to_px.call(Vector2(a.x, wy)), Vector2((c.x - a.x) * zoom, view.y))
			ci.draw_rect(wr, Color("6FB6E3"))
			for k in 5:
				var bx := wr.position.x + fmod(k * 37.0 + t * 20.0, maxf(wr.size.x, 1.0))
				ci.draw_circle(Vector2(bx, wr.position.y + 6 + (k % 2) * 6), 4.0, Color(1, 1, 1, 0.7))
	# the ground: a filled shape down to the bottom of the view, and a bold edge
	var poly := PackedVector2Array()
	for p in pts:
		var q: Vector2 = to_px.call(Vector2(float(p[0]), float(p[1])))
		if poly.is_empty() or poly[poly.size() - 1].distance_to(q) > 0.01:
			poly.append(q)
	var edge := poly.duplicate()
	# close the shape well below its lowest point (a pit can reach below the view when the camera is high)
	var floor_y := view.y + 400.0
	for q2 in edge:
		floor_y = maxf(floor_y, q2.y + 400.0)
	poly.append(Vector2(poly[poly.size() - 1].x, floor_y))
	poly.append(Vector2(poly[0].x, floor_y))
	ci.draw_colored_polygon(poly, Color(str(th["ground"])))
	_pattern(ci, str(th["pattern"]), edge, view, cam, zoom, Color(str(th["ground"])))
	ci.draw_polyline(edge, Color(str(th["edge"])), 6.0 * zoom, true)
	ci.draw_polyline(edge, Color(1, 1, 1, 0.35), 2.0 * zoom, true)
	# start and finish
	var sx: Vector2 = to_px.call(Vector2(0.0, 300.0))
	_flag(ci, sx, zoom, Pal.MINT, false)
	var fx := float(track["finish"])
	var fy := 300.0
	for i in range(pts.size() - 1):
		if fx >= float(pts[i][0]) and fx <= float(pts[i + 1][0]):
			fy = lerpf(float(pts[i][1]), float(pts[i + 1][1]), (fx - float(pts[i][0])) / maxf(float(pts[i + 1][0]) - float(pts[i][0]), 0.001))
	_flag(ci, to_px.call(Vector2(fx, fy)), zoom, Pal.WHITE, true)


static func _flag(ci: CanvasItem, base: Vector2, zoom: float, col: Color, checks: bool) -> void:
	var h := 90.0 * zoom
	ci.draw_line(base, base - Vector2(0, h), Color("5B4636"), 4.0 * zoom, true)
	var r := Rect2(base - Vector2(-2, h), Vector2(44, 28) * zoom)
	Draw.rounded_rect(ci, r.grow(2.0), Color.WHITE, 3.0)
	ci.draw_rect(r, col)
	if checks:
		var s := 7.0 * zoom
		for y in 4:
			for x in 6:
				if (x + y) % 2 == 0:
					ci.draw_rect(Rect2(r.position + Vector2(x, y) * s, Vector2(s, s)), Pal.INK)


static func _backdrop(ci: CanvasItem, id: String, th: Dictionary, cam: Vector2, view: Vector2, t: float) -> void:
	var far := Color(str(th["far"]))
	var px := -cam.x * 0.3
	match id:
		"kitchen":
			for k in 8:
				var x := fposmod(px + k * 260.0, view.x + 260.0) - 130.0
				Draw.rounded_rect(ci, Rect2(x, view.y * 0.12, 150, 110), far, 10.0)
				Draw.rounded_rect(ci, Rect2(x + 12, view.y * 0.12 + 12, 126, 86), Draw.lighten(far, 0.25), 8.0)
		"sandbox":
			ci.draw_circle(Vector2(view.x * 0.82, view.y * 0.18), 34.0, Color("FFE08A"))
			for k in 6:
				var x2 := fposmod(px + k * 300.0, view.x + 300.0) - 150.0
				Draw.ellipse(ci, Vector2(x2, view.y * 0.55), Vector2(170, 70), far, 28)
		"bath":
			var s := 48.0
			for y in int(view.y / s) + 1:
				for x in int(view.x / s) + 2:
					var xx := fposmod(px, s) + x * s - s
					ci.draw_rect(Rect2(xx + 1, y * s + 1, s - 2, s - 2), far if (x + y) % 2 == 0 else Draw.lighten(far, 0.15))
		"shelf":
			for k in 7:
				var x3 := fposmod(px + k * 220.0, view.x + 220.0) - 110.0
				Draw.rounded_rect(ci, Rect2(x3, view.y * 0.2 + (k % 3) * 18.0, 60, 60), [Pal.CORAL, Pal.MINT, Pal.YELLOW][k % 3].lerp(far, 0.55), 8.0)


static func _pattern(ci: CanvasItem, pattern: String, edge: PackedVector2Array, view: Vector2, cam: Vector2, zoom: float, ground: Color) -> void:
	var dark := Draw.darken(ground, 0.08)
	match pattern:
		"check":
			var s := 26.0 * zoom
			var ox := fposmod(-cam.x * zoom, s * 2.0)
			for x in int(view.x / s) + 3:
				for y in 8:
					if (x + y) % 2 == 0:
						var top := _edge_y(edge, ox + x * s - s * 2.0 + s * 0.5)
						ci.draw_rect(Rect2(ox + x * s - s * 2.0, top + 6.0 + y * s, s, s), dark)
		"dots":
			for x in int(view.x / 30.0) + 2:
				var gx := x * 30.0 + fposmod(-cam.x * zoom, 30.0)
				var top2 := _edge_y(edge, gx)
				ci.draw_circle(Vector2(gx, top2 + 20 + (x % 3) * 14), 2.5, dark)
		"tiles", "grain":
			for x in int(view.x / 40.0) + 2:
				var gx2 := x * 40.0 + fposmod(-cam.x * zoom, 40.0)
				var top3 := _edge_y(edge, gx2)
				ci.draw_line(Vector2(gx2, top3 + 10), Vector2(gx2, top3 + 200), dark, 2.0)


static func _edge_y(edge: PackedVector2Array, x: float) -> float:
	for i in range(edge.size() - 1):
		if x >= edge[i].x and x <= edge[i + 1].x and edge[i + 1].x > edge[i].x:
			return lerpf(edge[i].y, edge[i + 1].y, (x - edge[i].x) / (edge[i + 1].x - edge[i].x))
	return edge[edge.size() - 1].y if not edge.is_empty() else 0.0
