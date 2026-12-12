class_name CarBody
extends RefCounted
## Gerçekçi sedan gövdesi: enine kesitlerin (profil) araç boyunca birleştirilmesiyle (loft) yumuşak,
## kavisli bir kaporta üretir. Tekerlek kemerleri, kaput eğimi, bagaj, tavan kavisi ve yanlardaki
## hafif şişkinlik kesitlerden doğar. Ön kısım (kaput) sürücü kamerasında görünür, gerisi dış kabuktur.

const FRONT_AXLE := 1.3
const REAR_AXLE := -1.25
const ARCH_R := 0.39
const LEN := 2.24          # yarım uzunluk
const COWL_Z := 0.78       # ön cam dibi
const REAR_Z := -1.5       # arka cam dibi
const BELT := 0.47

static func _hw(z: float) -> float:
	var w := 0.86
	var az := absf(z)
	if az > 1.75:
		var k := (az - 1.75) / (LEN - 1.75)
		w *= 1.0 - k * k * 0.16
	return w

static func _ylow(z: float) -> float:
	var y := -0.1
	for zw in [FRONT_AXLE, REAR_AXLE]:
		var d := absf(z - zw)
		if d < ARCH_R:
			y = maxf(y, sqrt(ARCH_R * ARCH_R - d * d))
	if absf(z) > 2.0:
		y = maxf(y, -0.1 + (absf(z) - 2.0) * 0.4)
	return y

static func _ytop(z: float) -> float:
	if z >= COWL_Z:  # kaput: camdan buruna doğru alçalır
		var k := (z - COWL_Z) / (LEN - COWL_Z)
		return lerpf(BELT, 0.39, k) - pow(maxf(0.0, k - 0.85) / 0.15, 2.0) * 0.07
	if z <= REAR_Z:  # bagaj
		var k := (REAR_Z - z) / (LEN + REAR_Z)
		return lerpf(BELT + 0.04, 0.47, k) - pow(maxf(0.0, k - 0.8) / 0.2, 2.0) * 0.08
	return BELT

static func _profile(z: float, cabin: bool) -> PackedVector2Array:
	var hw := _hw(z)
	var yl := _ylow(z)
	var yt := _ytop(z)
	var pts := PackedVector2Array()
	pts.append(Vector2(hw - 0.05, yl))
	pts.append(Vector2(hw - 0.005, yl + 0.06))
	pts.append(Vector2(hw + 0.012, lerpf(yl, yt, 0.35) if yl < 0.25 else yl + 0.09))
	pts.append(Vector2(hw + 0.01, lerpf(-0.1, yt, 0.62)))
	pts.append(Vector2(hw - 0.012, yt - 0.04))
	pts.append(Vector2(hw - 0.05, yt))
	if cabin:
		pts.append(Vector2(hw - 0.05, yt))
		pts.append(Vector2(hw - 0.05, yt))
	else:
		pts.append(Vector2(hw * 0.55, yt + 0.025))
		pts.append(Vector2(0.0, yt + 0.035))
	return pts

static func _loft(z_list: Array, rings: Array, flat_start: bool, flat_end: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var all_rings := rings.duplicate()
	var zs := z_list.duplicate()
	if flat_start:
		var r0: PackedVector2Array = rings[0]
		var c := PackedVector2Array()
		for p in r0:
			c.append(Vector2(0.0, p.y))
		all_rings.push_front(c)
		zs.push_front(z_list[0])
	if flat_end:
		var r1: PackedVector2Array = rings[rings.size() - 1]
		var c2 := PackedVector2Array()
		for p in r1:
			c2.append(Vector2(0.0, p.y))
		all_rings.append(c2)
		zs.append(z_list[z_list.size() - 1])
	for side in [1.0, -1.0]:
		for i in range(all_rings.size() - 1):
			var ra: PackedVector2Array = all_rings[i]
			var rb: PackedVector2Array = all_rings[i + 1]
			var za: float = zs[i]
			var zb: float = zs[i + 1]
			for k in range(ra.size() - 1):
				var a0 := Vector3(ra[k].x * side, ra[k].y, za)
				var a1 := Vector3(ra[k + 1].x * side, ra[k + 1].y, za)
				var b0 := Vector3(rb[k].x * side, rb[k].y, zb)
				var b1 := Vector3(rb[k + 1].x * side, rb[k + 1].y, zb)
				var quad := [a0, b0, b1, a0, b1, a1] if side > 0 else [a0, b1, b0, a0, a1, b1]
				for v in quad:
					st.set_uv(Vector2(v.z, v.y))
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()

static func _paint(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.35
	m.roughness = 0.3
	m.metallic_specular = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func build(root: Node3D, paint: Color) -> Dictionary:
	var r := {}
	var body := _paint(paint)
	r["paint_mat"] = body
	var SH := MeshKit.L_SHELL
	var chrome := MeshKit.mat(Color(0.85, 0.85, 0.88), 0.08, 1.0)
	var black := MeshKit.mat(Color(0.02, 0.02, 0.022), 0.5)
	var rubber := MeshKit.mat(Color(0.03, 0.03, 0.03), 0.85)
	# ---- gövde kesitleri ----
	var zs_front := []
	var rings_front := []
	var zs_rear := []
	var rings_rear := []
	var n := 96
	for i in range(n + 1):
		var z := lerpf(-LEN, LEN, float(i) / n)
		var cabin := z > REAR_Z + 0.02 and z < COWL_Z - 0.02
		var prof := _profile(z, cabin)
		if z >= COWL_Z - 0.08:
			zs_front.append(z)
			rings_front.append(prof)
		if z <= COWL_Z - 0.02:
			zs_rear.append(z)
			rings_rear.append(prof)
	# kaput ve ön çamurluklar: içeriden görünür (katman 1)
	var front := MeshInstance3D.new()
	front.mesh = _loft(zs_front, rings_front, false, true)
	front.material_override = body
	front.layers = MeshKit.L_WORLD | SH
	root.add_child(front)
	var rear := MeshInstance3D.new()
	rear.mesh = _loft(zs_rear, rings_rear, true, false)
	rear.material_override = body
	rear.layers = SH
	root.add_child(rear)
	# ---- tavan (kavisli) ----
	var roof_z := []
	var roof_r := []
	for i in range(13):
		var z := lerpf(-1.13, 0.08, float(i) / 12.0)
		var e := absf((z + 0.52) / 0.6)
		var drop := pow(maxf(0.0, e - 0.75) / 0.25, 2.0) * 0.03
		var p := PackedVector2Array([Vector2(0.72, 0.935 - drop), Vector2(0.66, 0.975 - drop), Vector2(0.4, 0.995 - drop), Vector2(0.0, 1.0 - drop)])
		roof_z.append(z)
		roof_r.append(p)
	var roof := MeshInstance3D.new()
	roof.mesh = _loft(roof_z, roof_r, false, false)
	roof.material_override = body
	roof.layers = SH
	root.add_child(roof)
	# ---- tekerlek kemeri içi (gölge) ----
	for zw in [FRONT_AXLE, REAR_AXLE]:
		for sx in [1.0, -1.0]:
			MeshKit.cyl(root, ARCH_R - 0.01, 0.3, Vector3(0.7 * sx, 0.0, zw), black, Vector3(0, 0, PI / 2), SH, 24)
	# ---- krom çıtalar, kapı çizgileri ----
	for sx in [1.0, -1.0]:
		MeshKit.box(root, Vector3(0.012, 0.018, COWL_Z - REAR_Z), Vector3((_hw(0) - 0.045) * sx, BELT + 0.005, (COWL_Z + REAR_Z) * 0.5), chrome, Vector3.ZERO, SH)
		MeshKit.box(root, Vector3(0.02, 0.05, 2.9), Vector3((_hw(0) + 0.016) * sx, 0.03, -0.02), black, Vector3.ZERO, SH)     # yan koruma bandı
		MeshKit.box(root, Vector3(0.022, 0.012, 2.9), Vector3((_hw(0) + 0.018) * sx, 0.03, -0.02), chrome, Vector3.ZERO, SH)
		for zz in [COWL_Z - 0.02, -0.4, -1.42]:
			MeshKit.box(root, Vector3(0.006, BELT - _ylow(zz) - 0.02, 0.006), Vector3((_hw(zz) + 0.014) * sx, (BELT + _ylow(zz)) * 0.5, zz), black, Vector3.ZERO, SH)
		for zz in [0.05, -0.95]:
			MeshKit.box(root, Vector3(0.03, 0.03, 0.13), Vector3((_hw(zz) + 0.02) * sx, 0.34, zz), chrome, Vector3.ZERO, SH)
	# ---- ön yüz: ızgara, farlar ----
	var fz := LEN + 0.005
	MeshKit.box(root, Vector3(0.78, 0.16, 0.03), Vector3(0, 0.25, fz), black, Vector3.ZERO, SH)
	MeshKit.box(root, Vector3(0.82, 0.02, 0.035), Vector3(0, 0.335, fz), chrome, Vector3.ZERO, SH)
	MeshKit.box(root, Vector3(0.82, 0.02, 0.035), Vector3(0, 0.165, fz), chrome, Vector3.ZERO, SH)
	for i in 5:
		MeshKit.box(root, Vector3(0.76, 0.008, 0.02), Vector3(0, 0.19 + i * 0.03, fz + 0.01), chrome, Vector3.ZERO, SH)
	MeshKit.cyl(root, 0.04, 0.02, Vector3(0, 0.25, fz + 0.025), chrome, Vector3(PI / 2, 0, 0), SH, 16)
	var head_mats := []
	for sx in [1.0, -1.0]:
		MeshKit.box(root, Vector3(0.36, 0.17, 0.03), Vector3(0.6 * sx, 0.26, fz), chrome, Vector3.ZERO, SH)
		var lens := StandardMaterial3D.new()
		lens.albedo_color = Color(0.85, 0.88, 0.9)
		lens.metallic = 0.6
		lens.roughness = 0.05
		lens.emission_enabled = true
		lens.emission = Color(1, 0.95, 0.82)
		lens.emission_energy_multiplier = 0.0
		head_mats.append(lens)
		var hl := MeshKit.box(root, Vector3(0.32, 0.135, 0.02), Vector3(0.6 * sx, 0.26, fz + 0.016), lens, Vector3.ZERO, SH)
		MeshKit.box(root, Vector3(0.006, 0.12, 0.022), Vector3(0.6 * sx, 0.26, fz + 0.018), chrome, Vector3.ZERO, SH)
		r[("hl_" + ("l" if sx > 0 else "r"))] = hl
	r["headlight_lens"] = head_mats
	# tamponlar
	for zz in [LEN + 0.06, -LEN - 0.06]:
		MeshKit.box(root, Vector3(1.72, 0.17, 0.12), Vector3(0, -0.02, zz), MeshKit.mat(Color(0.09, 0.09, 0.095), 0.55), Vector3.ZERO, SH)
		MeshKit.box(root, Vector3(1.74, 0.03, 0.13), Vector3(0, 0.02, zz), chrome, Vector3.ZERO, SH)
		for sx in [1.0, -1.0]:
			MeshKit.cyl(root, 0.085, 1.0, Vector3(0.82 * sx, -0.02, zz - signf(zz) * 0.06), MeshKit.mat(Color(0.09, 0.09, 0.095), 0.55), Vector3(PI / 2, 0, 0), SH, 12).scale = Vector3(1, 0.12, 1)
	# egzoz
	MeshKit.cyl(root, 0.035, 0.2, Vector3(-0.45, -0.13, -LEN - 0.05), MeshKit.mat(Color(0.25, 0.24, 0.23), 0.4, 0.8), Vector3(PI / 2, 0, 0), SH, 10)
	r["front_z"] = fz
	return r

# ---------------- TRAFİK ARAÇLARI İÇİN PAYLAŞILAN GÖVDE ----------------
static var _traffic := {}

## Trafik araçları için tek parça gövde ve cam ağı (bir kez üretilir, tüm araçlar paylaşır)
static func traffic_meshes() -> Dictionary:
	if not _traffic.is_empty():
		return _traffic
	var zs := []
	var rings := []
	var n := 64
	for i in range(n + 1):
		var z := lerpf(-LEN, LEN, float(i) / n)
		zs.append(z)
		rings.append(_profile(z, false))
	var body := _loft(zs, rings, true, true)
	var roof_z := []
	var roof_r := []
	for i in range(9):
		var z := lerpf(-1.13, 0.08, float(i) / 8.0)
		roof_z.append(z)
		roof_r.append(PackedVector2Array([Vector2(0.72, 0.935), Vector2(0.66, 0.975), Vector2(0.4, 0.995), Vector2(0.0, 1.0)]))
	var roof := _loft(roof_z, roof_r, false, false)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(body, 0, Transform3D.IDENTITY)
	st.append_from(roof, 0, Transform3D.IDENTITY)
	_traffic["body"] = st.commit()
	# cam kabin (koyu, yansımalı)
	var g := SurfaceTool.new()
	g.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := [
		[Vector3(0.74, 0.47, 0.79), Vector3(-0.74, 0.47, 0.79), Vector3(-0.66, 0.94, 0.08), Vector3(0.66, 0.94, 0.08)],
		[Vector3(-0.74, 0.5, -1.52), Vector3(0.74, 0.5, -1.52), Vector3(0.66, 0.935, -1.12), Vector3(-0.66, 0.935, -1.12)],
		[Vector3(0.8, 0.47, 0.79), Vector3(0.8, 0.47, -1.5), Vector3(0.72, 0.935, -1.12), Vector3(0.72, 0.935, 0.08)],
		[Vector3(-0.8, 0.47, -1.5), Vector3(-0.8, 0.47, 0.79), Vector3(-0.72, 0.935, 0.08), Vector3(-0.72, 0.935, -1.12)]]
	for q in quads:
		for idx in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
			g.add_vertex(q[idx])
	g.generate_normals()
	_traffic["glass"] = g.commit()
	return _traffic
