extends Screen
## Home: soft bubbles drifting up past a flower, one big PLAY button to the
## garden, and the album. The settings button asks a grown-up first.

var ambient := Ambient.new()


class Hello extends Control:
	var screen: Variant
	var book: GardenBook

	func _init(p: Variant, b: GardenBook) -> void:
		screen = p
		book = b
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var at: float = screen.ambient.t
		var cols := book.colors()
		for k in 9:
			var c: Dictionary = cols[k % 3]
			var p := Vector2(size.x * (0.1 + 0.1 * k), size.y - fposmod(k * 53.0 + at * 22.0, size.y + 60.0) + 30.0)
			GardenArt.bubble(self, c, p, 16.0 + (k % 3) * 6.0, 0.85)
		var fid := "candy" if not book.discovered("tulip") else str(book.s["album"][book.s["album"].size() - 1])
		var f := book.flower(fid)
		var pl := {"flower": fid, "fills": [], "bloomed": true}
		for i in (f["petals"] as Array).size():
			(pl["fills"] as Array).append(book.need())
		Draw.ellipse(self, Vector2(size.x * 0.5, size.y * 0.9), Vector2(90, 16), Pal.SOIL, 24)
		GardenArt.plant(self, book, pl, Vector2(size.x * 0.5, size.y * 0.9), minf(size.y * 0.8, 260.0), at, App.reduced_motion())


var _hello: Hello


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	var book := Progress.book(Save.data)
	var bg := ColorRect.new()
	bg.color = Pal.PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var safe := UI.safe_area(16.0, 560.0)
	add_child(safe)
	var col := UI.vbox(12)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var badge := UI.badge("%d of %d flowers" % [(book.s["album"] as Array).size(), book.flowers().size()], Pal.WHITE, Pal.INK, 18)
	badge.name = "ProgressBadge"
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(badge)
	top.add_child(UI.spacer(true))
	var settings := UI.icon_button("gear", 56.0, "secondary")
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: Panels.open_settings())
	top.add_child(settings)
	var logo := UI.vbox(0)
	logo.name = "Logo"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)
	logo.add_child(UI.snug(UI.fit(UI.title("BUBBLE", 52.0 / UI.text_scale, Pal.PINK_DEEP)), 0.8))
	logo.add_child(UI.snug(UI.fit(UI.title("GARDEN", 52.0 / UI.text_scale, Pal.GRASS_DEEP)), 0.8))
	_hello = Hello.new(self, book)
	col.add_child(_hello)
	var play := UI.button("PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 84
	play.pressed.connect(func() -> void: App.go("garden", {}))
	col.add_child(play)
	Fx.rise_in(play, 0.05)
	var album := UI.button("Album", "secondary", "star")
	album.name = "AlbumButton"
	album.custom_minimum_size.y = 72
	album.pressed.connect(func() -> void: App.go("album", {}))
	col.add_child(album)


func _process(delta: float) -> void:
	ambient.tick(delta, App.is_paused(), App.reduced_motion())
	if _hello != null:
		_hello.queue_redraw()


func on_back() -> bool:
	return false
