class_name MeshKit
extends RefCounted
## Basit 3D parça üreticisi ve ortak malzemeler. Bütün modeller kodla, harici dosya gerektirmeden kurulur.

const L_WORLD := 1          # katman 1: normal dünya
const L_MIRROR_ONLY := 2    # katman 2: sadece aynalarda görünen varlıklar
const L_SHELL := 8          # katman 4: aracın dış kabuğu (sürücü kamerasında gizli)

static var _mats := {}

static func mat(color: Color, rough := 0.8, metal := 0.0, emission := Color.BLACK, emission_energy := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s|%.2f" % [color.to_html(), rough, metal, emission.to_html(), emission_energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	_mats[key] = m
	return m

static func unshaded(color: Color) -> StandardMaterial3D:
	var key := "unshaded|" + color.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m

static func glass(tint := Color(0.55, 0.65, 0.7, 0.18)) -> StandardMaterial3D:
	var key := "glass|" + tint.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

static func glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	var key := "glow|%s|%.2f" % [color.to_html(), energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m

static func _inst(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, rot := Vector3.ZERO, layer := L_WORLD) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	if material:
		mi.material_override = material
	mi.layers = layer
	parent.add_child(mi)
	return mi

static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO, layer := L_WORLD) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _inst(parent, b, pos, material, rot, layer)

static func cyl(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, rot := Vector3.ZERO, layer := L_WORLD, segments := 16, top_radius := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = radius
	c.top_radius = radius if top_radius < 0.0 else top_radius
	c.height = height
	c.radial_segments = segments
	c.rings = 1
	return _inst(parent, c, pos, material, rot, layer)

static func sphere(parent: Node3D, radius: float, pos: Vector3, material: Material, layer := L_WORLD, scale := Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 16
	s.rings = 8
	var mi := _inst(parent, s, pos, material, Vector3.ZERO, layer)
	mi.scale = scale
	return mi

static func capsule(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, rot := Vector3.ZERO, layer := L_WORLD) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = height
	c.radial_segments = 12
	c.rings = 4
	return _inst(parent, c, pos, material, rot, layer)

static func torus(parent: Node3D, inner: float, outer: float, pos: Vector3, material: Material, rot := Vector3.ZERO, layer := L_WORLD) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 32
	t.ring_segments = 10
	return _inst(parent, t, pos, material, rot, layer)

static func quad(parent: Node3D, size: Vector2, pos: Vector3, material: Material, rot := Vector3.ZERO, layer := L_WORLD) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	return _inst(parent, q, pos, material, rot, layer)

## İki nokta arasında uzanan kiriş (direk, kol, çubuk)
static func beam(parent: Node3D, a: Vector3, b: Vector3, w: float, d: float, material: Material, layer := L_WORLD) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = Vector3(w, a.distance_to(b), d)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = material
	mi.layers = layer
	parent.add_child(mi)
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	var fwd := side.cross(up).normalized()
	mi.transform = Transform3D(Basis(side, up, fwd), (a + b) * 0.5)
	return mi

## Dört köşesi verilen düzlemsel çokgen (cam, eğimli paneller için)
static func poly(parent: Node3D, pts: PackedVector3Array, material: Material, layer := L_WORLD, double_sided := true) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in range(1, pts.size() - 1):
		for k in [0, i, i + 1]:
			st.set_uv(uvs[min(k, 3)])
			st.add_vertex(pts[k])
		if double_sided:
			for k in [0, i + 1, i]:
				st.set_uv(uvs[min(k, 3)])
				st.add_vertex(pts[k])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	mi.layers = layer
	parent.add_child(mi)
	return mi

## Bir parçayı tıklanabilir/dokunulabilir hale getirir (araç içi düğmeler).
static func clickable(parent: Node3D, size: Vector3, pos: Vector3, action: String) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = 128
	a.collision_mask = 0
	a.monitoring = false
	a.position = pos
	a.set_meta("action", action)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	a.add_child(cs)
	parent.add_child(a)
	return a

static var _tex_cache := {}
## Dokuyu mipmap'li yükler (uzakta karıncalanmayı önler)
static func tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = load(path)
	var img := t.get_image()
	if img and not img.has_mipmaps():
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		t = ImageTexture.create_from_image(img)
	_tex_cache[path] = t
	return t
