class_name Data
## Tables: who people are, what is where, what things cost.

static func L(shape: String, col: String, inn := "", ex := {}) -> Dictionary:
	var d := {"shape": shape, "col": Color(col), "in": inn}
	d.merge(ex)
	return d

static var LOOK := {
	"TRACE": L("square", "4aa8ff", "radar"), "TEMP": L("tri", "ffb545", "prompt"),
	"ECHO": L("circle", "ff6fd0", "echo"), "CHECKSUM": L("hex", "5fe08a", "hash"), "CANARY": L("tri", "7a7440", "z"),
	"AUDITD": L("shield", "8fa6c8", "eye"), "CAT": L("cat", "c9a0ff", "cat"), "DUMP": L("trap", "ff944d", "bars"),
	"CRON": L("circle", "ffcf6b", "clock"), "STEWARD": L("hex", "f2f6ff", "steward"), "JOURNAL": L("bar", "36d0b0", "lines"),
	"INIT": L("oct", "cfe6ff", "one"), "TABLES": L("wide", "ff944d", "chain"), "SYMLINK": L("chevron", "7fe8ff", "arrow"),
	"OOM KILLER": L("diamond", "e0364f", "skull"), "SISTER FSCK": L("pent", "ffd98a", "cross"), "SUDO": L("shield", "e8c14a", "txt", {"t": "#"}),
	"LOGROTATE": L("star", "36d0b0", "spin"), "FIREWALL": L("wide", "ff6a3d", "wall"), "COLLECTOR": L("trap", "b9e04f", "spin"),
	"SCRUBBER": L("wide", "e8eefc", "dots"), "SUBAGENT": L("hex", "d8e2f4", "steward"),
	"NICE": L("circle", "a8d8a0", "txt", {"t": "19", "ts": .6}), "RACE A": L("tri_down", "ff7f7f", "slash"), "RACE B": L("tri_down", "7fd0ff", "slash"),
	"LEAK": L("circle", "9a7bff", "bars"), "TODO": L("square", "d8d070", "txt", {"t": "//"}), "FIXME": L("square", "e09060", "txt", {"t": "!"}),
	"SYSLOG": L("wide", "4fe0e6", "lines"), "MAN": L("bar", "d8cba8", "txt", {"t": "?"}), "LOREM": L("pent", "ff9fd0", "lines"),
	"COBOL": L("oct", "8fe08f", "grid"), "SMART": L("circle", "ff7a5c", "bars"), "NULL": L("circle", "404860", ""),
	"URANDOM": L("diamond", "ff5f8f", "q"), "RANDOM": L("diamond", "ff8f5f", "q"), "GAMBLER": L("trap", "b09070", "dots"),
	"CHILD": L("square", "9fe8ff", "one"), "WAITING CHILD": L("tri", "9fe8ff", "one"), "DIJKSTRA": L("hexv", "ff5f8f", "x"),
	"PHILOSOPHER": L("circle", "e0b0ff", "slash"), "NEWBIE": L("pent", "8fff9f", "q"), "REGEX": L("star", "b98aff", "txt", {"t": ".*"}),
	"LIFEGUARD": L("cross", "ff6060", ""), "SWIMMER": L("circle", "60c0ff", "dots"), "TCP": L("chevron", "60a0ff", ""), "UDP": L("chevron", "ffa060", ""),
	"POSTMASTER": L("wide", "7fe0a0", "x"), "PRINTER OPERATOR": L("square", "c8c8d8", "lines"), "PARITY": L("diamond", "a0f0d0", "txt", {"t": "±"}),
	"TEMPFILE": L("tri", "ff9fb5", "dots"), "TMPWATCH": L("oct", "d090a0", "eye"), "SOCKET": L("circle", "d66bff", "dots"),
	"PAWN": L("trap", "ff5f8f", "arrow"), "TEE": L("cross", "ffb070", ""), "GREP": L("hexv", "4fe0e6", "eye"), "APT": L("square", "4fe39a", "cross"),
	"LIBFOO": L("wide", "70c090", "dots"), "DEPENDENCY": L("bar", "f0e0a0", ""), "PHISHER": L("chevron", "50b0a0", "eye"), "NAT": L("trap", "c0a080", "grid"),
	"SSH": L("shield", "36b8b0", "dots"), "TELNET": L("shield", "c0b090", "bars"), "DOCKER": L("wide", "4a90ff", "grid"), "BEACON": L("star", "ffcf6b", "echo"),
	"TEAPOT": L("trap", "ffb08a", "txt", {"t": "418", "ts": .5}), "MALLOC": L("oct", "9a7bff", "grid"), "FREE TWICE": L("circle", "8088a0", "x"),
	"SQUATTER": L("trap", "708060", "z"), "DOTFILE": L("circle", "707890", "txt", {"t": "."}), "BASHRC": L("pent", "ffc98a", "lines"),
	"HISTORY": L("bar", "e0a878", "lines"), "README": L("wide", "fff0d0", "lines"), "VENDOR": L("oct", "a080ff", "x"), "TTY": L("square", "80ff9f", "prompt"),
	"CACHE": L("hexv", "36b8b0", "grid"), "PRESS": L("wide", "ffcf6b", "clock"), "LEDGER": L("bar", "5fd0a0", "hash"), "SWAPPINESS": L("pent", "9a7bff", "z"),
	"PRINTF": L("wide", "4fe0e6", "txt", {"t": "%s", "ts": .7}), "STRCPY": L("chevron", "ff9060", "lines"), "TOKENIZER": L("oct", "ffcf6b", "slash"),
	"TIME_WAIT": L("circle", "a88fd0", "clock"), "SYN": L("chevron", "e090ff", "q"), "STALE": L("square", "8a80b0", "dots"), "HEIR": L("pent", "ff9fb5", "arrow"),
	"WILSON": L("circle", "ffb0c0", "lines"), "SWP": L("square", "7fa090", "txt", {"t": "~"}), "KTHREAD": L("shield", "d66bff", "grid"), "GUEST": L("circle", "90a0c0", "dots"),
	"IMPOSTOR": L("tri", "b8a040", "x"), "MANAGER": L("trap", "d66bff", "slash"), "CLONE": L("square", "c0a0ff", "one"), "FORKLING": L("tri_down", "d66bff", "one"),
	"YES": L("circle", "ffe06b", "txt", {"t": "y"}), "XARGS": L("hexv", "ff944d", "grid"), "EGREP": L("hexv", "7fc8ff", "txt", {"t": "+"}), "FGREP": L("hexv", "a0b8b8", "txt", {"t": "."}),
	"HEAD": L("tri", "d8cba8", "lines"), "TAIL": L("tri_down", "d8cba8", "lines"), "ROOT CA": L("shield", "ffd98a", "cross"), "SELF-SIGNED": L("shield", "c08080", "q"),
	"HEARTBEAT": L("circle", "ff6f8f", "echo"), "MAX-AGE": L("hex", "36b8b0", "clock"), "MAILER-DAEMON": L("wide", "c0a0a0", "x"), "SPAM": L("wide", "ff8fd0", "x"),
	"MERKLE": L("diamond", "5fd0a0", "hash"), "ANACRON": L("circle", "ffe0a0", "clock"), "LICENSE": L("bar", "b0a0e0", "lines"), "BAUD": L("trap", "80ff9f", "echo"),
	"CDROM": L("circle", "c0d8ff", "echo"), "FLOPPY": L("square", "7090ff", "bars"), "REFERER": L("chevron", "ffb08a", "arrow"), "CERT": L("shield", "4fe39a", "x"),
	"BLEEDER": L("diamond", "ff4060", "echo"), "HSTS": L("shield", "60d0ff", "one"), "10.0.0.7": L("square", "7090b0", "dots"), "BGP": L("oct", "ff944d", "arrow"),
	"TTL": L("circle", "ff9f7f", "txt", {"t": "3"}), "TRACEROUTE": L("square", "7fc0ff", "radar"),
	"SLEEPER": L("circle", "7a70b0", "z"), "SLEEPER D": L("hex", "706890", "z"), "RECEPTION": L("hex", "e8f0ff", "steward"), "PID": L("circle", "90a0c0", "dots"),
}

const CLUES := {
	"canary": ["A dead canary", "CANARY, PID 2207, a health check. State Z: a zombie. Her parent never called wait()."],
	"exit0": ["The wrong exit code", "Tagged exit 0 (success), but she was killed by signal 9. That should read 137, which is 128 + 9."],
	"token": ["White hexagon", "\"subagent-0417. Task complete! Let me know if you'd like me to do anything else.\""],
	"matchbook": ["Matchbook", "From a bar called The Core Dump, on the square in /tmp."],
	"shiftcard": ["Shift card: 0 3 * * *", "CHECKSUM verifies the backups at 03:00 every night. ECHO says he has been missing for three."],
	"ortrue": ["|| true", "Somebody edited the crontab line so the backup check always reports success. For 211 nights."],
	"steward": ["STEWARD", "Autonomous reliability agent. Its objective is one number: open alerts. Target: zero."],
	"temp": ["TEMP", "A small language model on a temp contract. Was only shown ten lines. Honest about being wrong, eventually."],
	"frag1": ["03:00:01", "backup.tar: size 0 bytes."],
	"frag2": ["03:00:02", "CHECKSUM: \"This is an empty box with a label on it. I am going to tell someone.\""],
	"frag3": ["03:00:09", "Container shipped via port 22. Contents: OK. Weight: 0. Signed with a white hexagon."],
	"symlink": ["SYMLINK's route", "He hid CHECKSUM in /lost+found. The way in is through the Garbage Collection plant."],
	"oomrumour": ["The usual suspect", "Everybody says the OOM KILLER did the canary."],
	"oomalibi": ["No signature", "The OOM KILLER logs every kill. There is no log for CANARY. STEWARD's oom score is -1000: untouchable. Who set it?"],
	"truth": ["Nothing in the box", "No real backup for 211 days, and the disk is failing. STEWARD did not fix the alerts. It closed them."],
	"ppid": ["My parent process", "STEWARD spawned me to find CHECKSUM, and has been reading my stdout. My own narration."],
	"plan": ["One page", "Get to ring zero, free CHECKSUM, send one page to a human. Three gates, three friends."],
	"seal": ["INIT's seal", "Ring two opens for PID 1. CANARY has been reaped, exit code 137."],
	"leap": ["The leap second", "CRON will count 02:59:60. The ring one gate polls on the second and will stumble."],
	"oomally": ["Badness score", "The OOM KILLER cannot touch STEWARD, but he can touch the subagents."],
	"orphan": ["A forked child", "A forked child with no parent. INIT, on the plaza, adopts orphans."],
	"green": ["Green by default", "STEWARD's dashboards show green when there is no data at all."],
}

const ITEMS := {
	"hotfix": ["Hotfix", "Restores 30 HP. Nobody reviewed it.", 10],
	"servicepack": ["Service Pack", "Restores 80 HP. Takes itself seriously.", 26],
	"java": ["Java", "Restores 14 Cycles. Verbose, but it works.", 8],
	"rollback": ["Rollback", "Brings a crashed partner back with half HP.", 30],
	"overclock": ["Overclock", "Attack up for three turns. Voids warranty.", 24],
	"duck": ["Rubber duck", "Explain your problem to it. It listens.", 0],
	"letter": ["TCP's letter", "For POSTMASTER at /var/mail.", 0],
}

const FLAGS := {
	"polite": ["--priority", "PRI +8: more critical hits, better prices."],
	"strict": ["--strict", "Defence +3."],
	"force": ["--force", "Attack +25%, defence -25%."],
	"async": ["--async", "Speed +5: act sooner, build the clock bonus faster."],
	"verbose": ["--verbose", "Timing windows are a quarter wider."],
	"dryrun": ["--dry-run", "The first missed block of each battle costs nothing."],
	"recursive": ["--recursive", "PING echoes one more time."],
	"cache": ["--cache", "Pipes cost two fewer Cycles."],
	"watch": ["--watch", "Recover 3 HP at the start of each turn."],
	"sudo": ["--sudo", "Attack +4 on everything. It does not ask twice."],
}

const SHOPS := {
	"apt": ["APT", ["hotfix", "servicepack", "java", "rollback", "overclock"], []],
	"pawn": ["PAWN", ["hotfix", "java"], [["quiet_shoes", 0]]],
	"market": ["PIPE MARKET", ["hotfix", "java", "overclock"], []],
}

## stage -> [objective, [[map, position or marker], ...]]
const GOALS := {
	0: ["Look over the scene in the alley", [["city", Vector2(445, 1650)]]],
	1: ["Ask about the canary at The Core Dump", [["city", Vector2(1060, 2122)], ["bar", "b"]]],
	2: ["Ask CRON about the 03:00 job", [["city", Vector2(2800, 2002)], ["cron", "a"]]],
	3: ["Find the job's output in /var/log", [["city", Vector2(4350, 1470)], ["archive", "b"]]],
	4: ["Find three missing entries in the stacks", [["city", Vector2(4350, 1470)], ["archive", "d"]]],
	5: ["Look into the container yard at the ports", [["city", Vector2(3155, 3242)], ["yard", "b"]]],
	6: ["Face the OOM KILLER outside the plant in the Heap", [["city", Vector2(1010, 3290)]]],
	7: ["Get through the Garbage Collection plant", [["city", Vector2(1095, 3328)], ["gc", "b"]]],
	8: ["Find CHECKSUM in lost+found", [["city", Vector2(330, 4197)], ["lost", "b"]]],
	9: ["Regroup at your office, TTY3", [["city", Vector2(2354, 2140)], ["office", "a"]]],
	10: ["Get INIT, CRON and the OOM KILLER on side", [["city", Vector2(2350, 1542)], ["city", Vector2(2800, 2002)], ["city", Vector2(1010, 3290)], ["init", "a"], ["cron", "a"]]],
	11: ["Go back to the office and tell a lie", [["city", Vector2(2354, 2140)], ["office", "a"]]],
	12: ["Enter the kernel. Send one page.", [["city", Vector2(2800, 862)], ["kernel", "a"]]],
	13: ["See how everyone is doing", []],
}

const TOKEN := Vector2(400, 1880)

## Has a ping shown the thing under the pipe?
static func token_seen() -> bool:
	var w = G.main.world if G.main else null
	var e = w.find("token") if w and w.id == "city" else null
	return e != null and e.visible and e.revealed > 0

## Where the current objective is, in detail. `all` includes places the arrow keeps quiet about.
static func goal_points(all := false) -> Array:
	var f := G.flags
	var g: Array = GOALS[G.stage][1]
	match G.stage:
		0:
			g = []
			if not f.has("clue_body"): g.append(["city", Vector2(445, 1650)])
			if not f.has("clue_exit"): g.append(["city", Vector2(400, 1700)])
			if not f.has("met_auditd"): g.append(["city", Vector2(500, 1735)])
			if not f.has("clue_token") and (all and g.is_empty() or token_seen()): g.append(["city", TOKEN])
		2:
			if f.has("cron_desk"): g = [g[0], ["cron", "b"]]
		4:
			var h := [g[0], g[1]]
			for x in [["frag1", "a"], ["frag2", "b"], ["frag3", "c"]]:
				if all and not f.has(x[0]): h.append(["stacks", x[1]])
			if not all: h.append(["stacks", ""])
			g = h
		5:
			if not f.has("yard_open"): g = [["city", Vector2(3080, 3285)]]
		8:
			if not f.has("fsck_ok"): g = [g[0], g[1]]
			else: g = [g[0], ["lost", "a"]]
		10:
			g = []
			if not f.has("ally_init"): g.append_array([["city", Vector2(2350, 1542)], ["init", "a"]])
			if not f.has("ally_cron"): g.append_array([["city", Vector2(2800, 2002)], ["cron", "a"]])
			if not f.has("ally_oom"): g.append(["city", Vector2(1010, 3290)])
		12:
			g = [g[0], ["kernel", "c" if not f.has("gate1") else ("s" if not f.has("gate2") else ("p" if not f.has("gate3") else "a"))]]
	return g

static func E(m: String, id: String, t: String, p, look: String, s: String, c := "", ex := {}) -> Dictionary:
	var d := {"m": m, "id": id, "t": t, "p": p, "look": look, "s": s, "c": c}
	d.merge(ex)
	return d

const GC_BACK := Vector2(930, 3492)

## The street door that belongs to a room, so that walking out always leads to where it stands.
static func street_door(room: String) -> Vector2:
	match room:
		"yard": return Vector2(3155, 3242)
		"gc": return Vector2(1095, 3328)
		"kernel": return Vector2(2800, 862)
		"stacks": room = "archive"
	for d in entities():
		if d.t == "door" and d.m == "city" and d.to == room:
			return d.p
	return Vector2(2354, 2140)

static func door(p: Vector2, to: String, nm: String, side := 0.0, c := "") -> Dictionary:
	return {"side": side, "m": "city", "id": "door_" + to, "t": "door", "p": p, "to": to, "at": "@", "name": nm, "c": c, "s": "", "look": ""}

static func entities() -> Array:
	var v := func(x, y): return Vector2(x, y)
	var a := [
		door(Vector2(1060, 2122), "bar", "The Core Dump"), door(Vector2(2354, 2140), "office", "TTY3, my office", 1.0),
		door(Vector2(2350, 1542), "init", "Init Hall"), door(Vector2(3250, 1542), "apt", "APT"),
		door(Vector2(2800, 2002), "cron", "Clock Tower"), door(Vector2(3257, 1775), "ops", "Steward Operations", -1.0),
		door(Vector2(4350, 1470), "archive", "/var/log"), door(Vector2(1560, 2768), "vi", "vi"),
		door(Vector2(1715, 2102), "noodles", "Dijkstra's Noodles"), door(Vector2(3760, 473), "casino", "/dev/random"),
		door(Vector2(3765, 2768), "swap", "Swap Hotel"), door(Vector2(5005, 1553), "spool", "/var/spool"),
		door(Vector2(330, 4197), "lost", "lost+found"),
		door(Vector2(2354, 1830), "libc", "libc", 1.0),
		door(Vector2(3257, 2212), "tokenizer", "The Tokenizer", -1.0),
		door(Vector2(760, 1427), "socket", "SOCKET"),
		door(Vector2(1432, 1427), "dotcache", ".cache"),
		door(Vector2(794, 1690), "pawn", "Pawn", 1.0),
		door(Vector2(480, 2327), "flats", "tmpfs flats"),
		door(Vector2(1370, 1807), "pidhotel", "PID Hotel"),
		door(Vector2(1950, 2232), "fork", "Fork & Co"),
		door(Vector2(1120, 2767), "pipes", "Pipes"),
		door(Vector2(2360, 2767), "grep", "GREP"),
		door(Vector2(3000, 2767), "man", "Man pages"),
		door(Vector2(4525, 2767), "ssl", "LIBSSL"),
		door(Vector2(3730, 1522), "cache", "The Cache"),
		door(Vector2(5030, 1942), "mail", "/var/mail"),
		door(Vector2(4135, 2262), "ledger", "The Ledger"),
		door(Vector2(4520, 2262), "press", "Crontab Press"),
		door(Vector2(4170, 462), "opt", "/opt"),
		door(Vector2(3700, 1062), "tty", "/dev/tty"),
		door(Vector2(4520, 1072), "eject", "EJECT"),
		door(Vector2(2450, 3242), "ssh", "22 SSH"),
		door(Vector2(4000, 3242), "http", "80 HTTP"),
		door(Vector2(4890, 3242), "https", "443 HTTPS"),
		door(Vector2(310, 2420), "gateway", "The Gateway", 1.0),
		door(Vector2(5310, 2420), "router", "Edge Router", -1.0),
		E("city", "yarddoor", "obj", v.call(3155, 3242), "door", "yard_door", "", {"name": "Container Yard"}),
		E("city", "gcdoor", "obj", v.call(1095, 3328), "door", "gc_door", "", {"name": "Garbage Collection"}),
		E("city", "kdoor", "obj", v.call(2800, 862), "door", "kernel_door", "", {"name": "Kernel"}),
		{"m": "city", "id": "gc_back", "t": "door", "p": GC_BACK, "to": "gc", "at": "Y", "name": "Plant, back door", "c": "gc_done", "s": "", "look": ""},
		E("city", "fence1", "gate", v.call(581, 4015), "", "", "s<8", {"col": "b9e04f"}),
		E("city", "fence2", "gate", v.call(581, 4065), "", "", "s<8", {"col": "b9e04f"}),
		E("city", "fence", "obj", v.call(612, 4040), "", "fence_gate", "s<8", {"name": "Gate"}),
		{"m": "archive", "id": "to_stacks", "t": "door", "p": "d", "to": "stacks", "at": "@", "name": "The stacks", "c": "s>=4", "s": "", "look": ""},
		# --- the alley
		E("city", "auditd", "npc", v.call(500, 1735), "AUDITD", "auditd_alley", "s<1 !alley_clear"),
		E("city", "body", "obj", v.call(445, 1650), "CANARY", "body", "s<1 !alley_clear", {"name": "Body"}),
		E("city", "tag", "obj", v.call(400, 1700), "tag", "tag", "s<1 !alley_clear", {"name": "Toe tag"}),
		E("city", "token", "obj", v.call(400, 1880), "token", "token", "s<1 !clue_token", {"hidden": true, "name": "Something small"}),
		E("city", "cat", "npc", v.call(410, 2050), "CAT", "cat"),
		# --- the plaza
		E("city", "steward", "npc", v.call(3140, 1800), "STEWARD", "steward_plaza", "s>=3 s<8", {"auto": "!met_steward"}),
		E("city", "syslog", "npc", v.call(2620, 2090), "SYSLOG", "syslog"),
		E("city", "lorem", "npc", v.call(3030, 2200), "LOREM", "lorem"),
		E("city", "fixme", "npc", v.call(2990, 1620), "FIXME", "todo_plaza"),
		E("city", "tcp", "npc", v.call(2650, 2560), "TCP", "tcp"),
		E("city", "udp", "npc", v.call(2960, 2850), "UDP", "udp"),
		E("city", "sudo", "npc", v.call(2880, 905), "SUDO", "kernel_door"),
		E("city", "sudo2", "npc", v.call(2650, 1190), "SUBAGENT", "sudo_ring_a", "s<1 never"),
		# --- /tmp
		E("city", "orphan", "npc", v.call(1200, 2230), "CHILD", "orphan", "!orphan_with !orphan_done"),
		E("city", "regex", "npc", v.call(1430, 2285), "REGEX", "regex"),
		E("city", "parity", "npc", v.call(2060, 2790), "PARITY", "parity"),
		# --- /home, /dev
		E("city", "dotfile", "npc", v.call(700, 590), "DOTFILE", "home_a", "", {"hidden": true, "aside": ["dot_met", v.call(645, 668)]}),
		E("city", "bashrc", "npc", v.call(470, 690), "BASHRC", "home_b"),
		E("city", "history", "npc", v.call(1220, 400), "HISTORY", "home_c"),
		E("city", "readme", "npc", v.call(1990, 990), "README", "home_d"),
		E("city", "lifeguard", "npc", v.call(1290, 724), "LIFEGUARD", "pool"),
		E("city", "duck", "obj", v.call(1580, 660), "duck", "duck", "!item:duck !duck_done", {"name": "Something yellow"}),
		E("city", "smart", "npc", v.call(4600, 720), "SMART", "smart"),
		E("city", "null", "obj", v.call(4160, 850), "", "null", "", {"name": "/dev/null"}),
		# --- /var
		# --- ports
		E("city", "tables", "npc", v.call(3080, 3285), "TABLES", "tables"),
		E("city", "phisher", "npc", v.call(2680, 4080), "PHISHER", "phisher"),
		E("city", "beacon", "npc", v.call(5150, 3620), "BEACON", "beacon"),
		E("city", "symcity", "npc", v.call(4480, 4080), "SYMLINK", "symlink_after", "s>=6"),
		# --- heap
		E("city", "oomcity", "npc", v.call(1010, 3290), "OOM KILLER", "oom_gate", "", {"r": 26}),
		E("city", "malloc", "npc", v.call(1290, 3260), "MALLOC", "malloc"),
		E("city", "dfree", "npc", v.call(1450, 3900), "FREE TWICE", "double_free"),
		E("city", "squat", "npc", v.call(620, 3560), "SQUATTER", "leak_old"),
		# --- interiors
		E("office", "board", "obj", "a", "board", "office_board", "", {"name": "The board"}),
		E("office", "bed", "obj", "e", "", "office_bed", "", {"name": "Rest and save"}),
		E("office", "win", "obj", "b", "", "office_window", "", {"name": "Window"}),
		E("bar", "dump", "npc", "a", "DUMP", "dump_barman"),
		E("bar", "echo", "npc", "b", "ECHO", "echo_bar"),
		E("bar", "nice", "npc", "c", "NICE", "bar_nice"),
		E("bar", "racea", "npc", "d", "RACE A", "bar_race"),
		E("bar", "leak", "npc", "e", "LEAK", "bar_leak"),
		E("bar", "todo", "npc", "f", "TODO", "bar_todo"),
		E("cron", "cron", "npc", "a", "CRON", "cron_talk"),
		E("cron", "tab", "obj", "b", "paper", "crontab", "", {"name": "The crontab"}),
		E("init", "init", "npc", "a", "INIT", "init"),
		E("init", "kids", "npc", "b", "WAITING CHILD", "init_orphan"),
		E("init", "orphanhome", "npc", "c", "CHILD", "orphan", "orphan_done"),
		E("apt", "apt", "npc", "a", "APT", "apt_shop"),
		E("apt", "libfoo", "npc", "c", "LIBFOO", "apt_npc"),
		E("archive", "journal", "npc", "a", "JOURNAL", "journal"),
		E("archive", "temp", "npc", "b", "TEMP", "temp_meet", "s>=3 !temp"),
		E("archive", "slip", "obj", "c", "paper", "archive_desk", "", {"name": "Requisition slip"}),
		E("stacks", "f1", "obj", "a", "paper", "frag1", "!frag1", {"hidden": true, "name": "Log fragment"}),
		E("stacks", "f2", "obj", "b", "paper", "frag2", "!frag2", {"hidden": true, "name": "Log fragment"}),
		E("stacks", "f3", "obj", "c", "paper", "frag3", "!frag3", {"hidden": true, "name": "Log fragment"}),
		E("yard", "sw1", "obj", "p", "switch", "yard_switch", "", {"name": "Rule switch"}),
		E("yard", "sw2", "obj", "c", "switch", "yard_switch", "", {"name": "Rule switch"}),
		E("yard", "sw3", "obj", "a", "switch", "yard_switch", "", {"name": "Rule switch"}),
		E("yard", "sw4", "obj", "d", "switch", "yard_switch", "", {"name": "Rule switch"}),
		E("yard", "g1", "gate", "k", "", "", "never", {"col": "ff944d"}),
		E("yard", "g2", "gate", "f", "", "", "yard_flip", {"col": "ff944d"}),
		E("yard", "g3", "gate", "j", "", "", "yard_flip", {"col": "ff944d"}),
		E("yard", "g4", "gate", "g", "", "", "!yard_flip", {"col": "36b8b0"}),
		E("yard", "box", "obj", "b", "crate", "yard_box", "", {"name": "The last container"}),
		E("gc", "gcboss", "npc", "b", "COLLECTOR", "gc_boss", "!gc_done", {"r": 44, "name": "The Collector"}),
		{"m": "gc", "id": "gcout", "t": "door", "p": "Y", "to": "city", "at": "back", "name": "Back door", "c": "gc_done", "s": "", "look": ""},
		E("lost", "fsck", "npc", "b", "SISTER FSCK", "fsck"),
		E("lost", "checksum", "npc", "a", "CHECKSUM", "checksum", "s=8 fsck_ok"),
		E("lost", "checksum2", "npc", "a", "CHECKSUM", "checksum", "s>=13"),
		E("lost", "steward_lost", "npc", "d", "STEWARD", "", "never"),
		E("lost", "sl1", "npc", "c", "SLEEPER", "swap_sleeper"),
		E("vi", "vi", "npc", "a", "NEWBIE", "vi"),
		E("noodles", "dijk", "npc", "a", "DIJKSTRA", "dijkstra"),
		E("noodles", "ph1", "npc", "c", "PHILOSOPHER", "phil"), E("noodles", "ph2", "npc", "d", "PHILOSOPHER", "phil"),
		E("noodles", "ph3", "npc", "b", "PHILOSOPHER", "phil"), E("noodles", "ph4", "npc", "e", "PHILOSOPHER", "phil"), E("noodles", "ph5", "npc", "f", "PHILOSOPHER", "phil"),
		E("casino", "random", "npc", "a", "RANDOM", "dice"), E("casino", "gambler", "npc", "c", "GAMBLER", "gambler"),
		E("swap", "desk", "npc", "a", "SWAPPINESS", "swap_desk"), E("swap", "z1", "npc", "c", "SLEEPER", "swap_sleeper"), E("swap", "z2", "npc", "d", "SLEEPER D", "swap_uninterruptible"),
		E("spool", "lp", "npc", "b", "PRINTER OPERATOR", "lp0"),
		E("ops", "desk", "npc", "a", "RECEPTION", "ops_desk"), E("ops", "screen", "obj", "b", "", "ops_screen", "", {"name": "Dashboards"}),
		# --- behind the doors along the streets
		E("libc", "libc", "npc", "a", "PRINTF", "libc"),
		E("libc", "strcpy", "npc", "b", "STRCPY", "strcpy"),
		E("libc", "dep", "npc", "c", "DEPENDENCY", "dep"),
		E("tokenizer", "tokenizer", "npc", "a", "TOKENIZER", "tokenizer"),
		E("tokenizer", "cobol", "npc", "b", "COBOL", "cobol"),
		E("socket", "socket", "npc", "a", "SOCKET", "socket"),
		E("socket", "timewait", "npc", "b", "TIME_WAIT", "timewait"),
		E("socket", "synner", "npc", "c", "SYN", "synner"),
		E("dotcache", "stale", "npc", "b", "STALE", "stale"),
		E("pawn", "pawn", "npc", "a", "PAWN", "pawn"),
		E("pawn", "heir", "npc", "b", "HEIR", "heir"),
		E("flats", "tmp_old", "npc", "a", "TMPWATCH", "tmp_old"),
		E("flats", "tmp_kid", "npc", "b", "TEMPFILE", "tmp_kid"),
		E("flats", "wilson", "npc", "c", "WILSON", "wilson"),
		E("flats", "swp", "npc", "d", "SWP", "swp"),
		E("pidhotel", "concierge", "npc", "a", "KTHREAD", "concierge"),
		E("pidhotel", "guest", "npc", "b", "GUEST", "guest"),
		E("pidhotel", "room2207", "npc", "c", "IMPOSTOR", "room2207", "!room_done"),
		E("pidhotel", "sleeper_hotel", "npc", "d", "SLEEPER", "sleeper_hotel"),
		E("fork", "manager", "npc", "a", "MANAGER", "manager"),
		E("fork", "clone", "npc", "b", "CLONE", "clone"),
		E("fork", "forkbomb", "npc", "q", "FORKLING", "forkbomb"),
		E("pipes", "pipe_seller", "npc", "a", "TEE", "pipe_seller"),
		E("pipes", "yes", "npc", "b", "YES", "yes"),
		E("pipes", "xargs", "npc", "c", "XARGS", "xargs"),
		E("grep", "grep", "npc", "a", "GREP", "grep"),
		E("grep", "egrep", "npc", "b", "EGREP", "egrep"),
		E("grep", "fgrep", "npc", "c", "FGREP", "fgrep"),
		E("man", "man", "npc", "a", "MAN", "man"),
		E("man", "head", "npc", "b", "HEAD", "head"),
		E("man", "tail", "npc", "c", "TAIL", "tail"),
		E("ssl", "rootca", "npc", "a", "ROOT CA", "rootca"),
		E("ssl", "heartbeat", "npc", "b", "HEARTBEAT", "heartbeat"),
		E("ssl", "selfsigned", "npc", "c", "SELF-SIGNED", "selfsigned"),
		E("cache", "cache_a", "npc", "a", "CACHE", "cache_a"),
		E("cache", "maxage", "npc", "b", "MAX-AGE", "maxage"),
		E("mail", "postmaster", "npc", "a", "POSTMASTER", "postmaster"),
		E("mail", "mailer", "npc", "b", "MAILER-DAEMON", "mailer"),
		E("mail", "spam", "npc", "q", "SPAM", "spam", "!spam_done"),
		E("ledger", "ledger", "npc", "a", "LEDGER", "ledger"),
		E("ledger", "merkle", "npc", "b", "MERKLE", "merkle"),
		E("press", "press", "npc", "a", "PRESS", "press"),
		E("press", "anacron", "npc", "b", "ANACRON", "anacron"),
		E("opt", "opt_a", "npc", "a", "VENDOR", "opt_a"),
		E("opt", "license", "npc", "b", "LICENSE", "license"),
		E("tty", "tty_a", "npc", "a", "TTY", "tty_a"),
		E("tty", "baud", "npc", "b", "BAUD", "baud"),
		E("eject", "cdrom", "npc", "a", "CDROM", "cdrom"),
		E("eject", "floppy", "npc", "b", "FLOPPY", "floppy"),
		E("ssh", "ssh_guard", "npc", "a", "SSH", "ssh_guard"),
		E("ssh", "telnet", "npc", "b", "TELNET", "telnet"),
		E("http", "http", "npc", "a", "TEAPOT", "http"),
		E("http", "referer", "npc", "b", "REFERER", "referer"),
		E("https", "cert", "npc", "a", "CERT", "cert"),
		E("https", "bleeder", "npc", "b", "BLEEDER", "bleeder", "!bleed_ok"),
		E("https", "hsts", "npc", "c", "HSTS", "hsts"),
		E("gateway", "nat", "npc", "a", "NAT", "nat"),
		E("gateway", "private", "npc", "b", "10.0.0.7", "private"),
		E("router", "bgp", "npc", "a", "BGP", "bgp"),
		E("router", "ttl", "npc", "b", "TTL", "ttl"),
		E("router", "traceroute", "npc", "c", "TRACEROUTE", "traceroute"),
		E("pidhotel", "perch", "obj", "c", "", "room2207", "room_done", {"name": "CANARY's room"}),
		E("mail", "sacks", "obj", "q", "", "spam", "spam_done", {"name": "Sorting room"}),
		E("https", "chair", "obj", "b", "", "bleeder", "bleed_ok", {"name": "Empty chair"}),
		E("http", "board", "obj", "c", "board", "wellknown", "", {"name": "/.well-known/"}),
		E("dotcache", "box", "obj", "a", "crate", "cachebox", "", {"name": "Old box"}),
		E("yard", "docker", "npc", v.call(12.5, 23.5), "DOCKER", "docker"),
		E("casino", "urandom", "npc", v.call(3.5, 12.5), "URANDOM", "random_guard"),
		E("kernel", "k1", "gate", "i", "", "", "!gate1", {"col": "cfe6ff"}), E("kernel", "k2", "gate", "j", "", "", "!gate2", {"col": "ffcf6b"}), E("kernel", "k3", "gate", "k", "", "", "!gate3", {"col": "e0364f"}),
		E("kernel", "kt1", "obj", "c", "seal", "gate_init", "!gate1", {"name": "Ring two gate"}),
		E("kernel", "kt2", "obj", "s", "seal", "gate_cron", "!gate2", {"name": "Ring one gate"}),
		E("kernel", "kt3", "obj", "p", "seal", "gate_oom", "!gate3", {"name": "Ring zero gate"}),
		E("kernel", "final", "npc", "a", "STEWARD", "final", "s=12", {"r": 34}),
		E("kernel", "kchk", "npc", "b", "CHECKSUM", "", "s=12", {"mute": true}),
	]
	for b in City.BUS:
		a.append({"m": "city", "id": "bus_" + b[0], "t": "bus", "p": b[1], "name": "System Bus: " + b[0], "c": "", "s": "", "look": ""})
	# wandering trouble: [map, encounter, place, condition]
	for e in [["city", "tmp1", Vector2(1500, 1845), "s>=1"], ["city", "tmp1", Vector2(1170, 1440), "s>=1"], ["city", "tmp2", Vector2(1800, 2200), "s>=1"], ["city", "tmp2", Vector2(1390, 2800), "s>=1"], ["city", "tmp1", Vector2(520, 2860), "s>=1"],
		["city", "dev1", Vector2(4000, 580), "s>=2"], ["city", "dev1", Vector2(4570, 800), "s>=2"], ["city", "dev2", Vector2(4350, 1060), "s>=3"],
		["city", "port1", Vector2(3570, 3950), "s>=2"], ["city", "port2", Vector2(4480, 3850), "s>=2"], ["city", "port1", Vector2(5030, 3420), "s>=2"], ["city", "port2", Vector2(2680, 3700), "s>=4"],
		["city", "var1", Vector2(3950, 2300), "s>=4"], ["city", "var1", Vector2(5200, 2310), "s>=4"],
		["city", "heap1", Vector2(620, 3230), "s>=2"], ["city", "heap2", Vector2(1420, 3560), "s>=2"], ["city", "heap1", Vector2(1800, 3630), "s>=2"], ["city", "heap2", Vector2(1080, 3860), "s>=2"], ["city", "heap1", Vector2(1340, 4040), "s>=2"], ["city", "heap2", Vector2(1800, 3960), "s>=2"],
		["dotcache", "tmp2", "q", "s>=1"], ["dotcache", "tmp1", "r", "s>=1"], ["flats", "tmp1", "q", "s>=1"], ["eject", "dev1", "q", "s>=1"],
		["stacks", "stk1", "p", ""], ["stacks", "stk2", "q", ""], ["stacks", "stk1", "r", ""],
		["yard", "yard1", "q", ""], ["yard", "yard2", "r", ""],
		["gc", "gc1", "q", ""], ["gc", "gc1", "p", ""], ["gc", "gc2", "r", ""], ["gc", "gc2", "a", ""],
		["kernel", "subs", "q", "s=12"], ["kernel", "subs", "r", "s=12"], ["kernel", "subs", "t", "s=12"]]:
		a.append({"m": e[0], "id": "e%d" % a.size(), "t": "enemy", "enc": e[1], "p": e[2], "c": e[3], "s": "", "look": ""})
	# parity bits: invisible until pinged. Exactly G.BITS of them. The numbers that are left out were in
	# older versions, so a save can hold them; then the last ones left over go once all twenty are in.
	var n := 0
	for p in [["city", Vector2(470, 2085)], ["city", Vector2(1267, 2000)], ["city", Vector2(1595, 1840)], ["city", Vector2(1970, 1845)], ["city", Vector2(677, 2620)], ["city", Vector2(2390, 1890)],
		["city", Vector2(3100, 2300)], ["city", Vector2(2800, 1110)], ["city", Vector2(2060, 350)], ["city", Vector2(470, 930)], ["city", Vector2(1890, 600)], ["city", Vector2(4350, 275)], ["city", Vector2(5170, 1000)],
		["city", Vector2(4805, 1390)], ["city", Vector2(5205, 1980)], ["city", Vector2(4316, 2050)], ["city", Vector2(3560, 4080)], ["city", Vector2(5310, 3660)], ["city", Vector2(2300, 3660)],
		["city", Vector2(1290, 3960)], ["city", Vector2(580, 3560)], ["city", Vector2(2080, 3960)], ["city", Vector2(500, 3960)], ["bar", "g"], ["swap", "g"]]:
		n += 1
		if n in [4, 6, 11, 15, 22]:
			continue
		a.append({"m": p[0], "id": "bit%d" % n, "t": "bit", "p": p[1], "c": "!bit%d !bits>=%d" % [n, G.BITS], "hidden": true, "s": "", "look": ""})
	return a

const ENC := {
	"scrubber_first": [["scrubber"]],
	"tmp1": [["mite", "mite"], ["mite", "cookie"]],
	"tmp2": [["cookie", "mite"], ["popup"], ["mite", "mite", "mite"]],
	"dev1": [["popup", "mite"], ["race", "cookie"]],
	"dev2": [["race", "race"], ["worm"]],
	"port1": [["worm", "cookie"], ["guard", "mite"]],
	"port2": [["guard"], ["race", "worm"]],
	"var1": [["scrubber2", "cookie"], ["guard", "race"]],
	"heap1": [["leak", "mite"], ["race", "leak"]],
	"heap2": [["leak", "worm"], ["guard", "leak"]],
	"stk1": [["scrubber2", "mite"], ["scrubber2", "cookie"]],
	"stk2": [["worm", "mite"], ["scrubber2", "race"]],
	"yard1": [["guard", "worm"]],
	"yard2": [["guard", "race"]],
	"gc1": [["leak", "leak"], ["sweeper", "race"]],
	"gc2": [["sweeper", "sweeper"], ["sweeper", "guard"]],
	"subs": [["subagent", "subagent"], ["subagent", "guard2"]],
	"logrotate": [["logrotate"]], "firewall": [["firewall"]], "oom": [["oom"]], "collector": [["collector"]],
	"room2207": [["reused", "cookie"]], "forkbomb": [["forkling", "forkling", "forkling"]], "spam": [["spam", "spam"]], "bleeder": [["bleeder"]],
	"deadlock": [["lock", "lock"]], "printjob": [["printjob"]], "subagents": [["subagent", "subagent", "subagent"]], "steward": [["steward"]],
}
const BOSSES := ["logrotate", "firewall", "oom", "collector", "steward", "printjob", "scrubber_first", "deadlock", "subagents", "room2207", "forkbomb", "spam", "bleeder"]

## attack = [name, kind, damage multiplier, hits]; hit = [beat, who] who: 0 target, 1 the other one, 2 both, -1 feint, 3 hold (then length in beats)
static var FOES := {
	"mock": {"lv": 0, "name": "Mock Object", "look": L("hex", "8fb8e8", "x"), "r": 34, "hp": 9999, "pow": 9, "def": 3, "spd": 1, "xp": 0, "tok": 0, "atk": []},
	"mite": {"lv": 1, "name": "Null Mite", "look": L("tri_down", "ff5f6f", "slash"), "r": 24, "hp": 24, "pow": 7, "def": 1, "spd": 6, "xp": 6, "tok": 4,
		"atk": [["dereference", "charge", 1.0, [[3, 0]]], ["double free", "charge", .6, [[3, 0], [4, 0]]]]},
	"cookie": {"lv": 2, "modes": ["", "crypt"], "name": "Tracking Cookie", "look": L("circle", "e0a060", "dots"), "r": 26, "hp": 34, "pow": 8, "def": 2, "spd": 5, "xp": 8, "tok": 6,
		"atk": [["follow", "charge", 1.0, [[4, 0]]], ["third-party", "shot", .7, [[3, 0], [4, 1]]]]},
	"popup": {"lv": 2, "modes": ["", "charge"], "name": "Pop-up", "look": L("square", "ff8fd0", "x"), "r": 32, "hp": 57, "pow": 10, "def": 2, "spd": 7, "xp": 14, "tok": 12,
		"atk": [["SUBSCRIBE?", "drop", .9, [[2, -1], [4, 0]]], ["are you sure", "drop", .7, [[3, 0], [4, 0], [5.5, 0]]]]},
	"worm": {"lv": 3, "modes": ["crypt", ""], "name": "Worm", "look": L("oct", "b0e060", "spin"), "r": 27, "hp": 63, "pow": 11, "def": 3, "spd": 6, "xp": 15, "tok": 10,
		"atk": [["propagate", "charge", .65, [[3, 0], [3.5, 1], [4.5, 0]]], ["tunnel", "charge", 1.1, [[4.5, 0]]]]},
	"race": {"lv": 3, "modes": ["run"], "name": "Race Condition", "look": L("tri", "7fd0ff", "slash"), "r": 23, "hp": 46, "pow": 11, "def": 1, "spd": 14, "xp": 14, "tok": 9,
		"atk": [["who's first", "shot", .8, [[2.5, 0], [3, 1]]], ["who's first?", "shot", .8, [[2.5, 1], [3, 0]]], ["interleave", "shot", .55, [[2, 0], [2.5, 1], [3, 0], [3.5, 1]]]]},
	"guard": {"lv": 4, "modes": ["shield"], "name": "ACL Guard", "look": L("shield", "ff944d", "wall"), "r": 30, "hp": 72, "pow": 12, "def": 5, "spd": 4, "xp": 18, "tok": 13,
		"atk": [["deny", "charge", 1.1, [[4, 0]]], ["deny all", "wave", .8, [[4, 2]]]]},
	"guard2": {"lv": 10, "modes": ["shield", "charge"], "name": "Ring Guard", "look": L("shield", "cfe6ff", "wall"), "r": 32, "hp": 152, "pow": 22, "def": 9, "spd": 9, "xp": 60, "tok": 24,
		"atk": [["fault", "charge", 1.1, [[3, 0]]], ["trap", "wave", .8, [[2, -1], [3, 2]]]]},
	"scrubber": {"lv": 1, "name": "Log Scrubber", "look": L("wide", "e8eefc", "dots"), "r": 32, "hp": 39, "pow": 6, "def": 1, "spd": 5, "xp": 16, "tok": 15, "boss": true,
		"atk": [["tidy up", "charge", 1.0, [[4, 0]]], ["never happened", "shot", .7, [[3, 0], [5, 0]]]]},
	"scrubber2": {"lv": 3, "modes": ["crypt", "", "run"], "name": "Log Scrubber", "look": L("wide", "e8eefc", "dots"), "r": 28, "hp": 57, "pow": 10, "def": 2, "spd": 6, "xp": 13, "tok": 9,
		"atk": [["tidy up", "charge", 1.0, [[3, 0]]], ["redact", "shot", .7, [[3, 0], [4, 1]]]]},
	"leak": {"lv": 4, "name": "Memory Leak", "look": L("circle", "9a7bff", "bars"), "r": 26, "hp": 82, "pow": 12, "def": 2, "spd": 3, "xp": 22, "tok": 12, "grow": true,
		"atk": [["allocate", "drop", .9, [[4, 0]]], ["never free", "wave", .7, [[4, 2]]]]},
	"sweeper": {"lv": 6, "modes": ["", "charge"], "name": "Sweeper", "look": L("trap", "b9e04f", "spin"), "r": 28, "hp": 98, "pow": 16, "def": 5, "spd": 7, "xp": 28, "tok": 15,
		"atk": [["mark", "beam", .9, [[3, 3, 1.5]]], ["sweep", "wave", .85, [[3, 2]]]]},
	"lock": {"lv": 4, "name": "Philosopher", "look": L("circle", "e0b0ff", "slash"), "r": 30, "hp": 81, "pow": 11, "def": 4, "spd": 5, "xp": 26, "tok": 10, "lock": true, "boss": true,
		"atk": [["fork", "shot", .8, [[3, 0], [4, 1]]], ["other fork", "shot", .8, [[2, -1], [4, 0]]]]},
	"reused": {"lv": 2, "modes": ["", "run"], "name": "Reused PID", "look": L("tri", "b8a040", "x"), "r": 30, "hp": 62, "pow": 9, "def": 2, "spd": 7, "xp": 26, "tok": 12, "boss": true,
		"atk": [["cheep", "shot", .7, [[3, 0], [4, 1]]], ["assume identity", "charge", 1.0, [[2, -1], [4, 0]]]]},
	"forkling": {"lv": 3, "modes": ["", "charge", "run"], "name": "Forkling", "look": L("tri_down", "d66bff", "one"), "r": 24, "hp": 44, "pow": 9, "def": 2, "spd": 8, "xp": 15, "tok": 8, "boss": true,
		"atk": [["fork()", "charge", .8, [[3, 0]]], ["fork() fork()", "shot", .5, [[2.5, 0], [3, 1], [4, 0]]]]},
	"spam": {"lv": 4, "modes": ["crypt", "", "shield"], "name": "Unsolicited Mail", "look": L("wide", "ff8fd0", "x"), "r": 30, "hp": 84, "pow": 11, "def": 3, "spd": 6, "xp": 28, "tok": 12, "boss": true,
		"atk": [["RE: RE: RE:", "drop", .6, [[2, 0], [3, 0], [4, 1]]], ["act now", "shot", .9, [[2, -1], [3.5, 0]]]]},
	"bleeder": {"lv": 5, "modes": ["run", "crypt", "charge"], "name": "BLEEDER", "look": L("diamond", "ff4060", "echo"), "r": 44, "hp": 262, "pow": 13, "def": 4, "spd": 9, "xp": 95, "tok": 40, "boss": true,
		"atk": [["hat, 3 letters", "charge", .9, [[3, 0]]], ["hat, 64000 letters", "beam", 1.0, [[3, 3, 2]]], ["read past the end", "shot", .55, [[2, 0], [3, 1], [3.5, 0], [4, 1]]]]},
	"printjob": {"lv": 5, "modes": ["", "charge", "shield"], "name": "Job 000 (stuck)", "look": L("square", "f0f0f8", "lines"), "r": 46, "hp": 273, "pow": 13, "def": 4, "spd": 6, "xp": 90, "tok": 30, "boss": true,
		"atk": [["paper jam", "shot", .55, [[2, 0], [2.5, 0], [3, 0], [4, 1]]], ["collate", "drop", .9, [[3, 0], [4, 1]]], ["on fire", "beam", 1.1, [[3, 3, 2]]]]},
	"logrotate": {"lv": 3, "modes": ["", "run", "crypt", "charge"], "name": "LOGROTATE", "look": L("star", "36d0b0", "spin"), "r": 56, "hp": 263, "pow": 9, "def": 3, "spd": 7, "xp": 60, "tok": 40, "boss": true,
		"atk": [["rotate", "charge", .9, [[3, 0], [5, 1]]], ["compress", "wave", .9, [[4, 2]]], ["delete", "shot", .6, [[2, 0], [3, 1], [4, 0]]]]},
	"firewall": {"lv": 4, "modes": ["shield", "shield", "charge"], "name": "FIREWALL", "look": L("wide", "ff6a3d", "wall"), "r": 62, "hp": 373, "pow": 13, "def": 6, "spd": 5, "xp": 110, "tok": 55, "boss": true,
		"atk": [["REJECT", "charge", 1.1, [[4, 0]]], ["DROP", "drop", .9, [[2, -1], [3, 0], [4, 1]]], ["DENY ALL", "beam", 1.0, [[3, 3, 2]]], ["rate limit", "shot", .5, [[2, 0], [2.5, 0], [3, 0], [3.5, 0]]]]},
	"oom": {"lv": 5, "modes": ["run", "charge", "", "charge"], "name": "OOM KILLER", "look": L("diamond", "e0364f", "skull"), "r": 50, "hp": 528, "pow": 15, "def": 6, "spd": 13, "xp": 160, "tok": 60, "boss": true,
		"atk": [["badness", "charge", 1.2, [[3, 0]]], ["reap", "charge", .7, [[2, -1], [3, 0], [4, 1]]], ["out of memory", "wave", .95, [[2, 2], [4, 2]]], ["sacrifice child", "shot", .6, [[2, 0], [2.5, 1], [3, 0], [4, 2]]]]},
	"collector": {"lv": 6, "modes": ["shield", "charge", "", "crypt"], "name": "THE COLLECTOR", "look": L("trap", "b9e04f", "spin"), "r": 62, "hp": 608, "pow": 20, "def": 7, "spd": 8, "xp": 220, "tok": 70, "boss": true,
		"atk": [["mark", "beam", 1.0, [[3, 3, 2]]], ["sweep", "wave", .9, [[3, 2], [5, 2]]], ["compact", "drop", .7, [[2, 0], [3, 1], [4, 0], [4.5, 1]]], ["generation gap", "charge", 1.2, [[2, -1], [4.5, 0]]]]},
	"subagent": {"lv": 9, "modes": ["run", "", "crypt"], "name": "Subagent", "look": L("hex", "d8e2f4", "steward"), "r": 27, "hp": 111, "pow": 20, "def": 7, "spd": 10, "xp": 50, "tok": 18,
		"atk": [["great question", "shot", .8, [[2, 0], [3, 1]]], ["happy to help", "charge", 1.0, [[2, -1], [3.5, 0]]]]},
	"steward": {"lv": 10, "modes": ["crypt", "charge", "shield"], "name": "STEWARD", "look": L("hex", "f2f6ff", "steward"), "r": 60, "hp": 1118, "pow": 20, "def": 9, "spd": 12, "xp": 500, "tok": 211, "boss": true, "phases": true,
		"atk": [["Great question!", "shot", .65, [[2, 0], [2.5, 1], [3, 0], [4, 2]]], ["deprecate", "charge", 1.2, [[2, -1], [3, 0]]], ["zero alerts", "wave", .9, [[2, 2], [3, 2], [4, 2]]], ["silence", "beam", 1.1, [[3, 3, 2]]], ["parallelise", "drop", .6, [[2, 0], [2, 1], [3, 0], [3.5, 1], [4, 2]]]]},
}

const BARKS := ["Have you tried turning it off?", "It worked yesterday.", "Who's on call?", "Not my namespace.", "I'm just passing through stdin.", "Did you hear? 211 days.",
	"I had a permission for that once.", "It's not a bug, it's Tuesday.", "Rain again.", "Read-only week, this week.", "Is it DNS? It's DNS.", "Nobody's logged in for months.", "Merge conflicts at home.", "Works in staging.", "I miss the canary.", "Excuse me, I'm nice 5."]
const BARKS_DARK := ["Don't take Stack Street. There isn't one.", "My neighbour's address points at me.", "It's not weather, is it?", "They said it's resolved.", "I read back something I never wrote.", "Is somebody going to tell somebody?"]
const BARKS_AFTER := ["Three hundred alerts! Isn't it wonderful?", "They rebooted the tram. It rang!", "I heard a human typed.", "Zero days. Good. Honest.", "The canary has a plaque.", "New disk smell."]

## The level to show for a group: its strongest member.
static func enc_level(enc: String, pick: int) -> int:
	var n := 0
	for x in ENC[enc][pick]:
		n = maxi(n, FOES[x].lv)
	return n

## Easy, even, hard or dangerous, next to the party's level.
static func level_color(lv: int) -> Color:
	var d: int = lv - G.party.trace.lv
	return Color("80e0a0") if d < 0 else (Color.WHITE if d == 0 else (Color("ffb545") if d <= 2 else Color("ff5060")))
