extends Screen
## The test drive. The car sets off by itself; the big round button fires the
## booster - once (T04). The run ends at the flag, or when the car is upside
## down for two seconds, stuck, out of fuel, or in the water. Retry is instant
## and keeps the car; the craft-table button goes back to swap a part.
## Finishing a course wins stars and new stickers.

var garage: Garage
var sim: CarSim
var track: Dictionary
var build: Dictionary
var lay: Dictionary = {}
var cam: Vector2 = Vector2.ZERO
var zoom: float = 1.0
var roll: float = 0.0
var ended: bool = false
var _t: float = 0.0
var _start_in: float = 0.0
var _view: View
var _gauge: Gauge
var _boost: KitButton
var _leaving: bool = false
var _coach: Coach
var dust: Array = []


class View extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		screen.draw_view(self)


## Fuel left (a can and a bar) and how far along the course the car is (a little car on a line).
class Gauge extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Color(1, 1, 1, 0.92), 18.0)
		var sim: CarSim = screen.sim
		if sim == null:
			return
		var half := size.x * 0.42
		# fuel: a can, then a bar
		var can := Rect2(Vector2(14, size.y * 0.25), Vector2(20, size.y * 0.5))
		Draw.rounded_rect(self, can, Pal.CORAL, 4.0)
		draw_rect(Rect2(can.position + Vector2(6, -6), Vector2(8, 6)), Pal.CORAL_DEEP)
		var bar := Rect2(Vector2(44, size.y * 0.35), Vector2(half - 44, size.y * 0.3))
		Draw.rounded_rect(self, bar, Color("E8DFD0"), 8.0)
		var f := clampf(sim.fuel / maxf(sim.fuel_full(), 0.01), 0.0, 1.0)
		if f > 0.0:
			Draw.rounded_rect(self, Rect2(bar.position, Vector2(bar.size.x * f, bar.size.y)), Pal.MINT_DEEP if f > 0.25 else Pal.CORAL_DEEP, 8.0)
		# progress: start, flag, and the car between
		var a := Vector2(half + 24, size.y * 0.5)
		var b := Vector2(size.x - 26, size.y * 0.5)
		draw_line(a, b, Pal.INK_SOFT, 3.0, true)
		draw_circle(a, 5.0, Pal.MINT_DEEP)
		draw_line(b, b - Vector2(0, 18), Pal.INK, 2.0)
		draw_rect(Rect2(b - Vector2(0, 18), Vector2(12, 8)), Pal.INK)
		var p := a.lerp(b, sim.progress())
		Draw.rounded_rect(self, Rect2(p - Vector2(10, 7), Vector2(20, 12)), Pal.YELLOW_DEEP, 4.0)


func _enter() -> void:
	garage = Progress.garage(Save.data)
	track = garage.track(garage.course())
	var b := garage.build()
	build = b.copy()
	sim = CarSim.new(GameData.tuning(), track, garage.parts(), build, garage.assist())
	App.set_state("TUTORIAL" if not bool(Save.data["tutorial_complete"]) else "PLAYING")
	Audio.play_music("theme")
	_view = View.new(self)
	_view.name = "View"
	add_child(_view)
	var pause := UI.icon_button("pause", 56.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: App.pause())
	add_child(pause)
	var tbl := UI.icon_button("shirt", 56.0, "secondary")
	tbl.name = "CraftButton"
	tbl.sound = "back"
	tbl.pressed.connect(leave_to_table)
	add_child(tbl)
	_gauge = Gauge.new(self)
	_gauge.name = "Gauge"
	add_child(_gauge)
	var bo := str(build.get("booster", ""))
	_boost = UI.button("", "primary", {"spring": "arrow_up", "rocket": "forward", "balloon": "heart"}.get(bo, "close"))
	_boost.name = "BoostButton"
	_boost.icon_scale = 0.42
	_boost.pressed.connect(do_boost)
	add_child(_boost)
	_coach = Coach.new()
	_coach.max_width = 240.0
	_coach.font_size = 20.0
	_coach.bubble_color = Pal.WHITE
	_coach.text_color = Pal.INK
	add_child(_coach)
	resized.connect(_layout)
	_layout()
	_start()


func _layout() -> void:
	lay = TableLayout.drive(size, App.safe_margins())
	for pair in [["PauseButton", "pause"], ["CraftButton", "garage"], ["Gauge", "fuel"], ["BoostButton", "boost"]]:
		var c: Control = get_node(str(pair[0]))
		var r: Rect2 = lay[str(pair[1])]
		c.position = r.position
		c.size = r.size
		c.custom_minimum_size = r.size
	zoom = clampf(size.y / 300.0, 1.0, 2.4)


func _start() -> void:
	sim.reset()
	ended = false
	roll = 0.0
	dust.clear()
	_start_in = 0.05 if App.reduced_motion() else 0.5
	_boost.disabled = str(build.get("booster", "")) == ""
	_boost.modulate.a = 1.0
	garage.try_run()
	Save.flush()


func do_boost() -> void:
	if ended or _leaving:
		return
	if sim.boost():
		Audio.play({"spring": "boing", "rocket": "zoom", "balloon": "pop"}.get(str(build.get("booster", "")), "pop"))
		App.haptic(30)
		_boost.disabled = true
		_boost.modulate.a = 0.45
		if App.state == "TUTORIAL":
			_coach.hide_hint()


func _process(delta: float) -> void:
	_t += delta
	if sim == null or _leaving:
		return
	if _start_in > 0.0:
		_start_in -= delta
		if _start_in <= 0.0:
			sim.go()
			Audio.play("go")
	var before := sim.pos.x
	sim.advance(delta)
	for wd in sim.wheels:
		roll = sim.pos.x / maxf(float(wd["part"]["radius"]), 1.0)
		break
	if sim.contact and absf(sim.pos.x - before) > 0.5 and not App.reduced_motion() and randf() < 0.25:
		dust.append({"p": sim.pos + Vector2(-40, 30), "life": 0.5})
	for d in dust:
		d["life"] = float(d["life"]) - delta
	dust = dust.filter(func(d: Dictionary) -> bool: return float(d["life"]) > 0.0)
	# the camera: the car a third of the way across, following gently up and down
	# a floating balloon needs room above the car: the camera rises while it lifts
	var lift := 0.72 if sim.boosting() and str(build.get("booster", "")) == "balloon" else 0.58
	var want := Vector2(sim.pos.x - size.x / zoom * 0.35, sim.pos.y - size.y / zoom * lift)
	cam = want if _t < 0.2 else cam.lerp(want, minf(1.0, delta * 5.0))
	for e in sim.events:
		match str(e["type"]):
			"fuel_out":
				Audio.play("warning", -6.0)
			"won":
				_won()
			"failed":
				_failed(str(e["reason"]))
	sim.events.clear()
	_update_coach()
	_view.queue_redraw()
	_gauge.queue_redraw()


func _update_coach() -> void:
	if App.state != "TUTORIAL" or ended or sim.boost_used or str(build.get("booster", "")) == "" or sim.status != "driving":
		_coach.hide_hint()
		return
	if sim.time > 1.5:
		_coach.gap = 20.0
		_coach.show_hint("Tap to boost - once!", (lay["boost"] as Rect2).get_center() - Vector2(0, 60), "tap", "above")


func _won() -> void:
	if ended:
		return
	ended = true
	_coach.hide_hint()
	var stars := garage.run_stars(sim.fuel, sim.fuel_full(), garage.tries())
	var res := garage.finish(str(track["id"]), stars)
	if App.state == "TUTORIAL":
		Save.data["tutorial_complete"] = true
	Save.flush()
	App.set_state("RESULTS")
	Audio.play("win")
	App.haptic(50)
	await get_tree().create_timer(0.1 if App.reduced_motion() else 0.8).timeout
	if not is_inside_tree() or _leaving:
		return
	var m := KitModal.new("Finished!", false, 520.0)
	m.name = "ResultsModal"
	# one row: the stars (each with what it's for) and, the first time, the new stickers
	var row := UI.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var fuel_ok := sim.fuel / maxf(sim.fuel_full(), 0.01) >= float(GameData.tuning()["fuel_star"])
	var tries_ok := garage.tries() <= int(GameData.tuning()["tries_star"])
	var st := StarRow.new([true, fuel_ok, tries_ok])
	st.name = "RunStars"
	row.add_child(st)
	if not (res["unlocked"] as Array).is_empty():
		var prizes := Prizes.new(res["unlocked"], garage.parts())
		prizes.name = "NewStickers"
		row.add_child(prizes)
		Audio.play("unlock", -2.0)
	m.add(row)
	var idx := garage.track_index(str(track["id"]))
	if idx + 1 < garage.tracks().size():
		m.add_button("Next course", "primary", "next", Callable(), "arrow_right")
	m.add_button("Again", "secondary", "again", Callable(), "retry")
	m.add_button("Craft table", "ghost", "table", Callable(), "shirt")
	App.push_modal(m)
	var choice: String = await m.closed
	match choice:
		"next":
			garage.set_course(str(garage.tracks()[idx + 1]["id"]))
			Save.flush()
			_go_to("table")
		"again":
			App.set_state("PLAYING")
			_start()
		_:
			_go_to("table")


const REASONS := {
	"flipped": ["Upside down!", "Try a lower body, or turn on assist drive (the shield)."],
	"stuck": ["Stuck!", "Try bigger or grippier wheels - or a booster."],
	"fuel": ["Out of fuel!", "A lighter car goes further. A booster helps too."],
	"splash": ["Splash!", "Tap the booster just before the gap: jump, zoom or float!"],
	"slow": ["Too slow!", "Try faster wheels, or the rocket."],
}


func _failed(reason: String) -> void:
	if ended:
		return
	ended = true
	_coach.hide_hint()
	Audio.play("boing" if reason != "splash" else "splash")
	App.haptic(30)
	Save.flush()
	await get_tree().create_timer(0.1 if App.reduced_motion() else 0.7).timeout
	if not is_inside_tree() or _leaving:
		return
	var info: Array = REASONS.get(reason, ["Oops!", "Try again!"])
	var m := KitModal.new(str(info[0]), false, 420.0)
	m.name = "FailModal"
	var row := UI.hbox(10)
	var pic := ReasonPic.new(reason)
	pic.name = "ReasonPicture"
	pic.custom_minimum_size = Vector2(110, 64)
	row.add_child(pic)
	var hint := UI.body(str(info[1]), 17, Pal.INK, HORIZONTAL_ALIGNMENT_LEFT)
	hint.name = "FailHint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.custom_minimum_size.x = 220
	row.add_child(hint)
	m.add(row)
	m.add_button("Try again", "primary", "retry", Callable(), "retry")
	m.add_button("Craft table", "secondary", "table", Callable(), "shirt")
	App.push_modal(m)
	var choice: String = await m.closed
	if choice == "retry":
		_start()
	else:
		_go_to("table")


func restart() -> void:
	if _leaving:
		return
	_start()


func leave_to_table() -> void:
	_go_to("table")


func _go_to(screen: String) -> void:
	if _leaving:
		return
	_leaving = true
	Save.flush()
	App.go(screen, {})


func on_back() -> bool:
	return false


# ---- drawing -----------------------------------------------------------------------------------------------

func draw_view(ci: Control) -> void:
	if sim == null:
		return
	TrackArt.draw(ci, track, cam, size, _t, zoom)
	for d in dust:
		ci.draw_circle(((d["p"] as Vector2) - cam) * zoom, 6.0 * zoom * float(d["life"]) * 2.0, Color(1, 1, 1, 0.5 * float(d["life"]) * 2.0))
	CarArt.car(ci, garage.parts(), build, (sim.pos - cam) * zoom, sim.angle, zoom, _t, roll, sim.boosting(), App.reduced_motion())


## The run's three stars, each with what it was for: the finish, fuel to spare, few tries.
class StarRow extends Control:
	var got: Array

	func _init(p_got: Array) -> void:
		got = p_got
		custom_minimum_size = Vector2(228, 84)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var words := ["finish", "fuel", "tries"]
		for i in 3:
			var c := Vector2(size.x * 0.5 + (i - 1) * 74.0, 30.0)
			Draw.star(self, c, 24.0, Pal.YELLOW if bool(got[i]) else Color(0, 0, 0, 0.12))
			if UI.font_bold != null:
				Draw.text(self, UI.font_bold, Vector2(c.x, 72.0), words[i], 16, Pal.INK if bool(got[i]) else Pal.INK_SOFT)


class Prizes extends Control:
	var ids: Array
	var parts: Dictionary

	func _init(p_ids: Array, p_parts: Dictionary) -> void:
		ids = p_ids
		parts = p_parts
		custom_minimum_size = Vector2(maxf(84.0, 84.0 * p_ids.size()), 84)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var n := ids.size()
		for i in n:
			var c := Vector2(size.x * 0.5 + (i - (n - 1) * 0.5) * 82.0, size.y * 0.5)
			Draw.rounded_rect(self, Rect2(c - Vector2(37, 37), Vector2(74, 74)), Pal.CARD, 14.0)
			Draw.rounded_outline(self, Rect2(c - Vector2(37, 37), Vector2(74, 74)), Pal.MINT_DEEP, 14.0, 3.0)
			CarArt.icon(self, parts[str(ids[i])], c, 56.0)


## A picture for why the run ended: a car on its roof, a car against a wall, an empty fuel can, a splash.
class ReasonPic extends Control:
	var reason: String

	func _init(p_reason: String) -> void:
		reason = p_reason
		custom_minimum_size = Vector2(200, 64)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_set_transform(c * 0.25, 0.0, Vector2(0.75, 0.75))
		match reason:
			"flipped":
				draw_line(c + Vector2(-70, 30), c + Vector2(70, 30), Pal.INK_SOFT, 3.0)
				Draw.rounded_rect(self, Rect2(c + Vector2(-30, -4), Vector2(60, 26)), Pal.YELLOW, 6.0)
				draw_circle(c + Vector2(-18, -10), 9.0, Pal.INK)
				draw_circle(c + Vector2(18, -10), 9.0, Pal.INK)
			"stuck":
				draw_line(c + Vector2(-70, 30), c + Vector2(70, 30), Pal.INK_SOFT, 3.0)
				draw_rect(Rect2(c + Vector2(26, -20), Vector2(30, 50)), Pal.CARDBOARD_DEEP)
				Draw.rounded_rect(self, Rect2(c + Vector2(-40, -6), Vector2(60, 24)), Pal.YELLOW, 6.0)
				draw_circle(c + Vector2(-28, 22), 8.0, Pal.INK)
				draw_circle(c + Vector2(8, 22), 8.0, Pal.INK)
			"fuel":
				Draw.rounded_rect(self, Rect2(c + Vector2(-22, -30), Vector2(44, 60)), Pal.CORAL, 8.0)
				draw_rect(Rect2(c + Vector2(-8, -40), Vector2(16, 10)), Pal.CORAL_DEEP)
				Draw.rounded_rect(self, Rect2(c + Vector2(-14, -18), Vector2(28, 40)), Pal.WHITE, 4.0)
			"splash":
				draw_rect(Rect2(c + Vector2(-70, 10), Vector2(140, 30)), Color("6FB6E3"))
				for k in 5:
					draw_circle(c + Vector2(-40 + k * 20, 0 - (k % 2) * 10), 7.0, Color("BFE3F7"))
			_:
				Draw.star(self, c, 30.0, Pal.YELLOW)
