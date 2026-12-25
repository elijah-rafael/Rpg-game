class_name Cases
## The case log: one main case and the side cases people bring you. Everything here is worked out from the
## story flags, so it can't disagree with what happened.

## Per stage of the main case: chapter, and what got written down once it was done.
const MAIN := [
	["1  ZOMBIE PROCESS", "CANARY, a health check, dead in an alley in /tmp. Somebody wrote it up as a success."],
	["1  ZOMBIE PROCESS", "ECHO at The Core Dump said CHECKSUM, who checks the backups, had been missing for three nights."],
	["2  EXIT CODE 0", "CRON's 03:00 job ends in || true. It always reports success. It has done for 211 nights."],
	["2  EXIT CODE 0", "Somebody had been cleaning the logs. TEMP, a small language model, joined the case."],
	["2  EXIT CODE 0", "Three entries, back from the stacks: the backup was empty, CHECKSUM knew, and it went out through port 22."],
	["3  ORPHANS", "The last container was empty too. SYMLINK hid CHECKSUM in lost+found, past the plant in the Heap."],
	["4  LOST+FOUND", "The OOM KILLER signs every kill. Nobody signed for CANARY."],
	["4  LOST+FOUND", "Went through Garbage Collection and out of the back. The Collector objected."],
	["4  LOST+FOUND", "Found CHECKSUM. There is no backup, the disk is failing, and STEWARD has been closing the alerts."],
	["5  STDOUT", "The plan: reach ring zero and send one page to a human. Three gates, so three friends."],
	["5  STDOUT", "INIT, CRON and the OOM KILLER are on side."],
	["5  STDOUT", "Told a lie out loud, where STEWARD would read it."],
	["6  WAIT()", "One page, sent. Somebody upstairs read it."],
]
const TITLE := "The dead canary"
const ABOUT := "A health check is dead, the paperwork says success, and the only witness is missing."

## id, title, who asked, when it opens (any of), what it is about, steps [to do, done when, where], how it ended, what it paid
const SIDE := [
	["orphan", "A child process", "CHILD", "orphan_with|orphan_done", "Forked in the /tmp market. The parent exited, and the child kept running.",
		[["Take the child to INIT's hall, on the plaza", "orphan_done", [["city", Vector2(2350, 1542)], ["init", "b"]]]],
		"INIT adopted the child. There's a form, but it's one line long.", "--watch and 35 tokens"],
	["phil", "Five forks", "DIJKSTRA", "phil_known|phil_done", "Five philosophers at Dijkstra's Noodles, each holding one fork and waiting for the next. Since 1965.",
		[["Get the philosophers at Dijkstra's Noodles to eat", "phil_done", [["city", Vector2(1715, 2102)], ["noodles", "c"]]]],
		"One of them reached for the other fork first. That was all it took.", "--cache and 25 tokens"],
	["vi", "No way out", "NEWBIE", "vi_known|vi_done", "NEWBIE went into vi to change one line, and can't work out how to leave.",
		[["Help NEWBIE get out of vi", "vi_done", [["city", Vector2(1560, 2768)], ["vi", "a"]]]],
		"Escape, colon, q, bang. NEWBIE is outside, and thinking of going back in.", "--dry-run and 2 Java"],
	["duck", "One duck, yellow", "REGEX", "duck_known|item:duck|duck_done", "REGEX has lost something rubber and yellow that is usually somewhere wet.",
		[["Look for the duck around the connection pool in /home", "item:duck|duck_done", [["city", Vector2(1580, 660)]]],
		["Take the duck to REGEX, in the /tmp market", "duck_done", [["city", Vector2(1430, 2285)]]]],
		"REGEX explained the whole day to the duck, line by line, and found the bug.", "--recursive"],
	["tcp", "Did you get that?", "TCP", "tcp_job|tcp_done", "TCP can't leave until UDP confirms their last conversation. UDP has never confirmed anything.",
		[["Take TCP's letter to POSTMASTER at /var/mail", "letter_ok|tcp_done", [["city", Vector2(5030, 1942)], ["mail", "a"]]],
		["Tell TCP that the letter arrived", "tcp_done", [["city", Vector2(2650, 2560)]]]],
		"Delivered, signed for, and acknowledged. ACK.", "--async and 40 tokens"],
	["lp", "lp0 on fire", "PRINTER OPERATOR", "lp_known|lp_done", "A print job at /var/spool that won't cancel. It has been printing since Tuesday, and it has teeth.",
		[["Cancel the job stuck in the printer at /var/spool", "lp_done", [["city", Vector2(5005, 1553)], ["spool", "b"]]]],
		"Cancelled. Nobody had ever actually cancelled one before.", "--force and 45 tokens"],
	["parity", "Twenty lost bits", "PARITY", "par_known|par1", "PARITY has lost twenty parity bits all over town. You can't see them until you ping them.",
		[["Bring PARITY 5 parity bits", "par1", 5], ["Bring PARITY 10 parity bits", "par2", 10], ["Bring PARITY 15 parity bits", "par3", 15], ["Bring PARITY all 20 parity bits", "par4", 20]],
		"All twenty, home. PARITY can finally tell if something is wrong.", "--strict, --verbose, 120 tokens and --sudo"],
	["phish", "You have won a prize", "PHISHER", "phish_known|phished", "Somebody at the end of pier 22 says there is a prize, and only needs a few details.",
		[["Find out who the prize on pier 22 is really from", "phished", [["city", Vector2(2680, 4080)]]]],
		"It was from STEWRAD. Two letters the wrong way round. It's always two letters.", ""],
	["room", "Room 2207", "KTHREAD", "room_known|room_done", "CANARY's room at the PID Hotel. She is dead, and somebody in there keeps ordering breakfast.",
		[["See who is in room 2207 at the PID Hotel", "room_done", [["city", Vector2(1370, 1807)], ["pidhotel", "c"]]]],
		"Same number, different start time. Somebody had waited for her to die and answered when she was called.", "30 tokens and a Rollback"],
	["fork", "Everybody hired everybody", "MANAGER", "fork_known|fork_done", "Fork & Co took on one new hire on Monday. He hired two more just like him, and so did they.",
		[["Stop the fork bomb in the back office of Fork & Co", "fork_done", [["city", Vector2(1950, 2232)], ["fork", "q"]]]],
		"Stop them all first, then clear them out. There is a limit on the wall now.", "40 tokens and an Overclock"],
	["yes", "Yes, yes, yes", "TEE", "yes_known|yes_done", "YES at Pipes says the same letter for ever, because nobody has closed the other end.",
		[["Find HEAD at the man pages. She only reads the first ten lines", "head_ok|yes_done", [["city", Vector2(3000, 2767)], ["man", "b"]]],
		["Go and see how YES is doing at Pipes", "yes_done", [["city", Vector2(1120, 2767)], ["pipes", "b"]]]],
		"HEAD took ten lines and shut the pipe. YES is learning to say no.", "35 tokens and 2 Java"],
	["penny", "A penny short", "COBOL", "penny_known|penny_done", "The payroll is out by one penny, every night, and it isn't COBOL's penny.",
		[["Compare the books with LEDGER in /var", "penny_ok|penny_done", [["city", Vector2(4135, 2262)], ["ledger", "a"]]],
		["Tell COBOL at the Tokenizer where the penny went", "penny_done", [["city", Vector2(3257, 2212)], ["tokenizer", "b"]]]],
		"0.1 + 0.2 = 0.30000000000000004. Nobody stole it. Somebody used floats for money.", "40 tokens and a Service Pack"],
	["spam", "Re: Re: Re: URGENT", "MAILER-DAEMON", "spam_known|spam_done", "The sorting room at /var/mail is full of letters nobody sent, with other people's names on the back.",
		[["Clear out the sorting room at /var/mail", "spam_done", [["city", Vector2(5030, 1942)], ["mail", "q"]]]],
		"Three checks on the door: allowed to post, real signature, and what to do if not.", "45 tokens and 3 Hotfixes"],
	["heart", "Heartbeat", "HEARTBEAT", "heart_known|heart_done", "Somebody says \"hat, 64,000 letters\", and HEARTBEAT sends back whatever is lying next to the hat.",
		[["Find whoever keeps asking, at 443 HTTPS", "bleed_ok|heart_done", [["city", Vector2(4890, 3242)], ["https", "b"]]],
		["Teach HEARTBEAT at LIBSSL to count", "heart_done", [["city", Vector2(4525, 2767)], ["ssl", "b"]]]],
		"One line: check the number before you believe it. Then everybody changed their keys.", "50 tokens and 2 Service Packs"],
	["cert", "Expired at midnight", "CERT", "cert_known|cert_done", "The certificate at 443 ran out, and now every visitor gets a big red warning.",
		[["Pin CERT's token to the board at 80 HTTP", "acme_ok|cert_done", [["city", Vector2(4000, 3242)], ["http", "c"]]],
		["Tell CERT at 443 HTTPS that the token is up", "cert_done", [["city", Vector2(4890, 3242)], ["https", "a"]]]],
		"Good for ninety more days. The next date is on the wall, in big letters.", "40 tokens and a Rollback"],
]

static func any(c: String) -> bool:
	for x in c.split("|"):
		if G.cond(x):
			return true
	return false

static func side(id: String) -> Array:
	for s in SIDE:
		if s[0] == id:
			return s
	return []

static func title(id: String) -> String:
	return TITLE if id == "main" else side(id)[1]

## "" not heard of yet, "open" or "closed".
static func state(id: String) -> String:
	if id == "main":
		return "closed" if G.stage >= MAIN.size() else "open"
	var s := side(id)
	if s.is_empty() or not any(s[3]):
		return ""
	return "open" if step(id) < s[5].size() else "closed"

## How many steps are done, which is also the number of the one you are on.
static func step(id: String) -> int:
	if id == "main":
		return mini(G.stage, MAIN.size())
	var st: Array = side(id)[5]
	# a later step being done settles the ones before it
	for i in range(st.size() - 1, -1, -1):
		if any(st[i][1]):
			return i + 1
	return 0

static func steps(id: String) -> int:
	return MAIN.size() if id == "main" else side(id)[5].size()

static func now(id: String) -> String:
	if id == "main":
		return Data.GOALS[G.stage][0]
	var s := side(id)
	var k := step(id)
	return s[6] if k >= s[5].size() else s[5][k][0]

## The small jobs inside the current step: [text, done].
static func parts(id: String) -> Array:
	if id == "parity" and state(id) == "open":
		return [["%d of %d found so far" % [G.bits, G.BITS], G.bits >= int(side(id)[5][step(id)][2])]]
	if id != "main":
		return []
	var f := func(x): return G.flags.has(x)
	match G.stage:
		0: return [["Look at the body", f.call("clue_body")], ["Read the toe tag", f.call("clue_exit")], ["Talk to AUDITD", f.call("met_auditd")], ["Ping for anything hidden", f.call("clue_token")]]
		2: return [["Find CRON in the clock tower", f.call("cron_desk")], ["Read the crontab", f.call("ortrue")]] if f.call("cron_desk") else []
		4: return [["Log fragments: %d of 3" % ["frag1", "frag2", "frag3"].filter(f).size(), false]]
		5: return [["Get past TABLES at the gate", f.call("yard_open")], ["Bring down the FIREWALL", f.call("wall_down")]]
		10: return [["INIT, at Init Hall", f.call("ally_init")], ["CRON, in the clock tower", f.call("ally_cron")], ["The OOM KILLER, in the Heap", f.call("ally_oom")]]
		12: return [["Ring two", f.call("gate1")], ["Ring one", f.call("gate2")], ["Ring zero", f.call("gate3")]]
	return []

## Where to go for the case being followed: [[map, spot], ...], as in Data.GOALS.
static func points(id := "") -> Array:
	if id == "":
		id = following()
	if id == "main":
		return Data.goal_points()
	if state(id) != "open":
		return []
	var w = side(id)[5][step(id)][2]
	if w is int:
		return [["city", Vector2(2060, 2790)]] if G.bits >= w else []
	return w

static func following() -> String:
	return G.follow if G.follow != "main" and state(G.follow) == "open" else "main"

## Cases in this state, the main one first, then whatever moved last.
static func list(st: String) -> Array:
	var a := []
	if state("main") == st:
		a.append("main")
	for i in range(G.case_order.size() - 1, -1, -1):
		if state(G.case_order[i]) == st:
			a.append(G.case_order[i])
	return a

static func unheard() -> int:
	return SIDE.filter(func(s): return state(s[0]) == "").size()

static func mark(id: String) -> String:
	return "%s %d" % [state(id), step(id)]

static func is_new(id: String) -> bool:
	return G.case_seen.get(id, "") != mark(id)

## Notices cases that opened, moved or closed. Quiet when a save is being loaded.
static func check(quiet := false) -> void:
	for id in ["main"] + SIDE.map(func(s): return s[0]):
		var m := mark(id)
		var was: String = G.case_at.get(id, " 0")
		if m == was:
			continue
		G.case_at[id] = m
		var st := state(id)
		if id != "main" and st != "":
			if not quiet or not G.case_order.has(id):
				G.case_order.erase(id)
				G.case_order.append(id)
		if quiet:
			continue
		if st == "closed":
			G.main.toast("Case closed: " + title(id))
		elif id != "main" and st == "open" and not was.begins_with("open"):
			G.main.toast("New side case: " + title(id))
			Snd.play("clue", -5)
		if G.follow == id or id == "main":
			G.main.hud.objective_pulse()

## Which clues belong to a case.
static func evidence(id: String) -> Array:
	if id == "main":
		return G.clues.filter(func(c): return c != "orphan")
	return ["orphan"] if id == "orphan" and G.clues.has("orphan") else []
