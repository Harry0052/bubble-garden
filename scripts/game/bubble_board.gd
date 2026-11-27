class_name BubbleBoard
extends RefCounted
## The bubble board (BubbleGrid + ClusterFloodFill). A grid of coloured
## bubbles; tapping one finds its cluster - every same-coloured bubble joined
## to it up, down, left or right - by a flood fill that visits each cell once
## (T01). A cluster of three or more pops: its bubbles become colour drops,
## the bubbles above fall into the gaps, and new ones float in from the top. A
## smaller cluster just wiggles (nothing is used up). If no cluster of three
## is left anywhere, the board is reshuffled for free - the same bubbles,
## moved (T02). Nothing here depends on time. Random draws come from the
## board's own seed and counter, so a saved board carries on exactly.
## `s` is the board dictionary in the save, edited in place.

var cols: int
var rows: int
var min_cluster: int
var s: Dictionary
var events: Array[Dictionary] = []


func _init(p_cols: int, p_rows: int, p_min: int, state: Dictionary) -> void:
	cols = p_cols
	rows = p_rows
	min_cluster = p_min
	s = state


## Starts a fresh board with these colours (ids), with at least one cluster to pop.
func fresh(colors: Array, seed_value: int) -> void:
	s["colors"] = colors.duplicate()
	s["seed"] = seed_value
	s["draws"] = 0
	var cells: Array = []
	for i in cols * rows:
		cells.append(_draw())
	s["cells"] = cells
	if not has_move():
		reshuffle()


func color_count() -> int:
	return (s["colors"] as Array).size()


func color_id(c: int) -> String:
	return str(s["colors"][c]) if c >= 0 and c < color_count() else ""


func at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return -1
	return int(s["cells"][y * cols + x])


func _put(x: int, y: int, v: int) -> void:
	s["cells"][y * cols + x] = v


## A random colour index from the board's own seed and counter (resumable).
func _draw() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(s["seed"]), int(s["draws"])])
	s["draws"] = int(s["draws"]) + 1
	return rng.randi_range(0, color_count() - 1)


## Every cell of the cluster at (x, y), each exactly once (T01): an iterative flood fill with a visited set.
func cluster(x: int, y: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c := at(x, y)
	if c < 0:
		return out
	var seen := {}
	var stack: Array[Vector2i] = [Vector2i(x, y)]
	seen[Vector2i(x, y)] = true
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		out.append(p)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if not seen.has(q) and at(q.x, q.y) == c:
				seen[q] = true
				stack.append(q)
	return out


## Is there any cluster big enough to pop?
func has_move() -> bool:
	var seen := {}
	for y in rows:
		for x in cols:
			var p := Vector2i(x, y)
			if seen.has(p) or at(x, y) < 0:
				continue
			var cl := cluster(x, y)
			for q in cl:
				seen[q] = true
			if cl.size() >= min_cluster:
				return true
	return false


## One poppable cluster (for the gentle hint), or [] if none.
func a_move() -> Array[Vector2i]:
	var seen := {}
	for y in rows:
		for x in cols:
			var p := Vector2i(x, y)
			if seen.has(p) or at(x, y) < 0:
				continue
			var cl := cluster(x, y)
			for q in cl:
				seen[q] = true
			if cl.size() >= min_cluster:
				return cl
	return []


## A tap on (x, y). Returns {"ok": bool, "color": id, "cells": [...], "size": n, "fell": {cell: rows fallen}}.
func pop(x: int, y: int) -> Dictionary:
	var cl := cluster(x, y)
	var c := at(x, y)
	if cl.size() < min_cluster:
		events.append({"type": "too_small", "size": cl.size(), "cells": cl})
		return {"ok": false, "color": color_id(c), "cells": cl, "size": cl.size(), "fell": {}}
	for p in cl:
		_put(p.x, p.y, -1)
	var fell := _gravity()
	events.append({"type": "popped", "color": color_id(c), "size": cl.size()})
	if not has_move():
		reshuffle()
	return {"ok": true, "color": color_id(c), "cells": cl, "size": cl.size(), "fell": fell}


## Bubbles fall into the gaps; new ones fill from the top. Returns how far each final cell's bubble fell.
func _gravity() -> Dictionary:
	var fell := {}
	for x in cols:
		var stack: Array = []
		for y in range(rows - 1, -1, -1):
			if at(x, y) >= 0:
				stack.append([at(x, y), y])
		var y2 := rows - 1
		for item in stack:
			_put(x, y2, int(item[0]))
			if int(item[1]) != y2:
				fell[Vector2i(x, y2)] = y2 - int(item[1])
			y2 -= 1
		# new bubbles float in from just above the board, as many rows as are missing
		var missing := y2 + 1
		while y2 >= 0:
			_put(x, y2, _draw())
			fell[Vector2i(x, y2)] = missing
			y2 -= 1
	return fell


## No cluster to pop: the same bubbles, moved (no penalty, nothing lost - T02).
func reshuffle() -> void:
	var cells: Array = s["cells"]
	var before := cells.duplicate()
	var rng := RandomNumberGenerator.new()
	for attempt in 60:
		rng.seed = hash([int(s["seed"]), int(s["draws"]), attempt])
		for i in range(cells.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: Variant = cells[i]
			cells[i] = cells[j]
			cells[j] = tmp
		if has_move():
			s["draws"] = int(s["draws"]) + 1
			events.append({"type": "reshuffled", "kept_colors": true})
			return
	# (practically never) the same colours can't make a cluster: draw new ones until one appears
	for attempt in 200:
		for i in cells.size():
			cells[i] = _draw()
		if has_move():
			events.append({"type": "reshuffled", "kept_colors": false})
			return
	cells.assign(before)


func counts() -> Dictionary:
	var out := {}
	for v in s["cells"]:
		out[int(v)] = int(out.get(int(v), 0)) + 1
	return out


## Is a loaded board usable? Repairs what it can in place.
func valid() -> bool:
	if typeof(s.get("colors")) != TYPE_ARRAY or (s["colors"] as Array).size() < 2:
		return false
	if typeof(s.get("cells")) != TYPE_ARRAY or (s["cells"] as Array).size() != cols * rows:
		return false
	for i in (s["cells"] as Array).size():
		var v: Variant = s["cells"][i]
		if not (typeof(v) in [TYPE_INT, TYPE_FLOAT]) or int(v) < 0 or int(v) >= color_count():
			return false
		s["cells"][i] = int(v)
	for key in ["seed", "draws"]:
		if not (typeof(s.get(key)) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(s[key])):
			s[key] = 0
		s[key] = int(s[key])
	if not has_move():
		reshuffle()
	return true
