class_name WaitingLine
extends RefCounted
## Who is waiting at the relay for a duel with anybody, and which two are next.
##
## Like RelayGuard this has no socket and no clock: the relay (scripts/net/rendezvous.gd)
## sends the marks and says what time it is, so a test can let ten minutes pass in none.
##
## A MARK, SENT BACK
## A waiting player is sent a number and sends it straight back, a few times at once and
## then about once a second. That one exchange answers three questions: whether anybody is
## still there, how long the way to them is, and how much that differs from one time to
## the next. Somebody whose phone went into a pocket stops answering and is not paired
## with a stranger who would then look at nothing; RelayGuard cuts them off soon after.
##
## WHO IS PAIRED
## The two who have waited longest of those who are measured, answering, and speak the
## same version of the protocol. Versions are never mixed: two of them would refuse each
## other in their handshake, again and again.
##
## WHO HOSTS
## The one with the steadier connection: whose round trips differ least. Not the quicker
## one. A message goes from seat to relay to seat whoever hosts, so the way is as long
## either way round, but a host whose line comes and goes sends the state of the whole
## duel in lumps.

## Round trips known before anybody is paired, and kept after that.
const TRIPS := 5
## An answer older than this is not one: the relay asks about once a second.
const FRESH_SECONDS := 4.0
## As long as a room stays open for a friend.
const LONGEST_SECONDS := 600.0

var _waiting := {} # connection id -> Waiter, the longest wait first


class Waiter:
	var version := 0
	var since := 0.0
	var mark := 0 ## the one not answered yet, or 0
	var asked := 0.0
	var answered := 0.0
	var trips: Array[float] = []

	## How much the way there and back differs, in seconds.
	func unsteadiness() -> float:
		return trips.max() - trips.min()


func join(id: int, version: int, now: float) -> void:
	var waiter := Waiter.new()
	waiter.version = version
	waiter.since = now
	_waiting[id] = waiter


func leave(id: int) -> void:
	_waiting.erase(id)


func has(id: int) -> bool:
	return _waiting.has(id)


func size() -> int:
	return _waiting.size()


func asked(id: int, mark: int, now: float) -> void:
	var waiter: Waiter = _waiting[id]
	waiter.mark = mark
	waiter.asked = now


## False when that was not the mark this player was sent.
func answer(id: int, mark: int, now: float) -> bool:
	var waiter: Waiter = _waiting[id]
	if mark == 0 or mark != waiter.mark:
		return false
	waiter.mark = 0
	waiter.answered = now
	waiter.trips.append(now - waiter.asked)
	if waiter.trips.size() > TRIPS:
		waiter.trips.remove_at(0)
	return true


func is_measured(id: int) -> bool:
	return (_waiting[id] as Waiter).trips.size() >= TRIPS


## Everybody who owes no answer, and so can be sent the next mark.
func unasked() -> Array[int]:
	var out: Array[int] = []
	for id: int in _waiting:
		if (_waiting[id] as Waiter).mark == 0:
			out.append(id)
	return out


func outstayed(now: float) -> Array[int]:
	var out: Array[int] = []
	for id: int in _waiting:
		if now - (_waiting[id] as Waiter).since > LONGEST_SECONDS:
			out.append(id)
	return out


## The next two, who hosts first; empty when there are none. They stay in the line until
## the relay has a room for them.
func next_pair(now: float) -> Array[int]:
	var first_of := {} # version -> connection id
	for id: int in _waiting:
		var waiter: Waiter = _waiting[id]
		if not is_measured(id) or now - waiter.answered > FRESH_SECONDS:
			continue
		if not first_of.has(waiter.version):
			first_of[waiter.version] = id
			continue
		var longer: int = first_of[waiter.version]
		if waiter.unsteadiness() < (_waiting[longer] as Waiter).unsteadiness():
			return [id, longer]
		return [longer, id]
	return []
