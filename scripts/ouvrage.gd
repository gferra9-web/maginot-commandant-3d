extends Node3D
## Ouvrage fortifié (casemate, tourelle, observatoire, obstacle).

const D = preload("res://scripts/data.gd")

var kind := "mg"
var spec: Dictionary
var hp := 1.0
var hp_max := 1.0
var camo := false
var detruit := false
var ghost := false
var cooldown := 0.0
var target: Node3D = null
var retarget := 0.0
var tirs := 0
var muet_sans_obs := 0.0 # secondes où la tourelle avait une cible hors de vue
var vis := PackedByteArray()
var model: Node3D
var turret: Node3D
var camo_node: Node3D
var hp_bar: MeshInstance3D
var _concrete: StandardMaterial3D
var portee := 0.0
var cadence := 1.0
var ammo := 0.0
var ammo_max := 0.0
var powered := true
var fed := true
var charges := 0
var ring: MeshInstance3D

const AMMO := {"mg": [260.0, 5.0], "ac": [26.0, 0.5], "art": [18.0, 0.3], "dca": [90.0, 2.0]}


func setup(k: String, is_ghost := false) -> void:
	kind = k
	spec = D.OUVRAGES[k]
	ghost = is_ghost
	hp_max = spec.get("hp", 0.0)
	if Campagne.a("beton"):
		hp_max *= 1.25
	hp = hp_max
	portee = spec.get("portee", 0.0)
	if Campagne.a("periscope") and (k == "mg" or k == "ac" or k == "art" or k == "obs" or k == "dca"):
		portee *= 1.15
	cadence = spec.get("cadence", 1.0)
	if k == "art" and Campagne.a("eclipse"):
		cadence *= 0.8
	if k == "dca" and Campagne.a("dca_rapide"):
		cadence /= 1.3
	if AMMO.has(k):
		ammo_max = AMMO[k][0]
		ammo = ammo_max
	charges = int(spec.get("charges", 0))
	_build_model()


func is_obstacle() -> bool:
	return kind == "barb" or kind == "rails" or kind == "mines"


func is_support() -> bool:
	return kind == "depot" or kind == "centrale" or kind == "caserne"


func is_shooter() -> bool:
	return kind == "mg" or kind == "ac" or kind == "art" or kind == "dca"


func needs_power() -> bool:
	return kind == "art" or kind == "obs" or kind == "dca"


func ammo_rate() -> float:
	return AMMO[kind][1] if AMMO.has(kind) else 0.0


func status_text() -> String:
	var t: Array = []
	if not powered:
		t.append("sans courant")
	if not fed:
		t.append("garnison épuisée")
	if ammo_max > 0.0 and ammo < 1.0:
		t.append("plus de munitions")
	return ", ".join(t)


## Cercle au sol : rayon d'action (ravitaillement, DCA, mines).
func show_ring(v: bool) -> void:
	if ring == null:
		var r: float = portee if (is_support() or kind == "dca") else float(spec.get("rayon", 0.0))
		if r <= 0.0:
			return
		ring = MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = r - 0.9
		t.outer_radius = r
		t.rings = 64
		t.ring_segments = 3
		ring.mesh = t
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = {"depot": Color(1.0, 0.6, 0.15), "centrale": Color(1.0, 0.95, 0.2), "caserne": Color(0.75, 0.55, 1.0), "dca": Color(0.4, 0.85, 1.0)}.get(kind, Color(1, 0.3, 0.3))
		m.no_depth_test = true
		ring.material_override = m
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.scale = Vector3(1, 0.2, 1)
		ring.position.y = 1.5
		add_child(ring)
	ring.visible = v


func eye() -> Vector3:
	return global_position + Vector3(0, 2.6 if kind != "obs" else 3.0, 0)


func forward_angle_ok(p: Vector3) -> bool:
	var arc: float = spec.get("arc", 360.0)
	if arc >= 359.0:
		return true
	var to := p - global_position
	to.y = 0
	var fwd := -global_transform.basis.z
	fwd.y = 0
	return fwd.normalized().angle_to(to.normalized()) <= deg_to_rad(arc * 0.5)


func in_range(p: Vector3) -> bool:
	var d := Vector2(p.x - global_position.x, p.z - global_position.z).length()
	return d <= spec.get("portee", 0.0) and d >= spec.get("min", 0.0)


func update_vis(terrain: Node3D) -> void:
	if is_obstacle() or is_support() or kind == "dca":
		vis = PackedByteArray()
		return
	vis = terrain.compute_vis(eye(), rotation.y, spec.get("arc", 360.0), spec.get("min", 0.0), portee)


func sees_cell(idx: int) -> bool:
	return vis.size() > 0 and vis[idx] == 2 and not detruit and powered


func set_ghost_valid(valid: bool) -> void:
	if not ghost:
		return
	var c := Color(0.3, 1.0, 0.4, 0.55) if valid else Color(1.0, 0.25, 0.2, 0.55)
	_apply_ghost_color(model, c)


func _apply_ghost_color(n: Node, c: Color) -> void:
	for ch in n.get_children():
		if ch is MeshInstance3D:
			var m := StandardMaterial3D.new()
			m.albedo_color = c
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ch.material_override = m
		_apply_ghost_color(ch, c)


func damage(amount: float) -> void:
	if detruit or is_obstacle():
		return
	hp -= amount
	if hp <= 0.0:
		hp = 0.0
		detruit = true
		_ruin()
	_update_bar()


func set_camo(v: bool) -> void:
	camo = v
	if camo_node:
		camo_node.visible = v


func detect_range() -> float:
	return 45.0 if camo else 170.0


# ---------------------------------------------------------------- modèles

const KIT = preload("res://scripts/mesh_kit.gd")
const BETON := Color(0.21, 0.205, 0.19)
const BETON_F := Color(0.15, 0.148, 0.138)
const ACIER := Color(0.11, 0.125, 0.115)
const NOIR := Color(0.03, 0.03, 0.03)
const HERBE := Color(0.09, 0.16, 0.035)
const TERRE := Color(0.38, 0.31, 0.21)
static var _kit_cache := {}


func _kit(parent: Node3D, mesh: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)
	return mi


## Merlon de terre gazonnée autour d'un bloc.
static func _merlon(k, w: float, l: float, h: float) -> void:
	for sx in [-1.0, 1.0]:
		k.box(Vector3(3.0, h, l + 1.0), Vector3(sx * (w * 0.5 + 0.9), h * 0.5 - 1.4, 0.6), HERBE, Vector3(0, 0, sx * 0.55))
	k.box(Vector3(w + 2.0, h, 3.0), Vector3(0, h * 0.5 - 1.4, l * 0.5 + 0.9), HERBE, Vector3(-0.55, 0, 0))


## Casemate : béton à pans, visière, créneaux avec armes, fossé diamant, cloche GFM.
func _casemate(w: float, l: float, h: float, crens: Array, cloche: Array) -> ArrayMesh:
	var key := "cm_%s" % kind
	if _kit_cache.has(key):
		return _kit_cache[key]
	var k = KIT.new()
	_merlon(k, w, l, h * 0.75)
	k.box(Vector3(w, h, l), Vector3(0, h * 0.5 - 0.6, 0), BETON)
	# arêtes chanfreinées et dalle épaisse avec visière en façade
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.9, h, 0.9), Vector3(sx * w * 0.5, h * 0.5 - 0.6, -l * 0.5), BETON, Vector3(0, PI * 0.25, 0))
	k.box(Vector3(w + 0.8, 0.7, l + 0.6), Vector3(0, h - 0.25, 0.1), BETON)
	k.box(Vector3(w + 0.8, 0.5, 1.2), Vector3(0, h - 0.45, -l * 0.5 - 0.5), BETON_F, Vector3(0.35, 0, 0))
	# traces de coffrage
	for j in 3:
		k.box(Vector3(w + 0.02, 0.05, l + 0.02), Vector3(0, 0.3 + j * 0.8, 0), BETON_F)
	# fossé diamant devant la façade
	k.box(Vector3(w + 1.0, 0.25, 1.6), Vector3(0, -0.55, -l * 0.5 - 1.2), NOIR)
	k.box(Vector3(w + 1.0, 1.2, 0.3), Vector3(0, -0.1, -l * 0.5 - 2.1), BETON_F)
	# créneaux
	for c in crens:
		var x: float = c[0]
		var big: bool = c[1]
		var cw := 1.5 if big else 1.2
		k.box(Vector3(cw + 0.5, 1.2, 0.3), Vector3(x, 1.2, -l * 0.5 - 0.05), BETON_F)
		k.box(Vector3(cw, 0.75, 0.32), Vector3(x, 1.2, -l * 0.5 - 0.1), NOIR)
		k.box(Vector3(cw * 0.8, 0.6, 0.12), Vector3(x, 1.2, -l * 0.5 - 0.2), ACIER)
		if big:
			k.box(Vector3(0.7, 0.55, 0.3), Vector3(x, 1.2, -l * 0.5 - 0.35), ACIER)
			k.cyl(0.1, 0.13, 1.8, Vector3(x, 1.2, -l * 0.5 - 1.3), ACIER, Vector3(PI * 0.5, 0, 0), 8)
			k.cyl(0.15, 0.15, 0.2, Vector3(x, 1.2, -l * 0.5 - 2.2), ACIER, Vector3(PI * 0.5, 0, 0), 8)
		else:
			for dx in [-0.18, 0.18]:
				k.cyl(0.045, 0.06, 0.9, Vector3(x + dx, 1.25, -l * 0.5 - 0.7), ACIER, Vector3(PI * 0.5, 0, 0), 6)
	# cloche GFM sur la dalle
	var cx: float = cloche[0]
	var cz: float = cloche[1]
	k.cyl(1.25, 1.35, 0.35, Vector3(cx, h + 0.25, cz), BETON_F, Vector3.ZERO, 14)
	k.cyl(0.95, 1.05, 0.7, Vector3(cx, h + 0.75, cz), ACIER, Vector3.ZERO, 14)
	k.sphere(0.95, Vector3(cx, h + 1.1, cz), ACIER, Vector3(1, 0.55, 1), 14, 5, true)
	for j in 4:
		var a := -PI * 0.5 + (j - 1.5) * 0.6
		k.box(Vector3(0.32, 0.12, 0.1), Vector3(cx + cos(a) * 0.98, h + 0.95, cz + sin(a) * 0.98), NOIR, Vector3(0, -a + PI * 0.5, 0))
	# périscope, échelons et entrée arrière
	k.cyl(0.05, 0.05, 1.1, Vector3(-cx * 0.6, h + 0.5, cz * 0.4 + 0.8), ACIER, Vector3.ZERO, 5)
	k.box(Vector3(1.4, 2.0, 0.3), Vector3(w * 0.25, 0.4, l * 0.5 + 0.05), Color(0.22, 0.25, 0.2))
	k.box(Vector3(2.2, 0.3, 1.6), Vector3(w * 0.25, -0.5, l * 0.5 + 1.0), BETON_F)
	var m: ArrayMesh = k.build()
	_kit_cache[key] = m
	return m


func _bloc_tourelle() -> ArrayMesh:
	if _kit_cache.has("bt"):
		return _kit_cache["bt"]
	var k = KIT.new()
	_merlon(k, 9.0, 9.0, 1.0)
	k.cyl(5.0, 5.6, 1.4, Vector3(0, 0.2, 0), BETON, Vector3.ZERO, 24)
	k.cyl(4.0, 4.4, 0.6, Vector3(0, 1.1, 0), BETON_F, Vector3.ZERO, 24) # avant-cuirasse
	k.cyl(3.4, 3.4, 0.3, Vector3(0, 1.45, 0), ACIER, Vector3.ZERO, 24)
	k.box(Vector3(1.0, 0.4, 1.0), Vector3(3.4, 1.6, 2.6), ACIER)
	k.cyl(0.8, 0.9, 0.7, Vector3(-3.0, 1.6, 3.0), ACIER, Vector3.ZERO, 12)
	k.sphere(0.8, Vector3(-3.0, 1.95, 3.0), ACIER, Vector3(1, 0.5, 1), 12, 4, true)
	var m: ArrayMesh = k.build()
	_kit_cache["bt"] = m
	return m


func _tourelle_75() -> ArrayMesh:
	if _kit_cache.has("t75"):
		return _kit_cache["t75"]
	var k = KIT.new()
	k.cyl(2.7, 2.8, 0.6, Vector3(0, 0.1, 0), ACIER, Vector3.ZERO, 24)
	k.sphere(2.7, Vector3(0, 0.4, 0), ACIER, Vector3(1, 0.42, 1), 24, 6, true)
	k.box(Vector3(2.2, 0.8, 0.6), Vector3(0, 0.65, -2.4), Color(0.22, 0.24, 0.22))
	for sx in [-0.45, 0.45]:
		k.cyl(0.11, 0.15, 3.2, Vector3(sx, 0.65, -3.9), ACIER, Vector3(PI * 0.5, 0, 0), 8)
		k.cyl(0.16, 0.16, 0.25, Vector3(sx, 0.65, -5.45), ACIER, Vector3(PI * 0.5, 0, 0), 8)
	k.cyl(0.35, 0.35, 0.3, Vector3(0.9, 1.5, 0.8), ACIER, Vector3.ZERO, 8)
	var m: ArrayMesh = k.build()
	_kit_cache["t75"] = m
	return m


func _cloche_obs() -> ArrayMesh:
	if _kit_cache.has("obs"):
		return _kit_cache["obs"]
	var k = KIT.new()
	k.cyl(3.0, 3.6, 0.9, Vector3(0, 0.0, 0), HERBE, Vector3.ZERO, 14)
	k.cyl(2.0, 2.3, 0.9, Vector3(0, 0.55, 0), BETON, Vector3.ZERO, 16)
	k.cyl(1.05, 1.15, 1.5, Vector3(0, 1.65, 0), ACIER, Vector3.ZERO, 16)
	k.sphere(1.05, Vector3(0, 2.4, 0), ACIER, Vector3(1, 0.6, 1), 16, 5, true)
	for j in 6:
		var a := j * TAU / 6.0
		k.box(Vector3(0.42, 0.13, 0.12), Vector3(sin(a) * 1.08, 2.05, cos(a) * 1.08), NOIR, Vector3(0, a, 0))
	k.cyl(0.07, 0.07, 1.5, Vector3(0.3, 3.2, 0), ACIER, Vector3.ZERO, 6)
	k.box(Vector3(0.22, 0.25, 0.3), Vector3(0.3, 3.95, -0.08), ACIER)
	var m: ArrayMesh = k.build()
	_kit_cache["obs"] = m
	return m

func _m(c: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(p: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	p.add_child(mi)
	return mi


func _cyl(p: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, m: Material, seg := 12) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	p.add_child(mi)
	return mi


func _dome(p: Node3D, r: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r
	sm.is_hemisphere = true
	sm.radial_segments = 14
	sm.rings = 5
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	p.add_child(mi)
	return mi


func _build_model() -> void:
	model = Node3D.new()
	add_child(model)
	_concrete = _m(Color(0.50, 0.49, 0.46))
	var dark := _m(Color(0.06, 0.06, 0.06))
	var steel := _m(Color(0.30, 0.32, 0.30), 0.5, 0.6)
	var earth := _m(Color(0.33, 0.36, 0.2))
	match kind:
		"mg":
			_kit(model, _casemate(6.0, 5.0, 3.2, [[-1.3, false], [1.3, false]], [1.7, 1.1]))
		"ac":
			_kit(model, _casemate(8.0, 6.0, 3.6, [[0.0, true], [2.7, false]], [-2.6, 1.4]))
		"art":
			_kit(model, _bloc_tourelle())
			turret = Node3D.new()
			turret.position = Vector3(0, 1.75, 0)
			model.add_child(turret)
			_kit(turret, _tourelle_75())
		"obs":
			_kit(model, _cloche_obs())
		"dca":
			_cyl(model, 3.2, 3.8, 0.9, Vector3(0, 0.1, 0), earth, 12)
			_cyl(model, 2.4, 2.6, 0.7, Vector3(0, 0.6, 0), _concrete, 14)
			turret = Node3D.new()
			turret.position = Vector3(0, 1.0, 0)
			model.add_child(turret)
			_box(turret, Vector3(1.6, 0.5, 1.6), Vector3(0, 0.25, 0), steel)
			_box(turret, Vector3(1.4, 1.0, 0.1), Vector3(0, 0.8, -0.6), steel)
			for sx in [-0.25, 0.25]:
				var g := _cyl(turret, 0.05, 0.07, 2.6, Vector3(sx, 1.6, -0.8), steel, 6)
				g.rotation.x = PI * 0.5 - 0.9
		"depot":
			_box(model, Vector3(9.0, 1.0, 7.0), Vector3(0, -0.1, 0), earth)
			_box(model, Vector3(7.0, 2.6, 5.0), Vector3(0, 0.9, 0), _concrete)
			_box(model, Vector3(2.2, 1.8, 0.2), Vector3(0, 0.6, 2.52), dark)
			var wood2 := _m(Color(0.40, 0.30, 0.18))
			for k in 3:
				_box(model, Vector3(1.0, 0.6, 0.7), Vector3(-2.5 + k * 1.2, 0.3, 3.4), wood2)
			_box(model, Vector3(1.0, 0.6, 0.7), Vector3(-1.9, 0.9, 3.4), wood2)
		"centrale":
			_box(model, Vector3(10.0, 1.0, 8.0), Vector3(0, -0.1, 0), earth)
			_box(model, Vector3(8.0, 4.0, 6.0), Vector3(0, 1.6, 0), _concrete)
			_box(model, Vector3(8.6, 0.5, 6.6), Vector3(0, 3.8, 0), _concrete)
			_cyl(model, 0.5, 0.6, 4.0, Vector3(2.6, 5.5, 1.5), _m(Color(0.35, 0.30, 0.28)), 8)
			var yel := _m(Color(0.9, 0.75, 0.1))
			_box(model, Vector3(1.2, 1.2, 0.1), Vector3(0, 2.6, -3.05), yel)
			for k in 2:
				_box(model, Vector3(0.8, 0.5, 0.1), Vector3(-2.5 + k * 5.0, 2.4, -3.05), dark)
		"caserne":
			_box(model, Vector3(13.0, 1.0, 7.0), Vector3(0, -0.1, 0), earth)
			_box(model, Vector3(11.0, 3.0, 5.0), Vector3(0, 1.1, 0), _m(Color(0.72, 0.66, 0.55)))
			var pm := PrismMesh.new()
			pm.size = Vector3(11.6, 1.8, 5.6)
			var rf := MeshInstance3D.new()
			rf.mesh = pm
			rf.material_override = _m(Color(0.42, 0.24, 0.17))
			rf.position = Vector3(0, 3.5, 0)
			rf.rotation.y = PI * 0.5
			rf.scale = Vector3(5.6 / 11.6, 1, 11.6 / 5.6)
			model.add_child(rf)
			for k in 4:
				_box(model, Vector3(0.9, 0.9, 0.1), Vector3(-4.0 + k * 2.6, 1.6, -2.52), dark)
			_cyl(model, 0.25, 0.3, 1.6, Vector3(3.5, 4.4, 0.8), _m(Color(0.5, 0.3, 0.25)), 6)
		"mines":
			var soil := _m(Color(0.30, 0.25, 0.18))
			var wood3 := _m(Color(0.40, 0.30, 0.18))
			var red := _m(Color(0.75, 0.12, 0.1))
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			for k in 9:
				var a := rng.randf() * TAU
				var r := rng.randf_range(1.0, 8.0)
				var mound := _cyl(model, 0.35, 0.5, 0.18, Vector3(sin(a) * r, 0.05, cos(a) * r), soil, 8)
				mound.name = "Mine"
			for k in 4:
				var a := k * TAU / 4.0 + 0.4
				_box(model, Vector3(0.1, 1.2, 0.1), Vector3(sin(a) * 9.5, 0.6, cos(a) * 9.5), wood3)
				var sign := _box(model, Vector3(0.7, 0.5, 0.05), Vector3(sin(a) * 9.5, 1.2, cos(a) * 9.5), red)
				sign.rotation.y = a
		"barb":
			var wood := _m(Color(0.32, 0.24, 0.16))
			var wire := _m(Color(0.25, 0.25, 0.25), 0.6, 0.7)
			for k in 8:
				var x := -9.0 + k * 2.6
				var post := _box(model, Vector3(0.12, 1.4, 0.12), Vector3(x, 0.6, (k % 2) * 1.2 - 0.6), wood)
				post.rotation.z = 0.1 * ((k % 3) - 1)
			for row in 4:
				var w := _box(model, Vector3(19.0, 0.03, 0.03), Vector3(0, 0.3 + row * 0.3, (row % 2) * 1.2 - 0.6), wire)
				w.rotation.x = 0.05
			for k in 6:
				var coil := TorusMesh.new()
				coil.inner_radius = 0.42
				coil.outer_radius = 0.48
				var ci := MeshInstance3D.new()
				ci.mesh = coil
				ci.material_override = wire
				ci.position = Vector3(-7.5 + k * 3.0, 0.45, 0)
				ci.rotation.z = PI * 0.5
				model.add_child(ci)
		"rails":
			var rust := _m(Color(0.36, 0.22, 0.14), 0.7, 0.5)
			for row in 2:
				for k in 7:
					var r := _box(model, Vector3(0.22, 2.2, 0.22), Vector3(-9.0 + k * 3.0 + row * 1.5, 0.7, row * 2.0 - 1.0), rust)
					r.rotation.x = -0.45
					r.rotation.z = 0.08 * ((k % 3) - 1)
	# filet de camouflage
	if not is_obstacle():
		camo_node = Node3D.new()
		model.add_child(camo_node)
		var net := _m(Color(0.30, 0.34, 0.18))
		var sm := SphereMesh.new()
		sm.radius = 2.6 if kind == "obs" else (7.5 if kind == "caserne" else 5.5)
		sm.height = 3.4 if kind != "obs" else 2.0
		sm.is_hemisphere = true
		sm.radial_segments = 10
		sm.rings = 4
		var cm := MeshInstance3D.new()
		cm.mesh = sm
		cm.material_override = net
		cm.position.y = 2.5 if kind != "obs" else 1.6
		cm.scale = Vector3(1.0, 0.5, 1.0)
		camo_node.add_child(cm)
		camo_node.visible = false
		if not ghost:
			hp_bar = MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(4.0, 0.35)
			hp_bar.mesh = q
			var hm := StandardMaterial3D.new()
			hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			hm.albedo_color = Color(0.3, 0.9, 0.3)
			hm.no_depth_test = true
			hp_bar.material_override = hm
			hp_bar.position.y = 6.5
			hp_bar.visible = false
			add_child(hp_bar)
	if ghost:
		set_ghost_valid(true)
		show_ring(true)


var label: Label3D


func label_text() -> String:
	return spec["court"] + (" %d" % number if number > 0 else "")


func set_label(v: bool) -> void:
	if label == null:
		label = Label3D.new()
		label.text = label_text()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = true
		label.pixel_size = 0.0012
		label.font_size = 28
		label.outline_size = 10
		label.position.y = 7.0
		add_child(label)
	var st := status_text()
	label.text = label_text() + ("\n(" + st + ")" if st != "" and not detruit else "")
	label.visible = v or (st != "" and not detruit and not ghost)
	label.modulate = Color(0.6, 0.6, 0.6) if detruit else sector_color().lerp(Color.WHITE, 0.45)


func _update_bar() -> void:
	if hp_bar == null:
		return
	hp_bar.visible = hp < hp_max and not detruit
	var r: float = hp / max(hp_max, 1.0)
	hp_bar.scale.x = max(r, 0.05)
	var m: StandardMaterial3D = hp_bar.material_override
	m.albedo_color = Color(1.0 - r, 0.2 + 0.7 * r, 0.2)


func _ruin() -> void:
	if sector:
		sector.visible = false
	if hp_bar:
		hp_bar.visible = false
	var black := _m(Color(0.15, 0.14, 0.13))
	_tint(model, black)
	model.rotation.z = 0.06
	model.position.y = -0.6


func _tint(n: Node, m: Material) -> void:
	for ch in n.get_children():
		if ch is MeshInstance3D:
			ch.material_override = m
		_tint(ch, m)


func aim_at(p: Vector3, delta: float) -> void:
	if turret == null:
		return
	var local := to_local(p)
	var target_yaw := atan2(-local.x, -local.z)
	turret.rotation.y = lerp_angle(turret.rotation.y, target_yaw, clamp(delta * 3.0, 0.0, 1.0))


# ---------------------------------------------------------------- secteur de tir tracé au sol

const SECTOR_COLORS := {
	"mg": Color(0.25, 0.95, 0.40),
	"ac": Color(1.0, 0.55, 0.12),
	"art": Color(0.45, 0.62, 1.0),
	"obs": Color(0.30, 0.92, 0.95),
}

var sector: MeshInstance3D
var sector_mat: StandardMaterial3D
var number := 0


func sector_color() -> Color:
	return SECTOR_COLORS.get(kind, Color.WHITE)


func build_sector(terrain: Node3D, width := 2.4) -> void:
	if is_obstacle():
		return
	if sector == null:
		sector = MeshInstance3D.new()
		sector.top_level = true
		sector.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sector_mat = StandardMaterial3D.new()
		sector_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sector_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sector_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		sector.material_override = sector_mat
		add_child(sector)
	sector.global_transform = Transform3D.IDENTITY
	set_sector_mode(0)
	var o := Vector2(global_position.x, global_position.z)
	var yaw := rotation.y
	var arc: float = spec.get("arc", 360.0)
	var rmax: float = spec.get("portee", 0.0)
	var rmin: float = max(spec.get("min", 0.0), 4.0)
	var lines: Array = []
	var dirv := func(a: float) -> Vector2: return Vector2(-sin(a), -cos(a))
	if arc < 359.0:
		var half := deg_to_rad(arc * 0.5)
		for a in [yaw - half, yaw + half]:
			lines.append([o + dirv.call(a) * rmin, o + dirv.call(a) * rmax])
		var n := int(rmax * half * 2.0 / 4.0) + 2
		var arcpts: Array = []
		for k in n + 1:
			arcpts.append(o + dirv.call(yaw - half + 2.0 * half * k / n) * rmax)
		lines.append(arcpts)
		# flèche de direction
		var f: Vector2 = dirv.call(yaw)
		var tip := o + f * 34.0
		lines.append([o + f * 8.0, tip])
		lines.append([tip, tip - dirv.call(yaw - 0.5) * 8.0])
		lines.append([tip, tip - dirv.call(yaw + 0.5) * 8.0])
	else:
		var n := int(TAU * rmax / 5.0)
		for k in n:
			if k % 2 == 0:
				lines.append([o + dirv.call(TAU * k / n) * rmax, o + dirv.call(TAU * (k + 1) / n) * rmax])
	var verts := PackedVector3Array()
	for line in lines:
		# subdiviser pour épouser le relief
		var pts: Array = []
		for k in range(line.size() - 1):
			var a: Vector2 = line[k]
			var b: Vector2 = line[k + 1]
			var steps := int(a.distance_to(b) / 4.0) + 1
			for s in steps:
				pts.append(a.lerp(b, float(s) / steps))
		pts.append(line[line.size() - 1])
		for k in range(pts.size() - 1):
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[k + 1]
			var d := (b - a).normalized()
			var p := Vector2(-d.y, d.x) * width * 0.5
			var ha: float = max(terrain.height_at(a.x, a.y), terrain.WATER_Y) + 0.7
			var hb: float = max(terrain.height_at(b.x, b.y), terrain.WATER_Y) + 0.7
			var a1 := Vector3(a.x + p.x, ha, a.y + p.y)
			var a2 := Vector3(a.x - p.x, ha, a.y - p.y)
			var b1 := Vector3(b.x + p.x, hb, b.y + p.y)
			var b2 := Vector3(b.x - p.x, hb, b.y - p.y)
			verts.append_array([a1, b1, a2, b1, b2, a2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var m := ArrayMesh.new()
	if verts.size() > 0:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	sector.mesh = m


## 0 = normal, 1 = mis en avant, 2 = atténué, 3 = caché
func set_sector_mode(mode: int) -> void:
	if sector == null:
		return
	sector.visible = mode != 3 and not detruit
	var c := sector_color()
	c.a = [0.75, 1.0, 0.18, 0.0][mode]
	sector_mat.albedo_color = c
