class_name Swords
extends RefCounted
## The five swords, and what each of them gives and takes (docs/loop.md, "The dentist").
##
## A sword is six numbers, and the plain one's are Tuning's own, so whoever never buys
## anything plays exactly the game there was. No number here is a speed, a height or a
## distance the prince moves: every level is proved for how he runs and jumps, and a sword
## must not be able to make that proof wrong. The live part of a swing is the same for all
## of them too, or a player would have to learn a guard five times.
##
## What is owned and worn is Purse's to keep; what one looks like is SwordArt's.

const PLAIN := &"plain"
const RAPIER := &"rapier"
const CLEAVER := &"cleaver"
const CHAIN := &"chain"
const UMBRELLA := &"umbrella"

## In the order they hang on the dentist's wall. `reach` in pixels before the body;
## `recover` seconds after a swing in which nothing else can be done; `parry` how much
## longer the parry holds, and takes; `range` the flight of a throw; `home` it comes back
## by itself at once; `breaks` a swing at a raised shield opens it.
const ALL := {
	PLAIN: {"name": "THE PLAIN ONE", "price": 0, "gives": "IT CAME WITH THE JOB",
		"takes": "NOTHING", "reach": Tuning.ATTACK_REACH, "recover": 0.0, "parry": 1.0,
		"range": Tuning.THROW_RANGE, "home": false, "breaks": false, "length": 1.0},
	RAPIER: {"name": "THE RAPIER", "price": 40, "gives": "REACHES FURTHER",
		"takes": "SLOW TO COME BACK", "reach": 20.0, "recover": 0.16, "parry": 1.0,
		"range": Tuning.THROW_RANGE, "home": false, "breaks": false, "length": 1.45},
	CLEAVER: {"name": "THE CLEAVER", "price": 60, "gives": "OPENS A SHIELD",
		"takes": "SHORT", "reach": 11.0, "recover": 0.0, "parry": 1.0,
		"range": Tuning.THROW_RANGE, "home": false, "breaks": true, "length": 0.85},
	CHAIN: {"name": "THE CHAIN SWORD", "price": 90, "gives": "COMES BACK BY ITSELF",
		"takes": "FLIES HALF AS FAR", "reach": Tuning.ATTACK_REACH, "recover": 0.0,
		"parry": 1.0, "range": Tuning.THROW_RANGE * 0.5, "home": true, "breaks": false,
		"length": 1.0},
	UMBRELLA: {"name": "THE UMBRELLA", "price": 120, "gives": "PARRIES FOR LONGER",
		"takes": "SHORT AND SLOW", "reach": 11.0, "recover": 0.0, "parry": 1.5,
		"range": Tuning.THROW_RANGE, "home": false, "breaks": false, "length": 1.1},
}

var id := PLAIN
var reach: float = Tuning.ATTACK_REACH
var recover := 0.0
var parry := 1.0
var throw_range: float = Tuning.THROW_RANGE
var home := false
var breaks := false
var length := 1.0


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
