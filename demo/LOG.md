# Log of the demo (0.x)

**Retired.** This was the first, small game. It was renumbered on 2026-12-25: what was called 1.0.0 to 1.8.0 is now 0.0.0 to
0.8.0. Commit messages and APKs from before that day still show the old numbers. The game itself is in the folder above.

## 2026-12-24
- Researched Superstar Saga (Mario Wiki, Wikipedia): button-per-character, timed second hit, hammer shake timing, spiked/flying rules, BP combos, dodge/counter, first strikes, level-up bonus.
- Chose Godot 4.6.3 (mature patch release) with the Compatibility renderer, for the widest range of phones. Checksums of editor and templates verified.
- Read "touchpad wherever you press appears" as a floating joystick. A quick tap (no drag) is the radar ping.
- Built the whole game: city of seven districts plus a kernel ring, 17 interiors, about 70 townsfolk, five chapters, an epilogue and two endings, side jobs, shops, buses, levelling, ten equippable flags.
- Automated playthroughs (`tests/bot.tscn`) found and fixed: fights that never handed control back, a blocked corridor in the kernel, a side item nobody could reach. Fights were too easy, so enemies got more HP and hit harder.
- Added a tutorial to the first fight: time slows near each press, with one line of help.
- Closing the game during the ending now replays the ending instead of losing it.
- Touch-only test (`tests/touch.tscn`) caught that an invisible layer swallowed every tap. Fixed before the first APK went out.
- Tests at 0.0.0: story finishes with both endings, saves reload at six points, every place reachable (two spots open only in chapter 4), touch test passes at 20:9 and 4:3.
- **0.0.0 (version code 1)**: first signed APK. Not yet run on a real phone.

## Portrait (0.1.0)
- Mislav asked for portrait instead of landscape, so every screen was laid out again rather than rotated.
- World: camera shows a tall slice of the city; all 17 interiors redrawn tall and narrow so rooms fit the phone's width. The dungeons now climb (or, in the Garbage Collection plant, descend) and the sweep runs top to bottom.
- Fights: enemies up the screen, TRACE bottom left and TEMP bottom right, each straight above their own button. Attacks travel up and down.
- Menus, shops, bus and choices sit at the bottom, within reach of one thumb. Dialogue text wraps in a full-width box with the speaker standing on its edge.
- The layout leaves room for a camera notch and the gesture bar.
- Saves from 0.0 still load; if one was made indoors you start at that room's door, because the walls moved.
- Version code 2, same signing key, so it installs over 0.0.
- Replays showed loose timing could get stuck on the final boss, so it hits less hard, and every retry of any fight starts at full health against enemies that hit 12% softer than the last time.

## Traffic under glass (0.2.0)
- Mislav: cars and trains on the hero's level felt like GTA, as if you should be able to use them. Asked for another layer, or off the street, and to try several ideas.
- Tried in the real game: traffic under a street grating (deep, but every road looked like a railway), flying overhead (faded near the hero, still clutter in front), pulses of light in the road (clean, but no trains left), and a glass road over an underpass. Glass won: the traffic is still there, clearly out of reach, and can never cover anyone.
- New `src/traffic.gd` and `shaders/underpass.gdshader`: the lower level drops away from the kerbs as the camera moves. Cars are smaller and dimmer, one speed per lane. System Bus shows its eight lines under the tram.
- Bus stops still work as fast travel.

## Clearer fights (0.3.0)
- Mislav's notes on 0.2.0: no way to know an attack's damage, unclear whether the timing buttons matter, unexplained cycles, overlapping numbers, unclear hits and blocks, cars still on the hero's level, odd case log when full. Also asked for a thematic name for NICE and real switches for flags.
- Damage: every attack and pipe shows HIT (good to perfect timing) and MISS before you pick, worked out against the enemies present, then per enemy when choosing a target. Enemies show HP numbers. `tests/combat.tscn` plays all nine moves three ways at two levels and compares promise with result.
- With numbers on show, BREAK turned out no better than PING, so it is now the bigger gamble: more on a hit, less on a miss.
- Timing: only the buttons count. One wide button alone, one each with a partner. The one you need lights up and says TAP, BLOCK, HOLD or STOP, then says how it went. Tapping elsewhere does nothing except point at the buttons.
- Cycles: number and label on each card, balance and explanation above the pipe list, "needs N" when short.
- Floating text stacks instead of overlapping. Blocks raise a green shield, counters a ring, hits a red mark with the reason (too early, too late, no press).
- NICE is now PRI (priority) and --polite is --priority. Saves keep the old internal names, so values carry over.
- Flags and settings use sliding switches.
- Traffic, third go: glass roads are gone and so are cars. Streets carry pulses of light in channels (System Bus has its eight), and trams run on a slim monorail above the rooftops, leaning with height like the buildings. It never runs along a street and goes see-through near the hero.
- Case log: the list is now truly clipped between the question and the tabs, flicks, fades at the edges and shows the clue count. The touch test scrolls a full log at three screen shapes.

## Tap anywhere, and a tutorial alley (0.4.0)
- Mislav: on-screen timing buttons were confusing. A tap anywhere now counts for whoever's moment it is, and one tap covers both when they act together.
- Feedback: the word (PERFECT, GOOD, TOO EARLY, TOO LATE, NO TAP) large at the foot of the screen, the screen's edges in the same colour, a ripple where the finger was, and a bar showing how early or late the tap was.
- The opening alley is the tutorial: zoomed in, a checklist, and a cordon across the way out until AUDITD, the body, the tag, the hidden token and the fight are done. If the player hasn't pinged, it shows them how.
- The first fight teaches PING, BREAK and defending. Time stops at each moment until you tap, then the same again slowed down. The first fight with TEMP offers the same for the shared moves, and can be skipped.
- Settings has Combat practice: every move known so far, alone or with TEMP, at three speeds. No XP, and health, Cycles and items are put back afterwards.
- Cars are back where nobody can walk: a motorway round the outside of the map. Cargo ships and ferries sail past the ports.
- The bus screen has a simplified map with the stops numbered like their buttons, where you are, and where the case leads. Stops on the map can be tapped.
- Tests: `touch.gd` now plays the alley and first fight by touch; `combat.gd` runs every practice drill at every speed.

## Reading the enemy (0.5.0)
- Mislav: fights came down to pipes, then PING. In Superstar Saga height decides which attack fits; here it is what the enemy is doing. Four states, drawn on the enemy and named under its health: SHIELDED (PING bounces, BREAK cracks it), RUNNING (BREAK misses, PING catches it), ENCRYPTED (only PING decodes it), CHARGING (next attack nearly doubled, BREAK stops it). Answering one leaves it WIDE OPEN: a third more damage for a while, which is when pipes pay off.
- Every enemy has its own round of states and they change as it takes turns. Null Mites have none, guards shield, Race Conditions run, cookies and worms encrypt, sweepers charge, LOGROTATE cycles through three, the STEWARD changes habits each phase. Memory Leaks grow until a BREAK frees them.
- TEMP: PROMPT is safe and gives Cycles back; GUESS ignores every state but is worth little when low.
- Pipes are weaker each, and much weaker against a guarded enemy. "trace & temp" catches runners. kill -9 ignores everything. SPD now also builds the clock bonus faster.
- The buttons say what fits ("cracks the shield", "weak: too fast") and their numbers include it. First meeting with a state gets one card of explanation, and Combat practice has a drill for each.
- Enemies have more health so there is time for all this, and hit about a fifth harder (some bosses less).
- `tests/balance.tscn` plays every fight with six habits. Reading the enemy needed 95 turns where pipes-then-PING needed 134, only PING 176 and only BREAK 172.
- Levels: next to each enemy's name in a fight and above enemies on the street, coloured by how they compare with yours.
- Turn order: everybody standing is always in it. Whoever acts goes to the back, and nothing is reshuffled, so it is a promise. Two of a kind are numbered.

## Beta testers (0.5.0)
- Mislav was moved to lost+found instead of walking. The script did that after the Collector. Now the plant has a back door, you walk down to the fence, and its gate has opened.
- Leaving a room now always puts you at that room's street door. Before, the yard, the plant and the kernel let you out at whichever door you had used last. The sweep in the plant no longer drags you back to a pad; it only costs health.
- `tests/beta.gd` plays the whole game through touch events with a personality from its seed: timing, curiosity, carelessness, menus, side jobs, walking away, closing the app at any moment. It reports jumps, walls, frozen screens, buttons that overlap or leave the screen, bad saves, wrong music and script errors.
- Found and fixed: the first lesson froze for good after a tap just before time stopped; two fingers on a fight menu at once could stop the fight; closing the case file while practice was opening froze the game; an enemy catching you as you went through a door left the city black; the wrong music stayed on after some scenes; closing the app in the alley lost what you had done there.

## Motorway corners and a new icon (0.5.0)
- The motorway round the map now has square 90 degree corners. Each lane is its own path: straight, a tight turn, straight again. Before, cars followed a wide polygon arc and jerked at each of its segments. Both axles are placed on the lane, so trucks swing round. Cars ease off before the corner. Lanes are a little wider apart.
- Icon: a neon fedora on a pointer that dangles over an empty dashed slot, with the city behind. It replaces the hero's square. Three ideas were drawn; this one stayed readable at 36 px. Sources are the SVGs in `tools/icon/`, rendered by `tools/icon/render.js`. Everything that matters is inside the part Android never crops. There is a one-colour version for phones with themed icons.

## Final checks for 0.5.0
- 240 full games on the final game code (seeds 1001 to 1240): 239 finished, about 40 minutes of game time each, about 5,200 fights, no bugs reported. Before that, about 140 warm-up games found the bugs listed above.
- Seed 1055 crashed once inside the engine (`malloc(): smallbin double linked list corrupted`). The same seed then finished 4 of 4 times, and a fifth time under valgrind with no invalid reads or writes. A sound stress test (about 250,000 plays and music changes) also survived. Cause unknown.
- Three seeds stood next to a spot they could not stand on and searched for a path forever. That was the tester, not the game; it now gives up on such spots.
- Balance after softening three bosses (2 fights each, 23 encounters, good timing): reading the enemy 94 turns, pipes then PING 137, only BREAK 172, only PING 185, GUESS 192, best number on the buttons 93.
- Touch (three screen shapes), combat, save and reach tests pass. Not run on a real phone.

# 0.6.0
## A closed city edge
- You could walk round the outside of the city behind the outermost buildings. Now the outermost buildings stand on the edge itself with no gaps (`City.edge()`): a terrace along /home, blocks either side of the kernel, slanted ones in the heap, and low portals where streets run out of the city. The ring road is a horseshoe, because the kernel's north wall is the edge.
- The motorway sits directly behind those buildings, so it is the edge of the map.
- `tests/reach.tscn` now fails if any walkable spot touches the edge.
## One harbour
- The sea is one sheet of water from the quay to the horizon, and the piers are longer. The working side of each pier is fenced off for cranes.
- `src/port.gd`: a ship comes in from the sea, turns into its berth and ties up. A crane moves its 12 boxes to the pier one by one, loads 12 others, and the ship backs out, turns and sails off. While the berth is empty the crane moves what came in to the row that goes out next. A ferry does the same with passengers. Only one ship at a time moves near the piers.
## Case log
- Looked at how other RPG quest logs work: main and side quests apart, active and completed apart, the broad goal plus its small steps (Skyrim), newest movement first, and a way to track one quest.
- The CASES tab lists the main case and side cases, open or closed. Tapping one opens it: what it is about, what to do now with ticks for the small jobs, what is done, how it ended and what it paid, and the evidence. "Follow" points the arrow, the objective line and the bus map at that case.
- `src/cases.gd` works everything out from the story flags, so old saves get a correct log.
## Streets instead of gaps
- Buildings used to stand apart, so you could cut through anywhere. Now they share side walls in blocks (`City.strip()`), and the only ways through are main streets, side streets and about thirty narrow alleys. Alleys are darker, with a gutter, bins, puddles and a lamp (`Streets._alleys()`). The heap keeps its crooked shapes, but they touch.
- Seven bus stops, one per district, at least 1,100 units apart. Before, three of the five were on the same street.
## Opening and title screen
- The game opens on black with only TRACE and the narration. Then the alley, the rain and the HUD fade in. TRACE starts in the middle of the alley, out of reach of the cat.
- Chapter cards are gone. Chapters now exist only as headings inside the main case.
- The title screen lost its subtitle, and shows TEMP next to TRACE once the saved game has them.
- The tester's "frozen fight" alarm was a mistake: it counted several quick turns in a row as one long silence.

# 0.7.0
## Inside the buildings
- Every building with a name has a door now: 24 new rooms in `src/maps.gd`, on top of the 16 there were. Doors are on the wall that faces a street or an alley; the ones in side walls have `side` set, so their name is drawn on the street and not under the building.
- People who used to wait outside a named building moved into it (GREP, MAN, PAWN, SOCKET, TEE, SSH, TELNET, POSTMASTER, LEDGER and others), and about 35 new characters keep them company. Their lines are in `data/story4.txt`.
- Seven new side cases: room 2207 (PID reuse), a fork bomb, `yes | head`, a payroll in floating point, spam at the post office, Heartbleed, and an expired certificate (the ACME HTTP challenge). Four have a fight, with new enemies.
- .cache, the tmpfs flats and EJECT have wandering enemies.
- `tests/cases.tscn` opens and closes all 15 side cases by going only where the case log points.

# 0.7.1
- Buildings popped over each other while walking, which showed once they touched. They were sorted by the distance to their middle, eight times a second. Now every pair that can overlap has a line between them, and the camera's side of the line decides (`World._sort_buildings()`). The order only swaps when neither covers the other. The glow at a building's foot is on the ground layer, and roof lines stay inside the edge. `tests/pop.tscn` compares pictures before and after every swap.
- BREAK's four dots go above the name, the speech bubble or any floating text over the enemy.
- The duck floats in the pool, and leaves the map when picked up. Conditions like `!item:duck` were read as a story flag, so they were always true.
- LIFEGUARD, REGEX and four people indoors no longer cut a passage in two (`tests/block.tscn`). DOTFILE still does, on purpose, until you talk to them; then they step aside. Walking into them gets an "Ow".
- The body, the tag, AUDITD and the cordon disappear while the first fight is on screen. AUDITD leaves the matchbook with a note in it.
- Exactly 20 parity bits (`G.BITS`), counted as "x of 20". There were 25. Saves that hold a bit that is gone still end on exactly 20 (`tests/save.tscn`).
- The streets are one joined surface (`src/pave.gd`): one outline round all of them, paint and light channels cut at every junction, the same centre dashes everywhere, zebras on the arms, rounded ends and corners. Streets end on the middle line of the one they meet. Two lanes added in /var so journal walk joins something.
- Bad sectors sat under the new buildings. Now 34 in the open street, 20 of them from the start, with a cut edge. They never block. `tests/reach.tscn` checks that each is in the open and that nobody stands in one.
- Pedestrians turn round at the end of a street instead of jumping to the other end.

# 0.8.0
- The motorway stands on pillars at roof height (`Outskirts.RISE`), built as one mesh with the building shader, so it leans with the roofs. A street runs underneath it, and a soft shadow shows how high it is.
- Past it the city goes on (`src/outskirts.gd`, `City.outer_*`): streets that continue the ones in town, and nameless buildings. Nobody lives there and nothing is solid. The harbour side stays sea.
- Streets that leave town end at a low barrier instead of a block, so you can see them carry on. That is the place to open if the hero ever gets to go under (`City.PORTALS`).
- Near the east and west edge the camera leans out a little, because a phone is narrow (`World.cam_clamp()`). `tests/reach.tscn` checks that no spot in town has a view past the last building, on a tall phone and on a wide one.
- The drawing order of buildings moved to `src/stack.gd`, used for the town and the outskirts. `tests/pop.tscn` covers both.

# 0.8.0, built again as the demo
- Same game as before. New number, called "Dangling Pointer Demo", DEMO on the title screen, version code 11. Same package and key, so it
  installs over the old one and keeps the save. No further versions are planned.

## Weaker after each loss (demo 0.8.1), 2026-12-31
- A lost fight now takes health from the enemies as well, not only strength, and this goes on for six losses (down to 51% health and 30% strength; it stopped at 52% strength). A clumsy tester at level 1 had lost to BLEEDER 53 times without a way out.
- Damaged saves are mended, a touch the phone takes away is no tap, nobody is thrown through a wall (from the stress test of the big game, 0.9.32).
- Version code 12, same signing key.
