extends TestCase
## The rules: the blueprint tests (T01 invalid parts snap back, T02 one part,
## one socket, T03 physics respawns cleanly, T04 the booster fires once per
## run, T05 the finish can't trigger after a fail, T06 large hit boxes) plus
## every course finishable with the stickers owned by then, progress and
## stars, the scrapbook, save repair and random stress.

const SCREENS := [Vector2(844, 390), Vector2(640, 360), Vector2(932, 430), Vector2(1024, 768), Vector2(780, 360), Vector2(1280, 800)]
const INSETS := [{}, {"left": 47.0, "right": 47.0, "bottom": 21.0}, {"left": 32.0, "right": 0.0, "top": 0.0, "bottom": 24.0}]


func _garage(state: Dictionary = {}) -> Garage:
	return Garage.new(GameData.db(), state)


func _all_owned() -> Array:
	return GameData.parts().keys()


func _build(owned: Array, state: Dictionary) -> Build:
	return Build.new(GameData.parts(), GameData.db()["parts"]["sockets"], owned, state)


func _sim(track_id: String, build: Dictionary, assist: bool = false) -> CarSim:
	return CarSim.new(GameData.tuning(), GameData.track(track_id), GameData.parts(), build, assist)


# ---- T01 ----------------------------------------------------------------------------------------------------

func test_t01_invalid_parts_snap_back() -> void:
	var b := _build(_all_owned(), {"body": "box", "front": "donut", "back": "button", "booster": "spring", "topper": ""})
	var before := b.copy()
	eq(b.place("monster", "booster"), "wrong_kind", "a wheel in the booster circle snaps back")
	eq(b.place("rocket", "front"), "wrong_kind", "a booster in a wheel circle snaps back")
	eq(b.place("duck", "back"), "wrong_kind", "a topper in a wheel circle snaps back")
	eq(b.place("gear", "body"), "wrong_kind", "a wheel isn't a body")
	eq(b.place("tub", "front"), "wrong_kind", "a body isn't a wheel")
	eq(b.place("teapot", "front"), "unknown", "an unknown sticker snaps back")
	eq(b.place("donut", "roof"), "no_socket", "there's no roof circle")
	eq(b.copy(), before, "and none of that changed the car")
	var snaps := b.events.filter(func(e: Dictionary) -> bool: return str(e["type"]) == "snap_back").size()
	eq(snaps, 7, "each one is a snap back")
	# stickers not yet won snap back too
	var fresh := _garage()
	var nb := fresh.build()
	eq(nb.place("rocket", "booster"), "locked", "a sticker not won yet snaps back")
	eq(nb.part_at("booster"), "spring", "the spring stays")


# ---- T02 ----------------------------------------------------------------------------------------------------

func test_t02_one_part_one_socket() -> void:
	var b := _build(_all_owned(), {"body": "box", "front": "donut", "back": "button", "booster": "", "topper": ""})
	eq(b.place("donut", "back"), "ok", "the donut moves to the back")
	eq(b.part_at("back"), "donut", "it's at the back")
	eq(b.part_at("front"), "", "and the front is empty - it isn't in two places")
	eq(b.place("monster", "back"), "ok", "the monster takes the back circle")
	eq(b.socket_of("donut"), "", "the donut goes back to the tray")
	# random drops: no sticker is ever in two circles
	var rng := RandomNumberGenerator.new()
	rng.seed = 2202
	var ids: Array = _all_owned()
	var dup := 0
	for k in 3000:
		var id := str(ids[rng.randi_range(0, ids.size() - 1)])
		var sk: String = ["front", "back", "booster", "topper", "body"][rng.randi_range(0, 4)]
		if rng.randf() < 0.15:
			b.remove(["front", "back", "booster", "topper"][rng.randi_range(0, 3)])
		else:
			b.place(id, sk)
		var seen := {}
		for s2 in Build.SOCKETS:
			var p := b.part_at(s2)
			if p != "":
				if seen.has(p):
					dup += 1
				seen[p] = true
	eq(dup, 0, "3,000 random drops: no sticker ever in two circles")
	# a damaged build with a sticker twice is repaired
	var twice := _build(_all_owned(), {"body": "box", "front": "gear", "back": "gear", "booster": "spring", "topper": "spring"})
	eq(twice.part_at("front"), "gear", "the first gear stays")
	eq(twice.part_at("back"), "", "the second is taken off")
	eq(twice.part_at("topper"), "", "a booster in the topper circle is taken off")


# ---- T03 ----------------------------------------------------------------------------------------------------

func test_t03_physics_respawns_cleanly() -> void:
	var builds := [
		{"body": "box", "front": "donut", "back": "button", "booster": "spring"},
		{"body": "banana", "front": "skate", "back": "monster", "booster": "rocket"},
		{"body": "tub", "front": "gear", "back": "donut", "booster": "balloon"},
		{"body": "shoe", "front": "monster", "back": "gear", "booster": "rocket"},
	]
	for tr in GameData.tracks():
		for bd in builds:
			var sim := _sim(str(tr["id"]), bd)
			var fresh := sim.snapshot()
			var first := sim.run(2.0)
			var end1 := [sim.pos, sim.angle, sim.time, sim.reason]
			sim.reset()
			eq(sim.snapshot(), fresh, "%s %s: after a run, reset is exactly a fresh start" % [str(tr["id"]), str(bd["body"])])
			var second := sim.run(2.0)
			eq(second, first, "%s %s: the same taps give the same result (%s)" % [str(tr["id"]), str(bd["body"]), first])
			eq([sim.pos, sim.angle, sim.time, sim.reason], end1, "%s %s: to the pixel" % [str(tr["id"]), str(bd["body"])])
	# the same drive at 30, 60 and 120 frames a second ends the same
	var outcomes := []
	for fps in [30.0, 60.0, 120.0]:
		var s3 := _sim("kitchen", builds[0])
		s3.reset()
		s3.go()
		var guard := 0
		while s3.status == "driving" and guard < 100000:
			s3.advance(1.0 / fps)
			guard += 1
		outcomes.append([s3.status, snappedf(s3.time, 0.01)])
	eq(outcomes[0], outcomes[1], "30 fps and 60 fps drive the same")
	eq(outcomes[1], outcomes[2], "60 fps and 120 fps drive the same")


# ---- T04 ----------------------------------------------------------------------------------------------------

func test_t04_the_booster_fires_once_per_run() -> void:
	for bo in ["spring", "rocket", "balloon"]:
		var sim := _sim("kitchen", {"body": "box", "front": "donut", "back": "button", "booster": bo})
		sim.reset()
		no(sim.boost(), "%s: not before GO" % bo)
		sim.go()
		for i in 30:
			sim.step()
		ok(sim.boost(), "%s: fires once" % bo)
		var vel := sim.vel
		no(sim.boost(), "%s: a second tap does nothing" % bo)
		eq(sim.vel, vel, "%s: and adds nothing" % bo)
		var fired := sim.events.filter(func(e: Dictionary) -> bool: return str(e["type"]) == "boost").size()
		eq(fired, 1, "%s: one boost in the run" % bo)
		sim.reset()
		sim.go()
		ok(sim.boost(), "%s: a new run has a fresh booster" % bo)
	var none := _sim("kitchen", {"body": "box", "front": "donut", "back": "button", "booster": ""})
	none.reset()
	none.go()
	no(none.boost(), "no booster, nothing to fire")
	var done := _sim("kitchen", {"body": "box", "front": "donut", "back": "button", "booster": "spring"})
	done.run(-1.0)
	no(done.boost(), "not after the run is over")


# ---- T05 ----------------------------------------------------------------------------------------------------

func test_t05_the_finish_cannot_trigger_after_a_fail() -> void:
	# a car that splashes, then is carried past the flag: still a splash
	var sim := _sim("bath", {"body": "box", "front": "donut", "back": "button", "booster": "spring"})
	eq(sim.run(-1.0), "failed", "no booster on Bath Bridge: a splash")
	eq(sim.reason, "splash", "it's a splash")
	sim.pos = Vector2(float(sim.track["finish"]) + 50.0, 250.0)
	for i in 120:
		sim.step()
	eq(sim.status, "failed", "past the flag after the fail: still failed")
	eq(sim.events.filter(func(e: Dictionary) -> bool: return str(e["type"]) == "won").size(), 0, "no finish event")
	# and the other way round: a finished run can't fail
	var w := _sim("kitchen", {"body": "box", "front": "donut", "back": "button", "booster": "spring"})
	eq(w.run(-1.0), "won", "Kitchen Table finished")
	w.pos.y = 9999.0
	w.angle = PI
	for i in 400:
		w.step()
	eq(w.status, "won", "a finished run stays finished")
	# every run ends exactly once
	var rng := RandomNumberGenerator.new()
	rng.seed = 2205
	var parts := GameData.parts()
	var wheels := ["button", "donut", "monster", "skate", "gear"]
	var bad := 0
	for k in 40:
		var f := str(wheels[rng.randi_range(0, 4)])
		var bk := str(wheels[rng.randi_range(0, 4)])
		var s2 := _sim(str(GameData.tracks()[k % 4]["id"]), {"body": ["box", "tub", "banana", "shoe"][k % 4], "front": f, "back": bk if bk != f else "button", "booster": ["", "spring", "rocket", "balloon"][rng.randi_range(0, 3)]})
		s2.run(rng.randf_range(0.0, 6.0))
		var ends := s2.events.filter(func(e: Dictionary) -> bool: return str(e["type"]) in ["won", "failed"]).size()
		if ends != 1:
			bad += 1
	eq(bad, 0, "40 random runs each end exactly once")


# ---- T06 ----------------------------------------------------------------------------------------------------

func test_t06_large_hit_boxes() -> void:
	var parts := GameData.parts()
	for v in SCREENS:
		for inset in INSETS:
			var safe := Rect2(float(inset.get("left", 0.0)), float(inset.get("top", 0.0)), v.x - float(inset.get("left", 0.0)) - float(inset.get("right", 0.0)), v.y - float(inset.get("top", 0.0)) - float(inset.get("bottom", 0.0)))
			var tag := "%dx%d %s" % [int(v.x), int(v.y), str(inset)]
			for body in ["box", "tub", "banana", "shoe"]:
				var bp: Dictionary = parts[body]
				var l := TableLayout.table(v, inset, Vector2(float(bp["size"][0]), float(bp["size"][1])), bp["sockets"])
				var t := TableLayout.table_targets(l)
				var small := 0
				var overlap := 0
				var outside := 0
				for i in t.size():
					var a: Rect2 = t[i]
					if a.size.x < 55.5 or a.size.y < 55.5:
						small += 1
					if not safe.grow(0.5).encloses(a):
						outside += 1
					for j in range(i + 1, t.size()):
						if a.intersects(t[j]):
							overlap += 1
				eq(small, 0, "%s %s: every craft-table button and card is at least 56 px" % [tag, body])
				eq(overlap, 0, "%s %s: none overlap" % [tag, body])
				eq(outside, 0, "%s %s: all inside the safe area" % [tag, body])
				var socks: Dictionary = l["sockets"]
				var ws := 0
				for sk in socks:
					if (socks[sk] as Rect2).size.x < 76.0:
						ws += 1
				eq(ws, 0, "%s %s: every snap circle is at least 76 px across" % [tag, body])
				no((socks["front"] as Rect2).intersects(socks["back"]), "%s %s: the two wheel circles don't overlap" % [tag, body])
				for sk in socks:
					no((socks[sk] as Rect2).intersects(l["tray"]), "%s %s: the %s circle is clear of the tray" % [tag, body, sk])
			var d := TableLayout.drive(v, inset)
			var dt := TableLayout.drive_targets(d)
			ge((d["boost"] as Rect2).size.x, 110.0, "%s: the booster button is big (%d px)" % [tag, int((d["boost"] as Rect2).size.x)])
			for i in dt.size():
				ok(safe.grow(0.5).encloses(dt[i]), "%s: drive button %d inside the safe area" % [tag, i])
				for j in range(i + 1, dt.size()):
					no((dt[i] as Rect2).intersects(dt[j]), "%s: drive buttons %d and %d don't overlap" % [tag, i, j])


# ---- courses ------------------------------------------------------------------------------------------------

func test_every_course_can_be_finished_with_the_stickers_owned_by_then() -> void:
	var g := _garage()
	for tr in GameData.tracks():
		var ref: Dictionary = tr["reference"]
		var owned := g.owned()
		for key in ["body", "front", "back", "booster"]:
			var id := str(ref.get(key, ""))
			if id != "":
				ok(owned.has(id), "%s: the reference car's %s (%s) is owned by then" % [str(tr["id"]), key, id])
		var sim := _sim(str(tr["id"]), ref)
		eq(sim.run(float(ref["boost_at"])), "won", "%s: the reference car finishes" % str(tr["id"]))
		g.finish(str(tr["id"]), 1)
	eq(g.owned().size(), 15, "every course finished: all 15 stickers")
	# the first course needs nothing new: the starting car finishes without touching the booster
	var start := _garage().build().copy()
	eq(_sim("kitchen", start).run(-1.0), "won", "the starting car finishes Kitchen Table with no booster at all")


func test_the_booster_window_is_forgiving() -> void:
	# on the courses with a gap, the reference car can tap the booster any time in a window of at least a second
	for id in ["bath", "shelf"]:
		var tr := GameData.track(id)
		var ref: Dictionary = tr["reference"]
		var ok_times := 0
		for k in 40:
			var at := k * 0.25
			if _sim(id, ref).run(at) == "won":
				ok_times += 1
		ge(ok_times * 0.25, 1.0, "%s: %.2f s of good tap times" % [id, ok_times * 0.25])


func test_assist_drive_keeps_wobbly_cars_upright() -> void:
	var wobbly := {"body": "banana", "front": "monster", "back": "skate", "booster": ""}
	var plain := 0
	var helped := 0
	for tr in GameData.tracks():
		var a := _sim(str(tr["id"]), wobbly)
		a.run(-1.0)
		if a.reason == "flipped":
			plain += 1
		var b := _sim(str(tr["id"]), wobbly, true)
		b.run(-1.0)
		if b.reason == "flipped":
			helped += 1
	le(helped, plain, "assist drive never flips more (%d vs %d)" % [helped, plain])


# ---- progress -----------------------------------------------------------------------------------------------

func test_courses_open_in_order_and_stars_count_once() -> void:
	var g := _garage()
	ok(g.unlocked("kitchen"), "the first course is open")
	no(g.unlocked("sandbox"), "the second waits")
	eq(g.owned().size(), 4, "four stickers to start")
	eq(g.open_themes(), ["kitchen"], "one theme")
	var r := g.finish("kitchen", 2)
	ok(bool(r["first"]), "a first finish")
	eq(r["unlocked"], ["monster", "balloon", "duck"], "three new stickers")
	ok(g.unlocked("sandbox"), "the next course opens")
	r = g.finish("kitchen", 1)
	eq(int(r["new_stars"]), 0, "a worse run adds nothing")
	eq(r["unlocked"], [], "and wins nothing twice")
	r = g.finish("kitchen", 3)
	eq(int(r["new_stars"]), 1, "a better one adds the difference")
	eq(g.total_stars(), 3, "three stars")
	eq(g.run_stars(10.0, 14.0, 1), 3, "fuel to spare and one try: three stars")
	eq(g.run_stars(1.0, 14.0, 1), 2, "nearly empty: two")
	eq(g.run_stars(10.0, 14.0, 9), 2, "many tries: two")
	eq(g.run_stars(0.0, 14.0, 9), 1, "just the finish: one")
	g.set_course("sandbox")
	g.try_run()
	g.try_run()
	eq(g.tries(), 2, "tries are counted")
	g.set_course("kitchen")
	eq(g.tries(), 0, "and start again on another course")


func test_the_scrapbook_keeps_five_machines() -> void:
	var g := _garage()
	ok(g.save_favourite(0), "the car is kept on page 1")
	g.build().place("donut", "back")
	ok(g.build().part_at("front") == "", "a wheel moved")
	no(g.save_favourite(1), "a car with one wheel can't be kept")
	ok(g.load_favourite(0), "page 1 back on the table")
	eq(g.build().copy(), {"body": "box", "front": "donut", "back": "button", "booster": "spring", "topper": ""}, "exactly as it was")
	no(g.load_favourite(3), "an empty page loads nothing")
	no(g.save_favourite(5), "there are five pages")


func test_a_damaged_save_is_repaired() -> void:
	var junk := {"done": {"kitchen": 9, "nowhere": 2, "sandbox": "x", "bath": NAN},
		"build": {"body": "rocket", "front": "monster", "back": "monster", "booster": "duck", "topper": 7, "wings": "yes"},
		"favourites": [{"body": "box", "front": "donut", "back": "button"}, "x", null, {"body": "box", "front": "donut"}, {}, {}, {}],
		"course": "shelf", "tries": -3, "assist": "yes"}
	var g := Garage.new(GameData.db(), junk)
	eq(g.stars("kitchen"), 3, "stars clamped to 3")
	no(g.s["done"].has("nowhere"), "unknown courses dropped")
	no(g.s["done"].has("sandbox"), "a non-number dropped")
	no(g.s["done"].has("bath"), "NaN dropped")
	var b := g.build()
	eq(b.body(), "box", "a body that isn't a body becomes the first owned body")
	eq(b.part_at("front"), "monster", "the monster wheel, won on Kitchen Table, stays")
	eq(b.part_at("back"), "", "but only once")
	eq(b.part_at("booster"), "", "a duck isn't a booster")
	no(g.s["build"].has("wings"), "unknown sockets dropped")
	eq((g.s["favourites"] as Array).size(), 5, "five pages")
	ok(not g.favourite(0).is_empty(), "a good machine is kept")
	ok(g.favourite(3).is_empty(), "a machine with one wheel is dropped")
	eq(g.course(), "kitchen", "a locked course falls back to the first")
	eq(g.tries(), 0, "negative tries reset")
	eq(g.assist(), false, "assist must be true or false")
	# repair is in place: a live build keeps working after a save repair
	var live := _garage()
	var lb := live.build()
	lb.place("button", "front")
	Progress.sanitize({"garage": live.s})
	eq(live.s["build"]["front"], "button", "the save still sees the live car after a repair")


func test_random_builds_never_break_the_physics() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2222
	var wheels := ["button", "donut", "monster", "skate", "gear"]
	var bad := 0
	for k in 60:
		var f := str(wheels[rng.randi_range(0, 4)])
		var bk := str(wheels[rng.randi_range(0, 4)])
		var sim := _sim(str(GameData.tracks()[k % 4]["id"]), {"body": ["box", "tub", "banana", "shoe"][rng.randi_range(0, 3)], "front": f, "back": bk, "booster": ["", "spring", "rocket", "balloon"][rng.randi_range(0, 3)]}, rng.randf() < 0.3)
		sim.reset()
		sim.go()
		var tap := rng.randf_range(0.0, 8.0)
		var guard := 0
		while sim.status == "driving" and guard < 6000:
			if sim.time >= tap:
				sim.boost()
			sim.step()
			guard += 1
			if not (is_finite(sim.pos.x) and is_finite(sim.pos.y) and is_finite(sim.angle) and is_finite(sim.vel.length())):
				bad += 1
				break
		if sim.status == "driving":
			bad += 1
	eq(bad, 0, "60 random cars on random courses: always finite, always ending")


func test_nothing_in_the_game_leads_outside_it() -> void:
	var banned := ["shell_open", "OS.execute", "create_process", "HTTPRequest", "HTTPClient", "http://", "https://", "JavaScriptBridge", "request_permission", "StreamPeerTCP", "WebSocket"]
	var found: PackedStringArray = []
	for dir in ["res://scripts", "res://kit"]:
		for f in _scripts(dir):
			var text := FileAccess.get_file_as_string(f)
			for w in banned:
				if text.contains(w):
					found.append("%s: %s" % [f, w])
	eq(found, PackedStringArray(), "no script opens links, other apps, the network or permissions")
	ok(FileAccess.get_file_as_string("res://scripts/core/main.gd").contains("\"gate_settings\": true"), "settings sit behind the grown-ups gate")
	no(FileAccess.get_file_as_string("res://export_presets.cfg").contains("permissions/internet=true"), "the Android build asks for no internet permission")


func _scripts(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out += _scripts(dir.path_join(sub))
	return out


func test_every_sound_can_be_switched_off() -> void:
	Save.path_override = temp_path("mute")
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	Save.set_setting("mute_all", true)
	load("res://scripts/core/main.gd").call("apply_mute")
	ok(AudioServer.is_bus_mute(0), "'All sound off' mutes the master bus")
	Save.set_setting("mute_all", false)
	load("res://scripts/core/main.gd").call("apply_mute")
	no(AudioServer.is_bus_mute(0), "and back on")
