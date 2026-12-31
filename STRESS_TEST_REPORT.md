# Stress test of Dangling Pointer, version 0.9.32 (code 35)

2026-12-31. Branch `stress-test-fixes`, main untouched. Every number here is counted from the logs in `tests/playtest/results/`.

## 1. Verdict

**Ready with small issues**, with one condition: it has not been run on a real Android phone. Please do the five-minute check in section 7 first.

Version 0.9.31 was **not** ready: three doors of the main story could not be opened by touch, so the story could not be finished.

## 2. What was played

**4,398 playtests of the big game, 203 hours of play**, all through real touches: thumb, taps, swipes, holds. 16 of them are whole games from
the alley to the last page (16 of 16 finished). The retired demo got 200 whole games on top, not counted here.

| Bot | Playtests | Hours of play | Fights | Conversations and things tapped |
|---|---|---|---|---|
| skilled | 806 | 22.6 | 2253 | 27573 |
| average | 1699 | 53.9 | 4248 | 59367 |
| beginner | 794 | 51.6 | 2553 | 31975 |
| chaos | 367 | 20.2 | 188 | 10762 |
| idle | 66 | 6.5 | 0 | 67 |
| explorer | 303 | 26.0 | 1425 | 7043 |
| menu | 363 | 22.2 | 395 | 52890 |
| **all** | **4398** | **202.9** | 11062 | 189677 |

| Round | Version | Playtests | Hours of play | Runs with a finding |
|---|---|---|---|---|
| Proof that the bots play (`smoke`) | first three fixes | 20 | 1.3 | 0 |
| First 1,500 (`main1`) | fixes added as they came | 1500 | 51.8 | 5 |
| Second 1,500, new seeds (`main2`) | all but the last fix | 1500 | 50.7 | 3 |
| Fresh round, stopped for one more fix (`fresh`) | all but the last fix | 356 | 11.6 | 0 |
| Fresh round, new seeds (`final`) | final | 1000 | 34.9 | 0 |
| Whole games, alley to last page (`full`) | all but the last fix | 16 | 32.6 | 3 |
| Sessions of 200 minutes (`long`) | all but the last fix | 6 | 20.0 | 0 |

"Finding" means that the tester raised its hand. All 11 were looked at: 3 were bugs of the game (now fixed), the others were faults of the testers or
of their limits (listed at the end). The worst bugs, such as the blocked doors, were found while the testers were being built, before these rounds. **The last round, 1,000 playtests with new seeds on the final code, has 0 findings.**

Spread: 1699 runs at 30 fps, 1334 runs at 60 fps, 663 runs at 90 fps, 702 runs at 120 fps; screens 480x800, 720x1280, 720x1600, 1080x1920, 1080x2340, 1080x2520, 1812x2176, 1600x2560;
756 runs with relaxed timing on. All 61 steps of the story, 241 minigames, 105 encounters and 108 cases and collections were tried.

Any run can be repeated exactly: `tests/playtest/batch.py replay` with the line under `cmd` in its log.

The proof that the testers notice something: five bugs planted on purpose (walls that let you through, a fight that
pays one token too few, conversations that freeze, a save that forgets 7 tokens, a broken bag) were all caught, and removed again.

## 3. Bugs fixed

Each one has an automatic test that fails on the old version and passes now. What a tester found was replayed from its seed; the rest was found by the special tests
(hurt saves, fingers, pictures).

| How bad | What a player saw | What was changed |
|---|---|---|
| **Critical** | Three doors of the main story did not open: the Cable Landing, the way into the Deep Wood, the stairs of Mainframe Manor. A person stood exactly on them and got every tap. The story ended there | The three people stand beside the door; a test looks for anybody standing on a door |
| **High** | A damaged save or settings file gave a black screen or an endless error (137 problems with 101 kinds of broken file) | What can be mended is mended, otherwise the save before it is used |
| **High** | Closing the app with the case file open, or just before a street fight, lost what was done since the last save | The game is saved there too |
| **High** | After a call or a swipe home, a finger that was still down could leave the next screen dead | Touches are let go when a screen closes |
| Medium | A touch that the phone takes away (call, swipe home) counted as a tap | It counts as nothing |
| Medium | Two people close together: the tap talked to the wrong one, also at the edge of a speech bubble | The one you tap is the one you get |
| Medium | A save made on the eastern pier woke up in the office | The pier counts as part of the city |
| Medium | Five rooms (Linker, Load Balancer, Opera(), Port 53, Department of Forms) had a stray strip of floor and a camera that was off | A line of the plan was read wrongly |
| Low | Very rarely one step threw the hero through a wall (seen once in all the playtests of the big game and once in the demo) | A mistake in Godot itself, now checked twice |
| Low | A double tap on a number in the fitting minigames caused a hidden error | The second tap does nothing |
| Low | The item list in a fight did not fit on short screens with 15 things in it | It fits |

The demo got the same fixes for damaged saves, touches and the wall. There is no new demo APK, but it still builds.

## 4. Bugs still open

No known bug of the big game stops anybody. Small things that are left:

- "NO DAMAGE" can lie over the heroes for a moment on small screens.
- The marker on the city map covers part of the words "THE DOCKS".
- The demo has no help after lost fights: one very clumsy tester of 200 lost 53 times to BLEEDER at level 1 and never got past it. (An earlier version of this report named THE STEWARD by mistake.) Fixed in demo 0.8.1.

## 5. Where players get stuck or die

Win rates of the three bots that try to win. The "beginner" taps late or not at all and always picks the same attack, so it is probably
worse than most people.

**Goals reached**

| Goal | skilled | average | beginner |
|---|---|---|---|
| a step of the story | 100% of 219 | 100% of 439 | 98% of 214 |
| a whole side case | 96% of 96 | 99% of 232 | 89% of 108 |
| a minigame | 100% of 206 | 96% of 456 | 96% of 209 |
| a single fight | 100% of 276 | 99% of 559 | 78% of 255 |

Out of the 16 whole games:

| Seed | Bot | Screen | Minutes | Fights won / lost / left | Level | Memory at the end |
|---|---|---|---|---|---|---|
| 50000 | skilled | 720x1280 | 76 | 120 / 0 / 3 | 30 | 235 MB |
| 50001 | average | 1080x2340 | 89 | 116 / 0 / 2 | 30 | 313 MB |
| 50002 | average | 720x1600 | 100 | 123 / 0 / 2 | 30 | 237 MB |
| 50003 | beginner | 1080x2520 | 255 | 121 / 32 / 32 | 30 | 313 MB |
| 50004 | skilled | 1600x2560 | 81 | 123 / 0 / 2 | 30 | 333 MB |
| 50005 | average | 1812x2176 | 90 | 120 / 0 / 1 | 30 | 325 MB |
| 50006 | average | 480x800 | 90 | 112 / 1 / 0 | 30 | 240 MB |
| 50007 | beginner | 1080x1920 | 165 | 113 / 7 / 23 | 30 | 313 MB |
| 50008 | skilled | 720x1280 | 76 | 115 / 0 / 3 | 30 | 233 MB |
| 50009 | average | 1080x2340 | 91 | 113 / 0 / 4 | 30 | 313 MB |
| 50010 | average | 720x1600 | 99 | 124 / 0 / 1 | 30 | 237 MB |
| 50011 | beginner | 1080x2520 | 236 | 125 / 42 / 11 | 30 | 313 MB |
| 50012 | skilled | 1600x2560 | 74 | 122 / 0 / 2 | 30 | 333 MB |
| 50013 | average | 1812x2176 | 95 | 116 / 0 / 2 | 30 | 325 MB |
| 50014 | average | 480x800 | 88 | 118 / 0 / 2 | 30 | 240 MB |
| 50015 | beginner | 1080x1920 | 253 | 122 / 36 / 20 | 30 | 313 MB |

The hardest fights for the beginner are the wanted enemies (`bo…` in the table, hard on purpose) and, in the main story, THE SCHEDULER, O2, O3, the FIREWALL and
THE COLLECTOR. The first wall comes early: PEEPHOLE and DEAD STORE at ASSERT's flat (chapter 2), where the beginner wins only about a third of the tries. Lost tries
make the enemy weaker, so all four beginners got to the last page.

Three cases take longer than the bots' normal time limit and were played again with more time: parity (won, 27 min, 0 findings), bo4 (won, 8 min, 0 findings), deep (won, 26 min, 0 findings).

**Fights by step of the story: tries won**

| Step | skilled | average | beginner |
|---|---|---|---|
| 0 alley | 100% of 5 | 100% of 11 | 100% of 3 |
| 4 flat | 100% of 13 | 97% of 30 | 24% of 21 |
| 5 cron | 98% of 123 | 87% of 134 | 60% of 86 |
| 7 archive | 100% of 7 | 100% of 13 | 38% of 8 |
| 8 redactor | 100% of 9 | 100% of 17 | 68% of 28 |
| 9 sign | 100% of 16 | 91% of 33 | 85% of 20 |
| 10 gate7 | 100% of 6 | 100% of 23 | 67% of 9 |
| 11 make | 100% of 7 | 100% of 17 | 67% of 6 |
| 12 canteen | 100% of 12 | 97% of 35 | 59% of 27 |
| 13 line | 100% of 5 | 97% of 31 | 88% of 16 |
| 14 osco | 100% of 24 | 100% of 45 | 65% of 37 |
| 15 union | 100% of 9 | 100% of 10 | 50% of 4 |
| 16 smelter | 100% of 11 | 99% of 74 | 81% of 59 |
| 17 linker | 100% of 16 | 96% of 53 | 92% of 13 |
| 18 testfloor | 100% of 23 | 100% of 32 | 57% of 7 |
| 19 o2meet | 98% of 84 | 96% of 166 | 85% of 111 |
| 20 harbour | 100% of 3 | 95% of 21 | 75% of 8 |
| 21 customs | 100% of 7 | 100% of 14 | 82% of 11 |
| 22 yard | 100% of 12 | 100% of 33 | 94% of 16 |
| 23 symlink | 100% of 14 | 100% of 53 | 77% of 22 |
| 24 ofast | 100% of 21 | 98% of 53 | 89% of 19 |
| 25 beacon | 100% of 12 | 100% of 33 | 65% of 17 |
| 26 cable | 92% of 13 | 95% of 41 | 67% of 12 |
| 27 firewall | 100% of 15 | 100% of 24 | 48% of 21 |
| 28 letters | 100% of 55 | 98% of 226 | 84% of 103 |
| 29 gran | 100% of 34 | 100% of 54 | 84% of 19 |
| 30 malloc | 100% of 4 | 100% of 12 | 75% of 4 |
| 31 oom | 100% of 15 | 100% of 25 | 50% of 16 |
| 32 plant | 100% of 8 | 100% of 29 | 65% of 26 |
| 33 lost | 100% of 8 | 100% of 24 | 75% of 12 |
| 34 lost2 | - | 100% of 3 | 75% of 8 |
| 35 office2 | 100% of 82 | 98% of 165 | 84% of 73 |
| 36 lanyard | 100% of 1 | 100% of 11 | 40% of 5 |
| 37 balancer | 100% of 16 | 97% of 74 | 66% of 92 |
| 38 gala | 100% of 27 | 98% of 49 | 77% of 26 |
| 39 boardroom | 100% of 8 | 100% of 10 | 67% of 3 |
| 40 o2 | 100% of 14 | 93% of 29 | 50% of 36 |
| 41 replaced | 100% of 10 | 100% of 21 | 67% of 3 |
| 42 prove | 100% of 11 | 86% of 14 | 75% of 4 |
| 43 latent | 93% of 30 | 96% of 47 | 66% of 62 |
| 44 mini | 100% of 17 | 100% of 23 | 64% of 11 |
| 45 cabin | 99% of 130 | 99% of 290 | 86% of 137 |
| 46 woods | 100% of 22 | 96% of 26 | 84% of 25 |
| 47 volatile | 100% of 8 | 100% of 22 | 80% of 10 |
| 48 tree | 100% of 7 | 100% of 39 | 57% of 30 |
| 49 museum | 94% of 33 | 98% of 87 | 76% of 82 |
| 50 gatehouse | 98% of 64 | 96% of 270 | 73% of 92 |
| 51 auction | 100% of 13 | 100% of 18 | 62% of 8 |
| 52 ines | 94% of 17 | 100% of 25 | 90% of 30 |
| 53 pam | 100% of 8 | 100% of 18 | 67% of 9 |
| 54 mainframe | 100% of 33 | 99% of 77 | 79% of 56 |
| 55 gather | 99% of 314 | 98% of 325 | 78% of 181 |
| 56 crossing | 100% of 7 | 100% of 22 | 80% of 10 |
| 57 rings | 100% of 39 | 100% of 47 | 57% of 90 |
| 58 o3 | 100% of 13 | 100% of 19 | 53% of 17 |
| 59 last | - | 100% of 8 | 67% of 3 |

**Fights: tries won, hardest first**

| Fight | skilled | average | beginner |
|---|---|---|---|
| bo1_5 | - | 100% of 3 | 0% of 4 |
| bo4_4 | 100% of 4 | 50% of 6 | 0% of 4 |
| bo2_5 | - | 83% of 6 | 0% of 4 |
| scheduler | 100% of 8 | 100% of 8 | 27% of 26 |
| bo7_4 | 100% of 5 | 100% of 4 | 0% of 7 |
| bo4_3 | 100% of 3 | 100% of 3 | 29% of 7 |
| o2 | 100% of 8 | 92% of 13 | 38% of 26 |
| bo4_2 | - | 100% of 7 | 38% of 8 |
| o3 | 100% of 8 | 85% of 13 | 25% of 12 |
| sirena | 100% of 1 | 100% of 2 | 33% of 3 |
| firewall | 100% of 6 | 93% of 14 | 40% of 20 |
| balancerb | 100% of 4 | 100% of 12 | 41% of 17 |
| kraken | 100% of 4 | 100% of 2 | 25% of 4 |
| collector | 100% of 5 | 100% of 9 | 44% of 16 |
| curator | 100% of 4 | 92% of 13 | 36% of 11 |
| forkbomb | - | 100% of 3 | 64% of 11 |
| peephole | 100% of 4 | 100% of 9 | 40% of 10 |
| butlers | 100% of 3 | 100% of 2 | 33% of 3 |
| mainframe | 100% of 7 | 100% of 11 | 43% of 14 |
| bo2_3 | 100% of 2 | 100% of 6 | 25% of 4 |
| tree | 100% of 1 | 92% of 12 | 50% of 8 |
| oom | 100% of 8 | 100% of 13 | 43% of 14 |
| krn3 | 100% of 12 | 100% of 15 | 56% of 25 |
| os | 100% of 4 | 100% of 10 | 64% of 14 |
| deadstore | 100% of 8 | 94% of 18 | 38% of 8 |
| wood2 | 100% of 6 | 98% of 44 | 56% of 27 |
| bo3_3 | 100% of 2 | 100% of 6 | 50% of 4 |
| deadlock | 100% of 1 | 100% of 5 | 67% of 6 |
| subagents | 100% of 2 | 100% of 3 | 0% of 1 |
| krn2 | 100% of 19 | 100% of 30 | 61% of 33 |
| bo3_2 | 100% of 5 | 100% of 5 | 33% of 3 |
| redactor | 100% of 6 | 100% of 10 | 67% of 12 |
| bo4_5 | 100% of 2 | 80% of 5 | - |
| cld4 | 94% of 18 | 96% of 48 | 63% of 27 |
| mini | 100% of 13 | 100% of 10 | 33% of 6 |
| wood1 | 97% of 30 | 98% of 59 | 71% of 55 |
| bleeder | 100% of 1 | 100% of 4 | 67% of 3 |
| bear | - | 100% of 7 | 0% of 1 |
| lak4 | 100% of 15 | 94% of 51 | 61% of 18 |
| usr4 | 100% of 28 | 92% of 49 | 76% of 37 |
| bo8_4 | 100% of 1 | 100% of 5 | 67% of 3 |
| bo7_5 | 100% of 2 | 88% of 8 | - |
| bo9_5 | 100% of 4 | 80% of 5 | 100% of 1 |
| bo2_2 | - | 100% of 8 | 50% of 2 |
| latent2 | 98% of 52 | 98% of 91 | 69% of 52 |
| hil4 | 100% of 53 | 93% of 73 | 73% of 37 |
| tmp3 | 97% of 37 | 92% of 59 | 79% of 24 |
| regression | 100% of 6 | 100% of 13 | 33% of 3 |
| lak2 | 97% of 31 | 95% of 79 | 76% of 33 |
| bo1_4 | 100% of 4 | 100% of 5 | 50% of 2 |
| cld1 | 97% of 31 | 96% of 54 | 83% of 59 |
| bo3_4 | 100% of 5 | 100% of 5 | 50% of 2 |
| bo8_5 | 100% of 1 | 100% of 10 | 0% of 1 |
| hil2 | 98% of 114 | 97% of 153 | 77% of 95 |
| tmp4 | 100% of 39 | 94% of 71 | 81% of 37 |
| cld3 | 100% of 30 | 96% of 56 | 81% of 36 |
| lak3 | 100% of 53 | 97% of 143 | 76% of 62 |
| dck3 | 100% of 29 | 99% of 84 | 73% of 37 |
| latent1 | 98% of 51 | 100% of 104 | 78% of 67 |
| usr3 | 100% of 33 | 100% of 66 | 75% of 40 |
| blg4 | 100% of 37 | 97% of 97 | 82% of 57 |
| blg3 | 96% of 56 | 98% of 123 | 82% of 73 |
| cld2 | 100% of 35 | 100% of 64 | 82% of 55 |
| krn1 | 100% of 11 | 100% of 15 | 71% of 7 |
| hil3 | 99% of 94 | 99% of 129 | 81% of 77 |
| lak1 | 93% of 28 | 98% of 62 | 87% of 23 |
| blg2 | 100% of 47 | 98% of 136 | 86% of 70 |
| dck1 | 100% of 49 | 98% of 156 | 84% of 69 |
| hil1 | 97% of 36 | 100% of 42 | 83% of 23 |
| dck4 | 97% of 36 | 98% of 60 | 85% of 27 |
| dck2 | 100% of 48 | 97% of 117 | 89% of 56 |
| symlinkb | 100% of 4 | 100% of 16 | 80% of 5 |
| ofast | 100% of 6 | 100% of 16 | 75% of 4 |
| watchdog | 100% of 3 | 100% of 17 | 90% of 10 |
| blg1 | 100% of 34 | 99% of 75 | 91% of 43 |
| usr2 | 100% of 20 | 100% of 37 | 93% of 28 |
| tmp2 | 100% of 25 | 98% of 47 | 95% of 22 |
| tmp1 | 100% of 25 | 100% of 59 | 93% of 27 |
| landlord | 100% of 2 | 100% of 4 | 100% of 2 |
| bo7_1 | 100% of 3 | 100% of 6 | 100% of 4 |
| bo1_2 | 100% of 2 | 100% of 6 | 100% of 2 |
| bo4_1 | 100% of 2 | 100% of 7 | 100% of 2 |
| bo8_3 | 100% of 1 | 100% of 9 | 100% of 2 |
| panics | 100% of 1 | 100% of 6 | 100% of 1 |
| bo3_5 | 100% of 6 | 100% of 5 | - |
| usr1 | 100% of 20 | 100% of 44 | 100% of 23 |
| scrubber_first | 100% of 8 | 100% of 14 | 100% of 5 |
| scabs | 100% of 2 | 100% of 6 | 100% of 4 |
| bo7_2 | 100% of 4 | 100% of 4 | 100% of 4 |
| bo7_3 | 100% of 3 | 100% of 5 | 100% of 4 |
| room2207 | 100% of 5 | 100% of 3 | 100% of 2 |
| chaosmonkey | 100% of 4 | 100% of 2 | 100% of 2 |
| bo9_3 | 100% of 5 | 100% of 4 | 100% of 1 |
| bo9_4 | 100% of 2 | 100% of 8 | - |
| bo2_4 | 100% of 2 | 100% of 6 | 100% of 1 |
| bo8_1 | - | 100% of 8 | 100% of 2 |
| bo8_2 | 100% of 1 | 100% of 7 | 100% of 2 |
| bo2_1 | 100% of 1 | 100% of 6 | 100% of 3 |
| bo3_1 | 100% of 4 | 100% of 5 | 100% of 2 |
| bo9_2 | 100% of 3 | 100% of 6 | 100% of 1 |
| bo9_1 | 100% of 2 | 100% of 3 | 100% of 2 |
| spam | 100% of 3 | 100% of 4 | 100% of 5 |
| bo1_1 | 100% of 1 | 100% of 7 | 100% of 2 |
| bo1_3 | - | 100% of 5 | 100% of 1 |
| copypasta | 100% of 1 | 100% of 5 | 100% of 3 |

Not met by these three: none

**Minigames solved: 240 of 241 tried. Not solved every time**

| Minigame | skilled | average | beginner |
|---|---|---|---|
| chest7 | - | 100% of 4 | 0% of 1 |
| coldpanel | 100% of 2 | 100% of 2 | 0% of 1 |
| ducts | 100% of 1 | 50% of 2 | 100% of 3 |
| halting | - | 100% of 1 | 50% of 2 |
| labelsort | 100% of 1 | 50% of 2 | 0% of 1 |
| leastpriv | 100% of 1 | 50% of 2 | - |
| privacy | - | 67% of 3 | - |
| q_goldfish | 100% of 1 | 100% of 1 | 67% of 3 |
| q_milkfloat | - | 0% of 1 | 100% of 1 |
| repeater | 100% of 2 | 100% of 1 | 0% of 1 |
| shanty | - | 100% of 3 | 0% of 1 |
| socks | 100% of 2 | 50% of 2 | 100% of 1 |
| tuesday | 100% of 1 | 50% of 2 | 100% of 2 |
| xabstractgar | - | 50% of 2 | 100% of 3 |
| xanchortags | - | 100% of 1 | 50% of 2 |
| xbilllading | - | 75% of 4 | 100% of 1 |
| xcontinuousd | 100% of 3 | 50% of 2 | - |
| xdeepcopypor | 100% of 1 | 50% of 2 | 100% of 1 |
| xfusebox | 100% of 1 | 0% of 1 | 100% of 2 |
| xmarblepipel | 100% of 3 | 50% of 2 | - |
| xsharedrespo | 100% of 1 | 50% of 2 | 100% of 1 |
| xsinglesigno | 100% of 1 | 100% of 1 | 0% of 1 |
| xsocketwrenc | - | 50% of 4 | 100% of 1 |
| xstickybit | - | 75% of 4 | 100% of 1 |
| xthreepillar | - | 50% of 2 | 100% of 1 |
| xtincantelep | - | 67% of 3 | - |

The misses are players who left the minigame. A separate test solves all 241 with five kinds of players.

## 6. Performance and memory

Measured on the test machine without a picture, so it shows growth and slowdown, not how fast your phone is.

| Bot | Memory every 15 min (MB) | Time per frame, first and last hour (ms) |
|---|---|---|
| average | 272 275 280 281 288 290 298 300 300 305 309 310 314 | 4.3, 2.8 |
| explorer | 142 181 185 183 183 186 187 188 193 193 191 194 194 | 5.7, 4.9 |
| menu | 215 228 218 221 224 294 233 323 256 294 289 272 280 | 3.2, 4.0 |
| idle | 137 137 137 137 137 137 137 137 137 137 137 137 137 | 2.0, 2.1 |
| chaos | 222 234 221 222 237 236 237 237 225 226 226 226 238 | 2.9, 2.9 |
| skilled | 268 277 280 284 288 299 302 305 311 310 313 314 319 | 2.9, 2.8 |

- Six sessions of 200 minutes each without a pause. Frame times do not grow. Memory rises slowly while new places and texts are seen for the first time
  (about 50 MB in 200 minutes at most for the bots that play normally); the bot that stays in one place stays at 137 MB for all 200 minutes. The leak test finds nothing
  that stays behind.
- Loading the city takes 1 to 2.5 seconds in one frame here. On a phone that shows as a short stop when a game is loaded.
- Walking, sprite switching, the monorail, doors, the start of fights and the beat of the music were timed at 30, 60, 90 and 120 frames a second: the same on all four.
- With a picture, drawn without a graphics chip (your phone has one): 1,350 to 1,590 draw calls in each sector, 60 to 75 ms a frame everywhere, no sector stands out. The city was
  ready after 1.3 seconds.

## 7. What could not be tested

- **Android itself.** The machine has no hardware support for an emulator. The APK was built, checked (signature, alignment, contents) and its game files were started
  on the computer, but it has never run on a phone.
- Sound was checked by numbers only (every tune exists, plays, and keeps its beat); nobody listened to it.
- Real calls, screen lock and other apps taking the sound were imitated with the messages Android sends, not with a real phone.
- In the fast playtests the beat of a fight runs on the game's clock and not on the music. The match with the music was only checked in the real-time test of the opening.
- Heat, battery, and what a real finger does.

**Five minutes on your phone**

1. Install over 0.9.31 without removing it. Your save must be there, and the home screen must say 0.9.32.
2. Walk, talk to somebody, fight once: do the taps match the beat of the music?
3. In a fight, swipe to the home screen, wait ten seconds, come back.
4. Lock the screen in the middle of a conversation, unlock, tap on.
5. Swipe the app away from the list of recent apps, open it, CONTINUE: are you where you were?
6. Use the back button in the bag, in the case file and in the street.
7. If you are at the Cable Landing, the Deep Wood or Mainframe Manor: go through the door.
8. Look at the top edge: does the camera hole cover anything?

## 8. Suggestions that need your decision

Nothing of this was changed in 0.9.32. Mislav said yes to all five; they are in 0.9.33 (see LOG.md).

1. **PAM's question near the end** lists every clue you have, up to 32 rows, and a wrong answer ends the talk. The beginner needed more than 20 tries
   in 2 of 4 whole games. Idea: show only four or five clues.
2. **PEEPHOLE and DEAD STORE at ASSERT's flat** are a jump in difficulty for beginners, right after the first alley. Idea: make them slightly weaker.
3. **The terminal at the very end** (about 90 seconds) cannot be skipped.
4. **Sliding from one button to another** presses the second one. Many apps press nothing then.
5. **Bosses in the demo** could lose health after lost tries as well, as enemies in the big game do. Until now they only lost strength.

---

# Details

## How the game is supposed to behave

The list everything was tested against, taken from the scripts, the data files, LOG.md and PLAN.md.

- Portrait only. Touch only: a thumb anywhere is the stick, a quick tap on nothing is a ping, a tap on a bubble or a symbol talks, reads, enters.
- The game opens in an alley that cannot be left before its scene and its fight are done.
- The main case has 61 steps in 12 chapters and can always be finished. 100 side cases, 8 collections, 241 minigames, 487 doors to enter, 105 encounters.
- Fights go in turns. A tap on the beat makes attacks stronger and incoming hits weaker; a missed tap never costs the turn. Damage shown before the choice is what comes out.
- Won: XP and tokens, once. Lost: "Again" or "Come back later", nothing else is lost, and each lost try makes the enemy a little weaker (down to about two thirds). Every fight but the first can be left.
- TRACE and TEMP share one level (30 at most) and one XP count.
- Minigames cannot be lost. A hint comes after two slips or 40 seconds, they can be left, and TEMP can take over.
- Shops take exactly the price shown; nobody can go below 0 tokens; every reward, box and piece of a collection is given once.
- Saves on every door, after every scene, on pause and on the way out. A new case asks before it replaces the old one. A damaged save falls back to the one before.
- The back button closes what is open, one thing at a time, and opens the case file in the street.
- Nobody walks through walls, off the map or onto somebody else, and nobody is ever stuck. The Kernel's island can only be reached by boat.
- The same speed at 30, 60, 90 and 120 frames a second, on every shape of screen, clear of notches.

## The testers

| Bot | How it plays |
|---|---|
| skilled | reacts in 0.16 s, 0.03 s off the beat, reads the enemy, uses items |
| average | reacts in 0.4 s, 0.085 s off the beat, sometimes misses a button or picks wrong |
| beginner | reacts in 0.8 s, 0.15 s off the beat, forgets to tap, falls for fakes, always the same attack, ignores hints |
| chaos | random and very fast taps and swipes, several fingers at once |
| idle | does nothing |
| explorer | runs into walls, corners and edges, tries to leave the map, takes shortcuts |
| menu | pause, back button, app to the background, app closed while saving, start again, at bad moments |

After every frame they check: script errors, a hero inside a wall or off the map, jumps, tokens and items against what was paid, health, levels, the save against the game,
screens nothing gets past, and long standing still. They live in `tests/playtest/` and are not in the APK.

## Other tests

On the final code, or on the version with all but the last fix (which only touches the fitting minigames; those were tested again):

- The game's own older tests: save, combo, board, hurt, alley, walk, talk (4,065 conversations), chaos (120 odd players), share, bubbles (487 doors), tunes, leave (175 fights), signs, ships,
  minigames (1,205 rows, all solved), content, trains, leak, pop (104 changes of order, 0 pixels off), title loop, ferry, perf, and touch in real time. All pass.
- On the files unpacked from the finished APK, on the computer: the save test, the touch test in real time, ten minutes of the chaos bot, ten minutes of the menu bot. No error.
- A save made by the 0.9.31 APK goes on in 0.9.32 (played three steps further).
- The APK: signed (v2 and v3) with the same key as 0.9.31, same package name, code 35, aligned, 64 and 32 bit, all data, scripts, music and fonts inside, no test files, no keys.

- Hurt saves: 101 kinds of broken save and settings files, and the app killed at every point of saving. No problem left (137 before).
- 61,283 taps on all 241 minigames, twice on everything: no error. 316,559 steps along walls: none goes through.
- Pictures: 501 rooms, 241 minigames, 105 encounters, the whole city and every menu, looked at for mistakes; menus and fights also at 480x800 and 1080x2400 with a notch
  and at 1536x2048.
- Demo: 200 whole games, 198 finished. One tester stood in a corner (its own fault), one never got past BLEEDER. 114 hurt saves without a problem.

## Findings of the testers that were not bugs of the game

| Seed | Bot | What it said | What it was |
|---|---|---|---|
| 10236 | explorer | thrown across the map | **real**: thrown through a wall, fixed |
| 10378 | menu | could not walk on | the tester wanted out of the alley that is shut on purpose |
| 10652 | beginner | no way to somewhere the case leads | its way finding gave up in a narrow lane; it finished |
| 10836 | explorer | outside the map | **real**: the eastern pier, fixed |
| 11235 | menu | lost when the app was closed | it compared the save after changing something itself |
| 20333 | skilled | no way to somewhere the case leads | the same |
| 20895 | menu | error Invalid access to property or key '1' on a base object | **real**: double tap in a fitting minigame, fixed |
| 21113 | average | no way to somewhere the case leads | the same |
| 50002 | average | nothing gets past this screen | PAM's long list: many wrong answers; finished |
| 50007 | beginner | nothing gets past this screen | PAM's long list: many wrong answers; finished |
| 50015 | beginner | nothing gets past this screen | PAM's long list: many wrong answers; finished |

Notes on every run that was thrown away or repeated:

main1: [10015, 10174, 10171, 10176, 10175, 10216, 10229, 10228, 10214] thrown away and repeated. 10015: the tester closed the app in a way no phone does; the others: the files of the game were moved while the testers ran.
main1: 10181 too: the tester opened a minigame without stopping the street, and an enemy walked in.
main1: 10313 repeated: cut off by the batch's own limit of 400 s while the machine was busy; it finishes. Runs under way when the batch moved to the version with the wall fix (about seed 10410) were started again.
main1 10378: the tester wanted something outside the opening alley, which is shut on purpose. Kept in the results.
main1 10652: the tester's own way finding gave up on a door in a wall (it finished the case later). Kept in the results.
Demo tester 133 (seed 133, 960x1280): walked into a corner beside the bolted gate and never turned round; it could walk away. A fault of that older tester.
main1 11235: the tester switched a flag on after starting again and before it had compared. Kept in the results.
main2 20333: the same way-finding fault of the tester as 10652, from the same narrow lane; a search by foot shows the lane is open.
full 50002 repeated: the tester flung PAM's long list of clues back and forth and never stopped at the row it wanted; it drags slowly now. I stopped the run.
main2 21113: the same way-finding fault as 10652 and 20333; the tester now goes back out of a narrow lane the way it came.
fresh.jsonl: started before the last fix (fitting minigames), stopped when that came. The fresh round that counts is final.jsonl.

## After the report: 0.9.33 and 0.9.35

The five suggestions and "no action button through walls" were played by the same bots, all with new seeds:

| Round | Version | Playtests | Runs with a finding |
|---|---|---|---|
| `r33` | 0.9.33 before the last fix | 500 | 1 (seed 70437: two answers at once left the title screen dead; fixed) |
| `r33full` | the same, whole games | 4, all finished | 0 |
| `r33b` | 0.9.33 with the fix | 200 | 0 |
| `r35` | 0.9.35 | 80 | 0 |
| demo | demo 0.8.1 | 40 whole games, all finished | 0 |

One demo run logged a script error at its very end, because the tester quit while the last terminal was still writing.
