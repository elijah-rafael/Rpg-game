# Dangling Pointer

A neon noir RPG set inside an ageing production server. You are TRACE, an investigator process: a blue square with a
radar ping inside. A canary is dead in an alley, a night auditor is missing, and every billboard says 211 days without an incident.

Godot 4.6.3, GDScript, Compatibility renderer. All art is drawn in code; all audio is synthesised by `tools/make_audio.py`.

- [PLAN.md](PLAN.md): design and plot (spoilers)
- [LOG.md](LOG.md): build log

**Controls:** drag anywhere to walk, tap a speech bubble to talk, tap empty ground to ping.
In battle the left button is TRACE and the right button is TEMP: press on the beat to hit harder, block and counter.

Fonts: JetBrains Mono and Oxanium, SIL Open Font License (see `assets/fonts/OFL.txt`).

## Build and test

The signed APK is on the [Releases page](https://github.com/elijah-rafael/Rpg-game/releases). To build it: `tools/build_apk.sh` (needs the signing key, which is not in this repository).

```
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . res://tests/bot.tscn -- 1 .1 side   # plays the whole story
godot --headless --fixed-fps 60 --path . res://tests/reach.tscn              # can every place be reached
godot --headless --fixed-fps 60 --path . res://tests/save.tscn               # save and load
godot --path . --resolution 1600x720 res://tests/touch.tscn                  # touch events only
```
