class_name Traffic
extends Node3D
## Trafik yöneticisi (3 şeritli yol): oyuncu yönünde sağ (yavaş) ve sol (hızlı) şerit, bir karşı şerit.
## Takip mesafesi yapay zekâsı, yavaş aracın arkasında kalınca sol şeride geçip sollama,
## sollama / makas / karşı şerit bonusu, kazalar, motosiklet-traktör-biçerdöver ve yarış teklif eden sürücü.

signal overtake(bonus: int, opposite: bool)
signal near_miss(bonus: int)
signal accident(car: TrafficCar)
signal race_offer(racer: TrafficCar)        # yarışçı oyuncunun yanına geldi, teklif ediyor
signal race_finished(player_won: bool)

var road: Road
var player: PlayerCar
var density := 1.0           # hikâye bölgesine göre 0..1.5
var night := false
var cars: Array = []
var _rng := RandomNumberGenerator.new()
var _spawn_t := 0.0

# --- yarış ---
var racers_enabled := false  # serbest sürüşte açılır
var racer: TrafficCar
var race_state := ""         # "" | approach | offer | racing | done
var race_finish_z := 0.0
var _racer_t := 45.0
var _offer_t := 0.0

const RACE_LEN := 2000.0

func _ready() -> void:
	_rng.randomize()

func clear() -> void:
	for c in cars:
		(c as Node).queue_free()
	cars.clear()
	racer = null
	race_state = ""

func _pick_kind(dir: int) -> String:
	var r := _rng.randf()
	if r < 0.1: return "truck"
	if r < 0.16: return "bus"
	if r < 0.26: return "minibus"
	if r < 0.34: return "taxi"
	if r < 0.44: return "moto"
	if r < 0.5: return "tractor"
	if r < 0.53: return "combine"
	if r < 0.75: return "car2"
	return "car"

func _spawn(dir: int, z: float) -> void:
	var kind := _pick_kind(dir)
	var lx := Road.LANE_ONCOMING
	if dir == 1:
		# yavaş araçlar sağ şeritte; diğerleri bazen sol şeritte
		lx = Road.LANE_SLOW
		if kind in ["car", "car2", "taxi", "moto"] and _rng.randf() < 0.35:
			lx = Road.LANE_FAST
	for c in cars:
		var tc: TrafficCar = c
		if tc.lane == dir and absf(tc.lx_target - lx) < 1.5 and absf(tc.z - z) < (30.0 if kind != "combine" else 50.0):
			return
	var car := TrafficCar.new()
	add_child(car)
	car.setup(road, kind, dir, z, _rng, night, lx)
	if lx == Road.LANE_FAST:
		car.cruise *= 1.12
		car.speed = car.cruise
	cars.append(car)

func _lane_free(tc: TrafficCar, target_lx: float, back: float, front: float) -> bool:
	for o in cars:
		if o == tc or not is_instance_valid(o):
			continue
		var oc: TrafficCar = o
		if oc.lane != tc.lane or absf(oc.lx_target - target_lx) > 1.5:
			continue
		var d := (oc.z - tc.z) * tc.lane
		if d > -back and d < front:
			return false
	return true

func _physics_process(delta: float) -> void:
	if player == null or road == null:
		return
	var pz := player.global_position.z
	var max_cars := int(round(11.0 * density))
	_spawn_t -= delta
	if _spawn_t <= 0.0 and density > 0.01:
		_spawn_t = _rng.randf_range(1.0, 2.8) / maxf(density, 0.2)
		if cars.size() < max_cars:
			var dir := 1 if _rng.randf() < 0.6 else -1
			_spawn(dir, pz + _rng.randf_range(380.0, 480.0))
	_update_race(delta, pz)
	var p_lat := road.lateral(player.global_position)
	var p_speed := player.fwd_speed
	var alive := []
	for c in cars:
		var tc: TrafficCar = c
		if not is_instance_valid(tc):
			continue
		var dz := tc.z - pz
		var keep_far := tc == racer and race_state in ["approach", "offer", "racing"]
		if (dz < -140.0 and not keep_far) or dz > 620.0 or (tc.crashed and tc.get_meta("crash_t", 0.0) > 25.0) or dz < -400.0:
			if tc == racer:
				_end_race(true)
			tc.queue_free()
			continue
		alive.append(tc)
		if tc.crashed:
			tc.set_meta("crash_t", tc.get_meta("crash_t", 0.0) + delta)
		if tc == racer:
			continue   # yarışçı kendi mantığıyla sürer
		# takip mesafesi: aynı şeritte öndeki aracı bul
		var target := tc.cruise
		var nearest := 999.0
		var lead_speed := 0.0
		for o in cars:
			if o == tc or not is_instance_valid(o):
				continue
			var oc: TrafficCar = o
			if oc.lane != tc.lane or absf(oc.lx - tc.lx) > 1.6:
				continue
			var gap := (oc.z - tc.z) * tc.lane
			if gap > 0.0 and gap < nearest:
				nearest = gap - (oc.length + tc.length) * 0.5
				lead_speed = oc.speed
		# oyuncu aynı şeritte ve öndeyse
		var pgap := (pz - tc.z) * tc.lane
		if pgap > 0.0 and absf(p_lat - tc.lx) < 2.0 and pgap - 4.5 < nearest:
			nearest = pgap - 4.5
			lead_speed = p_speed * tc.lane
			if tc.lane == -1 and pgap < 120.0:
				tc.flash_and_honk(player.global_position)
		if nearest < 45.0:
			target = minf(target, maxf(0.0, lead_speed) * clampf(nearest / 30.0, 0.0, 1.0))
		tc.set_target_speed(target, delta)
		# şerit değiştirme (sadece oyuncu yönünde, hızlı araçlar)
		if tc.lane == 1 and not tc.crashed and not (tc.kind in ["tractor", "combine", "truck", "bus"]):
			var on_slow := tc.lx_target < -1.7
			if on_slow and nearest < 40.0 and lead_speed < tc.cruise - 3.0 and _lane_free(tc, Road.LANE_FAST, 15.0, 45.0) \
					and not (absf(p_lat - Road.LANE_FAST) < 2.0 and pz - tc.z > -18.0 and pz - tc.z < 40.0):
				tc.lx_target = Road.LANE_FAST
			elif not on_slow and _rng.randf() < delta * 0.15 and _lane_free(tc, Road.LANE_SLOW, 20.0, 60.0) \
					and not (absf(p_lat - Road.LANE_SLOW) < 2.0 and absf(pz - tc.z) < 25.0):
				tc.lx_target = Road.LANE_SLOW
		# sollama ve makas takibi
		if tc.lane == 1 and not tc.crashed:
			var ahead := dz > 1.0
			if tc.was_ahead and dz < -tc.length * 0.5 - 2.5 and not tc.overtaken:
				tc.overtaken = true
				var opp := p_lat > 1.7
				var bonus := 30 if opp else 15
				if player.speed_kmh > 90.0:
					bonus += 10
				overtake.emit(bonus, opp)
			if ahead:
				tc.was_ahead = true
		elif tc.lane == -1 and not tc.near_missed and absf(dz) < 2.0:
			var lat_gap := absf(tc.global_position.x - player.global_position.x)
			if lat_gap < 3.2 and player.speed_kmh > 60.0:
				tc.near_missed = true
				near_miss.emit(25)
	cars = alive

# ---------------- YARIŞ ----------------
func _update_race(delta: float, pz: float) -> void:
	if not racers_enabled:
		return
	match race_state:
		"", "done":
			_racer_t -= delta
			if _racer_t <= 0.0 and player.speed_kmh > 50.0 and density > 0.01:
				_racer_t = _rng.randf_range(120.0, 200.0)
				_spawn_racer(pz)
		"approach":
			var dz := racer.z - pz
			var p_lat := road.lateral(player.global_position)
			# oyuncunun yanındaki boş şeride geç
			racer.lx_target = Road.LANE_FAST if p_lat < -1.7 else Road.LANE_SLOW
			if dz < -6.0:
				racer.set_target_speed(player.fwd_speed + 7.0, delta)
			else:
				racer.set_target_speed(maxf(player.fwd_speed, 8.0), delta)
				if absf(dz) < 2.5:
					race_state = "offer"
					_offer_t = 9.0
					racer.flash_and_honk(player.global_position)
					race_offer.emit(racer)
		"offer":
			# teklif süresince oyuncunun yanında kalır; cevap gelmezse gaza basıp gider
			_offer_t -= delta
			var p_lat2 := road.lateral(player.global_position)
			racer.lx_target = Road.LANE_FAST if p_lat2 < -1.7 else Road.LANE_SLOW
			racer.set_target_speed(maxf(player.fwd_speed, 6.0) + (1.5 if racer.z < pz else 0.0), delta)
			if _offer_t <= 0.0:
				decline_race()
		"racing":
			_drive_racer(delta, pz)
			if pz >= race_finish_z or racer.z >= race_finish_z:
				race_state = "done"
				race_finished.emit(pz >= racer.z)
				racer.cruise = 30.0
		"leaving":
			racer.set_target_speed(42.0, delta)
			if racer.z - pz > 400.0:
				race_state = "done"

func _spawn_racer(pz: float) -> void:
	var car := TrafficCar.new()
	add_child(car)
	car.setup(road, "racer", 1, pz - 70.0, _rng, night, Road.LANE_FAST)
	car.speed = player.fwd_speed + 9.0
	car.cruise = _rng.randf_range(34.0, 40.0)   # yarışta ulaşacağı hız (122-144 km/s)
	cars.append(car)
	racer = car
	race_state = "approach"

func accept_race() -> void:
	if race_state != "offer" or not is_instance_valid(racer):
		return
	race_state = "racing"
	race_finish_z = player.global_position.z + RACE_LEN
	racer.set_meta("boost", 0.0)

func decline_race() -> void:
	if race_state != "offer":
		return
	race_state = "leaving"
	racer.lx_target = Road.LANE_FAST

func race_distance_left() -> Dictionary:
	if race_state != "racing" or not is_instance_valid(racer):
		return {}
	var pz := player.global_position.z
	return {"left": race_finish_z - pz, "gap": pz - racer.z}

func _drive_racer(delta: float, pz: float) -> void:
	if racer.crashed:
		return
	# önündeki araca göre şerit seçer, karşı şeride girmez
	var target := racer.cruise
	var nearest := 999.0
	var lead := 0.0
	for o in cars:
		if o == racer or not is_instance_valid(o):
			continue
		var oc: TrafficCar = o
		if oc.lane != 1 or absf(oc.lx - racer.lx) > 1.6:
			continue
		var gap := oc.z - racer.z
		if gap > 0.0 and gap < nearest:
			nearest = gap - (oc.length + racer.length) * 0.5
			lead = oc.speed
	if nearest < 55.0:
		var other := Road.LANE_SLOW if racer.lx_target > -1.7 else Road.LANE_FAST
		if _lane_free(racer, other, 10.0, 50.0):
			racer.lx_target = other
		else:
			target = minf(target, lead * clampf(nearest / 25.0, 0.3, 1.0))
	# oyuncu çok gerideyse biraz bekler, çok öndeyse zorlar (heyecan dengesi)
	var gap_p := pz - racer.z
	if gap_p < -120.0:
		target *= 0.9
	elif gap_p > 30.0:
		target *= 1.08
	racer.set_target_speed(target, delta)

func _end_race(_vanished: bool) -> void:
	if race_state == "racing":
		race_finished.emit(true)
	race_state = "done"
	racer = null

## Oyuncu bir trafik aracına çarptığında çağrılır
func on_player_hit(body: Node) -> void:
	if body is TrafficCar:
		var tc: TrafficCar = body
		if not tc.crashed:
			tc.crash()
			accident.emit(tc)
