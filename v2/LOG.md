# Build log, 2.0

## 2.0.0 (code 1), 2026-12-25
Asked by Mislav: a completely new 2.0, about ten times bigger, separate from 1.x. The full list is in PLAN.md.

**City.** Seven sectors, each the size of the whole 1.8 map, in a C around an inland sea with an island; boats use the
strait in the east. About 2,700 buildings, baked by a tool into `data/city.dat` and loaded in chunks around the hero.
Raised motorways run on every sector line and you walk underneath. One station a sector; the monorail loop is a real
track with bends, and a ride really goes along it (tap to skip).

**Story.** 12 chapters, 61 steps, three endings, each with its own last page. 68 side cases, 8 collections (one a
sector, plus 64 parity bits everywhere), 44 puzzles of ten kinds, about 330 people, 123 rooms and dungeons.
The hatches (seven optional dungeons) and the bounty boards (35 wanted bugs) were added after the first full
playthroughs turned out too short.

**Case log.** Main, side and collections on separate shelves. The main arrow can be switched off, and one side case can
have an arrow of its own.

**Levels.** Enemies have fixed levels up to 30. Each sector shows its range on the map and when you enter, and the tip
says so when it is far above you. Experience slows down when you are ahead of the story and speeds up when behind.

**Decisions.** People in 2.0 share names with 1.x only where the plan says so. Upgrades that last (RAM, core, heat sink,
bus) give tokens a use late in the game. Tokens from side cases were cut by 40% after a playthrough ended with 17,000.

**Found by testing and fixed.**
- near a station the arrow flipped between "take the train" and "walk"
- 18 people, pickups and enemies stood in yards without a way in
- a shop with twelve things in it wrote over its own frames
- loading a save inside a room failed
- the packaged game had left the city file out, so the save and touch tests now also run on what comes out of the APK
- the arrow for the hatches pointed back out of the hatch if you had not read the chalk on the wall

**Playthroughs by the bot** (on foot, real fights, reads everything quickly): main story 110 to 130 minutes with 80 to 90
fights; with every side case about five hours with 240 fights. A person reads, looks around and gets lost, so the guess
is 4 to 5 hours for the main story and 10 or more for everything. Not run on a real phone.
