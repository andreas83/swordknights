#!/usr/bin/env bash
# A real networked match between two operating-system processes, over localhost.
#
#     bash tests/net_live.sh
#
# Everything else under tests/ runs inside one engine. This does not: it starts
# the rendezvous relay and two independent headless Godot processes and makes
# them duel through real sockets. It is the only check that the transport, the
# relay, the room codes and the handshake actually work, as opposed to being
# individually correct.
#
# Five rounds of it:
#   1. DIRECT    one peer listens on a port, the other dials it
#   2. RELAY     both peers dial the relay; one opens a room, the other joins
#                by the four-letter code the first one printed
#   3. LOOKLESS  direct again, with a guest that sends no look -- byte for byte
#                the HELLO this build sends when it has no look to send
#   4. STRIP     direct again, the host on the Clockwork Well and the guest
#                starting on the Tug of War: the guest must end up on the
#                host's strip, and the duel then run on it without a desync
#   5. STRANGERS both look for a duel on the relay, knowing nothing of each
#                other: exactly one must be told to host
#
# In the first two, each peer sends a different chosen look in the handshake,
# and each must report the other's arriving intact: over a socket, and through
# the relay.
#
# Exits non-zero if either peer failed to connect, if the guest saw no
# authoritative verifications, if anything desynced, or if a look did not
# arrive as it was sent.

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-/usr/local/bin/godot}"
WORK="$(mktemp -d)"
RELAY_PORT="${RELAY_PORT:-45678}"
DIRECT_PORT="${DIRECT_PORT:-45679}"
OLD_PORT="${OLD_PORT:-45680}"
STRIP_PORT="${STRIP_PORT:-45681}"
FRAMES="${FRAMES:-300}"
# Two looks that are nobody's default, so a fallback cannot pass for arrival.
HOST_LOOK="figure=stick,outfit=saffron,skin=copper,hat=none"
GUEST_LOOK="figure=stick,outfit=wine,skin=umber,hat=none"
DEFAULT_LOOK="figure=stick,outfit=crimson,skin=crimson,hat=none"
fail=0

cleanup() {
  [ -n "${RELAY_PID:-}" ] && kill "$RELAY_PID" 2>/dev/null
  rm -rf "$WORK"
}
trap cleanup EXIT

peer() {  # peer <report-name> <args...>
  local name="$1"; shift
  "$GODOT" --headless --path "$ROOT" --script tests/net_live.gd -- \
    --frames "$FRAMES" --report "$WORK/$name.txt" "$@" \
    > "$WORK/$name.log" 2>&1
}

field() {  # field <report> <key>
  sed -n "s/^$2=//p" "$WORK/$1.txt" 2>/dev/null | head -1
}

expect() {  # expect <report> <key> <test> <value> <description>
  local actual; actual="$(field "$1" "$2")"
  if [ -z "$actual" ]; then
    echo "  FAIL  $5 — $1 wrote no '$2' (did it start?)"
    fail=1
    return
  fi
  if [ "$actual" -"$3" "$4" ] 2>/dev/null; then
    echo "  ok    $5 ($2=$actual)"
  else
    echo "  FAIL  $5 — $2=$actual, wanted $3 $4"
    fail=1
  fi
}

same() {  # same <report> <key> <wanted> <description>
  local actual; actual="$(field "$1" "$2")"
  if [ "$actual" = "$3" ]; then
    echo "  ok    $4 ($2=$actual)"
  else
    echo "  FAIL  $4 — $2=${actual:-<nothing>}, wanted $3"
    fail=1
  fi
}

looks() {  # looks <host-report> <guest-report>
  same "$1" sent_look "$HOST_LOOK" "host sent its look"
  same "$2" sent_look "$GUEST_LOOK" "guest sent its look"
  same "$2" got_look "$HOST_LOOK" "guest sees the host's look"
  same "$1" got_look "$GUEST_LOOK" "host sees the guest's look"
  same "$1" look_error "" "host dropped nothing"
  same "$2" look_error "" "guest dropped nothing"
}

judge() {  # judge <host-report> <guest-report>
  # "ran" counts frames spent actually duelling. Whichever peer reaches its
  # budget first exits, so the other is no longer running by the time it writes
  # its report; what matters is how far each one got.
  expect "$1" ran gt 100 "host duelled"
  expect "$2" ran gt 100 "guest duelled"

  expect "$1" snapshots_sent gt 0 "host broadcast state"
  expect "$2" snapshots_received gt 0 "guest received state"
  expect "$2" verifications gt 20 "guest reproduced the host's frames"
  expect "$2" desyncs eq 0 "guest saw no divergence"
  expect "$1" desyncs eq 0 "host saw no divergence"
  expect "$1" frames gt 100 "the duel actually advanced"
  echo "       host:  $(field "$1" transport) | corrections=$(field "$1" corrections) rtt=$(field "$1" rtt_ms)ms starved=$(field "$1" starved)"
  echo "       guest: $(field "$2" transport) | corrections=$(field "$2" corrections) rtt=$(field "$2" rtt_ms)ms"
}

echo "=== 1. direct connection on 127.0.0.1:$DIRECT_PORT ==="
peer direct_host --mode direct-host --port "$DIRECT_PORT" --look "$HOST_LOOK" &
HOST_PID=$!
sleep 3
peer direct_guest --mode direct-guest --url "ws://127.0.0.1:$DIRECT_PORT" \
  --look "$GUEST_LOOK" &
GUEST_PID=$!
wait "$HOST_PID" "$GUEST_PID"
judge direct_host direct_guest
looks direct_host direct_guest

echo
echo "=== 2. relayed by room code via 127.0.0.1:$RELAY_PORT ==="
"$GODOT" --headless --path "$ROOT" res://scenes/rendezvous.tscn -- \
  --port "$RELAY_PORT" > "$WORK/relay.log" 2>&1 &
RELAY_PID=$!
sleep 4
if ! grep -q "rendezvous listening" "$WORK/relay.log"; then
  echo "  FAIL  the relay did not start"
  sed -n '1,20p' "$WORK/relay.log"
  exit 1
fi
echo "  ok    relay listening"

peer room_host --mode room-host --url "ws://127.0.0.1:$RELAY_PORT" \
  --code-out "$WORK/code.txt" --look "$HOST_LOOK" &
HOST_PID=$!

CODE=""
for _ in $(seq 1 40); do
  sleep 0.5
  if [ -s "$WORK/code.txt" ]; then CODE="$(head -1 "$WORK/code.txt" | tr -d '\r\n')"; break; fi
done
if [ -z "$CODE" ]; then
  echo "  FAIL  the host never got a room code"
  sed -n '1,20p' "$WORK/room_host.log"
  kill "$HOST_PID" 2>/dev/null
  exit 1
fi
echo "  ok    room code is $CODE"

peer room_guest --mode room-guest --url "ws://127.0.0.1:$RELAY_PORT" --code "$CODE" \
  --look "$GUEST_LOOK" &
GUEST_PID=$!
wait "$HOST_PID" "$GUEST_PID"
judge room_host room_guest
looks room_host room_guest

echo
echo "=== 3. a guest from before the looks, direct on 127.0.0.1:$OLD_PORT ==="
peer old_host --mode direct-host --port "$OLD_PORT" --look "$HOST_LOOK" &
HOST_PID=$!
sleep 3
peer old_guest --mode direct-guest --url "ws://127.0.0.1:$OLD_PORT" --look none &
GUEST_PID=$!
wait "$HOST_PID" "$GUEST_PID"
judge old_host old_guest
same old_guest sent_look "none" "the guest sent no look at all"
same old_host got_fields 0 "the host received none"
same old_host look_error "" "which is not an error"
same old_host got_look "$DEFAULT_LOOK" "and shows the guest as the default"

echo
echo "=== 4. a host on another strip, direct on 127.0.0.1:$STRIP_PORT ==="
peer strip_host --mode direct-host --port "$STRIP_PORT" --look "$HOST_LOOK" --strip well &
HOST_PID=$!
sleep 3
peer strip_guest --mode direct-guest --url "ws://127.0.0.1:$STRIP_PORT" \
  --look "$GUEST_LOOK" --strip tug &
GUEST_PID=$!
wait "$HOST_PID" "$GUEST_PID"
judge strip_host strip_guest
same strip_host strip "well" "the host fought on its own strip"
same strip_guest strip "well" "the guest was moved onto the host's strip"

echo
echo "=== 5. two strangers looking for a duel via 127.0.0.1:$RELAY_PORT ==="
peer find_one --mode find --url "ws://127.0.0.1:$RELAY_PORT" --look "$HOST_LOOK" &
HOST_PID=$!
sleep 3
peer find_two --mode find --url "ws://127.0.0.1:$RELAY_PORT" --look "$GUEST_LOOK" &
GUEST_PID=$!
wait "$HOST_PID" "$GUEST_PID"
if [ "$(field find_one hosted)" = "true" ]; then
  FOUND_HOST=find_one; FOUND_GUEST=find_two
else
  FOUND_HOST=find_two; FOUND_GUEST=find_one
fi
same "$FOUND_HOST" hosted "true" "one of them hosted"
same "$FOUND_GUEST" hosted "false" "and the other did not"
judge "$FOUND_HOST" "$FOUND_GUEST"

echo
echo "  relay said:"
sed -n 's/^/       /p' "$WORK/relay.log" | grep "rendezvous" | head -8

echo
if [ "$fail" -eq 0 ]; then
  echo "PASS  net_live  (two processes: direct, relayed, a lookless guest, a strip, strangers)"
else
  echo "FAIL  net_live"
  for n in direct_host direct_guest room_host room_guest old_host old_guest \
      strip_host strip_guest find_one find_two; do
    [ -f "$WORK/$n.log" ] && { echo "--- $n ---"; tail -15 "$WORK/$n.log"; }
  done
fi
exit "$fail"
