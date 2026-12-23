extends GutTest
## The limits of the public relay, without a socket and without waiting.

const ID := 7

var guard: RelayGuard


func before_each() -> void:
	guard = RelayGuard.new()
	guard.arrive(ID, 0.0)


func test_a_duel_never_runs_out_of_its_allowance() -> void:
	guard.put(ID, RelayGuard.Place.DUEL, 0.0)
	guard.arrive(8, 0.0)
	for frame: int in 60 * 600:
		var now := frame / 60.0
		var fine := guard.spend(ID, 24, now)
		if frame % 2 == 0:
			fine = fine and guard.spend(8, 300, now)
		if frame % 20 == 0:
			fine = fine and guard.spend(ID, 14, now) and guard.spend(ID, 14, now)
		if not fine:
			fail_test("cut off after %.1f seconds of fighting" % now)
			return
	pass_test("ten minutes of both seats")


func test_all_that_piled_up_behind_a_lost_packet_is_let_through() -> void:
	var held := RelayGuard.SILENCE_SECONDS - 1.0
	for i: int in int(held * 63.0):
		assert_true(guard.spend(ID, 24, held), "guest message %d" % i)
	guard.arrive(8, 0.0)
	for i: int in int(held * 33.0):
		assert_true(guard.spend(8, 300, held), "host message %d" % i)


func test_a_flood_of_messages_ends_within_seconds() -> void:
	assert_between(_seconds_until_cut(1000, 2), 0.1, 3.0)


func test_a_flood_of_bytes_ends_within_seconds() -> void:
	assert_between(_seconds_until_cut(60, RelayGuard.MAX_MESSAGE_BYTES), 0.1, 3.0)


func _seconds_until_cut(a_second: int, size: int) -> float:
	for i: int in a_second * 20:
		if not guard.spend(ID, size, float(i) / a_second):
			return float(i) / a_second
	return INF


func test_one_message_too_long_is_enough() -> void:
	assert_true(guard.spend(ID, RelayGuard.MAX_MESSAGE_BYTES, 0.0))
	assert_false(guard.spend(ID, RelayGuard.MAX_MESSAGE_BYTES + 1, 0.0))


func test_the_fifth_strike_is_the_last() -> void:
	for i: int in RelayGuard.STRIKES - 1:
		assert_true(guard.strike(ID), "strike %d" % (i + 1))
	assert_false(guard.strike(ID))


func test_who_takes_no_room_is_overdue_and_who_waits_in_one_is_not() -> void:
	guard.arrive(8, 0.0)
	guard.put(8, RelayGuard.Place.WAITING, 1.0)
	assert_eq(guard.overdue(RelayGuard.ROOMLESS_SECONDS), [] as Array[int])
	assert_eq(guard.overdue(RelayGuard.ROOMLESS_SECONDS + 0.1), [ID] as Array[int])
	assert_eq(guard.overdue(500.0), [ID] as Array[int])


func test_silence_in_a_duel_is_overdue_and_speaking_is_not() -> void:
	guard.arrive(8, 0.0)
	guard.put(ID, RelayGuard.Place.DUEL, 10.0)
	guard.put(8, RelayGuard.Place.DUEL, 10.0)
	guard.spend(8, 24, 20.0)
	var late := 10.1 + RelayGuard.SILENCE_SECONDS
	assert_eq(guard.overdue(late), [ID] as Array[int])


func test_who_waits_for_a_duel_has_to_go_on_answering() -> void:
	guard.put(ID, RelayGuard.Place.LINE, 10.0)
	guard.spend(ID, 24, 20.0)
	assert_eq(guard.overdue(10.0 + RelayGuard.SILENCE_SECONDS), [] as Array[int])
	assert_eq(guard.overdue(10.1 + RelayGuard.SILENCE_SECONDS), [ID] as Array[int],
		"talking is not answering")
	guard.put(ID, RelayGuard.Place.LINE, 25.0)
	assert_eq(guard.overdue(39.0), [] as Array[int])


func test_places_in_the_line_run_out() -> void:
	for i: int in RelayGuard.WAITS:
		assert_true(guard.ask_to_wait(ID), "place %d" % (i + 1))
	assert_false(guard.ask_to_wait(ID))
	assert_false(guard.ask_to_wait(99), "nor for somebody who is not there")


func test_talking_without_a_room_does_not_buy_time() -> void:
	guard.spend(ID, 24, 10.0)
	assert_eq(guard.overdue(RelayGuard.ROOMLESS_SECONDS + 0.1), [ID] as Array[int])


func test_there_is_a_last_place() -> void:
	for i: int in RelayGuard.MAX_CONNECTIONS - 1:
		guard.arrive(100 + i, 0.0)
	assert_eq(guard.connected(), RelayGuard.MAX_CONNECTIONS)
	assert_false(guard.arrive(9, 0.0))
	assert_false(guard.knows(9))
	guard.forget(ID)
	assert_true(guard.arrive(9, 0.0), "and somebody leaving frees it")
