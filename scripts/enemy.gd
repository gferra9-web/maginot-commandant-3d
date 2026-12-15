extends Node3D
## Groupe ennemi (section d'infanterie ou char) qui suit un itinéraire.

const D = preload("res://scripts/data.gd")

var terrain: Node3D
var kind := "inf"
var route_name := "route"
var path: PackedVector2Array
var seg := 0
var lateral := 0.0
var hp := 100.0
var hp_max := 100.0
var speed := 3.0
var dead := false
var arrived := false
var block_timer := 0.0 # immobilisé par un obstacle
var obstacles_done := {}
var fire_cd := 0.0
var unseen_dist := 0.0 # distance parcourue hors de vue (angles morts)
var seen := false
var soldiers: Array = []
var walk_t := 0.0
var flash: MeshInstance3D
var flash_t := 0.0


func setup(t: Node3D, k: String, r: String, lat: float) -> void:
	terrain = t
	kind = k
	route_name = r
	path = t.routes[r]
	lateral = lat
	var spec: Dictionary = D.ENNEMIS[k]
	hp_max = spec["hp"]
	hp = hp_max
	speed = spec["vitesse"] * randf_range(0.9, 1.1)
	var p := path[0] + Vector2(lat, 0)
	position = Vector3(p.x, t.walk_height(p.x, p.y), p.y)
	if kind == "inf":
		_build_squad()
	else:
		_build_tank()


func _m(c: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _build_squad() -> void:
	var cloth := _m(Color(0.22, 0.25, 0.20))
	var helmet := _m(Color(0.16, 0.18, 0.15), 0.6)
	var skin := _m(Color(0.80, 0.62, 0.50))
	var offs := [Vector2(0, 0), Vector2(-1.6, 1.8), Vector2(1.6, 1.8), Vector2(0, 3.6), Vector2(-1.8, 5.0), Vector2(1.5, 5.4)]
	for o in offs:
		var s := Node3D.new()
		s.position = Vector3(o.x, 0, o.y)
		add_child(s)
		var body := CapsuleMesh.new()
		body.radius = 0.28
		body.height = 1.5
		body.radial_segments = 6
		body.rings = 2
		var b := MeshInstance3D.new()
		b.mesh = body
		b.material_override = cloth
		b.position.y = 0.85
		s.add_child(b)
		var head := SphereMesh.new()
		head.radius = 0.16
		head.height = 0.32
		head.radial_segments = 6
		head.rings = 3
		var hm := MeshInstance3D.new()
		hm.mesh = head
		hm.material_override = skin
		hm.position.y = 1.7
		s.add_child(hm)
		var hel := SphereMesh.new()
		hel.radius = 0.22
		hel.height = 0.22
		hel.is_hemisphere = true
		hel.radial_segments = 8
		hel.rings = 2
		var he := MeshInstance3D.new()
		he.mesh = hel
		he.material_override = helmet
		he.position.y = 1.76
		s.add_child(he)
		var rifle := BoxMesh.new()
		rifle.size = Vector3(0.05, 0.05, 1.1)
		var r := MeshInstance3D.new()
		r.mesh = rifle
		r.material_override = _m(Color(0.2, 0.15, 0.1))
		r.position = Vector3(0.25, 1.15, -0.3)
		r.rotation.x = 0.4
		s.add_child(r)
		soldiers.append(s)
	_build_flash(Vector3(0, 1.3, -0.8))


func _build_tank() -> void:
	var hull := _m(Color(0.30, 0.31, 0.28), 0.7, 0.2)
	var track := _m(Color(0.12, 0.12, 0.11), 0.9)
	var body := Node3D.new()
	add_child(body)
	var b := BoxMesh.new()
	b.size = Vector3(2.9, 1.2, 5.6)
	var bi := MeshInstance3D.new()
	bi.mesh = b
	bi.material_override = hull
	bi.position.y = 1.1
	body.add_child(bi)
	for sx in [-1.6, 1.6]:
		var t := BoxMesh.new()
		t.size = Vector3(0.7, 1.0, 5.9)
		var ti := MeshInstance3D.new()
		ti.mesh = t
		ti.material_override = track
		ti.position = Vector3(sx, 0.6, 0)
		body.add_child(ti)
	var tur := BoxMesh.new()
	tur.size = Vector3(2.0, 0.9, 2.4)
	var tu := MeshInstance3D.new()
	tu.mesh = tur
	tu.material_override = hull
	tu.position = Vector3(0, 2.15, 0.3)
	body.add_child(tu)
	var gun := CylinderMesh.new()
	gun.top_radius = 0.07
	gun.bottom_radius = 0.09
	gun.height = 2.6
	gun.radial_segments = 6
	var g := MeshInstance3D.new()
	g.mesh = gun
	g.material_override = track
	g.rotation.x = PI * 0.5
	g.position = Vector3(0, 2.15, -2.0)
	body.add_child(g)
	# croix de nationalité stylisée
	var cross := _m(Color(0.9, 0.9, 0.9))
	for side in [-1.0, 1.0]:
		var c1 := BoxMesh.new()
		c1.size = Vector3(0.02, 0.5, 0.12)
		var ci := MeshInstance3D.new()
		ci.mesh = c1
		ci.material_override = cross
		ci.position = Vector3(side * 1.46, 1.2, 0.6)
		body.add_child(ci)
		var c2 := BoxMesh.new()
		c2.size = Vector3(0.02, 0.12, 0.5)
		var cj := MeshInstance3D.new()
		cj.mesh = c2
		cj.material_override = cross
		cj.position = Vector3(side * 1.46, 1.2, 0.6)
		body.add_child(cj)
	_build_flash(Vector3(0, 2.15, -3.5))


func _build_flash(pos: Vector3) -> void:
	flash = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.35 if kind == "inf" else 0.8
	s.height = s.radius * 2.0
	flash.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.8, 0.3)
	flash.material_override = m
	flash.position = pos
	flash.visible = false
	add_child(flash)


func show_flash() -> void:
	flash.visible = true
	flash_t = 0.07


func damage(amount: float) -> void:
	if dead:
		return
	hp -= amount
	if kind == "inf":
		var alive := int(ceil(max(hp, 0.0) / hp_max * soldiers.size()))
		for k in soldiers.size():
			var s: Node3D = soldiers[k]
			if k >= alive and s.visible:
				s.rotation.x = -PI * 0.5
				s.position.y = 0.3
	if hp <= 0.0:
		dead = true


func world_pos() -> Vector3:
	return global_position + Vector3(0, 1.5 if kind == "inf" else 2.0, 0)


func advance(delta: float, slow_factor: float) -> void:
	if dead or arrived:
		return
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			flash.visible = false
	if block_timer > 0.0:
		block_timer -= delta
		return
	if seg >= path.size() - 1:
		arrived = true
		return
	var a := path[seg]
	var b := path[seg + 1]
	var dir := (b - a).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var goal := b + perp * lateral
	var cur := Vector2(position.x, position.z)
	var to := goal - cur
	var spd := speed * slow_factor
	if terrain.is_forest(cur.x, cur.y):
		spd *= 0.75
	if position.y < terrain.WATER_Y - 0.1 and not terrain.on_bridge(cur.x, cur.y):
		spd *= 0.5 # passage à gué
	var step := spd * delta
	if to.length() <= step + 0.5:
		seg += 1
	var mv := to.normalized() * minf(step, to.length())
	cur += mv
	if not seen:
		unseen_dist += mv.length()
	var y: float = terrain.walk_height(cur.x, cur.y)
	position = Vector3(cur.x, y, cur.y)
	if mv.length() > 0.001:
		var yaw := atan2(-mv.x, -mv.y)
		rotation.y = lerp_angle(rotation.y, yaw, clamp(delta * 4.0, 0.0, 1.0))
	if kind == "char":
		var n: Vector3 = terrain.normal_at(cur.x, cur.y)
		var local_n := n.rotated(Vector3.UP, -rotation.y)
		rotation.x = lerp(rotation.x, atan2(local_n.z, local_n.y), 0.1)
	else:
		walk_t += delta * spd * 2.2
		for k in soldiers.size():
			var s: Node3D = soldiers[k]
			if s.rotation.x == 0.0:
				s.position.y = abs(sin(walk_t + k)) * 0.12
