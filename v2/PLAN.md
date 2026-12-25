# DANGLING POINTER 2.0: plan
A separate game from 1.x (which stays untouched in the folder above). Own source folder (`v2/`), own package
(`com.danglingpointer.game2`), own save. Same hero, same way of fighting, new city, new story.

## Size against 1.8
| | 1.8 | 2.0 target |
|---|---|---|
| map | 5,200 x 4,200 | seven sectors that size, plus a sea, a strait and an island |
| main case | 5 chapters, 13 steps | 12 chapters, about 55 steps |
| side cases | 15 | about 50 (7 or 8 a sector); 100 since 2.0.3 |
| collections | 1 (20 bits) | 8 (one a sector, plus 64 bits everywhere) |
| people to talk to | about 110 | about 300; 1,400 since 2.0.3 |
| rooms and dungeons | 40 | about 110 |
| enemies / bosses | 11 / 12 | about 55 / 25 |
| top level | about 10 | 30 |

## Rules carried over from Mislav's feedback on 1.x
Portrait. Tap anywhere for timing. Buildings wall to wall, only streets and alleys to walk. No black edges, no
pop-ins, nobody blocking a passage, named building = door + people inside. Joined roads, light pulses in the paving,
cars only up on the motorway. Black holes in the paving stay. No subtitle, no chapter pop-ups. Counters exact.
Nobody is teleported. Tutorial alley at the start, but with little text.

## The city (world units, pitch 5400 x 4400)
```
1 THE CLOUD      2 LAKESIDE            3 ROOT HILLS   | ocean
4 USERLAND       5 the Buffer (sea)    6 the Bottleneck (strait) -> ocean
7 BUILD WORKS    8 THE DOCKS           9 /tmp         | ocean
```
- Since 2.0.4: motorways only at the city edge, on the ground, and one beside the water in sector 4. What follows was 2.0.0.
- Motorways on pillars run on every sector line: outer C at 130, the two bends (2|3 + 1|4 + 2|5, and 8|9 + 7|8... ) at 200,
  x=5400 straight through at 270. An avenue runs underneath each. They thin out over the hero.
- Monorail at 350: one closed loop 4-1-2-3-(bridge over the Bottleneck)-9-8-7-4, wavy, a station in each sector under the line.
  Fast travel = board, ride the real line across the city (shorter way round), get off. Tap to skip.
- Ships: ocean -> Bottleneck -> Buffer -> piers in the Docks, and out again.
- The KERNEL stands on an island in the middle of the Buffer, seen from every shore, reached in chapter 12.
- The whole city is baked offline (`tools/bake.gd` -> `data/city.dat`) and streamed in chunks.

| sector | flavour | level | collection |
|---|---|---|---|
| 4 Userland | midtown, shells, bars, the office, clock tower | 1-5 | 8 stray cats (CONCATENATE) |
| 7 Build Works | pipelines, compilers, smelter, conveyor belts | 5-10 | 12 lost semicolons (LINT) |
| 8 The Docks | containers, ports 22/80/443, customs, lighthouse | 10-14 | 10 lost packets in bottles (UDP) |
| 9 /tmp | shacks, crooked lanes, nothing is permanent | 14-18 | 10 thumbnails, family pictures (WILSON) |
| 1 The Cloud | glass towers, somebody else's computer | 18-22 | 10 easter eggs (INTERN) |
| 2 Lakeside | data lake, syntax trees, museum | 22-25 | 10 bugs: Heisenbug, Bohrbug... (ENTOMOLOGIST) |
| 3 Root Hills | privileged accounts, villas, /home/ines | 25-28 | 10 keys under doormats (LOCKSMITH) |
| 5 Kernel island | rings 3 to 0 | 28-30 | |
| everywhere | | | 64 parity bits (PARITY) |
Enemies never scale. The level shows on the enemy, on the train map and when you walk into a sector.

## Story (spoilers)
The city is being moved to a new, smaller machine: the Migration, cutover Sunday 03:00. People are disappearing, and
nobody remembers them. The record says `<optimized out>`. The O family (-Os, -Ofast, -O2 and the head, -O3) are doing
dead code elimination under the as-if rule: "if nobody can observe the difference, there is no difference."
- First victim: ASSERT, a safety inspector who stops everything when something isn't true. (Asserts are compiled out: NDEBUG.)
- Client: CACHE MISS. She remembers because she keeps copies. She turns out to be a stale copy herself.
- TEMP, a small language model on a temp contract, joins in chapter 2. Secretly sent to learn TRACE's job (distillation).
- MIDPOINT (end of 7): O3 decides who goes from a profile (profile-guided optimisation). The profile is TRACE's own case
  files. Nobody in /tmp could ever afford a detective, so nobody in /tmp counts as used. And he signed the form himself (ch 2).
- Ch 8-9: TEMP leaves when it learns what it is for; a cheap copy, TRACE-MINI, takes the office; TEMP comes back.
- O0, the retired father, changes nothing. VOLATILE is the one person the optimiser may never assume anything about.
- /home/ines: the admin who wrote TRACE left the company long ago. That is the dangling pointer.
- Ending: output is observable behaviour. Print everybody's name, and nobody can be removed. Three endings.
Chapters: 1 OUTLINE (4), 2 AS IF (4), 3 MAKEFILE (7), 4 NIGHTLY (7), 5 MANIFEST (8), 6 DEAD LETTERS (8), 7 NOTHING HERE IS
PERMANENT (9), 8 HOT PATH (1), 9 DISTILLED (4, 1), 10 RANDOM FOREST (2), 11 ROOT (3), 12 LINK TIME (5).

## Systems new in 2.0
- Case log with three shelves: MAIN, SIDE, COLLECT. Main pointer can be switched off; one side case or collection can point too.
- Puzzles (`src/puzzle.gd`): route, lights, sort, grep, bits, stack, diff, echo, pack, rules. Always a way to give up and move on.
- Showing evidence in conversations, choices that are remembered (kind / hard / clever), several ways through a case.
- Fights: two new enemy states (LOOPING, answered by TEMP; LOCKED, answered by moves done together), a third move each,
  two more pipes, CALL (friends you made help once per fight), more flags and items, levels to 30.
- Content format (`data/*.txt`): people, rooms, cases, steps and lines all live in text files, see `src/content.gd`.

## Build order
1 bake tool, city, highway, sea, streaming  2 content loader, steps, cases, menus  3 train  4 fights  5 puzzles
6 story, sector by sector  7 balance  8 automated playthroughs, pictures, touch  9 signed APK
