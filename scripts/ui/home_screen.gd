extends Screen
## Home: a sticker car bouncing along, one big PLAY button (to the craft table
## for the course in progress), the courses and the album. The settings
## button asks a grown-up first.


class Hello extends Control:
	var _t: float = 0.0
	var parts: Dictionary
	var build: Dictionary

	func _init(p_parts: Dictionary, p_build: Dictionary) -> void:
		parts = p_parts
		build = p_build
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var ground := size.y * 0.82
		draw_line(Vector2(0, ground), Vector2(size.x, ground), Pal.CARDBOARD_DEEP, 5.0)
		for k in 8:
			var x := fposmod(k * 70.0 - _t * 60.0, size.x + 70.0) - 35.0
			draw_line(Vector2(x, ground + 10), Vector2(x + 26, ground + 10), Pal.CARDBOARD, 4.0)
		var sc := clampf(size.y / 150.0, 0.8, 2.2)
		var bob := 0.0 if App.reduced_motion() else absf(sin(_t * 4.0)) * -4.0
		var body: Dictionary = parts.get(str(build.get("body", "box")), {})
		var lowest := 30.0
		if not body.is_empty():
			for key in ["front", "back"]:
				var w: Dictionary = parts.get(str(build.get(key, "")), {})
				if not w.is_empty():
					lowest = maxf(lowest, float(body["sockets"][key][1]) + float(w["radius"]))
		CarArt.car(self, parts, build, Vector2(size.x * 0.5, ground - lowest * sc + bob), 0.0, sc, _t, _t * 6.0, false, App.reduced_motion())


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	var garage := Progress.garage(Save.data)
	var bg := ColorRect.new()
	bg.color = Pal.CARD
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var safe := UI.safe_area(14.0, 0.0)
	add_child(safe)
	var row := UI.hbox(18)
	safe.add_child(row)
	var left := UI.vbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var top := UI.hbox(8)
	left.add_child(top)
	var badge := UI.badge("%d of %d ★" % [garage.total_stars(), garage.max_stars()], Pal.WHITE, Pal.INK, 18)
	badge.name = "ProgressBadge"
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(badge)
	var logo := UI.snug(UI.fit(UI.title("STICKER WHEELS", 46.0 / UI.text_scale, Pal.CORAL_DEEP)), 0.8)
	logo.name = "Logo"
	left.add_child(logo)
	left.add_child(Hello.new(garage.parts(), garage.build().copy()))
	var right := UI.vbox(10)
	right.custom_minimum_size.x = 300
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(right)
	var settings := UI.icon_button("gear", 56.0, "secondary")
	settings.name = "SettingsButton"
	settings.size_flags_horizontal = Control.SIZE_SHRINK_END
	settings.pressed.connect(func() -> void: Panels.open_settings())
	right.add_child(settings)
	right.add_child(UI.spacer(true))
	var play := UI.button("PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 80
	play.pressed.connect(func() -> void: App.go("table", {}))
	right.add_child(play)
	Fx.rise_in(play, 0.05)
	var courses := UI.button("Courses", "secondary", "map")
	courses.name = "CoursesButton"
	courses.custom_minimum_size.y = 64
	courses.pressed.connect(func() -> void: App.go("courses", {}))
	right.add_child(courses)
	var album := UI.button("Album", "secondary", "grid")
	album.name = "AlbumButton"
	album.custom_minimum_size.y = 64
	album.pressed.connect(func() -> void: App.go("album", {}))
	right.add_child(album)
	right.add_child(UI.spacer(true))


func on_back() -> bool:
	return false
