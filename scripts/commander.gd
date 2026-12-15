extends Node3D
## Le commandant : le joueur parcourt son secteur à pied.

var terrain: Node3D
var speed := 9.0
var walk_t := 0.0
var legs: Array = []
var body
var walk_amt := 0.0


func _m(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func build(t: Node3D) -> void:
	terrain = t
	body = load("res://scripts/figures.gd").make("officier")
	add_child(body)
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
		walk_amt = lerp(walk_amt, 0.0, 0.2)
		body.animate(walk_t, walk_amt)
		return
	var v := dir.limit_length(1.0) * speed * delta
	var nx: float = clamp(position.x + v.x, -terrain.HALF + 14.0, terrain.HALF - 14.0)
	var nz: float = clamp(position.z + v.y, -terrain.HALF + 14.0, terrain.HALF - 14.0)
	position = Vector3(nx, terrain.walk_height(nx, nz), nz)
	var yaw := atan2(-v.x, -v.y)
	rotation.y = lerp_angle(rotation.y, yaw, 0.25)
	walk_t += delta * 9.0 * dir.length()
	walk_amt = lerp(walk_amt, 1.0, 0.2)
	body.animate(walk_t, walk_amt)


func snap() -> void:
	position.y = terrain.walk_height(position.x, position.z)
