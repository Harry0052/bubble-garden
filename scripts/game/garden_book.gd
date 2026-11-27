class_name GardenBook
extends RefCounted
## The player's progress (CalmSave): the three tiny gardens and their plots
## (which flower grows there and how full each petal meter is), the colour
## drops waiting in the wallet, the flowers discovered (the album), the plant
## being fed and its bubble board, and the local daily picture challenge.
## Drops go to the plant being fed: each drop of a colour fills the first
## petal meter of that colour that isn't full; a full meter grows its petal
## at once (PlantGrowth), and when every petal has grown the flower blooms.
## Drops the plant can't use wait in the wallet, shown with their numbers
## (no hidden maths). When every plot in a garden has bloomed, the next
## garden opens (GardenUnlocks). Nothing depends on time. `s` is the
## "garden" dictionary in the save, edited in place.

var db: Dictionary
var s: Dictionary
var events: Array[Dictionary] = []


func _init(p_db: Dictionary, state: Dictionary) -> void:
	db = p_db
	s = state
	repair()


# ---- content -----------------------------------------------------------------------------------

func colors() -> Array:
	return db["colors"]


func color(id: String) -> Dictionary:
	for c in colors():
		if str(c["id"]) == id:
			return c
	return {}


func flowers() -> Array:
	return db["flowers"]


func flower(id: String) -> Dictionary:
	for f in flowers():
		if str(f["id"]) == id:
			return f
	return {}


func gardens() -> Array:
	return db["gardens"]


func garden(g: int) -> Dictionary:
	for gd in gardens():
		if int(gd["id"]) == g:
			return gd
	return {}


func need() -> int:
	return int(db["tuning"]["need"])


# ---- gardens and plots -------------------------------------------------------------------------

func plots(g: int) -> Array:
	return s["plots"].get(str(g), [])


func plot(g: int, p: int) -> Dictionary:
	var ps := plots(g)
	return ps[p] if p >= 0 and p < ps.size() else {}


func garden_open(g: int) -> bool:
	if g == 1:
		return true
	if garden(g).is_empty() or garden(g - 1).is_empty():
		return false
	return garden_done(g - 1)


func garden_done(g: int) -> bool:
	for p in plots(g):
		if not bool(p["bloomed"]):
			return false
	return not plots(g).is_empty()


func open_gardens() -> Array:
	return gardens().filter(func(gd: Dictionary) -> bool: return garden_open(int(gd["id"])))


## The seeds a garden offers: its own flowers and every earlier garden's.
func seeds_for(g: int) -> Array:
	return flowers().filter(func(f: Dictionary) -> bool: return int(f["garden"]) <= g)


## Plants a seed in an empty plot. Returns true if planted.
func plant(g: int, p: int, flower_id: String) -> bool:
	if not garden_open(g):
		return false
	var pl := plot(g, p)
	if pl.is_empty() or str(pl["flower"]) != "":
		return false
	var f := flower(flower_id)
	if f.is_empty() or int(f["garden"]) > g:
		return false
	pl["flower"] = flower_id
	var fills: Array = []
	for i in (f["petals"] as Array).size():
		fills.append(0)
	pl["fills"] = fills
	pl["bloomed"] = false
	events.append({"type": "planted", "garden": g, "plot": p, "flower": flower_id})
	return true


## Clears a bloomed plot for a new seed (the flower stays in the album).
func clear_plot(g: int, p: int) -> bool:
	var pl := plot(g, p)
	if pl.is_empty() or not bool(pl["bloomed"]):
		return false
	pl["flower"] = ""
	pl["fills"] = []
	pl["bloomed"] = false
	return true


func petals_grown(pl: Dictionary) -> int:
	var n := 0
	for v in pl.get("fills", []):
		if int(v) >= need():
			n += 1
	return n


## 0 seed, 1 sprout, 2 bud, 3 bloom (the three growth stages).
func stage(pl: Dictionary) -> int:
	if str(pl.get("flower", "")) == "":
		return 0
	if bool(pl.get("bloomed", false)):
		return 3
	var total := (pl.get("fills", []) as Array).size()
	return 2 if petals_grown(pl) * 2 >= total else 1


# ---- feeding -----------------------------------------------------------------------------------

func active() -> Dictionary:
	return s["active"]


func set_active(g: int, p: int) -> bool:
	var pl := plot(g, p)
	if pl.is_empty() or str(pl["flower"]) == "" or bool(pl["bloomed"]):
		return false
	s["active"] = {"garden": g, "plot": p}
	# drops already waiting go straight to the new plant
	for c in colors():
		var id := str(c["id"])
		var have := int(s["wallet"].get(id, 0))
		if have > 0:
			s["wallet"][id] = 0
			_feed_plot(g, p, id, have)
	return true


func active_plot() -> Dictionary:
	var a := active()
	if a.is_empty():
		return {}
	return plot(int(a["garden"]), int(a["plot"]))


## Colour drops from a pop. They fill the plant being fed; whatever it can't use waits in the wallet.
func feed(color_id: String, n: int) -> void:
	if n <= 0 or color(color_id).is_empty():
		return
	var a := active()
	if a.is_empty():
		s["wallet"][color_id] = int(s["wallet"].get(color_id, 0)) + n
		return
	_feed_plot(int(a["garden"]), int(a["plot"]), color_id, n)


func _feed_plot(g: int, p: int, color_id: String, n: int) -> void:
	var pl := plot(g, p)
	var left := n
	if not pl.is_empty() and str(pl["flower"]) != "" and not bool(pl["bloomed"]):
		var petals: Array = flower(str(pl["flower"]))["petals"]
		var fills: Array = pl["fills"]
		for i in petals.size():
			if left <= 0:
				break
			if str(petals[i]) != color_id or int(fills[i]) >= need():
				continue
			var take := mini(left, need() - int(fills[i]))
			fills[i] = int(fills[i]) + take
			left -= take
			if int(fills[i]) >= need():
				events.append({"type": "petal", "garden": g, "plot": p, "petal": i, "color": color_id})
		if petals_grown(pl) >= petals.size():
			_bloom(g, p)
	if left > 0:
		s["wallet"][color_id] = int(s["wallet"].get(color_id, 0)) + left


func _bloom(g: int, p: int) -> void:
	var pl := plot(g, p)
	if bool(pl["bloomed"]):
		return
	pl["bloomed"] = true
	var fid := str(pl["flower"])
	var first := not (s["album"] as Array).has(fid)
	if first:
		(s["album"] as Array).append(fid)
	events.append({"type": "bloom", "garden": g, "plot": p, "flower": fid, "new": first})
	s["active"] = {}
	if garden_done(g) and garden_open(g + 1) and not (s["opened"] as Array).has(g + 1):
		(s["opened"] as Array).append(g + 1)
		events.append({"type": "garden_open", "garden": g + 1})


## What a petal still needs, for the meters ("hidden resource math" shown plainly).
func petal_left(pl: Dictionary, i: int) -> int:
	return maxi(0, need() - int((pl.get("fills", []) as Array)[i]))


func discovered(fid: String) -> bool:
	return (s["album"] as Array).has(fid)


# ---- the daily picture -------------------------------------------------------------------------

## Today's colour for the local, non-competitive daily picture (the same all day, from the date alone).
func daily_color(date: String) -> String:
	var n := 0
	for ch in date:
		n = (n * 31 + ch.unicode_at(0)) % 100003
	return str(colors()[n % colors().size()]["id"])


func daily_target() -> int:
	return int(db["tuning"]["daily_target"])


func daily_progress(date: String) -> int:
	return int(s["daily"].get("popped", 0)) if str(s["daily"].get("date", "")) == date else 0


## Bubbles popped today: today's colour counts towards the daily picture (a stamp in the album, once a day).
func count_daily(date: String, color_id: String, n: int) -> bool:
	if str(s["daily"].get("date", "")) != date:
		s["daily"] = {"date": date, "popped": 0}
	if color_id != daily_color(date):
		return false
	var before := int(s["daily"]["popped"])
	s["daily"]["popped"] = before + n
	if before < daily_target() and before + n >= daily_target() and not (s["stamps"] as Array).has(date):
		(s["stamps"] as Array).append(date)
		events.append({"type": "stamp", "date": date, "color": color_id})
		return true
	return false


# ---- the board ---------------------------------------------------------------------------------

func board() -> BubbleBoard:
	var b: Dictionary = db["board"]
	return BubbleBoard.new(int(b["cols"]), int(b["rows"]), int(b["min_cluster"]), s["board"])


## The board for the plant being fed: kept if it uses this garden's colours, else a fresh one.
func board_for_active() -> BubbleBoard:
	var bd := board()
	var a := active()
	var g := int(a.get("garden", 1))
	var want: Array = garden(g).get("colors", ["pink", "aqua", "lavender"])
	if not bd.valid() or bd.s["colors"] != want:
		bd.fresh(want, int(s["boards_made"]) * 9973 + 17)
		s["boards_made"] = int(s["boards_made"]) + 1
	return bd


# ---- repair ------------------------------------------------------------------------------------

func repair() -> void:
	for key in ["plots", "wallet", "active", "board", "daily"]:
		if typeof(s.get(key)) != TYPE_DICTIONARY:
			s[key] = {}
	for key in ["album", "stamps", "opened"]:
		if typeof(s.get(key)) != TYPE_ARRAY:
			s[key] = []
	for gd in gardens():
		var g := str(int(gd["id"]))
		if typeof(s["plots"].get(g)) != TYPE_ARRAY:
			s["plots"][g] = []
		var ps: Array = s["plots"][g]
		while ps.size() < int(gd["plots"]):
			ps.append({})
		while ps.size() > int(gd["plots"]):
			ps.pop_back()
		for i in ps.size():
			if typeof(ps[i]) != TYPE_DICTIONARY:
				ps[i] = {}
			_repair_plot(ps[i], int(gd["id"]))
	for key in (s["plots"] as Dictionary).keys():
		if garden(int(str(key))).is_empty() if str(key).is_valid_int() else true:
			s["plots"].erase(key)
	for c in (s["wallet"] as Dictionary).keys():
		var v: Variant = s["wallet"][c]
		if color(str(c)).is_empty() or not (typeof(v) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(v)) or int(v) < 0:
			s["wallet"].erase(c)
		else:
			s["wallet"][c] = int(v)
	var album: Array = []
	for fid in s["album"]:
		if not flower(str(fid)).is_empty() and not album.has(str(fid)):
			album.append(str(fid))
	(s["album"] as Array).assign(album)
	var stamps: Array = []
	for d in s["stamps"]:
		if typeof(d) == TYPE_STRING and str(d).length() == 10 and not stamps.has(d):
			stamps.append(d)
	(s["stamps"] as Array).assign(stamps)
	var opened: Array = []
	for g2 in s["opened"]:
		if typeof(g2) in [TYPE_INT, TYPE_FLOAT] and garden_open(int(g2)) and not opened.has(int(g2)):
			opened.append(int(g2))
	(s["opened"] as Array).assign(opened)
	var a: Dictionary = s["active"]
	if not a.is_empty():
		var pl := plot(int(a.get("garden", 0)) if typeof(a.get("garden")) in [TYPE_INT, TYPE_FLOAT] else 0, int(a.get("plot", -1)) if typeof(a.get("plot")) in [TYPE_INT, TYPE_FLOAT] else -1)
		if pl.is_empty() or str(pl["flower"]) == "" or bool(pl["bloomed"]) or not garden_open(int(a["garden"])):
			a.clear()
		else:
			a["garden"] = int(a["garden"])
			a["plot"] = int(a["plot"])
	if not (typeof(s["daily"].get("date")) == TYPE_STRING and typeof(s["daily"].get("popped")) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(s["daily"]["popped"])) and int(s["daily"]["popped"]) >= 0):
		s["daily"] = {}
	if not (typeof(s.get("boards_made")) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(s["boards_made"])) or int(s["boards_made"]) < 0:
		s["boards_made"] = 0
	s["boards_made"] = int(s["boards_made"])


func _repair_plot(pl: Dictionary, g: int) -> void:
	var fid := str(pl.get("flower", "")) if typeof(pl.get("flower")) == TYPE_STRING else ""
	var f := flower(fid)
	if fid != "" and (f.is_empty() or int(f["garden"]) > g):
		fid = ""
	pl["flower"] = fid
	if fid == "":
		pl["fills"] = []
		pl["bloomed"] = false
		return
	var petals: Array = f["petals"]
	var fills: Array = []
	var raw: Variant = pl.get("fills")
	for i in petals.size():
		var v: Variant = (raw as Array)[i] if typeof(raw) == TYPE_ARRAY and i < (raw as Array).size() else 0
		fills.append(clampi(int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)) else 0, 0, need()))
	pl["fills"] = fills
	var all_full := petals_grown(pl) >= petals.size()
	pl["bloomed"] = all_full
	if all_full and not (s.get("album", []) as Array).has(fid) and typeof(s.get("album")) == TYPE_ARRAY:
		(s["album"] as Array).append(fid)
