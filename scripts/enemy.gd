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
var ally := false          # char français de contre-attaque
var assault_target = null  # ouvrage visé par un groupe d'assaut
var waiting := false       # bloqué devant un pont détruit
var hit_by := {}           # ouvrage -> instant du dernier coup (tirs croisés)
# avion
var air_target = null
var air_state := "approche"
var bomb_done := false
var gone := false
# instinct de survie (sections à pied)
var etat := "marche"      # marche, abri_go, abri, bond
var cover_pos := Vector2.ZERO
var cover_dir := 0.0
var cover_quality := 1.0
var cover_t := 0.0
var bond_t := 0.0
var spread := 1.0
var calm_t := 0.0
var next_cover_ok := 0.0
var prone := false


func setup(t: Node3D, k: String, r: String, lat: float, hp_mult := 1.0, speed_mult := 1.0) -> void:
	terrain = t
	kind = k
	route_name = r
	path = t.routes[r]
	lateral = lat
	var spec: Dictionary = D.ENNEMIS[k]
	hp_max = spec["hp"] * hp_mult
	hp = hp_max
	speed = spec["vitesse"] * randf_range(0.9, 1.1) * speed_mult
	var p := path[0] + Vector2(lat, 0)
	position = Vector3(p.x, t.walk_height(p.x, p.y), p.y)
	match kind:
		"inf":
			_build_squad(6)
		"assaut":
			_build_squad(4)
		"genie":
			_build_squad(4)
			var planks := _m(Color(0.45, 0.34, 0.2))
			for k2 in 2:
				var b := BoxMesh.new()
				b.size = Vector3(0.5, 0.15, 3.2)
				var bi := MeshInstance3D.new()
				bi.mesh = b
				bi.material_override = planks
				bi.position = Vector3(-0.8 + k2 * 1.6, 1.75, 1.8 + k2 * 1.8)
				add_child(bi)
		"avion":
			_build_plane()
			position = Vector3(p.x + lat * 12.0, 75.0, p.y - 20.0)
		_:
			_build_tank()


## Char B1 bis français de la réserve (contre-attaque).
func setup_ally(t: Node3D, from: Vector2, to: Vector2) -> void:
	terrain = t
	kind = "char"
	ally = true
	route_name = ""
	path = PackedVector2Array([from, to])
	hp_max = 500.0
	hp = hp_max
	speed = 7.0
	position = Vector3(from.x, t.walk_height(from.x, from.y), from.y)
	_build_tank(true)


func _build_plane() -> void:
	var body := _m(Color(0.42, 0.45, 0.40), 0.6, 0.2)
	var under := _m(Color(0.55, 0.62, 0.68), 0.6, 0.2)
	var dark := _m(Color(0.1, 0.1, 0.1))
	var f := BoxMesh.new()
	f.size = Vector3(1.4, 1.4, 11.0)
	var fi := MeshInstance3D.new()
	fi.mesh = f
	fi.material_override = body
	add_child(fi)
	for sx in [-1, 1]:
		var w1 := BoxMesh.new()
		w1.size = Vector3(3.6, 0.25, 2.4)
		var wi := MeshInstance3D.new()
		wi.mesh = w1
		wi.material_override = under
		wi.position = Vector3(sx * 2.4, -0.5, -1.0)
		wi.rotation.z = sx * -0.35
		add_child(wi)
		var w2 := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(4.2, 0.22, 2.0)
		w2.mesh = wm
		w2.material_override = under
		w2.position = Vector3(sx * 6.0, -0.75, -1.0)
		w2.rotation.z = sx * 0.12
		add_child(w2)
		var g := BoxMesh.new()
		g.size = Vector3(0.35, 1.4, 0.8)
		var gi := MeshInstance3D.new()
		gi.mesh = g
		gi.material_override = body
		gi.position = Vector3(sx * 2.0, -1.4, -1.6)
		add_child(gi)
	var tail := BoxMesh.new()
	tail.size = Vector3(4.4, 0.2, 1.4)
	var ti := MeshInstance3D.new()
	ti.mesh = tail
	ti.material_override = under
	ti.position = Vector3(0, 0.2, 5.0)
	add_child(ti)
	var fin := BoxMesh.new()
	fin.size = Vector3(0.2, 1.8, 1.4)
	var fni := MeshInstance3D.new()
	fni.mesh = fin
	fni.material_override = body
	fni.position = Vector3(0, 1.1, 5.0)
	add_child(fni)
	var prop := BoxMesh.new()
	prop.size = Vector3(3.0, 0.2, 0.1)
	var pi := MeshInstance3D.new()
	pi.mesh = prop
	pi.material_override = dark
	pi.position = Vector3(0, 0, -5.6)
	pi.name = "Helice"
	add_child(pi)
	_build_flash(Vector3(0, -1.2, 0))


func _m(c: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _build_squad(n: int) -> void:
	var offs := [Vector2(0, 0), Vector2(-1.6, 1.8), Vector2(1.6, 1.8), Vector2(0, 3.6), Vector2(-1.8, 5.0), Vector2(1.5, 5.4)]
	for o in offs.slice(0, n):
		var s: Node3D = load("res://scripts/figures.gd").make("allemand")
		s.position = Vector3(o.x, 0, o.y)
		s.set_meta("off", Vector2(o.x, o.y - 2.5))
		s.rotation.y = randf_range(-0.15, 0.15)
		add_child(s)
		soldiers.append(s)
	_build_flash(Vector3(0, 1.3, -0.8))


static var _mesh_cache := {}


func _build_tank(french := false) -> void:
	var key := "b1" if french else "pz"
	if not _mesh_cache.has(key):
		_mesh_cache[key] = _b1_mesh() if french else _panzer_mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_cache[key]
	add_child(mi)
	if french:
		_build_flash(Vector3(0.55, 1.3, -3.9))
	else:
		_build_flash(Vector3(0, 2.75, -3.9))


static func _wheels(k, x: float, zs: Array, r: float, y: float, c: Color, hub: Color) -> void:
	for z in zs:
		k.cyl(r, r, 0.32, Vector3(x, y, z), c, Vector3(0, 0, PI * 0.5), 12)
		k.cyl(r * 0.35, r * 0.35, 0.36, Vector3(x, y, z), hub, Vector3(0, 0, PI * 0.5), 8)


static func _panzer_mesh() -> ArrayMesh:
	var k = load("res://scripts/mesh_kit.gd").new()
	var g := Color(0.30, 0.31, 0.31)
	var gd := Color(0.22, 0.23, 0.23)
	var trk := Color(0.10, 0.10, 0.09)
	var rub := Color(0.14, 0.14, 0.13)
	var wh := Color(0.92, 0.92, 0.9)
	var bk := Color(0.05, 0.05, 0.05)
	# caisse
	k.box(Vector3(2.3, 1.0, 5.2), Vector3(0, 1.15, 0), g)
	k.box(Vector3(2.3, 0.9, 1.0), Vector3(0, 1.0, -2.8), g, Vector3(-0.55, 0, 0))
	k.box(Vector3(2.9, 0.7, 3.4), Vector3(0, 1.95, -0.2), g)
	k.box(Vector3(2.9, 0.5, 0.9), Vector3(0, 1.85, -2.1), g, Vector3(-0.35, 0, 0))
	k.box(Vector3(1.1, 0.3, 0.35), Vector3(-0.6, 2.15, -2.05), gd) # visière du pilote
	k.box(Vector3(0.35, 0.18, 0.12), Vector3(-0.6, 2.15, -2.24), bk)
	# garde-boue
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.6, 0.08, 6.0), Vector3(sx * 1.45, 1.66, -0.1), gd)
	# train de roulement
	for sx in [-1.25, 1.25]:
		k.box(Vector3(0.55, 0.2, 5.4), Vector3(sx, 1.5, -0.1), trk)
		k.box(Vector3(0.55, 0.15, 4.6), Vector3(sx, 0.1, 0.0), trk)
		_wheels(k, sx, [-1.85, -1.1, -0.35, 0.4, 1.15, 1.9], 0.42, 0.52, rub, g)
		_wheels(k, sx, [-2.75], 0.38, 0.95, g, gd)
		_wheels(k, sx, [2.7], 0.36, 0.85, g, gd)
		for z in [-1.4, 0.0, 1.4]:
			k.cyl(0.13, 0.13, 0.25, Vector3(sx, 1.33, z), rub, Vector3(0, 0, PI * 0.5), 6)
	# tourelle
	k.box(Vector3(2.0, 0.85, 2.3), Vector3(0, 2.72, 0.2), g)
	k.box(Vector3(1.6, 0.25, 2.0), Vector3(0, 3.25, 0.25), g)
	k.box(Vector3(1.5, 0.7, 0.4), Vector3(0, 2.7, -1.05), gd) # masque
	k.cyl(0.08, 0.1, 2.4, Vector3(0, 2.7, -2.3), gd, Vector3(PI * 0.5, 0, 0), 8)
	k.cyl(0.13, 0.13, 0.25, Vector3(0, 2.7, -3.5), gd, Vector3(PI * 0.5, 0, 0), 8)
	k.cyl(0.38, 0.42, 0.45, Vector3(0, 3.55, 0.95), g, Vector3.ZERO, 10) # tourelleau
	k.box(Vector3(0.7, 0.55, 0.9), Vector3(0, 2.75, 1.6), gd) # coffre arrière
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.06, 0.55, 0.7), Vector3(sx * 1.02, 2.75, 0.0), gd) # trappes latérales
	# arrière : échappements, outils, antenne
	k.cyl(0.18, 0.18, 1.6, Vector3(0, 1.0, 2.68), gd, Vector3(0, 0, PI * 0.5), 8)
	k.box(Vector3(0.12, 0.1, 2.2), Vector3(1.1, 1.75, 0.6), Color(0.35, 0.25, 0.15))
	k.cyl(0.015, 0.015, 2.4, Vector3(-1.2, 3.1, 1.3), bk, Vector3.ZERO, 4)
	# croix de nationalité (blanche cernée de noir)
	for pos in [Vector3(1.47, 1.95, 0.4), Vector3(-1.47, 1.95, 0.4)]:
		k.box(Vector3(0.03, 0.72, 0.22), pos, wh)
		k.box(Vector3(0.03, 0.22, 0.72), pos, wh)
		k.box(Vector3(0.04, 0.6, 0.1), pos, bk)
		k.box(Vector3(0.04, 0.1, 0.6), pos, bk)
	k.box(Vector3(0.6, 0.18, 0.03), Vector3(0, 2.0, 1.53), wh)
	k.box(Vector3(0.18, 0.6, 0.03), Vector3(0, 2.0, 1.53), wh)
	return k.build()


static func _b1_mesh() -> ArrayMesh:
	var k = load("res://scripts/mesh_kit.gd").new()
	var kh := Color(0.42, 0.40, 0.26)
	var br := Color(0.36, 0.27, 0.17)
	var gr := Color(0.24, 0.30, 0.18)
	var trk := Color(0.11, 0.11, 0.10)
	var dk := Color(0.18, 0.18, 0.15)
	# caisse haute et étroite entre les chenilles
	k.box(Vector3(1.7, 1.7, 5.8), Vector3(0, 1.75, 0.1), kh)
	k.box(Vector3(1.7, 1.0, 1.0), Vector3(0, 2.25, -2.9), kh, Vector3(-0.9, 0, 0))
	# grands caissons de chenilles enveloppants
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.55, 2.1, 6.6), Vector3(sx * 1.15, 1.25, 0), kh)
		k.cyl(1.05, 1.05, 0.56, Vector3(sx * 1.15, 1.25, -3.2), kh, Vector3(0, 0, PI * 0.5), 14)
		k.cyl(1.05, 1.05, 0.56, Vector3(sx * 1.15, 1.25, 3.2), kh, Vector3(0, 0, PI * 0.5), 14)
		k.box(Vector3(0.6, 0.3, 7.2), Vector3(sx * 1.15, 0.15, 0), trk)
		k.box(Vector3(0.6, 0.18, 6.8), Vector3(sx * 1.15, 2.33, 0), trk)
		for z in [-2.4, -1.6, -0.8, 0.0, 0.8, 1.6, 2.4]: # goulottes à boue
			k.box(Vector3(0.05, 0.35, 0.45), Vector3(sx * 1.44, 1.95, z), dk)
		for z in [-2.8, -1.4, 0.0, 1.4, 2.8]:
			k.cyl(0.32, 0.32, 0.05, Vector3(sx * 1.44, 0.65, z), dk, Vector3(0, 0, PI * 0.5), 10)
	# camouflage trois tons
	k.box(Vector3(1.72, 0.8, 1.6), Vector3(0, 2.3, -0.8), br)
	k.box(Vector3(1.72, 0.7, 1.4), Vector3(0, 1.4, 1.6), gr)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.57, 0.9, 1.8), Vector3(sx * 1.15, 1.6, 1.4), br)
		k.box(Vector3(0.57, 0.8, 1.5), Vector3(sx * 1.15, 0.9, -1.2), gr)
	# canon de 75 en caisse, à droite
	k.box(Vector3(0.7, 0.7, 0.6), Vector3(0.45, 1.35, -3.2), dk)
	k.cyl(0.13, 0.15, 1.1, Vector3(0.45, 1.35, -3.8), dk, Vector3(PI * 0.5, 0, 0), 10)
	# tourelle APX 1 et canon de 47
	k.cyl(0.72, 0.8, 0.95, Vector3(0, 3.05, -0.5), kh, Vector3.ZERO, 10)
	k.cyl(0.4, 0.72, 0.3, Vector3(0, 3.65, -0.5), kh, Vector3.ZERO, 10)
	k.cyl(0.25, 0.3, 0.3, Vector3(0, 3.95, -0.3), dk, Vector3.ZERO, 8)
	k.cyl(0.06, 0.08, 1.4, Vector3(0, 3.1, -1.6), dk, Vector3(PI * 0.5, 0, 0), 8)
	# cocarde tricolore sur la tourelle
	for sx in [-1.0, 1.0]:
		k.cyl(0.32, 0.32, 0.03, Vector3(sx * 0.78, 3.05, -0.5), Color(0.75, 0.1, 0.1), Vector3(0, 0, PI * 0.5), 12)
		k.cyl(0.22, 0.22, 0.04, Vector3(sx * 0.79, 3.05, -0.5), Color(0.92, 0.92, 0.9), Vector3(0, 0, PI * 0.5), 12)
		k.cyl(0.11, 0.11, 0.05, Vector3(sx * 0.8, 3.05, -0.5), Color(0.1, 0.2, 0.6), Vector3(0, 0, PI * 0.5), 12)
	# queue de franchissement et grilles arrière
	k.box(Vector3(1.0, 0.3, 0.8), Vector3(0, 0.9, 3.5), dk)
	k.box(Vector3(1.2, 0.1, 1.2), Vector3(0, 2.62, 2.2), dk)
	return k.build()


func _build_flash(pos: Vector3) -> void:
	flash = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.6 if kind == "char" else 0.35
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
	if is_squad():
		var alive := int(ceil(max(hp, 0.0) / hp_max * soldiers.size()))
		for k in soldiers.size():
			var s: Node3D = soldiers[k]
			if k >= alive and not s.has_meta("mort"):
				_kill_soldier(s)
	if hp <= 0.0:
		dead = true


## Un soldat tombé reste sur place : il quitte le groupe qui continue d'avancer.
func _kill_soldier(s: Node3D) -> void:
	s.set_meta("mort", true)
	var gp := s.global_position
	var yaw := s.global_rotation.y
	s.reparent(terrain, false)
	s.global_position = Vector3(gp.x, terrain.walk_height(gp.x, gp.z) + 0.3, gp.z)
	s.rotation = Vector3(-PI * 0.5, yaw, 0)
	if s.has_method("animate"):
		s.animate(0.0, 0.0)
	get_tree().create_timer(30.0).timeout.connect(s.queue_free)


## Sous le feu : la section se disperse et cherche un abri face au tireur.
func under_fire(shooter: Vector3) -> void:
	if not is_squad() or dead or arrived:
		return
	calm_t = 8.0
	if assault_target != null:
		return
	if etat == "marche" or (etat == "bond" and next_cover_ok <= 0.0):
		_seek_cover(shooter)


func _seek_cover(shooter: Vector3) -> void:
	next_cover_ok = 6.0
	var me := Vector2(position.x, position.z)
	var dg := Vector2(0, 1)
	if seg < path.size() - 1:
		dg = (path[seg + 1] - me).normalized()
	var best := me
	var bs := -1.0
	for k in 16:
		var a := randf() * TAU
		var r := randf_range(5.0, 22.0)
		var p := me + Vector2(cos(a), sin(a)) * r
		if not terrain.in_bounds(p.x, p.y):
			continue
		var h: float = terrain.height_at(p.x, p.y)
		if h < terrain.WATER_Y + 0.3:
			continue
		var sc := 0.0
		if terrain.is_forest(p.x, p.y):
			sc += 2.0
		if terrain.near_tree(p, 3.0):
			sc += 2.0
		if not terrain.los(shooter, Vector3(p.x, h + 1.0, p.y)):
			sc += 4.0
		sc += (p - me).normalized().dot(dg)
		if sc > bs:
			bs = sc
			best = p
	cover_dir = atan2(shooter.x - position.x, shooter.z - position.z)
	if bs >= 2.0:
		cover_pos = best
		cover_quality = 0.25 if bs >= 4.0 else 0.5
		etat = "abri_go"
	else:
		cover_pos = me
		cover_quality = 0.7 # à plat ventre sur place
		etat = "abri"
		cover_t = randf_range(1.5, 2.5)


## Part des dégâts reçus : un abri ne protège que du côté du tireur.
func cover_factor(shooter: Vector3) -> float:
	if etat != "abri":
		return 1.0
	var ang := atan2(shooter.x - position.x, shooter.z - position.z)
	if abs(wrapf(ang - cover_dir, -PI, PI)) < deg_to_rad(50.0):
		return cover_quality
	return 1.0


func _update_squad(delta: float) -> void:
	next_cover_ok -= delta
	calm_t -= delta
	var target_spread := 2.4 if calm_t > 0.0 else 1.0
	spread = lerp(spread, target_spread, clamp(delta * 1.5, 0.0, 1.0))
	var want_prone := etat == "abri"
	for s in soldiers:
		if s.has_meta("mort"):
			continue
		var off: Vector2 = s.get_meta("off", Vector2.ZERO) * spread + Vector2(0, 2.5)
		s.position.x = off.x
		s.position.z = off.y
		var wp: Vector3 = to_global(Vector3(off.x, 0, off.y))
		var gy: float = terrain.walk_height(wp.x, wp.z) - position.y
		if want_prone:
			s.rotation.x = lerp(s.rotation.x, -PI * 0.46, clamp(delta * 6.0, 0.0, 1.0))
			s.position.y = gy + 0.25
		else:
			s.rotation.x = lerp(s.rotation.x, 0.0, clamp(delta * 6.0, 0.0, 1.0))
			s.position.y = gy
	prone = want_prone


func is_squad() -> bool:
	return kind == "inf" or kind == "assaut" or kind == "genie"


func is_air() -> bool:
	return kind == "avion"


func world_pos() -> Vector3:
	if is_air():
		return global_position
	return global_position + Vector3(0, 2.0 if kind == "char" else 1.5, 0)


## Vol d'un Stuka : approche, piqué sur l'ouvrage visé, largage, dégagement.
## Renvoie la position de largage quand la bombe part, sinon null.
func fly(delta: float):
	if dead or gone:
		return null
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			flash.visible = false
	if has_node("Helice"):
		get_node("Helice").rotation.z += delta * 40.0
	var drop = null
	var goal: Vector3
	if air_state == "degage" or air_target == null or not is_instance_valid(air_target):
		air_state = "degage"
		goal = Vector3(position.x, 90.0, -400.0)
	else:
		var tp: Vector3 = air_target.global_position
		var hd := Vector2(tp.x - position.x, tp.z - position.z).length()
		if air_state == "approche" and hd < 110.0:
			air_state = "pique"
		if air_state == "pique":
			goal = tp + Vector3(0, 18.0, 0)
			if hd < 10.0 or position.y < tp.y + 24.0:
				drop = position
				air_state = "degage"
		else:
			goal = Vector3(tp.x, 75.0, tp.z)
	var to := goal - position
	var spd := speed * (1.25 if air_state == "pique" else 1.0)
	var mv := to.normalized() * minf(spd * delta, to.length())
	position += mv
	if mv.length() > 0.001:
		look_at(position + mv, Vector3.UP)
	if air_state == "degage" and position.z < -300.0:
		gone = true
	return drop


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
	if is_squad():
		_update_squad(delta)
		if etat == "abri":
			cover_t -= delta
			if cover_t <= 0.0:
				etat = "bond"
				bond_t = 3.5
			_anim(delta, 0.0)
			return
		if etat == "bond":
			bond_t -= delta
			if bond_t <= 0.0:
				etat = "marche"
	var cur := Vector2(position.x, position.z)
	var goal: Vector2
	if etat == "abri_go":
		goal = cover_pos
		if cur.distance_to(goal) < 1.2:
			etat = "abri"
			cover_t = randf_range(2.5, 4.5)
			return
	elif assault_target != null and is_instance_valid(assault_target) and not assault_target.detruit:
		goal = Vector2(assault_target.position.x, assault_target.position.z)
		if cur.distance_to(goal) < 5.0:
			_anim(delta, 0.0)
			return
	else:
		assault_target = null
		if seg >= path.size() - 1:
			arrived = true
			return
		var a := path[seg]
		var b := path[seg + 1]
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		goal = b + perp * (lateral if not ally else 0.0)
	var to := goal - cur
	var spd := speed * slow_factor
	if etat == "abri_go" or etat == "bond":
		spd *= 1.5
	if terrain.is_forest(cur.x, cur.y):
		spd *= 0.75
	if position.y < terrain.WATER_Y - 0.1 and not terrain.on_bridge(cur.x, cur.y):
		spd *= 0.5 # passage à gué
	var step := spd * delta
	# rivière profonde : les chars ne passent que sur un pont intact
	if terrain.river_deep():
		var nxt := cur + to.normalized() * maxf(step, 3.0)
		if terrain.height_at(nxt.x, nxt.y) < terrain.WATER_Y - 0.3 and not terrain.on_bridge(nxt.x, nxt.y):
			if kind == "char":
				waiting = true
				_anim(delta, 0.0)
				return
			step *= 0.4 # barques et nage
	waiting = false
	if to.length() <= step + 0.5 and assault_target == null and etat != "abri_go":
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
		_anim(delta * spd * 2.2, 1.0)


func _anim(dt: float, amount: float) -> void:
	walk_t += dt
	for k in soldiers.size():
		var s: Node3D = soldiers[k]
		if not s.has_meta("mort"):
			s.animate(walk_t + k * 1.3, amount if block_timer <= 0.0 else 0.0)
