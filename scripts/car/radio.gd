extends Node
## Çalışan araç radyosu: açma/kapama, ses, frekans tarama, müzik/haber/yerel yayınlar,
## parazit ve korku olaylarında kendiliğinden açılma, gizemli yayınlar.

signal display_changed(text)

const STATIONS := [
	{"freq": 88.4, "name": "ANADOLU FM", "src": "music_halk"},
	{"freq": 92.7, "name": "HIT FM", "src": "music_pop"},
	{"freq": 96.1, "name": "GECE FM", "src": "music_slow"},
	{"freq": 101.3, "name": "HABER", "src": "voice:news"},
	{"freq": 104.8, "name": "KARACAM FM", "src": "voice:local"},
]

var on := false
var volume := 0.7
var freq := 88.4
var station := 0
var cursed := false       # hikâye: belirli bölgelerde normal yayın yok
var interference := 0.0   # 0..1 parazit seviyesi (korku yaklaşınca artar)
var _music: AudioStreamPlayer
var _static: AudioStreamPlayer
var _voice_gap := 0.0
var _scan_target := -1.0
var _override_timer := 0.0
var powered := true       # akü/kontak

func _ready() -> void:
	_music = AudioStreamPlayer.new()
	_music.bus = "Radio"
	add_child(_music)
	_static = AudioStreamPlayer.new()
	_static.bus = "Radio"
	_static.stream = Sfx.get_stream("static_loop")
	_static.volume_db = -80
	add_child(_static)
	Sfx.set_radio_volume(volume)
	_tune_to(0)

func _station_stream(st: Dictionary) -> AudioStream:
	var src: String = st.src
	if src.begins_with("voice:"):
		return Sfx.voice(src.substr(6))
	return Sfx.get_stream(src)

func _tune_to(i: int) -> void:
	station = i
	freq = STATIONS[i].freq
	_music.stream = _station_stream(STATIONS[i])
	if on:
		_music.play(randf() * 10.0 if STATIONS[i].src.begins_with("music") else 0.0)
	_update_display()

func toggle() -> void:
	set_on(not on)

func set_on(v: bool) -> void:
	on = v and powered
	if on:
		_music.play()
		_static.play()
	else:
		_music.stop()
		_static.stop()
	_update_display()

func next_station() -> void:
	if not on:
		set_on(true)
		return
	_scan_target = STATIONS[(station + 1) % STATIONS.size()].freq
	if _scan_target < freq:
		_scan_target += 20.0

func change_volume(step: float) -> void:
	volume = clampf(volume + step, 0.0, 1.0)
	Sfx.set_radio_volume(volume)
	_update_display()

func cycle_volume() -> void:
	volume = 0.2 if volume >= 0.95 else minf(1.0, volume + 0.25)
	Sfx.set_radio_volume(volume)
	_update_display()

func _update_display() -> void:
	var txt := ""
	if on:
		if _override_timer > 0.0 or cursed:
			txt = "%.1f  ---" % freq
		elif _scan_target > 0.0:
			txt = "%.1f  ..." % _wrap(freq)
		else:
			txt = "%.1f %s  V%d" % [freq, STATIONS[station].name, int(volume * 10)]
	display_changed.emit(txt)

func _wrap(f: float) -> float:
	return 87.5 + fposmod(f - 87.5, 20.0)

func _process(delta: float) -> void:
	if not on:
		return
	if _scan_target > 0.0:
		freq += delta * 6.0
		var wrapped := _wrap(freq)
		_static.volume_db = -4.0
		_music.volume_db = -80.0
		if freq >= _scan_target:
			freq = _wrap(_scan_target)
			_scan_target = -1.0
			for i in STATIONS.size():
				if absf(STATIONS[i].freq - freq) < 0.05:
					_tune_to(i)
		else:
			display_changed.emit("%.1f  ..." % wrapped)
		return
	if _override_timer > 0.0:
		_override_timer -= delta
		if _override_timer <= 0.0:
			_update_display()
			if not _music.playing:
				_music.stream = _station_stream(STATIONS[station])
				_music.play()
		return
	var noise_level := interference
	if cursed:
		noise_level = maxf(noise_level, 0.85)
	_static.volume_db = lerp(-40.0, -2.0, noise_level)
	_music.volume_db = lerp(0.0, -30.0, noise_level)
	# konuşma yayınları bitince kısa bir aradan sonra tekrar başlar
	if not _music.playing:
		_voice_gap -= delta
		if _voice_gap <= 0.0:
			_voice_gap = 4.0
			_music.play()

## Korku: radyo kendiliğinden açılır ve ses çalar (isim fısıltısı, gizemli konuşma...)
func horror_broadcast(stream: AudioStream, duration := 6.0) -> void:
	if not powered:
		return
	if not on:
		set_on(true)
	_override_timer = duration
	_music.stream = stream
	_music.volume_db = 2.0
	_music.play()
	_static.volume_db = -10.0
	_update_display()

## Korku: yayın aniden kesilir (yalnız parazit)
func cut(duration := 4.0) -> void:
	if not on:
		return
	_override_timer = duration
	_music.stop()
	_static.volume_db = 0.0
	_update_display()

func set_powered(v: bool) -> void:
	if v == powered:
		return  # her karede çağrılır: değişiklik yoksa yayını yeniden başlatma
	powered = v
	if not v and on:
		_music.stop()
		_static.stop()
		display_changed.emit("")
	elif v and on:
		_music.play()
		_static.play()
		_update_display()
