class_name LevelScribe
extends RefCounted
## What a world's generated level is written with: cells that say what stands in them, and
## the directives that go with them.
##
## A world has far more kinds of thing than the ASCII legend has letters for, so its levels
## declare their own (`;! mark a raft wide=5`). By hand one picks a letter; here a beat puts
## down the *words*, "raft wide=5", and the letters are given out when the level is written.
## What the legend has is put down as its own one character.
##
## Two things of the same words side by side would be read as one run. A beat that wants two
## says so with a number after a slash, "raft wide=5 /2", which only keeps them apart.
##
## Nothing here is random and nothing knows a world. A page can be written on its own and
## laid into another, turned round if it is read the other way (lay_in()).

const SOLID := "#"
const PLATFORM := "="
const SPIKES := "^"
const WATER := "~"
const SPAWN := "@"
const EXIT := "D"
const RELIC := "*"
const TORCH := "t"
const GUARD := "p"
const PLANK := ","
const TILE := 16.0

## Letters a level may declare for itself, those the legend has taken out.
const LETTERS := "NXMGJRPCTUWaeklmquy$<>()/+-?\"{}`\\"

var rows := 0
## The next empty column, and the row of the ground where the last beat left it.
var x := 0
var ground := 0
## Vector2i -> the words of what is in it.
var cells: Dictionary = {}
## Where a death can come back to, in the order they are met.
var torches: Array[Vector2i] = []
## How many rows deep the ground is, or 0 for all the way down.
var deep := 0
## `{cells: Rect2i, words: String}`: panels.
var panels: Array[Dictionary] = []
## `{cells: Rect2i, way: String, at: Vector2i}`: which way it is read.
var arrows: Array[Dictionary] = []
## Directives with no place in them.
var said := PackedStringArray()
var wires := 0


func _init(rows_high: int, at_row: int) -> void:
	rows = rows_high
	ground = at_row


func put(at: Vector2i, words: String) -> void:
	cells[at] = words


func fill(box: Rect2i, words: String) -> void:
	for y: int in range(box.position.y, box.end.y):
		for column: int in range(box.position.x, box.end.x):
			cells[Vector2i(column, y)] = words


func at(cell: Vector2i) -> String:
	return String(cells.get(cell, ""))


func erase(box: Rect2i) -> void:
	for y: int in range(box.position.y, box.end.y):
		for column: int in range(box.position.x, box.end.x):
			cells.erase(Vector2i(column, y))


## `wide` columns of stone from the ground's row down, and on past them.
func floor_on(wide: int) -> void:
	fill(Rect2i(x, ground, wide, deep if deep > 0 else rows - ground), SOLID)
	x += wide


## A name for a wire of its own, latched: what is done stays done.
func wire() -> String:
	wires += 1
	var called := "w%d" % wires
	said.append(";! channel %s latch" % called)
	return called


## Puts all of `other` down here with its left edge at column `column`; `turned` for a
## page that is read from right to left. Where it says something, it has the last word. Its
## wires are named after this one's if `wires` was handed on to it first.
func lay_in(other: LevelScribe, column: int, turned: bool = false) -> void:
	var last := column + other.x - 1
	var place := func(cell: Vector2i) -> Vector2i:
		return Vector2i(last - cell.x if turned else column + cell.x, cell.y)
	for cell: Vector2i in other.cells:
		cells[place.call(cell)] = other.cells[cell]
	for cell: Vector2i in other.torches:
		torches.append(place.call(cell))
	for panel: Dictionary in other.panels:
		var from := panel["cells"] as Rect2i
		var left: Vector2i = place.call(Vector2i(from.end.x - 1 if turned else from.position.x,
			from.position.y))
		panels.append({"cells": Rect2i(left, from.size), "words": panel["words"]})
	said.append_array(other.said)
	wires = maxi(wires, other.wires)


## The level as a file has it: `title`, the lines of `about` and then the rows.
func text(title: String, about: PackedStringArray) -> String:
	var out := PackedStringArray(["; " + title, ";"])
	for line: String in about:
		out.append("; " + line)
	out.append_array(said)
	if not torches.is_empty():
		var list := PackedStringArray()
		for cell: Vector2i in torches:
			list.append("%d,%d" % [cell.x, cell.y])
		out.append(";! torches " + " ".join(list))
	for panel: Dictionary in panels:
		out.append(";! panel %s %s" % [_span(panel["cells"]), panel["words"]])
	for arrow: Dictionary in arrows:
		var where: Vector2i = arrow["at"]
		out.append(";! arrow %s way=%s at=%d,%d" % [_span(arrow["cells"]), arrow["way"],
			where.x, where.y])
	var letters := _letters()
	for words: String in letters:
		out.append(";! mark %s %s" % [letters[words], words.get_slice(" /", 0)])
	for y: int in rows:
		var line := ""
		for column: int in x:
			var words := at(Vector2i(column, y))
			line += " " if words == "" else (words if words.length() == 1 else letters[words])
		# A row that is written, even with nothing in it: the sky is part of the level.
		out.append("." if line.strip_edges() == "" else line.rstrip(" "))
	return "\n".join(out) + "\n"


static func _span(box: Rect2i) -> String:
	return "x=%d-%d y=%d-%d" % [box.position.x, box.end.x - 1, box.position.y, box.end.y - 1]


## words -> the letter they get, in the order they are met from left to right.
func _letters() -> Dictionary:
	var met := cells.keys()
	met.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x or (a.x == b.x and a.y < b.y))
	var out := {}
	for cell: Vector2i in met:
		var words: String = cells[cell]
		if words.length() == 1 or out.has(words):
			continue
		if out.size() >= LETTERS.length():
			push_error("level scribe: more than %d kinds of thing in one level" % LETTERS.length())
			out[words] = " "
			continue
		out[words] = LETTERS[out.size()]
	return out
