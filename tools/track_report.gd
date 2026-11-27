extends SceneTree
## Content report: every course driven by the game's own physics, with the
## stickers a player owns by the time it opens.
##  - the reference car finishes (and the starting car finishes the first
##    course without touching the booster);
##  - how many cars (bodies x wheel pairs x boosters) can finish, and how long
##    the window is to tap the booster, sampled every quarter second;
##  - courses with a gap really need a booster.
##   godot --headless --path . --script res://tools/track_report.gd
## Writes docs/track_report.txt.

var _out: PackedStringArray = []


func _initialize() -> void:
	GameData.load_all()
	var ok := true
	var parts := GameData.parts()
	var g := Garage.new(GameData.db(), {})
	_say("Sticker Wheels content report: %d courses, %d sticker parts." % [GameData.tracks().size(), parts.size()])
	_say("")
	for tr in GameData.tracks():
		var id := str(tr["id"])
		var owned := g.owned()
		var bodies: Array = owned.filter(func(p: String) -> bool: return str(parts[p]["kind"]) == "body")
		var wheels: Array = owned.filter(func(p: String) -> bool: return str(parts[p]["kind"]) == "wheel")
		var boosters: Array = owned.filter(func(p: String) -> bool: return str(parts[p]["kind"]) == "booster")
		var ref: Dictionary = tr["reference"]
		var problems: PackedStringArray = []
		var rs := CarSim.new(GameData.tuning(), tr, parts, ref)
		if rs.run(float(ref["boost_at"])) != "won":
			problems.append("the reference car doesn't finish (%s)" % rs.reason)
		var cars := 0
		var finishers := 0
		var no_boost := 0
		var best_window := 0.0
		for b in bodies:
			for f in wheels:
				for bk in wheels:
					if f == bk:
						continue
					for bo in [""] + boosters:
						cars += 1
						var build := {"body": b, "front": f, "back": bk, "booster": bo}
						var won := 0
						if bo == "":
							won = 1 if CarSim.new(GameData.tuning(), tr, parts, build).run(-1.0) == "won" else 0
							no_boost += won
						else:
							for k in 32:
								if CarSim.new(GameData.tuning(), tr, parts, build).run(k * 0.25) == "won":
									won += 1
							best_window = maxf(best_window, won * 0.25)
						if won > 0:
							finishers += 1
		if finishers == 0:
			problems.append("no car can finish")
		var gap := false
		var pts: Array = tr["ground"]
		for i in range(pts.size() - 1):
			if absf(float(pts[i][0]) - float(pts[i + 1][0])) < 0.5 and float(pts[i + 1][1]) - float(pts[i][1]) > 100.0:
				gap = true
		if gap and no_boost > 0:
			problems.append("%d cars cross the gap with no booster" % no_boost)
		if id == "kitchen":
			var start := g.build().copy()
			if CarSim.new(GameData.tuning(), tr, parts, start).run(-1.0) != "won":
				problems.append("the starting car can't finish without the booster")
		if not problems.is_empty():
			ok = false
		_say("  %-14s with %2d stickers: %3d of %3d cars can finish (%d with no booster); best booster window %.2f s%s  %s%s" % [
			str(tr["name"]), owned.size(), finishers, cars, no_boost, best_window, "; a gap: a booster is needed" if gap else "",
			"OK" if problems.is_empty() else "FAIL", "" if problems.is_empty() else "\n      " + "\n      ".join(problems)])
		g.finish(id, 1)
	_say("")
	_say("  stickers after every course: %d of %d" % [g.owned().size(), parts.size()])
	if g.owned().size() != parts.size():
		ok = false
	_say("RESULT: %s" % ("every course can be finished with the stickers owned by then, the first with the starting car, and every gap needs a booster" if ok else "a course needs work"))
	var f := FileAccess.open("res://docs/track_report.txt", FileAccess.WRITE)
	f.store_string("\n".join(_out) + "\n")
	f.close()
	quit(0 if ok else 1)


func _say(line: String) -> void:
	_out.append(line)
	print(line)
