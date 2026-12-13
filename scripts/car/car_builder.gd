class_name CarBuilder
extends RefCounted
## Oyuncu aracının (eski 1.6 sedan "Kartal") dış gövdesini ve detaylı iç mekânını kurar.
## Araç yerel ekseni: +Z ileri, +Y yukarı, sürücü +X (sol) tarafta. Orijin ≈ tekerlek göbeği yüksekliği.
## Hareketli/etkileşimli parçaların referansları bir sözlükte döndürülür.

const DRIVER_X := 0.37
const EYE := Vector3(0.37, 0.74, -0.33)

static func build(root: Node3D, paint: Color) -> Dictionary:
	var r := {}
	var body := MeshKit.mat(paint, 0.32, 0.55)
	r["paint_mat"] = body
	var dark := MeshKit.mat(Color(0.05, 0.05, 0.055), 0.6)
	var trim := MeshKit.mat(Color(0.06, 0.06, 0.065), 0.6)
	var plastic := MeshKit.mat(Color(0.035, 0.035, 0.038), 0.45)
	var fabric := MeshKit.mat(Color(0.045, 0.045, 0.05), 0.9)
	var fabric2 := MeshKit.mat(Color(0.07, 0.07, 0.075), 0.85)
	var headliner := MeshKit.mat(Color(0.16, 0.16, 0.17), 0.95)
	var chrome := MeshKit.mat(Color(0.8, 0.8, 0.82), 0.12, 1.0)
	var rubber := MeshKit.mat(Color(0.03, 0.03, 0.03), 0.9)
	var SH := MeshKit.L_SHELL

	# ---------------- DIŞ GÖVDE (kavisli loft kaporta) ----------------
	var bd: Dictionary = CarBody.build(root, paint)
	body = bd.paint_mat
	r["paint_mat"] = body
	r["headlight_meshes"] = [bd.hl_l, bd.hl_r]
	var rz := -CarBody.lr() - 0.005
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.4, 0.02, 0.02)
	tail_mat.metallic = 0.3
	tail_mat.roughness = 0.1
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1, 0.05, 0.03)
	tail_mat.emission_energy_multiplier = 0.0
	r["tail_mat"] = tail_mat
	MeshKit.box(root, Vector3(1.5, 0.15, 0.035), Vector3(0, 0.33, rz), MeshKit.mat(Color(0.02, 0.02, 0.02), 0.3), Vector3.ZERO, SH)
	for sx in [1.0, -1.0]:
		MeshKit.box(root, Vector3(0.44, 0.13, 0.03), Vector3(0.52 * sx, 0.33, rz - 0.006), tail_mat, Vector3.ZERO, SH)
		MeshKit.box(root, Vector3(0.45, 0.008, 0.035), Vector3(0.52 * sx, 0.4, rz - 0.006), chrome, Vector3.ZERO, SH)
	var rev_mat := StandardMaterial3D.new()
	rev_mat.albedo_color = Color(0.7, 0.7, 0.7)
	rev_mat.emission_enabled = true
	rev_mat.emission = Color(1, 1, 1)
	rev_mat.emission_energy_multiplier = 0.0
	r["reverse_mat"] = rev_mat
	MeshKit.box(root, Vector3(0.1, 0.1, 0.03), Vector3(0.2, 0.33, rz - 0.008), rev_mat, Vector3.ZERO, SH)
	MeshKit.box(root, Vector3(0.1, 0.1, 0.03), Vector3(-0.2, 0.33, rz - 0.008), rev_mat, Vector3.ZERO, SH)
	var sig := {}
	for side in ["left", "right"]:
		var sx := 1.0 if side == "left" else -1.0
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.32, 0.02)
		m.emission_enabled = true
		m.emission = Color(1, 0.55, 0.05)
		m.emission_energy_multiplier = 0.0
		sig[side] = m
		MeshKit.box(root, Vector3(0.1, 0.135, 0.03), Vector3((float(CarBody.M.hw) - 0.03) * sx, clampf(float(CarBody.M.nose) - 0.13, 0.2, 0.4), CarBody.lf() - 0.02), m, Vector3.ZERO, SH)
		MeshKit.box(root, Vector3(0.12, 0.13, 0.03), Vector3(0.8 * sx, 0.33, rz - 0.01), m, Vector3.ZERO, SH)
		MeshKit.box(root, Vector3(0.015, 0.035, 0.09), Vector3(0.88 * sx, 0.3, 1.75), m, Vector3.ZERO, SH)
	r["signal_mats"] = sig
	# Plakalar
	var plate_mat := MeshKit.mat(Color(0.92, 0.92, 0.9), 0.5)
	var plate_blue := MeshKit.mat(Color(0.05, 0.15, 0.6), 0.5)
	for zz in [CarBody.lf() + 0.13, -CarBody.lr() - 0.13]:
		var fy := 0.1 if zz < 0 else -0.02
		MeshKit.box(root, Vector3(0.52, 0.11, 0.01), Vector3(0, fy, zz), plate_mat, Vector3.ZERO, SH)
		MeshKit.box(root, Vector3(0.05, 0.11, 0.012), Vector3(-0.235 if zz > 0 else 0.235, fy, zz), plate_blue, Vector3.ZERO, SH)
		var lbl := Label3D.new()
		lbl.text = "48 KY 994"
		lbl.font_size = 64
		lbl.pixel_size = 0.0013
		lbl.modulate = Color(0.05, 0.05, 0.05)
		lbl.position = Vector3(0.02 if zz > 0 else -0.02, fy, zz + (0.008 if zz > 0 else -0.008))
		lbl.rotation.y = 0.0 if zz > 0 else PI
		lbl.layers = SH
		root.add_child(lbl)
	# Yan aynalar (gövde rengi, kavisli) – sürücü kamerasında görünür
	r["side_mirror_glass"] = {}
	for side in ["left", "right"]:
		var sx := 1.0 if side == "left" else -1.0
		MeshKit.beam(root, Vector3(0.8 * sx, 0.5, 0.68), Vector3(0.9 * sx, 0.52, 0.71), 0.03, 0.05, dark)
		var hs := MeshKit.sphere(root, 0.1, Vector3(0.96 * sx, 0.52, 0.73), body, MeshKit.L_WORLD | SH, Vector3(1.0, 0.6, 0.45))
		var g := MeshKit.quad(root, Vector2(0.17, 0.1), Vector3(0.96 * sx, 0.52, 0.688), MeshKit.mat(Color(0.2, 0.22, 0.25), 0.1, 0.8), Vector3(0, PI + 0.18 * sx, 0))
		r["side_mirror_glass"][side] = g


	# ---------------- CAMLAR VE DİREKLER ----------------
	var ws_mat := ShaderMaterial.new()
	ws_mat.shader = load("res://shaders/windshield.gdshader")
	r["windshield_mat"] = ws_mat
	MeshKit.poly(root, PackedVector3Array([Vector3(0.74, 0.465, 0.79), Vector3(-0.74, 0.465, 0.79), Vector3(-0.65, 0.94, 0.08), Vector3(0.65, 0.94, 0.08)]), ws_mat)
	var gl := MeshKit.glass()
	var glass_tint: Color = [Color(0.55, 0.65, 0.7, 0.18), Color(0.1, 0.12, 0.13, 0.55), Color(0.02, 0.02, 0.03, 0.8)][clampi(GameState.tint, 0, 2)]
	var gl_t := MeshKit.glass(glass_tint)
	var cr := float(CarBody.M.cabin_r)
	var rgb := CarBody.rear_glass_bottom()
	var rh := float(CarBody.M.roof_h) - 1.0
	MeshKit.poly(root, PackedVector3Array([Vector3(-0.74, rgb.y, rgb.x), Vector3(0.74, rgb.y, rgb.x), Vector3(0.65, 0.935 + rh, cr), Vector3(-0.65, 0.935 + rh, cr)]), gl_t)
	# sürücü camı (açılır) ayrı düğümde
	var win := Node3D.new()
	root.add_child(win)
	r["driver_window"] = win
	MeshKit.poly(win, PackedVector3Array([Vector3(0.81, 0.47, 0.74), Vector3(0.81, 0.47, -0.36), Vector3(0.73, 0.93, -0.36), Vector3(0.73, 0.93, 0.1)]), gl)
	MeshKit.poly(root, PackedVector3Array([Vector3(-0.81, 0.47, 0.74), Vector3(-0.81, 0.47, -0.36), Vector3(-0.73, 0.93, -0.36), Vector3(-0.73, 0.93, 0.1)]), gl)
	for sx in [1.0, -1.0]:
		var sb := rgb.x + 0.08 if CarBody.style() == "sedan" else maxf(rgb.x + 0.1, cr - 0.3)
		MeshKit.poly(root, PackedVector3Array([Vector3(0.81 * sx, 0.47, -0.4), Vector3(0.81 * sx, 0.47, sb), Vector3(0.73 * sx, 0.9 + rh, cr + 0.02), Vector3(0.73 * sx, 0.93 + rh, -0.4)]), gl_t)
		MeshKit.beam(root, Vector3(0.77 * sx, 0.46, 0.79), Vector3(0.68 * sx, 0.95, 0.07), 0.05, 0.07, dark)   # A direği
		MeshKit.beam(root, Vector3(0.82 * sx, 0.46, -0.38), Vector3(0.74 * sx, 0.95, -0.38), 0.06, 0.08, dark)  # B direği
		MeshKit.beam(root, Vector3(0.79 * sx, rgb.y - 0.02, rgb.x + 0.02), Vector3(0.69 * sx, 0.95 + rh, cr + 0.02), 0.1, 0.08, body)    # C direği
		MeshKit.box(root, Vector3(0.05, 0.035, 0.08 - cr), Vector3(0.71 * sx, 0.94 + rh, (0.08 + cr) * 0.5), dark)                    # tavan rayı
	MeshKit.box(root, Vector3(1.4, 0.04, 0.06), Vector3(0, 0.955, 0.06), trim)
	MeshKit.box(root, Vector3(1.4, 0.04, 0.06), Vector3(0, 0.955 + rh, cr), trim)
	MeshKit.box(root, Vector3(1.5, 0.035, 1.24), Vector3(0, 0.95, -0.53), headliner)                           # tavan döşemesi

	# ---------------- İÇ MEKÂN ----------------
	MeshKit.box(root, Vector3(1.56, 0.03, 3.1), Vector3(0, -0.13, -0.3), MeshKit.mat(Color(0.09, 0.08, 0.08), 1.0))     # halı
	MeshKit.box(root, Vector3(1.56, 0.25, 0.42), Vector3(0, 0.28, 0.66), plastic)                                    # torpido gövde
	MeshKit.box(root, Vector3(1.52, 0.05, 0.32), Vector3(0, 0.41, 0.72), MeshKit.mat(Color(0.06, 0.055, 0.055), 0.85), Vector3(-0.12, 0, 0))
	MeshKit.box(root, Vector3(1.5, 0.3, 0.06), Vector3(0, 0.0, 0.85), plastic)                                       # alt panel
	MeshKit.box(root, Vector3(0.6, 0.08, 0.3), Vector3(-0.42, 0.18, 0.5), trim)                                     # torpido kapağı
	MeshKit.box(root, Vector3(0.46, 0.012, 0.1), Vector3(DRIVER_X, 0.588, 0.49), plastic)     # gösterge siperi (ince, göstergeyi kapatmaz)
	MeshKit.box(root, Vector3(0.46, 0.23, 0.04), Vector3(DRIVER_X, 0.47, 0.5), dark)                                # gösterge arka paneli
	MeshKit.box(root, Vector3(0.3, 0.36, 0.5), Vector3(0, 0.08, 0.46), trim)                                        # orta konsol
	MeshKit.box(root, Vector3(0.24, 0.16, 1.0), Vector3(0, -0.05, -0.2), trim)                                      # tünel
	for vx in [0.68, 0.1, -0.1, -0.68]:                                                                        # havalandırma ızgaraları
		MeshKit.box(root, Vector3(0.12, 0.06, 0.02), Vector3(vx, 0.36, 0.445), dark)
	# Gösterge paneli ekranı (SubViewport)
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 256)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cl := Control.new()
	cl.set_script(load("res://scripts/car/cluster.gd"))
	cl.size = Vector2(512, 256)
	vp.add_child(cl)
	root.add_child(vp)
	r["cluster"] = cl
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_texture = vp.get_texture()
	r["cluster_mat"] = cm
	MeshKit.quad(root, Vector2(0.42, 0.21), Vector3(DRIVER_X, 0.475, 0.44), cm, Vector3(-0.2, PI, 0))
	# Direksiyon
	MeshKit.cyl(root, 0.035, 0.32, Vector3(DRIVER_X, 0.34, 0.42), plastic, Vector3(deg_to_rad(64), 0, 0))
	var wheel_pivot := Node3D.new()
	wheel_pivot.position = Vector3(DRIVER_X, 0.33, 0.3)
	wheel_pivot.rotation.x = deg_to_rad(-64)
	root.add_child(wheel_pivot)
	var wheel := Node3D.new()
	wheel_pivot.add_child(wheel)
	r["steering_wheel"] = wheel
	var leather := MeshKit.mat(Color(0.07, 0.06, 0.055), 0.7)
	MeshKit.torus(wheel, 0.15, 0.18, Vector3.ZERO, leather)
	MeshKit.cyl(wheel, 0.06, 0.05, Vector3(0, 0.0, 0), plastic)
	MeshKit.box(wheel, Vector3(0.09, 0.03, 0.05), Vector3(0, 0.03, 0), MeshKit.mat(Color(0.5, 0.5, 0.5), 0.3, 0.8))
	MeshKit.box(wheel, Vector3(0.31, 0.025, 0.04), Vector3(0, -0.01, 0.02), plastic)
	MeshKit.box(wheel, Vector3(0.04, 0.025, 0.16), Vector3(0, -0.01, 0.09), plastic)
	MeshKit.box(wheel, Vector3(0.03, 0.03, 0.05), Vector3(0, 0.0, -0.155), MeshKit.mat(Color(0.6, 0.6, 0.6), 0.4, 0.6))  # orta işaret
	# Sürücünün elleri ve kolları (direksiyonu tutar, direksiyonla döner)
	var skin := MeshKit.mat(Color(0.62, 0.45, 0.34), 0.7)
	var sleeve := MeshKit.mat(Color(0.09, 0.08, 0.075), 0.9)
	var arms := []
	for sx in [1.0, -1.0]:
		var hand := Node3D.new()
		hand.position = Vector3(0.165 * sx, 0.0, 0.0)
		wheel.add_child(hand)
		MeshKit.sphere(hand, 0.04, Vector3(0.0, 0.012, 0.0), skin, 1, Vector3(1.05, 0.85, 1.45))          # yumruk (direksiyonu kavrar)
		for f in 4:
			MeshKit.sphere(hand, 0.013, Vector3(-0.012 * sx, 0.03, -0.042 + f * 0.026), skin, 1, Vector3(1.6, 1.0, 1.0))  # parmak eklemleri
		MeshKit.capsule(hand, 0.012, 0.065, Vector3(0.02 * sx, 0.035, 0.035), skin, Vector3(0.4, 0, -0.5 * sx))       # başparmak
		var arm := MeshInstance3D.new()
		var acm := CapsuleMesh.new()
		acm.radius = 0.048
		acm.height = 1.0
		acm.radial_segments = 10
		acm.rings = 2
		arm.mesh = acm
		arm.material_override = sleeve
		root.add_child(arm)
		var wrist := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.03
		wm.bottom_radius = 0.034
		wm.height = 1.0
		wm.radial_segments = 8
		wrist.mesh = wm
		wrist.material_override = skin
		root.add_child(wrist)
		arms.append({"hand": hand, "arm": arm, "wrist": wrist, "elbow": Vector3(DRIVER_X + 0.27 * sx, 0.3, -0.12)})
	r["arms"] = arms
	# Kollar (sinyal solda, silecek sağda)
	var stalk_l := Node3D.new()
	stalk_l.position = Vector3(DRIVER_X + 0.07, 0.33, 0.36)
	root.add_child(stalk_l)
	MeshKit.cyl(stalk_l, 0.011, 0.17, Vector3(0.085, 0, 0), plastic, Vector3(0, 0, PI / 2))
	MeshKit.cyl(stalk_l, 0.016, 0.04, Vector3(0.17, 0, 0), trim, Vector3(0, 0, PI / 2))
	r["stalk_left"] = stalk_l
	var stalk_r := Node3D.new()
	stalk_r.position = Vector3(DRIVER_X - 0.07, 0.33, 0.36)
	root.add_child(stalk_r)
	MeshKit.cyl(stalk_r, 0.011, 0.17, Vector3(-0.085, 0, 0), plastic, Vector3(0, 0, PI / 2))
	MeshKit.cyl(stalk_r, 0.016, 0.04, Vector3(-0.17, 0, 0), trim, Vector3(0, 0, PI / 2))
	r["stalk_right"] = stalk_r
	MeshKit.clickable(root, Vector3(0.12, 0.05, 0.07), Vector3(DRIVER_X + 0.19, 0.33, 0.36), "signal_cycle")
	MeshKit.clickable(root, Vector3(0.12, 0.05, 0.07), Vector3(DRIVER_X - 0.19, 0.33, 0.36), "wipers")
	# Far düğmesi (döner)
	var knob := MeshKit.cyl(root, 0.03, 0.03, Vector3(0.68, 0.3, 0.45), chrome, Vector3(PI / 2, 0, 0))
	MeshKit.box(knob, Vector3(0.05, 0.012, 0.01), Vector3(0, -0.018, 0), MeshKit.glow(Color(1, 0.6, 0.2), 1.5), Vector3(PI / 2, 0, 0))
	r["light_knob"] = knob
	MeshKit.clickable(root, Vector3(0.08, 0.08, 0.06), Vector3(0.68, 0.3, 0.45), "headlights")
	var hb := MeshKit.box(root, Vector3(0.035, 0.035, 0.02), Vector3(0.68, 0.22, 0.45), MeshKit.mat(Color(0.1, 0.15, 0.4), 0.5))
	r["highbeam_btn"] = hb
	MeshKit.clickable(root, Vector3(0.06, 0.05, 0.05), Vector3(0.68, 0.22, 0.45), "high_beam")
	# Kontak anahtarı
	var key := Node3D.new()
	key.position = Vector3(DRIVER_X - 0.22, 0.2, 0.47)
	root.add_child(key)
	MeshKit.cyl(key, 0.018, 0.02, Vector3.ZERO, chrome, Vector3(PI / 2, 0, 0))
	MeshKit.box(key, Vector3(0.025, 0.05, 0.006), Vector3(0, 0, -0.03), chrome)
	MeshKit.box(key, Vector3(0.03, 0.035, 0.012), Vector3(0, 0, -0.06), dark)
	r["ignition_key"] = key
	MeshKit.clickable(root, Vector3(0.08, 0.09, 0.1), Vector3(DRIVER_X - 0.22, 0.2, 0.45), "ignition")
	# Dörtlü flaşör
	var hz := MeshKit.box(root, Vector3(0.06, 0.035, 0.03), Vector3(0, 0.37, 0.445), MeshKit.mat(Color(0.5, 0.04, 0.03), 0.5))
	MeshKit.box(hz, Vector3(0.025, 0.02, 0.01), Vector3(0, 0, -0.017), MeshKit.glow(Color(1, 0.3, 0.2), 0.5))
	r["hazard_btn"] = hz
	MeshKit.clickable(root, Vector3(0.08, 0.06, 0.06), Vector3(0, 0.37, 0.44), "hazard")
	# Radyo
	MeshKit.box(root, Vector3(0.26, 0.075, 0.03), Vector3(0, 0.26, 0.425), MeshKit.mat(Color(0.03, 0.03, 0.03), 0.4))
	var rl := Label3D.new()
	rl.text = ""
	rl.font_size = 48
	rl.pixel_size = 0.0007
	rl.modulate = Color(0.4, 1.0, 0.8)
	rl.outline_size = 0
	rl.position = Vector3(0, 0.265, 0.408)
	rl.rotation.y = PI
	rl.shaded = false
	root.add_child(rl)
	r["radio_label"] = rl
	MeshKit.cyl(root, 0.016, 0.02, Vector3(0.1, 0.25, 0.405), chrome, Vector3(PI / 2, 0, 0))
	MeshKit.cyl(root, 0.016, 0.02, Vector3(-0.1, 0.25, 0.405), chrome, Vector3(PI / 2, 0, 0))
	MeshKit.clickable(root, Vector3(0.05, 0.05, 0.05), Vector3(0.1, 0.25, 0.4), "radio")
	MeshKit.clickable(root, Vector3(0.05, 0.05, 0.05), Vector3(-0.1, 0.25, 0.4), "radio_next")
	MeshKit.clickable(root, Vector3(0.12, 0.04, 0.04), Vector3(0, 0.235, 0.41), "radio_vol")
	# Vites kolu ve el freni
	var gear := Node3D.new()
	gear.position = Vector3(0, 0.03, 0.1)
	root.add_child(gear)
	MeshKit.cyl(gear, 0.012, 0.22, Vector3(0, 0.11, 0), chrome)
	MeshKit.sphere(gear, 0.032, Vector3(0, 0.23, 0), leather)
	MeshKit.box(root, Vector3(0.12, 0.02, 0.18), Vector3(0, 0.035, 0.1), dark)
	r["gear_lever"] = gear
	MeshKit.clickable(root, Vector3(0.1, 0.25, 0.12), Vector3(0, 0.15, 0.1), "gear_cycle")
	var hand := Node3D.new()
	hand.position = Vector3(0, 0.04, -0.28)
	root.add_child(hand)
	MeshKit.box(hand, Vector3(0.04, 0.03, 0.26), Vector3(0, 0.02, 0.12), plastic)
	MeshKit.box(hand, Vector3(0.012, 0.02, 0.02), Vector3(0, 0.035, 0.24), chrome)
	r["handbrake"] = hand
	MeshKit.clickable(root, Vector3(0.08, 0.1, 0.3), Vector3(0, 0.08, -0.16), "handbrake")
	# Pedallar (sadece fren ve gaz – otomatik/elektronik debriyaj)
	var gas := MeshKit.box(root, Vector3(0.06, 0.16, 0.02), Vector3(DRIVER_X - 0.12, -0.06, 0.7), rubber, Vector3(-0.4, 0, 0))
	var brk := MeshKit.box(root, Vector3(0.1, 0.08, 0.02), Vector3(DRIVER_X + 0.02, -0.02, 0.68), rubber, Vector3(-0.3, 0, 0))
	r["pedal_gas"] = gas
	r["pedal_brake"] = brk
	# Koltuklar
	for sx in [1.0, -1.0]:
		var x: float = DRIVER_X * sx
		MeshKit.box(root, Vector3(0.5, 0.14, 0.52), Vector3(x, -0.05, -0.3), fabric)
		MeshKit.box(root, Vector3(0.5, 0.66, 0.12), Vector3(x, 0.29, -0.6), fabric, Vector3(-0.18, 0, 0))
		MeshKit.box(root, Vector3(0.28, 0.18, 0.1), Vector3(x, 0.72, -0.7), fabric, Vector3(-0.1, 0, 0))
		MeshKit.box(root, Vector3(0.04, 0.6, 0.1), Vector3(x + 0.23, 0.29, -0.59), fabric2, Vector3(-0.18, 0, 0))
		MeshKit.box(root, Vector3(0.04, 0.6, 0.1), Vector3(x - 0.23, 0.29, -0.59), fabric2, Vector3(-0.18, 0, 0))
	MeshKit.box(root, Vector3(1.36, 0.16, 0.52), Vector3(0, -0.03, -1.08), fabric)
	MeshKit.box(root, Vector3(1.36, 0.58, 0.14), Vector3(0, 0.27, -1.38), fabric, Vector3(-0.15, 0, 0))
	MeshKit.box(root, Vector3(1.4, 0.04, 0.3), Vector3(0, 0.46, -1.55), trim)   # arka raf
	# Kapı panelleri
	for sx in [1.0, -1.0]:
		MeshKit.box(root, Vector3(0.05, 0.56, 1.02), Vector3(0.79 * sx, 0.13, 0.17), fabric2)
		MeshKit.box(root, Vector3(0.05, 0.56, 1.02), Vector3(0.79 * sx, 0.13, -0.9), fabric2)
		MeshKit.box(root, Vector3(0.1, 0.05, 0.4), Vector3(0.74 * sx, 0.2, -0.05), trim)            # kolçak
		MeshKit.box(root, Vector3(0.03, 0.03, 0.12), Vector3(0.76 * sx, 0.3, 0.25), chrome)          # iç kol
		MeshKit.box(root, Vector3(0.06, 0.03, 1.02), Vector3(0.78 * sx, 0.4, 0.17), trim)            # bel çizgisi
	# Cam düğmesi ve kilit
	var ws := MeshKit.box(root, Vector3(0.04, 0.02, 0.06), Vector3(0.72, 0.235, -0.02), dark)
	r["window_switch"] = ws
	MeshKit.clickable(root, Vector3(0.08, 0.06, 0.1), Vector3(0.72, 0.24, -0.02), "window")
	var pin := MeshKit.cyl(root, 0.008, 0.05, Vector3(0.76, 0.43, -0.25), chrome)
	r["lock_pin"] = pin
	MeshKit.box(root, Vector3(0.04, 0.025, 0.05), Vector3(0.72, 0.24, -0.12), MeshKit.mat(Color(0.25, 0.25, 0.27), 0.5))
	MeshKit.clickable(root, Vector3(0.08, 0.08, 0.1), Vector3(0.74, 0.3, -0.18), "door_lock")
	# Tavan lambası ve güneşlikler
	var dome_mat := StandardMaterial3D.new()
	dome_mat.albedo_color = Color(0.85, 0.82, 0.7)
	dome_mat.emission_enabled = true
	dome_mat.emission = Color(1, 0.9, 0.7)
	dome_mat.emission_energy_multiplier = 0.0
	r["dome_mat"] = dome_mat
	MeshKit.box(root, Vector3(0.16, 0.025, 0.08), Vector3(0, 0.925, -0.25), dome_mat)
	MeshKit.clickable(root, Vector3(0.2, 0.06, 0.12), Vector3(0, 0.91, -0.25), "interior_light")
	for sx in [1.0, -1.0]:
		MeshKit.box(root, Vector3(0.42, 0.02, 0.18), Vector3(DRIVER_X * sx, 0.925, 0.0), fabric2, Vector3(0.15, 0, 0))
	# İç dikiz aynası
	MeshKit.beam(root, Vector3(0, 0.95, 0.12), Vector3(0, 0.88, 0.14), 0.02, 0.02, plastic)
	MeshKit.box(root, Vector3(0.27, 0.075, 0.035), Vector3(0, 0.86, 0.15), plastic, Vector3(0, -0.18, 0))
	var rm := MeshKit.quad(root, Vector2(0.25, 0.06), Vector3(-0.004, 0.86, 0.13), MeshKit.mat(Color(0.2, 0.22, 0.25), 0.1, 0.8), Vector3(0, PI - 0.18, 0))
	r["rear_mirror_glass"] = rm
	r["tespih_anchor"] = Vector3(0, 0.82, 0.15)
	# Emniyet kemeri (takılıyken görünür)
	var belt := MeshKit.beam(root, Vector3(0.66, 0.78, -0.48), Vector3(0.14, 0.02, -0.2), 0.05, 0.006, MeshKit.mat(Color(0.12, 0.12, 0.13), 0.9))
	r["belt_strap"] = belt
	MeshKit.box(root, Vector3(0.04, 0.06, 0.06), Vector3(0.1, 0.02, -0.22), chrome)
	MeshKit.clickable(root, Vector3(0.12, 0.12, 0.14), Vector3(0.12, 0.04, -0.22), "seatbelt")
	MeshKit.clickable(root, Vector3(0.1, 0.4, 0.2), Vector3(0.72, 0.65, -0.45), "seatbelt")
	# Korna (direksiyon göbeği)
	MeshKit.clickable(root, Vector3(0.12, 0.12, 0.08), Vector3(DRIVER_X, 0.33, 0.3), "horn")

	# ---------------- SİLECEKLER ----------------
	r["wipers"] = []
	for px in [0.5, -0.12]:
		var pv := Node3D.new()
		pv.position = Vector3(px, 0.43, 0.81)
		pv.rotation.x = deg_to_rad(-54)
		root.add_child(pv)
		var arm := Node3D.new()
		pv.add_child(arm)
		MeshKit.box(arm, Vector3(0.56, 0.018, 0.016), Vector3(-0.28, 0.0, 0.025), rubber)
		MeshKit.box(arm, Vector3(0.4, 0.008, 0.012), Vector3(-0.32, 0.0, 0.04), dark)
		r["wipers"].append(arm)

	# ---------------- TEKERLEKLER (görsel; VehicleWheel3D'ye eklenir) ----------------
	return r

static func wheel_visual(parent: Node3D, left: bool) -> void:
	var tire := MeshKit.mat(Color(0.04, 0.04, 0.04), 0.95)
	var rim := MeshKit.mat(Color(0.55, 0.55, 0.58), 0.3, 0.8)
	MeshKit.cyl(parent, 0.3, 0.19, Vector3.ZERO, tire, Vector3(0, 0, PI / 2), MeshKit.L_SHELL | MeshKit.L_WORLD, 20)
	var sx := 1.0 if left else -1.0
	MeshKit.cyl(parent, 0.19, 0.02, Vector3(0.09 * sx, 0, 0), rim, Vector3(0, 0, PI / 2), MeshKit.L_SHELL | MeshKit.L_WORLD, 16)
	for i in 5:
		var a := TAU * i / 5.0
		MeshKit.box(parent, Vector3(0.015, 0.16, 0.035), Vector3(0.1 * sx, cos(a) * 0.08, sin(a) * 0.08), rim, Vector3(a, 0, 0), MeshKit.L_SHELL | MeshKit.L_WORLD)
	MeshKit.cyl(parent, 0.05, 0.03, Vector3(0.105 * sx, 0, 0), MeshKit.mat(Color(0.7, 0.7, 0.72), 0.2, 1.0), Vector3(0, 0, PI / 2), MeshKit.L_SHELL | MeshKit.L_WORLD, 10)
