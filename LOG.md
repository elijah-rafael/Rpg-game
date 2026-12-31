# Build log

**The numbers changed twice.** The big game was 2.0.0 to 2.0.5 at first and became 1.0.x on 2026-12-25. On 2026-12-28 its 1.0.0
became 0.8.0, and 1.0.1 to 1.0.28 became 0.9.1 to 0.9.28; there is no 0.9.0. This log uses the new numbers. The first, small game in
`demo/` keeps its own: 0.0.0 to 0.8.0, always with the word demo. Its 0.8.0 is a different game from the 0.8.0 in this log. Commit
messages, pull requests and older APKs still show the number they had on the day. The code, which Android goes by, never goes down.

## 0.9.36 (code 39), 2026-12-31

Asked by Mislav: a second stress test that doesn't trust the first. Everything is in STRESS_TEST_REPORT_2.md. Eight bugs fixed, nothing else changed:
- **A full phone wiped the save.** With no room left the engine says "saved" and leaves an empty file; after two saves the spare copy was gone too.
  Every save is read back now before it replaces the old one (`G._put`). Test: `tests/playtest/full.sh`.
- **Two taps in one frame** (slow phones): an upgrade bought twice for the first price, or above its maximum; a flag paid for twice; two hotfixes for
  one tap, the second for nothing; the next question answered by the tap on the last one. Test: `tests/playtest/instant.tscn`.
- **"New case" under a thumb on "Continue".** The buttons of the home screen rise into place, and a press on the one ended on the other. The question
  after it opened under the next tap: "Start over", and the story was gone. Buttons count once they stand still, and a new screen takes presses after a
  third of a second (`Ui.ready_at`).
- **Tapping quickly through a talk** answered the question that came up. Its answers take taps after a third of a second now (`Dlg.NOTICE`).
- **A very rare crash of the engine's sound thread** (godot issue 124217), seen once in the tests: it can happen whenever the volume of something that
  plays is set, and the game did that in every frame. Now it does so only while a song fades or the slider moves. Test: `tests/playtest/sound.tscn`.

## 0.9.35 (code 38), 2026-12-31

- 0.9.34 was handed out just before the last fix of 0.9.33 was in: two answers in the same instant on "Start a new case?" left the home screen dead.
- Credits, tapped while the home screen fades away after New case, opened unseen over the game and took every touch. It no longer opens then.

## 0.9.34 (code 37), 2026-12-31

Asked by Mislav: credits and a legal page, for a release on mislav.org instead of Google Play. Approved from pictures.
- **Credits**: a faint button at the top right of the home screen opens them (`src/credits.gd`, words in `data/credits.txt`): who made the game, how AI
  was used, what players may and may not do, privacy, flashing lights, no warranty, names, engine and fonts, contact.
- **Full licence texts**, one tap further. They come from the engine itself and `assets/fonts/OFL.txt`, which is now in the APK.
- **LICENSE.md**: the repository is public but not open source.
- **Letters of other languages** (ć, č, ž) in the game's font: two small files from the same version of JetBrains Mono, used when the first has no such letter.
- Test: `tests/credits.tscn`.

## 0.9.33 (code 36), 2026-12-31

Asked by Mislav: the five suggestions of the stress test, and no action button through a wall (the board could be read from the bedroom).
- **Walls**: the bubble, tapping somebody directly and people who speak up first all need a way to see each other now (`World.reaches`). Tables, counters,
  shelves and pillars are no walls. 88 people, doors and things could be used through a wall in some spot. Test: `tests/nowall.tscn`.
- **Showing a clue** (PAM, INIT): five to choose from, the right ones always among them (`Dlg._few`).
- **PEEPHOLE and DEAD STORE**: about an eighth less health and a seventh less strength.
- **The terminal at the end** has a Skip button; the back button does the same.
- **A finger that slides** from one button to another, or off it, presses nothing. One that rolls a little over the edge still counts.
- **Two answers in the same instant** (two fingers, or a finger and the back button) on "Start a new case?" left the title screen dead until the app was closed.
  Found by the chaos bot, seed 70437. Each question takes one answer now, in the demo too.
- **Demo 0.8.1** (code 12): enemies lose health as well as strength after a lost fight, and go on getting weaker for six losses. The report blamed THE STEWARD
  for the tester who got stuck, but it was BLEEDER; the change is for every fight.

## 0.9.32 (code 35), 2026-12-31

Asked by Mislav: a full stress test, everything found put right, and a report ([STRESS_TEST_REPORT.md](STRESS_TEST_REPORT.md)). Seven
kinds of testers with nothing but fingers played the real game (`tests/playtest/`), and every fix has a test.
- **Three doors of the main story could not be opened by touch**: CDROM stood exactly on the trapdoor at the Cable Landing, REGEX on the way
  into the Deep Wood, HEIR on the stairs of Mainframe Manor. Whoever comes first got every tap. They stand beside them now.
- **Damaged saves**: a save or settings file with a missing or wrong part could end in a black screen or an endless error. What can be mended is
  mended, otherwise the save before it is used.
- **Saves on the eastern pier** woke up in the office: the pier lies past the line that counted as the end of the city.
- **Touches**: a touch the phone takes away (a call, the swipe home) counted as a tap; a finger on a screen that closed could leave the next screen
  dead; the game was not saved on the way out while the case file was open, nor before a street fight.
- **Two people close together**: the tap went to the nearer one, whoever was tapped. The same at the edge of a speech bubble.
- **Five rooms** had a stray strip of floor under them and a camera that was off (a comment read as a line of the plan).
- **Jumps through a wall**: for a few exact spots Godot's `is_point_in_polygon` says "inside" of a building that is far away, and the hero was pushed to
  its edge. `World.inside` asks twice, and nobody is ever pushed further than they walked.
- A double tap on a number in the fitting minigames caused an error.
- The list of items in a fight fits on short screens with 15 things in it.
- The demo got the same fixes for damaged saves and touches. No new build of it.

## 0.9.31 (code 34), 2026-12-30

Asked by Mislav: collections are there to be found on your own, and not all of it should be outside.
- **No arrow to missing pieces.** 0.9.30 had one, and "ping here" for the hidden ones; both are gone. A collection has no arrow at all
  until every piece is found. Then it can lead to whoever collects them (`Cases.searching`).
- **Half of the pieces are inside now**: 35 of 80, in 25 more buildings (it was 10). Cats 4 of 8, all others about half, spread over
  their sector. The buildings can all be entered from the start. The 64 parity bits stay outdoors, because they only show up when you
  ping, and PARITY says so. The collectors say that some are indoors.
- Pieces that were already found stay found in old saves (the order of the `@col` lines is what saves remember: never change it).

## 0.9.30 (code 33), 2026-12-30

Asked by Mislav: a stress test of everything that can lock, break or confuse a player, from the first screen to 100 %, and everything
found put right. Thousands of odd players went through every script (`tests/chaos.tscn`), and testers with bad habits played the real
game: mashing, poking at everything, killing the app, doing things far too early (`tests/players.tscn`).
- **No fight holds anybody.** Boss and case fights could only be tried again. The screen after a loss now has "Come back later" for
  them too. The conversation the fight was in has then not happened (`G.snap`, `G.unsnap`). Running from a smaller case fight does the
  same; it used to count as won. Only the first fight in the alley can't be left. Test: `tests/leave.tscn`.
- **Saves survive updates.** Boxes and enemies without a name were remembered by their line number in the data file, so a new line
  above them could make a full box empty in an old save, and hold up a case. They go by their place now; `data/moved.txt` has the old
  names, and a box that wrongly says it is empty is refilled when the save is loaded (`Content.rename`, `Content.mend`).
- **A damaged save** falls back to the one before it (`save.json.bak`), and says so if both are gone. CONTINUE did nothing before.
- **Saved in the middle of a talk**: closing the app right after hiring TEMP, or after making up, no longer plays the scene twice.
  Switches that run out after seconds are not saved as on.
- **Collections**: the arrow led to the collector, who had nothing new to say. It leads to the nearest missing piece now, and says
  "ping here" for the hidden ones.
- **Holes in the paving** open as the story goes on. One that opened under your feet next to a wall held you there for good. The city is
  now checked with the holes of every chapter (`tests/walk.tscn`).
- **The bill for eleven million**: the arrow pointed at the wrong end of the room.
- **Things only TEMP said** were not said at all while TEMP was away: 20 lines that matter are TRACE's then (`MT:` in the scripts).
- **Too early**: LATHE, PICKET and the agency spoke of things that had not happened yet. Nobody mentions TEMP before it is there.
- **The phone's back button** works in shops, trains, puzzles (twice), questions, chapter cards and on the title screen.
- A tap in the moment a puzzle was solved caused an error. Old pop-ups no longer wait on the title screen.

## 0.9.29 (code 32), 2026-12-30
Asked by Mislav: the home screen shows only the number, without the word "Version".

## 0.9.28 (code 31), built again, 2026-12-28
Asked by Mislav: 1.0.x becomes 0.9.x, and the first build 0.8.0.
- Same game as the build below with its new number. Package id and key are the same: it installs over 1.0.28 and keeps the save.

## 0.9.28 (code 30), 2026-12-27

Asked by Mislav: too complicated, too much talk, and a real case board.
- **Puzzles** need no coding and no knowledge of the story. All 241 rewritten or shortened: everyday things, everything needed is on
  the screen, one short line says what to do. The hint is always there.
- **Dialogue** cut from 75,700 to 41,400 words, in plain sentences. TRACE thinks aloud only when alone.
- **Chapter cards.** A new chapter starts with its name and the story so far in two or three sentences, until a tap.
- **Main case page**: what to do now, what happened last, the story so far by chapter, who is who.
- **The case board** in the office opens over the whole screen: 32 polaroids and sticky notes, red string, what is new goes up while
  you watch. A tap on one says what it means. SOLVED at the end. Also in the case file. All in `data/board.txt`, drawn by
  `src/board.gd`, test `tests/board.tscn`.

## 0.9.27 (code 29), 2026-12-27

Asked by Mislav.
- **One level for both.** TEMP joins with TRACE's level and experience and they go up together (`G.earn`, `G.level_with`). One bar
  after a fight, one bar on top of the party page. In older saves where the two differed, the one behind catches up; nobody loses
  anything. The bonus after a level is picked once and counts for both.
- **A new level is celebrated.** Light turning behind the two, rings, bits in their colours, both hop, big words and a short brass
  fanfare; the choice of a bonus comes after that, or at once with a tap. A level from a case or a talk now gets a small party in
  the street instead of a line of text (`src/cheer.gd`).

## 0.9.26 (code 28), 2026-12-27

Asked by Mislav.
- **TTY3 is an office with a home behind it.** In front: desk with terminal, lamp, files and coffee rings, two chairs for clients,
  case board, filing cabinets, coat and hat by the door, a neon sign through the blinds. Behind the wall: kitchen, fridge,
  television, rug, books, the bed in the corner and a couch. The couch is there from the start and turns into TEMP's when it joins
  (blanket, pillow, lights, notes). Bed or couch: both of them rest. Drawn in `src/home.gd`; nothing stands in the way.
- **Health.** The bar on the main screen is gone. In the party and items pages and in fights it is green, yellow from 50% and red
  from 25%. The items page shows who needs healing.
- **Hurt looks hurt.** From 50% a corner is broken off, with cracks and loose pieces; from 25% there is more missing and they
  flicker. In the street, on the train, in fights, in talks and in the menu (`Art._wreck`).
- **They say so too.** 132 lines in `data/hurt.txt` over their heads: how bad it is, patches in the pocket, shops, beds. The first
  about 3 seconds after it gets worse, then every 70 (yellow) or 40 seconds (red). Test: `tests/hurt.tscn`.
- **No levels for districts.** The map, the train's list and the card on arrival say DANGEROUS while TRACE is below what a district
  asks for, and nothing after that.

## 0.9.25 (code 27), 2026-12-27

- **Memory.** `tests/leak.tscn` does everything one can do again and again (fights won, lost and left, rooms, talks, menus, shops,
  minigames, the train, a walk through every sector, pop-ups, songs, back to the title) and looks at what stays behind.
- A leak: every enemy attack stayed in memory for good, because an attack and its cues held on to each other. About 500 KB in a
  long fight.
- Two things that piled up to a limit: words that swell and shrink kept the letters of every size they went through, up to 2 MB
  each, and every song stayed loaded once it had been heard. Swelling words are drawn in one size and scaled now, and only the
  last four songs are kept.
- The same main story, 91 fights: 335 MB at the end before, 237 MB now. What still grows is letters in new sizes and scripts that
  have been read, and both come to an end.

## 0.9.24 (code 26), 2026-12-27

- **Hundreds of whole games, start to finish** (`tests/marathon.tscn`): five goals (main story, main and side cases, main and
  collections, everything, exploring), three ways to fight (reads what the enemy is doing, always the same attack, never opens the
  bag) and timing from very good to poor. Minigames by touch, with their hints. A first round of 52 on
  0.9.23, then 230 on this version while it was being tuned: all 230 reached the last page. On average, tries lost in the main
  story: 0 with good timing, 4 with sloppy timing, 16 with poor timing, 44 for poor timing and always the same attack. The
  completionists closed every case and collection and entered all 501 places; 236 of 241 minigames came up on their way.
- **Stuck for good, fixed.** A player who always attacks the same way and taps badly lost to THE COLLECTOR 40 times in a row: a retry
  only made the enemy hit softer. Now every lost try also takes health off it, down to about two thirds after three.
- **Tokens.** Side case players ended with 27,000 unspent and completionists with 53,000. Cases, finds and doors in the later sectors
  pay between a quarter and three quarters of what they did, and every permanent upgrade has one more step.
  For the really rich there is a new flag under the counter at Chmod Hatters: `--enterprise`, 9,000 tokens.
- **Bosses.** WATCHDOG, SYMLINK, THE REDACTOR, THE GOLDEN MASTER and THE DECISION TREE hit a tenth to a fifth harder: hardly anybody
  was in trouble with them.

## 0.9.23 (code 25), 2026-12-26

- **Every minigame played by five kinds of player** (`tests/minigames.tscn`: puzzler, careful, casual, hurried, beginner), 241
  boards of 10 kinds, by touch. The word boards were also answered blind: 74 of 79 right, and the rest reworded.
- Found and fixed: in the fitting boards a tap on a row that already held a number took that number out instead of putting the
  new one in; the "Start over" button turned into "Let TEMP try" under the finger after 45 seconds; ordering boards never said how
  close one was; byte boards were too long; the crate stacks allowed three times the moves they need; links on the price maps
  ran through other stops.
- New: a **Hint** after two slips or 40 seconds (the next thing to tap lights up), **Take one back** for bytes, maps and stacks,
  free room shown in the rows, green for the bits that are right, a line that says what a tap does.
- **Levels.** Level 1 took 20 XP and the opening fight pays 17, or 20 if nothing hits you: a level by accident. Level 2 now
  takes 36, about three fights, or the first stretch of the story for whoever walks round them all. The rest of the curve stays.
- **Balance**, counted again: main story without street fights, good timing 19 fights and none lost, sloppy timing 30 fights and 10
  lost, all at bosses. Every encounter can be won with each of three habits; the wanted ones are the hard ones.

## 0.9.22 (code 24), 2026-12-26

- **Resting has rules now.** The bed in TRACE's office is free and fills everybody's HP and Cycles (and saves). Until now all 38
  places that heal were free and the office had none. Places run by other people charge 10 to 40 tokens depending on the sector;
  the price and what you have are in the question. Rests that belong to the story or are given by friends stay free, and so does
  the Orphans' Christmas.
- TEMP has a couch in the office from the moment it has joined, and either piece of furniture rests both of them.
- **The map shows the office**, and a green cross for every place to rest that has been visited.
- The number of tokens is off the main screen. It is in the menu under items, in the shops, and wherever something costs tokens.

## 0.9.21 (code 23), 2026-12-26

- **The ping is the fourth thing to do in the alley.** It is in the box with the other three and gets its tick when the hidden
  thing is picked up. Once the hint about it is up at the bottom, it stays until the ping has been done. An old hint still spoke
  of a PING button that is long gone; that one is out.

## 0.9.20 (code 22), 2026-12-26

- TRACE starts out of reach of AUDITD, the outline and the tag, so no speech bubble shows before the first step. AUDITD moved a
  hand's breadth to the left for it.

## 0.9.19 (code 21), 2026-12-26

- **Around the opening alley.** The hole and the road works below it are gone (`tests/alley.tscn` looks for them now). AUDITD
  stands a step away from the cordon.
- **Light in the narrow streets.** Cron Close, above the alley, had no lines of light running along it, because streets under 74
  wide got none. Now every street from 70 up has them, which adds the other narrow ones of the same width.

## 0.9.18 (code 20), 2026-12-26

- **A quiet spot for the opening.** The dark city of 0.9.17 is gone again. Instead there is nothing around the alley to read,
  enter or talk to, wherever you walk in it: The Core Dump now stands next door to the east, HEAP LOCKERS and BASH BROS on the
  streets beside it, and street names, people and things to find keep out of what the camera can reach from there (`World.QUIET`).
  Passers-by come back when the scene is done. The monologue is still only TRACE and the words. `tests/alley.tscn` walks the
  whole alley on seven shapes of screen and lists whatever can be seen.
- The city was baked again, so houses without a name have moved a little everywhere. Old saves that end up in a wall step out
  of it, now never across the motorway.

## 0.9.17 (code 19), 2026-12-26

- **The opening.** During the monologue there is nothing but TRACE and the words: roof names, door signs and trains were drawn
  above the black and showed through. Then the alley fades in, while the rest of the city stays barely visible all through the
  tutorial, also when a save in the alley is continued. The city comes up together with the camera pulling back after the first
  fight. Passers-by don't talk until then.

## 0.9.16 (code 18), 2026-12-26

- **Exactly 100 side cases.** The data held 101, and two of them were called `delegated`: the sandwich of SUBAGENT 4 and the
  tea of the Agency of Agents. The tea took the sandwich's place, so the sandwich never got into the case log. They were the
  same joke, so the tea stays a case and the sandwich is a scene in the street of sector 1: no errand to follow, all three can
  be talked to from the start, and Subagent 365 settles it on the spot, with the same reward. Old saves need nothing.
- **No name twice.** The content reader now reports two cases, steps, rooms, clues, looks or people of the same name. It found
  six looks written down twice; one of them had given SUDO at the gatehouse the colour of a wanted bug.
- **Version on the home screen.** It was tiny and nearly invisible, now it can be read. It comes from the project settings, and
  the build stops when that is not the version the phone gets (0.9.1 to 0.9.4 had all said 2.0.0).

## 0.9.15 (code 17), 2026-12-26
From Mislav: a few hours of playtests with different kinds of testers, hundreds if needed, and fix whatever they find.

- **Testers** (`tests/players.gd`). One follows the story, one does every case, one walks up to everything and tries every answer,
  one is bad at fights, one kills the app wherever it is and goes on from the save, one bangs on the glass with several fingers. They
  start from 230 saves all over the game, on six shapes of screen, at 8 to 60 frames a second: about 400 runs, 3,700 quits and 4,200 fights. While they play, eyes look for: held up,
  black screen, in a wall, no way out, wrong place after loading, silence, wrong music, buttons and text off the screen, any error.
- **After the ending the screen stayed black.** You could walk about, but not see it. The light comes back on now.
- **Too early.** Reading the work order at the end of the assembly line before the story sent you there blocked the main case for
  good, and emptying the smelter too early skipped a step. Both wait for their moment now, and nothing can push the main case to
  the wrong step any more. One tester now goes everywhere too early and touches everything.
- **Things to find.** Every cat, key, egg and so on had a parity bit on the very same spot, many had an enemy there too, and two bits
  sat on the station of Root Hills. Now every one has its own place, far from the others. What you have found stays found.
- **People.** Six stood on somebody's doorstep or on top of something else, and have moved. When two are close together, a tap on
  either one works now, not only on the nearest. People in alcoves no longer disappear behind the wall in front of them.
- **On the screen.** Long lines of enemies ran off the side in fights: they go on below now, and stay long enough to read. Names and
  "train to" notes stay on the screen near its edge. A photograph's description ran out of its box. Danger boards and fires are drawn
  from every angle.
- **Phones.** A slow phone can't carry the hero through a wall. A call that comes in while you walk no longer leaves the hero walking.
  Two screen fades at once no longer fight. Whoever is down when you run from a fight gets up again with 1 HP.
- `tests/share.tscn`: has everybody and everything room of its own, and is every doorstep free.

## 0.9.14 (code 16), 2026-12-25
From Mislav: the save woke up on the Kernel's island, with no boat to the shore. A boat there and back from somewhere, and a
locked door or a guard at the Kernel.

- **Why.** 0.9.13 took away the middle one of the three old piers. A save made on it was put on the nearest ground, and that was the
  island. Now nobody is ever washed up there from the mainland or the other way round. Every place that a save from
  0.9.12 or 0.9.13 can hold has been tried (88,000): each one ends up somewhere you can stand, and on the right side of the water.
- **Ferry.** MODE SWITCH takes you from the quay in the Docks to the island and back, from the beginning of the game. When you are on
  the island and your case is not, the arrow points to the boat. On the last night HELMSMAN goes instead, as before.
- **Tower.** GENERAL PROTECTION stands at the only door, which is shut (a padlock shows it, like at other shut doors) until chapter 12.
- `tests/ferry.tscn`: three saves on the island, early, on the last night and after it: boat back, boat over, door shut or open.

## 0.9.13 (code 15), 2026-12-25
From Mislav: on the docks the map shows the hero in the water; no people on the Kernel's island, and the map should say what it is
and that it is restricted; bigger cargo ships, two docks with ships and cranes on both sides, cranes that never stand still, and
at least two ships of four in port at any time.

- **Map.** The mark was right, but a pier was as dark as the water. The sea is blue now, every shore has a line round it, and
  piers are lighter than the land.
- **Kernel.** On the map: its name and RESTRICTED, and its levels and the way of the boat once the story gets there (chapter 12).
  RESTRICTED is painted on its landing as well. Nobody walks about there. HELMSMAN's boat used to end up straight inside; now it
  lands you on the island and you walk to the door. He waits there and at the quay, and takes you to and fro. The arrow points
  to the boat when the Kernel is on the other side of the water.
- **Port** (`src/port.gd`). Two docks, 80 and 443, 370 wide, with a berth, a yard and a crane on both sides, instead of three with
  one. Ships are 460 long (were 300) and carry 36 boxes. Each one leaves twelve and takes twelve. A crane without a ship
  tidies its yard. A ship only leaves when two others stay. Ships on the ocean, the ferry and the small boats keep out of the way.
- `tests/ships.tscn`: two hours at sea, nothing touches land, a pier or another ship, never fewer than two in port (2.2 on average).

## 0.9.12 (code 14), 2026-12-25
From Mislav: at Spin Lock Laundry the bubble that opens the door is far from the entrance. Check every building.

- To keep the name on the roof free, the bubble jumped sideways past the name, up to 246 pixels from the door. At 341 of the 486
  street doors it was off by more than 24 pixels, at about 125 of them by more than 60.
- Now it sits on the doorway, with its point on it. Where the name is close, it moves down a little, or stands beside the small
  picture in front of the door, on the side where the hero isn't. Never more than 17 pixels off, and it covers no name.
- `tests/bubbles.tscn` walks up to every street door from three sides and measures.

## 0.9.11 (code 13), 2026-12-25
From Mislav: the title screen. The lights on the street look unlike the game's and all point one way, the monorail leans left
above and right below, and the picture visibly starts over.

- **Lights.** Same as in the city now: a small bright head and a tail that fades out behind it. The tail was always drawn on the
  far side, so those driving away went backwards. Left lanes lead away from you, right lanes towards you.
- **Monorail.** The lean was a mistake: the train on top was drawn in front of the rail and the hanging one behind it, the wrong
  way round when seen from below, so they stuck out on opposite sides. Now one train at a time sits astride the rail, evenly on
  both sides. One comes in with white lamps, the next leaves with red ones.
- **Loop.** Trains and lights used to appear and vanish in view. They now start and end behind you or too far off to see, each
  in its own time, so there is no common restart. The radar rings fade in and the loose R dims softly instead of blinking.
  A change of screen size no longer starts the scene again. `tests/title_loop.tscn` compares a minute of pictures, one after the
  other: nothing jumps.
- All 39 sound effects measured against the new songs. Sixteen that play stood up to 18 dB above the music (the ping, tokens,
  a finished quest, perfect hits, the last blow); they are 1.5 to 7 dB quieter now (`TRIM` in `src/snd.gd`), about 10 dB above it at most.

## 0.9.10 (code 12), 2026-12-25
From Mislav: the hero's footsteps are far too loud.

- They were a tap of noise in the middle of what the ear hears best, three times a second, and the new music without hiss no
  longer covered it. Now a short dull thud, 11 dB quieter to the ear, never twice quite as loud, and a little less often.

## 0.9.9 (code 11), 2026-12-25
From Mislav: Userland's song without the sweeping sound; longer songs, more of them, some related and some not.

- Before: 12 songs of 27 to 53 seconds, two of them never played anywhere. The sweeping was a brushed drum, with rain hiss
  under it; it was in five songs. Now nothing in any song is brushed, shaken or swept, and there is no rain.
- Now: 31 songs, 1.5 to 3 minutes each, 66 minutes together (`tools/make_music.py`, all synthesised by us).
  - The detective's tune: title, alley, noir, stroll, office, bar, tension, battle, morning. Userland's horn melody is kept.
  - The tune of those who are kept in mind: names, tmp, chapel, kernel, the last fight, morning.
  - O3's pleasant tune: steward, cloud, kernel, a boss, the last fight (in minor).
  - All their own: lake, waltz, hills, parlour, works (five beats to the bar), canteen, ports, shanty, market, club, heap, two fights.
- Two songs for the streets of every sector, taking turns after two rounds; rooms get a song by mood and sector (`src/tunes.gd`).
  Three fights and two bosses by place. A song goes on where it stopped when you come back out of a room or a fight.
- `tests/tunes.tscn`: every room has a song that exists, no song is left over, fights end on the beat.

## 0.9.8 (code 10), 2026-12-25
From Mislav: big sea animals keep off the shore and the ships; party boats that do something; ten times more for the
passers-by to say, without repeats; pop-ups that stay long enough to read.

- **Sea.** Whales have their own places (`WHALES` in `src/sea_life.gd`), at least 320 units from land, and dive when a ship
  comes near. Few animals live at the port and by the party piers (`BUSY`). More than before off the rocks of /tmp (40, was 31).
  Cargo and small boats sail a little further south and east, out of the party boats' water.
- **Party boats** (`src/boats.gd`). Eleven: three take guests on at the pier, go out and bring them back (one stays close, two
  go right out), one fills up and empties without leaving, one parties at the pier for ever, one never comes in, one big
  and four small ones are always empty. Guests walk in along the promenade from outside the picture and leave the same way.
- **Lines.** `data/barks.txt`: about 1,260 new ones, by sector and for the promenade, the rocks, the boats, stations, markets
  and parks; many follow the story. Nothing comes back until all the others for a place have been heard. One speaker on the
  screen at a time, then a pause; on an empty street somebody comes round the corner. `tests/heard.tscn` listens in 176
  places: 459 lines, none twice, 5 places at the edge of the city silent for 20 seconds.
- **Pop-ups** stay 4 seconds and longer the more they say, the clock stops during talks and fights, more than four wait for
  their turn, and a new flag says what it does.

## 0.9.7 (code 9), 2026-12-25
From Mislav: pictures in the collections list; every road checked; no gap in the light where the shore bends.

- The case log shows each collection with the thing itself, drawn by the same code that draws it in the street (`Art.thing`).
- Roads, looked at from above without the houses (`tests/peek.tscn -- OUT bare x,y,.3`). Found and repaired:
  painted lines broke off at the borders between the pieces the city is loaded in (each piece painted over what its
  neighbour had left on it; everything is cut at those borders now, `_quad` and `fill` in `tools/bake.gd`); lines and
  light dots ran on into squares and under the seaside promenade (`Pave.open`); stage one met Southbridge 100 units beside
  fork street (moved, they are one crossing now); street names lay across junctions (`_clear`); lines had notches where they
  bend (`line` cuts both halves on the same slant); the island's road did not reach its pier.
- The shore is one outline now, piers included (`_shores`). The light on the water goes round outer corners in an arc and
  meets halfway in inner ones, and its colour runs over from one sector into the next. The coast no longer stops at the
  motorway but goes on past it.

## 0.9.6 (code 8), 2026-12-25
From Mislav: the light dots belong to the city's streets only.

- The dots, and the tracks they run in, stop at the kerb where a street ends at the motorway. None cross it, and there are
  none in the scenery outside (`_road` in `tools/bake.gd`). This replaces what 0.9.4 did.

## 0.9.5 (code 7), built again, 2026-12-25
- Same game as the build below, with its new number and name. Package id (`com.danglingpointer.game2`) and key are the same
  on purpose: it installs over 2.0.5 and keeps the save. The code goes up by one for every build, whatever the version says.
- The title screen says POINTER, without the 2. The project now sits at the top of the repository instead of in `v2/`.

## 0.9.5 (code 6), 2026-12-25
From Mislav: names that make no sense in a computer; ways that are hard to get through; trains that would collide; the
station; and a nicer splash screen, home screen and icon.

- **Names.** About 1,100 people are now called what they are as a program (EDGE NODE, STUCK LOOP, WATCHDOG...), and lines
  that only a human would say were changed. `tools/what.txt` says for every name what it is; it is a note for us and is
  not shown in the game.
- **Ways.** Nobody blocks the way: people step aside when you walk into them (`_make_room` in `src/ent.gd`). Trees, stalls,
  tables, rocks and scrap stand against a wall or have at least 56 pixels round them, or are left out (`_prop`). Rocks on
  the shore lie in the water. Alleys are widened to 70, cracks are filled up to the walls (`_plug`). Holes in the paving
  are real holes now, lie against one wall and leave a wide lane; boards close them off completely.
  `tools/street.tscn` lists every narrow place: none left.
- **Monorail.** Trains run both ways. When two meet, one swings under the rail and hangs there until the other has gone over
  it (`hanging` in `src/traffic.gd`). The hero's train always stays on top. `tests/trains.tscn` rides every route.
- **Station.** No platforms; rail and trains are nearly see-through while you are at a station.
- **Splash, title, icon.** `tools/icon/make.py` draws the icon and the splash; `src/title_art.gd` is the title screen, which
  starts from the same picture as the splash. The R of POINTER hangs loose.
- **Checked.** Content, talk, walk, signs, trains, pop and save pass; the bot finished the main story at level 30 in
  118 minutes without losing a fight. Not run on a real phone.

## 0.9.4 (code 5), 2026-12-25
From Mislav: the highways between the sectors hide too much; and the names at the doors are the names on the roofs again.

- **Highways** only run round the edge of the city, on the ground. The raised ones between sectors, their pillars and
  ramps are gone. At a corner the edge highway turns 90 degrees and runs off the map; no tunnels there.
- **Sector 4 east.** The highway beside the water stays and goes into a tunnel under the city at both ends
  (`TUNNELS` in `tools/city_def.gd`, `_portal` in `tools/bake.gd`, the dark over the cars in `src/deck_cars.gd`).
- **A new sector** is only told by the pop-up, once you are clearly across the avenue, so it doesn't flicker on the line.
- **Outside the edge** the streets have light pulses too.
- **One name per building**, on its roof. At the door there is only a small picture of what is inside. 82 roofs had a joke
  name while the door had another one; the roof now has the name that people and the case log use.
- Names on roofs are broken into lines and placed by the baker (`_sign`): as big as fits, off the monorail, and on the
  screen when you stand at the door. `tests/signs.tscn` looks at all 477 doors and names from the street.
- **Buildings** that lean over each other in a ring are now sorted by what really overlaps on the screen (`_meet` in
  `src/stack.gd`); one house on Modulo Avenue used to jump.
- Nobody stands in the gap beside a hole in the paving any more (`tools/street.gd`).
- **Checked.** Content, walk, save, touch, signs and pop (Modulo, Northbridge, chmod close) pass. The bot finished the main
  story twice at level 30, 116 and 127 minutes. Not run on a real phone.

## 0.9.3 (code 4), 2026-12-25
From Mislav: eight messages after 0.9.2, about streets, doors, collections, danger lines, a walled quarter, levels.

- **Doors.** 197 enterable doors became 487. Before, a third of all places in the streets had no door on the screen; now 3%
  have none (the middle of the park, the lake shore) and 88% have two or more. Every hatch sits in a wall. Doors have an
  awning, lamps and light on the paving, and a sign with a picture of what is inside: talk, puzzle, fight, rest, shop.
  An arrow over the door until you have been in. The rooms are in `data/b1.txt` to `data/b9.txt`.
- **100 side cases** (68 before) and 8 collections. 241 puzzles, 501 rooms, about 1,400 people.
- **Quarantine.** Seven houses in /tmp behind a wall that went up on Wednesday; the case is "Twenty-three people and a
  wall" (`data/ward.txt`).
- **Yellow danger lines** only at four building sites, demolished plots, a few holes and the quarantine gate
  (`_hazard` in `tools/bake.gd`, drawn by `src/barriers.gd`). Where a street meets the motorway there is a kerb, a
  pavement, trees and a wall instead.
- **Streets.** No road runs along the boundary motorway, inside or outside. Roads outside have lamps and people. Sector 3
  has a promenade by the sea, sector 9 a shore of rocks and scrap. Gaps between houses are either wide enough to walk
  through or closed with a low bar (`_open_up`); what is left is cracks of 28 pixels at most.
- **Collections** are spread out, show up in the log from the first find, with a count, and say so when you haven't met
  the collector. Once you have them all, the log tells you who is asking for you. Timing offset shows its default.
- **After a fight** a bar per person fills up with the XP: level, XP so far, and how much to the next level. One tap fills
  it at once.
- **Levels.** Counted per level with the bot (new: `quick`, `calm`, and a table of where the XP came from):

  | player | levels | fights | per level |
  |---|---|---|---|
  | main story, some street fights | 30 at chapter 12 | 105 | 1 to 8 |
  | main story, no street fights at all | 30 at chapter 12 | 62 | 0 to 5 |
  | everything | 30 at chapter 11 | 259 up to level 30, 418 in all | 1 to 32 |

  Side cases used to promise so much XP that the game had to cut it to 4% for anybody ahead of the story. Now they pay
  about a fight's worth and mean it: never less than 40% of what is written. Enemies below your level pay less than
  before. So whoever does everything is one to five levels ahead and
  reaches 30 one chapter before the others, not two; nearly all of the fights over 10 are inside side cases. No enemies had to be added or taken away: there are 42 or
  so in each sector, they come back after 7 minutes, and the main story never needs more than 8 for a level.
- Fixed on the way: two cases whose arrow pointed at the person in the cellar instead of at what lay at the back of it;
  one case that named the wrong client.
- **Fight tutorial** cut from a dozen paragraphs to one short line a move. A moving picture in each panel shows when to
  tap. Every move shows its hits as dots, on its button and at the foot of the screen while it runs: PING two (three from
  level 5), BREAK three ticks and one big one (`beats_of`, `gist`, `pips` in `src/battle.gd`).
- **Whoever goes down leaves the turn order at once**, and a combo stops with its target, ours and theirs. Team moves go
  on with the next enemy if there is one (`_fallen`, `tests/combo.tscn`).
- Checked: walk, talk (4,056 conversations), content, save, touch and combo tests. The bot played the main story four
  times with real fights (121 to 134 minutes, level 30; 0, 0, 0 and 2 fights lost) and everything once with the fights won at
  once: every side case closed; four collections stayed open because the bot's coarse map can't get into a few narrow
  lanes that the walk test does reach. A frame costs about 10% more to draw than in 0.9.2, because of the new doors and
  signs. Not run on a real phone.

## 0.9.2 (code 3), 2026-12-25
From Mislav: no waterfront on the east side of sector 4, the motorway goes there instead, on the ground; the motorways
round the map at street level too; and no street that just stops at a building.

- The motorway round the city lies on the ground, with a rail, and goes into a tunnel at the ocean at either end. The one
  down the middle comes down two ramps and runs between Modulo Avenue and the sea. The embankment and its thin row of
  houses are gone. `CityDef.motorways()` now has a height at every point; `bake.gd` builds ramps and ground stretches,
  `deck_cars.gd` drives on both.
- Eight new streets run beside the motorway. Every street in the city now ends at another one, and the blocks were laid
  out again around that. No barriers across a street any more: yellow arrow boards on the rail where a street meets the
  motorway (`src/barriers.gd`). In places the houses back on to the motorway, so it isn't one long ring road.
- The new streets made 17 new blocks. Each got a building with people in it (`data/doors0.txt`), six with a puzzle.
  17 more people in the streets.
- When buildings hide one another in a ring, the drawing order now only cuts the ring itself (`src/stack.gd`).
- Checked: walk, talk (2,190 conversations), save, touch, content; pictures taken while walking Modulo Avenue, Northbridge,
  Southbridge and loopback row (nothing jumps but the glow of a headlight). The bot played the main story twice, 133 and
  146 minutes, level 30, 0 and 2 fights lost, and the side cases once with the fights skipped. Not run on a real phone.

## 0.9.1 (code 2), 2026-12-25
From Mislav's first walk through 0.8.0.

- **Edge of the map.** 33 streets used to run off it. 27 now stop inside the city, as dead ends with buildings round the
  end. Only the three avenues under the motorways still go on, and each of their six ends has a yellow barrier
  (`CityDef.GATES`, `src/barriers.gd`).
- **Buildings in the road, doors off the wall.** The baker now checks every building against every street and every door
  against its own wall, and says so (`_verify` in `tools/bake.gd`). It found 8 buildings in the road (villas; they are
  cut to their plot now) and 3 doors off their wall (the U-shaped buildings; their yard is at the back now).
- **A door in every block.** 71 new buildings with a room and people in them (`data/doors*.txt`): shops, 22 puzzles, fights,
  seven of them longer places to fight through. `_fit` in the baker finds the places (FIT=1).
- **Somebody on every screen.** 229 people in `data/folk.txt`, placed by the new `tools/street.gd` so that, wherever you
  stand in a street, there is somebody to talk to on the screen; a few more by hand in the corners.
- **More trouble.** Wild enemies from 170 to about 290, spread evenly over each sector instead of by chance.
- **Sea life.** Shoals of bits, jellyfish that ping, array rays, ethernet eels and a few whales made of old backups
  (`src/sea_life.gd`), in the sea, the strait, the ocean and the lake.
- **Words above buildings.** Door names, levels, what people say and building signs are drawn over all buildings
  (`src/labels.gd`). Street names come more often, and shine through when a building or a motorway leans over them.
- Buttons like "+8" did nothing in the number puzzles. They do now.

**Playthroughs of 0.9.1 by the bot** (on foot, real fights). Main story: 131 minutes, 111 fights, level 30, none lost.
Every side case, twice: 7 h 10 min and 7 h 57 min, about 475 fights each, 0 and 8 lost. Those two closed 74 of 76 cases.
The other two: the bot dithered between walking and the train for one parity bit (fixed in the bot), and "A page is
missing" moved its log on before STRCPY had owned up (fixed in the game). A quick run with skipped fights then closed
both. Old saves that would now be inside a new building or a closed yard are moved to the nearest street.
Not run on a real phone.

## 0.8.0 (code 1), 2026-12-25
Asked by Mislav: a completely new game (then 2.0), about ten times bigger, separate from the demo. The full list is in PLAN.md.

**City.** Seven sectors, each the size of the whole demo map, in a C around an inland sea with an island; boats use the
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

**Decisions.** People in 0.9 share names with the demo only where the plan says so. Upgrades that last (RAM, core, heat sink,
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
