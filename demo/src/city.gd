class_name City
## The map of the server: one hand-laid city. Units are pixels at 1:1 zoom.

const BOUNDS := Rect2(200, 130, 5220, 4190)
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
	["/home", Rect2(200, 130, 1940, 1030), WARM, "quiet streets"],
	["/dev", Rect2(3460, 130, 1960, 1030), MAG, "device district"],
	["kernel", Rect2(2140, 130, 1320, 1120), ICE, "ring road"],
	["/tmp", Rect2(200, 1160, 1890, 1730), ROSE, "nothing here is permanent"],
	["userland plaza", Rect2(2090, 1190, 1430, 1700), CYAN, "where every $PATH leads"],
	["/var", Rect2(3520, 1160, 1900, 1730), GREEN, "things that change"],
	["the heap", Rect2(200, 2890, 1980, 1430), VIOLET, "allocated, never freed"],
	["the ports", Rect2(2180, 2890, 3240, 1430), ORANGE, "0 to 65535"],
]

static func district(p: Vector2) -> Array:
	# out past the edge it is still the district you came from
	p = p.clamp(BOUNDS.position, BOUNDS.end - Vector2.ONE)
	for d in DISTRICTS:
		if d[1].has_point(p):
			return d
	return DISTRICTS[4]

## Roads: [points, width, name, has_lamps]
static func roads() -> Array:
	# a horseshoe: the north side of the kernel is the edge of the map
	var ring := PackedVector2Array()
	for i in 33:
		ring.append(Vector2(2800, 640) + Vector2.from_angle(lerpf(-.17, PI + .405, i / 32.0)) * 610)
	# $PATH splits into a roundabout under the clock tower
	var east := PackedVector2Array([Vector2(2800, 1250), Vector2(2800, 1690)])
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
		[PackedVector2Array([Vector2(230, 1495), Vector2(2090, 1495)]), 110.0, "mkdir lane", true],
		[PackedVector2Array([Vector2(835, 1495), Vector2(835, 2420)]), 84.0, "rm st", true],
		[PackedVector2Array([Vector2(2090, 1120), Vector2(2090, 2420)]), 74.0, "bin st", true],
		[PackedVector2Array([Vector2(3535, 1120), Vector2(3535, 2420)]), 90.0, "sbin st", true],
		[PackedVector2Array([Vector2(3925, 1700), Vector2(4768, 1700)]), 120.0, "journal walk", true],
		[PackedVector2Array([Vector2(230, 2820), Vector2(5400, 2820)]), 104.0, "stack st", true],
		[PackedVector2Array([Vector2(230, 1120), Vector2(2424, 1120)]), 80.0, "home row", true],
		[PackedVector2Array([Vector2(3176, 1120), Vector2(5400, 1120)]), 80.0, "mount rd", true],
		[PackedVector2Array([Vector2(230, 400), Vector2(2239, 400)]), 70.0, "", true],
		[PackedVector2Array([Vector2(230, 730), Vector2(2197, 730)]), 70.0, "tilde ave", true],
		[PackedVector2Array([Vector2(3401, 537), Vector2(4600, 540)]), 90.0, "udev way", true],
		[PackedVector2Array([Vector2(1400, 2820), Vector2(1370, 3230), Vector2(1400, 3700), Vector2(1350, 4090)]), 80.0, "malloc", false],
		[west, 130.0, "", true],
		[PackedVector2Array([Vector2(230, 3210), Vector2(1370, 3230), Vector2(2190, 3230)]), 80.0, "free()", false],
		[PackedVector2Array([Vector2(3884, 1120), Vector2(3884, 1550), Vector2(3925, 1640), Vector2(3925, 2420)]), 38.0, "", false],
		[PackedVector2Array([Vector2(4768, 1120), Vector2(4768, 2420)]), 38.0, "", false],
	]

## What lies past the edge of the map: seen, never walked. Every street that leaves town carries on out here,
## under the motorway, and the motorway has a street of its own beneath it.
static func outer_roads() -> Array:
	var W := OUTER_W
	var E := OUTER_E
	var N := OUTER.position.y - 100
	var S := OUTER.end.y + 100
	var a := [[PackedVector2Array([Vector2(2070, S), Vector2(2070, 4423), Vector2(97, 4423), Vector2(97, 27), Vector2(5523, 27), Vector2(5523, 3560), Vector2(E, 3560)]), 84.0, "", true]]
	for y in OUT_W:
		a.append([PackedVector2Array([Vector2(97, y), Vector2(W, y)]), 70.0, "", true])
	for y in OUT_E:
		a.append([PackedVector2Array([Vector2(5523, y), Vector2(E, y)]), 70.0, "", true])
	for x in OUT_N:
		a.append([PackedVector2Array([Vector2(x, 27), Vector2(x, N)]), 70.0, "", true])
	for x in OUT_S:
		a.append([PackedVector2Array([Vector2(x, 4423), Vector2(x, S)]), 70.0, "", true])
	a.append([PackedVector2Array([Vector2(-330, N), Vector2(-330, S)]), 80.0, "", true])
	a.append([PackedVector2Array([Vector2(5960, N), Vector2(5960, 3560)]), 80.0, "", true])
	a.append([PackedVector2Array([Vector2(W, -380), Vector2(E, -380)]), 80.0, "", true])
	a.append([PackedVector2Array([Vector2(W, 4800), Vector2(2070, 4800)]), 80.0, "", true])
	return a

const OUTER := Rect2(-780, -820, 7180, 6260)   # how far the buildings go on
const OUT_W := [27, 1950, 3620, 4020, 4423]     # streets of their own, besides the ones from the city
const OUT_E := [27, 540, 1740]
const OUT_N := [620, 1290, 1990, 2800, 3560, 4300, 4980]
const OUT_S := [480, 1180]

const OUTER_W := -920.0
const OUTER_E := 6540.0

## Every street there is. The ones that leave town come first, at their full length.
static func all_roads() -> Array:
	var a := roads()
	for rd in a:
		for p in PORTALS:
			for e in [0, rd[0].size() - 1]:
				var q: Vector2 = rd[0][e]
				if absf(q.y - p[4]) < 2 and (q.x < 240 if p[0] == "w" else q.x > 5390):
					rd[0][e] = Vector2(OUTER_W if p[0] == "w" else OUTER_E, q.y)
	return a + outer_roads()

## The blocks between those streets, as [x0, y0, x1, y1].
static func outer_blocks() -> Array:
	var out := []
	var gap := func(w: float) -> float: return w / 2 + Pave.KERB + 3
	# columns west and east
	for side in ["w", "e"]:
		var cuts := []
		for p in PORTALS:
			if p[0] == side:
				cuts.append([p[4], gap.call(p[5])])
		for y in (OUT_W if side == "w" else OUT_E):
			cuts.append([y, gap.call(84.0 if y in [27, 4423] else 70.0)])
		if side == "e":
			cuts.append([3560, gap.call(84.0)])
		cuts.sort_custom(func(p, q): return p[0] < q[0])
		var cols := [[-330 + 56, 97 - 58], [OUTER.position.x, -330 - 56]] if side == "w" else [[5523 + 58, 5960 - 56], [5960 + 56, OUTER.end.x]]
		for i in cuts.size() - 1:
			for c in cols:
				out.append([c[0], cuts[i][0] + cuts[i][1], c[1], cuts[i + 1][0] - cuts[i + 1][1]])
	# rows north and south
	for side in ["n", "s"]:
		var cuts := [[-330, 56.0]]
		for x in (OUT_N if side == "n" else OUT_S):
			cuts.append([x, gap.call(70.0)])
		if side == "n":
			cuts.append([5960, 56.0])
		var edges := [OUTER.position.x]
		for c in cuts:
			edges.append_array([c[0] - c[1], c[0] + c[1]])
		edges.append(OUTER.end.x if side == "n" else 2070.0 - 58)
		var lines := [[-380 + 56, 27 - 58], [OUTER.position.y, -380 - 56]] if side == "n" else [[4423 + 58, 4800 - 56], [4800 + 56, OUTER.end.y]]
		for i in range(0, edges.size(), 2):
			for l in lines:
				out.append([edges[i], l[0], edges[i + 1], l[1]])
	return out

## Nameless buildings, wall to wall like the ones in town. Nobody goes there, so they have no doors.
static func outer_buildings() -> Array:
	var a := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1970
	for k in outer_blocks():
		var r := Rect2(k[0], k[1], k[2] - k[0], k[3] - k[1])
		var wide := r.size.x >= r.size.y
		var long := maxf(r.size.x, r.size.y)
		var deep := minf(r.size.x, r.size.y)
		var many := maxi(1, int(round(long / 215)))
		var alley := -1 if many < 4 else rng.randi_range(1, many - 2)
		var w := (long - (62.0 if alley > 0 else 0.0)) / many
		var pal: Array = PALS[district(r.get_center())[0]]
		var x := 0.0
		var share := rng.randf_range(-.18, .18)
		for i in many:
			# every other wall is off the regular beat, and the fronts don't line up
			var l := w * (1 + (share if i % 2 == 0 else -share)) if i < many - (many % 2) else w
			var s0 := rng.randi_range(0, 3) * 6.0
			var s1 := rng.randi_range(0, 3) * 6.0
			var z := rng.randf_range(54, 122) if rng.randf() < .85 else rng.randf_range(130, 180)
			var q := Rect2(r.position.x + x, r.position.y + s0, l, deep - s0 - s1) if wide else Rect2(r.position.x + s0, r.position.y + x, deep - s0 - s1, l)
			a.append(b(q.position.x, q.position.y, q.size.x, q.size.y, z, pal[rng.randi() % pal.size()], "rect" if minf(q.size.x, q.size.y) < 150 or rng.randf() < .75 else ["cut", "L", "J"][rng.randi() % 3]))
			x += l
			if i == alley:
				x += 62
	return a

const PALS := {
	"/home": [WARM, GOLD, ROSE, CYAN], "/dev": [MAG, VIOLET, ROSE], "kernel": [Color("7fa6d8"), CYAN, ICE], "/tmp": [ROSE, VIOLET, MAG, ORANGE],
	"userland plaza": [CYAN, TEAL], "/var": [GREEN, TEAL, CYAN], "the heap": [ACID, VIOLET, TEAL], "the ports": [ORANGE, TEAL, BLUE],
}

static func b(x: float, y: float, w: float, h: float, z: float, c: Color, s := "rect", nm := "", extra := {}) -> Dictionary:
	var d := {"x": x + w / 2, "y": y + h / 2, "w": w, "h": h, "z": z, "c": c, "s": s, "name": nm}
	d.merge(extra, true)
	return d

static func r(cx: float, cy: float, w: float, h: float, rot: float, z: float, c: Color, s := "rect", nm := "") -> Dictionary:
	return {"x": cx, "y": cy, "w": w, "h": h, "z": z, "c": c, "s": s, "name": nm, "rot": rot}

static var alleys: Array = []   # gaps between buildings, filled in by strip()

## A row of buildings that share their side walls, from x eastwards between y0 (back) and y1 (front).
## Each is [width, height, colour, name, setback north, setback south]. [-width] is an alley.
static func strip(a: Array, x: float, y0: float, y1: float, row: Array) -> void:
	for q in row:
		var w: float = absf(q[0])
		if q[0] < 0:
			alleys.append(Rect2(x, y0, w, y1 - y0))
		elif q.size() > 3 and q[3] != "":
			var n: float = q[4] if q.size() > 4 else 0.0
			var s: float = q[5] if q.size() > 5 else 0.0
			a.append(b(x, y0 + n, w, y1 - y0 - n - s, q[1], q[2], "rect", q[3]))
		else:
			# the fronts of the nameless ones don't quite line up
			var k := int(x) / 7
			var deep := minf(1.0, (y1 - y0) / 220.0)
			var n: float = q[4] if q.size() > 4 else (k * 5 % 4) * 7.0 * deep
			var s := (k * 3 % 5) * 4.0 * deep
			var sl := (14.0 if k % 3 == 0 else 0.0) * deep
			a.append(_mass([Vector2(x, y0 + n + sl), Vector2(x + w, y0 + n), Vector2(x + w, y1 - s), Vector2(x, y1 - s)], q[1], q[2]))
		x += w

static func buildings() -> Array:
	alleys = [Rect2(350, 893, 1590, 72), Rect2(890, 1795, 1150, 85), Rect2(3593, 1935, 322, 70), Rect2(3882, 800, 228, 78), Rect2(5170, 1660, 70, 610)]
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
	# From here on buildings stand wall to wall in blocks. A negative width leaves an alley.
	# --- userland plaza
	a.append(b(2140, 1290, 420, 240, 170, ICE, "rect", "INIT HALL"))
	a.append(b(2560, 1305, 140, 190, 110, CYAN))
	a.append(b(2140, 1640, 200, 240, 140, CYAN, "L", "LIBC"))
	a.append(b(2140, 1880, 180, 110, 96, TEAL))
	a.append(b(2140, 1990, 200, 290, 120, BLUE, "rect", "TTY3"))
	a.append(b(2900, 1305, 140, 180, 100, TEAL))
	a.append(b(3040, 1290, 430, 240, 150, GREEN, "rect", "APT"))
	a.append(b(3270, 1640, 200, 270, 250, Color("f2f6ff"), "rect", "STEWARD"))
	a.append(b(3300, 1910, 170, 90, 90, CYAN))
	a.append(b(3270, 2000, 200, 280, 140, GOLD, "J", "TOKENIZER"))
	a.append(b(2710, 1810, 180, 180, 190, GOLD, "round", "", {"n": 12}))
	# --- /tmp, north of the bus
	strip(a, 200, 1190, 1415, [[250, 80, ROSE], [190, 104, VIOLET], [240, 128, MAG, "SOCKET"], [-72], [170, 70, ROSE], [180, 96, ORANGE], [260, 135, VIOLET, ".cache"], [-70], [200, 90, ROSE], [205, 118, MAG]])
	a.append(b(200, 1545, 160, 560, 105, VIOLET))
	a.append(b(360, 1545, 170, 34, 44, ROSE, "rect", "", {"plain": true}))
	a.append(b(530, 1565, 250, 225, 100, ROSE, "rect", "PAWN"))
	a.append(b(530, 1885, 250, 220, 84, MAG))
	a.append(b(200, 2105, 580, 210, 92, ROSE, "rect", "TMPFS FLATS"))
	strip(a, 890, 1562, 1795, [[170, 112, ROSE], [130, 84, VIOLET], [-70], [220, 160, MAG, "PID HOTEL"], [150, 92, VIOLET], [130, 120, ROSE], [-70], [210, 118, ROSE]])
	strip(a, 890, 1880, 2110, [[340, 74, ORANGE, "THE CORE DUMP"], [-75], [130, 96, ROSE], [195, 118, MAG], [170, 80, ROSE, "NOODLES", 0, 20], [-70]])
	a.append(b(1870, 1880, 170, 340, 125, MAG, "L", "FORK & CO"))
	# --- south of the bus
	strip(a, 200, 2515, 2755, [[230, 86, ROSE], [210, 108, MAG], [-74], [255, 116, VIOLET], [311, 78, ROSE, "PIPES"], [-75], [85, 104, ROSE], [240, 145, GREEN, "VI"], [170, 95, MAG], [-70], [160, 120, VIOLET]])
	strip(a, 2255, 2515, 2755, [[215, 110, CYAN, "GREP"], [-70], [160, 90, TEAL, "", 110, 0]])
	strip(a, 2885, 2515, 2755, [[245, 130, CYAN, "MAN PAGES"], [160, 105, TEAL], [-72], [208, 88, BLUE], [370, 140, VIOLET, "SWAP HOTEL"], [-72], [190, 165, TEAL], [198, 96, CYAN], [250, 115, GREEN, "LIBSSL"], [-72], [220, 95, TEAL], [220, 124, GREEN], [252, 84, GREEN]])
	# --- /var
	strip(a, 3593, 1240, 1510, [[287, 160, TEAL, "CACHE"], [-66], [54, 120, GREEN]])
	a.append(b(4000, 1240, 700, 350, 190, GREEN, "U", "/var/log"))
	strip(a, 4700, 1240, 1540, [[70, 130, TEAL], [-70], [330, 170, GREEN, "/var/spool"], [70, 110, TEAL]])
	a.append(b(3593, 1620, 290, 160, 140, TEAL))
	a.append(b(3593, 1780, 270, 155, 104, CYAN))
	a.append(b(3593, 2005, 322, 265, 112, GREEN))
	strip(a, 3990, 1790, 2250, [[290, 180, TEAL, "LEDGER"], [-72], [338, 130, GREEN, "CRONTAB PRESS"], [70, 100, TEAL]])
	a.append(b(4880, 1660, 290, 270, 150, GREEN, "J", "/var/mail"))
	strip(a, 4830, 2005, 2270, [[170, 160, TEAL], [170, 120, GREEN]])
	a.append(b(5240, 1240, 180, 480, 90, GREEN))
	a.append(b(5240, 1720, 180, 550, 104, TEAL))
	# --- /home: a terrace, and further south two terraces back to back with an alley between them
	strip(a, 200, 455, 642, [[170, 52, WARM], [150, 64, GOLD], [145, 48, ROSE], [-72], [160, 60, CYAN], [165, 46, WARM], [158, 66, GOLD]])
	a.append(b(1950, 455, 170, 187, 58, CYAN))
	a.append(b(200, 800, 150, 245, 56, GOLD))
	strip(a, 350, 800, 893, [[140, 48, WARM], [150, 62, ROSE], [-70], [160, 52, CYAN], [170, 66, GOLD], [150, 46, WARM], [140, 58, ROSE], [-72], [160, 64, WARM], [170, 50, CYAN], [138, 60, GOLD]])
	strip(a, 350, 965, 1045, [[170, 58, CYAN], [140, 46, GOLD], [165, 62, WARM], [150, 50, ROSE], [-72], [150, 64, GOLD], [160, 48, WARM], [170, 56, CYAN], [150, 66, ROSE], [-72], [191, 52, WARM]])
	a.append(b(2015, 800, 115, 130, 60, ROSE))
	# --- /dev and /opt
	a.append(b(3580, 130, 360, 330, 130, ROSE, "cut", "/dev/random"))
	a.append(b(4040, 130, 260, 320, 175, VIOLET, "rect", "/opt"))
	a.append(b(4390, 130, 190, 320, 140, MAG))
	a.append(b(3495, 700, 85, 350, 96, VIOLET))
	a.append(b(3580, 630, 230, 420, 160, MAG, "J", "/dev/tty"))
	a.append(b(3882, 625, 228, 175, 100, VIOLET))
	a.append(b(3882, 878, 228, 172, 80, MAG))
	a.append(b(4180, 625, 170, 118, 84, MAG))
	a.append(b(4350, 625, 150, 128, 104, VIOLET))
	a.append(b(4440, 870, 160, 190, 88, VIOLET, "rect", "EJECT"))
	strip(a, 4600, 955, 1060, [[-76], [150, 70, MAG], [140, 86, VIOLET], [164, 64, ROSE]])
	a.append(b(5210, 900, 210, 170, 112, MAG))
	# --- the ports
	strip(a, 2255, 2950, 3230, [[385, 74, TEAL, "22 SSH"], [72, 96, ORANGE]])
	strip(a, 2885, 2950, 3230, [[105, 70, TEAL], [330, 86, BLUE, "CONTAINER YARD"], [-72], [208, 66, ORANGE], [220, 92, TEAL], [360, 84, ORANGE, "80 HTTP"], [-72], [200, 72, TEAL], [228, 88, ORANGE], [420, 94, GREEN, "443 HTTPS"], [-72], [248, 70, ORANGE]])
	a.append(b(5190, 3480, 120, 120, 200, GOLD, "round", "", {"n": 10}))
	var pal := [ORANGE, TEAL, BLUE, ROSE, GOLD, VIOLET]
	var i := 11
	for c in [[2320, 3470, 2], [2430, 3470, 1], [2320, 3540, 1], [2860, 3500, 3], [2970, 3500, 2], [2860, 3570, 1], [3230, 3560, 2], [3340, 3560, 1], [3760, 3480, 2], [3870, 3480, 3], [3760, 3550, 1], [4080, 3560, 2], [4190, 3500, 1], [4700, 3480, 3], [4810, 3480, 1], [4700, 3550, 2], [4980, 3560, 1]]:
		i += 1
		a.append(b(c[0], c[1], 98, 44, 30.0 * c[2], pal[i % 6], "rect", "", {"plain": true}))
	# --- the heap: everything touches something, and nothing is square, because nothing was allocated in order
	for h in [
		[[610, 2900, 830, 2912, 850, 3148, 600, 3155], 110, VIOLET], [[830, 2912, 1060, 2896, 1068, 3130, 850, 3148], 76, ACID], [[1136, 2908, 1320, 2900, 1308, 3158, 1142, 3150], 90, TEAL],
		[[1462, 2900, 1660, 2912, 1650, 3160, 1444, 3150], 125, TEAL], [[1660, 2912, 1840, 2896, 1830, 3165, 1650, 3160], 84, VIOLET], [[1912, 2900, 2030, 2900, 2050, 3020, 2118, 3030, 2112, 3165, 1902, 3160], 96, ACID],
		[[560, 3292, 700, 3282, 700, 3452, 540, 3460], 76, ACID], [[700, 3282, 852, 3290, 846, 3440, 700, 3452], 104, VIOLET],
		[[670, 3640, 890, 3660, 890, 3830, 640, 3818], 130, VIOLET], [[890, 3705, 1100, 3712, 1108, 3818, 890, 3830], 72, TEAL], [[1100, 3712, 1306, 3700, 1290, 3880, 1108, 3818], 98, ACID],
		[[694, 3908, 960, 3926, 950, 3996, 684, 3986], 60, TEAL], [[960, 3926, 1214, 3912, 1226, 4060, 950, 4066], 88, VIOLET],
		[[1450, 3292, 1660, 3282, 1650, 3560, 1476, 3548], 105, VIOLET], [[1660, 3282, 1850, 3294, 1846, 3500, 1650, 3560], 70, ACID], [[1922, 3292, 2118, 3400, 2140, 3572, 1930, 3582], 84, TEAL],
		[[1484, 3684, 1720, 3692, 1710, 3862, 1482, 3850], 88, ACID], [[1720, 3692, 1900, 3702, 1888, 3880, 1710, 3862], 112, VIOLET], [[1970, 3682, 2160, 3692, 2150, 3884, 1958, 3872], 100, TEAL]]:
		var p := []
		for k in range(0, h[0].size(), 2):
			p.append(Vector2(h[0][k], h[0][k + 1]))
		a.append(_mass(p, h[1], h[2]))
	a.append(b(930, 3340, 330, 290, 130, ACID, "cut", "GARBAGE COLLECTION"))
	# --- lost+found, at the edge of the disk
	a.append({"x": 330.0, "y": 4100.0, "w": 210.0, "h": 210.0, "z": 96.0, "c": GOLD, "s": "round", "n": 5, "rot": -PI / 14 - PI / 2, "name": "lost+found"})
	a.append(b(200, 3880, 370, 22, 40, Color("6b6480"), "rect", "", {"plain": true}))
	# the east side has a gate in it (see Data: fence1, fence2)
	a.append(b(570, 3880, 22, 110, 40, Color("6b6480"), "rect", "", {"plain": true}))
	a.append(b(570, 4090, 22, 230, 40, Color("6b6480"), "rect", "", {"plain": true}))
	a.append_array(edge())
	# the barriers reach from wall to wall and no further
	for q in a:
		if q.has("bar"):
			var y0: float = q.y - q.h / 2
			var y1: float = q.y + q.h / 2
			for o in a:
				if not o.has("bar") and absf(o.x - q.x) < (o.w + q.w) / 2:
					if o.y < q.bar:
						y0 = maxf(y0, o.y + o.h / 2 + 2)
					else:
						y1 = minf(y1, o.y - o.h / 2 - 2)
			q.y = (y0 + y1) / 2
			q.h = y1 - y0
	return a

## A building with its back flat against the edge of the map. The front may slant: depth d0 at the start, d1 at the end.
static func back_to(side: String, from: float, to: float, d0: float, d1: float, z: float, c: Color, nm := "", ex := {}) -> Dictionary:
	var B := BOUNDS
	var p: Array
	match side:
		"n": p = [Vector2(from, B.position.y), Vector2(to, B.position.y), Vector2(to, B.position.y + d1), Vector2(from, B.position.y + d0)]
		"s": p = [Vector2(from, B.end.y - d0), Vector2(to, B.end.y - d1), Vector2(to, B.end.y), Vector2(from, B.end.y)]
		"w": p = [Vector2(B.position.x, from), Vector2(B.position.x + d0, from), Vector2(B.position.x + d1, to), Vector2(B.position.x, to)]
		"e": p = [Vector2(B.end.x - d0, from), Vector2(B.end.x, from), Vector2(B.end.x, to), Vector2(B.end.x - d1, to)]
	return _mass(p, z, c, nm, ex)

static func _mass(p: Array, z: float, c: Color, nm := "", ex := {}) -> Dictionary:
	var bb := Rect2(p[0], Vector2.ZERO)
	for q in p:
		bb = bb.expand(q)
	var at := bb.get_center()
	var d := {"x": at.x, "y": at.y, "w": bb.size.x, "h": bb.size.y, "z": z, "c": c, "s": "poly", "poly": PackedVector2Array(p.map(func(q): return q - at)), "name": nm}
	d.merge(ex, true)
	return d

## Where streets leave the city. Closed: a barrier, or a gatehouse where there is a name.
## This is the place to open if the hero is ever to walk out under the motorway: [side, from, to, depth, middle of the street, its width, name]
const PORTALS := [
	["w", 315, 512, 46, 400, 70, ""], ["w", 612, 862, 46, 730, 70, ""], ["w", 970, 1200, 46, 1120, 80, ""], ["w", 1415, 1545, 46, 1495, 110, ""],
	["w", 2315, 2520, 96, 2420, 160, "GATEWAY"], ["w", 2755, 2880, 50, 2820, 104, ""], ["w", 3150, 3275, 50, 3210, 80, ""],
	["e", 1070, 1240, 50, 1120, 80, ""], ["e", 2270, 2520, 96, 2420, 160, "EDGE ROUTER"], ["e", 2750, 2960, 50, 2820, 104, ""], ["e", 3210, 3400, 50, 3330, 96, ""],
]

## The rows that close the city off. Nobody walks round the outside, because there is no outside.
static func edge() -> Array:
	var a := []
	var plain := {"plain": true}
	for p in PORTALS:
		if p[6] != "":
			a.append(back_to(p[0], p[1], p[2], p[3], p[3], 76, CYAN, p[6]))
		else:
			# only a low barrier, so you can see the street go on under the motorway
			var x: float = BOUNDS.position.x + p[3] - 14 if p[0] == "w" else BOUNDS.end.x - p[3]
			a.append(b(x, p[1], 14, p[2] - p[1], 13, GOLD.darkened(.25), "rect", "", {"plain": true, "bar": p[4]}))
	# /home: one long terrace
	var x := 200.0
	var pal := [WARM, GOLD, ROSE, CYAN]
	var wide := [250, 190, 230, 170, 260, 200, 180, 240, 160, 150]
	for i in wide.size():
		var d := 168 + (i * 37) % 26
		a.append(back_to("n", x, x + wide[i], d, d if i % 3 else d - 34, 44 + (i * 11) % 26, pal[(i * 3) % 4]))
		x += wide[i]
	# either side of the kernel, up against its outer wall
	var k := Color("7fa6d8")
	a.append(_mass([Vector2(2230, 130), Vector2(2800, 130), Vector2(2800, 144), Vector2(2690, 152), Vector2(2600, 180), Vector2(2500, 238), Vector2(2405, 334), Vector2(2230, 334)], 62, k))
	a.append(_mass([Vector2(2800, 130), Vector2(3370, 130), Vector2(3370, 334), Vector2(3195, 334), Vector2(3100, 238), Vector2(3000, 180), Vector2(2910, 152), Vector2(2800, 144)], 62, k))
	# /dev
	a.append(back_to("n", 3370, 3580, 204, 250, 80, ROSE))
	a.append(back_to("n", 3940, 4040, 190, 190, 64, MAG))
	a.append(back_to("n", 4300, 4390, 90, 90, 58, VIOLET, "", plain))
	a.append(back_to("n", 4580, 4860, 150, 100, 84, VIOLET))
	a.append(back_to("n", 4860, 5130, 100, 100, 66, MAG))
	a.append(back_to("n", 5130, 5420, 100, 150, 90, VIOLET))
	a.append(back_to("e", 280, 560, 130, 112, 72, MAG))
	a.append(back_to("e", 560, 900, 112, 130, 96, VIOLET))
	# the ports
	a.append(back_to("e", 3400, 3725, 74, 74, 70, GOLD, "", plain))
	# the heap: straight at the back, any old how at the front
	a.append(back_to("w", 2880, 3150, 340, 300, 80, VIOLET))
	a.append(back_to("w", 3275, 3560, 230, 290, 100, ACID))
	a.append(back_to("w", 3560, 3880, 350, 390, 66, TEAL))
	a.append(back_to("w", 3902, 4320, 28, 28, 40, Color("6b6480"), "", plain))
	a.append(back_to("s", 228, 592, 46, 46, 44, Color("6b6480"), "", plain))
	var from := 592.0
	for q in [[300, 200, 250, 72, ACID], [260, 170, 150, 95, VIOLET], [300, 150, 165, 64, TEAL], [330, 240, 190, 84, VIOLET], [448, 160, 230, 70, ACID]]:
		a.append(back_to("s", from, from + q[0], q[1], q[2], q[3], q[4]))
		from += q[0]
	return a

const PIER_END := 4230.0

## The working side of each pier, where the cranes run. Fenced off.
static func aprons() -> Array:
	return [Rect2(2765, 3725, 85, PIER_END - 3725), Rect2(3665, 3725, 85, PIER_END - 3725), Rect2(4565, 3725, 85, PIER_END - 3725)]

## Solid areas with nothing standing on them.
static func voids() -> Array:
	return [
		Rect2(2230, 3725, 370, 700), Rect2(2850, 3725, 650, 700), Rect2(3750, 3725, 650, 700), Rect2(4650, 3725, 770, 700),
		Rect2(2600, PIER_END, 250, 200), Rect2(3500, PIER_END, 250, 200), Rect2(4400, PIER_END, 250, 200),
		Rect2(1310, 500, 520, 190),
	]

static func pits() -> Array:  # [centre, radius, kind]
	return [[Vector2(4270, 880), 92.0, "null"], [Vector2(4910, 600), 270.0, "disk"]]

const BUS := [
	["/home", Vector2(1100, 682)], ["/dev", Vector2(4340, 490)], ["/tmp", Vector2(700, 2350)], ["userland plaza", Vector2(2610, 2318)],
	["/var", Vector2(4350, 2318)], ["the ports", Vector2(3380, 3412)], ["the heap", Vector2(1345, 3420)],
]

## Bad sectors, holes in the paving with nothing under them: [centre, radius, stage they appear at].
## The ones from stage 0 have always been there, everybody walks round them. The rest are the city quietly
## dying, and they heal when it does. They lie in the open street and never stop anybody.
const BAD := [
	[Vector2(600, 1132), 40.0, 0], [Vector2(1010, 712), 34.0, 0], [Vector2(1340, 1512), 46.0, 0], [Vector2(2076, 1330), 32.0, 0],
	[Vector2(1700, 2440), 72.0, 0], [Vector2(2212, 2960), 40.0, 0], [Vector2(790, 2842), 44.0, 0], [Vector2(1376, 3580), 46.0, 0],
	[Vector2(1800, 3240), 38.0, 0], [Vector2(2480, 2060), 56.0, 0], [Vector2(3210, 1000), 56.0, 0], [Vector2(3518, 1960), 40.0, 0],
	[Vector2(3730, 556), 38.0, 0], [Vector2(5000, 1133), 40.0, 0], [Vector2(5080, 2410), 74.0, 0], [Vector2(2772, 2680), 46.0, 0],
	[Vector2(4080, 2842), 48.0, 0], [Vector2(2960, 3345), 56.0, 0], [Vector2(4560, 3400), 64.0, 0], [Vector2(3560, 3950), 50.0, 0],
	[Vector2(4600, 1130), 50.0, 3], [Vector2(2106, 1960), 34.0, 4], [Vector2(3720, 3340), 80.0, 5], [Vector2(620, 3225), 72.0, 6],
	[Vector2(4280, 1700), 70.0, 6], [Vector2(2990, 1200), 74.0, 7], [Vector2(1080, 2420), 90.0, 9], [Vector2(3080, 1960), 90.0, 9],
	[Vector2(1640, 738), 46.0, 9], [Vector2(5020, 3420), 90.0, 9], [Vector2(3240, 2820), 84.0, 9], [Vector2(420, 2815), 74.0, 9],
	[Vector2(3700, 2430), 90.0, 9], [Vector2(2820, 1450), 60.0, 9],
]

static func is_bad(b: Array) -> bool:
	return b[2] == 0 or (G.stage >= b[2] and G.stage < 13)
