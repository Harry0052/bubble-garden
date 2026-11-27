extends TestCase
## The rules: the blueprint tests (T01 a cluster counts each cell once, T02
## no-match boards reshuffle without penalty, T03 colour-blind marks are not
## only colour, T04 background animation pauses, T05 progress is saved after
## growth, T06 no timed pressure) plus planting, petals and blooms, gardens
## opening, the daily picture, save repair and random stress.

func _book(state: Dictionary = {}) -> GardenBook:
	return GardenBook.new(GameData.db(), state)


func _board(cells: Array, colors: Array = ["pink", "aqua", "lavender"]) -> BubbleBoard:
	var b := BubbleBoard.new(6, 8, 3, {"colors": colors, "cells": cells, "seed": 1, "draws": 0})
	return b


## Brute-force cluster: every cell reachable through same-coloured neighbours (for checking the flood fill).
func _brute(b: BubbleBoard, x: int, y: int) -> Dictionary:
	var c := b.at(x, y)
	var got := {Vector2i(x, y): true}
	var changed := true
	while changed:
		changed = false
		for yy in b.rows:
			for xx in b.cols:
				var p := Vector2i(xx, yy)
				if got.has(p) or b.at(xx, yy) != c:
					continue
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if got.has(p + d):
						got[p] = true
						changed = true
						break
	return got


# ---- T01 ----------------------------------------------------------------------------------------------------

func test_t01_a_cluster_counts_each_cell_once() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2301
	var bad_dup := 0
	var bad_set := 0
	for k in 60:
		var cells: Array = []
		for i in 48:
			cells.append(rng.randi_range(0, 1 + k % 3))
		var b := _board(cells, ["pink", "aqua", "lavender", "sun"])
		for t in 10:
			var x := rng.randi_range(0, 5)
			var y := rng.randi_range(0, 7)
			var cl := b.cluster(x, y)
			var seen := {}
			for p in cl:
				if seen.has(p):
					bad_dup += 1
				seen[p] = true
			var want := _brute(b, x, y)
			if seen.size() != want.size():
				bad_set += 1
	eq(bad_dup, 0, "no cell is ever counted twice (600 clusters, with loops and big same-colour patches)")
	eq(bad_set, 0, "and every cluster is exactly the joined same-coloured cells")
	# a ring of one colour around another: each cell once, the hole not included
	var ring: Array = []
	for y in 8:
		for x in 6:
			ring.append(0 if (x in [1, 2, 3] and y in [1, 2, 3]) and not (x == 2 and y == 2) else (1 if x == 2 and y == 2 else 2))
	var rb := _board(ring)
	eq(rb.cluster(1, 1).size(), 8, "a ring of 8: eight cells, once each")
	# the drops given are exactly the cluster's size
	var book := _book()
	book.plant(1, 0, "tulip")
	book.set_active(1, 0)
	var pb := _board(ring)
	var r := pb.pop(1, 1)
	ok(bool(r["ok"]), "the ring pops")
	book.feed(str(r["color"]), int(r["size"]))
	eq(book.plot(1, 0)["fills"][0] + book.plot(1, 0)["fills"][1], 8, "eight drops, into the tulip's pink petals")


# ---- T02 ----------------------------------------------------------------------------------------------------

func test_t02_no_match_boards_reshuffle_without_penalty() -> void:
	# a checkerboard of three colours has no group of three anywhere
	var cells: Array = []
	for y in 8:
		for x in 6:
			cells.append((x + y * 2) % 3)
	var b := _board(cells)
	no(b.has_move(), "the checkerboard has no group of three")
	var before := b.counts()
	b.reshuffle()
	ok(b.has_move(), "after a reshuffle, a group appears")
	eq(b.counts(), before, "with exactly the same bubbles (nothing lost)")
	eq(b.events.filter(func(e: Dictionary) -> bool: return str(e["type"]) == "reshuffled").size(), 1, "one reshuffle")
	# a loaded board with no move is fixed on load, too
	var dead := _board(cells.duplicate())
	ok(dead.valid(), "a loaded board with no move is still usable")
	ok(dead.has_move(), "it was reshuffled")
	# and after every pop there is always a move; the wallet is never charged for a reshuffle
	var book := _book()
	book.plant(1, 0, "candy")
	book.set_active(1, 0)
	var bd := book.board_for_active()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2302
	var stuck := 0
	var pops := 0
	var given := 0
	for k in 400:
		var mv := bd.a_move()
		if mv.is_empty():
			stuck += 1
			break
		var p: Vector2i = mv[rng.randi_range(0, mv.size() - 1)]
		var r := bd.pop(p.x, p.y)
		if bool(r["ok"]):
			pops += 1
			given += int(r["size"])
	eq(stuck, 0, "400 pops in a row: the board never runs out of moves")
	eq(pops, 400, "every one popped")


# ---- T03 ----------------------------------------------------------------------------------------------------

func test_t03_colour_blind_marks_are_not_only_colour() -> void:
	var book := _book()
	var shapes := {}
	for c in book.colors():
		ok(str(c["shape"]) in ["heart", "drop", "star", "sun", "leaf"], "%s has a shape mark (%s)" % [str(c["id"]), str(c["shape"])])
		ok(not shapes.has(str(c["shape"])), "%s's shape is its own" % str(c["id"]))
		shapes[str(c["shape"])] = true
		# the mark is drawn in a deep shade that stands out from the pastel bubble
		var fill := Color(str(c["fill"]))
		var mark := Color(str(c["mark"]))
		ge(_contrast(fill, mark), 3.0, "%s's mark stands out on its bubble (%.1f:1)" % [str(c["id"]), _contrast(fill, mark)])
	# every bubble and every drop is drawn with its shape
	var art := FileAccess.get_file_as_string("res://scripts/ui/garden_art.gd")
	ok(art.contains("static func bubble(") and art.contains("mark(ci, str(color[\"shape\"])"), "bubbles carry their shape")
	ok(art.count("mark(ci, str(color[\"shape\"])") >= 2, "drops carry their shape too")
	# two pastel colours that look alike to a colour-blind eye still differ in shape
	for a in book.colors():
		for b2 in book.colors():
			if a != b2:
				ne(str(a["shape"]), str(b2["shape"]), "%s and %s" % [str(a["id"]), str(b2["id"])])


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * float(f.call(c.r)) + 0.7152 * float(f.call(c.g)) + 0.0722 * float(f.call(c.b))


static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


# ---- T04 ----------------------------------------------------------------------------------------------------

func test_t04_background_animation_pauses() -> void:
	var a := Ambient.new()
	a.tick(1.0, false, false)
	near(a.t, 1.0, 0.0001, "it runs while playing")
	a.tick(5.0, true, false)
	near(a.t, 1.0, 0.0001, "it stops while paused")
	a.tick(5.0, false, true)
	near(a.t, 1.0, 0.0001, "it stops with reduce motion on")
	a.stop()
	a.tick(5.0, false, false)
	near(a.t, 1.0, 0.0001, "it stops in the background")
	a.start()
	a.tick(0.5, false, false)
	near(a.t, 1.5, 0.0001, "and carries on afterwards")
	# every screen with background motion drives it through the ambient clock, and stops it in the background
	for f in ["res://scripts/ui/board_screen.gd", "res://scripts/ui/garden_screen.gd", "res://scripts/ui/home_screen.gd"]:
		var text := FileAccess.get_file_as_string(f)
		ok(text.contains("ambient.tick(delta, App.is_paused(), App.reduced_motion())"), "%s: background motion follows the ambient clock" % f.get_file())
	for f in ["res://scripts/ui/board_screen.gd", "res://scripts/ui/garden_screen.gd"]:
		ok(FileAccess.get_file_as_string(f).contains("ambient.stop()"), "%s: and stops when the app goes to the background" % f.get_file())


# ---- T05 ----------------------------------------------------------------------------------------------------

func test_t05_growth_is_kept() -> void:
	Save.path_override = temp_path("growth")
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var book := Progress.book(Save.data)
	ok(book.plant(1, 0, "tulip"), "a tulip planted")
	ok(book.set_active(1, 0), "and being fed")
	book.feed("pink", 6)
	eq(book.events.filter(func(e: Dictionary) -> bool: return str(e["type"]) == "petal").size(), 1, "six pink drops grow a petal")
	Save.flush()
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	var disk := GardenBook.new(GameData.db(), store.data["garden"])
	eq(disk.petals_grown(disk.plot(1, 0)), 1, "the petal is on disk")
	eq(disk.active(), {"garden": 1, "plot": 0}, "and so is which plant is being fed")
	# the screen saves after every pop (and so after every petal)
	var board_src := FileAccess.get_file_as_string("res://scripts/ui/board_screen.gd")
	var after := board_src.substr(board_src.find("func _after_feed"), 900)
	ok(after.contains("Save.flush()"), "the board screen saves straight after feeding")
	Save.path_override = ""


# ---- T06 ----------------------------------------------------------------------------------------------------

func test_t06_no_timed_pressure() -> void:
	# nothing in the rules reads the clock: a plant left for "days" is exactly as it was
	var book := _book()
	book.plant(1, 0, "lilac")
	book.set_active(1, 0)
	book.feed("lavender", 9)
	var snap := JSON.stringify(book.s)
	for f in ["res://scripts/game/garden_book.gd", "res://scripts/game/bubble_board.gd"]:
		var text := FileAccess.get_file_as_string(f)
		for w in ["Time.", "get_ticks", "OS.get_unix", "Timer", "time_left", "countdown", "deadline", "lives", "moves_left"]:
			no(text.contains(w), "%s doesn't use %s" % [f.get_file(), w])
	eq(JSON.stringify(book.s), snap, "nothing changes with time passing")
	# the board screen has no timer, no move count and nothing to lose
	var screen := FileAccess.get_file_as_string("res://scripts/ui/board_screen.gd")
	for w in ["moves_left", "time_left", "game over", "Game over", "countdown", "lives"]:
		no(screen.contains(w), "the board screen has no '%s'" % w)
	# the only "time" on screen is decoration and a gentle hint after a while
	ok(screen.contains("hint_after"), "an idle hint, not a deadline")


# ---- the garden ---------------------------------------------------------------------------------------------

func test_petals_blooms_and_gardens() -> void:
	var book := _book()
	no(book.garden_open(2), "garden 2 waits")
	no(book.plant(1, 0, "sunny"), "garden 2's seeds can't be planted in garden 1")
	ok(book.plant(1, 0, "candy"), "Candy Daisy planted")
	no(book.plant(1, 0, "tulip"), "a plot holds one plant")
	ok(book.set_active(1, 0), "fed")
	eq(book.stage(book.plot(1, 0)), 1, "a sprout")
	book.feed("sun", 5)
	eq(int(book.s["wallet"].get("sun", 0)), 5, "drops it can't use wait in the wallet")
	book.feed("pink", 8)
	eq(book.plot(1, 0)["fills"], [6, 0, 0, 2, 0, 0], "pink fills the first pink petal, then the next")
	eq(book.petals_grown(book.plot(1, 0)), 1, "one petal grown")
	book.feed("pink", 4)
	book.feed("aqua", 12)
	eq(book.stage(book.plot(1, 0)), 2, "half grown: a bud")
	book.events.clear()
	book.feed("lavender", 20)
	var bloom := book.events.filter(func(e: Dictionary) -> bool: return str(e["type"]) == "bloom")
	eq(bloom.size(), 1, "it blooms, once")
	ok(bool(bloom[0]["new"]), "a new flower for the album")
	ok(book.discovered("candy"), "in the album")
	eq(int(book.s["wallet"].get("lavender", 0)), 8, "the leftover lavender waits in the wallet")
	eq(book.active(), {}, "and nothing is being fed now")
	# the wallet goes straight to the next plant
	book.plant(1, 1, "lilac")
	book.set_active(1, 1)
	eq(int(book.s["wallet"].get("lavender", 0)), 0, "the waiting lavender feeds the Lilac Star at once")
	eq(book.petals_grown(book.plot(1, 1)), 1, "one petal and a bit")
	# fill the garden: the next opens, once
	for p in [1, 2, 3]:
		if book.plot(1, p)["flower"] == "":
			book.plant(1, p, "tulip")
		book.set_active(1, p)
		for c in ["pink", "aqua", "lavender"]:
			book.feed(c, 60)
	ok(book.garden_done(1), "every plot in the meadow has bloomed")
	ok(book.garden_open(2), "the Pond Corner opens")
	eq(book.events.filter(func(e: Dictionary) -> bool: return str(e["type"]) == "garden_open").size(), 1, "announced once")
	ok(book.clear_plot(1, 0), "a bloomed plot can be cleared for a new seed")
	ok(book.discovered("candy"), "the flower stays in the album")
	no(book.clear_plot(1, 0), "an empty plot can't be cleared again")


func test_every_flower_can_be_grown_on_its_gardens_board() -> void:
	var book := _book()
	for f in book.flowers():
		var g := int(f["garden"])
		var board_colors: Array = book.garden(g)["colors"]
		for c in f["petals"]:
			ok(board_colors.has(str(c)), "%s's %s petals can be fed on garden %d's board" % [str(f["id"]), str(c), g])
	eq(book.flowers().size(), 10, "ten flowers to discover")
	eq(book.gardens().size(), 3, "three gardens")


func test_the_daily_picture_is_local_and_kind() -> void:
	var book := _book()
	var day := "2026-11-27"
	var c := book.daily_color(day)
	eq(book.daily_color(day), c, "the same colour all day")
	no(book.count_daily(day, "nope", 50), "other colours don't count")
	eq(book.daily_progress(day), 0, "nothing yet")
	book.count_daily(day, c, 20)
	ok(book.count_daily(day, c, 15), "today's colour, 35 of 30: a stamp")
	no(book.count_daily(day, c, 15), "only one stamp a day")
	eq(book.s["stamps"], [day], "the stamp is in the album")
	eq(book.daily_progress("2026-11-28"), 0, "a new day starts afresh")
	var other := 0
	for d in ["2026-11-28", "2026-11-29", "2026-11-30", "2026-12-01", "2026-12-02"]:
		if book.daily_color(d) != c:
			other += 1
	gt(other, 0, "the colour changes from day to day")


# ---- save ---------------------------------------------------------------------------------------------------

func test_a_damaged_save_is_repaired() -> void:
	var junk := {"plots": {"1": [{"flower": "tulip", "fills": [6, 99, -3, "x"], "bloomed": "yes"}, {"flower": "sunny"}, "x"], "9": []},
		"wallet": {"pink": 5, "gold": 3, "aqua": -2, "sun": NAN}, "album": ["tulip", "tulip", "nope"], "stamps": ["2026-11-27", 5, "x"],
		"active": {"garden": 1, "plot": 0}, "board": {"colors": ["pink"], "cells": [0]}, "daily": {"date": 5}, "boards_made": -1}
	var book := GardenBook.new(GameData.db(), junk)
	eq(book.plot(1, 0)["fills"], [6, 6, 0, 0], "petal meters clamped to 0..6, and as many as the flower has")
	eq(book.plot(1, 0)["bloomed"], false, "bloomed only when every petal has grown")
	eq(book.plot(1, 1)["flower"], "", "a garden 2 flower can't grow in garden 1")
	eq(book.plots(1).size(), 4, "four plots")
	no(book.s["plots"].has("9"), "an unknown garden is dropped")
	eq(book.s["wallet"], {"pink": 5}, "only real colours, whole and not negative")
	eq(book.s["album"], ["tulip"], "the album: real flowers, once each")
	eq(book.s["stamps"], ["2026-11-27"], "stamps: real dates")
	eq(book.active(), {"garden": 1, "plot": 0}, "the plant being fed is kept")
	eq(book.s["daily"], {}, "a damaged daily picture starts afresh")
	var bd := book.board_for_active()
	ok(bd.valid(), "a damaged board is replaced with a good one")
	eq((bd.s["cells"] as Array).size(), 48, "6 x 8 bubbles")
	# repair is in place: a live book keeps working after a save repair
	var live := _book()
	live.plant(1, 2, "bluebell")
	Progress.sanitize({"garden": live.s})
	live.set_active(1, 2)
	live.feed("aqua", 6)
	eq(live.s["plots"]["1"][2]["fills"][0], 6, "the save still sees the live plant after a repair")


func test_random_stress_never_breaks_the_board() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2323
	for g in [1, 2, 3]:
		var book := _book()
		var b := book.board()
		b.fresh(book.garden(g)["colors"], g * 77)
		var bad := 0
		for k in 1500:
			var x := rng.randi_range(-1, 6)
			var y := rng.randi_range(-1, 8)
			if b.at(x, y) >= 0:
				b.pop(x, y)
			if (b.s["cells"] as Array).size() != 48 or not b.has_move():
				bad += 1
				break
			for v in b.s["cells"]:
				if int(v) < 0 or int(v) >= b.color_count():
					bad += 1
					break
		eq(bad, 0, "garden %d: 1,500 random taps: always full, always a move" % g)
		# the same seed gives the same board: a saved board carries on exactly
		var c1 := BubbleBoard.new(6, 8, 3, {})
		c1.fresh(book.garden(g)["colors"], 5)
		var c2 := BubbleBoard.new(6, 8, 3, {})
		c2.fresh(book.garden(g)["colors"], 5)
		eq(c1.s["cells"], c2.s["cells"], "garden %d: boards are reproducible" % g)


func test_nothing_in_the_game_leads_outside_it() -> void:
	var banned := ["shell_open", "OS.execute", "create_process", "HTTPRequest", "HTTPClient", "http://", "https://", "JavaScriptBridge", "request_permission", "StreamPeerTCP", "WebSocket"]
	var found: PackedStringArray = []
	for dir in ["res://scripts", "res://kit"]:
		for f in _scripts(dir):
			var text := FileAccess.get_file_as_string(f)
			for w in banned:
				if text.contains(w):
					found.append("%s: %s" % [f, w])
	eq(found, PackedStringArray(), "no script opens links, other apps, the network or permissions")
	ok(FileAccess.get_file_as_string("res://scripts/core/main.gd").contains("\"gate_settings\": true"), "settings sit behind the grown-ups gate")
	no(FileAccess.get_file_as_string("res://export_presets.cfg").contains("permissions/internet=true"), "the Android build asks for no internet permission")


func _scripts(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out += _scripts(dir.path_join(sub))
	return out


func test_every_sound_can_be_switched_off() -> void:
	Save.path_override = temp_path("mute")
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	Save.set_setting("mute_all", true)
	load("res://scripts/core/main.gd").call("apply_mute")
	ok(AudioServer.is_bus_mute(0), "'All sound off' mutes the master bus")
	Save.set_setting("mute_all", false)
	load("res://scripts/core/main.gd").call("apply_mute")
	no(AudioServer.is_bus_mute(0), "and back on")
	Save.path_override = ""
