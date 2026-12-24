extends GutTest
## When a duel says on the screen that its two sides disagree: when they go on doing it,
## and not for the one snapshot in thousands that the next one puts right. The owner saw
## SIMULATIONS DIVERGED across a whole match that ran cleanly.

var _session: NetSession


func before_each() -> void:
	_session = NetSession.new()
	_session.duel = DuelMatch.new()
	_session.duel.frame = 1000


func after_each() -> void:
	_session.duel.free()


func _disagree(frames: Array) -> void:
	for frame: int in frames:
		_session._count_desync(frame)
		_session.duel.frame = frame


func test_a_few_that_heal_are_counted_and_not_said() -> void:
	_disagree([466, 468, 470, 474, 2270])
	assert_eq(_session.desync_count, 5, "the log has them")
	assert_false(_session.is_diverged())
	assert_does_not_have(_session.status_line().split(" "), "DESYNC")


func test_many_far_apart_are_not_one_fault() -> void:
	_disagree(range(100, 4000, 100))
	assert_gt(_session.desync_count, NetSession.DESYNC_LASTS)
	assert_false(_session.is_diverged())


func test_one_that_lasts_is_said_and_then_forgotten() -> void:
	_disagree(range(500, 500 + 2 * NetSession.DESYNC_LASTS, 2))
	assert_true(_session.is_diverged(), "every snapshot disagrees: a fault")
	assert_string_contains(_session.status_line(), "DESYNC")
	_session.duel.frame += NetSession.DESYNC_FORGOTTEN + 1
	assert_false(_session.is_diverged(), "a second of peace, and it is over")
