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
## ## Cursed
##
## Three of them give more than the others and take something for it. He carries one of
## those at the most, so no two add up, and a gift that would be worth nothing beside
## what he holds is not offered: quarrels().
##
## This is the list and who holds what. What each one does in a fight is GiftRules'.

const SKIP := &"skip"
const TEMPER := &"temper"
const BITE := &"bite"
const HEEL := &"heel"
const MERCY := &"mercy"
const FEAST := &"feast"
const SWEET := &"sweet"
const HUSH := &"hush"
const STRAW := &"straw"
const CROWN := &"crown"
const EDGE := &"edge"
const PURSE := &"purse"

## In no order a player sees. Another one in it changes what every seed offers.
const ALL: Array[StringName] = [SKIP, TEMPER, BITE, HEEL, MERCY, FEAST, SWEET, HUSH, STRAW,
	CROWN, EDGE, PURSE]
const CURSED: Array[StringName] = [CROWN, EDGE, PURSE]
## Of no use with one heart and no second one; and of none when every hit kills.
const NEED_HEARTS: Array[StringName] = [FEAST, STRAW]
const NEED_FURY: Array[StringName] = [TEMPER, FEAST, STRAW]
const OFFERED := 3

const NAMES := {
	SKIP: "SKIPPING BLADE", TEMPER: "TEMPERED BLADE", BITE: "BITING PARRY",
	HEEL: "SHARP HEEL", MERCY: "SECOND LIFE", FEAST: "BLOOD HARVEST",
	SWEET: "LODESTONE", HUSH: "BLOOD PRICE", STRAW: "LAST STAND",
	CROWN: "CURSED CROWN", EDGE: "CURSED EDGE", PURSE: "CURSED PURSE",
}
const WORDS := {
	SKIP: "CATCH YOUR OWN THROW",
	TEMPER: "EXECUTE AFTER 2 WAYS",
	BITE: "A PARRY WOUNDS TOO",
	HEEL: "THE DIVE KICK WOUNDS",
	MERCY: "ONE FREE DEATH A RUIN",
	FEAST: "EXECUTIONS HEAL",
	SWEET: "TEETH COME TO YOU",
	HUSH: "5 TEETH PAY FOR A HIT",
	STRAW: "EXECUTE AT ONE HEART",
	CROWN: "DOUBLE TEETH, 1 HEART",
	EDGE: "A HIT KILLS, YOU TOO",
	PURSE: "TEETH X2, NO TORCHES",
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
	SWEET: [".#######.", "#########", "#########", "#########", ".#######.", ".###.###.",
		".##...##.", ".##...##.", "..#...#.."],
	HUSH: ["...###...", "..#####..", "..#####..", "...###...", ".........", "#########",
		"#########", ".........", "#########"],
	STRAW: ["....#....", "...##....", "...###...", "..#####..", ".###.###.", ".##...##.",
		".##...##.", "..##.##..", "...###..."],
	CROWN: [".........", "#...#...#", "#...#...#", "##.###.##", "#########", "#########",
		".........", "#########", "........."],
	EDGE: ["....#....", "...###...", "...###...", "...###...", "...###...", "...###...",
		".#######.", "....#....", "...###..."],
	PURSE: ["..#...#..", "...###...", "....#....", "..#####..", ".#######.", "#########",
		"#########", "#########", ".#######."],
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


## Whether nobody would want `gift` beside `other`.
static func quarrels(gift: StringName, other: StringName) -> bool:
	if CURSED.has(gift) and CURSED.has(other):
		return true
	for pair: Array in [[gift, other], [other, gift]]:
		if pair[0] == CROWN and NEED_HEARTS.has(pair[1]):
			return true
		if pair[0] == EDGE and NEED_FURY.has(pair[1]):
			return true
	return false


func suits(gift: StringName) -> bool:
	for other: StringName in _held:
		if other == gift or quarrels(gift, other):
			return false
	return true


## What it does, in the money of the blood he has chosen (Teeth.noun()).
static func words(gift: StringName) -> String:
	return String(WORDS[gift]).replace("TEETH", Teeth.noun(2))


## What is offered on the way down to ruin `depth`: at most three, none he has
## or could not use.
func offer(first_seed: int, depth: int) -> Array[StringName]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([first_seed, depth, "gifts"])
	var left := ALL.duplicate()
	var out: Array[StringName] = []
	while not left.is_empty() and out.size() < OFFERED:
		var next: StringName = left.pop_at(rng.randi_range(0, left.size() - 1))
		if suits(next):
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


## The mark of `gift` with its top left at `at`, a unit a pixel, over its own shadow. A
## cursed one is cut out of a lit plate instead: that has to be seen before it is read.
static func draw_mark(into: CanvasItem, gift: StringName, at: Vector2, colour: Color) -> void:
	if CURSED.has(gift):
		into.draw_rect(Rect2(at.round() - Vector2.ONE, Vector2(11.0, 11.0)), colour)
		_draw_bits(into, gift, at.round(), Palette.ink)
		return
	for pass_no: int in 2:
		var ink := colour if pass_no == 1 else Palette.with_alpha(Palette.ink, 0.7 * colour.a)
		_draw_bits(into, gift, at.round() + (Vector2.ZERO if pass_no == 1 else Vector2.ONE), ink)


static func _draw_bits(into: CanvasItem, gift: StringName, from: Vector2, ink: Color) -> void:
	var rows: Array = MARKS[gift]
	for y: int in rows.size():
		for x: int in String(rows[y]).length():
			if rows[y][x] == "#":
				into.draw_rect(Rect2(from + Vector2(x, y), Vector2.ONE), ink)
