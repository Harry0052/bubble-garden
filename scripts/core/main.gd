extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.
## A children's game: settings sit behind the grown-ups gate, there are no
## links, ads or purchases, no timers and no losing, and every sound can be
## switched off at once.

const HOW_TO_PLAY := "For grown-ups: Bubble Garden is a calm matching game for young children.\n\nPlant a seed by dragging it onto an empty plot in the garden, then tap the little plant to feed it. On the bubble board, tap a group of three or more bubbles of the same colour (each colour also has its own shape: hearts, drops, stars, suns and leaves). They pop into colour drops that fill the flower's petal meters; every full meter grows a petal at once.\n\nA smaller group just wiggles - nothing is used up. If no group of three is left, the bubbles shuffle themselves for free. There are no timers, no lives and no losing.\n\nBloomed flowers go into the album; filling a garden opens the next one. A daily picture (today's colour) adds a stamp to the album - just for fun, never a race.\n\nThe game works offline, shows no ads, has no purchases, no chat, no links and collects nothing. Settings are behind this grown-ups question."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var body: FontFile = load("res://assets/fonts/Nunito-Variable.ttf")
	var display: FontFile = load("res://assets/fonts/Quicksand-Variable.ttf")
	UI.configure(Pal.ui(), UI.weight(body, 700), UI.weight(body, 800), UI.weight(display, 700), 24.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0
	Save.settings_changed.connect(_on_setting)
	apply_mute()
	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"garden": load("res://scenes/garden.tscn"),
			"board": load("res://scenes/board.tscn"),
			"album": load("res://scenes/album.tscn"),
		},
		"first": "home",
		"bg": Pal.PAPER,
		"gate_settings": true,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"extra_toggles": [{"label": "All sound off", "key": "mute_all", "icon": "sound_on"}],
		"version": "Bubble Garden %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Bubble Garden\nGame design, flowers, code, art and sound are original to this project.\n\nFonts: Nunito and Quicksand, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("For grown-ups", HOW_TO_PLAY))


## The pause menu: nothing is ever lost, so there's no "restart" - just play on, settings, or the garden.
static func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 360.0)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Garden", "ghost", func() -> void:
		m.close("garden")
		App.resume()
		if App.current != null and App.current.has_method("leave_to_garden"):
			App.current.call("leave_to_garden")
		else:
			App.go("garden"), "home")
	return m


func _on_setting(key: String) -> void:
	if key == "mute_all":
		apply_mute()


## "All sound off" silences everything at once: music, sounds, every bus.
static func apply_mute() -> void:
	AudioServer.set_bus_mute(0, bool(Save.setting("mute_all", false)))
