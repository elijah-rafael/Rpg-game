class_name CityDef
## The hand-laid part of the city: coast, streets, open ground, named buildings. Only tools/bake.gd reads this;
## the game itself loads what the baker made of it (data/city.dat).

const PX := 5400.0
const PY := 4400.0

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
const RED := Color("ff5a4a")
const SKY := Color("8fc4ff")

static func P(a: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in range(0, a.size(), 2):
		p.append(Vector2(a[i], a[i + 1]))
	return p

## The mainland: a C, open to the east.
static func land() -> PackedVector2Array:
	return P([100, 100, 16000, 100, 16000, 1500, 15850, 2600, 16050, 3700, 15800, 4800, 15400, 5450, 14600, 5820, 13200, 5700, 12000, 5920, 11200, 5760, 10700, 5400, 10500, 4960,
		9700, 4800, 8800, 4950, 7900, 4780, 7000, 4900, 6200, 4800, 5900, 4840, 5700, 4980, 5700, 8280, 5900, 8420, 10500, 8420, 10760, 8220,
		11000, 7700, 11900, 7380, 13000, 7480, 14200, 7300, 15300, 7520, 15900, 8000, 16050, 9300, 15900, 10700, 16050, 12000, 15950, 13100, 100, 13100])

const ISLE := Vector2(8200, 6500)

## Things that stick out into the water: [x, y, w, h]
const PIERS := [[6480, 7680, 250, 760], [7680, 7680, 250, 760], [8960, 7680, 250, 760], [9900, 7980, 120, 460],
	[6500, 4780, 110, 480], [9000, 4850, 110, 420], [12500, 5700, 100, 480], [13700, 5650, 100, 420], [15900, 2050, 380, 100], [12350, 7060, 90, 380], [14800, 7100, 90, 400], [8145, 7180, 110, 200]]

static func isle() -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 24:
		p.append(ISLE + Vector2.from_angle(TAU * i / 24 + .1) * (770 + 26 * sin(i * 2.3)))
	return p

## id: [points, width, name painted on it]
static func roads() -> Dictionary:
	var loop := []
	for i in 25:
		var a := TAU * i / 24
		loop.append_array([8200 + cos(a) * 1750, 2500 + sin(a) * 1080])
	return {
		# under the motorways, on the sector lines
		"mod": [P([5400, 40, 5400, 4400]), 130.0, "MODULO AVENUE"],
		"mod2": [P([5400, 8800, 5400, 13160]), 130.0, "MODULO AVENUE"],
		"north": [P([10800, 40, 10800, 4400, 40, 4400]), 130.0, "NORTHBRIDGE"],
		"south": [P([10800, 13160, 10800, 8800, 40, 8800]), 130.0, "SOUTHBRIDGE"],
		# 4 USERLAND
		"path": [P([2100, 4400, 2100, 5250, 2700, 5950, 2700, 8800]), 140.0, "$PATH"],
		"shell": [P([40, 5500, 5560, 5500]), 110.0, "shell street"],
		"bus": [P([40, 7400, 5560, 7400]), 150.0, "SYSTEM BUS"],
		"stdin": [P([900, 8150, 5560, 8150]), 90.0, "stdin lane"],
		"pipe": [P([40, 6600, 5560, 6600]), 110.0, "pipe row"],
		"fork": [P([900, 4400, 900, 8800]), 90.0, "fork st"],
		"thread": [P([1800, 5500, 1800, 8150]), 80.0, "thread st"],
		"argv": [P([3300, 4400, 3300, 5000, 3700, 5450, 3700, 8150]), 100.0, "argv avenue"],
		"env": [P([4600, 4400, 4600, 8150, 4500, 8300, 4500, 8800]), 90.0, "env st"],
		"close": [P([40, 4950, 5560, 4950]), 70.0, "cron close"],
		# 1 THE CLOUD
		"elastic": [P([40, 2100, 5400, 2100]), 170.0, "ELASTIC AVENUE"],
		"uptime": [P([2600, 40, 2600, 2900, 2100, 3500, 2100, 4400]), 150.0, "uptime boulevard"],
		"saas": [P([900, 900, 3900, 900, 4500, 700, 5400, 700]), 110.0, "as-a-service street"],
		"region": [P([900, 40, 900, 4400]), 90.0, "region st"],
		"invoice": [P([40, 3300, 3400, 3300, 5400, 3500]), 110.0, "invoice row"],
		"tenant": [P([4100, 833, 4100, 3370, 4600, 3900, 4600, 4400]), 100.0, "tenant st"],
		"burst": [P([3300, 3300, 3300, 4400]), 80.0, "burst st"],
		# 2 LAKESIDE
		"branch": [P([5400, 700, 6600, 700, 7400, 1000, 8600, 950, 9600, 1100, 10800, 900]), 90.0, "branch road"],
		"shore": [P([5400, 3500, 6300, 3750, 7600, 3950, 8900, 3930, 9900, 3750, 10800, 3700]), 100.0, "lakeshore drive"],
		"loop": [P(loop), 64.0, "lake loop"],
		"lakew": [P([5400, 2100, 6450, 2450]), 80.0, ""],
		"lakee": [P([9950, 2500, 10800, 2400]), 80.0, ""],
		"laken": [P([8200, 970, 8200, 1420]), 70.0, ""],
		"lakes": [P([8200, 3580, 8200, 4400]), 80.0, ""],
		"twig": [P([6900, 3840, 6900, 4400]), 60.0, ""],
		"leaf": [P([9500, 3820, 9500, 4400]), 60.0, ""],
		# 3 ROOT HILLS
		"root": [P([10800, 900, 12000, 800, 13000, 1250, 14300, 1200, 15300, 1700]), 100.0, "root drive"],
		"admin": [P([10800, 2400, 12200, 2500, 13300, 2300, 14500, 2700, 15400, 2600]), 110.0, "admin crescent"],
		"keyring": [P([10800, 3700, 12000, 3900, 13300, 3700, 14600, 4000, 15300, 3900]), 90.0, "keyring road"],
		"sudo": [P([12060, 40, 12000, 800, 12200, 2500, 12000, 3900, 12100, 5100]), 90.0, "sudo hill"],
		"vault": [P([14300, 40, 14300, 1200, 14500, 2700, 14600, 4000, 14300, 5000]), 90.0, "vault lane"],
		"half": [P([13300, 2300, 13300, 3700, 13200, 5000]), 80.0, "chmod close"],
		"cliff": [P([15300, 1700, 15400, 2600, 15300, 3900]), 80.0, "cliff walk"],
		"strait": [P([10800, 4400, 11050, 4850, 12100, 5100, 13200, 5000, 14300, 5000, 15100, 4650, 15300, 3900]), 80.0, "strait view"],
		"steps1": [P([15300, 1700, 15860, 1700]), 70.0, ""],
		"steps2": [P([15400, 2600, 15740, 2600]), 70.0, ""],
		"steps3": [P([15300, 3900, 15880, 3900]), 70.0, ""],
		"steps4": [P([14300, 5000, 14400, 5690]), 80.0, "sea view"],
		"steps5": [P([13200, 5000, 13200, 5590]), 80.0, ""],
		"steps6": [P([12100, 5100, 12060, 5790]), 80.0, "low tide"],
		# 7 BUILD WORKS
		"assembly": [P([40, 9700, 6500, 9700, 7000, 9900, 10800, 9900]), 140.0, "assembly road"],
		"pipeline": [P([40, 11100, 5400, 11100, 8200, 11200, 10800, 11200]), 150.0, "THE PIPELINE"],
		"artifact": [P([40, 12400, 9000, 12400, 10800, 12500]), 110.0, "artifact street"],
		"stage1": [P([800, 8800, 800, 12400]), 90.0, "stage one"],
		"stage2": [P([2700, 8800, 2700, 11100, 2400, 11600, 2400, 12400]), 120.0, "stage two"],
		"stage3": [P([4500, 8800, 4500, 13160]), 100.0, "stage three"],
		"lintl": [P([800, 10400, 2700, 10400]), 70.0, "lint lane"],
		"cast": [P([3600, 9700, 3600, 12400]), 80.0, "cast street"],
		# 8 THE DOCKS
		"p22": [P([6400, 8800, 6400, 13160]), 90.0, "port 22 st"],
		"p80": [P([8200, 8800, 8200, 12400]), 110.0, "port 80 st"],
		"p443": [P([9700, 8800, 9700, 13160]), 90.0, "port 443 st"],
		"bind": [P([7300, 9900, 7300, 11170]), 70.0, "bind st"],
		# 9 /tmp
		"null": [P([10800, 9900, 11700, 9800, 12500, 10200, 13500, 10100, 14600, 10500, 15650, 10300]), 90.0, "dev null road"],
		"swap": [P([10800, 11200, 11900, 11300, 12900, 11100, 13900, 11500, 15000, 11300, 15650, 11500]), 90.0, "swap street"],
		"scratch": [P([10800, 12500, 12000, 12400, 13300, 12600, 14500, 12400, 15650, 12550]), 70.0, "scratch lane"],
		"wall": [P([10800, 8800, 11600, 8250, 12900, 8400, 14200, 8200, 15500, 8700]), 80.0, "old seawall"],
		"rm": [P([11600, 8250, 11700, 9800, 11900, 11300, 12000, 12400]), 66.0, "rm st"],
		"evict": [P([12900, 8400, 12500, 10200, 12900, 11100, 13300, 12600, 13300, 13160]), 62.0, "eviction row"],
		"tmpfs": [P([14200, 8200, 14600, 10500, 13900, 11500, 14500, 12400, 14560, 13160]), 62.0, "tmpfs way"],
		"last": [P([15500, 8700, 15650, 10300, 15650, 11500, 15650, 12550]), 66.0, "last street"],
		"heapl": [P([13500, 10100, 13700, 8265]), 56.0, ""],
		# the island
		"moat": [P([8200, 7150, 8200, 6990]), 90.0, ""],
	}

## Streets that meet the motorway from the side get a board with arrows across from them, also these on Modulo Avenue.
const TEES := ["close", "shell", "pipe", "bus", "stdin"]

## Streets nobody can walk, on the far side of the motorway. They all lead away from it: first the ones that carry on
## from a street of ours, then some more. [points, width]
static func outer_roads() -> Array:
	var a := []
	var rd := roads()
	for k in rd:
		for e in [rd[k][0][0], rd[k][0][-1]]:
			var on := Vector2(-1 if e.x == 40 else 0, -1 if e.y == 40 else (1 if e.y == 13160 else 0))
			if on != Vector2.ZERO:
				var p := Vector2(-40 if on.x else e.x, e.y if on.x else (-40.0 if on.y < 0 else 13240.0))
				a.append([PackedVector2Array([p, p + on * 1360]), rd[k][1]])
	for y in [1000, 8150, 10400]:
		a.append([P([-40, y, -1400, y]), 90.0])
	for x in [1750, 3500, 4400, 6300, 7300, 8200, 9400, 13100, 15000]:
		a.append([P([x, -40, x, -1400]), 90.0])
	for x in [900, 2000, 3200, 7300, 8200, 11900, 15300]:
		a.append([P([x, 13240, x, 14600]), 90.0])
	return a

## The motorways: [points, height at each]. Round the city they lie on the ground, and go down into tunnels at the
## ocean. The ones between sectors stand on pillars. The one down the middle comes to the ground beside the sea.
static func motorways() -> Array:
	var p := PackedVector2Array([Vector2(5400, -1500), Vector2(5400, 4500)])
	var z := PackedFloat32Array([270, 270])
	for i in range(1, 21):
		p.append(Vector2(5400 + 190 * smoothstep(0, .55, i / 20.0), 4500 + 50 * i))
		z.append(270 * (1 - smoothstep(-.12, 1.0, i / 20.0)) / (1 - smoothstep(-.12, 1.0, 0.0)))
	for i in 21:
		p.append(Vector2(p[21 - i].x, 13200 - p[21 - i].y))
		z.append(z[21 - i])
	p.append(Vector2(5400, 14700))
	z.append(270)
	var flat := func(n: int, h: float) -> PackedFloat32Array:
		var a := PackedFloat32Array()
		a.resize(n)
		a.fill(h)
		return a
	return [
		[P([15900, 0, 0, 0, 0, 13200, 15900, 13200]), flat.call(4, 0.0)],
		[P([10800, -1500, 10800, 4400, -1500, 4400]), flat.call(3, 200.0)],
		[P([10800, 14700, 10800, 8800, -1500, 8800]), flat.call(3, 200.0)],
		[p, z],
	]

## The ground under and beside the middle motorway where it is too low to walk under.
const STRIP := [5500, 4500, 200, 4200]

## The monorail goes round through these, and stops at the ones with a name.
const RAIL := [
	[2700, 6600, "4"], [2300, 5600], [1700, 4700], [1600, 3300], [2600, 2100, "1"], [3700, 1550], [5000, 1950], [6450, 2450, "2"], [7900, 2150], [9400, 2750], [11100, 1950],
	[13300, 2300, "3"], [14450, 3300], [14050, 4900], [13250, 6550], [13800, 7950], [13000, 9100], [13500, 10100, "9"], [12950, 11650], [11300, 11850], [9750, 10900],
	[8200, 11200, "8"], [6800, 10350], [5250, 10650], [4000, 11650], [2700, 11100, "7"], [1450, 10300], [1250, 8950], [1900, 7850]]

## number: [name, under it, colour, low level, high level, its rough outline]
static func sectors() -> Dictionary:
	return {
		"1": ["THE CLOUD", "somebody else's computer", SKY, 18, 22], "2": ["LAKESIDE", "a data lake, and every kind of tree", GREEN, 22, 25], "3": ["ROOT HILLS", "privileged accounts only", GOLD, 25, 28],
		"4": ["USERLAND", "where every $PATH leads", CYAN, 1, 5], "7": ["BUILD WORKS", "build, test, ship, repeat", ORANGE, 5, 10], "8": ["THE DOCKS", "0 to 65535", TEAL, 10, 14],
		"9": ["/tmp", "nothing here is permanent", ROSE, 14, 18], "5": ["THE KERNEL", "ring by ring", ICE, 28, 30], "6": ["THE BOTTLENECK", "everything has to go through here", BLUE, 1, 5],
	}

## The way along the sea in sector 3, where everybody who is anybody goes for a walk, and the shore of sector 9, where
## nobody ever cleaned up. Both follow the coast.
const SEAFRONT3 := [16000, 190, 16000, 1500, 15850, 2600, 16050, 3700, 15800, 4800, 15400, 5450, 14600, 5820, 13200, 5700, 12000, 5920, 11200, 5760, 10700, 5400, 10500, 4960]
const SEAFRONT9 := [10760, 8220, 11000, 7700, 11900, 7380, 13000, 7480, 14200, 7300, 15300, 7520, 15900, 8000, 16050, 9300, 15900, 10700, 16050, 12000, 15960, 13000]

## How many people are about, 0 to 1. First by sector, then what changes it: [x, y, how far, how much]
const LIFE := {"4": .5, "1": .55, "2": .32, "3": .12, "7": .2, "8": .28, "9": .38, "5": .1, "6": .2}
const PLACES := [
	# where everybody goes: the stations, the markets, the big avenues, the way along the sea, the old town of /tmp
	[2700, 6600, 900, .6], [3220, 7600, 700, .7], [1400, 5500, 420, .3], [4150, 6600, 500, .2], [2600, 2100, 1000, .6], [3600, 1250, 600, .4], [4600, 2500, 500, .35], [6450, 2450, 600, .4],
	[8200, 3700, 700, .35], [8200, 1250, 600, .3], [6050, 3800, 420, .25], [13300, 2300, 500, .4], [2700, 11100, 700, .5], [1300, 10400, 420, .4], [4950, 9700, 420, .3], [8200, 11200, 700, .5],
	[6900, 8800, 420, .4], [10390, 11200, 420, .4], [13500, 10100, 800, .5], [13070, 10460, 520, .6], [12200, 10050, 360, .35], [12300, 8330, 320, .3], [14600, 5700, 900, .7], [13200, 5650, 800, .6], [15900, 3750, 900, .6], [15900, 1900, 800, .5],
	[12000, 7500, 700, .3], [14200, 7450, 800, .35], [15850, 9400, 800, .35],
	# where hardly anybody does: the smelter, the power house, the container yards, the pass, the back of the villas
	[1700, 12400, 700, -.2], [520, 11100, 500, -.15], [8900, 10500, 800, -.2], [6900, 11600, 500, -.15], [12600, 900, 1200, -.08], [14300, 700, 900, -.08], [5400, 12700, 700, -.15], [10800, 12700, 600, -.15], [900, 400, 600, -.3],
]

## Open ground. [kind, shape] shape: [x, y, w, h] a box, [x, y, r] round, or [x, y, rx, ry, "o"] oval
const ZONES := [
	["plaza", [2700, 6600, 400]], ["plaza", [2600, 2100, 400]], ["plaza", [6450, 2450, 190]], ["plaza", [13300, 2300, 230]], ["plaza", [13500, 10100, 170]], ["plaza", [8200, 11200, 230]], ["plaza", [2700, 11100, 240]],
	# userland: the alley, the market, a small park, back yards
	["alley", [1250, 5064, 176, 380]], ["market", [2830, 7480, 780, 300]], ["park", [3800, 5010, 720, 380]], ["yard", [300, 7560, 300, 300]], ["site", [4760, 6980, 300, 260], "UNDER CONSTRUCTION"],
	# the cloud: forecourts and a reflecting pool
	["plaza", [3200, 1000, 760, 520]], ["pool", [1200, 2330, 800, 300]], ["park", [1010, 1000, 520, 420]], ["site", [4300, 2300, 640, 420], "THE NEXT REGION"],
	# lakeside: nearly all of it is open
	["park", [5480, 780, 5240, 2880]], ["lake", [8200, 2500, 1560, 900, "o"]], ["park", [5480, 3600, 1300, 720]], ["park", [9640, 3860, 1080, 440]],
	# root hills
	["park", [12400, 1500, 760, 620]], ["pool", [14700, 3000, 380, 240]], ["park", [12200, 5180, 2200, 420]], ["plaza", [14750, 1750, 420, 420]],
	# build works
	["yard", [980, 9860, 800, 440]], ["site", [2880, 9860, 560, 560], "NEW LINE 7, ON TIME*"], ["yard", [3760, 11300, 600, 420]], ["yard", [980, 11300, 560, 380]],
	# docks
	["stacks", [8380, 10040, 1180, 1020]], ["stacks", [6560, 11400, 700, 420]], ["site", [5560, 9880, 660, 380], "BERTH 14: SOON"],
	# /tmp: some of these had houses on them last week
	["blank", [11980, 9200, 330, 260]], ["blank", [13950, 9400, 300, 240]], ["blank", [12200, 11700, 420, 300]], ["ward", [14600, 11500, 720, 720]], ["blank", [14900, 9200, 300, 420]], ["market", [12750, 10300, 640, 330]], ["yard", [11100, 10200, 420, 420]],
]

## Named buildings: [id, sign, near this point on a street, which side, width, depth, height, colour, shape]
## side: "n" "s" "e" "w" is where the building lies, seen from the street.
const BUILDINGS := [
	# --- 4 USERLAND
	["office", "TTY3", 1800, 6980, "e", 270, 210, 120, BLUE, ""], ["bar", "THE CORE DUMP", 1400, 5500, "s", 340, 230, 74, ORANGE, ""],
	["init", "INIT HALL", 2085, 6600, "n", 380, 260, 170, ICE, "cut"], ["cron", "CLOCK TOWER", 3250, 6600, "s", 260, 260, 210, GOLD, "round"],
	["archive", "/var/log", 4150, 7400, "n", 520, 330, 190, GREEN, "U"], ["agency", "SOFTMAX STAFFING", 4150, 6600, "n", 330, 240, 200, Color("f2f6ff"), ""],
	["apt", "APT", 3700, 6050, "e", 300, 240, 130, GREEN, ""], ["grep", "GREP & SONS", 500, 5500, "n", 260, 220, 100, CYAN, ""],
	["man", "MAN PAGES", 3100, 8150, "s", 340, 240, 130, TEAL, ""], ["vi", "VI", 1350, 8150, "n", 240, 220, 145, GREEN, ""],
	["noodles", "NOODLES", 3300, 7400, "n", 220, 190, 80, ROSE, ""], ["pidhotel", "PID HOTEL", 500, 7400, "n", 300, 260, 190, MAG, ""],
	["heights", "ASSERTION HEIGHTS", 500, 6600, "s", 420, 260, 170, VIOLET, ""], ["tokenizer", "TOKENIZER", 5000, 6600, "s", 280, 250, 160, GOLD, "J"],
	["libc", "LIBC", 5000, 5500, "n", 270, 220, 110, TEAL, ""], ["login", "THE LOGIN SHELL", 4150, 8150, "s", 380, 260, 100, ROSE, "cut"],
	["precinct", "AUDITD", 2250, 8150, "n", 330, 240, 120, Color("8fa6c8"), ""], ["port7", "PORT 7", 5270, 7400, "s", 220, 200, 90, MAG, ""],
	# --- 7 BUILD WORKS
	["gate7", "GATE 7", 2700, 9100, "w", 200, 180, 70, ORANGE, ""], ["make", "FOREMAN", 1750, 9700, "n", 280, 230, 110, GOLD, ""],
	["canteen", "CANTEEN", 1300, 10400, "s", 380, 230, 60, WARM, ""], ["line", "ASSEMBLY LINE", 4000, 11100, "n", 660, 480, 110, ORANGE, ""],
	["smelter", "THE SMELTER", 1700, 12400, "n", 560, 460, 140, RED, "cut"], ["linker", "THE LINKER", 3100, 11100, "s", 300, 260, 160, CYAN, "J"],
	["lint", "LINT", 400, 9700, "s", 230, 200, 90, ACID, ""], ["gcc", "GCC", 3150, 9700, "n", 280, 220, 100, WARM, ""], ["clang", "CLANG", 4050, 9700, "n", 280, 220, 100, VIOLET, ""],
	["union", "UNION HALL", 1700, 11100, "n", 380, 250, 100, ROSE, ""], ["artifacts", "ARTIFACT STORE", 3000, 12400, "s", 360, 240, 90, GREEN, ""],
	["runners", "THE RUNNERS", 4950, 9700, "s", 340, 230, 70, TEAL, ""], ["testfloor", "TEST FLOOR", 4950, 12400, "n", 420, 320, 100, GREEN, ""],
	["osco", "O.S. & CO", 400, 12400, "n", 150, 130, 40, Color("e8f0ff"), ""], ["power", "POWER HOUSE", 520, 11100, "s", 380, 300, 130, GOLD, "round"],
	# --- 8 THE DOCKS
	["harbour", "HARBOUR OFFICE", 7300, 8800, "s", 340, 220, 100, GOLD, ""], ["registry", "THE REGISTRY", 9000, 9900, "n", 420, 280, 130, BLUE, ""],
	["customs", "CUSTOMS", 8200, 9350, "w", 340, 260, 100, ORANGE, ""], ["yard", "CONTAINER YARD", 8200, 10500, "w", 380, 300, 80, BLUE, ""],
	["ssh", "22 SSH", 6400, 9300, "e", 260, 220, 80, TEAL, ""], ["http", "80 HTTP", 8200, 11900, "e", 300, 240, 90, ORANGE, ""], ["https", "443 HTTPS", 9700, 11900, "w", 300, 240, 100, GREEN, ""],
	["smtp", "25 MAIL", 7000, 11160, "n", 320, 230, 90, ICE, ""], ["brokenpipe", "THE BROKEN PIPE", 6900, 8800, "s", 280, 210, 60, ROSE, ""],
	["beacon", "BEACON", 10100, 8800, "s", 190, 190, 240, GOLD, "round"], ["cable", "CABLE LANDING", 5900, 8800, "s", 300, 220, 70, CYAN, ""],
	["garage", "FAST & LOOSE", 5900, 12400, "n", 360, 260, 60, RED, ""], ["ftp", "21 FTP", 9000, 12430, "s", 260, 220, 70, VIOLET, ""], ["dns", "53 DNS", 9200, 11200, "s", 280, 230, 120, CYAN, ""],
	["mission", "SAILORS' MISSION", 7300, 12400, "s", 320, 230, 80, WARM, ""], ["chandler", "CHANDLER", 7750, 9900, "n", 240, 200, 70, GREEN, ""],
	# --- 9 /tmp
	["gran", "GRAN'S", 11300, 9850, "n", 190, 160, 40, ROSE, ""], ["malloc", "MALLOC LETTINGS", 14000, 10300, "s", 280, 210, 90, VIOLET, ""],
	["plant", "GARBAGE COLLECTION", 14980, 11310, "n", 520, 400, 130, ACID, "cut"], ["lost", "lost+found", 15300, 12500, "s", 300, 260, 96, GOLD, "round5"],
	["flats", "TMPFS FLATS", 13500, 11350, "s", 420, 240, 92, ROSE, ""], ["swaph", "SWAP HOTEL", 11400, 11250, "s", 330, 240, 120, VIOLET, ""],
	["soup", "/dev/zero SOUP", 12200, 10050, "n", 240, 180, 44, WARM, ""], ["school", "BOOTSTRAP SCHOOL", 12600, 12500, "n", 330, 230, 60, GREEN, ""],
	["oomhq", "OOM", 15100, 10400, "s", 240, 220, 110, RED, ""], ["leaky", "THE LEAKY BUCKET", 12300, 8330, "s", 270, 190, 48, TEAL, ""],
	["pawn", "PAWN", 12800, 9000, "e", 210, 180, 60, ROSE, ""], ["stash", "STASH", 11400, 12450, "n", 230, 190, 60, TEAL, ""], ["unlinked", "UNLINKED HOUSE", 14900, 8450, "s", 260, 210, 66, Color("8088a0"), ""], ["watch", "TMPWATCH", 14100, 12470, "s", 230, 190, 80, Color("d090a0"), ""],
	# --- 1 THE CLOUD
	["nines", "NINE NINES", 3350, 2100, "s", 500, 480, 330, ICE, "cut"], ["elastichq", "ELASTIC HQ", 1900, 2100, "n", 460, 420, 300, SKY, ""], ["balancer", "LOAD BALANCER", 4750, 2100, "n", 380, 320, 210, CYAN, ""],
	["latent", "SOFTMAX LABS", 500, 2100, "n", 420, 380, 260, Color("f2f6ff"), "cut"], ["kpi", "KPI FITNESS", 500, 3300, "n", 330, 260, 140, GREEN, ""], ["java", "JAVA HOUSE", 2600, 1500, "w", 260, 220, 110, ORANGE, ""],
	["sla", "SLA & PARTNERS", 1500, 3300, "n", 360, 300, 220, VIOLET, ""], ["standup", "THE STAND-UP", 3750, 3335, "n", 300, 230, 90, ROSE, ""], ["billing", "BILLING", 4950, 3450, "s", 360, 300, 240, GOLD, ""],
	["stealth", "STEALTH STARTUP", 900, 500, "w", 280, 220, 100, Color("707890"), ""], ["chaos", "CHAOS", 3300, 3900, "e", 260, 240, 120, RED, ""], ["bluegreen", "BLUE/GREEN HOTEL", 4100, 1700, "e", 340, 300, 260, BLUE, ""],
	["saasshop", "EVERYTHING AS A SERVICE", 1745, 900, "s", 380, 240, 130, MAG, ""], ["observe", "OBSERVABILITY DECK", 3300, 900, "n", 340, 300, 300, TEAL, "round"],
	# --- 2 LAKESIDE
	["museum", "LEGACY MUSEUM", 7830, 983, "s", 460, 270, 130, WARM, "U"], ["pool", "CONNECTION POOL", 6050, 3680, "n", 340, 220, 60, CYAN, ""], ["cabin", "O0'S CABIN", 9700, 1950, "e", 200, 160, 40, WARM, ""],
	["forest", "RANDOM FOREST", 9900, 1050, "s", 360, 240, 60, GREEN, "cut"], ["nursery", "B-TREE NURSERY", 5900, 700, "s", 300, 220, 56, GREEN, ""], ["lakehouse", "THE LAKEHOUSE", 7400, 3920, "n", 340, 170, 64, BLUE, ""],
	["ranger", "RANGER", 6000, 2300, "n", 220, 180, 50, ACID, ""], ["warehouse", "DATA WAREHOUSE", 8600, 3935, "s", 460, 260, 90, TEAL, ""], ["abtheatre", "A/B THEATRE", 9300, 3850, "n", 360, 260, 100, ROSE, ""], ["insects", "INSECT HOUSE", 9000, 1020, "n", 320, 240, 70, ACID, "round"],
	# --- 3 ROOT HILLS
	["gatehouse", "GATEHOUSE", 11200, 2430, "n", 220, 180, 60, GOLD, ""], ["manor", "MAINFRAME MANOR", 13700, 1220, "n", 620, 420, 130, GOLD, "U"], ["ines", "/home/ines", 14100, 5000, "s", 280, 230, 56, WARM, ""],
	["pam", "PAM'S", 12700, 2400, "s", 240, 200, 60, ROSE, ""], ["ca", "CERTIFICATE AUTHORITY", 13000, 3750, "n", 400, 300, 120, GREEN, "cut"], ["bankvault", "THE VAULT", 14550, 3300, "w", 340, 300, 100, ICE, ""],
	["allowlist", "THE ALLOW LIST", 11500, 850, "s", 340, 260, 80, MAG, ""], ["golden", "GOLDEN IMAGE", 12600, 1080, "n", 280, 220, 70, GOLD, ""], ["cold", "COLD STORAGE", 12600, 3800, "s", 300, 260, 70, SKY, ""],
	["academy", "PRIVILEGE ESCALATION ACADEMY", 13900, 3850, "n", 380, 280, 90, VIOLET, ""], ["yacht", "YACHT CLUB", 14780, 4800, "n", 340, 220, 60, BLUE, ""], ["gallery", "RIGHT-CLICK GALLERY", 11500, 3800, "n", 340, 240, 80, ROSE, ""], ["spa", "IDLE SPA", 14950, 2650, "s", 320, 220, 56, TEAL, ""], ["uptimechurch", "CHURCH OF UPTIME", 12100, 1600, "w", 280, 260, 150, ICE, ""],
	# --- one more for every block that had none (positions from _fit in tools/bake.gd)
	["travel", "NULL ISLAND TRAVEL", 1140, 4400, "s", 280, 240, 110, CYAN, ""], ["laundry", "SPIN LOCK LAUNDRY", 1220, 7400, "n", 280, 240, 130, SKY, ""], ["hatter", "CHMOD HATTERS", 1815, 4950, "s", 280, 240, 120, GOLD, ""],
	["kiosk0", "EARLY EDITION", 345, 4400, "s", 130, 120, 135, ORANGE, ""], ["arcade", "ECHO ARCADE", 2490, 4950, "s", 280, 240, 135, MAG, ""], ["dentist", "OVERBYTE DENTAL", 2885, 5500, "s", 280, 240, 100, ICE, "cut"],
	["clinic", "WALK-IN CLINIC", 3300, 4700, "w", 280, 240, 95, RED, ""], ["barber", "TRUNCATE & SONS", 3529, 5257, "n", 200, 180, 150, ROSE, ""], ["gym", "SPARRING PARTNERS", 3700, 7910, "w", 240, 210, 110, RED, ""],
	["forms", "DEPARTMENT OF FORMS", 4380, 4400, "s", 280, 240, 110, SKY, ""], ["florist", "SYNTAX TREES", 4600, 6050, "e", 280, 240, 160, GREEN, ""], ["booth", "BITMAP PORTRAITS", 4600, 7130, "e", 100, 80, 125, ROSE, ""],
	["cinema", "THE FRAME BUFFER", 4600, 7760, "w", 280, 240, 150, VIOLET, ""], ["pets", "PET DAEMONS", 5130, 4950, "n", 280, 240, 125, ACID, ""], ["tattoo", "HARDCODED", 5170, 8150, "s", 280, 240, 135, ROSE, ""],
	["books", "DOG-EARED POINTERS", 900, 6050, "w", 280, 240, 105, WARM, ""], ["arms", "THE PLUMBER'S ARMS", 1815, 8800, "n", 350, 260, 100, GOLD, ""], ["chess", "THE HALTING STATE", 510, 8800, "n", 350, 260, 110, ICE, "cut"],
	["screws", "NUTS & VOLTS", 2405, 10400, "n", 350, 260, 95, ORANGE, ""], ["sandbox", "THE SANDBOX", 2700, 10720, "e", 350, 260, 105, GOLD, ""], ["fanclub", "THE FAN CLUB", 3600, 10630, "w", 350, 260, 105, SKY, "round"],
	["scrap", "DEPRECATED PARTS", 3600, 11935, "e", 350, 260, 75, WARM, ""], ["docs7", "THE WRITE-ONLY PRESS", 4215, 12400, "n", 300, 230, 105, ICE, ""], ["timemotion", "TIME & MOTION", 4785, 8800, "s", 350, 260, 100, GOLD, ""],
	["teahut", "TEA BREAK", 800, 10090, "e", 120, 90, 85, ORANGE, ""], ["boots", "BOOTS & LOADERS", 800, 11890, "e", 350, 260, 70, VIOLET, ""], ["nightly", "NIGHTLY BUILDS", 4930, 11100, "s", 350, 260, 110, BLUE, "J"],
	["nets", "THE DRAGNET", 10090, 9900, "s", 320, 250, 80, TEAL, ""], ["fishmkt", "THE PHISH MARKET", 10390, 11200, "s", 320, 250, 95, ROSE, ""], ["pilots", "THE PILOTS' ROOM", 5400, 10435, "e", 320, 250, 100, BLUE, ""],
	["baud", "THE BAUD HOUSE", 6059, 11123, "n", 320, 250, 95, MAG, ""], ["knots", "DEADLOCK KNOTS", 6645, 12400, "n", 320, 250, 100, WARM, ""], ["crates", "THE WRONG CONTAINER", 7768, 11184, "s", 320, 250, 80, ORANGE, ""],
	["weigh", "WEIGHBRIDGE", 8200, 10090, "e", 110, 90, 95, ICE, ""], ["bait", "BAIT & SWITCH", 9015, 8800, "n", 200, 150, 80, GREEN, ""],
	["sofa", "A SOFA TO LET", 10800, 10550, "e", 230, 200, 65, ROSE, ""], ["pies", "HOT FIX PIES", 10800, 12980, "e", 230, 200, 60, GOLD, ""], ["radio", "RADIO FREE MEMORY", 11232, 8502, "n", 230, 200, 40, MAG, ""],
	["knits", "LINKED KNITS", 11654, 9088, "e", 230, 200, 40, ROSE, ""], ["patches", "PATCHES", 11805, 10588, "w", 230, 200, 45, ACID, ""], ["bets", "RACE CONDITIONS", 12238, 11232, "s", 230, 200, 65, RED, ""],
	["backflow", "BACKFLOW", 12694, 10638, "w", 230, 200, 50, VIOLET, ""], ["fortune", "THE BRANCH PREDICTOR", 13863, 8251, "s", 230, 200, 55, CYAN, "round"], ["doss", "sleep(8)", 14239, 11438, "s", 230, 200, 45, VIOLET, ""],
	["common", "COMMON GROUND", 14382, 9249, "w", 230, 200, 50, GREEN, ""], ["yesterday", "MUSEUM OF YESTERDAY", 15570, 9446, "w", 230, 200, 50, WARM, ""], ["moving", "MOVING HOUSE", 15650, 11800, "w", 230, 200, 45, ORANGE, ""],
	["pitch", "THE ELEVATOR PITCH", 2100, 4070, "w", 370, 320, 200, SKY, ""], ["mindful", "A MINDFUL PAUSE", 2600, 2710, "w", 370, 320, 200, GREEN, "cut"], ["comply", "COMPLIANCE", 2795, 3300, "s", 370, 320, 230, ICE, ""],
	["pricing", "THE PRICING CALCULATOR", 2910, 900, "s", 370, 320, 210, GOLD, ""], ["openplan", "OPEN PLAN", 3795, 2100, "n", 370, 320, 235, CYAN, ""], ["rebrand", "BRAND NEW BRAND", 4370, 3397, "n", 370, 320, 225, ROSE, "round"],
	["hoodies", "HOODIE & SON", 900, 1620, "e", 320, 280, 240, Color("8090b0"), ""], ["floor13", "FLOOR 13", 4710, 700, "n", 370, 320, 210, VIOLET, ""], ["skybar", "THE SKY BAR", 5400, 2740, "w", 300, 230, 50, CYAN, ""],
	["ices", "COLD START ICES", 7935, 4400, "n", 300, 230, 75, ICE, ""], ["pedalo", "PEDALO HIRE", 8200, 3745, "e", 140, 110, 75, BLUE, ""], ["bees", "THE SPELLING BEES", 10005, 4400, "s", 300, 230, 75, GOLD, "cut"],
	["tearoom", "THE TEA TREE ROOMS", 6585, 4400, "s", 300, 230, 65, GREEN, ""], ["owls", "THE NIGHT OWLS", 6880, 805, "n", 300, 230, 70, VIOLET, ""], ["edgecase", "THE EDGE CASE", 10800, 460, "w", 220, 170, 60, Color("8088a0"), ""],
	["bespoke", "BESPOKE SUITS", 10923, 4622, "e", 370, 280, 85, GOLD, ""], ["wine", "THE WINE CACHE", 11823, 5034, "s", 370, 280, 75, MAG, ""], ["grooming", "WATCHDOG GROOMING", 13232, 4582, "e", 370, 280, 65, WARM, ""],
	["buttle", "THE BUTLER SCHOOL", 13669, 2423, "n", 370, 280, 55, ICE, "cut"], ["pianola", "THE PLAYER PIANO", 14381, 1809, "e", 370, 280, 85, SKY, ""], ["theatre3", "SECURITY THEATRE", 14807, 3970, "n", 180, 130, 90, RED, ""],
	["secondhome", "THE SECOND HOME", 15367, 2311, "w", 320, 240, 55, VIOLET, ""],
	["tide", "TIDE GAUGE", 5330, 6600, "s", 130, 90, 60, TEAL, ""], ["ferry", "FERRY TICKETS", 5330, 6600, "n", 150, 110, 50, BLUE, ""],
	# --- and for the blocks along the motorway (2.0.2)
	["driving", "DEVICE DRIVING SCHOOL", 900, 7750, "w", 200, 180, 120, ACID, ""], ["rethreads", "THE RETHREADER", 5000, 12400, "s", 350, 260, 90, ORANGE, ""], ["signs", "SIGNS, SIGNED", 800, 9280, "w", 350, 260, 90, GOLD, ""],
	["services", "MOTORWAY SERVICES", 9700, 12800, "e", 320, 250, 80, TEAL, ""], ["motel", "THE HALFWAY HOUSE", 6400, 12800, "w", 320, 250, 80, MAG, ""],
	["prioq", "THE WAITING ROOM", 14216, 11974, "w", 230, 200, 50, VIOLET, ""], ["thumbs9", "THUMB & DRIVE", 13300, 12810, "e", 230, 200, 50, ROSE, ""], ["kites", "KITE REPAIRS", 13011, 11144, "n", 230, 200, 50, ORANGE, ""],
	["carpool", "THE POOL", 2600, 480, "w", 370, 320, 180, SKY, ""], ["runway", "RUNWAY", 900, 3865, "w", 370, 320, 180, ROSE, ""],
	["hedge", "HEDGE & PARTNERS", 14300, 310, "e", 370, 280, 70, GREEN, ""], ["nanny", "THE NANNY PROCESS", 14500, 4330, "w", 370, 280, 70, ROSE, ""], ["familytree", "FAMILY TREES", 14440, 2255, "w", 370, 280, 70, GOLD, ""],
	["silver", "THE SILVER SERVICE", 14300, 985, "w", 270, 200, 70, ICE, ""], ["opera", "OPERA()", 13300, 3005, "e", 370, 280, 70, MAG, "round"], ["model", "THE MODEL VILLAGE", 12060, 420, "w", 370, 280, 70, BLUE, ""], ["golf", "CODE GOLF CLUB", 14300, 500, "w", 370, 280, 70, ACID, "cut"],
]

## How the nameless buildings of a sector look: lot size, longest wall before an alley, heights, colours, style
static func style(s: String) -> Dictionary:
	match s:
		"1": return {"lot": 330.0, "run": 1000.0, "alley": 74.0, "z0": 150.0, "z1": 330.0, "pal": [ICE, SKY, BLUE, VIOLET, SKY], "k": "tower"}
		"2": return {"lot": 220.0, "run": 520.0, "alley": 80.0, "z0": 36.0, "z1": 80.0, "pal": [GREEN, TEAL, WARM, CYAN], "k": "low"}
		"3": return {"lot": 420.0, "run": 1300.0, "alley": 60.0, "z0": 44.0, "z1": 84.0, "pal": [GOLD, WARM, ROSE, ICE, MAG], "k": "villa"}
		"7": return {"lot": 340.0, "run": 760.0, "alley": 80.0, "z0": 56.0, "z1": 120.0, "pal": [ORANGE, RED, GOLD, WARM, TEAL], "k": "works"}
		"8": return {"lot": 280.0, "run": 760.0, "alley": 78.0, "z0": 48.0, "z1": 100.0, "pal": [TEAL, BLUE, ORANGE, CYAN], "k": "shed"}
		"9": return {"lot": 145.0, "run": 420.0, "alley": 62.0, "z0": 26.0, "z1": 72.0, "pal": [ROSE, VIOLET, ORANGE, ACID, MAG, TEAL], "k": "shack"}
		"5": return {"lot": 200.0, "run": 900.0, "alley": 70.0, "z0": 40.0, "z1": 60.0, "pal": [ICE], "k": "low"}
	return {"lot": 235.0, "run": 760.0, "alley": 70.0, "z0": 76.0, "z1": 180.0, "pal": [CYAN, TEAL, ROSE, VIOLET, BLUE, MAG], "k": "block"}

static func sector(p: Vector2) -> String:
	if p.distance_to(ISLE) < 1000:
		return "5"
	var c := clampi(int(floor(p.x / PX)), 0, 2)
	var r := clampi(int(floor(p.y / PY)), 0, 2)
	if r == 1:
		if c == 0 or p.x < 6400:
			return "4"
		if c == 1:
			return "2" if p.y < 5400 else ("8" if p.y > 7500 else "6")
		return "3" if p.y < 6100 else ("9" if p.y > 7000 else "6")
	return ["123", "", "789"][r][c]
