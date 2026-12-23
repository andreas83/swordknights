class_name BodyGravity
extends RefCounted
## The pull on an adventure body this tick: `get_gravity()`, made safe to use.
##
## The engine works a body's gravity out during the physics step, so on the
## first tick after a body enters the tree `get_gravity()` still answers zero.
## Taken at its word, every spawned body would hang for one frame, and one
## frame is a unit the traversal grammar is counted in. Zero is therefore read
## as "not worked out yet" and answered with `Tuning.GRAVITY`, which is what
## `default_gravity` is generated from (tools/configure_project.gd).
##
## The engine is told of one gravity, the Earth's; another place (Realm) is that, scaled.
##
## A gravity Area2D is not felt here: the prince and the foes are on no
## collision layer, and the engine only pulls a body an area can see
## (docs/architecture.md, "Fixed timestep").
##
## Never for a duel fighter: this is engine-side state, which a rollback can
## neither save nor restore (docs/netplay.md). The duel has DuelTuning.gravity.


static func of(body: CharacterBody2D) -> float:
	var pull := body.get_gravity().y
	return Realm.gravity if is_zero_approx(pull) else pull * Realm.share()
