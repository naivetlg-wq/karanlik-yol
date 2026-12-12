class_name GasStation
extends Node3D
## Benzin istasyonu: kanopi, pompalar, market, görevli. Oyuncu istasyonda durunca
## yakıt alma / kahve / yiyecek menüsü açılır. Gece paranormal olaylara sahne olabilir.

var road: Road
var z_center := 4050.0
var side := -1.0
var lights: Array = []
var attendant: Node3D
var pump_pos: Vector3
var _lamp_mats: Array = []

func setup(r: Road, zc: float, label := "PETROL") -> void:
	road = r
	z_center = zc
	var c := road.center_x(zc)
	var yaw := road.heading(zc)
	var base := Vector3(c + side * 16.0, 0.0, zc)
	position = base
	rotation.y = yaw
	road.pads.append({"z0": zc - 45.0, "z1": zc + 45.0, "lat0": -28.0, "lat1": -4.0})
	var asphalt := MeshKit.mat(Color(0.13, 0.13, 0.14), 0.85)
	MeshKit.box(self, Vector3(22, 0.04, 84), Vector3(0, 0.03, 0), asphalt)
	# kanopi
	var roof := MeshKit.mat(Color(0.85, 0.85, 0.85), 0.5)
	var red := MeshKit.mat(Color(0.7, 0.08, 0.06), 0.5)
	MeshKit.box(self, Vector3(12, 0.5, 18), Vector3(1, 5.2, 0), roof)
	MeshKit.box(self, Vector3(12.1, 0.35, 18.1), Vector3(1, 5.0, 0), red)
	for p in [Vector3(-3.5, 2.5, -6), Vector3(5.5, 2.5, -6), Vector3(-3.5, 2.5, 6), Vector3(5.5, 2.5, 6)]:
		MeshKit.box(self, Vector3(0.4, 5.0, 0.4), p, roof)
	for k in 3:
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color(1, 1, 1)
		lm.emission_enabled = true
		lm.emission = Color(0.9, 0.95, 1.0)
		lm.emission_energy_multiplier = 3.0
		_lamp_mats.append(lm)
		MeshKit.box(self, Vector3(2.0, 0.05, 0.6), Vector3(1, 4.93, -5 + k * 5), lm)
	for k in 2:
		var l := OmniLight3D.new()
		l.position = Vector3(1, 4.4, -3 + k * 6)
		l.omni_range = 16.0
		l.light_energy = 1.6
		l.light_color = Color(0.9, 0.95, 1.0)
		add_child(l)
		lights.append(l)
	# pompalar
	for pz in [-3.0, 3.0]:
		MeshKit.box(self, Vector3(1.2, 0.2, 2.2), Vector3(1, 0.1, pz), MeshKit.mat(Color(0.5, 0.5, 0.5), 0.8))
		MeshKit.box(self, Vector3(0.6, 1.8, 0.9), Vector3(1, 1.1, pz), red)
		MeshKit.box(self, Vector3(0.62, 0.4, 0.5), Vector3(1, 1.6, pz), MeshKit.glow(Color(0.3, 1, 0.5), 1.2))
		MeshKit.box(self, Vector3(0.08, 0.3, 0.08), Vector3(1.35, 1.1, pz + 0.3), MeshKit.mat(Color(0.05, 0.05, 0.05), 0.6))
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.2, 2.0, 2.2)
		cs.shape = sh
		cs.position = Vector3(1, 1.0, pz)
		body.add_child(cs)
		add_child(body)
	pump_pos = to_global(Vector3(-1.5, 0, 0))
	# market
	var wall := MeshKit.mat(Color(0.75, 0.72, 0.65), 0.9)
	MeshKit.box(self, Vector3(8, 3.6, 12), Vector3(-7.5, 1.8, 0), wall)
	MeshKit.box(self, Vector3(0.05, 1.8, 7), Vector3(-3.47, 1.5, 0), MeshKit.glow(Color(1.0, 0.85, 0.6), 1.4))
	MeshKit.box(self, Vector3(0.1, 0.8, 8), Vector3(-3.4, 3.9, 0), red)
	var lbl := Label3D.new()
	lbl.text = label
	lbl.font_size = 96
	lbl.pixel_size = 0.008
	lbl.modulate = Color(1, 1, 1)
	lbl.position = Vector3(-3.3, 3.9, 0)
	lbl.rotation.y = PI / 2 * side * -1.0
	add_child(lbl)
	var mbody := StaticBody3D.new()
	var mcs := CollisionShape3D.new()
	var msh := BoxShape3D.new()
	msh.size = Vector3(8, 3.6, 12)
	mcs.shape = msh
	mcs.position = Vector3(-7.5, 1.8, 0)
	mbody.add_child(mcs)
	add_child(mbody)
	# yüksek fiyat panosu
	MeshKit.box(self, Vector3(0.3, 7, 0.3), Vector3(9.5, 3.5, -30), roof)
	MeshKit.box(self, Vector3(2.0, 2.4, 0.3), Vector3(9.5, 7.0, -30), red)
	var price := Label3D.new()
	price.text = "BENZİN\n%.2f TL" % GameState.FUEL_PRICE
	price.font_size = 64
	price.pixel_size = 0.009
	price.position = Vector3(9.5, 7.0, -30.2)
	price.rotation.y = PI
	price.modulate = Color(1.0, 0.9, 0.3)
	add_child(price)
	# görevli
	attendant = Node3D.new()
	attendant.position = Vector3(-1.0, 0, 5.0)
	add_child(attendant)
	var cloth := MeshKit.mat(Color(0.15, 0.2, 0.35), 0.9)
	MeshKit.capsule(attendant, 0.25, 1.2, Vector3(0, 0.95, 0), cloth)
	MeshKit.sphere(attendant, 0.14, Vector3(0, 1.72, 0), MeshKit.mat(Color(0.75, 0.6, 0.48), 0.8))
	MeshKit.box(attendant, Vector3(0.3, 0.08, 0.3), Vector3(0, 1.86, 0), MeshKit.mat(Color(0.1, 0.1, 0.1), 0.8))
	MeshKit.capsule(attendant, 0.09, 0.8, Vector3(0.3, 1.0, 0), cloth)
	MeshKit.capsule(attendant, 0.09, 0.8, Vector3(-0.3, 1.0, 0), cloth)

func player_inside(pos: Vector3) -> bool:
	var lp := to_local(pos)
	return absf(lp.z) < 14.0 and lp.x > -4.0 and lp.x < 9.0

func flicker(t: float) -> void:
	var on := fmod(t, 0.23) > 0.08
	for l in lights:
		(l as OmniLight3D).visible = on
	for m in _lamp_mats:
		(m as StandardMaterial3D).emission_energy_multiplier = 3.0 if on else 0.1

func lights_normal() -> void:
	for l in lights:
		(l as OmniLight3D).visible = true
	for m in _lamp_mats:
		(m as StandardMaterial3D).emission_energy_multiplier = 3.0
