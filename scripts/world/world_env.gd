class_name WorldEnv
extends Node3D
## Dinamik gündüz/gece ve hava durumu: güneş/ay, gökyüzü renkleri, sis, yağmur, şiddetli yağmur,
## fırtına (şimşek + gök gürültüsü), kar. Hava sürüşü etkiler (tutuş, görüş, cam).

signal lightning

const WEATHERS := ["clear", "cloudy", "rain", "heavy_rain", "fog", "storm", "snow"]

var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var hour := 19.5
var time_speed := 0.0          # oyun saati / gerçek saniye
var weather := "clear"
var target := {"rain": 0.0, "fog": 0.0, "cloud": 0.1, "snow": 0.0, "storm": 0.0}
var cur := {"rain": 0.0, "fog": 0.0, "cloud": 0.1, "snow": 0.0, "storm": 0.0}
var extra_fog := 0.0           # hikâye/korku: ek sis
var darkness := 0.0            # korku: ek karanlık
var follow: Node3D
var rain_fx: CPUParticles3D
var snow_fx: CPUParticles3D
var _flash := 0.0
var _thunder_t := 8.0
var quality := 1
var moon_disk: MeshInstance3D
var moon_halo: Sprite3D

func _ready() -> void:
	quality = int(GameState.settings.quality)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.42, 0.5)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.25
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.003
	env.fog_sky_affect = 0.85
	env.glow_enabled = quality >= 1
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = quality >= 1
	sun.directional_shadow_max_distance = 60.0
	sun.light_color = Color(1.0, 0.93, 0.82)
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.62, 0.85)
	moon.shadow_enabled = false
	moon.rotation = Vector3(deg_to_rad(-16), deg_to_rad(12), 0)
	add_child(moon)
	_make_particles()
	# ay: parlayan disk + hale
	moon_disk = MeshInstance3D.new()
	moon_disk.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var sm := SphereMesh.new()
	sm.radius = 14.0
	sm.height = 28.0
	moon_disk.mesh = sm
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(2.4, 2.4, 2.3)
	mm.disable_fog = true
	moon_disk.material_override = mm
	add_child(moon_disk)
	moon_halo = Sprite3D.new()
	moon_halo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var g := Gradient.new()
	g.set_color(0, Color(0.75, 0.82, 1.0, 0.55))
	g.set_color(1, Color(0.5, 0.6, 0.9, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	moon_halo.texture = gt
	moon_halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	moon_halo.pixel_size = 1.3
	moon_halo.shaded = false
	moon_halo.transparent = true
	moon_halo.fixed_size = false
	add_child(moon_halo)

func _make_particles() -> void:
	rain_fx = CPUParticles3D.new()
	rain_fx.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	rain_fx.amount = [250, 600, 1100][quality]
	rain_fx.lifetime = 0.9
	rain_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_fx.emission_box_extents = Vector3(16, 1, 22)
	rain_fx.direction = Vector3(0, -1, 0)
	rain_fx.spread = 4
	rain_fx.gravity = Vector3(0, -30, 0)
	rain_fx.initial_velocity_min = 12
	rain_fx.initial_velocity_max = 16
	rain_fx.local_coords = false
	var rm := BoxMesh.new()
	rm.size = Vector3(0.015, 0.55, 0.015)
	rm.material = MeshKit.unshaded(Color(0.75, 0.8, 0.9, 0.35))
	rain_fx.mesh = rm
	rain_fx.emitting = false
	add_child(rain_fx)
	snow_fx = CPUParticles3D.new()
	snow_fx.amount = [200, 450, 800][quality]
	snow_fx.lifetime = 3.5
	snow_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow_fx.emission_box_extents = Vector3(18, 1, 26)
	snow_fx.gravity = Vector3(0, -2.2, 0)
	snow_fx.direction = Vector3(0.3, -1, 0)
	snow_fx.spread = 30
	snow_fx.initial_velocity_min = 0.5
	snow_fx.initial_velocity_max = 1.5
	snow_fx.local_coords = false
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	sm.radial_segments = 4
	sm.rings = 2
	sm.material = MeshKit.unshaded(Color(1, 1, 1, 0.9))
	snow_fx.mesh = sm
	snow_fx.emitting = false
	add_child(snow_fx)

func set_weather(w: String, instant := false) -> void:
	weather = w
	match w:
		"clear": target = {"rain": 0.0, "fog": 0.0, "cloud": 0.1, "snow": 0.0, "storm": 0.0}
		"cloudy": target = {"rain": 0.0, "fog": 0.1, "cloud": 0.8, "snow": 0.0, "storm": 0.0}
		"rain": target = {"rain": 0.55, "fog": 0.25, "cloud": 0.9, "snow": 0.0, "storm": 0.0}
		"heavy_rain": target = {"rain": 1.0, "fog": 0.45, "cloud": 1.0, "snow": 0.0, "storm": 0.0}
		"fog": target = {"rain": 0.0, "fog": 1.0, "cloud": 0.7, "snow": 0.0, "storm": 0.0}
		"storm": target = {"rain": 1.0, "fog": 0.35, "cloud": 1.0, "snow": 0.0, "storm": 1.0}
		"snow": target = {"rain": 0.0, "fog": 0.4, "cloud": 0.9, "snow": 1.0, "storm": 0.0}
	if instant:
		cur = target.duplicate()

## 0 = gündüz, 1 = tam gece
func night_factor() -> float:
	var elev := sun_elevation()
	return clampf(1.0 - (elev + 4.0) / 14.0, 0.0, 1.0)

func sun_elevation() -> float:
	# 06:00 doğar, 12:00 tepe, 18:00 batar (derece)
	return sin((hour - 6.0) / 24.0 * TAU) * 62.0

func grip_factor() -> float:
	return 1.0 - cur.rain * 0.4 - cur.snow * 0.55

func _process(delta: float) -> void:
	hour = fposmod(hour + time_speed * delta, 24.0)
	for k in cur.keys():
		cur[k] = move_toward(cur[k], target[k], delta * 0.08)
	var n := night_factor()
	var elev := sun_elevation()
	sun.rotation = Vector3(deg_to_rad(-maxf(elev, -10.0)), deg_to_rad(hour * 15.0 - 90.0), 0)
	var day_k := clampf(elev / 20.0, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(elev - 2.0) / 12.0, 0.0, 1.0)
	sun.light_energy = (day_k * 1.15 + dusk * 0.25) * (1.0 - cur.cloud * 0.55)
	sun.visible = sun.light_energy > 0.02
	sun.light_color = Color(1.0, 0.93, 0.82).lerp(Color(1.0, 0.55, 0.3), dusk * (1.0 - day_k))
	moon.light_energy = n * 0.22 * (1.0 - cur.cloud * 0.6) * (1.0 - darkness)
	var top_day := Color(0.28, 0.45, 0.75).lerp(Color(0.4, 0.43, 0.48), cur.cloud)
	var hor_day := Color(0.65, 0.72, 0.8).lerp(Color(0.58, 0.6, 0.62), cur.cloud)
	var top_night := Color(0.02, 0.025, 0.05)
	var hor_night := Color(0.05, 0.06, 0.09)
	var top := top_day.lerp(top_night, n)
	var hor := hor_day.lerp(hor_night, n).lerp(Color(0.75, 0.38, 0.2), dusk * 0.6 * (1.0 - cur.cloud))
	if _flash > 0.0:
		top = top.lerp(Color(0.7, 0.75, 0.9), _flash)
		hor = hor.lerp(Color(0.8, 0.82, 0.95), _flash)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor * 0.8
	sky_mat.ground_bottom_color = hor * 0.3
	sky_mat.sun_angle_max = 30.0
	sky_mat.sky_energy_multiplier = 1.0 - darkness * 0.8
	env.ambient_light_color = top.lerp(hor, 0.5).lerp(Color(0.25, 0.3, 0.45), n * 0.6)
	env.ambient_light_energy = lerpf(0.8, 0.55, n) * (1.0 - darkness * 0.7) + _flash * 1.5
	var fog_base := lerpf(0.0007, 0.006, n)
	var fog_amt := clampf(cur.fog + extra_fog, 0.0, 1.5)
	env.fog_density = fog_base + fog_amt * 0.028 + cur.rain * 0.006 + cur.snow * 0.01
	env.fog_light_color = hor.lerp(Color(0.5, 0.52, 0.55), fog_amt * (1.0 - n) * 0.6)
	if n > 0.5:
		env.fog_light_color = hor_night.lerp(Color(0.05, 0.055, 0.065), fog_amt)
	env.fog_light_energy = 1.0
	# ay konumu: ay ışığının ters yönünde, oyuncuyu takip eder
	if follow and moon_disk:
		var dir := -moon.global_transform.basis.z
		var mp := follow.global_position - dir * 650.0
		moon_disk.global_position = mp
		moon_halo.global_position = mp + dir * 5.0
		var vis: bool = n > 0.35 and cur.cloud < 0.95
		moon_disk.visible = vis
		moon_halo.visible = vis
		moon_halo.modulate.a = (1.0 - cur.fog * 0.6) * (1.0 - darkness)
	# parçacıklar
	if follow:
		var p := follow.global_position
		var fwd := follow.global_transform.basis.z
		rain_fx.global_position = p + Vector3(0, 9, 0) + fwd * 6.0
		snow_fx.global_position = p + Vector3(0, 9, 0) + fwd * 6.0
	rain_fx.emitting = cur.rain > 0.08
	snow_fx.emitting = cur.snow > 0.08
	# fırtına: şimşek
	_flash = maxf(0.0, _flash - delta * 3.5)
	if cur.storm > 0.5:
		_thunder_t -= delta
		if _thunder_t <= 0.0:
			_thunder_t = randf_range(7.0, 18.0)
			strike()

func strike() -> void:
	_flash = 1.0
	lightning.emit()
	var d := randf_range(0.3, 2.0)
	await get_tree().create_timer(d).timeout
	Sfx.play("thunder", -2.0 - d * 3.0, randf_range(0.85, 1.1), "Outside")
