class_name TrafficCar
extends AnimatableBody3D
## Yapay zekâ trafik aracı (otomobil, kamyon, otobüs, minibüs). Kendi şeridini izler,
## öndeki araca göre yavaşlar, oyuncuya selektör yapar/korna çalar, kazada durup dörtlü yakar.

const KINDS := {
	"car":     {"len": 4.7, "w": 1.75, "h": 1.45, "speed": [16.0, 25.0]},
	"car2":    {"len": 4.7, "w": 1.75, "h": 1.45, "speed": [18.0, 27.0]},
	"taxi":    {"len": 4.7, "w": 1.75, "h": 1.45, "speed": [17.0, 26.0]},
	"minibus": {"len": 5.6, "w": 2.0, "h": 2.3, "speed": [15.0, 21.0]},
	"bus":     {"len": 11.5, "w": 2.5, "h": 3.2, "speed": [14.0, 20.0]},
	"truck":   {"len": 9.5, "w": 2.5, "h": 3.4, "speed": [12.0, 18.0]},
	"moto":    {"len": 2.1, "w": 0.8, "h": 1.5, "speed": [21.0, 31.0]},
	"tractor": {"len": 3.9, "w": 2.0, "h": 2.7, "speed": [6.0, 9.0]},
	"combine": {"len": 8.2, "w": 3.2, "h": 3.9, "speed": [5.0, 7.5]},
	"racer":   {"len": 4.7, "w": 1.75, "h": 1.45, "speed": [30.0, 34.0]},
}

var road: Road
var kind := "car"
var lane := 1          # yön: 1 = oyuncu yönü, -1 = karşı yön
var lx := -3.4         # yol merkezine göre yanal konum (şerit)
var lx_target := -3.4  # şerit değiştirirken hedef
var z := 0.0
var speed := 20.0
var cruise := 20.0
var crashed := false
var length := 4.2
var was_ahead := true
var overtaken := false
var near_missed := false
var flash_t := 0.0
var _lights := []
var _brake_mat: StandardMaterial3D
var _sig_mat: StandardMaterial3D
var _head_mat: StandardMaterial3D
var _blink := 0.0
var _honk_cool := 0.0
var _hlight: SpotLight3D

func setup(r: Road, k: String, ln: int, start_z: float, rng: RandomNumberGenerator, night: bool, lateral := 999.0) -> void:
	road = r
	kind = k
	lane = ln
	lx = lateral if lateral < 900.0 else (Road.LANE_SLOW if ln == 1 else Road.LANE_ONCOMING)
	lx_target = lx
	z = start_z
	var d: Dictionary = KINDS[k]
	length = d.len
	cruise = rng.randf_range(d.speed[0], d.speed[1]) * (1.0 if lane == 1 else 1.12)
	speed = cruise
	sync_to_physics = true
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(d.w, d.h - 0.3, d.len)
	cs.shape = bs
	cs.position = Vector3(0, d.h * 0.5 + 0.15, 0)
	add_child(cs)
	_build_visual(d, rng, night)
	_place()

func _build_visual(d: Dictionary, rng: RandomNumberGenerator, night: bool) -> void:
	var colors := [Color(0.7, 0.7, 0.72), Color(0.08, 0.08, 0.09), Color(0.55, 0.05, 0.04), Color(0.1, 0.2, 0.45),
		Color(0.8, 0.8, 0.78), Color(0.25, 0.3, 0.2), Color(0.6, 0.45, 0.1)]
	var paint := MeshKit.mat(colors[rng.randi() % colors.size()], 0.35, 0.5)
	var dark := MeshKit.mat(Color(0.04, 0.04, 0.05), 0.6)
	var glass := MeshKit.mat(Color(0.05, 0.07, 0.09), 0.1, 0.5)
	var tire := MeshKit.mat(Color(0.03, 0.03, 0.03), 0.9)
	var L: float = d.len
	var W: float = d.w
	var H: float = d.h
	match kind:
		"car", "car2", "taxi", "racer":
			var tm := CarBody.traffic_meshes()
			var pm := StandardMaterial3D.new()
			pm.albedo_color = Color(0.85, 0.62, 0.05) if kind == "taxi" else colors[rng.randi() % colors.size()]
			if kind == "racer":
				pm.albedo_color = [Color(0.02, 0.02, 0.025), Color(0.9, 0.9, 0.92), Color(0.05, 0.2, 0.7)][rng.randi() % 3]
			pm.metallic = 0.55
			pm.roughness = 0.22
			pm.cull_mode = BaseMaterial3D.CULL_DISABLED
			var bmi := MeshInstance3D.new()
			bmi.mesh = tm.body
			bmi.material_override = pm
			bmi.position.y = 0.46
			add_child(bmi)
			var gmi := MeshInstance3D.new()
			gmi.mesh = tm.glass
			gmi.material_override = MeshKit.mat(Color(0.03, 0.04, 0.05), 0.05, 0.6)
			gmi.position.y = 0.46
			add_child(gmi)
			var chrome := MeshKit.mat(Color(0.8, 0.8, 0.82), 0.1, 1.0)
			MeshKit.box(self, Vector3(1.74, 0.17, 0.12), Vector3(0, 0.44, L * 0.5 - 0.06), dark)
			MeshKit.box(self, Vector3(1.74, 0.17, 0.12), Vector3(0, 0.44, -L * 0.5 + 0.06), dark)
			MeshKit.box(self, Vector3(0.78, 0.16, 0.03), Vector3(0, 0.71, L * 0.5 - 0.11), dark)
			MeshKit.box(self, Vector3(0.82, 0.02, 0.035), Vector3(0, 0.79, L * 0.5 - 0.11), chrome)
			MeshKit.box(self, Vector3(0.5, 0.11, 0.01), Vector3(0, 0.56, -L * 0.5 - 0.005), MeshKit.mat(Color(0.92, 0.92, 0.9), 0.5))
			if kind == "taxi":
				MeshKit.box(self, Vector3(0.6, 0.14, 0.22), Vector3(0, 1.54, -0.5), MeshKit.glow(Color(1, 0.9, 0.5), 1.5))
			if kind == "racer":   # yarışçı: çift şerit, spoyler, alçak
				var st := MeshKit.mat(Color(1, 0.55, 0.05), 0.4)
				for sx in [0.25, -0.25]:
					MeshKit.box(self, Vector3(0.14, 0.012, 1.15), Vector3(sx, 1.465, -0.52), st)    # tavan
					MeshKit.box(self, Vector3(0.14, 0.012, 1.25), Vector3(sx, 0.905, 1.55), st, Vector3(0.07, 0, 0))   # kaput
				MeshKit.box(self, Vector3(1.4, 0.03, 0.2), Vector3(0, 1.08, -L * 0.5 + 0.2), dark)
				for sx in [0.5, -0.5]:
					MeshKit.box(self, Vector3(0.04, 0.12, 0.06), Vector3(sx, 1.0, -L * 0.5 + 0.2), dark)
		"minibus":
			MeshKit.box(self, Vector3(W, 1.0, L), Vector3(0, 0.8, 0), MeshKit.mat(Color(0.85, 0.85, 0.82), 0.4, 0.3))
			MeshKit.box(self, Vector3(W - 0.05, 0.75, L - 0.6), Vector3(0, 1.7, -0.25), glass)
			MeshKit.box(self, Vector3(W, 0.1, L - 0.5), Vector3(0, 2.12, -0.25), MeshKit.mat(Color(0.85, 0.85, 0.82), 0.4, 0.3))
			MeshKit.box(self, Vector3(W + 0.01, 0.15, L - 0.2), Vector3(0, 1.15, 0), MeshKit.mat(Color(0.1, 0.3, 0.6), 0.5))
		"bus":
			var bc := MeshKit.mat(Color(0.75, 0.73, 0.65), 0.4, 0.3)
			MeshKit.box(self, Vector3(W, 1.4, L), Vector3(0, 1.1, 0), bc)
			MeshKit.box(self, Vector3(W + 0.01, 1.0, L - 1.0), Vector3(0, 2.3, -0.2), glass)
			MeshKit.box(self, Vector3(W, 0.3, L), Vector3(0, 2.95, 0), bc)
			MeshKit.box(self, Vector3(W + 0.02, 0.25, L), Vector3(0, 1.55, 0), MeshKit.mat(Color(0.5, 0.08, 0.06), 0.5))
		"truck":
			MeshKit.box(self, Vector3(W, 2.2, 2.2), Vector3(0, 1.5, L * 0.5 - 1.1), MeshKit.mat(Color(0.15, 0.25, 0.5), 0.5, 0.3))
			MeshKit.box(self, Vector3(W - 0.1, 0.8, 0.05), Vector3(0, 2.0, L * 0.5 + 0.01), glass)
			MeshKit.box(self, Vector3(W, 2.8, L - 2.5), Vector3(0, 1.95, -1.2), MeshKit.mat(Color(0.7, 0.68, 0.6), 0.8))
			MeshKit.box(self, Vector3(W - 0.2, 0.3, L), Vector3(0, 0.55, 0), dark)
		"moto":
			_build_moto(rng, dark, tire)
		"tractor":
			_build_tractor(rng, dark, tire, glass)
		"combine":
			_build_combine(dark, tire, glass)
	var small := kind in ["car", "car2", "taxi", "racer"]
	var wz := [1.3, -1.25] if small else [L * 0.5 - 0.9, -L * 0.5 + 0.9]
	if kind in ["moto", "tractor", "combine"]:
		wz = []
	var rim := MeshKit.mat(Color(0.6, 0.6, 0.62), 0.3, 0.8)
	for zz in wz:
		for sx in [-1.0, 1.0]:
			var wr := 0.3 if small else 0.5
			var wx: float = sx * (0.72 if small else W * 0.5 - 0.1)
			MeshKit.cyl(self, wr, 0.2, Vector3(wx, wr, zz), tire, Vector3(0, 0, PI / 2), 1, 14)
			MeshKit.cyl(self, wr * 0.6, 0.21, Vector3(wx, wr, zz), rim, Vector3(0, 0, PI / 2), 1, 10)
	# ışıklar
	_head_mat = StandardMaterial3D.new()
	_head_mat.albedo_color = Color(0.9, 0.9, 0.85)
	_head_mat.emission_enabled = true
	_head_mat.emission = Color(1, 0.95, 0.8)
	_head_mat.emission_energy_multiplier = 3.5 if night else 0.2
	_brake_mat = StandardMaterial3D.new()
	_brake_mat.albedo_color = Color(0.4, 0.02, 0.02)
	_brake_mat.emission_enabled = true
	_brake_mat.emission = Color(1, 0.05, 0.03)
	_brake_mat.emission_energy_multiplier = 1.5 if night else 0.2
	_sig_mat = StandardMaterial3D.new()
	_sig_mat.albedo_color = Color(0.5, 0.3, 0.02)
	_sig_mat.emission_enabled = true
	_sig_mat.emission = Color(1, 0.55, 0.05)
	_sig_mat.emission_energy_multiplier = 0.0
	var ly := 0.72 if small else 0.9
	var fz := 2.25 if small else L * 0.5 + 0.01
	var hx := 0.6
	var bx := 0.52
	match kind:
		"moto":
			ly = 1.0; fz = 0.95; hx = 0.0; bx = 0.0
		"tractor":
			ly = 1.25; fz = 1.95; hx = 0.4; bx = 0.7
		"combine":
			ly = 3.3; fz = L * 0.5 - 1.2; hx = 0.9; bx = 1.2
	for sx in ([0.0] if kind == "moto" else [-1.0, 1.0]):
		MeshKit.box(self, Vector3(0.32 if kind != "moto" else 0.16, 0.13, 0.04), Vector3(sx * hx, ly, fz), _head_mat)
		MeshKit.box(self, Vector3(0.44 if kind != "moto" else 0.12, 0.12, 0.04), Vector3(sx * bx, 0.79 if small else ly, -fz), _brake_mat)
		if kind != "moto":
			MeshKit.box(self, Vector3(0.12, 0.12, 0.06), Vector3(sx * (bx + 0.28), 0.79 if small else ly, -fz), _sig_mat)
		if night:
			var fl := Sprite3D.new()
			fl.texture = _flare_tex()
			fl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			fl.pixel_size = 0.012
			fl.modulate = Color(1, 0.95, 0.85, 0.85)
			fl.position = Vector3(sx * hx, ly, fz + 0.15)
			fl.shaded = false
			fl.no_depth_test = false
			fl.transparent = true
			add_child(fl)
			_lights.append(fl)
	if night and lane == -1 and GameState.settings.quality >= 1:
		_hlight = SpotLight3D.new()
		_hlight.position = Vector3(0, ly, fz + 0.3)
		_hlight.rotation.y = PI
		_hlight.spot_range = 45.0
		_hlight.spot_angle = 30.0
		_hlight.light_energy = 2.5
		_hlight.light_color = Color(1, 0.93, 0.8)
		add_child(_hlight)

static var _flare: Texture2D
static func _flare_tex() -> Texture2D:
	if _flare:
		return _flare
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 0.95, 0.85, 0.6))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	_flare = t
	return _flare

func get_velocity_vec() -> Vector3:
	return global_transform.basis.z * speed

func _place() -> void:
	var p := road.lane_pos(z, lx)
	var yaw := road.heading(z) + (0.0 if lane == 1 else PI)
	var b := Basis(Vector3.UP, yaw)
	if kind == "moto":   # motosiklet şerit değiştirirken hafif yatar
		b = b * Basis(Vector3.BACK, clampf((lx_target - lx) * 0.25, -0.3, 0.3) * lane)
	global_transform = Transform3D(b, p)

func set_target_speed(v: float, delta: float) -> void:
	if crashed:
		return
	var acc := 4.0 if v > speed else 9.0
	speed = move_toward(speed, v, acc * delta)
	_brake_mat.emission_energy_multiplier = 5.0 if v < speed - 0.5 or speed < cruise - 3.0 else (1.5 if _head_mat.emission_energy_multiplier > 1.0 else 0.2)

func crash() -> void:
	if crashed:
		return
	crashed = true

func flash_and_honk(player_pos: Vector3) -> void:
	if _honk_cool > 0.0:
		return
	_honk_cool = 4.0
	flash_t = 1.2
	Sfx.play_3d("horn", get_parent(), global_position, -2.0, 0.8 if kind in ["bus", "truck"] else 1.0, "Outside")

func _physics_process(delta: float) -> void:
	_honk_cool = maxf(0.0, _honk_cool - delta)
	if crashed:
		speed = move_toward(speed, 0.0, 10.0 * delta)
		_blink += delta
		_sig_mat.emission_energy_multiplier = 4.0 if fmod(_blink, 0.8) < 0.4 else 0.0
	z += speed * delta * lane
	lx = move_toward(lx, lx_target, delta * 1.6)   # şerit değiştirme (yumuşak)
	_place()
	if flash_t > 0.0:
		flash_t -= delta
		var on := fmod(flash_t, 0.3) < 0.15
		for f in _lights:
			(f as Sprite3D).pixel_size = 0.03 if on else 0.012


# ---------------- YENİ TRAFİK ARAÇLARI ----------------
func _build_moto(rng: RandomNumberGenerator, dark: Material, tire: Material) -> void:
	var col := MeshKit.mat([Color(0.7, 0.05, 0.05), Color(0.05, 0.05, 0.06), Color(0.1, 0.25, 0.6), Color(0.85, 0.85, 0.85)][rng.randi() % 4], 0.3, 0.6)
	var chrome := MeshKit.mat(Color(0.8, 0.8, 0.82), 0.1, 1.0)
	for zz in [0.72, -0.68]:
		MeshKit.cyl(self, 0.31, 0.12, Vector3(0, 0.31, zz), tire, Vector3(0, 0, PI / 2), 1, 16)
		MeshKit.cyl(self, 0.17, 0.13, Vector3(0, 0.31, zz), chrome, Vector3(0, 0, PI / 2), 1, 10)
	MeshKit.box(self, Vector3(0.3, 0.3, 0.55), Vector3(0, 0.55, 0.05), dark)               # motor
	MeshKit.box(self, Vector3(0.32, 0.2, 0.5), Vector3(0, 0.86, 0.28), col)                # depo
	MeshKit.box(self, Vector3(0.28, 0.1, 0.6), Vector3(0, 0.86, -0.25), dark)              # sele
	MeshKit.box(self, Vector3(0.22, 0.12, 0.45), Vector3(0, 0.72, -0.6), col, Vector3(0.25, 0, 0))
	MeshKit.beam(self, Vector3(0, 0.35, 0.72), Vector3(0, 1.0, 0.55), 0.05, 0.05, chrome)   # ön amortisör
	MeshKit.box(self, Vector3(0.7, 0.03, 0.03), Vector3(0, 1.05, 0.5), chrome)              # gidon
	MeshKit.cyl(self, 0.05, 0.5, Vector3(0.12, 0.35, -0.5), chrome, Vector3(PI / 2, 0, 0), 1, 8)  # egzoz
	# sürücü
	var jacket := MeshKit.mat(Color(0.08, 0.08, 0.1), 0.8)
	var jeans := MeshKit.mat(Color(0.12, 0.15, 0.25), 0.9)
	MeshKit.box(self, Vector3(0.38, 0.55, 0.26), Vector3(0, 1.22, -0.12), jacket, Vector3(0.45, 0, 0))
	for sx in [0.14, -0.14]:
		MeshKit.box(self, Vector3(0.13, 0.13, 0.5), Vector3(sx, 0.92, 0.0), jeans)
		MeshKit.box(self, Vector3(0.12, 0.42, 0.13), Vector3(sx, 0.68, 0.25), jeans)
		MeshKit.beam(self, Vector3(sx * 1.4, 1.38, 0.0), Vector3(sx * 2.4, 1.07, 0.47), 0.09, 0.09, jacket)
	MeshKit.sphere(self, 0.15, Vector3(0, 1.58, 0.1), MeshKit.mat([Color(0.9, 0.9, 0.9), Color(0.05, 0.05, 0.05), Color(0.7, 0.05, 0.05)][rng.randi() % 3], 0.2, 0.3))
	MeshKit.box(self, Vector3(0.2, 0.08, 0.04), Vector3(0, 1.58, 0.24), MeshKit.mat(Color(0.02, 0.02, 0.03), 0.05, 0.5))

func _build_tractor(rng: RandomNumberGenerator, dark: Material, tire: Material, glass: Material) -> void:
	var col := MeshKit.mat([Color(0.75, 0.12, 0.06), Color(0.15, 0.4, 0.15), Color(0.2, 0.35, 0.6), Color(0.85, 0.45, 0.05)][rng.randi() % 4], 0.45, 0.2)
	var rim := MeshKit.mat(Color(0.85, 0.75, 0.2), 0.5)
	for sx in [1.0, -1.0]:
		MeshKit.cyl(self, 0.75, 0.45, Vector3(0.78 * sx, 0.75, -0.95), tire, Vector3(0, 0, PI / 2), 1, 20)   # büyük arka tekerlek
		MeshKit.cyl(self, 0.45, 0.46, Vector3(0.78 * sx, 0.75, -0.95), rim, Vector3(0, 0, PI / 2), 1, 12)
		MeshKit.cyl(self, 0.42, 0.28, Vector3(0.7 * sx, 0.42, 1.25), tire, Vector3(0, 0, PI / 2), 1, 16)     # ön tekerlek
		MeshKit.cyl(self, 0.24, 0.29, Vector3(0.7 * sx, 0.42, 1.25), rim, Vector3(0, 0, PI / 2), 1, 10)
		MeshKit.box(self, Vector3(0.5, 0.06, 1.2), Vector3(0.78 * sx, 1.55, -0.95), col)                   # çamurluk
	MeshKit.box(self, Vector3(0.75, 0.7, 1.9), Vector3(0, 1.05, 0.85), col)                                 # motor kaputu
	MeshKit.box(self, Vector3(0.7, 0.5, 0.04), Vector3(0, 1.0, 1.81), dark)                                  # ızgara
	MeshKit.box(self, Vector3(0.9, 0.6, 1.0), Vector3(0, 0.95, -0.7), dark)                                  # şanzıman
	MeshKit.cyl(self, 0.06, 0.9, Vector3(0.25, 1.75, 1.3), dark, Vector3.ZERO, 1, 8)                         # egzoz
	# kabin (çerçeve + cam)
	for sx in [0.55, -0.55]:
		for zz in [-0.15, -1.25]:
			MeshKit.box(self, Vector3(0.06, 1.3, 0.06), Vector3(sx, 2.0, zz), dark)
	MeshKit.box(self, Vector3(1.25, 0.08, 1.25), Vector3(0, 2.68, -0.7), col)                                # tavan
	MeshKit.box(self, Vector3(1.05, 0.9, 0.03), Vector3(0, 2.05, -0.15), glass)                              # ön cam
	MeshKit.box(self, Vector3(0.45, 0.1, 0.45), Vector3(0, 1.45, -0.8), dark)                                # koltuk
	MeshKit.box(self, Vector3(0.36, 0.5, 0.24), Vector3(0, 1.78, -0.8), MeshKit.mat(Color(0.25, 0.22, 0.2), 0.9))   # sürücü
	MeshKit.sphere(self, 0.13, Vector3(0, 2.18, -0.78), MeshKit.mat(Color(0.75, 0.6, 0.48), 0.8))
	MeshKit.box(self, Vector3(1.2, 0.08, 0.6), Vector3(0, 0.6, -1.75), dark)                                 # arka bağlantı
	# turuncu tepe lambası
	MeshKit.box(self, Vector3(0.12, 0.1, 0.12), Vector3(0.45, 2.77, -0.2), MeshKit.glow(Color(1, 0.5, 0.05), 2.0))

func _build_combine(dark: Material, tire: Material, glass: Material) -> void:
	var col := MeshKit.mat(Color(0.2, 0.45, 0.15), 0.5, 0.2)
	var col2 := MeshKit.mat(Color(0.85, 0.75, 0.15), 0.5)
	var L: float = length
	for sx in [1.0, -1.0]:
		MeshKit.cyl(self, 0.85, 0.6, Vector3(1.15 * sx, 0.85, 1.4), tire, Vector3(0, 0, PI / 2), 1, 20)
		MeshKit.cyl(self, 0.5, 0.61, Vector3(1.15 * sx, 0.85, 1.4), col2, Vector3(0, 0, PI / 2), 1, 12)
		MeshKit.cyl(self, 0.55, 0.4, Vector3(1.0 * sx, 0.55, -2.4), tire, Vector3(0, 0, PI / 2), 1, 16)
	MeshKit.box(self, Vector3(2.2, 2.0, 5.2), Vector3(0, 2.0, -0.6), col)                       # gövde
	MeshKit.box(self, Vector3(2.0, 0.9, 2.2), Vector3(0, 3.45, -1.4), col)                      # tahıl deposu
	# kabin
	MeshKit.box(self, Vector3(1.6, 1.3, 1.4), Vector3(0, 3.45, 1.4), glass)
	MeshKit.box(self, Vector3(1.7, 0.12, 1.5), Vector3(0, 4.15, 1.4), col)
	MeshKit.box(self, Vector3(0.12, 0.1, 0.12), Vector3(0.6, 4.27, 1.1), MeshKit.glow(Color(1, 0.5, 0.05), 2.0))
	# ön tabla (biçme başlığı) – geniş
	MeshKit.box(self, Vector3(3.2, 0.7, 1.2), Vector3(0, 0.75, L * 0.5 - 0.6), col2)
	MeshKit.cyl(self, 0.32, 3.0, Vector3(0, 0.95, L * 0.5 - 0.5), col2, Vector3(0, 0, PI / 2), 1, 10)   # döner tambur
	for i in 9:
		MeshKit.box(self, Vector3(0.03, 0.02, 0.4), Vector3(-1.5 + i * 0.375, 0.42, L * 0.5 + 0.05), dark)   # bıçak parmakları
	MeshKit.box(self, Vector3(1.0, 0.8, 1.2), Vector3(0, 1.3, L * 0.5 - 1.6), dark)            # besleyici
	# boşaltma borusu (geri katlanmış)
	MeshKit.beam(self, Vector3(1.0, 3.6, -1.4), Vector3(1.05, 3.9, -3.4), 0.25, 0.25, col)
	MeshKit.box(self, Vector3(0.12, 0.12, 0.6), Vector3(0.3, 4.2, -0.4), dark)                 # egzoz
