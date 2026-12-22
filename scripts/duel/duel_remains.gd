class_name DuelRemains
extends Remains
## What comes off a duellist, and it follows the blow: HIGH takes the head, MID
## an arm or everything above the belt, LOW a leg. A pound on a fighter who is
## down takes the head. A thrown sword and a hazard take nothing: they kill in
## one piece.
##
## Fed by the match's record of its deaths, as the blood is (scripts/duel/
## gore.gd), and like it wiped when the host says there was none.

## Which part a death of `height` costs (MatchLedger.mark_heights; -1 for a blow
## that has none). `frame` picks between the two MID ones, so both peers agree.
static func part_for(height: int, frame: int) -> Severed.Part:
	match height:
		DuelTuning.Stance.HIGH, MatchLedger.POUNDED:
			return Severed.Part.HEAD
		DuelTuning.Stance.MID:
			return Severed.Part.HALF if posmod(hash(frame), 2) == 0 else Severed.Part.ARM
		DuelTuning.Stance.LOW:
			return Severed.Part.LEG
	return Severed.Part.NONE


func setup(strip: ZoneStrip) -> void:
	clear()
	kind_at = func(at: Vector2) -> Tiles.Kind:
		return strip.kind_at(floori(at.x / ZoneStrip.TILE), floori(at.y / ZoneStrip.TILE))


## The death of `fighter`, seat `victim`, at `at` on `frame`.
func take(fighter: Fighter, victim: int, at: Vector2, frame: int, blow: int,
		height: int) -> void:
	var part := part_for(height, frame)
	if part == Severed.Part.NONE or not Gore.is_brutal() or fighter == null:
		return
	var art := fighter.get_node_or_null("FighterArt") as FighterArt
	if art == null:
		return
	art.lost = part
	throw(LooseLimb.of(art, part, fighter.facing), part, at, float(signi(blow)), frame,
		Vector2i(frame, victim), frame)


## There was no such death: the piece is gone and the body whole.
func give_back(fighter: Fighter, victim: int, frame: int) -> void:
	if wipe(Vector2i(frame, victim)) == 0 or fighter == null:
		return
	var art := fighter.get_node_or_null("FighterArt") as FighterArt
	if art != null:
		art.lost = Severed.Part.NONE
