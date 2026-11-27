class_name GardenArt
extends RefCounted
## Soft pastel drawings: bubbles (each colour with its own shape mark, so
## colour is never the only clue - T03), colour drops, and the ten flowers in
## their three growth stages. A flower shows every petal: grown petals in
## full colour, waiting ones as pale outlines with a little meter of how full
## they are. Nothing flashes.


## The shape mark for a colour: heart, drop, star, sun or leaf.
static func mark(ci: CanvasItem, shape: String, c: Vector2, r: float, col: Color) -> void:
	match shape:
		"heart":
			Draw.heart(ci, c + Vector2(0, r * 0.05), r * 1.1, col)
		"drop":
			var pts := PackedVector2Array()
			for i in 17:
				var a := PI * i / 16.0
				pts.append(c + Vector2(cos(a) * r * 0.55, r * 0.25 + sin(a) * r * 0.55))
			pts.append(c + Vector2(0, -r * 0.75))
			ci.draw_colored_polygon(pts, col)
		"star":
			Draw.star(ci, c, r * 0.8, col, r * 0.36)
		"sun":
			ci.draw_circle(c, r * 0.38, col)
			for k in 8:
				var a := k * TAU / 8.0
				ci.draw_line(c + Vector2.from_angle(a) * r * 0.52, c + Vector2.from_angle(a) * r * 0.8, col, maxf(1.5, r * 0.14), true)
		"leaf":
			var pts2 := PackedVector2Array()
			for i in 13:
				var a := PI * i / 12.0
				pts2.append(c + Vector2(-r * 0.7 + r * 1.4 * i / 12.0, -sin(a) * r * 0.42))
			for i in range(12, -1, -1):
				var a2 := PI * i / 12.0
				pts2.append(c + Vector2(-r * 0.7 + r * 1.4 * i / 12.0, sin(a2) * r * 0.42))
			ci.draw_colored_polygon(pts2, col)
			ci.draw_line(c + Vector2(-r * 0.6, 0), c + Vector2(r * 0.6, 0), Draw.lighten(col, 0.4), maxf(1.0, r * 0.08), true)


## A bubble: a soft pastel ball with a highlight and its colour's shape mark.
static func bubble(ci: CanvasItem, color: Dictionary, c: Vector2, r: float, alpha: float = 1.0) -> void:
	var fill := Draw.alpha(Color(str(color["fill"])), alpha)
	var deep := Color(str(color["mark"]))
	ci.draw_circle(c + Vector2(0, r * 0.06), r, Draw.alpha(Draw.darken(Color(str(color["fill"])), 0.12), alpha))
	ci.draw_circle(c, r, fill)
	Draw.ring(ci, c, r * 0.97, Draw.alpha(Color(1, 1, 1, 0.7), alpha), maxf(1.5, r * 0.06), 32)
	mark(ci, str(color["shape"]), c + Vector2(0, r * 0.05), r * 0.62, Draw.alpha(deep, alpha))
	ci.draw_circle(c + Vector2(-r * 0.38, -r * 0.42), r * 0.18, Draw.alpha(Color(1, 1, 1, 0.75), alpha))


## A colour drop (in the wallet, flying to the plant).
static func drop(ci: CanvasItem, color: Dictionary, c: Vector2, r: float, alpha: float = 1.0) -> void:
	var fill := Draw.alpha(Color(str(color["fill"])), alpha)
	var pts := PackedVector2Array()
	for i in 17:
		var a := PI * i / 16.0
		pts.append(c + Vector2(cos(a) * r, r * 0.35 + sin(a) * r))
	pts.append(c + Vector2(0, -r * 1.35))
	ci.draw_colored_polygon(pts, fill)
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Draw.alpha(Color(str(color["mark"])), alpha), maxf(1.5, r * 0.12), true)
	mark(ci, str(color["shape"]), c + Vector2(0, r * 0.25), r * 0.6, Draw.alpha(Color(str(color["mark"])), alpha))


## A flower in a plot: `pl` is the plot ({"flower", "fills", "bloomed"}), `base` the soil point, `h` the full height.
static func plant(ci: CanvasItem, book: GardenBook, pl: Dictionary, base: Vector2, h: float, t: float, calm: bool, ghost: bool = false) -> void:
	var fid := str(pl.get("flower", ""))
	if fid == "":
		return
	var f := book.flower(fid)
	var stage := book.stage(pl)
	var sway := 0.0 if calm else sin(t * 1.3 + base.x * 0.01) * h * 0.02
	var stem_h: float = h * float([0.0, 0.42, 0.62, 0.74][stage])
	var top := base + Vector2(sway, -stem_h)
	var green := Color("6FAF6A") if not ghost else Color("C9C9C9")
	ci.draw_line(base, top, green, maxf(2.0, h * 0.04), true)
	# two leaves on the stem
	for sd in [-1.0, 1.0]:
		var lp := base.lerp(top, 0.4 if sd < 0 else 0.55)
		var leaf := PackedVector2Array()
		for i in 9:
			var k := i / 8.0
			leaf.append(lp + Vector2(sd * h * 0.16 * k, -h * 0.05 * sin(k * PI) - h * 0.04 * k))
		for i in range(8, -1, -1):
			var k2 := i / 8.0
			leaf.append(lp + Vector2(sd * h * 0.16 * k2, h * 0.03 * sin(k2 * PI) - h * 0.04 * k2))
		ci.draw_colored_polygon(leaf, green)
	# the head is there from the first day: pale petal outlines that fill with colour as each one grows,
	# so every full meter shows as a new petal at once (the signature moment)
	var head_r: float = h * 0.24 * float([0.0, 0.62, 0.85, 1.0][stage])
	_flower_head(ci, book, f, pl, top, head_r, t, calm, ghost)


## The flower's head: its petals around a centre, by style. Grown petals are full colour; others are pale outlines.
static func _flower_head(ci: CanvasItem, book: GardenBook, f: Dictionary, pl: Dictionary, c: Vector2, r: float, t: float, calm: bool, ghost: bool) -> void:
	var petals: Array = f["petals"]
	var fills: Array = pl.get("fills", [])
	var n := petals.size()
	var style := str(f.get("style", "daisy"))
	var open := 1.0 if bool(pl.get("bloomed", false)) else 0.8
	for i in n:
		var col := book.color(str(petals[i]))
		var grown := i < fills.size() and int(fills[i]) >= book.need()
		# grown: full pastel with a strong edge; still growing: near-white with a faint dotted-looking edge
		var fill := Color(str(col["fill"])) if grown and not ghost else Color(1, 1, 1, 0.92)
		var edge := Color(str(col["mark"])) if grown and not ghost else (Color("BBBBBB") if ghost else Draw.alpha(Color(str(col["mark"])), 0.35))
		var a := -PI / 2 + TAU * i / n
		match style:
			"tulip", "cup":
				var aa := -PI / 2 + (i - (n - 1) * 0.5) * 0.42
				var p := c + Vector2.from_angle(aa) * r * 0.55 * open
				_petal(ci, p, Vector2(r * 0.42, r * 0.78), aa + PI / 2, fill, edge)
			"bell":
				var p2 := c + Vector2(cos(a) * r * 0.75, sin(a) * r * 0.45 + r * 0.2)
				_petal(ci, p2, Vector2(r * 0.4, r * 0.5), 0.0, fill, edge)
			"star":
				var tip := c + Vector2.from_angle(a) * r * 1.15 * open
				var pts := PackedVector2Array([c + Vector2.from_angle(a - 0.32) * r * 0.32, tip, c + Vector2.from_angle(a + 0.32) * r * 0.32])
				ci.draw_colored_polygon(pts, fill)
				ci.draw_polyline(pts + PackedVector2Array([pts[0]]), edge, 2.0, true)
			"rose":
				var p3 := c + Vector2.from_angle(a + 0.3) * r * (0.35 + 0.08 * i) * open
				_petal(ci, p3, Vector2(r * 0.55, r * 0.4), a, fill, edge)
			"puff":
				var p4 := c + Vector2.from_angle(a) * r * 0.62 * open
				ci.draw_circle(p4, r * 0.42, fill)
				Draw.ring(ci, p4, r * 0.42, edge, 2.0, 20)
			_:
				var p5 := c + Vector2.from_angle(a) * r * 0.72 * open
				_petal(ci, p5, Vector2(r * 0.3, r * 0.55), a + PI / 2, fill, edge)
		# a little meter for a petal still growing
		if not grown and not ghost and i < fills.size() and int(fills[i]) > 0:
			var mp := c + Vector2.from_angle(a) * r * 0.75
			var k := float(fills[i]) / float(book.need())
			Draw.arc(ci, mp, r * 0.18, -PI / 2, -PI / 2 + TAU * k, Color(str(col["mark"])), maxf(2.0, r * 0.08))
	ci.draw_circle(c, r * 0.3, Color("F6D77C") if not ghost else Color("DDDDDD"))
	ci.draw_circle(c + Vector2(-r * 0.08, -r * 0.08), r * 0.1, Color(1, 1, 1, 0.6))


static func _petal(ci: CanvasItem, at: Vector2, radii: Vector2, rot: float, fill: Color, edge: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(at + Vector2(cos(a) * radii.x, sin(a) * radii.y).rotated(rot))
	ci.draw_colored_polygon(pts, fill)
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), edge, 2.0, true)


## The sprout's petal meters as a row of small dots (how many petals, and which have grown).
static func _meters(ci: CanvasItem, book: GardenBook, f: Dictionary, pl: Dictionary, at: Vector2, h: float, ghost: bool) -> void:
	var petals: Array = f["petals"]
	var fills: Array = pl.get("fills", [])
	var n := petals.size()
	for i in n:
		var col := book.color(str(petals[i]))
		var p := at + Vector2((i - (n - 1) * 0.5) * h * 0.09, 0)
		var grown := i < fills.size() and int(fills[i]) >= book.need()
		ci.draw_circle(p, h * 0.035, Color(str(col["fill"])) if grown and not ghost else Color(1, 1, 1, 0.8))
		Draw.ring(ci, p, h * 0.035, Color(str(col["mark"])), 1.5, 12)


## A seed packet for the tray: a paper packet with the flower's picture.
static func packet(ci: CanvasItem, book: GardenBook, f: Dictionary, rect: Rect2, t: float) -> void:
	Draw.rounded_rect(ci, rect, Color("F3E7D0"), 10.0)
	Draw.rounded_outline(ci, rect, Color("CDB894"), 10.0, 2.0)
	Draw.rounded_rect(ci, Rect2(rect.position + Vector2(6, 6), Vector2(rect.size.x - 12, 8)), Color("E2D2B2"), 4.0)
	var pl := {"flower": str(f["id"]), "fills": [], "bloomed": true}
	for i in (f["petals"] as Array).size():
		(pl["fills"] as Array).append(book.need())
	plant(ci, book, pl, rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 8), rect.size.y * 0.95, t, true)
