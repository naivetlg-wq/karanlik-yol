class_name Ghosts
extends RefCounted
## Paranormal varlıkların modelleri (kodla kurulur): beyaz gelinlikli kadın, siyah figür,
## arka koltuk yolcusu, yüz, sürünen yaratık, geyik, yol kenarı insanları, imam ve el izleri.

static func _pale() -> StandardMaterial3D:
	return MeshKit.mat(Color(0.72, 0.7, 0.66), 0.9, 0.0, Color(0.6, 0.65, 0.7), 0.4)

static func _face(p: Node3D, pos: Vector3, layer: int, scale := 1.0, mouth_open := true) -> Node3D:
	var head := Node3D.new()
	head.position = pos
	head.scale = Vector3.ONE * scale
	p.add_child(head)
	MeshKit.sphere(head, 0.12, Vector3.ZERO, _pale(), layer, Vector3(0.9, 1.15, 0.95))
	var black := MeshKit.unshaded(Color(0, 0, 0))
	MeshKit.sphere(head, 0.028, Vector3(-0.042, 0.025, 0.095), black, layer, Vector3(1.0, 1.3, 0.6))
	MeshKit.sphere(head, 0.028, Vector3(0.042, 0.025, 0.095), black, layer, Vector3(1.0, 1.3, 0.6))
	if mouth_open:
		MeshKit.sphere(head, 0.03, Vector3(0, -0.06, 0.1), black, layer, Vector3(0.8, 1.6, 0.5))
	var hair := MeshKit.mat(Color(0.01, 0.01, 0.012), 0.8)
	MeshKit.sphere(head, 0.13, Vector3(0, 0.03, -0.02), hair, layer, Vector3(0.98, 1.05, 1.0))
	MeshKit.box(head, Vector3(0.26, 0.55, 0.06), Vector3(0, -0.22, -0.08), hair, Vector3.ZERO, layer)
	MeshKit.box(head, Vector3(0.05, 0.42, 0.08), Vector3(-0.115, -0.16, 0.03), hair, Vector3.ZERO, layer)
	MeshKit.box(head, Vector3(0.05, 0.42, 0.08), Vector3(0.115, -0.16, 0.03), hair, Vector3.ZERO, layer)
	return head

## Yolun ortasındaki gizemli kadın (beyaz gelinlik, uzun siyah saç)
static func woman(parent: Node3D, layer := MeshKit.L_WORLD) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var dress := MeshKit.mat(Color(0.78, 0.77, 0.72), 0.95, 0.0, Color(0.7, 0.75, 0.8), 0.3)
	MeshKit.cyl(n, 0.42, 1.1, Vector3(0, 0.55, 0), dress, Vector3.ZERO, layer, 10, 0.18)
	MeshKit.capsule(n, 0.17, 0.6, Vector3(0, 1.3, 0), dress, Vector3.ZERO, layer)
	MeshKit.capsule(n, 0.045, 0.75, Vector3(-0.23, 1.15, 0.02), _pale(), Vector3(0, 0, 0.12), layer)
	MeshKit.capsule(n, 0.045, 0.75, Vector3(0.23, 1.15, 0.02), _pale(), Vector3(0, 0, -0.12), layer)
	MeshKit.cyl(n, 0.05, 0.12, Vector3(0, 1.62, 0), _pale(), Vector3.ZERO, layer)
	var head := _face(n, Vector3(0, 1.78, 0), layer)
	head.name = "Head"
	return n

## Yol kenarında duran uzun siyah figür, kırmızı gözler
static func shadow_figure(parent: Node3D, layer := MeshKit.L_WORLD) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var black := MeshKit.mat(Color(0.008, 0.008, 0.01), 1.0)
	MeshKit.capsule(n, 0.28, 1.9, Vector3(0, 1.15, 0), black, Vector3.ZERO, layer)
	MeshKit.capsule(n, 0.06, 1.3, Vector3(-0.33, 1.15, 0), black, Vector3(0, 0, 0.08), layer)
	MeshKit.capsule(n, 0.06, 1.3, Vector3(0.33, 1.15, 0), black, Vector3(0, 0, -0.08), layer)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 2.25, 0)
	n.add_child(head)
	MeshKit.sphere(head, 0.17, Vector3.ZERO, black, layer, Vector3(0.9, 1.2, 0.9))
	MeshKit.sphere(head, 0.025, Vector3(-0.055, 0.02, 0.14), MeshKit.glow(Color(1, 0.08, 0.04), 6.0), layer)
	MeshKit.sphere(head, 0.025, Vector3(0.055, 0.02, 0.14), MeshKit.glow(Color(1, 0.08, 0.04), 6.0), layer)
	return n

## Yol kenarındaki garip, solgun insanlar
static func stranger(parent: Node3D, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var cloth := MeshKit.mat([Color(0.15, 0.14, 0.12), Color(0.2, 0.17, 0.15), Color(0.1, 0.1, 0.12)][rng.randi() % 3], 0.95)
	MeshKit.capsule(n, 0.22, 1.25, Vector3(0, 0.95, 0), cloth)
	MeshKit.capsule(n, 0.07, 0.75, Vector3(-0.27, 1.05, 0), cloth)
	MeshKit.capsule(n, 0.07, 0.75, Vector3(0.27, 1.05, 0), cloth)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.72, 0)
	n.add_child(head)
	MeshKit.sphere(head, 0.12, Vector3.ZERO, _pale(), 1, Vector3(0.9, 1.1, 0.95))
	var black := MeshKit.unshaded(Color(0, 0, 0))
	MeshKit.sphere(head, 0.025, Vector3(-0.04, 0.02, 0.1), black)
	MeshKit.sphere(head, 0.025, Vector3(0.04, 0.02, 0.1), black)
	return n

## Arka koltukta oturan yolcu (eğik baş, uzun saç)
static func passenger(parent: Node3D, layer: int) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var dress := MeshKit.mat(Color(0.7, 0.69, 0.65), 0.95, 0.0, Color(0.6, 0.65, 0.7), 0.35)
	MeshKit.capsule(n, 0.17, 0.62, Vector3(0, 0.32, 0), dress, Vector3(-0.15, 0, 0), layer)
	MeshKit.box(n, Vector3(0.36, 0.16, 0.45), Vector3(0, 0.0, 0.2), dress, Vector3.ZERO, layer)
	MeshKit.capsule(n, 0.045, 0.55, Vector3(-0.2, 0.22, 0.12), _pale(), Vector3(-0.9, 0, 0), layer)
	MeshKit.capsule(n, 0.045, 0.55, Vector3(0.2, 0.22, 0.12), _pale(), Vector3(-0.9, 0, 0), layer)
	var head := _face(n, Vector3(0, 0.78, 0.04), layer)
	head.name = "Head"
	head.rotation = Vector3(0.35, 0, 0.25)
	return n

## Sadece bir yüz (cam / ayna korkuları)
static func face(parent: Node3D, layer: int) -> Node3D:
	return _face(parent, Vector3.ZERO, layer, 1.0, true)

## Dört ayak üstünde koşan yaratık
static func creature(parent: Node3D, layer := MeshKit.L_WORLD) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var skin := MeshKit.mat(Color(0.12, 0.1, 0.09), 0.85)
	MeshKit.capsule(n, 0.25, 1.4, Vector3(0, 1.0, 0), skin, Vector3(PI / 2 - 0.3, 0, 0), layer)
	for k in 4:
		var leg := Node3D.new()
		leg.name = "Leg%d" % k
		leg.position = Vector3(-0.28 if k % 2 == 0 else 0.28, 1.05, 0.45 if k < 2 else -0.45)
		n.add_child(leg)
		MeshKit.capsule(leg, 0.06, 1.2, Vector3(0, -0.55, 0), skin, Vector3.ZERO, layer)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.35, 0.85)
	n.add_child(head)
	MeshKit.sphere(head, 0.18, Vector3.ZERO, skin, layer, Vector3(0.9, 0.8, 1.2))
	MeshKit.sphere(head, 0.03, Vector3(-0.07, 0.04, 0.18), MeshKit.glow(Color(1, 0.85, 0.3), 5.0), layer)
	MeshKit.sphere(head, 0.03, Vector3(0.07, 0.04, 0.18), MeshKit.glow(Color(1, 0.85, 0.3), 5.0), layer)
	MeshKit.box(head, Vector3(0.16, 0.03, 0.06), Vector3(0, -0.08, 0.17), MeshKit.unshaded(Color(0.6, 0.55, 0.5)), Vector3.ZERO, layer)
	return n

## Yola çıkan geyik (çarpışma gövdeli)
static func deer(parent: Node3D) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var fur := MeshKit.mat(Color(0.35, 0.24, 0.14), 0.95)
	MeshKit.capsule(n, 0.3, 1.4, Vector3(0, 1.05, 0), fur, Vector3(PI / 2, 0, 0))
	for p in [Vector3(-0.18, 0.45, 0.45), Vector3(0.18, 0.45, 0.45), Vector3(-0.18, 0.45, -0.45), Vector3(0.18, 0.45, -0.45)]:
		MeshKit.cyl(n, 0.045, 0.9, p, fur)
	MeshKit.cyl(n, 0.1, 0.6, Vector3(0, 1.4, 0.65), fur, Vector3(0.6, 0, 0))
	MeshKit.sphere(n, 0.13, Vector3(0, 1.68, 0.85), fur, 1, Vector3(0.8, 0.8, 1.3))
	MeshKit.sphere(n, 0.025, Vector3(-0.07, 1.72, 0.95), MeshKit.glow(Color(0.8, 1.0, 0.7), 6.0))
	MeshKit.sphere(n, 0.025, Vector3(0.07, 1.72, 0.95), MeshKit.glow(Color(0.8, 1.0, 0.7), 6.0))
	var horn := MeshKit.mat(Color(0.5, 0.45, 0.35), 0.8)
	MeshKit.beam(n, Vector3(-0.06, 1.78, 0.82), Vector3(-0.25, 2.15, 0.75), 0.025, 0.025, horn)
	MeshKit.beam(n, Vector3(0.06, 1.78, 0.82), Vector3(0.25, 2.15, 0.75), 0.025, 0.025, horn)
	return n

## İmam (hikâyenin başında) – sade, saygılı bir figür
static func imam(parent: Node3D) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var robe := MeshKit.mat(Color(0.18, 0.2, 0.22), 0.95)
	var white := MeshKit.mat(Color(0.88, 0.88, 0.85), 0.9)
	MeshKit.cyl(n, 0.32, 1.35, Vector3(0, 0.68, 0), robe, Vector3.ZERO, 1, 12, 0.24)
	MeshKit.capsule(n, 0.075, 0.68, Vector3(-0.3, 1.05, 0.02), robe, Vector3(0.1, 0, -0.08))
	MeshKit.capsule(n, 0.075, 0.68, Vector3(0.3, 1.05, 0.02), robe, Vector3(0.1, 0, 0.08))
	MeshKit.capsule(n, 0.2, 0.55, Vector3(0, 1.28, 0), robe)
	MeshKit.sphere(n, 0.12, Vector3(0, 1.58, 0), MeshKit.mat(Color(0.72, 0.56, 0.44), 0.8), 1, Vector3(0.9, 1.1, 0.95))
	MeshKit.sphere(n, 0.1, Vector3(0, 1.5, 0.05), MeshKit.mat(Color(0.85, 0.85, 0.82), 0.9), 1, Vector3(0.9, 0.9, 0.7))  # sakal
	MeshKit.cyl(n, 0.125, 0.12, Vector3(0, 1.7, 0), white)   # takke
	return n

## Cam üzerinde el izi (ıslak, kirli)
static func hand_print(parent: Node3D, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/hand.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.6, 0.55, 0.5, 1.0)
	var q := MeshKit.quad(parent, Vector2(0.22, 0.22), pos, m, rot)
	q.rotate_object_local(Vector3(0, 0, 1), randf_range(-0.5, 0.5))
	return q
