# Google Play listing

What to paste into the Play Console, and what to answer. The pictures are in
this directory.

| | |
| --- | --- |
| Package | `at.movingbytes.swordknight` (permanent after the first upload) |
| App name (30) | Swordknights |
| Category | Game, Action |
| Website | https://www.moving-bytes.at |
| Privacy policy | https://andreas83.github.io/swordknights/privacy.html |
| App icon | `icon-512.png` |
| Feature graphic | `feature-graphic.png`, 1024 × 500 |
| Phone screenshots | `screenshots/`, 1920 × 1080, in order |

## Short description (80)

One sword each. One hit kills. A duel and a journey through five worlds.

## Full description

One hit. That is all it takes, and it goes for both of you.

Swordknights is a sword duel fought as a tug of war, and a journey through five worlds, no two of them drawn alike.

DUEL
• Against the computer on three levels, or online against a friend
• Kill your opponent and the way forward is yours, until they are back on their feet
• Hold your blade high, middle or low, parry, disarm, throw your sword, and fight on with your fists
• Five arenas, each with its own traps

ADVENTURE
• The Last Light: five chapters of leaping and climbing, and a king who has swallowed the sun
• The Comic: six pages, each printed another way. Tip panels over, cut the floor from under your enemies, ride speech balloons up a house front
• China: six ink paintings. Wait for the wind, cross the river by raft, climb bending bamboo, and face the Master in the snow
• The Lake: a monk, thin ice and his own reflection
• The Moon: six places in black and white, where everybody falls slowly. Outrun the night, ride a stone as big as a house, and find out what the Keeper guards
• Hidden relics, side ways and a best time to beat in every part

ENDLESS
• A new level every time, in the ruins, in China or in the Comic, and always one that can be finished

ALSO
• Collect coins and choose your blade in the armoury
• No ads, no purchases, no account
• Made for touch
• Free software: the source is open

This game shows violence and blood. How much is up to you: BRUTAL, STANDARD or OFF, depending on your age.

A game by moving-bytes.at, made with Claude.

## In German: short description

Ein Schwert, ein Treffer. Ein Duell und eine Reise durch fünf Welten.

## In German: full description

Ein Treffer. Mehr braucht es nicht, und das gilt für euch beide.

Swordknights ist ein Schwertduell, ausgetragen wie ein Tauziehen, und eine Reise durch fünf Welten, von denen keine aussieht wie die andere.

DUELL
• Gegen den Computer in drei Stufen oder online gegen Freunde
• Besiege dein Gegenüber, und der Weg nach vorn gehört dir, bis es wieder auf den Beinen ist
• Halte die Klinge hoch, mittig oder tief, pariere, entwaffne, wirf dein Schwert und kämpfe mit den Fäusten weiter
• Fünf Arenen, jede mit eigenen Fallen

ABENTEUER
• Das letzte Licht: fünf Kapitel voller Sprünge und Kletterei und ein König, der die Sonne verschluckt hat
• Der Comic: sechs Seiten, jede anders gedruckt. Kippe Bilder um, schneide deinen Gegnern den Boden weg und schwebe auf Sprechblasen eine Hauswand hinauf
• China: sechs Tuschebilder. Warte auf den Wind, fahre mit dem Floß über den Fluss, klettere auf biegsamem Bambus und stelle dich im Schnee dem Meister
• Der See: ein Mönch, dünnes Eis und sein eigenes Spiegelbild
• Der Mond: sechs Orte in Schwarz und Weiß, an denen alle langsam fallen. Lauf der Nacht davon, reite auf einem Stein, so groß wie ein Haus, und finde heraus, was der Wächter bewacht
• Versteckte Relikte, Nebenwege und eine Bestzeit in jedem Teil

ENDLOS
• Jedes Mal ein neues Level, in den Ruinen, in China oder im Comic, und immer eines, das zu schaffen ist

AUSSERDEM
• Sammle Münzen und wähle deine Klinge in der Waffenkammer
• Keine Werbung, keine Käufe, kein Konto
• Für Touch gemacht
• Freie Software: Der Quellcode ist offen
• Die Texte im Spiel sind auf Englisch

Dieses Spiel zeigt Gewalt und Blut. Wie viel, bestimmst du: BRUTAL, STANDARD oder OFF, je nach Alter.

Ein Spiel von moving-bytes.at, gemacht mit Claude.

## Questionnaires

These are answers the code supports; whoever submits them signs for them.

- **Ads:** no. **App access:** everything is open, no login.
- **Data safety:** no data collected, none shared. The year of birth never
  leaves the device; an online duel sends inputs straight to the opponent, or
  encrypted through our relay, which holds the IP address in memory while
  connected and keeps nothing (docs/server.md). Whoever submits the form decides
  whether that has to be named there as processed for a moment only.
- **Target audience:** 18 and over only. Ticking a younger group brings in
  Google's Families rules, which this game would fail.
- **Content rating (IARC):** violence against human-like characters, with
  blood and dismemberment, realistic in amount but not in style; the player
  can turn it off. No sex, drugs, gambling or bad language. Players can meet
  online, but cannot chat or share anything.
- **Government, finance, health, news:** no.

## Making the pictures again

    xvfb-run -a -s "-screen 0 3840x2160x24" tools/store_pictures.sh   # screenshots, feature graphic
    cd store/hero && npm install && npm run render -- /tmp/hero.png   # the duel, the old graphic
    python3 tools/generate_icon.py                     # the icon
