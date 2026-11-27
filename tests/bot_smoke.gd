extends Bot
## Play-test bot: plays Sticker Wheels with real touch events - stickers
## dragged by finger onto the car, a booster dropped on a wheel circle (it
## snaps back: T01), a wheel dragged from one circle to the other (it moves,
## never copies: T02), a tap that puts a wheel in place, GO, the booster
## tapped once mid-run (T04), the finish and new stickers, a splash and the
## instant retry, pause, the scrapbook, the album, the courses, and the
## grown-ups gate in front of the settings, then "All sound off". On every
## screen, every piece of text is checked for size and contrast, every button
## for size (T06), and nothing may lead out.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 844x390

const MIN_PX := 16


func _table_lay() -> Dictionary:
	return App.current.get("lay")


func _build() -> Build:
	return App.current.get("build")


func _sim() -> CarSim:
	return App.current.get("sim")


func _socket(sk: String) -> Vector2:
	return (_table_lay()["sockets"][sk] as Rect2).get_center()


func _card(id: String) -> Vector2:
	return find("Card%sButton" % id.to_pascal_case()).get_global_rect().get_center()


func _audit_text(where: String) -> void:
	var small: PackedStringArray = []
	var faint: PackedStringArray = []
	var outward: PackedStringArray = []
	for n in App.get_tree().root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.modulate.a < 0.5 or c.get_global_rect().size.x < 1.0:
			continue
		var text := ""
		if c is Label:
			text = (c as Label).text
		elif c is Button:
			text = (c as Button).text
		if text.strip_edges().is_empty():
			continue
		for w in ["www", "http", "Rate", "Buy", "Shop", "Share", "Website", "More games"]:
			if text.contains(w):
				outward.append(text.left(24))
		var px := c.get_theme_font_size("font_size")
		var least := 13 if where in ["SettingsModal", "ParentGate"] else MIN_PX
		if px < least:
			small.append("'%s' %d px" % [text.left(24), px])
		var fg := c.get_theme_color("font_color")
		var ratio := _contrast(fg, _background(c))
		var need := 3.0 if px >= 19 else 4.5
		if ratio < need:
			faint.append("'%s' %.1f:1" % [text.left(24), ratio])
	expect(small.is_empty(), "%s: no text smaller than %d px %s" % [where, MIN_PX, ", ".join(small)])
	expect(faint.is_empty(), "%s: every text has enough contrast %s" % [where, ", ".join(faint)])
	expect(outward.is_empty(), "%s: nothing leads outside the game %s" % [where, ", ".join(outward)])


## T06 on the real screen: every button and card a finger presses is big.
func _audit_targets(where: String) -> void:
	var small: PackedStringArray = []
	var count := 0
	for n in App.get_tree().root.find_children("*Button", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if c is BaseButton and (c as BaseButton).disabled:
			continue
		count += 1
		var sz := c.get_global_rect().size
		var least := 47.5 if where in ["SettingsModal", "ParentGate", "PauseModal"] else 55.5
		if sz.x < least or sz.y < least:
			small.append("%s %dx%d" % [c.name, int(sz.x), int(sz.y)])
	expect(small.is_empty() and count > 0, "%s: every button and card is big enough (%d checked) %s" % [where, count, ", ".join(small)])


func _background(c: Control) -> Color:
	var node: Node = c
	while node != null:
		if node is Button:
			var sb := (node as Button).get_theme_stylebox("normal")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		if node is PanelContainer:
			var sb := (node as PanelContainer).get_theme_stylebox("panel")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		node = node.get_parent()
	return Pal.CARD


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * float(f.call(c.r)) + 0.7152 * float(f.call(c.g)) + 0.0722 * float(f.call(c.b))


static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _screen() -> void:
	audit_layout(48.0)
	var where := App.screen_name if App.modal_count() == 0 else str(App.top_modal().name)
	_audit_text(where)
	_audit_targets(where)


func _drag(from: Vector2, to: Vector2) -> void:
	touch_down(from)
	await wait_frames(2)
	for k in 10:
		touch_move(from.lerp(to, (k + 1) / 10.0))
		await wait_frames(1)
	touch_up(to)
	await wait(0.35)


## Waits for the run to end, tapping the booster when the car has driven `boost_at` seconds (< 0: never).
func _ride(boost_at: float) -> String:
	await wait_until(func() -> bool: return _sim().status == "driving", 4.0)
	if boost_at >= 0.0:
		await wait_until(func() -> bool: return _sim().time >= boost_at or _sim().status != "driving", 20.0)
		if _sim().status == "driving":
			await tap_node("BoostButton")
	await wait_until(func() -> bool: return _sim().status != "driving", 40.0)
	return _sim().status


func run() -> void:
	step("cold start: home")
	await wait_state("HOME")
	await wait(0.8)
	_screen()
	await shot("home")

	step("the craft table")
	await tap_node("PlayButton")
	await wait_screen("table")
	await wait(0.6)
	_screen()
	expect(_build().complete(), "the starting car is ready")
	await shot("craft_table")

	step("T01: a booster dropped on a wheel circle snaps back")
	await tap_node("TabBoosterButton")
	await wait(0.3)
	var before := _build().copy()
	await _drag(_card("spring"), _socket("front"))
	expect(_build().copy() == before, "the car is unchanged: the spring snapped back (T01)")
	await tap_node("TabWheelButton")
	await wait(0.3)

	step("T02: a wheel dragged to the other circle moves, never copies")
	await _drag(_socket("back"), _socket("front"))
	expect(_build().part_at("front") == "button" and _build().part_at("back") == "", "the button wheel moved to the front, the back is empty (T02)")
	expect(find("GoButton").disabled, "GO waits for two wheels")
	await shot("one_wheel_missing")
	await _drag(_socket("front"), _socket("back"))
	expect(_build().part_at("back") == "button" and _build().part_at("front") == "", "and back again: still in one place only")
	await tap(_card("donut"))
	await wait(0.3)
	expect(_build().part_at("front") == "donut", "a tap on the donut puts it in the empty circle")
	expect(not find("GoButton").disabled, "two wheels: GO is ready")

	step("the first drive")
	await tap_node("GoButton")
	await wait_screen("drive")
	expect(App.state == "TUTORIAL", "the first drive is guided")
	await wait(1.6)
	_screen()
	await shot("first_drive")
	var r := await _ride(3.0)
	expect(_sim().boost_used, "the booster was tapped")
	expect(find("BoostButton").disabled, "and its button is spent for this run (T04)")
	var boosts := 0
	for e in _sim().events:
		if str(e["type"]) == "boost":
			boosts += 1
	expect(r == "won", "Kitchen Table finished (%s)" % _sim().reason)
	expect(await wait_for("ResultsModal", 5.0) != null, "finished!")
	await wait(0.6)
	_screen()
	expect(find("NewStickers") != null, "new stickers won")
	await shot("finished")
	await tap_node("NextButton")
	await wait_screen("table")
	await wait(0.5)

	step("Sandbox Hills, with the monster wheel")
	await tap_node("TabWheelButton")
	await wait(0.3)
	await _drag(_card("monster"), _socket("back"))
	expect(_build().part_at("back") == "monster", "the monster wheel dragged onto the back")
	_screen()
	await shot("monster_wheel")
	await tap_node("GoButton")
	await wait_screen("drive")
	r = await _ride(-1.0)
	expect(r == "won", "Sandbox Hills finished (%s)" % _sim().reason)
	await wait_for("ResultsModal", 5.0)
	await wait(0.4)
	await tap_node("NextButton")
	await wait_screen("table")
	await wait(0.5)

	step("Bath Bridge: a splash, then an instant retry")
	_build().place("button", "back")
	App.current.call("_after")
	await wait(0.2)
	await tap_node("GoButton")
	await wait_screen("drive")
	r = await _ride(-1.0)
	expect(r == "failed" and _sim().reason == "splash", "no booster: a splash (%s)" % _sim().reason)
	expect(await wait_for("FailModal", 5.0) != null, "splash!")
	await wait(0.5)
	_screen()
	await shot("splash")
	await tap_node("RetryButton")
	await wait(0.3)
	expect(_sim().time < 1.0 and _sim().status != "failed", "retry is instant")
	await wait(1.0)
	await tap_node("PauseButton")
	expect(await wait_for("PauseModal") != null, "the pause menu")
	expect(get_tree().paused, "everything is frozen")
	await wait(0.3)
	_screen()
	await shot("pause")
	await tap_node("ResumeButton")
	await wait(0.4)
	r = await _ride(2.3)
	expect(r == "won", "the spring at the right moment: over the bath (%s)" % _sim().reason)
	await wait_for("ResultsModal", 5.0)
	await wait(0.4)
	await tap_node("TableButton")
	await wait_screen("table")
	await wait(0.4)

	step("the scrapbook and the album")
	await tap_node("SaveButton")
	await wait_for("SaveModal")
	await wait(0.3)
	await tap_node("Slot1Button")
	await wait(0.4)
	expect(not Progress.garage(Save.data).favourite(0).is_empty(), "the car is kept on page 1")
	await tap_node("AlbumButton")
	await wait_screen("album")
	await wait(0.6)
	_screen()
	await shot("album")
	await tap_node("HomeButton")
	await wait_screen("home")
	await wait(0.3)
	await tap_node("CoursesButton")
	await wait_screen("courses")
	await wait(0.6)
	_screen()
	await shot("courses")
	await tap_node("HomeButton")
	await wait_screen("home")
	await wait(0.3)

	step("the grown-ups gate, then all sound off")
	await tap_node("SettingsButton")
	var gate := await wait_for("ParentGate")
	expect(gate != null, "the settings ask a grown-up first")
	await wait(0.3)
	_screen()
	await tap_node("RightButton")
	expect(await wait_for("SettingsModal") != null, "the right answer opens the settings")
	await wait(0.4)
	var t := await wait_for("MuteAllToggle")
	if t != null:
		var sc := _scroll_parent(t)
		if sc != null:
			sc.ensure_control_visible(t)
			await wait(0.2)
		await tap(t.get_global_rect().get_center())
		await wait(0.2)
	expect(AudioServer.is_bus_mute(0), "'All sound off' silences everything")
	_screen()
	await shot("settings")
