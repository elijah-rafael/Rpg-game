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

## Portrait (1.1.0)
- Mislav asked for portrait instead of landscape, so every screen was laid out again rather than rotated.
- World: camera shows a tall slice of the city; all 17 interiors redrawn tall and narrow so rooms fit the phone's width. The dungeons now climb (or, in the Garbage Collection plant, descend) and the sweep runs top to bottom.
- Fights: enemies up the screen, TRACE bottom left and TEMP bottom right, each straight above their own button. Attacks travel up and down.
- Menus, shops, bus and choices sit at the bottom, within reach of one thumb. Dialogue text wraps in a full-width box with the speaker standing on its edge.
- The layout leaves room for a camera notch and the gesture bar.
- Saves from 1.0 still load; if one was made indoors you start at that room's door, because the walls moved.
- Version code 2, same signing key, so it installs over 1.0.
- Replays showed loose timing could get stuck on the final boss, so it hits less hard, and every retry of any fight starts at full health against enemies that hit 12% softer than the last time.

## Traffic under glass (1.2.0)
- Mislav: cars and trains on the hero's level felt like GTA, as if you should be able to use them. Asked for another layer, or off the street, and to try several ideas.
- Tried in the real game: traffic under a street grating (deep, but every road looked like a railway), flying overhead (faded near the hero, still clutter in front), pulses of light in the road (clean, but no trains left), and a glass road over an underpass. Glass won: the traffic is still there, clearly out of reach, and can never cover anyone.
- New `src/traffic.gd` and `shaders/underpass.gdshader`: the lower level drops away from the kerbs as the camera moves. Cars are smaller and dimmer, one speed per lane. System Bus shows its eight lines under the tram.
- Bus stops still work as fast travel.
