class_name Swords
extends RefCounted
## The seven swords, and what each of them gives and takes (docs/loop.md, "The armoury").
##
## A sword is six numbers, and the plain one's are Tuning's own, so whoever never buys
## anything plays exactly the game there was. No number here is a speed, a height or a
## distance the prince moves: every level is proved for how he runs and jumps, and a sword
## must not be able to make that proof wrong. The live part of a swing is the same for all
## of them too, or a player would have to learn a guard seven times.
##
## What is owned and worn is Purse's to keep; what one looks like is SwordArt's.

const PLAIN := &"plain"
const RAPIER := &"rapier"
const FALCHION := &"falchion"
const CHAIN := &"chain"
const BREAKER := &"breaker"
const KATANA := &"katana"
const FLAMBERGE := &"flamberge"

## What two of them were before they were these: the same numbers under another name, and
## somebody has paid for them.
const ONCE := {&"cleaver": FALCHION, &"umbrella": BREAKER}

## In the order they lie in the armoury. `reach` in pixels before the body; `recover`
## seconds after a swing in which nothing else can be done, less than none for one that is
## ready sooner; `parry` how much longer the parry holds, and takes; `range` the flight of a
## throw; `home` it comes back by itself at once; `breaks` a swing at a raised shield opens
## it; `length` how long it is drawn.
const ALL := {
	PLAIN: {"name": "ARMING SWORD", "price": 0, "gives": "AN EVEN BALANCE",
		"takes": "NOTHING", "reach": Tuning.ATTACK_REACH, "recover": 0.0, "parry": 1.0,
		"range": Tuning.THROW_RANGE, "home": false, "breaks": false, "length": 1.1},
	RAPIER: {"name": "RAPIER", "price": 40, "gives": "A LONGER REACH",
		"takes": "A QUICK RECOVERY", "reach": 20.0, "recover": 0.16, "parry": 1.0,
		"range": Tuning.THROW_RANGE, "home": false, "breaks": false, "length": 1.45},
	FALCHION: {"name": "FALCHION", "price": 60, "gives": "A WAY PAST SHIELDS",
		"takes": "SOME OF THE REACH", "reach": 11.0, "recover": 0.0, "parry": 1.0,
		"range": Tuning.THROW_RANGE, "home": false, "breaks": true, "length": 1.0},
	CHAIN: {"name": "CHAIN BLADE", "price": 90, "gives": "A THROW THAT RETURNS",
		"takes": "HALF OF EVERY THROW", "reach": Tuning.ATTACK_REACH, "recover": 0.0,
		"parry": 1.0, "range": Tuning.THROW_RANGE * 0.5, "home": true, "breaks": false,
		"length": 1.3},
	BREAKER: {"name": "SWORDBREAKER", "price": 120, "gives": "A LONGER PARRY",
		"takes": "REACH, A QUICK GUARD", "reach": 11.0, "recover": 0.0, "parry": 1.5,
		"range": Tuning.THROW_RANGE, "home": false, "breaks": false, "length": 1.05},
	KATANA: {"name": "KATANA", "price": 150, "gives": "A QUICKER RECOVERY",
		"takes": "HALF OF EVERY THROW", "reach": Tuning.ATTACK_REACH, "recover": -0.045,
		"parry": 1.0, "range": Tuning.THROW_RANGE * 0.5, "home": false, "breaks": false,
		"length": 1.25},
	FLAMBERGE: {"name": "FLAMBERGE", "price": 180, "gives": "THE LONGEST REACH",
		"takes": "SPEED, PARRYING TIME", "reach": 24.0, "recover": 0.16, "parry": 0.6,
		"range": Tuning.THROW_RANGE, "home": false, "breaks": false, "length": 1.6},
}

var id := PLAIN
var reach: float = Tuning.ATTACK_REACH
var recover := 0.0
var parry := 1.0
var throw_range: float = Tuning.THROW_RANGE
var home := false
var breaks := false
var length: float = ALL[PLAIN]["length"]


## The sword called `which`, or the plain one.
static func make(which: StringName) -> Swords:
	var sword := Swords.new()
	if not ALL.has(which):
		return sword
	var row: Dictionary = ALL[which]
	sword.id = which
	sword.reach = row["reach"]
	sword.recover = row["recover"]
	sword.parry = row["parry"]
	sword.throw_range = row["range"]
	sword.home = row["home"]
	sword.breaks = row["breaks"]
	sword.length = row["length"]
	return sword


static func worn() -> Swords:
	return make(Purse.worn())


static func price(which: StringName) -> int:
	return int(ALL[which]["price"])


## The name an old save's sword goes by today.
static func now_called(which: StringName) -> StringName:
	return ONCE.get(which, which)
