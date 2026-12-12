class_name Traffic
extends Node3D
## Trafik yöneticisi: oyuncunun önünde aynı yönde ve karşı yönde araçlar üretir,
## takip mesafesi yapay zekâsı, sollama / makas / karşı şerit bonusu, kazalar ve kurallar.

signal overtake(bonus: int, opposite: bool)
signal near_miss(bonus: int)
signal accident(car: TrafficCar)

var road: Road
var player: PlayerCar
var density := 1.0           # hikâye bölgesine göre 0..1.5
var night := false
var cars: Array = []
var _rng := RandomNumberGenerator.new()
var _spawn_t := 0.0

func _ready() -> void:
	_rng.randomize()

func clear() -> void:
	for c in cars:
		(c as Node).queue_free()
	cars.clear()

func _spawn(lane: int, z: float) -> void:
	var r := _rng.randf()
	var kind := "car"
	if r < 0.12:
		kind = "truck"
	elif r < 0.2:
		kind = "bus"
	elif r < 0.32:
		kind = "minibus"
	elif r < 0.42:
		kind = "taxi"
	elif r < 0.7:
		kind = "car2"
	for c in cars:
		var tc: TrafficCar = c
		if tc.lane == lane and absf(tc.z - z) < 30.0:
			return
	var car := TrafficCar.new()
	add_child(car)
	car.setup(road, kind, lane, z, _rng, night)
	cars.append(car)

func _physics_process(delta: float) -> void:
	if player == null or road == null:
		return
	var pz := player.global_position.z
	var max_cars := int(round(9.0 * density))
	_spawn_t -= delta
	if _spawn_t <= 0.0 and density > 0.01:
		_spawn_t = _rng.randf_range(1.2, 3.2) / maxf(density, 0.2)
		if cars.size() < max_cars:
			var lane := 1 if _rng.randf() < 0.55 else -1
			_spawn(lane, pz + _rng.randf_range(380.0, 480.0))
	var p_lat := road.lateral(player.global_position)
	var p_lane := -1 if p_lat > 0.3 else 1
	var p_speed := player.fwd_speed
	var alive := []
	for c in cars:
		var tc: TrafficCar = c
		if not is_instance_valid(tc):
			continue
		var dz := tc.z - pz
		if dz < -140.0 or dz > 620.0 or (tc.crashed and tc.get_meta("crash_t", 0.0) > 25.0):
			tc.queue_free()
			continue
		alive.append(tc)
		if tc.crashed:
			tc.set_meta("crash_t", tc.get_meta("crash_t", 0.0) + delta)
		# takip mesafesi: aynı şeritte öndeki aracı bul
		var target := tc.cruise
		var nearest := 999.0
		var lead_speed := 0.0
		for o in cars:
			if o == tc or not is_instance_valid(o):
				continue
			var oc: TrafficCar = o
			if oc.lane != tc.lane:
				continue
			var gap := (oc.z - tc.z) * tc.lane
			if gap > 0.0 and gap < nearest:
				nearest = gap - (oc.length + tc.length) * 0.5
				lead_speed = oc.speed
		# oyuncu aynı şeritte ve öndeyse
		var pgap := (pz - tc.z) * tc.lane
		if pgap > 0.0 and absf(p_lat - (-1.8 if tc.lane == 1 else 1.8)) < 2.2 and pgap < nearest:
			nearest = pgap - 4.5
			lead_speed = p_speed * tc.lane
			if tc.lane == -1 and pgap < 120.0:
				tc.flash_and_honk(player.global_position)
		if nearest < 45.0:
			target = minf(target, maxf(0.0, lead_speed) * clampf(nearest / 30.0, 0.0, 1.0))
		tc.set_target_speed(target, delta)
		# sollama ve makas takibi
		if tc.lane == 1 and not tc.crashed:
			var ahead := dz > 1.0
			if tc.was_ahead and dz < -tc.length * 0.5 - 2.5 and not tc.overtaken:
				tc.overtaken = true
				var opp := p_lat > 0.6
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

## Oyuncu bir trafik aracına çarptığında çağrılır
func on_player_hit(body: Node) -> void:
	if body is TrafficCar:
		var tc: TrafficCar = body
		if not tc.crashed:
			tc.crash()
			accident.emit(tc)
