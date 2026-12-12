extends Node3D
## Dikiz aynasına asılı tespih: aracın ivmesine göre gerçek sarkaç gibi sallanır.
## Hikâyede imamın verdiği tespih alınırsa görünür.

var car: RigidBody3D
var angle := Vector2.ZERO     # x: ileri-geri, y: sağ-sol salınım
var ang_vel := Vector2.ZERO
var _last_vel := Vector3.ZERO
var _beads: Node3D
var glow := 0.0               # korku sırasında hafif parlar
var _glow_mat: StandardMaterial3D

func _ready() -> void:
	_beads = Node3D.new()
	_beads.scale = Vector3.ONE * 0.7
	add_child(_beads)
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(0.12, 0.07, 0.04)
	_glow_mat.roughness = 0.35
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color(1.0, 0.75, 0.4)
	_glow_mat.emission_energy_multiplier = 0.0
	var n := 21
	for i in n:
		var a := TAU * i / n
		var p := Vector3(sin(a) * 0.02, -0.05 - cos(a) * 0.045, 0)
		MeshKit.sphere(_beads, 0.0045, p, _glow_mat)
	MeshKit.cyl(_beads, 0.003, 0.03, Vector3(0, -0.12, 0), _glow_mat)
	MeshKit.sphere(_beads, 0.006, Vector3(0, -0.1, 0), _glow_mat)

func _physics_process(delta: float) -> void:
	if car == null:
		return
	var v := car.linear_velocity
	var acc := (v - _last_vel) / maxf(delta, 0.001)
	_last_vel = v
	var local_acc := car.global_transform.basis.inverse() * acc
	# sarkaç: ivmenin tersine savrulur
	var g := 9.8
	var L := 0.12
	ang_vel.x += (-g / L * sin(angle.x) - local_acc.z / L * cos(angle.x)) * delta
	ang_vel.y += (-g / L * sin(angle.y) + local_acc.x / L * cos(angle.y)) * delta
	ang_vel *= 0.985
	angle += ang_vel * delta
	angle = angle.clamp(Vector2(-1.2, -1.2), Vector2(1.2, 1.2))
	_beads.rotation = Vector3(angle.x, 0, angle.y)
	glow = move_toward(glow, 0.0, delta * 0.5)
	_glow_mat.emission_energy_multiplier = glow * 2.0
