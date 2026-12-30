# Dangling Pointer Demo (0.x, retired)

The first, small version of the game, kept as it was at 0.8.0. It is no longer worked on. The real game is in the folder above.
It has its own Android package (`com.danglingpointer.game`) and save, so both can be installed side by side.

A neon noir RPG set inside an ageing production server. You are TRACE, an investigator process: a blue square with a
radar ping inside. A canary is dead in an alley, a night auditor is missing, and every billboard says 211 days without an incident.

Godot 4.6.3, GDScript, Compatibility renderer. All art is drawn in code; all audio is synthesised by `tools/make_audio.py`.

- [PLAN.md](PLAN.md): design and plot (spoilers)
- [LOG.md](LOG.md): build log

**Controls:** hold the phone upright. Drag anywhere to walk, tap a speech bubble to talk, tap empty ground to ping.
In battle the left button is TRACE and the right button is TEMP: press on the beat to hit harder, block and counter.

Fonts: JetBrains Mono and Oxanium, SIL Open Font License (see `assets/fonts/OFL.txt`).

## Build and test

To build the signed APK: `tools/build_apk.sh` (needs the signing key, which is not in this repository).

```
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . res://tests/bot.tscn -- 1 .1 side   # plays the whole story
godot --headless --fixed-fps 60 --path . res://tests/reach.tscn              # can every place be reached
godot --headless --fixed-fps 60 --path . res://tests/save.tscn               # save and load
godot --headless --fixed-fps 60 --path . res://tests/damaged.tscn            # broken saves and settings, touches that go wrong
godot --headless --fixed-fps 60 --path . res://tests/cases.tscn              # open and close every side case
godot --headless --path . res://tests/block.tscn                             # does anybody stand in the way
xvfb-run godot --path . --resolution 720x1280 res://tests/pop.tscn           # do buildings jump in front of each other
godot --path . --resolution 720x1600 res://tests/touch.tscn                  # touch events only
xvfb-run godot --fixed-fps 60 --path . --resolution 720x1280 res://tests/combat.tscn   # moves do the damage their buttons promise
godot --headless --fixed-fps 60 --path . res://tests/balance.tscn -- 6 .07   # is any one attack always best
tests/beta.sh 1 200 /tmp/beta   # 200 different testers play the whole game by touch, then a list of what broke
```
