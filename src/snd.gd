extends Node
## Sound effects, per-character voices, and music with a beat clock the battles can follow.

var pool: Array[AudioStreamPlayer] = []
var next := 0
var cache := {}
var mus: AudioStreamPlayer
var old: AudioStreamPlayer
var cur := ""
var mix := 0.0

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
	p.volume_db = db + linear_to_db(G.settings.sfx)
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
	cur = n
	var t := old
	old = mus
	mus = t
	mix = 0.0
	if n == "":
		mus.stop()
		return
	var s := _get_stream(n)
	if s is AudioStreamOggVorbis:
		s.loop = true
	mus.stream = s
	mus.volume_db = -60 if not restart else _vol()
	if restart:
		mix = 1.0
		old.stop()
	mus.play()

func _vol() -> float:
	return linear_to_db(maxf(.0001, G.settings.music * .62))

func _process(dt: float) -> void:
	mix = minf(1, mix + dt * 1.1)
	if mus.playing:
		mus.volume_db = _vol() + linear_to_db(maxf(.001, mix))
	if old.playing:
		old.volume_db = _vol() + linear_to_db(maxf(.001, 1 - mix))
		if mix >= 1:
			old.stop()

func music_pos() -> float:
	if not mus.playing:
		return -1.0
	return mus.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
