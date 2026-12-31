# Dangling Pointer

A neon noir RPG set inside an ageing production server. You are TRACE, an investigator process: a blue square with a
radar ping inside. Godot 4.6.3, GDScript, Compatibility renderer. All art is drawn in code; all audio is synthesised by
`tools/make_audio.py` (effects) and `tools/make_music.py` (songs).

The first, small version of the game is in [demo/](demo/README.md). It is retired, and has its own version numbers, Android package
and save, so both can be installed side by side. The package of this game is `com.danglingpointer.game2`: that name stays,
or updates would no longer install over older builds.

- [PLAN.md](PLAN.md): design, city, story (spoilers)
- [LOG.md](LOG.md): what was built, decided and tested

The story, people, puzzles, shops' prices, enemies and the city plan are text files in `data/`. The format is explained
at the top of `src/content.gd`; `tests/content.tscn` checks it for mistakes.

## Build

`KEYSTORE=... KEYPASS_FILE=... tools/build_apk.sh` (the key is not in this repository). Raise `version/code` in
`export_presets.cfg` for every build you hand out. 

After changing the city plan (`tools/city_def.gd`) run the baker, and then, also after moving or adding people or doors
in the city, the second tool:

```
godot --headless --path . res://tools/bake.tscn      # writes data/city.dat; every line with a ! is something to put right.
                                                     # FIT=1 in front: suggests places for buildings in blocks that have no door
godot --headless --path . res://tools/street.tscn    # writes data/street.dat: who stands where, wild enemies, what can be reached
```

## Test

```
godot --headless --path . --import
tests/playtest/batch.py run NAME main:1500:20000                             # hundreds of playtests by seven kinds of testers with nothing but fingers; report, tables, replay
godot --headless --path . res://tests/playtest/walls.tscn                    # nobody walks through a wall
godot --headless --fixed-fps 60 --path . res://tests/playtest/saves.tscn     # a hundred broken saves, and the app killed while saving
godot --headless --fixed-fps 60 --path . res://tests/playtest/twice.tscn     # two taps at once on every minigame
godot --headless --fixed-fps 60 --path . res://tests/playtest/fingers.tscn   # touches that go wrong
godot --headless --fixed-fps 60 --path . res://tests/playtest/fps.tscn -- 60  # run with 30, 60, 90 and 120 and compare: the same at 30, 60, 90 and 120 frames a second
tests/playtest/cover.py make /tmp/copy                                        # a copy with counters: which rooms, people, fights, answers did the testers reach? (cover.py sum)
tests/playtest/batch.py run NAME people:1000:200000                          # round 2 (play2.gd): runner, completionist, breaker, edge, clumsy, returning; also visits, wanted, mutants, hundred, whole
godot --headless --fixed-fps 60 --path . res://tests/playtest/instant.tscn   # two taps in one frame, and tapping quickly through a talk: nothing is bought, used or answered twice or by accident
godot --headless --fixed-fps 60 --path . res://tests/playtest/rules.tscn     # rules that planted bugs broke without anybody noticing: defence, saves of beaten enemies, silence at 0, trains, lost fights
godot --headless --fixed-fps 60 --path . res://tests/playtest/extremes.tscn  # huge numbers, nothing left, years of playing time
godot --headless --path . res://tests/playtest/sound.tscn                    # the volume is set only while it changes (an engine crash, very rare)
tests/playtest/full.sh                                                       # no room left on the phone: the old save must stay (needs root)
tests/playtest/chain.py 1 12                                                 # the app killed for real, again and again, on one save
godot --headless --path . res://tests/playtest/update.tscn -- check DIR      # saves made by older versions ("make" in the old one): nothing may be lost
tests/playtest/plants10.py                                                   # ten planted bugs, one at a time, in throwaway copies
godot --headless --path . res://tests/content.tscn                           # mistakes in the content files
godot --headless --path . res://tests/nowall.tscn                                 # nothing can be used through a wall, everything from this side of it
godot --headless --path . res://tests/walk.tscn                              # can every place be reached, does anybody block a way
godot --headless --path . res://tests/talk.tscn                              # every conversation outside the cases, to its end
godot --headless --fixed-fps 60 --path . res://tests/save.tscn               # save and load
godot --headless --fixed-fps 60 --path . res://tests/combo.tscn              # combos end with their target, the fallen leave the turn order
godot --headless --path . res://tests/signs.tscn                             # can you see every door, and the name on its roof
xvfb-run godot --path . --resolution 720x1600 res://tests/heard.tscn         # who says what in the street, and does it repeat
xvfb-run godot --path . res://tests/ferry.tscn                                # the boat to the Kernel and back, and its door
godot --headless --path . res://tests/ships.tscn                             # two hours at sea: does any ship hit anything
godot --headless --path . res://tests/bubbles.tscn                           # do the door bubbles point at their doors
godot --headless --path . res://tests/board.tscn                             # the case board and the chapter cards, with real taps, at every step of the story
xvfb-run godot --fixed-fps 60 --path . --resolution 720x1600 res://tests/credits.tscn   # the credits and the licences, opened and closed by touch
godot --headless --path . res://tests/hurt.tscn                              # what the heroes mutter when hurt: how often, repeats, width
godot --headless --path . res://tests/share.tscn                             # room of its own for everybody and everything, free doorsteps
godot --headless --path . res://tests/chaos.tscn -- 1 700                    # hundreds of odd players (first seed, how many) through every script, start to 100 %: early, late, killing the app, leaving fights
godot --headless --fixed-fps 30 --path . res://tests/leave.tscn              # every story fight lost, left and won: leaving one must undo the talk it was in
godot --headless --fixed-fps 30 --path . res://tests/players.tscn -- 1 .05 poker min:30   # testers with other habits: story, quitter, early, poker, masher (save:FILE starts there, hop moves about)
godot --headless --fixed-fps 60 --path . res://tests/minigames.tscn -- 1 0/4 all hints   # five kinds of player at every minigame (part 0 of 4)
godot --headless --fixed-fps 30 --path . res://tests/marathon.tscn -- 1 .08 goal:all hand:reads jump   # the whole game, start to finish (goal main, side, collect, explore, all; hand reads, plain, tired)
godot --headless --fixed-fps 30 --path . res://tests/leak.tscn -- 1 .01 calm only:fight rounds:14   # does anything pile up in memory (without "only:": everything, a long run)
godot --headless --path . res://tests/alley.tscn   # nothing to read, enter or talk to around the opening scene
godot --headless --path . res://tests/tunes.tscn                             # which song plays where
godot --headless --fixed-fps 30 --path . res://tests/bot.tscn -- 61 .08 all  # plays the whole game: seed, clumsiness, side cases too
godot --headless --fixed-fps 30 --path . res://tests/bot.tscn -- 61 .08 quick     # fights won at once but paid: where the XP of each level comes from
                                                                                 # add all (every side case) or calm (nobody in the streets to fight)
godot --headless --fixed-fps 60 --path . res://tests/balance.tscn -- 3 .08   # every encounter with three habits
xvfb-run godot --path . --resolution 720x1600 res://tests/touch.tscn         # the opening, by touch only
xvfb-run godot --path . --resolution 720x1280 res://tests/pop.tscn -- 0/16   # do buildings pop in or jump
xvfb-run godot --path . --resolution 720x1600 res://tests/title_loop.tscn -- 60   # does anything on the title screen jump
xvfb-run godot --path . --resolution 720x1600 res://tests/perf.tscn          # work per frame in every sector
```

`touch` and `perf` run in real time: start them with nothing else running.

© 2027 Mislav Mijatović. All rights reserved, see [LICENSE.md](LICENSE.md). The credits in the game are `data/credits.txt`.

Fonts: JetBrains Mono and Oxanium, SIL Open Font License (see `assets/fonts/OFL.txt`).
