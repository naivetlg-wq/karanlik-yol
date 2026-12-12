extends Node
## Ses yöneticisi: ses dosyalarını yükler, ses kanallarını (bus) kurar,
## tek seferlik 2D/3D sesleri çalar. Dış ses kanalı camlar kapalıyken boğuklaşır.

var _cache := {}
var _outside_lp: AudioEffectLowPassFilter
const LOOPS := ["engine_low", "engine_high", "road_loop", "skid_loop", "wind_loop", "rain_loop",
	"fuel_pump", "heartbeat", "drone_loop", "static_loop", "music_halk", "music_pop", "music_slow", "night_ambience"]

func _ready() -> void:
	_make_bus("Outside", "Master")
	_make_bus("Radio", "Master")
	_make_bus("Horror", "Master")
	_outside_lp = AudioEffectLowPassFilter.new()
	_outside_lp.cutoff_hz = 1500.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Outside"), _outside_lp)
	var radio_fx := AudioEffectReverb.new()
	radio_fx.wet = 0.08
	radio_fx.room_size = 0.2
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Radio"), radio_fx)
	var horror_fx := AudioEffectReverb.new()
	horror_fx.wet = 0.35
	horror_fx.room_size = 0.8
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Horror"), horror_fx)

func _make_bus(bus_name: String, send: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, send)

## Cam açıklığı 0..1: açıkken dış sesler net ve yüksek duyulur.
func set_window_open(amount: float) -> void:
	_outside_lp.cutoff_hz = lerp(1500.0, 12000.0, clamp(amount, 0.0, 1.0))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Outside"), lerp(-6.0, 2.0, amount))

func set_radio_volume(v: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Radio"), linear_to_db(max(0.001, v)))

func get_stream(sound: String) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]
	var path := "res://audio/%s.wav" % sound
	if not ResourceLoader.exists(path):
		path = "res://audio/voice/%s.wav" % sound
	if not ResourceLoader.exists(path):
		push_warning("Ses bulunamadı: " + sound)
		return null
	var s: AudioStream = load(path)
	if s is AudioStreamWAV and sound in LOOPS:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	_cache[sound] = s
	return s

func voice(key: String) -> AudioStream:
	return get_stream("%s_%s" % [key, GameState.settings.lang])

func play(sound: String, volume_db := 0.0, pitch := 1.0, bus := "Master") -> AudioStreamPlayer:
	var st := get_stream(sound)
	if st == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.bus = bus
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p

func play_stream(st: AudioStream, volume_db := 0.0, bus := "Master") -> AudioStreamPlayer:
	if st == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = volume_db
	p.bus = bus
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p

func play_3d(sound: String, parent: Node, pos: Vector3, volume_db := 0.0, pitch := 1.0, bus := "Horror") -> AudioStreamPlayer3D:
	var st := get_stream(sound)
	if st == null or parent == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.bus = bus
	p.unit_size = 6.0
	p.max_distance = 120.0
	parent.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)
	return p

## Sürekli çalan bir döngü sesi oluşturur (motor, yağmur vs.)
func make_loop(sound: String, parent: Node, bus := "Master", volume_db := -80.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = get_stream(sound)
	p.bus = bus
	p.volume_db = volume_db
	parent.add_child(p)
	p.play()
	return p
