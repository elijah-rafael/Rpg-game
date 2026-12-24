# Log
## 2026-12-24
- Researched Superstar Saga (Mario Wiki, Wikipedia): button-per-character, timed second hit, hammer shake timing, spiked/flying rules, BP combos, dodge/counter, first strikes, level-up bonus.
- Chose Godot 4.6.3 (mature patch release) with the Compatibility renderer, for the widest range of phones. Checksums of editor and templates verified.
- Read "touchpad wherever you press appears" as a floating joystick. A quick tap (no drag) is the radar ping.
- Built the whole game: city of seven districts plus a kernel ring, 17 interiors, about 70 townsfolk, five chapters, an epilogue and two endings, side jobs, shops, buses, levelling, ten equippable flags.
- Automated playthroughs (`tests/bot.tscn`) found and fixed: fights that never handed control back, a blocked corridor in the kernel, a side item nobody could reach. Fights were too easy, so enemies got more HP and hit harder.
- Added a tutorial to the first fight: time slows near each press, with one line of help.
- Closing the game during the ending now replays the ending instead of losing it.
- Touch-only test (`tests/touch.tscn`) caught that an invisible layer swallowed every tap. Fixed before the first APK went out.
- Tests at 1.0.0: story finishes with both endings, saves reload at six points, every place reachable (two spots open only in chapter 4), touch test passes at 20:9 and 4:3.
- **1.0.0 (version code 1)**: first signed APK. Not yet run on a real phone.
