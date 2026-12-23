# Secrets

**Everything on this page is a spoiler.** The game never lists any of it, the
README and the public page say only that there is something to find, and the one
place in the game that keeps count has to be found first.

Each is recorded in `scripts/core/deeds.gd` and has an object in the cabinet
(`scripts/ui/cabinet_shelf.gd`). `tests/unit/test_cabinet.gd` fails for a secret
that has none.

![The cat, the door, the shelf, the obituaries, and tea](cabinet.png)

| Object | The secret | How |
|---|---|---|
| A key | **The cabinet** | On the title screen, hold LEFT until SWORDKNIGHTS has slid aside. JUMP turns the cabinet round: OBITUARIES, every way you have died, counted. |
| A helmet | **Gerald, home** | Chapter I, BLOOD at BRUTAL: kill the talkative guard on the high terrace with a plunge, and kick his head back to his body, over the spikes and the cistern. He is a hat afterwards, and sees you off in later chapters. |
| A bucket | **Gerald, down the well** | The same head, into the cistern. |
| An egg | **The goose** | About one ruin in nine of ENDLESS has a plain door. UP goes through it. Beat what is inside, and it is a hat. |
| A sign | **The strike** | Finish a chapter without killing a guard. The next chapter's guards sit down until you hit one. |
| A small coffin | **The funeral** | Go on running at the doves in chapter III, or worse. After droppings and a stolen relic, by daylight, near the start of a chapter. |
| A feather | **Forgiveness** | Kneel (hold down) beside doves, or at the funeral, with a relic. |
| A horn | **Honk** | On the title screen: LEFT RIGHT LEFT LEFT RIGHT. Every blow honks until you say it again or close the game. |
| The letter S | **The cat** | Look at the title screen for a quarter of a minute on a Friday the 13th. |
| A cup | **Tea** | In a duel between two people, both do nothing for thirty seconds. |

## Rules for the next one

- It never changes the simulation of a duel, and no chapter needs it.
- It can be found by somebody who was not told: its hint is true, and something
  in the game points the way.
- It is recorded through `Deeds`, by a name declared there.
