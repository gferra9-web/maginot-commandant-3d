extends Node3D
## Le commandant : le joueur parcourt son secteur à pied.

var terrain: Node3D
var speed := 9.0
var walk_t := 0.0
var legs: Array = []
var body: Node3D


func _m(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func build(t: Node3D) -> void:
	terrain = t
	var bleu := _m(Color(0.34, 0.43, 0.56)) # bleu horizon
	var cuir := _m(Color(0.30, 0.20, 0.12), 0.6)
	var peau := _m(Color(0.85, 0.66, 0.54))
	var rouge := _m(Color(0.65, 0.12, 0.12))
	body = Node3D.new()
	add_child(body)
	for sx in [-0.14, 0.14]:
		var leg := Node3D.new()
		leg.position = Vector3(sx, 0.95, 0)
		body.add_child(leg)
		var lm := CapsuleMesh.new()
		lm.radius = 0.11
		lm.height = 0.95
		var li := MeshInstance3D.new()
		li.mesh = lm
		li.material_override = bleu
		li.position.y = -0.45
		leg.add_child(li)
		var boot := BoxMesh.new()
		boot.size = Vector3(0.2, 0.25, 0.32)
		var bi := MeshInstance3D.new()
		bi.mesh = boot
		bi.material_override = cuir
		bi.position = Vector3(0, -0.85, -0.05)
		leg.add_child(bi)
		legs.append(leg)
	var torso := CapsuleMesh.new()
	torso.radius = 0.26
	torso.height = 0.95
	var ti := MeshInstance3D.new()
	ti.mesh = torso
	ti.material_override = bleu
	ti.position.y = 1.35
	body.add_child(ti)
	var belt := CylinderMesh.new()
	belt.top_radius = 0.27
	belt.bottom_radius = 0.27
	belt.height = 0.08
	var be := MeshInstance3D.new()
	be.mesh = belt
	be.material_override = cuir
	be.position.y = 1.15
	body.add_child(be)
	var head := SphereMesh.new()
	head.radius = 0.15
	head.height = 0.3
	var hi := MeshInstance3D.new()
	hi.mesh = head
	hi.material_override = peau
	hi.position.y = 1.98
	body.add_child(hi)
	# képi
	var kepi := CylinderMesh.new()
	kepi.top_radius = 0.13
	kepi.bottom_radius = 0.16
	kepi.height = 0.16
	var ki := MeshInstance3D.new()
	ki.mesh = kepi
	ki.material_override = rouge
	ki.position.y = 2.14
	body.add_child(ki)
	var visor := BoxMesh.new()
	visor.size = Vector3(0.22, 0.03, 0.12)
	var vi := MeshInstance3D.new()
	vi.mesh = visor
	vi.material_override = cuir
	vi.position = Vector3(0, 2.07, -0.17)
	body.add_child(vi)
	# jumelles
	var jum := BoxMesh.new()
	jum.size = Vector3(0.18, 0.1, 0.12)
	var ji := MeshInstance3D.new()
	ji.mesh = jum
	ji.material_override = cuir
	ji.position = Vector3(0, 1.55, -0.27)
	body.add_child(ji)
	# fanion de commandement au-dessus (repérage sur la carte)
	var mark := SphereMesh.new()
	mark.radius = 0.6
	mark.height = 1.2
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.3, 0.6, 1.0)
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.no_depth_test = true
	var mi := MeshInstance3D.new()
	mi.mesh = mark
	mi.material_override = mm
	mi.position.y = 4.0
	mi.name = "Marque"
	mi.visible = false
	add_child(mi)


func set_marker(v: bool) -> void:
	$Marque.visible = v


func move(dir: Vector2, delta: float) -> void:
	if dir.length() < 0.05:
		for l in legs:
			l.rotation.x = lerp(l.rotation.x, 0.0, 0.2)
		return
	var v := dir.limit_length(1.0) * speed * delta
	var nx: float = clamp(position.x + v.x, -terrain.HALF + 14.0, terrain.HALF - 14.0)
	var nz: float = clamp(position.z + v.y, -terrain.HALF + 14.0, terrain.HALF - 14.0)
	position = Vector3(nx, terrain.walk_height(nx, nz), nz)
	var yaw := atan2(-v.x, -v.y)
	rotation.y = lerp_angle(rotation.y, yaw, 0.25)
	walk_t += delta * 9.0 * dir.length()
	for k in legs.size():
		legs[k].rotation.x = sin(walk_t + k * PI) * 0.6


func snap() -> void:
	position.y = terrain.walk_height(position.x, position.z)
