extends Bot
## Captures the store-listing screenshots at full device resolution (landscape).
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 932x430
## (Helpers here must not be named _start or _finish: those belong to Bot.)

const SIZE := Vector2i(2796, 1290)


func _sim() -> CarSim:
	return App.current.get("sim")


func _set_build(b: Dictionary) -> void:
	var g := Progress.garage(Save.data)
	var s: Dictionary = g.s["build"]
	s.clear()
	s.merge(b)
	g.build()
	Save.flush()


func _drive_to(course: String, b: Dictionary, until: Callable, boost_at: float) -> void:
	var g := Progress.garage(Save.data)
	g.set_course(course)
	_set_build(b)
	App.go("drive", {})
	await wait_screen("drive")
	await wait_until(func() -> bool: return _sim().status == "driving", 4.0)
	var fired := false
	await wait_until(func() -> bool:
		if not fired and boost_at >= 0.0 and _sim().time >= boost_at:
			_sim().boost()
			fired = true
		return until.call() or _sim().status != "driving", 30.0)


func run() -> void:
	await wait_state("HOME")
	await wait(1.5)
	await shot_hires("01_sticker_wheels", SIZE)
	await tap_node("PlayButton")
	await wait_screen("table")
	await wait(0.8)
	# a first run on the kitchen table, with its new stickers at the end
	await tap_node("GoButton")
	await wait_screen("drive")
	await wait_until(func() -> bool: return _sim().status == "won", 30.0)
	await wait_for("ResultsModal", 5.0)
	await wait(1.0)
	await shot_hires("06_win_new_stickers", SIZE)
	# every sticker, for the rest
	var g := Progress.garage(Save.data)
	for tr in g.tracks():
		if not g.done(str(tr["id"])):
			g.finish(str(tr["id"]), 2)
	g.set_course("bath")
	_set_build({"body": "banana", "front": "monster", "back": "skate", "booster": "balloon", "topper": "duck"})
	App.go("table", {})
	await wait_screen("table")
	await wait(0.6)
	await tap_node("TabWheelButton")
	await wait(0.3)
	await shot_hires("02_build_silly_cars", SIZE)
	# a sticker in the finger, its circle glowing
	var card := find("CardGearButton")
	var lay: Dictionary = App.current.get("lay")
	var to := (lay["sockets"]["front"] as Rect2).get_center() + Vector2(30, -40)
	touch_down(card.get_global_rect().get_center())
	await wait_frames(2)
	for k in 8:
		touch_move(card.get_global_rect().get_center().lerp(to, (k + 1) / 8.0))
		await wait_frames(1)
	await wait(0.2)
	await shot_hires("03_snap_on_stickers", SIZE)
	touch_up(to)
	await wait(0.4)
	# the balloon floats a bathtub over the bath
	await _drive_to("bath", {"body": "tub", "front": "gear", "back": "donut", "booster": "balloon", "topper": "crown"},
		func() -> bool: return _sim().boosting() and _sim().pos.x > 560.0, 1.5)
	await shot_hires("04_a_balloon_changes_everything", SIZE)
	# the rocket on the toy shelf
	await _drive_to("shelf", {"body": "shoe", "front": "monster", "back": "gear", "booster": "rocket", "topper": "shades"},
		func() -> bool: return _sim().boosting() and _sim().time > 2.7, 2.5)
	await shot_hires("05_rockets_and_springs", SIZE)
	g = Progress.garage(Save.data)
	_set_build({"body": "box", "front": "donut", "back": "button", "booster": "spring", "topper": "duck"})
	g.save_favourite(0)
	_set_build({"body": "banana", "front": "monster", "back": "skate", "booster": "balloon", "topper": "crown"})
	g.save_favourite(1)
	_set_build({"body": "shoe", "front": "gear", "back": "monster", "booster": "rocket", "topper": "shades"})
	g.save_favourite(2)
	Save.flush()
	App.go("courses", {})
	await wait_screen("courses")
	await wait(0.8)
	await shot_hires("07_four_toy_courses", SIZE)
	App.go("album", {})
	await wait_screen("album")
	await wait(0.6)
	var sc := _scroll_parent(find("Machines"))
	if sc != null:
		sc.ensure_control_visible(find("Machine3Button"))
	await wait(0.4)
	await shot_hires("08_a_scrapbook_of_machines", SIZE)
