extends Screen
## The album: every sticker part (grey until won), and the scrapbook of five
## favourite machines. Tap a saved machine to put it back on the craft table.


class Tile extends Control:
	var part: Dictionary
	var got: bool

	func _init(p_part: Dictionary, p_got: bool) -> void:
		part = p_part
		got = p_got
		custom_minimum_size = Vector2(80, 80)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Pal.WHITE if got else Color("EEE6D6"), 14.0)
		CarArt.icon(self, part, r.get_center(), minf(size.x, size.y) * 0.66, 0.0, not got)
		if not got:
			draw_set_transform(r.get_center() - Vector2(12, 12), 0.0, Vector2.ONE)
			KitIcon.paint(self, "lock", Pal.INK_SOFT)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class Machine extends BaseButton:
	var build: Dictionary
	var parts: Dictionary
	var n: int
	var _t: float = 0.0

	func _init(p_build: Dictionary, p_parts: Dictionary, p_n: int) -> void:
		build = p_build
		parts = p_parts
		n = p_n
		custom_minimum_size = Vector2(104, 96)
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Pal.CARDBOARD if not build.is_empty() else Color("EEE6D6"), 16.0)
		Draw.rounded_rect(self, r.grow(-5), Draw.lighten(Pal.CARDBOARD, 0.2) if not build.is_empty() else Color("F6F0E4"), 13.0)
		if build.is_empty():
			if UI.font_display != null:
				Draw.text(self, UI.font_display, r.get_center(), str(n), 34, Pal.INK_SOFT)
			return
		var sc := minf(size.x / 170.0, size.y / 110.0)
		CarArt.car(self, parts, build, r.get_center() + Vector2(0, -6), 0.0, sc, 0.0)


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
	var col := UI.vbox(8)
	safe.add_child(col)
	var head := UI.hbox(10)
	col.add_child(head)
	var back := UI.icon_button("home", 56.0, "secondary")
	back.name = "HomeButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: App.go("home", {}))
	head.add_child(back)
	var title := UI.fit(UI.title("Album", 30, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var tbl := UI.icon_button("shirt", 56.0, "secondary")
	tbl.name = "TableButton"
	tbl.pressed.connect(func() -> void: App.go("table", {}))
	head.add_child(tbl)
	var body := UI.vbox(10)
	col.add_child(UI.scroll(body))
	var owned := garage.owned()
	var count := UI.label("Stickers: %d of %d" % [owned.size(), garage.part_list().size()], 21, Pal.INK, true)
	count.name = "StickerCount"
	body.add_child(count)
	var grid := GridContainer.new()
	grid.name = "Stickers"
	# as many columns as fit the safe width (side notches included), leaving room for the scroll bar
	var vp := App.viewport_size()
	var sm := App.safe_margins()
	var avail := vp.x - float(sm.get("left", 0.0)) - float(sm.get("right", 0.0)) - 24.0 - 20.0
	grid.columns = clampi(int((avail + 8.0) / 88.0), 4, 10)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for p in garage.part_list():
		var tile := Tile.new(p, owned.has(str(p["id"])))
		tile.name = "Sticker%s" % str(p["id"]).to_pascal_case()
		grid.add_child(tile)
	body.add_child(grid)
	body.add_child(UI.label("My machines", 21, Pal.INK, true))
	var row := HBoxContainer.new()
	row.name = "Machines"
	row.add_theme_constant_override("separation", 8)
	for i in Garage.FAVOURITES:
		var mb := Machine.new(garage.favourite(i), garage.parts(), i + 1)
		mb.name = "Machine%dButton" % (i + 1)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var slot := i
		mb.pressed.connect(func() -> void: _load(slot))
		row.add_child(mb)
	body.add_child(row)
	var tip := UI.body("Save a car with the heart on the craft table.", 17, Pal.INK_SOFT)
	body.add_child(tip)


func _load(i: int) -> void:
	var garage := Progress.garage(Save.data)
	if not garage.load_favourite(i):
		Audio.play("boing", -6.0)
		App.toast("An empty page - save a car from the craft table!")
		return
	Audio.play("pop")
	Save.flush()
	App.go("table", {})


func on_back() -> bool:
	App.go("home", {})
	return true
