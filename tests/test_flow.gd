extends TestCase
## Boots the real main scene headless and walks the whole flow: BOOT -> HOME
## -> PLAY (the garden) -> a seed planted -> the plant tapped (the bubble
## board, guided: TUTORIAL) -> groups popped until a petal grows (saved at
## once: T05) -> the app closed and reopened (the petal and the board are
## kept) -> fed until it blooms -> the bloom card -> the album -> pause ->
## the settings, behind the grown-ups gate -> reset.

var _main: Node


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()


func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


## Taps groups (preferring the colour the plant needs) until `cond` holds.
func _pop_until(cond: Callable, limit: int = 200) -> bool:
	for k in limit:
		if cond.call() or App.screen_name != "board" or App.modal_count() > 0:
			break
		var bd: BubbleBoard = App.current.get("bd")
		var book: GardenBook = App.current.get("book")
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
		App.current.call("tap_cell", pick[0])
		await tree.process_frame
	return bool(cond.call())


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.clock.synthetic = true
	App.clock.reset()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("garden"), "the garden")
	# a seed tapped goes in the first empty plot
	App.current.call("drag_begin", "tulip", Vector2(100, 700))
	App.current.call("drag_end", Vector2(100, 700), true)
	eq(Progress.book(Save.data).plot(1, 0)["flower"], "tulip", "a tulip planted")
	eq(_disk()["garden"]["plots"]["1"][0]["flower"], "tulip", "saved at once")
	ok(await _press("Plot1Button"), "the little plant")
	ok(await _on("board"), "the bubble board")
	eq(App.state, "TUTORIAL", "the first feed is guided")

	# ---- a smaller group wiggles and uses nothing
	var bd: BubbleBoard = App.current.get("bd")
	var single := Vector2i(-1, -1)
	for y in bd.rows:
		for x in bd.cols:
			if single.x < 0 and bd.cluster(x, y).size() < 3:
				single = Vector2i(x, y)
	if single.x >= 0:
		var before: Array = (bd.s["cells"] as Array).duplicate()
		App.current.call("tap_cell", single)
		eq(bd.s["cells"], before, "a group of one or two just wiggles: nothing changes")

	# ---- a petal grows, and is saved (T05)
	var book: GardenBook = App.current.get("book")
	ok(await _pop_until(func() -> bool: return book.petals_grown(book.plot(1, 0)) >= 1), "a petal grows")
	var disk_book := GardenBook.new(GameData.db(), _disk()["garden"])
	ge(disk_book.petals_grown(disk_book.plot(1, 0)), 1, "the petal is on disk straight away (T05)")
	var board_before: Array = (bd.s["cells"] as Array).duplicate()

	# ---- closed and reopened
	await _close_app()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("garden"), "the garden")
	ok(await _press("Plot1Button"), "the tulip")
	ok(await _on("board"), "its board")
	bd = App.current.get("bd")
	eq(bd.s["cells"], board_before, "the very same bubbles")
	book = App.current.get("book")
	ge(book.petals_grown(book.plot(1, 0)), 1, "and the petal")

	# ---- pause
	App.pause()
	eq(App.state, "PAUSED", "paused")
	ok(tree.paused, "the scene tree is frozen")
	var amb: Ambient = App.current.get("ambient")
	var at := amb.t
	for i in 5:
		await tree.process_frame
	eq(amb.t, at, "the background stops while paused (T04)")
	App.resume()
	ok(await _wait(func() -> bool: return App.state == "TUTORIAL" or App.state == "PLAYING"), "resumed")

	# ---- it blooms
	ok(await _pop_until(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == "BloomModal", 300), "it blooms")
	ok(await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == "BloomModal", 300), "a new flower!")
	ok(Progress.book(Save.data).discovered("tulip"), "the tulip is in the album")
	ok(bool(Save.data["tutorial_complete"]), "the guide is done")
	ok(await _press("AlbumButton"), "to the album")
	ok(await _on("album"), "the album")
	ok((tree.root.find_children("FlowerCount", "Label", true, false)[0] as Label).text.begins_with("1 of 10"), "one of ten flowers")

	# ---- regression (found by the soak): the board with nothing to feed goes back to the garden by itself
	App.go("board", {})
	ok(await _on("garden"), "the bubble board with no plant to feed returns to the garden")

	# ---- settings ask a grown-up first
	App.go("home", {})
	ok(await _on("home"), "home")
	ok(await _press("SettingsButton"), "the gear")
	ok(await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == "ParentGate"), "the grown-ups question comes first")
	ok(await _press("CancelButton"), "a child taps cancel")
	await _wait(func() -> bool: return App.modal_count() == 0)
	no(tree.root.find_children("SettingsModal", "", true, false).any(func(n: Node) -> bool: return (n as Control).is_visible_in_tree()), "and the settings never open")

	# ---- reset
	Save.reset_progress()
	var b2 := Progress.book(Save.data)
	eq((b2.s["album"] as Array).size(), 0, "no flowers after a reset")
	eq(b2.plot(1, 0)["flower"], "", "the plots are empty")

	App.reset_for_tests()
	App.clock.synthetic = false
	App.clock.reset()
	Save.path_override = ""
