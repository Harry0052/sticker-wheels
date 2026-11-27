extends Screen
## The craft table. The car sits on the left with a snap circle for each
## socket: two wheels, a booster and a topper (and the whole car is the body's
## socket). Drag a sticker from the tray on the right onto its circle - or just
## tap it, and it goes to the right place. A sticker dropped anywhere it doesn't
## fit pops back to the tray (T01); one sticker can only be in one place, so
## dragging it to the other wheel moves it (T02). Drag a part off the car to
## take it off. GO tests the car on the course.

var garage: Garage
var build: Build
var lay: Dictionary = {}
var tab: String = "wheel"
var drag_id: String = ""
var drag_from: String = ""       # "tray" or a socket
var drag_pos: Vector2
var drag_start: Vector2
var flyback: Dictionary = {}     # {"id", "from", "to", "t"}
var wiggle: Dictionary = {}      # socket -> seconds
var _t: float = 0.0
var _stage: Stage
var _ghost: Ghost
var _cards: Array = []
var _tabs: Dictionary = {}
var _go: KitButton
var _assist: KitButton
var _title: Label
var _coach: Coach
var _leaving: bool = false

const TABS := [["body", "Bodies", "shirt"], ["wheel", "Wheels", "retry"], ["booster", "Boosters", "arrow_up"], ["topper", "Toppers", "star"]]


class Stage extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var e := event as InputEventMouseButton
			var g := get_global_rect().position + e.position
			if e.pressed:
				screen.stage_down(g)
			else:
				screen.drag_end(g)
			accept_event()
		elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
			screen.drag_move(get_global_rect().position + (event as InputEventMouseMotion).position)
			accept_event()

	func _draw() -> void:
		screen.draw_stage(self)


class Ghost extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		screen.draw_ghost(self)


## A sticker card in the tray: press and drag it, or tap it.
class Card extends Control:
	var screen: Variant
	var id: String = ""
	var _held: bool = false

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if id == "":
			return
		var at := Vector2.ZERO
		if event is InputEventMouse:
			at = get_global_rect().position + (event as InputEventMouse).position
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if (event as InputEventMouseButton).pressed:
				_held = true
				screen.drag_begin(id, "tray", at)
			elif _held:
				_held = false
				screen.drag_end(at)
			accept_event()
		elif event is InputEventMouseMotion and _held:
			screen.drag_move(at)
			accept_event()

	func _draw() -> void:
		if id == "":
			return
		var r := Rect2(Vector2.ZERO, size)
		var owned: bool = screen.garage.owned().has(id)
		var used: bool = screen.build.socket_of(id) != ""
		Draw.rounded_rect(self, r, Pal.WHITE if owned else Color("EEE6D6"), 16.0)
		Draw.rounded_outline(self, r, Pal.MINT_DEEP if used else Color(0, 0, 0, 0.12), 16.0, 3.0 if used else 2.0)
		if screen.drag_id == id and screen.drag_from == "tray":
			return
		var parts: Dictionary = screen.garage.parts()
		CarArt.icon(self, parts[id], r.get_center() - Vector2(0, 6), minf(size.x, size.y) * 0.62, float(screen._t), not owned)
		if not owned:
			draw_set_transform(r.get_center() - Vector2(12, 12), 0.0, Vector2(1.0, 1.0))
			KitIcon.paint(self, "lock", Pal.INK_SOFT)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if used:
			var c := Vector2(size.x - 14, 14)
			draw_circle(c, 10.0, Pal.MINT_DEEP)
			draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(5, -4)]), Pal.WHITE, 2.5, true)


func _enter() -> void:
	garage = Progress.garage(Save.data)
	build = garage.build()
	Save.flush()
	App.set_state("HOME")
	Audio.play_music("theme")
	var bg := ColorRect.new()
	bg.color = Pal.CARD
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_stage = Stage.new(self)
	_stage.name = "Stage"
	add_child(_stage)
	var back := UI.icon_button("map", 56.0, "secondary")
	back.name = "CoursesButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: _leave("courses"))
	add_child(back)
	var save := UI.icon_button("heart", 56.0, "secondary")
	save.name = "SaveButton"
	save.pressed.connect(_save_menu)
	add_child(save)
	_assist = UI.icon_button("shield", 56.0, "primary" if garage.assist() else "secondary")
	_assist.name = "AssistButton"
	_assist.pressed.connect(_toggle_assist)
	add_child(_assist)
	_title = UI.label("", 22, Pal.INK, true)
	_title.name = "CourseTitle"
	add_child(_title)
	for i in TABS.size():
		var tb := UI.button("", "secondary", str(TABS[i][2]))
		tb.name = "Tab%sButton" % str(TABS[i][0]).to_pascal_case()
		tb.tooltip_text = str(TABS[i][1])
		var kind := str(TABS[i][0])
		tb.pressed.connect(func() -> void: _set_tab(kind))
		add_child(tb)
		_tabs[kind] = tb
	for i in 6:
		var c := Card.new(self)
		add_child(c)
		_cards.append(c)
	_go = UI.button("GO!", "primary", "play")
	_go.name = "GoButton"
	_go.pressed.connect(_go_drive)
	add_child(_go)
	var album := UI.icon_button("grid", 64.0, "secondary")
	album.name = "AlbumButton"
	album.pressed.connect(func() -> void: _leave("album"))
	add_child(album)
	_ghost = Ghost.new(self)
	_ghost.name = "Ghost"
	add_child(_ghost)
	_coach = Coach.new()
	_coach.max_width = 240.0
	_coach.font_size = 20.0
	_coach.bubble_color = Pal.WHITE
	_coach.text_color = Pal.INK
	add_child(_coach)
	resized.connect(_layout)
	_set_tab("wheel")
	_layout()


func _layout() -> void:
	var body: Dictionary = garage.parts().get(build.body(), {"size": [92, 40], "sockets": {}})
	lay = TableLayout.table(size, App.safe_margins(), Vector2(float(body["size"][0]), float(body["size"][1])), body["sockets"])
	_place(get_node("CoursesButton"), lay["back"])
	_place(get_node("SaveButton"), lay["save"])
	_place(_assist, lay["assist"])
	_place(_title, lay["title"])
	_place(_stage, lay["stage"])
	_place(_go, lay["go"])
	_place(get_node("AlbumButton"), lay["clear"])
	for i in TABS.size():
		_place(_tabs[str(TABS[i][0])], (lay["tabs"] as Array)[i])
	for i in _cards.size():
		_place(_cards[i], (lay["cards"] as Array)[i])
	_refresh()


func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size
	c.custom_minimum_size = r.size


func _set_tab(kind: String) -> void:
	tab = kind
	var ids: Array = garage.part_list().filter(func(p: Dictionary) -> bool: return str(p["kind"]) == kind).map(func(p: Dictionary) -> String: return str(p["id"]))
	for i in _cards.size():
		var c: Card = _cards[i]
		c.id = str(ids[i]) if i < ids.size() else ""
		c.name = "Card%sButton" % c.id.to_pascal_case() if c.id != "" else "EmptyCard%d" % i
		c.visible = c.id != ""
		c.queue_redraw()
	for k in _tabs:
		(_tabs[k] as KitButton).set_kind("primary" if k == kind else "secondary")
	_refresh()


func _refresh() -> void:
	var tr := garage.track(garage.course())
	_title.text = "%s  %s" % [str(tr.get("name", "")), "★".repeat(garage.stars(garage.course()))]
	_go.disabled = not build.complete()
	for c in _cards:
		(c as Control).queue_redraw()
	_stage.queue_redraw()
	_update_coach()


func _update_coach() -> void:
	if _coach == null or lay.is_empty():
		return
	if not bool(Save.data["tutorial_complete"]) and build.complete() and drag_id == "":
		_coach.gap = 30.0
		_coach.show_hint("Tap GO to test your car!", (lay["go"] as Rect2).get_center() - Vector2(0, 30), "tap", "above")
	else:
		_coach.hide_hint()


# ---- dragging ----------------------------------------------------------------------------------------------

func drag_begin(id: String, from: String, at: Vector2) -> void:
	if _leaving:
		return
	drag_id = id
	drag_from = from
	drag_pos = at
	drag_start = at
	flyback = {}
	Audio.play("tap", -6.0)
	_refresh()


func drag_move(at: Vector2) -> void:
	if drag_id != "":
		drag_pos = at


## A press on the car: picks up the part in that snap circle (to move it, or drag it off).
func stage_down(at: Vector2) -> void:
	var sk := _socket_at(at, "")
	if sk != "" and build.part_at(sk) != "":
		drag_begin(build.part_at(sk), sk, at)


func drag_end(at: Vector2) -> void:
	if drag_id == "":
		return
	var id := drag_id
	var from := drag_from
	drag_id = ""
	drag_from = ""
	if at.distance_to(drag_start) < 14.0:
		# a tap: the part goes where it fits (from the tray), or stays (on the car)
		if from == "tray":
			_tap_place(id)
		_refresh()
		return
	var kind := build.kind(id)
	var target := "body" if kind == "body" and (lay["stage"] as Rect2).has_point(at) else _socket_at(at, kind)
	if target != "":
		var r := build.place(id, target)
		if r == "ok":
			_placed(id, target)
		else:
			_snap_back(id, at, r)
	elif from != "tray" and not (lay["stage"] as Rect2).has_point(at):
		# dragged off the car, onto the tray: taken off
		build.remove(from)
		Audio.play("back", -4.0)
		Save.flush()
	else:
		var wrong := _socket_at(at, "")
		if wrong != "":
			wiggle[wrong] = 0.5
		_snap_back(id, at, "wrong_kind" if wrong != "" else "nowhere")
	_after()


## A tap on a sticker: bodies go on the car; a wheel fills an empty wheel circle (or the front);
## a booster or topper takes its circle.
func _tap_place(id: String) -> void:
	var kind := build.kind(id)
	var target := ""
	match kind:
		"body":
			target = "body"
		"wheel":
			if build.socket_of(id) != "":
				return
			target = "front" if build.part_at("front") == "" else ("back" if build.part_at("back") == "" else "front")
		"booster":
			target = "booster"
		"topper":
			target = "topper"
	var r := build.place(id, target)
	if r == "ok":
		_placed(id, target)
	else:
		_snap_back(id, _card_center(id), r)
	_after()


func _placed(id: String, socket: String) -> void:
	Audio.play("pop")
	App.haptic(12)
	if socket == "body":
		_layout()
	Save.flush()


func _snap_back(id: String, from: Vector2, why: String) -> void:
	Audio.play("boing", -4.0)
	flyback = {"id": id, "from": from, "to": _card_center(id), "t": 0.0}
	if why == "locked":
		App.toast("Finish a course to win this sticker!")


func _after() -> void:
	build.events.clear()
	_refresh()


func _card_center(id: String) -> Vector2:
	for c in _cards:
		if (c as Card).id == id and (c as Control).visible:
			return (c as Control).get_global_rect().get_center()
	return (lay["tray"] as Rect2).get_center()


## The snap circle under a point (grown a little for small fingers), of a kind ("" = any).
func _socket_at(at: Vector2, kind: String) -> String:
	var best := ""
	var bd := INF
	var socks: Dictionary = lay.get("sockets", {})
	for sk in socks:
		if kind != "" and build.accepts.get(sk, "") != kind:
			continue
		var r: Rect2 = (socks[sk] as Rect2).grow(14.0)
		if r.has_point(at):
			var d := at.distance_to(r.get_center())
			if d < bd:
				bd = d
				best = sk
	return best


# ---- buttons -----------------------------------------------------------------------------------------------

func _toggle_assist() -> void:
	garage.set_assist(not garage.assist())
	_assist.set_kind("primary" if garage.assist() else "secondary")
	App.toast("Assist drive: on" if garage.assist() else "Assist drive: off")
	Save.flush()


func _save_menu() -> void:
	if not build.complete():
		App.toast("Add a body and two wheels first!")
		return
	var m := KitModal.new("Keep this car", true, 380.0)
	m.name = "SaveModal"
	var row := GridContainer.new()
	row.columns = 5
	row.add_theme_constant_override("h_separation", 8)
	for i in Garage.FAVOURITES:
		var b := UI.button(str(i + 1), "secondary" if garage.favourite(i).is_empty() else "primary", "heart")
		b.name = "Slot%dButton" % (i + 1)
		b.custom_minimum_size = Vector2(64, 64)
		var slot := i
		b.pressed.connect(func() -> void:
			garage.save_favourite(slot)
			Save.flush()
			Audio.play("chime")
			m.close("saved"))
		row.add_child(b)
	m.add(row)
	m.add_button("Cancel", "ghost", "cancel", Callable(), "close")
	App.push_modal(m)


func _go_drive() -> void:
	if not build.complete():
		return
	_leave("drive")


func _leave(screen: String) -> void:
	if _leaving:
		return
	_leaving = true
	Save.flush()
	App.go(screen, {})


func on_back() -> bool:
	_leave("courses")
	return true


func _process(delta: float) -> void:
	_t += delta
	if not flyback.is_empty():
		flyback["t"] = float(flyback["t"]) + delta / 0.25
		if float(flyback["t"]) >= 1.0:
			flyback = {}
	for k in wiggle.keys():
		wiggle[k] = float(wiggle[k]) - delta
		if float(wiggle[k]) <= 0.0:
			wiggle.erase(k)
	_stage.queue_redraw()
	_ghost.queue_redraw()


# ---- drawing -----------------------------------------------------------------------------------------------

func draw_stage(ci: Control) -> void:
	if lay.is_empty():
		return
	var origin := ci.get_global_rect().position
	var r := Rect2(Vector2.ZERO, ci.size)
	# the cardboard table
	Draw.rounded_rect(ci, r, Pal.CARDBOARD, 22.0)
	Draw.rounded_rect(ci, r.grow(-8.0), Draw.lighten(Pal.CARDBOARD, 0.18), 18.0)
	var parts := garage.parts()
	var show := build.copy()
	if drag_id != "" and drag_from != "tray" and drag_from != "body":
		show[drag_from] = ""
	var center: Vector2 = (lay["car_center"] as Vector2) - origin
	var sc := float(lay["car_scale"])
	CarArt.car(ci, parts, show, center, 0.0, sc, _t)
	# snap circles: dashed when empty, a soft ring when full; the ones that fit the dragged part glow
	var dk := build.kind(drag_id) if drag_id != "" else ""
	for sk in lay["sockets"]:
		var sr: Rect2 = (lay["sockets"][sk] as Rect2)
		var c := sr.get_center() - origin
		var rad := sr.size.x * 0.5
		if wiggle.has(sk):
			c.x += sin(_t * 50.0) * 5.0
		var fits: bool = dk != "" and build.accepts.get(sk, "") == dk
		var empty: bool = show.get(sk, "") == ""
		if fits:
			Draw.glow(ci, c, rad * 1.25, Draw.alpha(Pal.YELLOW, 0.5 + 0.2 * sin(_t * 8.0)), 18)
		if empty:
			for k in 16:
				var a := k * TAU / 16.0 + _t * 0.6
				Draw.arc(ci, c, rad * 0.8, a, a + TAU / 32.0, Pal.INK_SOFT, 3.0)
			_socket_hint(ci, sk, c, rad)
		elif fits:
			Draw.ring(ci, c, rad * 0.85, Pal.YELLOW_DEEP, 3.0, 28)
	if build.missing() != "" and drag_id == "":
		var miss := build.missing()
		if miss != "body" and (lay["sockets"] as Dictionary).has(miss):
			var mr: Rect2 = lay["sockets"][miss]
			Draw.ring(ci, mr.get_center() - origin, mr.size.x * (0.45 + 0.05 * sin(_t * 6.0)), Pal.CORAL_DEEP, 4.0, 28)


## A faint picture of what goes in an empty circle: a wheel, a booster, a topper.
func _socket_hint(ci: Control, sk: String, c: Vector2, rad: float) -> void:
	var col := Draw.alpha(Pal.INK_SOFT, 0.45)
	match build.accepts.get(sk, ""):
		"wheel":
			Draw.ring(ci, c, rad * 0.4, col, 3.0, 20)
			ci.draw_circle(c, rad * 0.1, col)
		"booster":
			ci.draw_line(c + Vector2(0, rad * 0.3), c - Vector2(0, rad * 0.3), col, 3.0)
			ci.draw_colored_polygon(PackedVector2Array([c - Vector2(0, rad * 0.4), c + Vector2(-rad * 0.2, -rad * 0.12), c + Vector2(rad * 0.2, -rad * 0.12)]), col)
		"topper":
			Draw.star(ci, c, rad * 0.32, col)


func draw_ghost(ci: Control) -> void:
	var id := drag_id
	var at := drag_pos
	if id == "" and not flyback.is_empty():
		id = str(flyback["id"])
		at = (flyback["from"] as Vector2).lerp(flyback["to"], clampf(float(flyback["t"]), 0.0, 1.0))
	if id == "":
		return
	var parts := garage.parts()
	var size := 80.0 * clampf(float(lay.get("car_scale", 1.5)) / 1.6, 0.8, 1.4)
	CarArt.icon(ci, parts[id], at + Vector2(0, -20), size, _t)
	if drag_id != "" and UI.font_bold != null:
		var lbl := str(parts[id]["name"])
		var tw := UI.font_bold.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var br := Rect2(at.x - tw * 0.5 - 10, at.y - size - 34, tw + 20, 30)
		Draw.rounded_rect(ci, br, Pal.BLUE_DEEP, 12.0)
		Draw.text(ci, UI.font_bold, br.get_center() + Vector2(0, 1), lbl, 18, Pal.WHITE)
