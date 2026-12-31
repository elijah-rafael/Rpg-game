# Stress test of Dangling Pointer, round 2: version 0.9.36 (code 39)

2026-12-31. Branch `stress-test-round-2`, main untouched. Every number is counted from the logs in `tests/playtest/results/r2_*`.
Round 1 is in STRESS_TEST_REPORT.md.

## 1. Verdict

**Ready, with small issues.** The last 1,122 playtests on the finished code found no bug, and all automatic tests of both rounds pass. What nobody has checked is the feel on a real phone (section 10).

## 2. Was round 1 right?

**Mostly.** Its numbers match its logs, its repairs work, and they changed nothing about how the game feels. But it claimed more than it had tested.

| Claim of round 1 | Checked how | Result |
|---|---|---|
| 4,398 playtests, 11 findings | counted again from the logs | right |
| The last 1,000 had no finding | 408 of them replayed from their seeds (stopped there for time), 3 whole games too | right: every one played out exactly the same |
| Every bug it fixed is gone | seeds 10236, 10836, 20895 and 70437, the tests for hurt saves (137 problems on 0.9.31) and fingers (8), the three blocked doors | right: all there on the old code, all gone now |
| Speed, timing and difficulty unchanged | walking, trains, doors, beat and fights measured on 0.9.31 and now, at 30, 60 and 120 pictures a second | right: identical |
| "All through real touches" | code of the testers | **exaggerated**: about half of the runs were single fights or minigames that were opened by a command, at a level set by hand. Touches began after that |
| 203 hours of play | lengths of the runs | right, but half of the runs lasted less than a minute. Only 16 were whole games |
| "A full phone never eats the only save" | a disk of 1 MB that was really full | **wrong**: two saves on a full phone wiped the save and its spare copy |
| Five planted bugs caught | ten new ones planted | it caught 5 of these 10 |
| Relaxed timing was tried | code of the testers | **half**: they started with it switched on, but none ever pressed "Restart with relaxed timing" after losing. A mistake in the tester |

What it never looked at: two taps in the same picture, pressing a button while it still moves, tapping quickly through a talk, saves of old
versions, a really full phone, the real clock (all runs were played in test mode, without the music's timing).

What it broke: nothing found. 37 screens at 720x1600 and 25 each at 480x800, 1536x2048 and 1080x2640 were compared with 0.9.31: they differ only where
Mislav asked for it (Credits, version number) and in the list of items in a fight, which round 1 had repaired.

Its open points: "NO DAMAGE" over the heroes on small screens did not come back at 720x960 and 480x800. Markers on the map can lie on the name
"THE DOCKS"; they have to stand where the place is, so this stays.

## 3. Playtests of this round

**4127 complete playtests with new seeds, 271 hours of play:** 3005 on the way, and a last round of 1122 on the finished code.

| Bot | On the way | Last round | Hours of play | Fights | Conversations and things tapped |
|---|---|---|---|---|---|
| Speedrunner | 360 | 111 | 11.8 | 1796 | 14947 |
| Completionist | 128 | 17 | 17.6 | 1726 | 18624 |
| Breaker | 680 | 206 | 61.1 | 2629 | 164540 |
| Edge | 454 | 121 | 24.3 | 2379 | 23943 |
| Clumsy thumb | 453 | 131 | 46.1 | 3139 | 66657 |
| Returning player | 372 | 105 | 40.6 | 3894 | 42927 |
| Mutator | 250 | 0 | 36.1 | 1544 | 62480 |
| Skilled (round 1) | 111 | 96 | 6.7 | 739 | 6156 |
| Average (round 1) | 108 | 143 | 9.7 | 923 | 8657 |
| Beginner (round 1) | 89 | 102 | 11.9 | 793 | 6776 |
| Chaos (round 1) | 0 | 28 | 1.4 | 6 | 664 |
| Idle (round 1) | 0 | 8 | 0.5 | 0 | 9 |
| Explorer (round 1) | 0 | 24 | 1.8 | 106 | 538 |
| Menu (round 1) | 0 | 30 | 1.3 | 26 | 3130 |
| **All** | **3005** | **1122** | **270.9** | 19700 | 420048 |

How they ended: won 3938, turned back 105, done 57, time is up 14, left 6, later 4, flee 1, home 1, gave up 1. Last round: won 1034, done 56, turned back 13, time is up 7, left 6, later 4, flee 1, home 1.
The bots closed or killed the app 14466 times. Screens: 480x800, 720x1600, 720x1280, 1080x2340, 1080x1920, 1080x2520, 1600x2560, 1812x2176.
Pictures a second: 12 (442 runs), 20 (1017 runs), 30 (2083 runs), 60 (449 runs), 90 (60 runs), 120 (52 runs).

"Turned back" means that the tester went into a district marked DANGEROUS (or after a wanted enemy) far too early, lost five times and left, as a person would.
"Time is up": explained in section 8.

**What "complete" means:** a run has a goal (a chapter, a side case, a place, a fight, the whole game) and plays until it is reached. Half of them last about two minutes or less. 188 of the last round, from round 1's testers,
start directly at a fight or a minigame that a command opens. The planned last round was stopped at 1,122 of 1,354, because 1,000 were asked for; three runs that were still going were dropped.

Set aside and not counted: 16 runs, kept in `r2_set_aside.jsonl` or in their first logs. In 8 the tester was sent out of the closed first alley, where nobody can get out, or walked in circles at 12 pictures a second (its fault,
mended). The other 8 were played again after a repair: 3 showed bugs of the game (section 6), 5 were faults of the tester.

The new kinds: the **runner** takes the fastest way and flees from fights; the **completionist** opens and buys everything; the **breaker** acts whenever something on the
screen changes (back button, app closed or killed, phone folded, two buttons at once); the **edge** tester taps at the last moment that still counts; the
**clumsy thumb** slips, doubles, slides and comes late; the **returning player** closes the app again and again on one save; the **mutator** takes the runs that came
closest to failing and plays on from the middle with other luck and a worse hand. All of them only touch the screen.

**From first install to 100 %**, everything collected and every case solved: the completionist needed 9.8 hours of play, the returning player 13.1 hours on one save, on which
the app was closed or killed 222 times. Neither had a finding and neither lost a single fight. So every step, side case and collectible can be finished with a finger.

**Four more whole games** in the last round, each from the first alley to the end of the story, none with a finding: runner (54 minutes, fled from 121 of 141 fights), edge (94 minutes, lost no fight),
clumsy thumb (2 hours 21, lost 3 fights) and breaker (2 hours 42, closed or killed the app 514 times). They read nothing, so a person needs much longer.

## 4. How much of the game is tested

Measured with counters in a copy of the game (`tests/playtest/cover.py`): 3,373 places in the code, and everything that has a name.

| What | There are | Round 1's testers | After this round |
|---|---|---|---|
| Rooms | 502 | 185 | **502** |
| Conversations | 1,636 | 424 | **1,564** (all but 2 of the rest are remarks when you pick up a collectible, which the counter doesn't see) |
| Answers you can give | 440 | 182 | **433** |
| Fights | 105 | 90 | **105** |
| Enemies | 111 | 99 | **111** |
| Their attacks | 303 | 229 | **303** |
| Second forms of bosses | 58 | 45 | **58** |
| Minigames | 241 | 126 | **238** |
| Shops | 36 | 6 | **34** (the other two, "canteen" and "market", are in the data but no place in the game opens them) |
| Collectibles found | 134 kinds counted | 56 | **134** |
| Endings | 3 | 2 | **3** |
| Settings | 6 | 6 | **6** |
| Places in the code | 3,373 | 92 % | 92 % |

So round 1's testers ran most of the code, but saw only a third of what is in the game.

"Before" is 412 runs of round 1, replayed with the counters. Its other logs name more fights and minigames than these; they could not all be replayed.

Never reached by these counters: the minigames `allotments`, `bookindex` and `xquayperform` (the last one was solved in a run without counters; the special tests solve
all 241), seven answers in small talk (barber, night clerk, scab leader, museum docent, runner, bottle bar, and sending the FAKER away), the credits (testers open
them since the last round, and they have a test of their own), the keyboard, and code for damaged content files that never runs in a finished game.

## 5. Ten planted bugs

One at a time, in throwaway copies that are deleted now (`tests/playtest/plants10.py` makes them again).

| Planted bug | Tests of round 1 | Now |
|---|---|---|
| A rising level forgets defence | missed | `rules` |
| Beaten enemies are forgotten when loading | missed | `rules` |
| A side case waits for something that never happens | content, chaos | same |
| A collectible inside a wall | content, walk | same |
| More flags than there is room for | playtests | same |
| Music goes on at volume 0 | missed | `rules` |
| The train to one station goes to another | missed | `rules` |
| A button off the screen on wide phones | playtests | same |
| Speed depends on the frame rate | fps | same |
| Fights are never cleaned up after a loss | missed | `rules` |
| **Caught** | **5 of 10** | **10 of 10** |

## 6. Bugs fixed

One commit each, with a test that fails on the old code.

| How bad | What a player saw | Found by | Repair and test |
|---|---|---|---|
| **Critical** | On a phone with no storage left, two saves wiped the save and its spare copy | a full disk | every save is read back before it replaces the old one; `full.sh` |
| **Critical** | The buttons of the home screen rise into place. A thumb that pressed "Continue" at that moment could end on "New case". The question after it took the next hasty tap as "Start over", and the story was gone | breaker, seeds 210612 and 210899 | buttons count once they stand still, and a new screen takes presses after a third of a second; `instant` |
| Medium | Tapping quickly through a talk answered the question that came up, wrongly | runner, seed 210154 | answers take taps after a third of a second; `instant` |
| Medium | A very fast double tap bought an upgrade twice for the first price, or above its maximum | two taps in one picture | `instant` |
| Medium | The same with a flag: paid twice, got one | same | `instant` |
| Small | The same with a hotfix: two for one tap, the second for nothing | same | `instant` |
| Small | The same with questions: the next one was answered too | same | `instant` |
| Rare | The engine's sound thread can crash whenever the volume of something that plays is set (known: godot issue 124217). The game did that in every frame. Seen once, in a special test, never in a playtest | the test for double taps | only while a song fades or the slider moves; `sound` |

Nothing else in the game was changed: no look, story, music, controls or difficulty.

## 7. Other tests

| Test | Result |
|---|---|
| Updating | 130 saves made by 13 older versions (0.8.0 to 0.9.35) load with nothing lost |
| Huge numbers, nothing left, years of playing | no error, numbers fit. At a million of one item the text gets too long |
| No internet, phone clock | the game uses neither; it asks for no permission |
| Sound off | nothing plays at 0 (`rules`) |
| App killed while saving | 46 real kills in four chains on one save each: nothing lost, two times from the spare copy |
| Lag and slow phones | 825 runs with sudden stops of up to several seconds, and runs at 12 and 20 pictures a second: nobody fell through anything, got stuck or was hit without a warning because of it. A long stop never moves the game by more than a moment |
| Same seed twice | always the same result |
| Real speed, real clock | 24 runs in real time with test mode off, three with a story fight or a boss at the real beat: no finding |
| Pictures | see section 2 |

## 8. Fairness

No death without a warning was found. The shortest time between the first sign of an attack and the hit was 1.07 seconds, also after a stop.

**Fights of the story and wanted enemies, first try** (without mutants). "Good" are all testers but the clumsy thumb and the beginner.

| Boss | Good hands won | Clumsy hands won |
|---|---|---|
| MAINFRAME | 24 of 24 | 2 of 11 |
| SCHEDULER | 25 of 25 | 4 of 10 |
| FIREWALL | 31 of 31 | 5 of 11 |
| LOAD BALANCER (the second) | 22 of 22 | 6 of 13 |
| COLLECTOR | 29 of 29 | 6 of 10 |
| THE GOLDEN MASTER | 24 of 24 | 6 of 10 |
| The last boss, O3 | 33 of 33 | 3 of 6 |
| Wanted: THE ONE-LINE CHANGE (level 24) | 9 of 16 | 1 of 1 |
| Wanted: HEISENBUG (level 15) | 11 of 18 | 2 of 3 |

- For normal hands no boss is a wall. For clumsy ones the LOAD BALANCER, MAINFRAME, FIREWALL, COLLECTOR and SCHEDULER are the hard ones. Every try after a loss is a little softer, and the "Relaxed
  timing" button helps: a clumsy tester that had lost to the LOAD BALANCER 11 times in a row won the first fight with it.
- **Danger is marked, but it is steep.** Almost all other losses happened in districts far above the player's level: the four lake districts, the first cloud district and the third hill
  district. Whoever walks in at level 2 to 5 meets enemies of level 22 and more, and can go down before the first turn. The map and the train say DANGEROUS, fleeing works, and nothing is lost. Intended,
  so nothing was changed.
- **"Time is up"**: 14 runs. Five stood in such a district again and again (before the testers learned to turn back). Two were mutants with very bad hands: the BALANCER one above, and one that kept
  turning the wrong tiles of the power puzzle in the assembly line. Seven came in the last round: three beginners and one careless tester in side cases or fights that are hard for them, and three testers that
  closed the app 21 to 25 times in six minutes.

## 9. Still open

No known bug of the game is unsolved. Small things that stay:

- Markers on the map can cover the name "THE DOCKS".
- For one picture after the app was closed at a door and opened again at 12 pictures a second, a speech bubble was away from its door (one run, 225110).
- When two people stand close together, the bubble of one can cover the other. One step closer gives you the other one.
- **The sound crash** in section 6 is a bug of the engine. It is much rarer now, but only a newer engine removes it.

## 10. What needs a real phone or real people

No Android emulator runs on this machine (it has no hardware support for one). The APK was checked from outside and its contents were taken out and played. Please check on the phone:

1. Install it over your version. The home screen shows 0.9.36 and "Continue" brings back your place.
2. Play one fight with sound: does the beat fit your taps?
3. Close the app in the middle of a talk and of a fight, and open it again.
4. Let somebody call you, or swipe home while a finger is down.
5. Ten minutes in the city: does it stay smooth, does the phone get hot?
6. Watch somebody who doesn't know the game play the first 15 minutes. Say nothing, and note where they stop.

## 11. Ideas, not done

- Tell the player when the phone is too full to save. The game keeps the last good save now, but says nothing.
- Closing the app in a long fight loses the fight. Players who are interrupted often play the same boss again.
- Two shops in the data are never opened (`canteen`, `market`): use them or remove them.

## 12. Is a round 3 worth it?

**No.** This round found eight bugs, two of them bad, but the last round of 1,122 found none. More bots would mostly repeat themselves.
What is missing now is a real phone and a few real people. If the story, the fights or the city change a lot, run the last round again (about an hour and a half).
