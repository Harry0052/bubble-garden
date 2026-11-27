extends Screen
## The garden: four plots on a little lawn. Drag a seed packet from the tray
## onto an empty plot to plant it (or tap a packet, and it goes in the first
## empty plot). Tap a growing plant to feed it on the bubble board. A bloomed
## flower stays until you choose to plant something new there. When every
## plot has bloomed, the next garden opens. Butterflies drift by - and stop
## when paused or with reduce motion on (T04).

var book: GardenBook
var g: int = 1
var ambient := Ambient.new()
var drag_id: String = ""
var drag_pos: Vector2
var _t: float = 0.0
var _lawn: Lawn
var _ghost: Ghost
var _plots: Array = []
var _leaving: bool = false
var _coach: Coach


class Lawn extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		screen.draw_lawn(self)


class Ghost extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if str(screen.drag_id) == "":
			return
		var f: Dictionary = screen.book.flower(str(screen.drag_id))
		GardenArt.packet(self, screen.book, f, Rect2(screen.drag_pos - Vector2(36, 70), Vector2(72, 90)), 0.0)


## A plot: tap it to feed its plant (or to plant afresh once it has bloomed).
class Plot extends BaseButton:
	var screen: Variant
	var index: int

	func _init(p: Variant, i: int) -> void:
		screen = p
		index = i
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		screen.draw_plot(self, index)


## A seed packet: drag it to a plot, or tap it.
class Packet extends Control:
	var screen: Variant
	var fid: String
	var _held: bool = false
	var _start: Vector2

	func _init(p: Variant, id: String) -> void:
		screen = p
		fid = id
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(76, 96)

	func _gui_input(event: InputEvent) -> void:
		var at := Vector2.ZERO
		if event is InputEventMouse:
			at = get_global_rect().position + (event as InputEventMouse).position
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if (event as InputEventMouseButton).pressed:
				_held = true
				_start = at
				screen.drag_begin(fid, at)
			elif _held:
				_held = false
				screen.drag_end(at, at.distance_to(_start) < 14.0)
			accept_event()
		elif event is InputEventMouseMotion and _held:
			screen.drag_move(at)
			accept_event()

	func _draw() -> void:
		GardenArt.packet(self, screen.book, screen.book.flower(fid), Rect2(Vector2(2, 2), size - Vector2(4, 4)), 0.0)


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	book = Progress.book(Save.data)
	var a := book.active()
	g = int(screen_args.get("garden", a.get("garden", _last_open())))
	if not book.garden_open(g):
		g = 1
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
	var top := UI.hbox(8)
	col.add_child(top)
	var home := UI.icon_button("home", 60.0, "secondary")
	home.name = "HomeButton"
	home.sound = "back"
	home.pressed.connect(func() -> void: App.go("home", {}))
	top.add_child(home)
	var title := UI.label(str(gd["name"]), 24, Pal.INK, true)
	title.name = "GardenName"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.fit(title)
	top.add_child(title)
	var album := UI.icon_button("star", 60.0, "secondary")
	album.name = "AlbumButton"
	album.pressed.connect(func() -> void: App.go("album", {}))
	top.add_child(album)
	var tabs := UI.hbox(8)
	col.add_child(tabs)
	for gd2 in book.gardens():
		var n := int(gd2["id"])
		var open := book.garden_open(n)
		var b := UI.button(str(n), "primary" if n == g else "secondary", "home" if open else "lock")
		b.name = "Garden%dButton" % n
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 56
		b.disabled = not open
		b.pressed.connect(func() -> void: App.go("garden", {"garden": n}, true))
		tabs.add_child(b)
	var lawn_box := Control.new()
	lawn_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(lawn_box)
	_lawn = Lawn.new(self)
	_lawn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lawn_box.add_child(_lawn)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid.offset_left = 10
	grid.offset_right = -10
	grid.offset_top = 10
	grid.offset_bottom = -10
	lawn_box.add_child(grid)
	for i in book.plots(g).size():
		var p := Plot.new(self, i)
		p.name = "Plot%dButton" % (i + 1)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		p.pressed.connect(func() -> void: _tap_plot(i))
		grid.add_child(p)
		_plots.append(p)
	var tray_card := UI.card(8.0, Color(1, 1, 1, 0.85), false)
	tray_card.name = "SeedTray"
	col.add_child(tray_card)
	var tray := HBoxContainer.new()
	tray.add_theme_constant_override("separation", 8)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = 104
	sc.add_child(tray)
	tray_card.add_child(sc)
	for f in book.seeds_for(g):
		var pk := Packet.new(self, str(f["id"]))
		pk.name = "Seed%sButton" % str(f["id"]).to_pascal_case()
		tray.add_child(pk)
	_ghost = Ghost.new(self)
	add_child(_ghost)
	_coach = Coach.new()
	_coach.max_width = 250.0
	_coach.font_size = 20.0
	_coach.bubble_color = Pal.WHITE
	_coach.text_color = Pal.INK
	add_child(_coach)
	_update_coach.call_deferred()


func _last_open() -> int:
	var last := 1
	for gd in book.gardens():
		if book.garden_open(int(gd["id"])):
			last = int(gd["id"])
	return last


func _update_coach() -> void:
	if _coach == null or not is_inside_tree():
		return
	var empty := _first_empty()
	var growing := -1
	for i in book.plots(g).size():
		var pl := book.plot(g, i)
		if str(pl["flower"]) != "" and not bool(pl["bloomed"]):
			growing = i
	if not bool(Save.data["tutorial_complete"]) and growing < 0 and empty >= 0 and drag_id == "":
		var first: Control = find_child("Seed%sButton" % str(book.seeds_for(g)[0]["id"]).to_pascal_case(), true, false)
		if first != null:
			_coach.gap = 30.0
			_coach.path_to = (_plots[empty] as Control).get_global_rect().get_center()
			_coach.show_hint("Drag a seed onto the soil!", first.get_global_rect().get_center(), "path", "above")
			return
	if not bool(Save.data["tutorial_complete"]) and growing >= 0:
		_coach.gap = 20.0
		_coach.show_hint("Tap your plant to help it grow!", (_plots[growing] as Control).get_global_rect().get_center(), "tap", "above")
		return
	_coach.hide_hint()


func _first_empty() -> int:
	for i in book.plots(g).size():
		if str(book.plot(g, i)["flower"]) == "":
			return i
	return -1


# ---- seeds -------------------------------------------------------------------------------------------------

func drag_begin(fid: String, at: Vector2) -> void:
	if _leaving:
		return
	drag_id = fid
	drag_pos = at
	_coach.hide_hint()
	Audio.play("tap", -8.0)


func drag_move(at: Vector2) -> void:
	drag_pos = at


func drag_end(at: Vector2, was_tap: bool) -> void:
	if drag_id == "":
		return
	var fid := drag_id
	drag_id = ""
	var target := -1
	if was_tap:
		target = _first_empty()
	else:
		for i in _plots.size():
			if (_plots[i] as Control).get_global_rect().grow(10.0).has_point(at):
				target = i
	if target >= 0 and book.plant(g, target, fid):
		Audio.play("plant")
		App.haptic(15)
		book.events.clear()
		Save.flush()
		(_plots[target] as Control).queue_redraw()
	elif target >= 0:
		Audio.play("boop", -8.0)
		App.toast("That spot is already growing something!")
	else:
		Audio.play("boop", -10.0)
	_update_coach()


func _tap_plot(i: int) -> void:
	if _leaving:
		return
	var pl := book.plot(g, i)
	if str(pl["flower"]) == "":
		App.toast("Drag a seed packet here!")
		Audio.play("boop", -10.0)
		return
	if bool(pl["bloomed"]):
		_bloomed_menu(i)
		return
	book.set_active(g, i)
	_after_book()
	_leaving = true
	App.go("board", {})


## A bloomed flower: keep it, or plant a new seed there (it stays in the album).
func _bloomed_menu(i: int) -> void:
	var f := book.flower(str(book.plot(g, i)["flower"]))
	var m := KitModal.new(str(f["name"]), true, 360.0)
	m.name = "BloomedModal"
	m.add_button("Keep it here", "primary", "keep", Callable(), "heart")
	m.add_button("Plant something new", "secondary", "replant", Callable(), "retry")
	App.push_modal(m)
	var res: String = await m.closed
	if res == "replant" and book.clear_plot(g, i):
		Save.flush()
		(_plots[i] as Control).queue_redraw()
		_update_coach()


func _after_book() -> void:
	for e in book.events:
		if str(e["type"]) == "bloom":
			pass
	book.events.clear()
	Save.flush()


func on_back() -> bool:
	App.go("home", {})
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		ambient.stop()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		ambient.start()


func _process(delta: float) -> void:
	_t += delta
	ambient.tick(delta, App.is_paused(), App.reduced_motion())
	_lawn.queue_redraw()
	_ghost.queue_redraw()
	for p in _plots:
		(p as Control).queue_redraw()


# ---- drawing -----------------------------------------------------------------------------------------------

func draw_lawn(ci: Control) -> void:
	var gd := book.garden(g)
	var r := Rect2(Vector2.ZERO, ci.size)
	Draw.rounded_rect(ci, r, Color(str(gd["ground"])), 28.0)
	Draw.rounded_rect(ci, Rect2(r.size.x * 0.46, 0, r.size.x * 0.08, r.size.y), Color(str(gd["path"])), 10.0)
	# butterflies drift on the ambient clock (still when paused or calm)
	var at := ambient.t
	for k in 3:
		var p := Vector2(fposmod(k * 130.0 + at * 18.0, ci.size.x), 40.0 + k * ci.size.y * 0.3 + sin(at * 1.7 + k) * 14.0)
		var flap := absf(sin(at * 6.0 + k)) * 6.0 + 2.0
		for sd in [-1.0, 1.0]:
			Draw.ellipse(ci, p + Vector2(sd * 6.0, 0), Vector2(flap, 7.0), [Pal.PINK, Pal.LAVENDER, Pal.AQUA][k].darkened(0.1), 12)
		ci.draw_line(p - Vector2(0, 6), p + Vector2(0, 6), Pal.INK_SOFT, 1.5)


func draw_plot(ci: Control, i: int) -> void:
	var pl := book.plot(g, i)
	var r := Rect2(Vector2.ZERO, ci.size)
	var base := Vector2(ci.size.x * 0.5, ci.size.y * 0.86)
	var hot := drag_id != "" and str(pl["flower"]) == "" and ci.get_global_rect().grow(10.0).has_point(drag_pos)
	if hot:
		Draw.rounded_rect(ci, r.grow(-4), Color(1, 1, 1, 0.45), 20.0)
	Draw.ellipse(ci, base + Vector2(0, 4), Vector2(ci.size.x * 0.38, ci.size.y * 0.09), Pal.SOIL_DEEP, 24)
	Draw.ellipse(ci, base, Vector2(ci.size.x * 0.36, ci.size.y * 0.075), Pal.SOIL, 24)
	if str(pl["flower"]) == "":
		for k in 3:
			ci.draw_circle(base + Vector2((k - 1) * 14.0, -2), 2.5, Pal.SOIL_DEEP)
		return
	GardenArt.plant(ci, book, pl, base, ci.size.y * 0.82, ambient.t + i, App.reduced_motion())
	if bool(pl["bloomed"]):
		Draw.star(ci, Vector2(ci.size.x - 18, 18), 10.0, Color("E9B949"))
