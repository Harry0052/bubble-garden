extends Bot
## Captures the store-listing screenshots at full device resolution (portrait).
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## (Helpers here must not be named _start or _finish: those belong to Bot.)

const SIZE := Vector2i(1290, 2796)


func _grow(book: GardenBook, g: int, p: int, fid: String, petals: int) -> void:
	if str(book.plot(g, p)["flower"]) == "":
		book.plant(g, p, fid)
	var f := book.flower(fid)
	for i in mini(petals, (f["petals"] as Array).size()):
		book.plot(g, p)["fills"][i] = book.need()
	if petals >= (f["petals"] as Array).size():
		book.plot(g, p)["bloomed"] = true
		if not (book.s["album"] as Array).has(fid):
			(book.s["album"] as Array).append(fid)


func run() -> void:
	await wait_state("HOME")
	await wait(1.5)
	await shot_hires("01_bubble_garden", SIZE)
	await tap_node("PlayButton")
	await wait_screen("garden")
	await wait(1.0)
	await shot_hires("02_plant_a_seed", SIZE)
	# a tulip with two petals grown, on its board
	var book := Progress.book(Save.data)
	book.plant(1, 0, "candy")
	book.set_active(1, 0)
	book.feed("pink", 6)
	book.feed("aqua", 6)
	book.feed("lavender", 3)
	book.events.clear()
	Save.flush()
	App.go("board", {})
	await wait_screen("board")
	await wait(1.0)
	await shot_hires("03_pop_bubble_groups", SIZE)
	# a pop, mid-flight
	var bd: BubbleBoard = App.current.get("bd")
	var mv := bd.a_move()
	var v: Control = App.current.get("_board")
	await tap(v.get_global_rect().position + v.call("center", mv[0]))
	await wait(0.25)
	await shot_hires("04_every_drop_grows_a_petal", SIZE)
	# finish it: the bloom card
	book = Progress.book(Save.data)
	for c in ["pink", "aqua", "lavender"]:
		book.feed(c, 30)
	book.events.clear()
	book.s["album"].erase("candy")
	book.plot(1, 0)["bloomed"] = false
	book.plot(1, 0)["fills"][5] = 0
	book.s["wallet"] = {}
	book.set_active(1, 0)
	Save.flush()
	App.go("board", {})
	await wait_screen("board")
	await wait(0.6)
	App.current.get("book").feed("lavender", 6)
	App.current.call("_after_feed")
	await wait_for("BloomModal", 5.0)
	await wait(1.2)
	await shot_hires("05_watch_it_bloom", SIZE)
	# a full meadow and the pond corner
	book = Progress.book(Save.data)
	_grow(book, 1, 0, "candy", 6)
	_grow(book, 1, 1, "tulip", 4)
	_grow(book, 1, 2, "lilac", 5)
	_grow(book, 1, 3, "bluebell", 4)
	_grow(book, 2, 0, "sunny", 5)
	_grow(book, 2, 1, "lemon", 3)
	_grow(book, 2, 2, "moonbell", 5)
	book.s["active"] = {}
	book.s["stamps"] = ["2026-11-24", "2026-11-25", "2026-11-27"]
	Save.data["tutorial_complete"] = true
	Save.flush()
	App.go("garden", {"garden": 2})
	await wait_screen("garden")
	await wait(1.2)
	await shot_hires("06_three_tiny_gardens", SIZE)
	App.go("album", {})
	await wait_screen("album")
	await wait(0.8)
	await shot_hires("07_a_picture_album", SIZE)
	App.go("garden", {"garden": 1})
	await wait_screen("garden")
	await wait(1.2)
	await shot_hires("08_calm_and_cosy", SIZE)
