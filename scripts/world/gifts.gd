class_name Gifts
extends RefCounted
## What an Endless descent has given the prince, and what it offers him next
## (docs/loop.md, "Gifts").
##
## Between two ruins he takes one of three. They change how he fights and never how he
## runs, jumps, falls or grabs, because every ruin is proved for those. They last until
## he dies: a death takes them all, unless one of them says otherwise.
##
## ## The same seed, the same offer
##
## The order they come in is drawn from the descent's first seed and the depth, and from
## nothing else. What he already has is passed over, so a descent played again with the
## same choices is offered the same things (GeneratedGame).
##
## This is the list and who holds what. What each one does in a fight is GiftRules'.

const SKIP := &"skip"
const TEMPER := &"temper"
const BITE := &"bite"
const HEEL := &"heel"
const MERCY := &"mercy"
const FEAST := &"feast"

## In no order a player sees. A new one goes on the end, or old seeds offer other things.
const ALL: Array[StringName] = [SKIP, TEMPER, BITE, HEEL, MERCY, FEAST]
const OFFERED := 3

const NAMES := {
	SKIP: "SKIPPING BLADE", TEMPER: "SHORT TEMPER", BITE: "BITING PARRY",
	HEEL: "SHARP HEEL", MERCY: "SECOND OPINION", FEAST: "GOOD APPETITE",
}
const WORDS := {
	SKIP: "CATCH YOUR OWN THROW",
	TEMPER: "TWO WAYS MAKE FURY",
	BITE: "A PARRY WOUNDS TOO",
	HEEL: "THE DIVE KICK WOUNDS",
	MERCY: "ONE FREE DEATH A RUIN",
	FEAST: "EXECUTIONS HEAL",
}
## Nine by nine, `#` lit: beside the name on the page, and in a corner of the ruin.
const MARKS := {
	SKIP: ["........#", ".......#.", "#.....#..", ".#...#...", "..#.#....", "...#.....",
		"#########", ".........", "........."],
	TEMPER: ["#...#...#", ".#..#..#.", "..#...#..", "....#....", "##.###.##", "....#....",
		"..#...#..", ".#..#..#.", "#...#...#"],
	BITE: ["#.......#", "##.....##", ".##...##.", "..##.##..", "...###...", "..##.##..",
		".##...##.", "###...###", ".#.....#."],
	HEEL: [".###.....", ".###.....", ".###.....", ".###.....", ".####....", ".#######.",
		".########", ".##......", ".#......."],
	MERCY: ["...###...", "..#...#..", "...###...", ".........", "...###...", "..#####..",
		".#######.", ".#######.", "........."],
	FEAST: [".##...##.", "####.####", "#########", "#########", ".#######.", "..#####..",
		"...###...", "....#....", "........."],
}

var _held: Array[StringName] = []
var _forgiven := false


func has(gift: StringName) -> bool:
	return _held.has(gift)


func held() -> Array[StringName]:
	return _held


func take(gift: StringName) -> void:
	if ALL.has(gift) and not _held.has(gift):
		_held.append(gift)


## What is offered on the way down to ruin `depth`: at most three, none he has.
func offer(first_seed: int, depth: int) -> Array[StringName]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([first_seed, depth, "gifts"])
	var left := ALL.duplicate()
	var out: Array[StringName] = []
	while not left.is_empty() and out.size() < OFFERED:
		var next: StringName = left.pop_at(rng.randi_range(0, left.size() - 1))
		if not has(next):
			out.append(next)
	return out


## A new ruin: its first death can be forgiven again.
func enter_ruin() -> void:
	_forgiven = false


## He died. True when that is forgiven; if not, everything is gone.
func death() -> bool:
	if has(MERCY) and not _forgiven:
		_forgiven = true
		return true
	_held.clear()
	return false


## The mark of `gift` with its top left at `at`, a unit a pixel, over its own shadow.
static func draw_mark(into: CanvasItem, gift: StringName, at: Vector2, colour: Color) -> void:
	for pass_no: int in 2:
		var ink := colour if pass_no == 1 else Palette.with_alpha(Palette.ink, 0.7 * colour.a)
		var from := at.round() + (Vector2.ZERO if pass_no == 1 else Vector2.ONE)
		var rows: Array = MARKS[gift]
		for y: int in rows.size():
			for x: int in String(rows[y]).length():
				if rows[y][x] == "#":
					into.draw_rect(Rect2(from + Vector2(x, y), Vector2.ONE), ink)
