extends Node3D
## Personnages 1940 assemblés en quelques maillages (corps, jambes, bras animés).

const Kit = preload("res://scripts/mesh_kit.gd")

static var cache := {}

var legs: Array = []
var arms: Array = []
var body: MeshInstance3D

# --- couleurs françaises (1940 : drap kaki « moutarde », plus de bleu horizon)
const KAKI := Color(0.44, 0.37, 0.21)
const KAKI_SOMBRE := Color(0.35, 0.29, 0.16)
const CUIR := Color(0.36, 0.21, 0.10)
const BOTTE := Color(0.22, 0.12, 0.06)
const OR := Color(0.86, 0.68, 0.26)
const BLEU_FONCE := Color(0.10, 0.12, 0.26)
const GARANCE := Color(0.55, 0.07, 0.07)
const PEAU := Color(0.74, 0.52, 0.40)
const CHEVEUX := Color(0.25, 0.17, 0.10)
const NOIR := Color(0.06, 0.06, 0.06)
# --- couleurs allemandes
const FELDGRAU := Color(0.29, 0.31, 0.25)
const COL_VERT := Color(0.20, 0.26, 0.20)
const PIERRE := Color(0.33, 0.33, 0.30)
const CASQUE := Color(0.22, 0.25, 0.21)
const BOIS := Color(0.40, 0.25, 0.13)
const ACIER := Color(0.18, 0.18, 0.19)


static func make(kind: String) -> Node3D:
	var f = load("res://scripts/figures.gd").new()
	f._assemble(kind)
	return f


func _assemble(kind: String) -> void:
	if not cache.has(kind):
		cache[kind] = _build_meshes(kind)
	var m: Dictionary = cache[kind]
	body = MeshInstance3D.new()
	body.mesh = m["body"]
	add_child(body)
	for side in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(0.1 * side, 0.97, 0)
		add_child(hip)
		var lm := MeshInstance3D.new()
		lm.mesh = m["leg"]
		hip.add_child(lm)
		legs.append(hip)
		if m.has("arm"):
			var sh := Node3D.new()
			sh.position = Vector3(0.215 * side, 1.48, 0)
			add_child(sh)
			var am := MeshInstance3D.new()
			am.mesh = m["arm"]
			sh.add_child(am)
			arms.append(sh)


func animate(t: float, amount: float) -> void:
	for k in legs.size():
		var s := sin(t + k * PI)
		legs[k].rotation.x = s * 0.55 * amount
	for k in arms.size():
		arms[k].rotation.x = -sin(t + k * PI) * 0.45 * amount
	if body:
		body.position.y = abs(sin(t)) * 0.04 * amount


func _build_meshes(kind: String) -> Dictionary:
	if kind == "officier":
		return {"body": _officer_body(), "leg": _leg(KAKI, BOTTE, true), "arm": _officer_arm()}
	return {"body": _german_body(), "leg": _leg(PIERRE, NOIR, false)}


# ---------------------------------------------------------------- tête commune

func _head(k: Kit, mustache: bool) -> void:
	k.cyl(0.05, 0.055, 0.09, Vector3(0, 1.62, 0), PEAU)
	k.sphere(0.105, Vector3(0, 1.735, 0), PEAU, Vector3(0.92, 1.08, 1.0), 14, 8)
	k.sphere(0.08, Vector3(0, 1.675, -0.02), PEAU, Vector3(1.0, 0.8, 1.0), 12, 6)
	k.box(Vector3(0.024, 0.045, 0.04), Vector3(0, 1.725, -0.104), PEAU, Vector3(-0.3, 0, 0))
	for sx in [-1, 1]:
		k.sphere(0.013, Vector3(0.038 * sx, 1.756, -0.091), NOIR, Vector3.ONE, 6, 3)
		k.box(Vector3(0.036, 0.009, 0.012), Vector3(0.038 * sx, 1.777, -0.095), CHEVEUX)
		k.sphere(0.025, Vector3(0.1 * sx, 1.735, 0.005), PEAU, Vector3(0.5, 1.0, 0.8), 6, 4)
	k.sphere(0.108, Vector3(0, 1.745, 0.006), CHEVEUX, Vector3(0.95, 1.0, 1.0), 12, 5, true, Vector3(PI * 0.5, 0, 0))
	if mustache:
		k.box(Vector3(0.07, 0.014, 0.02), Vector3(0, 1.69, -0.097), CHEVEUX)
	k.box(Vector3(0.05, 0.008, 0.01), Vector3(0, 1.665, -0.093), Color(0.6, 0.35, 0.3))


func _tunic(k: Kit, cloth: Color, cloth_dark: Color, collar: Color, button: Color) -> void:
	k.cyl(0.19, 0.165, 0.50, Vector3(0, 1.30, 0), cloth, Vector3.ZERO, 14, Vector3(1, 1, 0.72))
	k.cyl(0.175, 0.21, 0.22, Vector3(0, 0.97, 0), cloth, Vector3.ZERO, 14, Vector3(1, 1, 0.8))
	for sx in [-1, 1]:
		k.sphere(0.07, Vector3(0.2 * sx, 1.49, 0), cloth, Vector3(1.1, 0.9, 1.0), 10, 5)
		k.box(Vector3(0.1, 0.1, 0.016), Vector3(0.085 * sx, 1.40, -0.126), cloth_dark)
		k.box(Vector3(0.106, 0.032, 0.022), Vector3(0.085 * sx, 1.455, -0.128), cloth)
		k.sphere(0.011, Vector3(0.085 * sx, 1.445, -0.141), button, Vector3.ONE, 6, 3)
		k.box(Vector3(0.11, 0.11, 0.016), Vector3(0.105 * sx, 0.96, -0.168), cloth_dark, Vector3(0.17, 0, 0))
		k.box(Vector3(0.116, 0.034, 0.022), Vector3(0.105 * sx, 1.02, -0.168), cloth, Vector3(0.17, 0, 0))
	for b in 5:
		k.sphere(0.012, Vector3(0, 1.13 + b * 0.085, -0.129), button, Vector3.ONE, 6, 3)
	k.cyl(0.078, 0.092, 0.07, Vector3(0, 1.575, 0), collar, Vector3.ZERO, 12)


# ---------------------------------------------------------------- officier français

func _officer_body() -> ArrayMesh:
	var k := Kit.new()
	_tunic(k, KAKI, KAKI_SOMBRE, KAKI, OR)
	# chemise et cravate kaki
	k.box(Vector3(0.05, 0.05, 0.01), Vector3(0, 1.565, -0.084), Color(0.62, 0.55, 0.38))
	k.box(Vector3(0.022, 0.07, 0.012), Vector3(0, 1.54, -0.09), KAKI_SOMBRE)
	# pattes de collet bleu foncé (infanterie) à numéro garance
	for sx in [-1, 1]:
		k.box(Vector3(0.04, 0.045, 0.012), Vector3(0.06 * sx, 1.578, -0.06), BLEU_FONCE, Vector3(0, -0.7 * sx, 0))
		k.box(Vector3(0.012, 0.02, 0.014), Vector3(0.06 * sx, 1.578, -0.062), GARANCE, Vector3(0, -0.7 * sx, 0))
	# ceinturon, baudrier, étuis
	k.cyl(0.18, 0.18, 0.055, Vector3(0, 1.075, 0), CUIR, Vector3.ZERO, 14, Vector3(1, 1, 0.78))
	k.box(Vector3(0.055, 0.045, 0.02), Vector3(0, 1.075, -0.142), OR)
	k.box(Vector3(0.036, 0.66, 0.012), Vector3(0.02, 1.31, -0.132), CUIR, Vector3(0, 0, 0.52))
	k.box(Vector3(0.036, 0.66, 0.012), Vector3(0.02, 1.31, 0.132), CUIR, Vector3(0, 0, 0.52))
	k.box(Vector3(0.09, 0.12, 0.07), Vector3(0.175, 0.99, -0.07), CUIR) # étui de jumelles
	k.box(Vector3(0.065, 0.13, 0.045), Vector3(-0.19, 0.99, 0.06), CUIR) # étui de pistolet
	k.box(Vector3(0.18, 0.13, 0.03), Vector3(-0.12, 1.0, 0.19), CUIR, Vector3(0, 0.3, 0)) # porte-cartes
	_head(k, true)
	# képi d'officier : bandeau bleu foncé, calot garance, 4 galons d'or (commandant)
	var tilt := Vector3(-0.16, 0, 0)
	k.cyl(0.1, 0.104, 0.06, Vector3(0, 1.835, 0.0), BLEU_FONCE, tilt, 16)
	k.cyl(0.088, 0.1, 0.075, Vector3(0, 1.9, 0.012), GARANCE, tilt, 16)
	k.cyl(0.088, 0.088, 0.008, Vector3(0, 1.94, 0.018), GARANCE, tilt, 16)
	for g in 4:
		k.cyl(0.1045 - g * 0.0035, 0.1045 - g * 0.0035, 0.0055, Vector3(0, 1.84 + g * 0.017, 0.0 + g * 0.003), OR, tilt, 16)
	k.cyl(0.003, 0.003, 0.11, Vector3(0, 1.9, -0.08), OR, Vector3(-0.3, 0, 0), 4)
	k.box(Vector3(0.15, 0.012, 0.075), Vector3(0, 1.808, -0.115), NOIR, Vector3(0.38, 0, 0))
	k.box(Vector3(0.18, 0.01, 0.012), Vector3(0, 1.815, -0.1), OR)
	return k.build()


func _officer_arm() -> ArrayMesh:
	var k := Kit.new()
	k.limb(Vector3(0, -0.02, 0), Vector3(0, -0.29, 0.01), 0.056, KAKI)
	k.limb(Vector3(0, -0.29, 0.01), Vector3(0, -0.53, -0.04), 0.05, KAKI)
	for g in 4:
		k.cyl(0.053, 0.053, 0.006, Vector3(0, -0.47 - g * 0.013, -0.028), OR, Vector3(0.2, 0, 0), 10)
	k.sphere(0.042, Vector3(0, -0.6, -0.05), PEAU, Vector3(0.75, 1.15, 1.0), 8, 5)
	return k.build()


# ---------------------------------------------------------------- jambes

func _leg(cloth: Color, boot: Color, breeches: bool) -> ArrayMesh:
	var k := Kit.new()
	if breeches:
		k.sphere(0.1, Vector3(0, -0.2, 0), cloth, Vector3(1.08, 2.3, 1.15), 12, 6)
		k.sphere(0.07, Vector3(0, -0.2, 0), cloth, Vector3(1.6, 1.4, 1.0), 10, 5)
	else:
		k.limb(Vector3(0, -0.02, 0), Vector3(0, -0.42, 0.0), 0.085, cloth)
	k.capsule(0.066, 0.22, Vector3(0, -0.42, 0), cloth)
	k.cyl(0.072, 0.072, 0.03, Vector3(0, -0.44, 0), boot, Vector3.ZERO, 10)
	k.cyl(0.068, 0.06, 0.46, Vector3(0, -0.67, 0), boot, Vector3.ZERO, 10)
	k.box(Vector3(0.1, 0.075, 0.25), Vector3(0, -0.93, -0.05), boot)
	k.box(Vector3(0.106, 0.02, 0.262), Vector3(0, -0.965, -0.05), NOIR)
	return k.build()


# ---------------------------------------------------------------- fusilier allemand

func _german_body() -> ArrayMesh:
	var k := Kit.new()
	_tunic(k, FELDGRAU, FELDGRAU.darkened(0.12), COL_VERT, Color(0.45, 0.45, 0.42))
	# ceinturon noir, cartouchières, bretelles en Y
	k.cyl(0.18, 0.18, 0.05, Vector3(0, 1.075, 0), NOIR, Vector3.ZERO, 14, Vector3(1, 1, 0.78))
	k.box(Vector3(0.055, 0.045, 0.02), Vector3(0, 1.075, -0.142), Color(0.4, 0.4, 0.38))
	for sx in [-1, 1]:
		for p in 3:
			k.box(Vector3(0.045, 0.06, 0.035), Vector3(sx * (0.05 + p * 0.045), 1.09, -0.15 + p * 0.01), NOIR)
		k.box(Vector3(0.03, 0.45, 0.012), Vector3(0.09 * sx, 1.32, -0.13), NOIR, Vector3(0, 0, -0.18 * sx))
	k.box(Vector3(0.035, 0.42, 0.012), Vector3(0, 1.3, 0.132), NOIR)
	# boîte à masque à gaz, musette, pelle
	k.cyl(0.05, 0.05, 0.27, Vector3(0.12, 1.02, 0.17), Color(0.30, 0.34, 0.28), Vector3(0, 0, 0.1), 10)
	for r in 3:
		k.cyl(0.053, 0.053, 0.01, Vector3(0.12, 0.92 + r * 0.1, 0.17), Color(0.24, 0.27, 0.22), Vector3(0, 0, 0.1), 10)
	k.box(Vector3(0.16, 0.14, 0.06), Vector3(-0.12, 0.98, 0.17), Color(0.35, 0.33, 0.26))
	k.box(Vector3(0.1, 0.18, 0.02), Vector3(-0.19, 0.93, 0.08), ACIER, Vector3(0, 0, 0.1))
	_head(k, false)
	# casque M35 : calotte et couvre-nuque évasé
	k.sphere(0.128, Vector3(0, 1.775, 0.0), CASQUE, Vector3(1.0, 0.95, 1.06), 16, 6, true)
	k.cyl(0.128, 0.152, 0.075, Vector3(0, 1.74, 0.012), CASQUE, Vector3(0.08, 0, 0), 16, Vector3(1.0, 1.0, 1.06))
	# bras tenant le fusil Kar98k en travers de la poitrine
	var dir := Vector3(-sin(0.7), cos(0.7), 0.0)
	var center := Vector3(0.0, 1.3, -0.25)
	var rh := center + dir * -0.22
	var lh := center + dir * 0.17
	for side in [[1, Vector3(0.25, 1.17, -0.06), rh], [-1, Vector3(-0.27, 1.27, -0.1), lh]]:
		var sh := Vector3(0.215 * side[0], 1.48, 0)
		k.limb(sh, side[1], 0.056, FELDGRAU)
		k.limb(side[1], side[2], 0.05, FELDGRAU)
		k.sphere(0.043, side[2], PEAU, Vector3.ONE, 8, 5)
	var rifle := Basis(Quaternion(Vector3.UP, dir))
	var sk := BoxMesh.new()
	sk.size = Vector3(0.045, 0.72, 0.06)
	k.add(sk, Transform3D(rifle, center + dir * -0.12), BOIS)
	var butt := BoxMesh.new()
	butt.size = Vector3(0.05, 0.22, 0.11)
	k.add(butt, Transform3D(rifle, center + dir * -0.5 + Vector3(0, 0, 0.01)), BOIS)
	var bar := CylinderMesh.new()
	bar.top_radius = 0.011
	bar.bottom_radius = 0.013
	bar.height = 0.42
	bar.radial_segments = 6
	k.add(bar, Transform3D(rifle, center + dir * 0.44), ACIER)
	var bolt := BoxMesh.new()
	bolt.size = Vector3(0.03, 0.14, 0.05)
	k.add(bolt, Transform3D(rifle, center + dir * 0.02 + Vector3(0, 0, -0.04)), ACIER)
	return k.build()
