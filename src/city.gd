class_name City
## The map of the server: one hand-laid city. Units are pixels at 1:1 zoom.

const BOUNDS := Rect2(180, 60, 5240, 4260)
const ROSE := Color("ff5f8f")
const MAG := Color("d66bff")
const CYAN := Color("4fe0e6")
const ICE := Color("cfe6ff")
const GREEN := Color("4fe39a")
const TEAL := Color("36b8b0")
const ORANGE := Color("ff944d")
const VIOLET := Color("9a7bff")
const ACID := Color("b9e04f")
const GOLD := Color("ffcf6b")
const BLUE := Color("4aa8ff")
const WARM := Color("ffc98a")

const DISTRICTS := [
	["/home", Rect2(180, 60, 1960, 1100), WARM, "quiet streets"],
	["/dev", Rect2(3460, 60, 1960, 1100), MAG, "device district"],
	["kernel", Rect2(2140, 60, 1320, 1190), ICE, "ring road"],
	["/tmp", Rect2(180, 1160, 1910, 1730), ROSE, "nothing here is permanent"],
	["userland plaza", Rect2(2090, 1190, 1430, 1700), CYAN, "where every $PATH leads"],
	["/var", Rect2(3520, 1160, 1900, 1730), GREEN, "things that change"],
	["the heap", Rect2(180, 2890, 2000, 1430), VIOLET, "allocated, never freed"],
	["the ports", Rect2(2180, 2890, 3240, 1430), ORANGE, "0 to 65535"],
]

static func district(p: Vector2) -> Array:
	for d in DISTRICTS:
		if d[1].has_point(p):
			return d
	return DISTRICTS[4]

## Roads: [points, width, name, has_lamps]
static func roads() -> Array:
	var ring := PackedVector2Array()
	for i in 41:
		ring.append(Vector2(2800, 640) + Vector2.from_angle(PI / 2 + TAU * i / 40) * 610)
	# $PATH splits into a roundabout under the clock tower
	var east := PackedVector2Array([Vector2(2800, 1240), Vector2(2800, 1690)])
	var west := PackedVector2Array([Vector2(2800, 1690)])
	for i in range(1, 12):
		east.append(Vector2(2800, 1900) + Vector2.from_angle(-PI / 2 + PI * i / 12) * 210)
		west.append(Vector2(2800, 1900) + Vector2.from_angle(-PI / 2 - PI * i / 12) * 210)
	east.append_array(PackedVector2Array([Vector2(2800, 2110), Vector2(2800, 3330)]))
	west.append(Vector2(2800, 2110))
	return [
		[east, 130.0, "$PATH", true],
		[PackedVector2Array([Vector2(190, 2420), Vector2(5410, 2420)]), 160.0, "SYSTEM BUS", true],
		[PackedVector2Array([Vector2(2190, 2420), Vector2(2190, 3330), Vector2(5410, 3330)]), 96.0, "BUS B", true],
		[ring, 110.0, "RING ROAD", true],
		[PackedVector2Array([Vector2(230, 1495), Vector2(2140, 1495)]), 110.0, "mkdir lane", true],
		[PackedVector2Array([Vector2(835, 1430), Vector2(835, 2340)]), 84.0, "rm st", true],
		[PackedVector2Array([Vector2(2090, 1120), Vector2(2090, 2340)]), 74.0, "bin st", true],
		[PackedVector2Array([Vector2(3535, 1120), Vector2(3535, 2340)]), 90.0, "sbin st", true],
		[PackedVector2Array([Vector2(3890, 1700), Vector2(4840, 1700)]), 120.0, "journal walk", true],
		[PackedVector2Array([Vector2(230, 2820), Vector2(5400, 2820)]), 104.0, "stack st", true],
		[PackedVector2Array([Vector2(230, 1120), Vector2(2400, 1120)]), 80.0, "home row", true],
		[PackedVector2Array([Vector2(3200, 1120), Vector2(5400, 1120)]), 80.0, "mount rd", true],
		[PackedVector2Array([Vector2(230, 400), Vector2(2220, 400)]), 70.0, "", true],
		[PackedVector2Array([Vector2(230, 730), Vector2(2190, 730)]), 70.0, "tilde ave", true],
		[PackedVector2Array([Vector2(3390, 540), Vector2(4600, 540)]), 90.0, "udev way", true],
		[PackedVector2Array([Vector2(1400, 2890), Vector2(1370, 3260), Vector2(1400, 3700), Vector2(1330, 4230)]), 80.0, "malloc", false],
		[west, 130.0, "", true],
		[PackedVector2Array([Vector2(230, 3210), Vector2(1370, 3230), Vector2(2190, 3230)]), 80.0, "free()", false],
	]

static func b(x: float, y: float, w: float, h: float, z: float, c: Color, s := "rect", nm := "", extra := {}) -> Dictionary:
	var d := {"x": x + w / 2, "y": y + h / 2, "w": w, "h": h, "z": z, "c": c, "s": s, "name": nm}
	d.merge(extra, true)
	return d

static func r(cx: float, cy: float, w: float, h: float, rot: float, z: float, c: Color, s := "rect", nm := "") -> Dictionary:
	return {"x": cx, "y": cy, "w": w, "h": h, "z": z, "c": c, "s": s, "name": nm, "rot": rot}

static func buildings() -> Array:
	var a := []
	# --- kernel: tower and two broken ring walls
	a.append(b(2590, 430, 420, 420, 300, ICE, "round", "KERNEL", {"n": 16}))
	# (inner radius, outer radius, from, to) with 0 = south; inner gap faces south, outer gaps sit on the diagonals
	for seg in [[330, 372, .3, 2.2], [330, 372, 2.24, 4.04], [330, 372, 4.08, 5.98], [470, 506, -.55, .55], [470, 506, 1.05, 3.12], [470, 506, 3.16, 5.23]]:
		var a0: float = seg[2] + PI / 2
		var a1: float = seg[3] + PI / 2
		var n := maxi(5, int((a1 - a0) * 6))
		for i in n:
			var t0 := a0 + (a1 - a0) * i / n
			var t1 := a0 + (a1 - a0) * (i + 1) / n
			var mid: Vector2 = Vector2(2800, 640) + Vector2.from_angle((t0 + t1) / 2) * (seg[0] + seg[1]) / 2
			var p := PackedVector2Array()
			for q in [[seg[0], t0], [seg[1], t0], [seg[1], t1], [seg[0], t1]]:
				p.append(Vector2(2800, 640) + Vector2.from_angle(q[1]) * q[0] - mid)
			a.append({"x": mid.x, "y": mid.y, "w": 60.0, "h": 60.0, "z": 52.0 if seg[0] == 330 else 36.0, "c": Color("7fa6d8"), "s": "poly", "poly": p, "plain": true, "name": ""})
	# --- userland plaza
	a.append(b(2140, 1290, 420, 240, 170, ICE, "cut", "INIT HALL"))
	a.append(b(2140, 1640, 200, 260, 140, CYAN, "L", "LIBC"))
	a.append(b(2140, 1990, 200, 290, 120, BLUE, "rect", "TTY3"))
	a.append(b(3040, 1290, 420, 240, 150, GREEN, "cut", "APT"))
	a.append(b(3270, 1640, 200, 270, 250, Color("f2f6ff"), "cut", "STEWARD"))
	a.append(b(3270, 2000, 200, 280, 140, GOLD, "J", "TOKENIZER"))
	a.append(b(2710, 1810, 180, 180, 190, GOLD, "round", "", {"n": 12}))
	# --- /tmp, north of the bus
	a.append(b(280, 1200, 300, 215, 80, ROSE, "L"))
	a.append(b(640, 1185, 240, 230, 128, MAG, "rect", "SOCKET"))
	a.append(b(960, 1200, 330, 205, 70, ROSE, "wedge"))
	a.append(b(1370, 1195, 260, 220, 135, VIOLET, "cut", ".cache"))
	a.append(b(1700, 1200, 310, 210, 90, ROSE, "J"))
	a.append(b(250, 1560, 110, 540, 105, VIOLET))
	a.append(b(360, 1545, 170, 34, 44, ROSE, "rect", "", {"plain": true}))
	a.append(b(530, 1565, 250, 225, 100, ROSE, "rect", "PAWN"))
	a.append(b(530, 1885, 250, 205, 84, MAG, "L"))
	a.append(b(250, 2105, 530, 210, 92, ROSE, "rect", "TMPFS FLATS"))
	a.append(b(890, 1565, 290, 215, 112, ROSE, "J"))
	a.append(b(890, 1875, 340, 235, 74, ORANGE, "cut", "THE CORE DUMP"))
	a.append(b(1255, 1565, 220, 225, 160, MAG, "rect", "PID HOTEL"))
	a.append(b(1310, 1880, 240, 190, 96, ROSE, "wedge"))
	a.append(b(1560, 1565, 200, 240, 92, VIOLET, "L"))
	a.append(b(1630, 1900, 170, 190, 80, ROSE, "rect", "NOODLES"))
	a.append(b(1840, 1565, 200, 240, 118, ROSE))
	a.append(b(1870, 1890, 180, 330, 125, MAG, "L", "FORK & CO"))
	# --- /tmp, south of the bus
	a.append(b(280, 2520, 360, 235, 86, ROSE, "U"))
	a.append(b(720, 2515, 260, 240, 116, VIOLET, "cut"))
	a.append(b(1060, 2520, 300, 230, 78, ROSE, "wedge", "PIPES"))
	a.append(b(1440, 2515, 240, 240, 145, GREEN, "rect", "VI"))
	a.append(b(1760, 2520, 290, 235, 95, MAG, "J"))
	a.append(b(2270, 2520, 190, 240, 110, CYAN, "rect", "GREP"))
	a.append(b(2510, 2520, 170, 240, 90, CYAN, "L"))
	# --- /var
	a.append(b(3610, 1240, 270, 270, 160, TEAL, "cut", "CACHE"))
	a.append(b(4000, 1240, 700, 350, 190, GREEN, "U", "/var/log"))
	a.append(b(4840, 1240, 330, 300, 170, GREEN, "rect", "/var/spool"))
	a.append(b(3610, 1620, 250, 270, 140, TEAL, "rect"))
	a.append(b(4880, 1660, 290, 270, 150, GREEN, "J", "/var/mail"))
	a.append(b(3610, 2010, 300, 260, 112, GREEN, "L"))
	a.append(b(4020, 1900, 260, 350, 180, TEAL, "cut", "LEDGER"))
	a.append(b(4400, 1900, 290, 350, 130, GREEN, "rect", "CRONTAB PRESS"))
	a.append(b(4820, 2050, 340, 220, 160, TEAL, "wedge"))
	a.append(b(5240, 1240, 150, 480, 90, GREEN))
	a.append(b(5240, 1840, 150, 430, 110, TEAL))
	a.append(b(2930, 2520, 240, 240, 130, CYAN, "rect", "MAN PAGES"))
	a.append(b(3260, 2520, 240, 230, 105, TEAL, "cut"))
	a.append(b(3600, 2515, 330, 240, 140, VIOLET, "rect", "SWAP HOTEL"))
	a.append(b(4020, 2515, 290, 240, 165, TEAL, "J"))
	a.append(b(4400, 2520, 250, 230, 115, GREEN, "cut", "LIBSSL"))
	a.append(b(4740, 2520, 420, 230, 95, TEAL, "wedge"))
	# --- /home
	var i := 0
	for row in [[190, [280, 520, 760, 1010, 1260, 1510, 1770]], [500, [280, 520, 760, 1010]], [850, [280, 520, 760, 1010, 1260, 1510, 1770]]]:
		for x in row[1]:
			i += 1
			a.append(b(x + (i * 13) % 20, row[0] + (i * 7) % 14, 142 + (i * 31) % 34, 116 + (i * 17) % 26, 44 + (i * 11) % 24, [WARM, GOLD, ROSE, CYAN][i % 4], ["L", "rect", "J", "cut", "wedge"][i % 5]))
	# --- /dev and /opt
	a.append(b(3580, 200, 360, 260, 130, ROSE, "cut", "/dev/random"))
	a.append(b(4040, 190, 260, 260, 175, VIOLET, "rect", "/opt"))
	a.append(b(4390, 180, 190, 270, 140, MAG, "L"))
	a.append(b(3580, 630, 230, 420, 160, MAG, "J", "/dev/tty"))
	a.append(b(3900, 630, 200, 180, 100, VIOLET, "cut"))
	a.append(b(3880, 890, 210, 160, 80, MAG))
	a.append(b(4440, 900, 160, 160, 88, VIOLET, "rect", "EJECT"))
	a.append(b(5210, 900, 170, 170, 112, MAG))
	a.append(b(5230, 130, 160, 200, 120, VIOLET))
	# --- the ports
	a.append(b(2260, 2960, 380, 270, 74, TEAL, "rect", "22 SSH"))
	a.append(b(2990, 2950, 330, 280, 86, BLUE, "rect", "CONTAINER YARD"))
	a.append(b(3420, 2960, 290, 260, 66, ORANGE, "wedge"))
	a.append(b(3820, 2970, 360, 260, 84, ORANGE, "rect", "80 HTTP"))
	a.append(b(4280, 2960, 300, 270, 72, TEAL, "L"))
	a.append(b(4680, 2970, 420, 250, 94, GREEN, "cut", "443 HTTPS"))
	a.append(b(5180, 2960, 200, 250, 70, ORANGE))
	a.append(b(5190, 3480, 120, 120, 200, GOLD, "round", "", {"n": 10}))
	var pal := [ORANGE, TEAL, BLUE, ROSE, GOLD, VIOLET]
	for c in [[2320, 3470, 2], [2430, 3470, 1], [2320, 3540, 1], [2860, 3500, 3], [2970, 3500, 2], [2860, 3570, 1], [3230, 3560, 2], [3340, 3560, 1], [3760, 3480, 2], [3870, 3480, 3], [3760, 3550, 1], [4080, 3560, 2], [4190, 3500, 1], [4700, 3480, 3], [4810, 3480, 1], [4700, 3550, 2], [4980, 3560, 1]]:
		i += 1
		a.append(b(c[0], c[1], 98, 44, 30.0 * c[2], pal[i % 6], "rect", "", {"plain": true}))
	# --- the heap: nothing lines up, because nothing was allocated in order
	for h in [[420, 3030, 260, 150, -.12, 80, "rect"], [800, 3060, 220, 160, .2, 110, "L"], [1150, 3040, 260, 140, -.06, 70, "wedge"], [1660, 3040, 200, 190, .35, 125, "cut"], [1960, 3030, 160, 210, -.15, 90, "rect"],
		[370, 3400, 210, 210, .3, 100, "cut"], [720, 3410, 270, 130, -.25, 76, "rect"], [1640, 3430, 240, 180, .12, 105, "J"], [1960, 3440, 160, 240, -.2, 84, "rect"],
		[440, 3700, 290, 140, .1, 66, "rect"], [860, 3780, 190, 190, .5, 130, "rect"], [1640, 3790, 290, 160, -.2, 88, "L"], [1990, 3820, 180, 180, .2, 100, "cut"],
		[800, 4100, 240, 130, -.1, 72, "wedge"], [1130, 4080, 200, 150, .15, 95, "rect"], [1580, 4130, 220, 140, .3, 80, "rect"], [1930, 4150, 240, 140, -.1, 70, "wedge"]]:
		i += 1
		a.append(r(h[0], h[1], h[2], h[3], h[4], h[5], [VIOLET, ACID, VIOLET, TEAL][i % 4], h[6]))
	a.append(b(930, 3340, 330, 290, 130, ACID, "cut", "GARBAGE COLLECTION"))
	# --- lost+found, at the edge of the disk
	a.append({"x": 330.0, "y": 4100.0, "w": 210.0, "h": 210.0, "z": 96.0, "c": GOLD, "s": "round", "n": 5, "rot": -PI / 14 - PI / 2, "name": "lost+found"})
	a.append(b(180, 3880, 390, 22, 40, Color("6b6480"), "rect", "", {"plain": true}))
	# the east side has a gate in it (see Data: fence1, fence2)
	a.append(b(570, 3880, 22, 110, 40, Color("6b6480"), "rect", "", {"plain": true}))
	a.append(b(570, 4090, 22, 230, 40, Color("6b6480"), "rect", "", {"plain": true}))
	return a

## Solid areas with nothing standing on them.
static func voids() -> Array:
	return [
		Rect2(2230, 3725, 370, 700), Rect2(2760, 3725, 740, 700), Rect2(3660, 3725, 740, 700), Rect2(4560, 3725, 860, 700),
		Rect2(2600, 4130, 160, 300), Rect2(3500, 4130, 160, 300), Rect2(4400, 4130, 160, 300),
		Rect2(1310, 500, 520, 190),
	]

static func pits() -> Array:  # [centre, radius, kind]
	return [[Vector2(4270, 880), 92.0, "null"], [Vector2(4910, 600), 270.0, "disk"]]

const BUS := [
	["/tmp", Vector2(1000, 2318)], ["userland plaza", Vector2(2610, 2318)], ["/var", Vector2(4350, 2318)],
	["the ports", Vector2(3380, 3412)], ["the heap", Vector2(2110, 2960)],
]

## Bad sectors: [polygon centre, radius, stage they appear at]. The city is quietly dying.
const BAD := [
	[Vector2(4650, 1180), 70.0, 3], [Vector2(1960, 1440), 60.0, 4], [Vector2(3300, 3420), 80.0, 5], [Vector2(620, 3240), 90.0, 6],
	[Vector2(5050, 1980), 90.0, 6], [Vector2(2560, 1200), 80.0, 7], [Vector2(1100, 2230), 90.0, 9], [Vector2(3100, 2080), 100.0, 9],
	[Vector2(1550, 700), 120.0, 9], [Vector2(4300, 3420), 110.0, 9], [Vector2(3000, 2700), 100.0, 9], [Vector2(480, 2800), 100.0, 9],
]
