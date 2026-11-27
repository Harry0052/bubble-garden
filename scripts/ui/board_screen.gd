extends Screen
## The bubble board. The plant being fed sits at the top with its petals; the
## colour drops waiting are counted underneath; the board fills the rest. Tap
## a group of three or more same-coloured bubbles: they pop (PopAnimation),
## their drops float up into the plant, and each petal meter that fills grows
## its petal at once - saved straight away (T05). A smaller group just
## wiggles, using nothing. No timers, no moves to count, no losing (T06). The
## soft background motion stops when paused, in the background, or with
## reduce motion on (T04).

var book: GardenBook
var bd: BubbleBoard
var ambient := Ambient.new()
var _t: float = 0.0
var _idle: float = 0.0
var _leaving: bool = false
var popping: Array = []          # [{"p": Vector2 (cell), "color": id, "t": 0..1}]
var flying: Array = []           # [{"from": Vector2, "color": id, "t": 0..1}]
var wiggle: Dictionary = {}      # cell -> seconds
var fall: Dictionary = {}        # cell -> rows still to fall (eases to 0)
var grow_t: float = 0.0          # the plant's little "grew a petal" bounce
var hint: Array = []             # a group to glow gently after a while
var _board: BoardView
var _head: Head
var _wallet: HBoxContainer
var _wallet_labels: Dictionary = {}
var _name: Label


## The bubbles; takes the taps.
class BoardView extends Control:
	var screen: Variant
	var cell: float = 48.0
	var origin: Vector2 = Vector2.ZERO

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_STOP

	func fit() -> void:
		var b: BubbleBoard = screen.bd
		cell = minf(size.x / b.cols, size.y / b.rows)
		origin = (size - Vector2(b.cols, b.rows) * cell) * 0.5

	func center(c: Vector2i) -> Vector2:
		return origin + (Vector2(c) + Vector2(0.5, 0.5)) * cell

	func cell_at(p: Vector2) -> Vector2i:
		var q := (p - origin) / cell
		return Vector2i(floori(q.x), floori(q.y))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			screen.tap_cell(cell_at((event as InputEventMouseButton).position))
			accept_event()

	func _draw() -> void:
		screen.draw_board(self)


## The plant being fed, big, with its petals.
class Head extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		screen.draw_head(self)


func _enter() -> void:
	book = Progress.book(Save.data)
	if book.active().is_empty():
		# nothing to feed (the plant has just bloomed, say): back to the garden as soon as the screen
		# has settled - a request made during the transition into this screen would be ignored
		_redirect = true
		_leaving = true
		return
	bd = book.board_for_active()
	Save.flush()
	App.set_state("TUTORIAL" if not bool(Save.data["tutorial_complete"]) else "PLAYING")
	Audio.play_music("theme")
	var g := int(book.active()["garden"])
	var gd := book.garden(g)
	var bg := ColorRect.new()
	bg.color = Color(str(gd["sky"]))
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var safe := UI.safe_area(12.0, 640.0)
	add_child(safe)
	var col := UI.vbox(8)
	safe.add_child(col)
	var top := UI.hbox(10)
	col.add_child(top)
	var back := UI.icon_button("home", 60.0, "secondary")
	back.name = "BackButton"
	back.sound = "back"
	back.pressed.connect(leave_to_garden)
	top.add_child(back)
	_name = UI.label("", 22, Pal.INK, true)
	_name.name = "PlantName"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.fit(_name)
	top.add_child(_name)
	var pause := UI.icon_button("pause", 60.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: App.pause())
	top.add_child(pause)
	_head = Head.new(self)
	_head.name = "Plant"
	_head.custom_minimum_size = Vector2(0, 196)
	col.add_child(_head)
	var wallet_card := UI.card(8.0, Pal.WHITE, false)
	wallet_card.name = "Wallet"
	col.add_child(wallet_card)
	_wallet = HBoxContainer.new()
	_wallet.alignment = BoxContainer.ALIGNMENT_CENTER
	_wallet.add_theme_constant_override("separation", 14)
	wallet_card.add_child(_wallet)
	for cid in gd["colors"]:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		var icon := DropIcon.new(book.color(str(cid)))
		item.add_child(icon)
		var l := UI.label("0", 20, Pal.INK, true)
		l.name = "Wallet%s" % str(cid).to_pascal_case()
		item.add_child(l)
		_wallet_labels[str(cid)] = l
		_wallet.add_child(item)
	_board = BoardView.new(self)
	_board.name = "Board"
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_board)
	_board.resized.connect(_board.fit)
	_refresh()


class DropIcon extends Control:
	var c: Dictionary

	func _init(p_c: Dictionary) -> void:
		c = p_c
		custom_minimum_size = Vector2(26, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		GardenArt.drop(self, c, size * 0.5 + Vector2(0, 2), 9.0)


func _refresh() -> void:
	if book == null or bd == null:
		return
	var pl := book.active_plot()
	if not pl.is_empty():
		var f := book.flower(str(pl["flower"]))
		_name.text = "%s  %d of %d petals" % [str(f["name"]), book.petals_grown(pl), (f["petals"] as Array).size()]
	for cid in _wallet_labels:
		(_wallet_labels[cid] as Label).text = str(int(book.s["wallet"].get(cid, 0)))


# ---- tapping -----------------------------------------------------------------------------------------------

func tap_cell(c: Vector2i) -> void:
	if _leaving or App.is_paused() or bd.at(c.x, c.y) < 0:
		return
	_idle = 0.0
	hint = []
	var r := bd.pop(c.x, c.y)
	if not bool(r["ok"]):
		# too small: a gentle wiggle, nothing used up
		for p in r["cells"]:
			wiggle[p] = 0.45
		Audio.play("boop", -8.0)
		bd.events.clear()
		return
	var color_id := str(r["color"])
	for p in r["cells"]:
		popping.append({"p": p, "color": color_id, "t": 0.0})
		flying.append({"from": _board.get_global_rect().position + _board.center(p), "color": color_id, "t": -randf_range(0.0, 0.15)})
	for p in r["fell"]:
		fall[p] = float(r["fell"][p])
	Audio.play("pop", -2.0, 1.0 + 0.04 * mini(int(r["size"]), 8))
	App.haptic(10)
	book.feed(color_id, int(r["size"]))
	book.count_daily(Progress.today(), color_id, int(r["size"]))
	for e in bd.events:
		if str(e["type"]) == "reshuffled":
			App.toast("Shuffled!")
			Audio.play("swish", -6.0)
	bd.events.clear()
	_after_feed()


## Petals, blooms, gardens and stamps: shown, heard, and saved at once (T05).
func _after_feed() -> void:
	var bloom := {}
	for e in book.events:
		match str(e["type"]):
			"petal":
				grow_t = 1.0 if not App.reduced_motion() else 0.0
				Audio.play("chime", -4.0, 1.0 + 0.05 * int(e["petal"]))
			"bloom":
				bloom = e
			"garden_open":
				App.toast("A new garden is open!")
			"stamp":
				App.toast("A stamp for today's picture!")
				Audio.play("chime", -2.0)
	book.events.clear()
	Save.flush()
	_refresh()
	if not bloom.is_empty():
		_bloomed(bloom)


func _bloomed(e: Dictionary) -> void:
	_leaving = true
	if App.state == "TUTORIAL":
		Save.data["tutorial_complete"] = true
	Save.flush()
	App.set_state("RESULTS")
	Audio.play("bloom")
	await get_tree().create_timer(0.1 if App.reduced_motion() else 0.9).timeout
	if not is_inside_tree():
		return
	var f := book.flower(str(e["flower"]))
	var m := KitModal.new("A new flower!" if bool(e["new"]) else "It bloomed!", false, 380.0)
	m.name = "BloomModal"
	var pic := BloomPic.new(book, str(e["flower"]))
	pic.name = "BloomPicture"
	m.add(pic)
	m.add(UI.label(str(f["name"]), 24, Pal.INK, true))
	m.add_button("Back to the garden", "primary", "garden", Callable(), "home")
	m.add_button("Album", "secondary", "album", Callable(), "star")
	App.push_modal(m)
	var choice: String = await m.closed
	App.go("album" if choice == "album" else "garden", {})


class BloomPic extends Control:
	var book: GardenBook
	var fid: String
	var _t: float = 0.0

	func _init(p_book: GardenBook, p_fid: String) -> void:
		book = p_book
		fid = p_fid
		custom_minimum_size = Vector2(200, 190)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var f := book.flower(fid)
		var pl := {"flower": fid, "fills": [], "bloomed": true}
		for i in (f["petals"] as Array).size():
			(pl["fills"] as Array).append(book.need())
		draw_circle(Vector2(size.x * 0.5, size.y * 0.5), size.y * 0.48, Color("EAF6E6"))
		GardenArt.plant(self, book, pl, Vector2(size.x * 0.5, size.y - 10), size.y * 0.82, _t, App.reduced_motion())


func leave_to_garden() -> void:
	if _leaving:
		return
	_leaving = true
	Save.flush()
	App.go("garden", {})


func on_back() -> bool:
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		ambient.stop()
		if Save != null and book != null:
			Save.flush()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		ambient.start()


# ---- every frame -------------------------------------------------------------------------------------------

var _redirect: bool = false


func _process(delta: float) -> void:
	if _redirect:
		if not App.transitioning:
			_redirect = false
			App.go("garden", {})
		return
	if bd == null:
		return
	_t += delta
	ambient.tick(delta, App.is_paused(), App.reduced_motion())
	var speed := 1.0 if not App.reduced_motion() else 4.0
	for p in popping:
		p["t"] = float(p["t"]) + delta * 4.0 * speed
	popping = popping.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 1.0)
	for d in flying:
		d["t"] = float(d["t"]) + delta * 1.8 * speed
	flying = flying.filter(func(d: Dictionary) -> bool: return float(d["t"]) < 1.0)
	for k in fall.keys():
		fall[k] = maxf(0.0, float(fall[k]) - delta * 9.0 * speed)
		if float(fall[k]) <= 0.0:
			fall.erase(k)
	for k in wiggle.keys():
		wiggle[k] = float(wiggle[k]) - delta
		if float(wiggle[k]) <= 0.0:
			wiggle.erase(k)
	grow_t = maxf(0.0, grow_t - delta * 2.5)
	if not _leaving:
		_idle += delta
		if _idle > float(GameData.db()["tuning"]["hint_after"]) and hint.is_empty():
			hint = bd.a_move()
	_board.queue_redraw()
	_head.queue_redraw()


# ---- drawing -----------------------------------------------------------------------------------------------

func draw_board(ci: BoardView) -> void:
	if bd == null:
		return
	var r := Rect2(ci.origin - Vector2(6, 6), Vector2(bd.cols, bd.rows) * ci.cell + Vector2(12, 12))
	Draw.rounded_rect(ci, r, Color(1, 1, 1, 0.55), 22.0)
	var at := ambient.t
	for y in bd.rows:
		for x in bd.cols:
			var c := Vector2i(x, y)
			var v := bd.at(x, y)
			if v < 0:
				continue
			var p := ci.center(c)
			if fall.has(c):
				p.y -= float(fall[c]) * ci.cell
			if wiggle.has(c):
				p.x += sin(_t * 40.0) * 4.0 * float(wiggle[c])
			p.y += sin(at * 1.4 + x * 0.7 + y * 0.5) * 1.5
			var rad := ci.cell * 0.44
			if hint.has(c):
				rad *= 1.0 + 0.06 * (0.5 + 0.5 * sin(_t * 3.0))
				Draw.glow(ci, p, ci.cell * 0.6, Color(1, 1, 1, 0.5), 14)
			GardenArt.bubble(ci, book.color(bd.color_id(v)), p, rad)
	# popping bubbles grow soft and fade (no flash)
	for pp in popping:
		var k := float(pp["t"])
		GardenArt.bubble(ci, book.color(str(pp["color"])), ci.center(pp["p"]), ci.cell * 0.44 * (1.0 + 0.3 * k), 1.0 - k)


func draw_head(ci: Head) -> void:
	if book == null:
		return
	var pl := book.active_plot()
	var gd := book.garden(int(book.active().get("garden", 1)))
	var r := Rect2(Vector2.ZERO, ci.size)
	Draw.rounded_rect(ci, r, Color(str(gd["ground"])).lerp(Color.WHITE, 0.55), 22.0)
	# drifting motes in the background (they stop with the ambient clock)
	for k in 6:
		var x := fposmod(k * 67.0 + ambient.t * 9.0, ci.size.x)
		var y := 20.0 + fposmod(k * 41.0 + sin(ambient.t + k) * 6.0, ci.size.y - 40.0)
		ci.draw_circle(Vector2(x, y), 3.0, Color(1, 1, 1, 0.6))
	var base := Vector2(ci.size.x * 0.5, ci.size.y - 14)
	Draw.ellipse(ci, base + Vector2(0, 2), Vector2(70, 12), Pal.SOIL, 24)
	if pl.is_empty():
		return
	var scale := 1.0 + 0.08 * grow_t
	GardenArt.plant(ci, book, pl, base, (ci.size.y - 20.0) * scale, ambient.t, App.reduced_motion())
	# drops flying up into the plant
	var target := ci.get_global_rect().position + Vector2(ci.size.x * 0.5, ci.size.y * 0.35)
	for d in flying:
		var k := clampf(float(d["t"]), 0.0, 1.0)
		if k <= 0.0:
			continue
		var from: Vector2 = d["from"]
		var p := from.lerp(target, k * k) + Vector2(0, -sin(k * PI) * 40.0) - ci.get_global_rect().position
		GardenArt.drop(ci, book.color(str(d["color"])), p, 8.0, 1.0 - k * 0.3)
