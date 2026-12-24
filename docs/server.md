# A server to meet on

**S1, S2 and S3 are built, and a relay is running since 2026-12-24.** Asked for by the owner on
2026-12-23: a server other players can connect to, and duel somebody, one against
one. How a duel travels between two machines is [`netplay.md`](netplay.md); this
page is about the third machine.

## What the player gets

DUEL, ONLINE, and then one of two things:

- **FIND A DUEL.** Wait, and be told how many others are on the relay. Somebody comes, a
  bell rings, the fight starts. Until then there is the computer to fight, from the
  first second for whoever wants it.
- **PLAY A FRIEND.** A four-letter code, as today, but without typing an address.

No account, no name, no chat. Without free text there is nobody to insult and
nothing to moderate.

## What the server is

**A relay, not a referee.** The fight goes on running on one of the two players'
machines, and the server passes its messages on (`scripts/net/rendezvous.gd`,
which exists and works). It costs almost nothing and is small enough to
reason about. The price: whoever hosts could cheat, and has no delay of their own. With no
ranking there is nothing to win by it. **A ranking would need a different
server**, one that runs the fights.

A duel sends about 8.5 kB/s one way and 0.7 kB/s the other. A hundred duels at once
are then about 0.9 MB/s in and as much out. The relay's own use of processor and
memory is measured below.

```
player A ──wss──┐
                ├── web server (certificate, limits per address) ── relay, local only
player B ──wss──┘
```

The web server in front holds the certificate, which a browser insists on, and is
the only thing the internet can reach.

## What protects it

Built in S1: `scripts/net/relay_guard.gd` holds the numbers, `scripts/net/rendezvous.gd`
acts on them, and whoever goes over one is cut off without a word.

| Against | Limit | Where |
|---|---|---|
| being reached past the web server | listens to this computer only, unless `--bind` says otherwise | relay |
| a flood | 150 messages and 32 kB a second, over double what a duel sends; bursts of 15 seconds' worth, because a bad line delivers in lumps | relay |
| one message too large | 4 kB; a snapshot is under 300 bytes | relay |
| too many at once | 240 connections, 120 duels | relay |
| guessing codes (29⁴, about 700,000) and rubbish | the fifth ends it | relay |
| arriving and doing nothing | 15 seconds to take a room, or a place in the line for a duel | relay |
| waiting for a duel and not being there | has to answer about once a second; 4 seconds without an answer is not paired, 15 is cut off | relay |
| waiting for ever | 10 minutes, as long as an empty room | relay |
| being paired and leaving, again and again | three places in the line to a connection; how often one address may connect is the web server's | relay, **S3** |
| falling silent in a duel | 15 seconds | relay |
| not reading | 32 kB unread | relay |
| a log an attacker can fill | one line of counts a minute, none when nothing happened | relay |
| many connections from one address | behind a web server the relay sees only that server | **the web server, S3** |

**Measured** with `tools/relay_load.gd`, relay and players on one computer. A hundred
duels beside floods, guessers and rubbish: nothing lost, nothing out of turn, half of all
messages through in 15 ms and 99 of 100 in 19, most of which is the measuring programs'
own frames. Two hundred: still nothing lost, but a whole processor core and 46 ms. So the
limit is 120. About 200 MB of memory.

**No password in the app.** Anything shipped in the app can be read out of it, so
it would stop nobody. The limits above are the protection.

## The sessions

**S1 — A relay that can stand in the open.** *Built 2026-12-23.* The table above, each limit with a
test seen to fail; a load tool that plays many duels at a relay on the same
computer, and the measured use. *Done when:* a peer that floods, stalls, guesses
or sends rubbish is gone within seconds and a duel beside it loses no frame.

**S2 — Find a duel.** *Built 2026-12-23.* Two new messages, WAIT and PAIRED. Only equal
`NetProtocol.VERSION` are paired, and the one with the steadier connection hosts.
The screen, its way back out, the computer to pass the time. *Done when:* two
instances that know nothing of each other fight on a local relay, and leaving at
any moment strands nobody. How it works is in [`netplay.md`](netplay.md#finding-a-duel).
Two things came out other than planned. The number shown is everybody on the relay and
not who is waiting, because two who wait are paired at once: that number would always
have been nought. And the computer is offered at once, not after 20 seconds.

**S3 — Put it up.** *Put up on 2026-12-24, at the owner's word; two phones on two networks
have still to play.* A
service with a user of its own, no rights, a ceiling on memory and processor, and
no access to anything else on the machine; the name and certificate; a page with
how to start, stop, update and remove it. Then the address goes into the app as the
default, and can be changed there. *Done when:* two phones on two different mobile
networks have played a match, and stopping the service leaves the machine as it was.

**S4 — Staying in it.** Fifteen seconds to come back after a lost connection,
rematch, and a delay shown as three bars before the fight.

**S5 — Two hundred milliseconds.** Rollback on the client's side, so that the other
fighter does not jump at a correction. A duel is decided in five frames, so this
is what makes strangers in different countries worth pairing. The largest of the
five; S1 to S4 are complete without it.

Updating: **a new protocol version cuts old apps off from new ones.** They are
told so in a room, and never paired by FIND A DUEL. The relay reads its own messages in any version, answers in the
same one and passes everything else on, so it need not change with the game.

## Running it

`wss://swordknight.moving-bytes.at/duel` is the app's default (`DuelLobby.DEFAULT_RELAY`).
Three files in `tools/server/`:

- `swordknights-relay.service`: a user that exists only while it runs, no writing, no network
  beyond this machine, at most 512 MB and one processor core.
- `nginx.conf`: the certificate, 20 connections and 30 new ones a minute to an address (an
  IPv6 line counts as one), no access log. `NAME` is the host name.
- `install.sh`: lays a commit under `/opt/swordknights-relay` and restarts the service.

```bash
GODOT_BIN=godot tools/server/install.sh        # install, or update to HEAD
journalctl -u swordknights-relay -f            # one line of counts a minute, if any
systemctl stop swordknights-relay              # off until the next boot
systemctl disable --now swordknights-relay     # off for good
```

The first time only, for the name and the certificate:

```bash
certbot certonly --webroot -w /var/www/html -d NAME --renew-hook "systemctl reload nginx"
sed "s/NAME/$name/g" tools/server/nginx.conf > /etc/nginx/sites-available/$name
ln -s ../sites-available/$name /etc/nginx/sites-enabled/ && nginx -t && systemctl reload nginx
```

An nginx that listens on one IPv6 address by name for its other sites needs that `listen`
line here too, or its default site answers instead. To remove everything: disable the
service, delete its unit, the site's two files and `/opt/swordknights-relay`, reload both,
and `certbot delete --cert-name NAME`.

The relay need not follow the game: it reads its own messages in any version. Update it
when `scripts/net/rendezvous.gd`, `relay_guard.gd` or `waiting_line.gd` change, or the engine.

**Seen on the day:** two copies of the game found each other through the public address and
fought 900 frames without a desync; the 21st connection from one address was refused, and
one that said nothing was cut off after 15 seconds.

## Privacy, kept with S3

- The server necessarily sees addresses. It keeps none: counts only in its own
  log, and the web server's log for this name switched off or cut short.
- `site/public/privacy.html` and the Google Play data form are changed **in the same
  release** as the default address, not after it.
- Two strangers never learn each other's address: both talk to the server only.
- It is offered to the public, so who runs it has to be named where the law asks.

## For the owner to decide

1. **Where it runs.** A computer that already does other work is free, and a fault
   or an attack there reaches that other work. A small rented one costs a few euros
   a month and can be thrown away. *Recommended: try it on the existing one with the
   ceilings of S3, for friends; rent one before the app is released to everybody.*
2. **The name** players connect to, for example `duel.` before a domain of yours.
3. **Before or after the seven designs.** *Recommended: S1 and S2 before them.*
4. **Ranking, ever?** If yes, say so before S2.
