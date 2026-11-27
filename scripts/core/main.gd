extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.
## A children's game: settings sit behind the grown-ups gate, there are no
## links, ads or purchases, and every sound can be switched off at once.

const HOW_TO_PLAY := "For grown-ups: Sticker Wheels is a calm building game for children.\n\nOn the craft table, drag sticker parts onto the car: a body, two wheels, a booster and a fun topper. Each part snaps into its own circle; a part in the wrong place pops back to the tray. Tap GO to test the car on a short toy course.\n\nDuring the drive, tap the big booster button once: the spring jumps, the rocket zooms and the balloon floats. If the car tips over, gets stuck or runs out of fuel, Retry is instant and keeps the car - or go back and swap a part.\n\nFinishing a course wins new stickers and opens the next. Stars: finishing, fuel to spare, and few tries. Up to five favourite machines can be kept in the scrapbook. Assist drive (the shield on the craft table) keeps wobbly cars upright.\n\nThe game works offline, shows no ads, has no purchases, no chat, no links and collects nothing. Settings are behind this grown-ups question."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var body: FontFile = load("res://assets/fonts/Nunito-Variable.ttf")
	var display: FontFile = load("res://assets/fonts/Fredoka-Variable.ttf")
	UI.configure(Pal.ui(), UI.weight(body, 700), UI.weight(body, 800), UI.weight(display, 600), 22.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0
	Save.settings_changed.connect(_on_setting)
	apply_mute()
	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"courses": load("res://scenes/courses.tscn"),
			"table": load("res://scenes/table.tscn"),
			"drive": load("res://scenes/drive.tscn"),
			"album": load("res://scenes/album.tscn"),
		},
		"first": "home",
		"bg": Pal.CARD,
		"gate_settings": true,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"extra_toggles": [{"label": "All sound off", "key": "mute_all", "icon": "sound_on"}],
		"version": "Sticker Wheels %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Sticker Wheels\nGame design, courses, code, art and sound are original to this project.\n\nFonts: Nunito and Fredoka, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("For grown-ups", HOW_TO_PLAY))


## The pause menu: play on, try again at once, settings (behind the gate), back to the craft table.
static func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 360.0)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	m.add_action("Try again", "secondary", func() -> void:
		m.close("restart")
		App.resume()
		if App.current != null and App.current.has_method("restart"):
			App.current.call("restart"), "retry")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Craft table", "ghost", func() -> void:
		m.close("table")
		App.resume()
		if App.current != null and App.current.has_method("leave_to_table"):
			App.current.call("leave_to_table")
		else:
			App.go("table"), "shirt")
	return m


func _on_setting(key: String) -> void:
	if key == "mute_all":
		apply_mute()


## "All sound off" silences everything at once: music, sounds, every bus.
static func apply_mute() -> void:
	AudioServer.set_bus_mute(0, bool(Save.setting("mute_all", false)))
