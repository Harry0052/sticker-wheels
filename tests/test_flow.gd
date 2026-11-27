extends TestCase
## Boots the real main scene headless and walks the whole flow: BOOT -> HOME
## -> PLAY (the craft table, the starting car ready) -> GO (the first drive,
## guided: TUTORIAL) -> the finish -> RESULTS with new stickers -> the next
## course -> the app closed and reopened (the course and the car are kept) ->
## a part swapped -> a drive, paused and resumed, a splash and the instant
## retry -> the scrapbook -> the album -> the settings, behind the gate -> reset.

var _main: Node


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()


func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


## Fast-forwards the drive (the screen still sees every event), tapping the booster at `boost_at` seconds.
func _drive(boost_at: float = -1.0) -> String:
	var sim: CarSim = App.current.get("sim")
	await _wait(func() -> bool: return sim.status == "driving", 600)
	var tapped := false
	for i in 4000:
		if sim.status != "driving":
			break
		if not tapped and boost_at >= 0.0 and sim.time >= boost_at:
			App.current.call("do_boost")
			tapped = true
		sim.advance(0.05)
		await tree.process_frame
	await tree.process_frame
	return sim.status


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.clock.synthetic = true
	App.clock.reset()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("table"), "the craft table")
	var b: Build = App.current.get("build")
	ok(b.complete(), "the starting car is ready to go")
	ok(await _press("GoButton"), "GO")
	ok(await _on("drive"), "the test drive")
	eq(App.state, "TUTORIAL", "the first drive is guided")
	eq(await _drive(), "won", "Kitchen Table finished with the starting car")
	ok(await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == "ResultsModal", 600), "finished!")
	eq(App.state, "RESULTS", "RESULTS state")
	var g := Progress.garage(Save.data)
	ok(g.done("kitchen"), "the course is done")
	ok(g.owned().has("monster") and g.owned().has("balloon"), "new stickers won")
	ok(bool(Save.data["tutorial_complete"]), "the guide is done")
	ok(await _press("NextButton"), "next course")
	ok(await _on("table"), "back to the craft table")
	eq(Progress.garage(Save.data).course(), "sandbox", "for Sandbox Hills")

	# ---- a part swapped, then the app closed and reopened
	b = App.current.get("build")
	eq(b.place("monster", "back"), "ok", "the monster wheel on the back")
	App.current.call("_after")
	await _close_app()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("table"), "the craft table")
	eq(Progress.garage(Save.data).course(), "sandbox", "the course is kept")
	b = App.current.get("build")
	eq(b.part_at("back"), "monster", "and the car is exactly as it was")

	# ---- a wrong part snaps back (T01) and one sticker can't be in two places (T02), through the screen
	App.current.call("drag_begin", "balloon", "tray", Vector2(700, 300))
	var lay: Dictionary = App.current.get("lay")
	App.current.call("drag_end", (lay["sockets"]["front"] as Rect2).get_center())
	eq(b.part_at("front"), "donut", "a balloon dropped on a wheel circle snaps back")
	App.current.call("drag_begin", "monster", "back", (lay["sockets"]["back"] as Rect2).get_center())
	App.current.call("drag_end", (lay["sockets"]["front"] as Rect2).get_center())
	eq(b.part_at("front"), "monster", "the monster wheel dragged to the front")
	eq(b.part_at("back"), "", "leaves the back empty")
	ok(_button("GoButton").disabled, "and GO waits for two wheels")
	b.place("donut", "back")
	App.current.call("_after")

	# ---- drive, pause and resume
	ok(await _press("GoButton"), "GO")
	ok(await _on("drive"), "the drive")
	eq(App.state, "PLAYING", "playing")
	var sim: CarSim = App.current.get("sim")
	await _wait(func() -> bool: return sim.status == "driving", 600)
	App.pause()
	eq(App.state, "PAUSED", "paused")
	ok(tree.paused, "the scene tree is frozen")
	var t0 := sim.time
	for i in 5:
		await tree.process_frame
	eq(sim.time, t0, "the car doesn't move while paused")
	App.resume()
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "resumed")
	ok(App.current.call("restart") == null, "instant retry")
	eq(sim.time, 0.0, "the run starts again from the line")
	eq(Progress.garage(Save.data).tries(), 2, "two tries counted")
	App.current.call("leave_to_table")
	ok(await _on("table"), "the craft table")

	# ---- the scrapbook and the album
	g = Progress.garage(Save.data)
	ok(g.save_favourite(2), "kept on page 3")
	Save.flush()
	App.go("album", {})
	ok(await _on("album"), "the album")
	ok((tree.root.find_children("StickerCount", "Label", true, false)[0] as Label).text.begins_with("Stickers: 7 of 15"), "seven of fifteen stickers")
	ok(await _press("Machine3Button"), "page 3")
	ok(await _on("table"), "loads it on the craft table")

	# ---- settings ask a grown-up first
	App.go("home", {})
	ok(await _on("home"), "home")
	ok(await _press("SettingsButton"), "the gear")
	ok(await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == "ParentGate"), "the grown-ups question comes first")
	ok(await _press("CancelButton"), "a child taps cancel")
	await _wait(func() -> bool: return App.modal_count() == 0)
	no(tree.root.find_children("SettingsModal", "", true, false).any(func(n: Node) -> bool: return (n as Control).is_visible_in_tree()), "and the settings never open")

	# ---- reset
	Save.reset_progress()
	g = Progress.garage(Save.data)
	eq(g.total_stars(), 0, "no stars after a reset")
	eq(g.owned().size(), 4, "the four starting stickers")

	App.reset_for_tests()
	App.clock.synthetic = false
	App.clock.reset()
	Save.path_override = ""
