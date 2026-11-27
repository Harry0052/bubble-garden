extends Screen
## The picture album: every flower discovered (the rest wait as soft grey
## shapes), the gardens, and the daily picture stamps - with today's colour
## and how many of its bubbles have been popped today. Just for fun: no
## streaks, no scores.


class Card extends Control:
	var book: GardenBook
	var fid: String
	var got: bool

	func _init(b: GardenBook, id: String, p_got: bool) -> void:
		book = b
		fid = id
		got = p_got
		custom_minimum_size = Vector2(150, 160)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Pal.WHITE if got else Pal.MIST, 20.0)
		var f := book.flower(fid)
		var pl := {"flower": fid, "fills": [], "bloomed": true}
		for i in (f["petals"] as Array).size():
			(pl["fills"] as Array).append(book.need())
		GardenArt.plant(self, book, pl, Vector2(size.x * 0.5, size.y - 12), size.y * 0.9, 0.0, true, not got)


class Stamp extends Control:
	var book: GardenBook
	var date: String

	func _init(b: GardenBook, d: String) -> void:
		book = b
		date = d
		custom_minimum_size = Vector2(76, 76)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := book.color(book.daily_color(date))
		var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		Draw.rounded_rect(self, r, Pal.WHITE, 10.0)
		for k in 12:
			draw_circle(r.position + Vector2(r.size.x * k / 11.0, 0), 3.0, Pal.PAPER)
			draw_circle(r.position + Vector2(r.size.x * k / 11.0, r.size.y), 3.0, Pal.PAPER)
		GardenArt.bubble(self, c, r.get_center(), r.size.x * 0.32)


func _enter() -> void:
	App.set_state("HOME")
	var book := Progress.book(Save.data)
	var bg := ColorRect.new()
	bg.color = Pal.PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var safe := UI.safe_area(12.0, 640.0)
	add_child(safe)
	var col := UI.vbox(10)
	safe.add_child(col)
	var head := UI.hbox(10)
	col.add_child(head)
	var back := UI.icon_button("home", 60.0, "secondary")
	back.name = "HomeButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: App.go("home", {}))
	head.add_child(back)
	var title := UI.fit(UI.title("Album", 30, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var garden := UI.icon_button("play", 60.0, "primary")
	garden.name = "GardenButton"
	garden.pressed.connect(func() -> void: App.go("garden", {}))
	head.add_child(garden)
	var body := UI.vbox(10)
	col.add_child(UI.scroll(body))
	var count := UI.label("%d of %d flowers" % [(book.s["album"] as Array).size(), book.flowers().size()], 22, Pal.INK, true)
	count.name = "FlowerCount"
	body.add_child(count)
	var grid := GridContainer.new()
	grid.name = "Flowers"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for f in book.flowers():
		var box := UI.vbox(2)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var got := book.discovered(str(f["id"]))
		var card := Card.new(book, str(f["id"]), got)
		card.name = "Flower%s" % str(f["id"]).to_pascal_case()
		box.add_child(card)
		box.add_child(UI.label(str(f["name"]) if got else "? ? ?", 18, Pal.INK if got else Pal.INK_SOFT, true))
		grid.add_child(box)
	body.add_child(grid)
	body.add_child(UI.label("Daily pictures", 22, Pal.INK, true))
	var today := Progress.today()
	var tc := book.color(book.daily_color(today))
	var info := UI.body("Today's colour: %s. Popped today: %d of %d." % [str(tc["name"]), mini(book.daily_progress(today), book.daily_target()), book.daily_target()], 18, Pal.INK)
	info.name = "DailyInfo"
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(info)
	var stamps := GridContainer.new()
	stamps.name = "Stamps"
	stamps.columns = 5
	for d in book.s["stamps"]:
		stamps.add_child(Stamp.new(book, str(d)))
	body.add_child(stamps)
	if (book.s["stamps"] as Array).is_empty():
		body.add_child(UI.body("Pop today's colour to win a stamp!", 18, Pal.INK_SOFT))


func on_back() -> bool:
	App.go("home", {})
	return true
