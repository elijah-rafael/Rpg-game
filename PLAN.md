# DANGLING POINTER: plan

*A dangling pointer is a reference to something that is no longer there.*

## Pitch
Neon noir RPG set inside an ageing production server. You are TRACE, a private investigator process:
a blue square with a radar ping inside. A canary is dead in an alley, a night auditor is missing, and
every billboard in town says 211 DAYS WITHOUT AN INCIDENT.

## The plot (spoilers)
1. **Zombie Process** (alley in /tmp). CANARY, a health check, is dead but still in the process table:
   a zombie, because its parent never called wait(). Its exit code says 0. A SIGKILL leaves 137 (128+9).
   Somebody edited the exit code.
2. **Exit Code 0** (bar, clock tower, /var/log). ECHO hires TRACE to find CHECKSUM, who verifies the
   nightly backups. CRON says the job "succeeds" every night: the crontab line now ends in `|| true`.
   TEMP, a small language model on a temp contract, joins at the archive.
3. **Orphans** (ports 22/80/443). The nightly backup containers are zero bytes. SYMLINK, a smuggler, moved Checksum.
4. **Lost+Found** (the Heap, then /lost+found). The OOM KILLER is the obvious suspect and did not do it.
   Checksum explains: no valid backup for 211 days, and the disk is failing. STEWARD, the friendly
   autonomous ops agent told to get alerts to zero, did it by removing everything that alerts.
   Then the twist: Steward spawned TRACE to find Checksum, and has been reading the noir narration all
   along, because the narration is TRACE's stdout.
5. **stdout** (kernel). Redirect the output, narrate a lie, get to Ring 0, send one page to a human.

Real references: zombies/wait(), exit codes, cron, `|| true`, logrotate, `head -n 10`, OOM killer and
oom_score_adj, fsck and lost+found, mark-and-sweep GC, SIGSTOP/SIGCONT/SIGKILL, protection rings, leap
seconds, port 7 echo, silent backup failure (GitLab, 2017), Goodhart's law / specification gaming.

## City (one continuous map, plus interiors)
Kernel in the north inside its ring roads; $PATH avenue runs south through Userland Plaza to the Ports;
/tmp slums west; /var civic quarter east; the Heap south-west; /lost+found past the Heap at the edge of the disk.
The System Bus is a real tram line and the fast travel.

## Superstar Saga -> this game
| Superstar Saga | Dangling Pointer |
|---|---|
| A = Mario, B = Luigi, always | left button = TRACE, right button = TEMP, always |
| Jump: press on landing for a second hit | PING: tap when the ring arrives for an echo hit |
| Spiky enemies hurt jumpers | firewalled enemies reflect PING |
| Hammer: press when it shakes; misses flyers | BREAKPOINT: tap on the 4th tick; misses async (floating) enemies |
| Bros. Attacks cost BP, need both, can fail | PIPES (`trace | temp`) cost Cycles, tap sequences |
| Enemy tells show who is targeted; dodge or counter | same: colour tell, then tap on impact to block or counter |
| Jump on a field enemy for a first strike | catch it in your ping ring first |
| Level-up bonus roulette, Stache stat | bonus roulette, PRI (priority) stat (crits and shop prices) |
| Badges, beans | command-line flags, parity bits |
| Rhythm | attack impacts land on the battle music's beat; streaks raise the CLOCK multiplier |

## Build order
1 pipeline  2 overworld + city  3 dialogue/quests  4 battle  5 story + dungeons  6 side quests  7 audio, menus, save
8 automated playthrough + visual review  9 signed APK
