extends Screen
## The courses: four toy tracks, one per theme. Finished ones show their
## stars; the next opens when the one before is finished.


class Preview extends Control:
	var track: Dictionary
	var open: bool
	var _t: float = 0.0

	func _init(p_track: Dictionary, p_open: bool) -> void:
		track = p_track
		open = p_open
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(150, 90)

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var th := TrackArt.theme(str(track["theme"]))
		Draw.rounded_rect(self, r, Color(str(th["sky"])) if open else Color("DDD5C6"), 14.0)
		var pts: Array = track["ground"]
		var x0 := -100.0
		var x1 := float(track["finish"]) + 150.0
		var poly := PackedVector2Array()
		for p in pts:
			var x := float(p[0])
			if x < x0 or x > x1:
				continue
			poly.append(Vector2((x - x0) / (x1 - x0) * size.x, size.y * 0.25 + (float(p[1]) - 160.0) / 320.0 * size.y * 0.7))
		if poly.size() >= 2:
			var fill := poly.duplicate()
			fill.append(Vector2(size.x, size.y))
			fill.append(Vector2(0, size.y))
			draw_colored_polygon(fill, Color(str(th["ground"])) if open else Color("C9C0B2"))
			draw_polyline(poly, Color(str(th["edge"])) if open else Color("A9A091"), 3.0, true)
		if not open:
			draw_set_transform(r.get_center() - Vector2(18, 18), 0.0, Vector2(1.5, 1.5))
			KitIcon.paint(self, "lock", Pal.INK_SOFT)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _enter() -> void:
	App.set_state("HOME")
	var garage := Progress.garage(Save.data)
	var bg := ColorRect.new()
	bg.color = Pal.CARD
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var safe := UI.safe_area(12.0, 0.0)
	add_child(safe)
	var col := UI.vbox(10)
	safe.add_child(col)
	var head := UI.hbox(10)
	col.add_child(head)
	var back := UI.icon_button("home", 56.0, "secondary")
	back.name = "HomeButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: App.go("home", {}))
	head.add_child(back)
	var title := UI.fit(UI.title("Courses", 30, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var row := UI.hbox(10)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)
	for tr in garage.tracks():
		var id := str(tr["id"])
		var open := garage.unlocked(id)
		var card := UI.card(10.0, Pal.WHITE, true)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		var v := UI.vbox(6)
		card.add_child(v)
		v.add_child(Preview.new(tr, open))
		var nm := UI.fit(UI.label(str(tr["name"]), 19, Pal.INK, true))
		v.add_child(nm)
		var st := UI.label(("★".repeat(garage.stars(id)) + "☆".repeat(3 - garage.stars(id))) if open else "Locked", 20, Pal.YELLOW_DEEP if open else Pal.INK_SOFT, true)
		v.add_child(st)
		var go := UI.button("Build", "primary" if open else "secondary", "play" if open else "lock")
		go.name = "Course%sButton" % id.to_pascal_case()
		go.custom_minimum_size.y = 56
		go.disabled = not open
		go.pressed.connect(func() -> void:
			var g := Progress.garage(Save.data)
			if g.set_course(id):
				Save.flush()
				App.go("table", {}))
		v.add_child(go)


func on_back() -> bool:
	App.go("home", {})
	return true
