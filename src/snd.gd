extends Node
## Sound effects, per-character voices, and music with a beat clock the battles can follow.

## How much quieter than recorded these are, so that the loudest of them stays about 10 dB over the music and not 18.
## Measured, as the ear hears it, against the songs in the street and in fights.
const TRIM := {"ping": -7.0, "perfect": -6.0, "coin": -6.0, "kill": -5.5, "quest": -5.0, "die": -4.5, "reveal": -4.0, "clue": -3.0, "levelup": -2.5, "sweep": -2.5,
	"join": -2.0, "whiff": -2.0, "ticker": -2.0, "hurt": -1.5, "heal": -1.5, "gate": -4.0, "stop": -7.0, "soft": -5.0}

var pool: Array[AudioStreamPlayer] = []
var next := 0
var cache := {}
var lately: Array[String] = []   # the songs in the cache, the latest last
var mus: AudioStreamPlayer
var old: AudioStreamPlayer
var cur := ""
var mix := 0.0
var left_at := {}                # song -> where it was when you left it. It goes on from there
var rounds := {}                 # song -> how many times it has been all the way round
var was_at := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	mus = AudioStreamPlayer.new()
	old = AudioStreamPlayer.new()
	add_child(mus)
	add_child(old)

func _get_stream(n: String) -> AudioStream:
	if not cache.has(n):
		var p := "res://assets/audio/%s.ogg" % n
		cache[n] = load(p) if ResourceLoader.exists(p) else null
		if cache[n] == null:
			push_error("no sound " + n)
	return cache[n]

func play(n: String, db := 0.0, pitch := 1.0) -> void:
	var s := _get_stream("s_" + n)
	if s == null or G.settings.sfx <= 0:
		return
	var p := pool[next]
	next = (next + 1) % pool.size()
	p.stream = s
	p.volume_db = db + TRIM.get(n, 0.0) + linear_to_db(G.settings.sfx)
	p.pitch_scale = pitch
	p.play()

func play_at(n: String, delay: float) -> void:
	if delay > .01:
		await get_tree().create_timer(delay).timeout
	play(n)

func voice(who: String) -> void:
	if who == "*":
		play("key", -20, randf_range(.9, 1.1))
	else:
		play("blip", -15, .7 + (hash(who) % 100) / 80.0 + randf_range(-.05, .05))

func music(n: String, restart := false) -> void:
	if n == cur and not restart:
		return
	if cur != "" and mus.playing:
		left_at[cur] = mus.get_playback_position()
	cur = n
	was_at = 0.0
	var t := old
	old = mus
	mus = t
	mix = 0.0
	if n == "":
		mus.stop()
		return
	var s := _get_stream(n)
	# a song takes more than a megabyte and there are 31: keep the last few, the others are read again when they are needed
	lately.erase(n)
	lately.append(n)
	if lately.size() > 4:
		cache.erase(lately.pop_front())
	if s is AudioStreamOggVorbis:
		s.loop = true
	mus.stream = s
	mus.volume_db = -60 if not restart else _vol()
	if restart:
		mix = 1.0
		old.stop()
	mus.play(0.0 if restart or n == "title" else left_at.get(n, 0.0))

func _vol() -> float:
	return linear_to_db(maxf(.0001, G.settings.music * .62))

## Only when it changes: each time the volume of something that plays is set, the engine can crash in its sound thread, very
## rarely (godot issue 124217). Set in every frame, that was sixty chances a second instead of a few in every fade.
var set_n := 0
func _loud(p: AudioStreamPlayer, db: float) -> void:
	if absf(p.volume_db - db) > .001:
		p.volume_db = db
		set_n += 1

func _process(dt: float) -> void:
	mix = minf(1, mix + dt * .8)
	if mus.playing:
		var p := mus.get_playback_position()
		if p < was_at - 5:
			rounds[cur] = rounds.get(cur, 0) + 1
			if cur == G.main.place_music() or Tunes.STREET.values().any(func(l): return cur in l):
				music.call_deferred(G.main.place_music())
		was_at = p
	if mus.playing:
		_loud(mus, _vol() + linear_to_db(maxf(.001, mix)))
	if old.playing:
		_loud(old, _vol() + linear_to_db(maxf(.001, 1 - mix)))
		if mix >= 1:
			old.stop()

func music_pos() -> float:
	if not mus.playing:
		return -1.0
	return mus.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
