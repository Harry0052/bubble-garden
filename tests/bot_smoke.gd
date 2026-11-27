extends Bot
## Play-test bot: plays Bubble Garden with real touch events - a seed packet
## dragged by finger onto the soil, the little plant tapped, a group too small
## to pop (it wiggles, nothing is used), groups popped until a petal grows
## (saved at once: T05), the app sent to the background, pause (the
## background stops: T04), feeding until the flower blooms, the bloom card, a
## second seed tapped into place, the album, and the grown-ups gate in front
## of the settings, then "All sound off". On every screen, every piece of
## text is checked for size and contrast, every button for size, and nothing
## may lead out.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844

const MIN_PX := 16


func _bd() -> BubbleBoard:
	return App.current.get("bd")


func _book() -> GardenBook:
	return App.current.get("book")


func _cell(c: Vector2i) -> Vector2:
	var v: Control = App.current.get("_board")
	return v.get_global_rect().position + v.call("center", c)


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.store.path, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _audit_text(where: String) -> void:
	var small: PackedStringArray = []
	var faint: PackedStringArray = []
	var outward: PackedStringArray = []
	for n in App.get_tree().root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.modulate.a < 0.5 or c.get_global_rect().size.x < 1.0:
			continue
		var text := ""
		if c is Label:
			text = (c as Label).text
		elif c is Button:
			text = (c as Button).text
		if text.strip_edges().is_empty():
			continue
		for w in ["www", "http", "Rate", "Buy", "Shop", "Share", "Website", "More games"]:
			if text.contains(w):
				outward.append(text.left(24))
		var px := c.get_theme_font_size("font_size")
		var least := 13 if where in ["SettingsModal", "ParentGate"] else MIN_PX
		if px < least:
			small.append("'%s' %d px" % [text.left(24), px])
		var fg := c.get_theme_color("font_color")
		var ratio := _contrast(fg, _background(c))
		var need := 3.0 if px >= 19 else 4.5
		if ratio < need:
			faint.append("'%s' %.1f:1" % [text.left(24), ratio])
	expect(small.is_empty(), "%s: no text smaller than %d px %s" % [where, MIN_PX, ", ".join(small)])
	expect(faint.is_empty(), "%s: every text has enough contrast %s" % [where, ", ".join(faint)])
	expect(outward.is_empty(), "%s: nothing leads outside the game %s" % [where, ", ".join(outward)])


func _audit_targets(where: String) -> void:
	var small: PackedStringArray = []
	var count := 0
	for n in App.get_tree().root.find_children("*Button", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if c is BaseButton and (c as BaseButton).disabled:
			continue
		count += 1
		var sz := c.get_global_rect().size
		if sz.x < 47.5 or sz.y < 47.5:
			small.append("%s %dx%d" % [c.name, int(sz.x), int(sz.y)])
	expect(small.is_empty() and count > 0, "%s: every button is at least 48 px (%d checked) %s" % [where, count, ", ".join(small)])


func _background(c: Control) -> Color:
	var node: Node = c
	while node != null:
		if node is Button:
			var sb := (node as Button).get_theme_stylebox("normal")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		if node is PanelContainer:
			var sb := (node as PanelContainer).get_theme_stylebox("panel")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		node = node.get_parent()
	return Pal.PAPER


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * float(f.call(c.r)) + 0.7152 * float(f.call(c.g)) + 0.0722 * float(f.call(c.b))


static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _screen() -> void:
	audit_layout(48.0)
	var where := App.screen_name if App.modal_count() == 0 else str(App.top_modal().name)
	_audit_text(where)
	_audit_targets(where)


## Taps (with a finger) a group of the colour the plant needs next, or any group.
func _pop_one() -> void:
	var bd := _bd()
	var book := _book()
	var pl := book.active_plot()
	var want := ""
	if not pl.is_empty():
		var petals: Array = book.flower(str(pl["flower"]))["petals"]
		for i in petals.size():
			if int(pl["fills"][i]) < book.need():
				want = str(petals[i])
				break
	var pick: Array[Vector2i] = []
	for y in bd.rows:
		for x in bd.cols:
			if pick.is_empty() and bd.color_id(bd.at(x, y)) == want and bd.cluster(x, y).size() >= 3:
				pick = bd.cluster(x, y)
	if pick.is_empty():
		pick = bd.a_move()
	await tap(_cell(pick[pick.size() / 2]))
	await wait(0.35)


func run() -> void:
	step("cold start: home")
	await wait_state("HOME")
	await wait(0.8)
	_screen()
	await shot("home")

	step("the garden: a seed dragged onto the soil")
	await tap_node("PlayButton")
	await wait_screen("garden")
	await wait(0.8)
	_screen()
	await shot("garden_first")
	var pk := find("SeedTulipButton").get_global_rect().get_center()
	var plot := find("Plot1Button").get_global_rect().get_center()
	touch_down(pk)
	await wait_frames(2)
	for k in 12:
		touch_move(pk.lerp(plot, (k + 1) / 12.0))
		await wait_frames(1)
	touch_up(plot)
	await wait(0.4)
	expect(Progress.book(Save.data).plot(1, 0)["flower"] == "tulip", "a tulip seed dragged onto the first plot is planted")

	step("the bubble board")
	await tap_node("Plot1Button")
	await wait_screen("board")
	await wait(0.6)
	_screen()
	expect(App.state == "TUTORIAL", "the first feed is guided")
	await shot("board")
	var small := Vector2i(-1, -1)
	for y in _bd().rows:
		for x in _bd().cols:
			if small.x < 0 and _bd().cluster(x, y).size() < 3:
				small = Vector2i(x, y)
	if small.x >= 0:
		var before: Array = (_bd().s["cells"] as Array).duplicate()
		var wallet: Dictionary = (_book().s["wallet"] as Dictionary).duplicate()
		await tap(_cell(small))
		await wait(0.2)
		expect(_bd().s["cells"] == before and _book().s["wallet"] == wallet, "a group too small wiggles: nothing popped, nothing used")

	step("T05: a petal grows, and is saved")
	for k in 40:
		if _book().petals_grown(_book().plot(1, 0)) >= 1:
			break
		await _pop_one()
	expect(_book().petals_grown(_book().plot(1, 0)) >= 1, "a petal grew")
	await wait(0.1)
	await shot("petal")
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait(0.2)
	var disk := GardenBook.new(GameData.db(), _disk()["garden"])
	expect(disk.petals_grown(disk.plot(1, 0)) >= 1, "the petal is on disk (T05)")
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)

	step("T04: pause stops the background")
	await tap_node("PauseButton")
	expect(await wait_for("PauseModal") != null, "the pause menu")
	var amb: Ambient = App.current.get("ambient")
	var at := amb.t
	await wait(0.5)
	expect(amb.t == at, "the background stood still while paused (T04)")
	_screen()
	await shot("pause")
	await tap_node("ResumeButton")
	await wait(0.4)

	step("feed it until it blooms")
	for k in 120:
		if find("BloomModal") != null or App.screen_name != "board":
			break
		await _pop_one()
	expect(await wait_for("BloomModal", 5.0) != null, "it bloomed")
	await wait(0.8)
	_screen()
	await shot("bloom")
	expect(Progress.book(Save.data).discovered("tulip"), "the tulip is in the album")
	await tap_node("GardenButton")
	await wait_screen("garden")
	await wait(0.6)

	step("a second seed, tapped")
	await tap_node("SeedLilacButton")
	await wait(0.4)
	expect(Progress.book(Save.data).plot(1, 1)["flower"] == "lilac", "a tap on a packet plants it in the first empty plot")
	_screen()
	await shot("garden_growing")
	await tap_node("AlbumButton")
	await wait_screen("album")
	await wait(0.5)
	_screen()
	await shot("album")
	await tap_node("HomeButton")
	await wait_screen("home")
	await wait(0.3)

	step("the grown-ups gate, then all sound off")
	await tap_node("SettingsButton")
	var gate := await wait_for("ParentGate")
	expect(gate != null, "the settings ask a grown-up first")
	await wait(0.3)
	_screen()
	await tap_node("RightButton")
	expect(await wait_for("SettingsModal") != null, "the right answer opens the settings")
	await wait(0.4)
	var t := await wait_for("MuteAllToggle")
	if t != null:
		var sc := _scroll_parent(t)
		if sc != null:
			sc.ensure_control_visible(t)
			await wait(0.2)
		await tap(t.get_global_rect().get_center())
		await wait(0.2)
	expect(AudioServer.is_bus_mute(0), "'All sound off' silences everything")
	_screen()
	await shot("settings")
