# A server to meet on

**A plan. Nothing here is built or running.** Asked for by the owner on
2026-12-23: a server other players can connect to, and duel somebody, one against
one. How a duel travels between two machines is [`netplay.md`](netplay.md); this
page is about the third machine.

## What the player gets

DUEL, ONLINE, and then one of two things:

- **FIND A DUEL.** Wait, with a count of who else is waiting. Somebody comes, the
  fight starts. If nobody has come after 20 seconds, fight the computer meanwhile;
  the bell rings when somebody does.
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
memory has not been measured; S1 does that.

```
player A ──wss──┐
                ├── web server (certificate, limits per address) ── relay, local only
player B ──wss──┘
```

The web server in front holds the certificate, which a browser insists on, and is
the only thing the internet can reach.

## What the relay lacks today

| Missing | Why it matters | Where it goes |
|---|---|---|
| listens on every interface | it would be reachable past the web server | relay: `--bind`, local by default |
| no limit on messages per connection | one player can flood another | relay: a budget a second, then disconnected |
| no limit on connections in all | memory | relay: a fixed number |
| no limit per address | behind a web server the relay sees only that server | the web server |
| codes can be guessed: 29⁴, about 700,000 | walking into a friend's room | relay: few wrong codes, then disconnected |
| connections that never open or join a room | they stay for ever | relay: a deadline |
| no way to see whether it is well | nobody notices when it is down | relay: one line of counts a minute |
| prints one line for every arrival | the log grows with an attacker | relay: counts only |

**No password in the app.** Anything shipped in the app can be read out of it, so
it would stop nobody. The limits above are the protection.

## The sessions

**S1 — A relay that can stand in the open.** The table above, each limit with a
test seen to fail; a load tool that plays 200 duels at a relay on the same
computer, and the measured use. *Done when:* a peer that floods, stalls, guesses
or sends rubbish is gone within seconds and a duel beside it loses no frame.

**S2 — Find a duel.** Two new messages, WAIT and PAIRED. Only equal
`NetProtocol.VERSION` are paired, and the one with the steadier connection hosts.
The screen, its way back out, the computer to pass the time. *Done when:* two
instances that know nothing of each other fight on a local relay, and leaving at
any moment strands nobody.

**S3 — Put it up.** *Only after the owner has said yes to the questions below.* A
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
told so and never paired. The relay itself passes any version on, so it need
not change with the game.

## Privacy, before S3 goes live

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
