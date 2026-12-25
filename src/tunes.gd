class_name Tunes
## Which piece of music belongs where. They are composed in tools/make_music.py.

## In the street: two to a sector. When one has been round twice, the other has its turn.
const STREET := {"1": ["cloud", "steward"], "2": ["lake", "waltz"], "3": ["hills", "parlour"], "4": ["noir", "stroll"], "5": ["kernel", "tension"],
	"6": ["ports", "shanty"], "7": ["works", "canteen"], "8": ["ports", "shanty"], "9": ["tmp", "names"]}
## Indoors: what a room's own word for its mood (data/*.txt) means in each sector.
const INSIDE := {
	"noir": {"1": "steward", "2": "waltz", "3": "parlour", "4": "office", "7": "canteen", "8": "shanty", "9": "names"},
	"plaza": {"1": "cloud", "2": "lake", "3": "hills", "4": "stroll", "7": "works", "8": "market", "9": "market"},
	"bar": {"1": "club", "2": "waltz", "3": "hills", "4": "bar", "7": "canteen", "8": "shanty", "9": "tmp"},
	"chapel": {"2": "waltz"},
	"heap": {"5": "kernel"},
}
const ROOMS := {"gran": "names", "lost": "names", "ines": "office", "ring0": "kernel", "ring1": "kernel", "ring2": "kernel", "ring3": "kernel", "boardroom": "steward", "nines": "steward",
	"bluegreen": "steward", "latent": "steward", "agency": "steward", "observe": "club", "arcade": "club", "port7": "bar", "office": "office", "swaph": "tmp"}
const LOWER := ["heap", "tension"]          # cellars, drains and mazes take one or the other

static func here(world) -> String:
	if world.id != "city":
		return room(world.id, world.m.music)
	var s := City.sector(world.player.position)
	if G.step <= 2 and s == "4":
		return "alley"
	var two: Array = STREET.get(s, STREET["4"])
	if s == "4" and G.cond("past:epilogue"):
		two = ["morning", "stroll"]
	# whichever has been heard less, a pair of rounds at a time
	return two[1] if Snd.rounds.get(two[0], 0) / 2 > Snd.rounds.get(two[1], 0) / 2 else two[0]

static func room(id: String, mood: String) -> String:
	if ROOMS.has(id):
		return ROOMS[id]
	var out := Content.way_out(Content.chain(id)[0])
	var s := City.sector(out[1]) if out[0] == "city" and out[1] is Vector2 else "4"
	var t: String = INSIDE.get(mood, {}).get(s, mood)
	return LOWER[absi(hash(id)) % 2] if t == "heap" else t

## A fight sounds of where it is. battle.gd counts on 124, 132 and 140 beats a minute.
static func fight(world, boss: bool, last: bool) -> String:
	if last:
		return "battle_final"
	var s := "4"
	if world != null:
		var out := ["city", world.player.position] if world.id == "city" else Content.way_out(Content.chain(world.id)[0])
		if out[1] is Vector2:
			s = City.sector(out[1])
	if boss:
		return "battle_boss_2" if s in ["2", "3", "8", "9"] else "battle_boss"
	return "battle_2" if s in ["6", "7", "8"] else ("battle_3" if s in ["1", "2", "3", "5"] else "battle")
