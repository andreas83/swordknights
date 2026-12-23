extends GutTest
## Who is paired with whom, and who hosts, without a socket and without waiting.

var line: WaitingLine


func before_each() -> void:
	line = WaitingLine.new()


## Joins and is measured: one round trip after another, ending at `until`.
func _measured(id: int, trips: Array[float], version: int = 1, until: float = 10.0) -> void:
	if not line.has(id):
		line.join(id, version, 0.0)
	for trip: float in trips:
		line.asked(id, 5, until - trip)
		assert_true(line.answer(id, 5, until))


func test_nobody_is_paired_before_being_measured() -> void:
	_measured(1, [0.1, 0.1, 0.1, 0.1, 0.1])
	_measured(2, [0.1, 0.1, 0.1, 0.1])
	assert_eq(line.next_pair(10.0), [] as Array[int])
	_measured(2, [0.1])
	assert_eq(line.next_pair(10.0).size(), 2)


func test_the_steadier_hosts_and_not_the_quicker() -> void:
	_measured(1, [0.02, 0.09, 0.02, 0.03, 0.02])
	_measured(2, [0.2, 0.21, 0.2, 0.2, 0.2])
	assert_eq(line.next_pair(10.0), [2, 1] as Array[int])


func test_of_two_as_steady_the_longer_wait_hosts() -> void:
	_measured(4, [0.5, 0.5, 0.5, 0.5, 0.5])
	_measured(3, [0.25, 0.25, 0.25, 0.25, 0.25])
	assert_eq(line.next_pair(10.0), [4, 3] as Array[int])


func test_a_bad_moment_long_ago_is_forgotten() -> void:
	_measured(1, [2.0, 0.25, 0.25, 0.25, 0.25])
	_measured(2, [0.25, 0.5, 0.25, 0.25, 0.25])
	assert_eq(line.next_pair(10.0), [2, 1] as Array[int])
	_measured(1, [0.25])
	assert_eq(line.next_pair(10.0), [1, 2] as Array[int])


func test_the_two_longest_waits_go_first() -> void:
	for id: int in [7, 5, 6]:
		_measured(id, [0.25, 0.25, 0.25, 0.25, 0.25])
	assert_eq(line.next_pair(10.0), [7, 5] as Array[int])
	line.leave(7)
	assert_eq(line.next_pair(10.0), [5, 6] as Array[int])


func test_only_the_same_version_is_a_pair() -> void:
	_measured(1, [0.25, 0.25, 0.25, 0.25, 0.25], 12)
	_measured(2, [0.25, 0.25, 0.25, 0.25, 0.25], 13)
	assert_eq(line.next_pair(10.0), [] as Array[int])
	_measured(3, [0.25, 0.25, 0.25, 0.25, 0.25], 13)
	assert_eq(line.next_pair(10.0), [2, 3] as Array[int])
	line.leave(3)
	_measured(4, [0.25, 0.25, 0.25, 0.25, 0.25], 12)
	assert_eq(line.next_pair(10.0), [1, 4] as Array[int], "past somebody who does not suit")


func test_an_old_answer_is_none() -> void:
	_measured(1, [0.25, 0.25, 0.25, 0.25, 0.25])
	_measured(2, [0.25, 0.25, 0.25, 0.25, 0.25], 1, 13.0)
	assert_eq(line.next_pair(10.0 + WaitingLine.FRESH_SECONDS).size(), 2)
	assert_eq(line.next_pair(10.1 + WaitingLine.FRESH_SECONDS), [] as Array[int])


func test_a_mark_is_answered_once_and_only_by_itself() -> void:
	line.join(1, 1, 0.0)
	assert_eq(line.unasked(), [1] as Array[int])
	line.asked(1, 9, 0.0)
	assert_eq(line.unasked(), [] as Array[int])
	assert_false(line.answer(1, 8, 0.1))
	assert_true(line.answer(1, 9, 0.1))
	assert_false(line.answer(1, 9, 0.1))
	assert_false(line.answer(1, 0, 0.1), "nothing asked is not a mark to answer")
	assert_eq(line.unasked(), [1] as Array[int])


func test_ten_minutes_is_the_longest_wait() -> void:
	line.join(1, 1, 0.0)
	line.join(2, 1, 1.0)
	assert_eq(line.outstayed(WaitingLine.LONGEST_SECONDS), [] as Array[int])
	assert_eq(line.outstayed(WaitingLine.LONGEST_SECONDS + 0.5), [1] as Array[int])
