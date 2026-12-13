class_name Road
extends Node3D
## Sonsuz/uzun yol üreticisi. Yol +Z yönünde ilerler; merkez çizgisi yumuşak virajlar çizer.
## Bölgeler (köy, tarla, orman, terk edilmiş köy, dağ, tünel, köprü, kasaba) yol boyunca değişir,
## böylece oyuncu aynı manzarayı tekrar tekrar görmez. Segmentler oyuncunun önünde kurulur, arkada silinir.

const SEG := 40.0
const HALF_W := 6.0        # asfalt yarı genişliği (3 şerit + banket)
const LANE := 3.4          # şerit genişliği
## Şeritler (yol merkezine göre yanal konum): oyuncu yönünde sağ (yavaş) ve sol (hızlı) şerit, bir de karşı şerit
const LANE_SLOW := -3.4
const LANE_FAST := 0.0
const LANE_ONCOMING := 3.4
const AHEAD := 520.0
const BEHIND := 90.0
const GROUND_W := 80.0

var zones: Array = []      # [{from, to, type, limit, broken, dirt}]
var endless := false
var player: Node3D
var _segments := {}
var _rng := RandomNumberGenerator.new()
var road_mat: ShaderMaterial
var road_mat_solid: ShaderMaterial
var ground_mats := {}
var _tree_meshes := {}
var _shared := {}
var _horizon: Node3D
var wetness := 0.0
var snow := 0.0
var night := 0.0
var quality := 1
var abandoned_eyes: Array = []   # terk edilmiş köydeki pencere gözleri (gece görünür)
var lamp_lights: Array = []
var pads: Array = []             # yol dışı asfalt alanlar (benzinlik)

func _ready() -> void:
	quality = int(GameState.settings.quality)
	road_mat = ShaderMaterial.new()
	road_mat.shader = load("res://shaders/road.gdshader")
	road_mat_solid = ShaderMaterial.new()
	road_mat_solid.shader = road_mat.shader
	road_mat_solid.set_shader_parameter("solid_center", 1.0)
	road_mat.set_shader_parameter("width", HALF_W * 2.0)
	road_mat_solid.set_shader_parameter("width", HALF_W * 2.0)
	for m in [road_mat, road_mat_solid]:
		m.set_shader_parameter("asphalt_tex", MeshKit.tex("res://textures/asphalt.jpg"))
		m.set_shader_parameter("asphalt_n", MeshKit.tex("res://textures/asphalt_n.jpg"))
	var gs: Shader = load("res://shaders/ground.gdshader")
	var palettes := {
		"grass": [Color(0.17, 0.25, 0.08), Color(0.27, 0.21, 0.13)],
		"field": [Color(0.42, 0.36, 0.16), Color(0.3, 0.23, 0.14)],
		"forest": [Color(0.09, 0.15, 0.06), Color(0.15, 0.12, 0.08)],
		"dead": [Color(0.2, 0.19, 0.12), Color(0.17, 0.13, 0.1)],
		"rock": [Color(0.27, 0.26, 0.24), Color(0.2, 0.18, 0.16)],
		"town": [Color(0.22, 0.22, 0.21), Color(0.18, 0.17, 0.16)],
	}
	for k in palettes.keys():
		var m := ShaderMaterial.new()
		m.shader = gs
		m.set_shader_parameter("grass", palettes[k][0])
		m.set_shader_parameter("dirt", palettes[k][1])
		m.set_shader_parameter("grass_tex", MeshKit.tex("res://textures/grass.jpg"))
		ground_mats[k] = m
	_make_shared_meshes()
	# fiziksel zemin: sonsuz düzlem
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(cs)
	add_child(floor_body)
	_build_horizon()

# ---------------- YOL GEOMETRİSİ ----------------
func center_x(z: float) -> float:
	return 30.0 * sin(z / 450.0) + 14.0 * sin(z / 170.0 + 1.3) + 5.0 * sin(z / 70.0 + 0.4) - 30.0 * sin(0.0) - 14.0 * sin(1.3) - 5.0 * sin(0.4)

func slope(z: float) -> float:
	return 30.0 / 450.0 * cos(z / 450.0) + 14.0 / 170.0 * cos(z / 170.0 + 1.3) + 5.0 / 70.0 * cos(z / 70.0 + 0.4)

func heading(z: float) -> float:
	return atan(slope(z))

func lane_pos(z: float, lx: float) -> Vector3:
	# lx: yol merkezine göre yanal konum (LANE_SLOW / LANE_FAST / LANE_ONCOMING)
	return Vector3(center_x(z) + lx, 0.0, z)

## Aracın yola göre yanal konumu (pozitif = karşı şerit tarafı)
func lateral(pos: Vector3) -> float:
	return (pos.x - center_x(pos.z)) * cos(heading(pos.z))

func zone_at(z: float) -> Dictionary:
	if endless:
		var cycle := ["field", "forest", "village", "field", "mountain", "tunnel", "forest", "bridge", "abandoned", "forest"]
		var lens := [1200.0, 1400.0, 500.0, 900.0, 1100.0, 450.0, 1000.0, 360.0, 800.0, 900.0]
		var total := 0.0
		for l in lens:
			total += l
		var zz := fposmod(z, total)
		var acc := 0.0
		for i in cycle.size():
			if zz < acc + lens[i]:
				var t: String = cycle[i]
				return {"type": t, "limit": 50 if t == "village" else 90, "broken": 0.6 if t == "abandoned" else 0.0, "dirt": 0.0}
			acc += lens[i]
	for zn in zones:
		if z >= zn.from and z < zn.to:
			return zn
	return {"type": "field", "limit": 90, "broken": 0.0, "dirt": 0.0}

func surface_info(pos: Vector3) -> Dictionary:
	var lat := absf(lateral(pos))
	var zn := zone_at(pos.z)
	var grip := 1.0
	var rough := 0.0
	var off := lat > HALF_W - 0.2
	if off:
		var sl := lateral(pos)
		for p in pads:
			if pos.z > p.z0 and pos.z < p.z1 and sl > p.lat0 and sl < p.lat1:
				off = false
	if off:
		grip = 0.62 if snow < 0.5 else 0.45
		rough = 0.8
	else:
		rough = float(zn.get("broken", 0.0)) * 0.7
		grip = 1.0 - float(zn.get("dirt", 0.0)) * 0.3
	return {"grip": grip, "rough": rough, "offroad": off}

# ---------------- PAYLAŞILAN MODELLER ----------------
func _merge(parts: Array) -> ArrayMesh:
	# parts: [[Mesh, Transform3D, Material]] -> malzeme başına bir yüzey
	var by_mat := {}
	for p in parts:
		var key: Material = p[2]
		if not by_mat.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_mat[key] = st
		(by_mat[key] as SurfaceTool).append_from(p[0], 0, p[1])
	var am := ArrayMesh.new()
	for m in by_mat.keys():
		var st: SurfaceTool = by_mat[m]
		am = st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, m)
	return am

func _cyl(r: float, h: float, top := -1.0, seg := 7) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

func _boxm(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func _make_shared_meshes() -> void:
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = MeshKit.tex("res://textures/bark.jpg")
	bark.uv1_scale = Vector3(2, 3, 1)
	bark.roughness = 0.95
	var leaf := StandardMaterial3D.new()
	leaf.albedo_texture = MeshKit.tex("res://textures/leaves.png")
	leaf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaf.alpha_scissor_threshold = 0.5
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf.uv1_scale = Vector3(3, 2, 1)
	leaf.roughness = 0.8
	var leaf_core := MeshKit.mat(Color(0.05, 0.1, 0.03), 0.9)
	var needle := StandardMaterial3D.new()
	needle.albedo_texture = MeshKit.tex("res://textures/needles.png")
	needle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	needle.alpha_scissor_threshold = 0.45
	needle.cull_mode = BaseMaterial3D.CULL_DISABLED
	needle.uv1_scale = Vector3(4, 2, 1)
	var pine_core := MeshKit.mat(Color(0.03, 0.07, 0.04), 0.9)
	var dead_bark := MeshKit.mat(Color(0.12, 0.1, 0.09), 0.95)
	var T := Transform3D.IDENTITY
	var pine_parts := [[_cyl(0.2, 3.0, 0.12), T.translated(Vector3(0, 1.5, 0)), bark]]
	for k in 5:
		var rr := 2.2 - k * 0.38
		var yy := 2.4 + k * 1.15
		pine_parts.append([_cyl(rr * 0.8, 1.6, 0.05, 10), T.translated(Vector3(0, yy + 0.6, 0)), pine_core])
		pine_parts.append([_cyl(rr, 1.9, 0.0, 12), T.translated(Vector3(0, yy + 0.5, 0)), needle])
	_tree_meshes["pine"] = _merge(pine_parts)
	var sph := SphereMesh.new()
	sph.radius = 1.4
	sph.height = 2.6
	sph.radial_segments = 12
	sph.rings = 7
	var sph_in := SphereMesh.new()
	sph_in.radius = 1.05
	sph_in.height = 1.9
	sph_in.radial_segments = 8
	sph_in.rings = 5
	var oak_parts := [[_cyl(0.22, 3.6, 0.14), T.translated(Vector3(0, 1.8, 0)), bark],
		[_cyl(0.08, 1.6, 0.03), Transform3D(Basis(Vector3(0, 0, 1), 0.7), Vector3(0.5, 3.2, 0)), bark],
		[_cyl(0.08, 1.6, 0.03), Transform3D(Basis(Vector3(0, 0, 1), -0.7), Vector3(-0.5, 3.4, 0.2)), bark]]
	for c in [Vector3(0, 4.6, 0), Vector3(1.1, 4.1, 0.3), Vector3(-1.0, 4.3, -0.4), Vector3(0.2, 4.0, 1.1), Vector3(-0.3, 5.4, 0.2), Vector3(0.4, 4.4, -1.0)]:
		oak_parts.append([sph_in, T.translated(c), leaf_core])
		oak_parts.append([sph, T.translated(c + Vector3(0, 0.1, 0)), leaf])
	_tree_meshes["oak"] = _merge(oak_parts)
	_tree_meshes["dead"] = _merge([
		[_cyl(0.16, 4.0, 0.05), T.translated(Vector3(0, 2.0, 0)), dead_bark],
		[_cyl(0.07, 2.0, 0.02), Transform3D(Basis(Vector3(0, 0, 1), 0.8), Vector3(0.6, 3.0, 0)), dead_bark],
		[_cyl(0.06, 1.6, 0.02), Transform3D(Basis(Vector3(0, 0, 1), -0.9), Vector3(-0.5, 3.4, 0)), dead_bark],
		[_cyl(0.05, 1.4, 0.02), Transform3D(Basis(Vector3(1, 0, 0), 0.7), Vector3(0, 3.8, 0.4)), dead_bark]])
	var white := MeshKit.mat(Color(0.85, 0.85, 0.82), 0.6)
	var refl := MeshKit.glow(Color(1.0, 0.75, 0.3), 1.2)
	_shared["post"] = _merge([[_boxm(Vector3(0.1, 1.0, 0.1)), T.translated(Vector3(0, 0.5, 0)), white],
		[_boxm(Vector3(0.11, 0.08, 0.04)), T.translated(Vector3(0, 0.85, 0.04)), refl],
		[_boxm(Vector3(0.11, 0.08, 0.04)), T.translated(Vector3(0, 0.85, -0.04)), MeshKit.glow(Color(1, 0.1, 0.05), 1.0)]])
	var wood := MeshKit.mat(Color(0.25, 0.18, 0.12), 0.9)
	_shared["pole"] = _merge([[_cyl(0.12, 8.0, 0.1, 6), T.translated(Vector3(0, 4.0, 0)), wood],
		[_boxm(Vector3(1.4, 0.1, 0.1)), T.translated(Vector3(0, 7.5, 0)), wood]])
	var metal := MeshKit.mat(Color(0.72, 0.73, 0.75), 0.28, 0.85)
	var post_m := MeshKit.mat(Color(0.45, 0.46, 0.47), 0.5, 0.6)
	_shared["rail"] = _merge([[_boxm(Vector3(0.03, 0.13, SEG / 4.0 + 0.05)), T.translated(Vector3(-0.02, 0.72, 0)), metal],
		[_boxm(Vector3(0.03, 0.13, SEG / 4.0 + 0.05)), T.translated(Vector3(-0.02, 0.58, 0)), metal],
		[_boxm(Vector3(0.05, 0.05, SEG / 4.0 + 0.05)), T.translated(Vector3(0.0, 0.65, 0)), metal],
		[_boxm(Vector3(0.12, 0.8, 0.08)), T.translated(Vector3(0.08, 0.4, -SEG / 8.0 + 0.3)), post_m],
		[_boxm(Vector3(0.12, 0.8, 0.08)), T.translated(Vector3(0.08, 0.4, SEG / 8.0 - 0.3)), post_m]])
	var rock := MeshKit.mat(Color(0.3, 0.29, 0.27), 0.95)
	var rock2 := MeshKit.mat(Color(0.22, 0.21, 0.2), 0.95)
	var rb := SphereMesh.new()
	rb.radius = 1.0
	rb.height = 2.0
	rb.radial_segments = 6
	rb.rings = 3
	_shared["rock"] = _merge([[rb, T.scaled(Vector3(3.5, 2.2, 3.0)), rock], [rb, T.scaled(Vector3(2.0, 1.5, 2.4)).translated(Vector3(2.5, 0.6, 1.5)), rock2]])
	var stem := MeshKit.mat(Color(0.35, 0.33, 0.25), 0.9)
	_shared["bush"] = _merge([[rb, T.scaled(Vector3(0.9, 0.6, 0.9)), MeshKit.mat(Color(0.1, 0.17, 0.06), 0.9)]])
	_shared["fence"] = _merge([[_boxm(Vector3(0.08, 1.0, 0.08)), T.translated(Vector3(0, 0.5, 0)), stem],
		[_boxm(Vector3(0.04, 0.06, 4.0)), T.translated(Vector3(0, 0.8, 2.0)), stem],
		[_boxm(Vector3(0.04, 0.06, 4.0)), T.translated(Vector3(0, 0.45, 2.0)), stem]])

func _build_horizon() -> void:
	_horizon = Node3D.new()
	_horizon.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_horizon)
	var m := MeshKit.mat(Color(0.2, 0.25, 0.19), 1.0)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in 26:
		var a := TAU * i / 26.0 + r.randf() * 0.1
		var d := r.randf_range(620.0, 780.0)
		var h := r.randf_range(90.0, 230.0)
		MeshKit.cyl(_horizon, r.randf_range(160.0, 280.0), h * 0.75, Vector3(cos(a) * d, h * 0.375 - 15.0, sin(a) * d), m, Vector3(0, r.randf() * TAU, 0), 1, 9, r.randf_range(25.0, 70.0))

# ---------------- SEGMENT YÖNETİMİ ----------------
func _process(_d: float) -> void:
	if player == null:
		return
	var pz := player.global_position.z
	_horizon.global_position = Vector3(player.global_position.x, 0, pz)
	var first := int(floor((pz - BEHIND) / SEG))
	var last := int(floor((pz + AHEAD) / SEG))
	for i in range(first, last + 1):
		if i >= -3 and not _segments.has(i):
			_segments[i] = _build_segment(i)
	for k in _segments.keys():
		if k < first or k > last:
			(_segments[k] as Node).queue_free()
			_segments.erase(k)

func rebuild_all() -> void:
	for k in _segments.keys():
		(_segments[k] as Node).queue_free()
	_segments.clear()

func set_weather(wet: float, snow_amt: float) -> void:
	wetness = wet
	snow = snow_amt
	for m in [road_mat, road_mat_solid]:
		m.set_shader_parameter("wetness", wet)
		m.set_shader_parameter("snow", snow_amt)
	for k in ground_mats.keys():
		(ground_mats[k] as ShaderMaterial).set_shader_parameter("snow", snow_amt)
		(ground_mats[k] as ShaderMaterial).set_shader_parameter("wetness", wet * 0.7)

func _strip(z0: float, z1: float, x_from: float, x_to: float, y: float, steps: int, uv_road: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in steps:
		var za := lerpf(z0, z1, float(k) / steps)
		var zb := lerpf(z0, z1, float(k + 1) / steps)
		var ca := center_x(za)
		var cb := center_x(zb)
		var pa0 := Vector3(ca + x_from, y, za)
		var pa1 := Vector3(ca + x_to, y, za)
		var pb0 := Vector3(cb + x_from, y, zb)
		var pb1 := Vector3(cb + x_to, y, zb)
		var u0 := 0.0 if not uv_road else 0.0
		var u1 := 1.0
		st.set_normal(Vector3.UP)
		for v in [[pa0, Vector2(u0, za)], [pb0, Vector2(u0, zb)], [pa1, Vector2(u1, za)], [pa1, Vector2(u1, za)], [pb0, Vector2(u0, zb)], [pb1, Vector2(u1, zb)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	return st.commit()

func _mm(parent: Node3D, mesh: Mesh, xforms: Array) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	parent.add_child(mmi)

func _side_xf(z: float, side: float, dist: float, yaw := 0.0, scl := 1.0) -> Transform3D:
	var c := center_x(z)
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(scl, scl, scl))
	return Transform3D(b, Vector3(c + side * dist, 0, z))

func _build_segment(i: int) -> Node3D:
	var seg := Node3D.new()
	add_child(seg)
	_rng.seed = hash(i * 7919 + 13)
	var z0 := i * SEG
	var z1 := z0 + SEG
	var zm := (z0 + z1) * 0.5
	var zn := zone_at(zm)
	var t: String = zn.type
	var steps := 6
	# asfalt
	var rm: ShaderMaterial = road_mat_solid if t in ["tunnel", "bridge", "mountain"] else road_mat
	var mat := rm
	if float(zn.get("broken", 0.0)) > 0.0 or float(zn.get("dirt", 0.0)) > 0.0:
		mat = rm.duplicate()
		mat.set_shader_parameter("broken", zn.get("broken", 0.0))
		mat.set_shader_parameter("dirt", zn.get("dirt", 0.0))
	var road_mi := MeshInstance3D.new()
	road_mi.mesh = _strip(z0, z1, -HALF_W, HALF_W, 0.02, steps, true)
	road_mi.material_override = mat
	seg.add_child(road_mi)
	# zemin
	if t != "bridge":
		var gk := {"forest": "forest", "abandoned": "dead", "mountain": "rock", "tunnel": "rock", "town": "town", "village": "grass", "village_start": "grass", "station": "grass", "field": "field"}.get(t, "grass")
		for side in [-1.0, 1.0]:
			var g := MeshInstance3D.new()
			g.mesh = _strip(z0, z1, side * HALF_W, side * (HALF_W + GROUND_W), 0.0, 3, false)
			g.material_override = ground_mats[gk]
			seg.add_child(g)
	# yol kenarı reflektör direkleri
	var posts := []
	for k in 2:
		var zz := z0 + k * SEG * 0.5 + 3.0
		for side in [-1.0, 1.0]:
			if t != "tunnel":
				posts.append(_side_xf(zz, side, HALF_W + 0.5, heading(zz) + (PI if side > 0 else 0.0)))
	_mm(seg, _shared.post, posts)
	if t in ["field", "forest", "abandoned", "station"] and not (t == "station" and pads.size() > 0 and absf(zm - (pads[0].z0 + pads[0].z1) * 0.5) < 80.0):
		var rr := []
		for side in [-1.0, 1.0]:
			for k in 4:
				var zz := z0 + k * SEG / 4.0 + SEG / 8.0
				rr.append(_side_xf(zz, side, HALF_W + 0.6, heading(zz) + (PI if side > 0 else 0.0)))
		_mm(seg, _shared.rail, rr)
		_rail_collision(seg, z0, z1, -1.0)
		_rail_collision(seg, z0, z1, 1.0)
	match t:
		"forest": _biome_forest(seg, z0, z1, 1.0)
		"field", "station": _biome_field(seg, z0, z1, i)
		"village", "village_start": _biome_village(seg, z0, z1, i, false)
		"abandoned": _biome_village(seg, z0, z1, i, true)
		"mountain": _biome_mountain(seg, z0, z1)
		"tunnel": _biome_tunnel(seg, z0, z1, i)
		"bridge": _biome_bridge(seg, z0, z1, i)
		"town": _biome_town(seg, z0, z1, i)
	# kilometre tabelaları
	if i % 25 == 0 and i > 0:
		_km_sign(seg, z0 + 5.0)
	return seg

func _trees(seg: Node3D, z0: float, z1: float, count: int, min_d: float, max_d: float, kinds: Array, collide := true) -> void:
	var by_kind := {}
	var body: StaticBody3D = null
	for k in count:
		var zz := _rng.randf_range(z0, z1)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var d := _rng.randf_range(min_d, max_d)
		var kind: String = kinds[_rng.randi() % kinds.size()]
		var xf := _side_xf(zz, side, d, _rng.randf() * TAU, _rng.randf_range(0.8, 1.35))
		if not by_kind.has(kind):
			by_kind[kind] = []
		by_kind[kind].append(xf)
		if collide and d < 14.0:
			if body == null:
				body = StaticBody3D.new()
				seg.add_child(body)
			var cs := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = 0.3
			sh.height = 4.0
			cs.shape = sh
			cs.position = xf.origin + Vector3(0, 2, 0)
			body.add_child(cs)
	for kind in by_kind.keys():
		_mm(seg, _tree_meshes[kind], by_kind[kind])

func _biome_forest(seg: Node3D, z0: float, z1: float, density: float) -> void:
	var n := int((26 if quality > 0 else 14) * density)
	_trees(seg, z0, z1, n, 7.0, 70.0, ["pine", "pine", "oak"])
	var bushes := []
	for k in 6:
		var zz := _rng.randf_range(z0, z1)
		bushes.append(_side_xf(zz, -1.0 if _rng.randf() < 0.5 else 1.0, _rng.randf_range(5.5, 12.0), _rng.randf() * TAU, _rng.randf_range(0.6, 1.4)))
	_mm(seg, _shared.bush, bushes)

func _biome_field(seg: Node3D, z0: float, z1: float, i: int) -> void:
	_trees(seg, z0, z1, 3, 10.0, 75.0, ["oak", "oak", "pine"])
	if i % 2 == 0:
		var zz := z0 + 10.0
		_mm(seg, _shared.pole, [_side_xf(zz, -1.0, HALF_W + 3.0, heading(zz))])
	var fences := []
	var zf := z0
	while zf < z1:
		fences.append(_side_xf(zf, 1.0, 11.0, heading(zf)))
		zf += 4.0
	_mm(seg, _shared.fence, fences)

func _house(parent: Node3D, pos: Vector3, yaw: float, abandoned: bool, lit: bool) -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = yaw
	parent.add_child(h)
	var wall_c := Color(0.55, 0.5, 0.42) if not abandoned else Color(0.3, 0.28, 0.25)
	var w := _rng.randf_range(6.0, 9.0)
	var d := _rng.randf_range(5.0, 7.0)
	var ht := _rng.randf_range(3.0, 4.2)
	MeshKit.box(h, Vector3(w, ht, d), Vector3(0, ht * 0.5, 0), MeshKit.mat(wall_c, 0.95))
	var roof_c := Color(0.45, 0.18, 0.12) if not abandoned else Color(0.18, 0.12, 0.1)
	var roof := MeshKit.cyl(h, d * 0.72, w + 0.6, Vector3(0, ht + 0.7, 0), MeshKit.mat(roof_c, 0.9), Vector3(0, 0, PI / 2), 1, 3)
	roof.scale = Vector3(1, 1, 0.55)
	if abandoned and _rng.randf() < 0.5:
		roof.rotation.x = 0.3
		roof.position.y -= 0.6
	var win_mat: Material
	if lit:
		win_mat = MeshKit.glow(Color(1.0, 0.75, 0.4), 1.6)
	else:
		win_mat = MeshKit.mat(Color(0.02, 0.02, 0.025), 0.3)
	for k in 2:
		MeshKit.box(h, Vector3(1.0, 1.1, 0.05), Vector3(-w * 0.25 + k * w * 0.5, ht * 0.55, d * 0.5 + 0.02), win_mat)
	MeshKit.box(h, Vector3(1.1, 2.1, 0.05), Vector3(0, 1.05, d * 0.5 + 0.02), MeshKit.mat(Color(0.2, 0.12, 0.07) if not abandoned else Color(0.03, 0.03, 0.03), 0.9))
	if abandoned and _rng.randf() < 0.45:
		# pencerede parlayan gözler – yalnız gece ve korku seviyesine göre görünür
		var eyes := Node3D.new()
		eyes.position = Vector3(-w * 0.25 + (_rng.randi() % 2) * w * 0.5, ht * 0.6, d * 0.5 + 0.06)
		h.add_child(eyes)
		MeshKit.sphere(eyes, 0.05, Vector3(-0.12, 0, 0), MeshKit.glow(Color(1, 0.1, 0.05), 4.0))
		MeshKit.sphere(eyes, 0.05, Vector3(0.12, 0, 0), MeshKit.glow(Color(1, 0.1, 0.05), 4.0))
		eyes.visible = false
		abandoned_eyes.append(eyes)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(w, ht, d)
	cs.shape = sh
	cs.position = Vector3(0, ht * 0.5, 0)
	body.add_child(cs)
	h.add_child(body)

func _biome_village(seg: Node3D, z0: float, z1: float, i: int, abandoned: bool) -> void:
	if i % 2 == 0 or _rng.randf() < 0.4:
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var zz := _rng.randf_range(z0 + 5.0, z1 - 5.0)
		var c := center_x(zz)
		var yaw := heading(zz) + (-PI / 2 if side > 0 else PI / 2)
		var lit := not abandoned and _rng.randf() < 0.7
		_house(seg, Vector3(c + side * _rng.randf_range(14.0, 22.0), 0, zz), yaw, abandoned, lit)
	_trees(seg, z0, z1, 4, 9.0, 60.0, ["dead", "dead", "oak"] if abandoned else ["oak", "pine"])
	if not abandoned and i % 2 == 1:
		_street_lamp(seg, z0 + 20.0, -1.0)

func _street_lamp(seg: Node3D, z: float, side: float) -> void:
	var c := center_x(z)
	var base := Vector3(c + side * (HALF_W + 1.0), 0, z)
	MeshKit.cyl(seg, 0.08, 6.5, base + Vector3(0, 3.25, 0), MeshKit.mat(Color(0.3, 0.3, 0.32), 0.5, 0.6))
	MeshKit.box(seg, Vector3(1.6, 0.08, 0.15), base + Vector3(-side * 0.7, 6.5, 0), MeshKit.mat(Color(0.3, 0.3, 0.32), 0.5, 0.6))
	MeshKit.box(seg, Vector3(0.5, 0.08, 0.3), base + Vector3(-side * 1.3, 6.42, 0), MeshKit.glow(Color(1.0, 0.7, 0.35), 3.0))
	if quality >= 1:
		var l := OmniLight3D.new()
		l.position = base + Vector3(-side * 1.3, 6.0, 0)
		l.omni_range = 14.0
		l.light_energy = 1.4
		l.light_color = Color(1.0, 0.72, 0.4)
		l.visible = night > 0.3
		seg.add_child(l)
		lamp_lights.append(l)

func _biome_mountain(seg: Node3D, z0: float, z1: float) -> void:
	var rocks := []
	for k in 3:
		var zz := _rng.randf_range(z0, z1)
		rocks.append(_side_xf(zz, 1.0, _rng.randf_range(10.0, 16.0), _rng.randf() * TAU, _rng.randf_range(1.5, 3.2)))
	_mm(seg, _shared.rock, rocks)
	# sağda uçurum korkuluğu
	var rails := []
	for k in 4:
		var zz := z0 + k * SEG / 4.0 + SEG / 8.0
		rails.append(_side_xf(zz, -1.0, HALF_W + 0.4, heading(zz)))
	_mm(seg, _shared.rail, rails)
	_rail_collision(seg, z0, z1, -1.0)
	_trees(seg, z0, z1, 6, 9.0, 50.0, ["pine", "dead"])

func _rail_collision(seg: Node3D, z0: float, z1: float, side: float) -> void:
	var body := StaticBody3D.new()
	seg.add_child(body)
	for k in 4:
		var za := z0 + k * SEG / 4.0
		var zb := za + SEG / 4.0
		var pa := Vector3(center_x(za) + side * (HALF_W + 0.45), 0.6, za)
		var pb := Vector3(center_x(zb) + side * (HALF_W + 0.45), 0.6, zb)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.2, 1.2, pa.distance_to(pb) + 0.1)
		cs.shape = sh
		cs.transform = Transform3D(Basis(Vector3.UP, atan2(pb.x - pa.x, pb.z - pa.z)), (pa + pb) * 0.5)
		body.add_child(cs)

func _biome_tunnel(seg: Node3D, z0: float, z1: float, i: int) -> void:
	var wall := MeshKit.mat(Color(0.32, 0.31, 0.3), 0.9)
	var ceil := MeshKit.mat(Color(0.15, 0.15, 0.15), 0.9)
	var body := StaticBody3D.new()
	seg.add_child(body)
	var n := 4
	for k in n:
		var za := z0 + k * SEG / n
		var zb := za + SEG / n
		var zc := (za + zb) * 0.5
		var c := center_x(zc)
		var yaw := heading(zc)
		for side in [-1.0, 1.0]:
			var p := Vector3(c + side * (HALF_W + 0.6), 3.0, zc)
			var mi := MeshKit.box(seg, Vector3(0.6, 6.0, SEG / n + 0.2), p, wall, Vector3(0, yaw, 0))
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(0.6, 6.0, SEG / n + 0.2)
			cs.shape = sh
			cs.transform = mi.transform
			body.add_child(cs)
		MeshKit.box(seg, Vector3(HALF_W * 2 + 1.8, 0.6, SEG / n + 0.2), Vector3(c, 6.2, zc), ceil, Vector3(0, yaw, 0))
		MeshKit.box(seg, Vector3(0.3, 0.08, 1.4), Vector3(c, 5.85, zc), MeshKit.glow(Color(1.0, 0.8, 0.5), 2.5), Vector3(0, yaw, 0))
	if quality >= 1 and i % 2 == 0:
		var l := OmniLight3D.new()
		l.position = Vector3(center_x(z0 + 20), 5.2, z0 + 20)
		l.omni_range = 18.0
		l.light_energy = 1.3
		l.light_color = Color(1.0, 0.8, 0.5)
		seg.add_child(l)
		lamp_lights.append(l)
	# tünel ağzı
	if zone_at(z0 - 1.0).type != "tunnel":
		var c := center_x(z0)
		MeshKit.box(seg, Vector3(30, 22, 3), Vector3(c - 20.0, 11, z0 - 1.5), MeshKit.mat(Color(0.26, 0.25, 0.23), 0.95), Vector3(0, heading(z0), 0))
		MeshKit.box(seg, Vector3(30, 22, 3), Vector3(c + 20.0, 11, z0 - 1.5), MeshKit.mat(Color(0.26, 0.25, 0.23), 0.95), Vector3(0, heading(z0), 0))
		MeshKit.box(seg, Vector3(12, 14, 3), Vector3(c, 13.5, z0 - 1.5), MeshKit.mat(Color(0.26, 0.25, 0.23), 0.95), Vector3(0, heading(z0), 0))

func _biome_bridge(seg: Node3D, z0: float, z1: float, i: int) -> void:
	var water := MeshKit.mat(Color(0.03, 0.06, 0.08), 0.05, 0.2)
	var zm := (z0 + z1) * 0.5
	MeshKit.box(seg, Vector3(200, 0.2, SEG + 0.5), Vector3(center_x(zm), -7.0, zm), water)
	var rails := []
	for side in [-1.0, 1.0]:
		for k in 4:
			var zz := z0 + k * SEG / 4.0 + SEG / 8.0
			rails.append(_side_xf(zz, side, HALF_W + 0.4, heading(zz) + (PI if side > 0 else 0.0)))
		_rail_collision(seg, z0, z1, side)
	_mm(seg, _shared.rail, rails)
	var concrete := MeshKit.mat(Color(0.45, 0.44, 0.42), 0.9)
	MeshKit.box(seg, Vector3(HALF_W * 2 + 1.2, 1.2, SEG), Vector3(center_x(zm), -0.6, zm), concrete, Vector3(0, heading(zm), 0))
	if i % 2 == 0:
		MeshKit.box(seg, Vector3(3, 7, 3), Vector3(center_x(zm), -4.0, zm), concrete)

func _biome_town(seg: Node3D, z0: float, z1: float, i: int) -> void:
	for side in [-1.0, 1.0]:
		var zz := _rng.randf_range(z0 + 6.0, z1 - 6.0)
		_house(seg, Vector3(center_x(zz) + side * _rng.randf_range(13.0, 18.0), 0, zz), heading(zz) + (-PI / 2 if side > 0 else PI / 2), false, _rng.randf() < 0.85)
	_street_lamp(seg, z0 + 10.0, -1.0)
	_street_lamp(seg, z0 + 30.0, 1.0)

func _km_sign(seg: Node3D, z: float) -> void:
	var c := center_x(z)
	var p := Vector3(c - HALF_W - 1.5, 0, z)
	MeshKit.cyl(seg, 0.05, 2.2, p + Vector3(0, 1.1, 0), MeshKit.mat(Color(0.5, 0.5, 0.5), 0.5, 0.5))
	MeshKit.box(seg, Vector3(1.4, 0.5, 0.05), p + Vector3(0, 2.1, 0), MeshKit.mat(Color(0.95, 0.95, 0.9), 0.4), Vector3(0, heading(z) + PI, 0))
	var l := Label3D.new()
	l.text = "%d km" % int(round(z / 1000.0))
	l.font_size = 64
	l.pixel_size = 0.005
	l.modulate = Color(0.05, 0.05, 0.05)
	l.position = p + Vector3(0, 2.1, -0.04)
	l.rotation.y = heading(z) + PI
	seg.add_child(l)

## Tabela (yer adı / hız sınırı) – hikâye tarafından eklenir
func add_sign(z: float, text: String, color := Color(0.1, 0.25, 0.6), side := -1.0) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var c := center_x(z)
	var p := Vector3(c + side * (HALF_W + 2.0), 0, z)
	MeshKit.cyl(n, 0.06, 2.6, p + Vector3(-0.9, 1.3, 0), MeshKit.mat(Color(0.5, 0.5, 0.5), 0.5, 0.5))
	MeshKit.cyl(n, 0.06, 2.6, p + Vector3(0.9, 1.3, 0), MeshKit.mat(Color(0.5, 0.5, 0.5), 0.5, 0.5))
	MeshKit.box(n, Vector3(2.6, 1.0, 0.06), p + Vector3(0, 2.6, 0), MeshKit.mat(color, 0.4), Vector3(0, heading(z), 0))
	var l := Label3D.new()
	l.text = text
	l.font_size = 72
	l.pixel_size = 0.0055
	l.outline_size = 0
	l.modulate = Color(1, 1, 1)
	l.position = p + Vector3(0, 2.6, -0.05)
	l.rotation.y = heading(z) + PI
	n.add_child(l)
	return n

func limit_sign(z: float, limit: int) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var c := center_x(z)
	var p := Vector3(c - HALF_W - 1.2, 0, z)
	MeshKit.cyl(n, 0.05, 2.2, p + Vector3(0, 1.1, 0), MeshKit.mat(Color(0.5, 0.5, 0.5), 0.5, 0.5))
	MeshKit.cyl(n, 0.4, 0.05, p + Vector3(0, 2.3, 0), MeshKit.mat(Color(0.8, 0.05, 0.05), 0.5), Vector3(PI / 2, heading(z), 0))
	MeshKit.cyl(n, 0.32, 0.06, p + Vector3(0, 2.3, 0), MeshKit.mat(Color(0.95, 0.95, 0.95), 0.5), Vector3(PI / 2, heading(z), 0))
	var l := Label3D.new()
	l.text = str(limit)
	l.font_size = 72
	l.pixel_size = 0.005
	l.modulate = Color(0.05, 0.05, 0.05)
	l.position = p + Vector3(0, 2.3, -0.05)
	l.rotation.y = heading(z) + PI
	n.add_child(l)
	return n

func set_night(n: float) -> void:
	night = n
	for l in lamp_lights:
		if is_instance_valid(l):
			(l as Light3D).visible = n > 0.3
	var alive := []
	for l in lamp_lights:
		if is_instance_valid(l):
			alive.append(l)
	lamp_lights = alive
