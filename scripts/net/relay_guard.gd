class_name RelayGuard
extends RefCounted
## What one connection to the relay may do, and when it has done too much.
##
## The relay (scripts/net/rendezvous.gd) is the only part of the game that talks to
## people nobody chose. This holds its limits and nothing else: no socket and no
## clock. Every call is told the time, so a test can let ten minutes pass in none.
##
## THE ALLOWANCE IS SIZED FROM THE DUEL
## The busier seat in messages is the guest, about 63 small ones a second; the busier
## one in bytes is the host, about 8.5 kB a second. The rates below are more than
## double and nearly four times that. The burst is something else: TCP holds
## everything back behind a lost packet and then delivers it at once, so an honest
## player on a train arrives as a flood. A burst covers all that a duel can say in
## SILENCE_SECONDS, after which the player would have been given up on anyway.

## Everybody at once: 120 duels. Measured with tools/relay_load.gd: a hundred leave the
## relay quick, two hundred fill a processor core and everybody waits. One more turned
## away at the door is better than all of them slow.
const MAX_CONNECTIONS := 240
## The largest thing a duel sends is a snapshot, under 300 bytes.
const MAX_MESSAGE_BYTES := 4096
const MESSAGES_A_SECOND := 150.0
const MESSAGES_AT_ONCE := 1000.0
const BYTES_A_SECOND := 32.0 * 1024.0
const BYTES_AT_ONCE := 160.0 * 1024.0
## Wrong codes, and things said outside a room that are no message at all.
const STRIKES := 5
## To open or join a room after arriving, or after the last room closed.
const ROOMLESS_SECONDS := 15.0
## In a duel something is said sixty times a second. This long without a word is a
## player who is gone, whatever their connection says.
const SILENCE_SECONDS := 15.0
## Places in the line for a duel that one connection may ask for. The game asks once and
## dials again for the next; who asks again and again is paired and leaves, and each time
## a stranger's duel ends before it began.
const WAITS := 3

enum Place {
	NOWHERE, ## no room: has ROOMLESS_SECONDS to find one
	WAITING, ## alone in a room, which has an expiry of its own
	LINE, ## waiting for a stranger: has to keep answering (WaitingLine)
	DUEL, ## in a full room: has to keep talking
}

var _known := {} # connection id -> Record


class Record:
	var place := Place.NOWHERE
	var since := 0.0 ## when it came to this place, or last spoke in a duel
	var messages := MESSAGES_AT_ONCE
	var bytes := BYTES_AT_ONCE
	var filled := 0.0
	var strikes := 0
	var waits := 0


## False when there is no room for one more; it is then not remembered either.
func arrive(id: int, now: float) -> bool:
	if _known.size() >= MAX_CONNECTIONS:
		return false
	var record := Record.new()
	record.since = now
	record.filled = now
	_known[id] = record
	return true


func forget(id: int) -> void:
	_known.erase(id)


func knows(id: int) -> bool:
	return _known.has(id)


func connected() -> int:
	return _known.size()


## Takes one message out of the allowance. False when there was not enough left.
func spend(id: int, size: int, now: float) -> bool:
	var record: Record = _known.get(id)
	if record == null or size > MAX_MESSAGE_BYTES:
		return false
	var passed := maxf(now - record.filled, 0.0)
	record.filled = now
	record.messages = minf(record.messages + passed * MESSAGES_A_SECOND, MESSAGES_AT_ONCE) - 1.0
	record.bytes = minf(record.bytes + passed * BYTES_A_SECOND, BYTES_AT_ONCE) - size
	if record.place == Place.DUEL:
		record.since = now
	return record.messages >= 0.0 and record.bytes >= 0.0


## One wrong code, or one piece of rubbish. False when that was the last one allowed.
func strike(id: int) -> bool:
	var record: Record = _known.get(id)
	if record == null:
		return false
	record.strikes += 1
	return record.strikes < STRIKES


## One more place in the line. False when that connection has had all of its own.
func ask_to_wait(id: int) -> bool:
	var record: Record = _known.get(id)
	if record == null:
		return false
	record.waits += 1
	return record.waits <= WAITS


func put(id: int, place: Place, now: float) -> void:
	var record: Record = _known.get(id)
	if record != null:
		record.place = place
		record.since = now


## Everybody whose time is up.
func overdue(now: float) -> Array[int]:
	var out: Array[int] = []
	for id: int in _known:
		var record: Record = _known[id]
		var limit := INF
		if record.place == Place.NOWHERE:
			limit = ROOMLESS_SECONDS
		elif record.place == Place.DUEL or record.place == Place.LINE:
			limit = SILENCE_SECONDS
		if now - record.since > limit:
			out.append(id)
	return out
