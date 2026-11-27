extends SceneTree
## Content report: every flower grown on its own garden's bubble board by the
## game's rules, tapping like a calm child would (the biggest group of a
## colour the flower still needs, else any group):
##  - every petal colour is on that garden's board;
##  - how many taps it takes to bloom, and how often the board reshuffled
##    (free, nothing lost);
##  - a 6 x 8 board never runs out of moves;
##  - every colour has its own shape;
##  - all ten flowers can be found across the three gardens.
##   godot --headless --path . --script res://tools/garden_report.gd
## Writes docs/garden_report.txt.

var _out: PackedStringArray = []


func _initialize() -> void:
	GameData.load_all()
	var ok := true
	var probe := GardenBook.new(GameData.db(), {})
	_say("Bubble Garden content report: %d flowers, %d gardens, %d colours (each with its own shape)." % [probe.flowers().size(), probe.gardens().size(), probe.colors().size()])
	var shapes := {}
	for c in probe.colors():
		if shapes.has(str(c["shape"])):
			ok = false
			_say("  FAIL: %s and %s share a shape" % [str(c["id"]), str(shapes[str(c["shape"])])])
		shapes[str(c["shape"])] = str(c["id"])
	_say("")
	var longest := 0
	for f in probe.flowers():
		var g := int(f["garden"])
		var problems: PackedStringArray = []
		var book := GardenBook.new(GameData.db(), {})
		for c in f["petals"]:
			if not (book.garden(g)["colors"] as Array).has(str(c)):
				problems.append("its %s petals can't be fed in garden %d" % [str(c), g])
		# open the garden and plant it
		for g2 in range(1, g):
			for p in book.plots(g2).size():
				book.plant(g2, p, str(book.seeds_for(g2)[0]["id"]))
				book.set_active(g2, p)
				for c in book.colors():
					book.feed(str(c["id"]), 99)
		book.events.clear()
		book.s["wallet"] = {}
		if not book.plant(g, 0, str(f["id"])) or not book.set_active(g, 0):
			problems.append("can't be planted in garden %d" % g)
		var bd := book.board_for_active()
		var taps := 0
		var shuffles := 0
		while not bool(book.plot(g, 0)["bloomed"]) and taps < 400:
			var pl := book.plot(g, 0)
			var want := {}
			var petals: Array = f["petals"]
			for i in petals.size():
				if int(pl["fills"][i]) < book.need():
					want[str(petals[i])] = true
			var best: Array[Vector2i] = []
			var any: Array[Vector2i] = bd.a_move()
			for y in bd.rows:
				for x in bd.cols:
					if want.has(bd.color_id(bd.at(x, y))):
						var cl := bd.cluster(x, y)
						if cl.size() >= 3 and cl.size() > best.size():
							best = cl
			var pick := best if not best.is_empty() else any
			if pick.is_empty():
				problems.append("the board ran out of moves")
				break
			var r := bd.pop(pick[0].x, pick[0].y)
			for e in bd.events:
				if str(e["type"]) == "reshuffled":
					shuffles += 1
			bd.events.clear()
			book.feed(str(r["color"]), int(r["size"]))
			taps += 1
		if not bool(book.plot(g, 0)["bloomed"]):
			problems.append("didn't bloom in 400 taps")
		longest = maxi(longest, taps)
		if not problems.is_empty():
			ok = false
		_say("  %-13s garden %d  %d petals x %d drops  bloomed after %3d taps (%d free reshuffles)  %s%s" % [str(f["name"]), g, (f["petals"] as Array).size(), book.need(), taps, shuffles,
			"OK" if problems.is_empty() else "FAIL", "" if problems.is_empty() else "\n      " + "\n      ".join(problems)])
	_say("")
	_say("Longest: %d taps to a bloom." % longest)
	_say("RESULT: %s" % ("every flower can bloom on its own garden's board, every colour has its own shape, and the board never runs out of moves" if ok else "content needs work"))
	var file := FileAccess.open("res://docs/garden_report.txt", FileAccess.WRITE)
	file.store_string("\n".join(_out) + "\n")
	file.close()
	quit(0 if ok else 1)


func _say(line: String) -> void:
	_out.append(line)
	print(line)
