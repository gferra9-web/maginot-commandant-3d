extends Node3D
## Génère le secteur : relief, rivière, forêts, routes, village. Fournit hauteur et lignes de vue.

const HALF := 240.0
const SIZE := 480.0
const RES := 161
const CELL := SIZE / (RES - 1)
const WATER_Y := 0.6
const GROUND_RES := 240
const OV_RES := 120
const CANOPY := 10.0
const BRIDGE_HALF_LEN := 16.0

var heights := PackedFloat32Array()
var forest_mask := PackedByteArray() # GROUND_RES²
var noise := FastNoiseLite.new()
var noise2 := FastNoiseLite.new()
var routes := {} # nom -> PackedVector2Array
var bridge_pos := Vector2.ZERO
var bridges: Array = []
var cfg: Dictionary = {}
var ground_img: Image
var overlay_img: Image
var overlay_tex: ImageTexture
var terrain_mat: ShaderMaterial
var tree_spots: Array = [] # Vector2 des arbres, pour éviter d'y bâtir
var tree_hash := {}       # case de 8 m -> arbres (abris des fantassins)


func near_tree(p: Vector2, r: float) -> bool:
	var c := Vector2i(int(floor(p.x / 8.0)), int(floor(p.y / 8.0)))
	for dj in [-1, 0, 1]:
		for di in [-1, 0, 1]:
			for q in tree_hash.get(c + Vector2i(di, dj), []):
				if p.distance_to(q) < r:
					return true
	return false
var flags := {} # clé -> Node3D


func build(c: Dictionary) -> void:
	cfg = c
	noise.seed = int(cfg.get("seed", 1940))
	noise.frequency = 0.008
	noise.fractal_octaves = 4
	noise2.seed = 512 + int(cfg.get("seed", 0))
	noise2.frequency = 0.03
	_build_routes()
	_build_heights()
	_build_bridges_pos()
	_build_ground_image()
	_build_mesh()
	_build_outer()
	if has_river():
		_build_water()
	_build_bridges()
	_build_trees()
	_build_village()
	_build_farm()


# ---------------------------------------------------------------- relief

func has_river() -> bool:
	return not (cfg.get("river", {}) as Dictionary).is_empty()


func river_deep() -> bool:
	return has_river() and bool(cfg["river"].get("deep", false))


func river_z(x: float) -> float:
	if not has_river():
		return 1e6
	var r: Dictionary = cfg["river"]
	return r["z"] + r["a1"] * sin(x * r["f1"]) + r["a2"] * sin(x * r["f2"] + 1.3)


func ravine_x(z: float, i := 0) -> float:
	var rv: Dictionary = cfg["ravines"][i]
	return rv["x"] + rv["amp"] * sin(z * rv["f"])


func raw_height(x: float, z: float) -> float:
	var h: float = cfg.get("base", 10.0)
	var near_river := 0.0
	var dr := 1e6
	if has_river():
		dr = z - river_z(x)
		near_river = exp(-pow(dr / 22.0, 2))
	h += noise.get_noise_2d(x, z) * float(cfg.get("noise", 5.0)) * (1.0 - 0.8 * near_river)
	h += 2.0 * sin(x * 0.012) * cos(z * 0.015)
	for rd in cfg.get("ridges", []):
		var col := 1.0 - float(rd["col"]) * exp(-pow((x - float(rd["col_x"])) / float(rd["col_w"]), 2))
		h += float(rd["h"]) * col * exp(-pow((z - float(rd["z"])) / float(rd["w"]), 2))
	h += 6.0 * smoothstep(60.0, 200.0, z)
	for hl in cfg.get("hills", []):
		h += float(hl[3]) * exp(-(pow((x - float(hl[0])) / float(hl[2]), 2) + pow((z - float(hl[1])) / float(hl[2]), 2)))
	if has_river():
		var deep := river_deep()
		var w: float = cfg["river"].get("w", 7.0)
		h -= (11.0 if deep else 9.0) * exp(-pow(dr / (40.0 if deep else 30.0), 2))
		h -= (9.0 if deep else 7.0) * exp(-pow(dr / w, 2))
	var rvs: Array = cfg.get("ravines", [])
	for i in rvs.size():
		var rv: Dictionary = rvs[i]
		var z0: float = rv["z0"]
		var z1: float = rv["z1"]
		if z > z0 and z < z1:
			var fade := smoothstep(z0, z0 + 38.0, z) * (1.0 - smoothstep(z1 - 45.0, z1 - 5.0, z))
			var dx := x - ravine_x(z, i)
			h -= float(rv["depth"]) * fade * exp(-pow(dx / float(rv["w"]), 2))
	var edge: float = max(abs(x), abs(z))
	h += 12.0 * smoothstep(200.0, 240.0, edge)
	return h


func _build_heights() -> void:
	heights.resize(RES * RES)
	for j in RES:
		for i in RES:
			var x := -HALF + i * CELL
			var z := -HALF + j * CELL
			heights[j * RES + i] = raw_height(x, z)


func height_at(x: float, z: float) -> float:
	var fx: float = clamp((x + HALF) / CELL, 0.0, RES - 1.001)
	var fz: float = clamp((z + HALF) / CELL, 0.0, RES - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var h00 := heights[j * RES + i]
	var h10 := heights[j * RES + i + 1]
	var h01 := heights[(j + 1) * RES + i]
	var h11 := heights[(j + 1) * RES + i + 1]
	return lerp(lerp(h00, h10, tx), lerp(h01, h11, tx), tz)


func walk_height(x: float, z: float) -> float:
	var h := height_at(x, z)
	if on_bridge(x, z):
		return WATER_Y + 1.6
	return max(h, WATER_Y - 0.5)


func on_bridge(x: float, z: float) -> bool:
	return bridge_at(x, z) != null


func bridge_at(x: float, z: float, any := false):
	for b in bridges:
		if not b["intact"] and not any:
			continue
		var d: Vector2 = (Vector2(x, z) - b["pos"]).rotated(-float(b["ang"]))
		if abs(d.x) < 4.0 and abs(d.y) < float(b["half"]):
			return b
	return null


func normal_at(x: float, z: float) -> Vector3:
	var e := 1.5
	var hl := height_at(x - e, z)
	var hr := height_at(x + e, z)
	var hd := height_at(x, z - e)
	var hu := height_at(x, z + e)
	return Vector3(hl - hr, 2.0 * e, hd - hu).normalized()


func in_bounds(x: float, z: float) -> bool:
	return abs(x) < HALF - 12.0 and abs(z) < HALF - 12.0


func is_forest(x: float, z: float) -> bool:
	var i := int((x + HALF) / SIZE * GROUND_RES)
	var j := int((z + HALF) / SIZE * GROUND_RES)
	if i < 0 or j < 0 or i >= GROUND_RES or j >= GROUND_RES:
		return false
	return forest_mask[j * GROUND_RES + i] > 0


func _forest_value(x: float, z: float) -> float:
	var n := noise2.get_noise_2d(x * 1.2, z * 1.2) * 0.35
	var best := -1e9
	for f in cfg.get("forests", []):
		var v := 1.0 - (pow((x - float(f[0])) / float(f[2]), 2) + pow((z - float(f[1])) / float(f[3]), 2))
		best = max(best, v)
	return best + n


## Ligne de vue entre deux points 3D (relief + couvert forestier).
func los(a: Vector3, b: Vector3) -> bool:
	var d := b - a
	var dist := Vector2(d.x, d.z).length()
	if dist < 1.0:
		return true
	var steps := int(dist / 4.0) + 1
	for s in range(1, steps):
		var t := float(s) / steps
		var p := a + d * t
		var obstacle := height_at(p.x, p.z)
		var from_a := dist * t
		var from_b := dist * (1.0 - t)
		if from_a > 7.0 and from_b > 7.0 and is_forest(p.x, p.z):
			obstacle += CANOPY
		if p.y < obstacle:
			return false
	return true


# ---------------------------------------------------------------- itinéraires

func _build_routes() -> void:
	var rc: Dictionary = cfg["routes"]
	for key in rc:
		var pts := PackedVector2Array()
		for item in rc[key]:
			if item is String and item == "ravin":
				var rv: Dictionary = cfg["ravines"][0]
				var z: float = float(rv["z0"]) + 24.0
				while z <= float(rv["z1"]) - 40.0:
					pts.append(Vector2(ravine_x(z, 0), z))
					z += 18.0
			else:
				pts.append(Vector2(item[0], item[1]))
		routes[key] = pts


## Ponts : là où les itinéraires listés franchissent la rivière.
func _build_bridges_pos() -> void:
	bridges.clear()
	if not has_river():
		return
	for key in cfg.get("ponts", []):
		var pts: PackedVector2Array = routes[key]
		for k in range(pts.size() - 1):
			var a := pts[k]
			var b := pts[k + 1]
			var fa := a.y - river_z(a.x)
			var fb := b.y - river_z(b.x)
			if fa * fb > 0.0:
				continue
			var lo := 0.0
			var hi := 1.0
			for it in 24:
				var m := (lo + hi) * 0.5
				var pm := a.lerp(b, m)
				if (pm.y - river_z(pm.x)) * fa > 0.0:
					lo = m
				else:
					hi = m
			var pos := a.lerp(b, lo)
			var dir := (b - a).normalized()
			var half := 8.0
			for sgn in [-1.0, 1.0]:
				for d in range(1, 60):
					var q: Vector2 = pos + dir * d * sgn
					if raw_height(q.x, q.y) < WATER_Y + 0.6:
						half = maxf(half, d + 4.0)
			bridges.append({"pos": pos, "route": key, "ang": atan2(-dir.x, dir.y), "intact": true, "node": null, "rebuild": 0.0, "half": half})
			break
	if not bridges.is_empty():
		bridge_pos = bridges[0]["pos"]


func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t: float = clamp((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _road_dist(x: float, z: float) -> float:
	var best := 1e9
	var p := Vector2(x, z)
	for key in ["route", "chemin"]:
		var pts: PackedVector2Array = routes[key]
		for k in range(pts.size() - 1):
			best = min(best, _seg_dist(p, pts[k], pts[k + 1]))
	return best


func route_dist(p: Vector2) -> float:
	var best := 1e9
	for key in routes:
		var pts: PackedVector2Array = routes[key]
		for k in range(pts.size() - 1):
			best = min(best, _seg_dist(p, pts[k], pts[k + 1]))
	return best


# ---------------------------------------------------------------- textures

func _build_ground_image() -> void:
	ground_img = Image.create(GROUND_RES, GROUND_RES, false, Image.FORMAT_RGBA8)
	forest_mask.resize(GROUND_RES * GROUND_RES)
	var cs := SIZE / GROUND_RES
	var road_strength := PackedFloat32Array()
	road_strength.resize(GROUND_RES * GROUND_RES)
	# routes : estampage le long des segments
	var widths := {"route": 4.5, "chemin": 2.6}
	for key in widths:
		var w: float = widths[key]
		var pts: PackedVector2Array = routes[key]
		for k in range(pts.size() - 1):
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[k + 1]
			var n := int(a.distance_to(b) / 1.0)
			for s in n + 1:
				var p := a.lerp(b, float(s) / max(n, 1))
				var r := int(ceil((w + 2.0) / cs))
				var ci := int((p.x + HALF) / cs)
				var cj := int((p.y + HALF) / cs)
				for dj in range(-r, r + 1):
					for di in range(-r, r + 1):
						var ii := ci + di
						var jj := cj + dj
						if ii < 0 or jj < 0 or ii >= GROUND_RES or jj >= GROUND_RES:
							continue
						var cx := -HALF + (ii + 0.5) * cs
						var cz := -HALF + (jj + 0.5) * cs
						var d := Vector2(cx, cz).distance_to(p)
						var v: float = 1.0 - smoothstep(w * 0.5, w * 0.5 + 2.0, d)
						var idx := jj * GROUND_RES + ii
						road_strength[idx] = max(road_strength[idx], v)
	for j in GROUND_RES:
		for i in GROUND_RES:
			var x := -HALF + (i + 0.5) * cs
			var z := -HALF + (j + 0.5) * cs
			var idx := j * GROUND_RES + i
			var f := _forest_value(x, z)
			var h := raw_height(x, z)
			var forest := f > 0.0 and h > WATER_Y + 1.0 and road_strength[idx] < 0.3
			forest_mask[idx] = 1 if forest else 0
			var fv: float = clamp(f * 4.0, 0.0, 1.0) if forest else 0.0
			ground_img.set_pixel(i, j, Color(road_strength[idx], fv, 0.0, 1.0))
	overlay_img = Image.create(OV_RES, OV_RES, false, Image.FORMAT_RGBA8)
	overlay_img.fill(Color(0, 0, 0, 0))
	overlay_tex = ImageTexture.create_from_image(overlay_img)


func _detail_texture() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 77
	n.frequency = 0.02
	n.fractal_octaves = 5
	var img := n.get_seamless_image(256, 256)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_mesh() -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize(RES * RES)
	norms.resize(RES * RES)
	for j in RES:
		for i in RES:
			var x := -HALF + i * CELL
			var z := -HALF + j * CELL
			verts[j * RES + i] = Vector3(x, heights[j * RES + i], z)
	for j in RES:
		for i in RES:
			var il: int = max(i - 1, 0)
			var ir: int = min(i + 1, RES - 1)
			var jd: int = max(j - 1, 0)
			var ju: int = min(j + 1, RES - 1)
			var dx := heights[j * RES + ir] - heights[j * RES + il]
			var dz := heights[ju * RES + i] - heights[jd * RES + i]
			norms[j * RES + i] = Vector3(-dx, 2.0 * CELL, -dz).normalized()
	for j in RES - 1:
		for i in RES - 1:
			var a := j * RES + i
			var b := a + 1
			var c := a + RES
			var d := c + 1
			idx.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = load("res://shaders/terrain.gdshader")
	terrain_mat.set_shader_parameter("ground_tex", ImageTexture.create_from_image(ground_img))
	terrain_mat.set_shader_parameter("overlay_tex", overlay_tex)
	terrain_mat.set_shader_parameter("detail_noise", _detail_texture())
	terrain_mat.set_shader_parameter("world_half", HALF)
	terrain_mat.set_shader_parameter("water_y", WATER_Y)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = terrain_mat
	mi.name = "Relief"
	add_child(mi)


## Hauteur hors secteur : collines lointaines pour l'horizon.
func outer_height(x: float, z: float) -> float:
	var h := raw_height(x, z)
	var r: float = max(abs(x), abs(z))
	h += smoothstep(260.0, 600.0, r) * (18.0 + 30.0 * noise.get_noise_2d(x * 0.25, z * 0.25))
	return h


func _build_outer() -> void:
	var ext := 1400.0
	var step := 40.0
	var n := int(ext * 2.0 / step) + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize(n * n)
	norms.resize(n * n)
	for j in n:
		for i in n:
			var x := -ext + i * step
			var z := -ext + j * step
			verts[j * n + i] = Vector3(x, outer_height(x, z), z)
	for j in n:
		for i in n:
			var x := -ext + i * step
			var z := -ext + j * step
			var dx := outer_height(x + 2.0, z) - outer_height(x - 2.0, z)
			var dz := outer_height(x, z + 2.0) - outer_height(x, z - 2.0)
			norms[j * n + i] = Vector3(-dx, 4.0, -dz).normalized()
	for j in n - 1:
		for i in n - 1:
			var cx := -ext + (i + 0.5) * step
			var cz := -ext + (j + 0.5) * step
			if abs(cx) < HALF and abs(cz) < HALF:
				continue
			var a := j * n + i
			var b := a + 1
			var c := a + n
			var d := c + 1
			idx.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m: ShaderMaterial = terrain_mat.duplicate()
	m.set_shader_parameter("use_ground", 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Horizon"
	add_child(mi)


func set_overlay_visible(v: bool) -> void:
	terrain_mat.set_shader_parameter("overlay_on", 1.0 if v else 0.0)


func push_overlay() -> void:
	overlay_tex.update(overlay_img)


func _build_water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE)
	pm.subdivide_width = 0
	pm.subdivide_depth = 0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(0, WATER_Y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Eau"
	add_child(mi)


# ---------------------------------------------------------------- décor

static func mat_color(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot_y := 0.0) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi


func _build_bridges() -> void:
	for b in bridges:
		_build_bridge(b)


func _build_bridge(b: Dictionary) -> void:
	if b["node"] != null:
		b["node"].queue_free()
	var stone := mat_color(Color(0.55, 0.52, 0.47))
	var wood := mat_color(Color(0.36, 0.27, 0.18))
	var n := Node3D.new()
	n.name = "Pont"
	var p: Vector2 = b["pos"]
	n.position = Vector3(p.x, WATER_Y, p.y)
	n.rotation.y = -float(b["ang"])
	add_child(n)
	var half: float = b["half"]
	var np := int(half / 9.0)
	for k in range(-np, np + 1):
		_add_box(n, Vector3(6.0, 7.0, 1.4), Vector3(0, -2.3, k * 9.0), stone)
	if b["intact"]:
		_add_box(n, Vector3(7.0, 0.6, half * 2.0 + 2.0), Vector3(0, 1.3, 0), wood)
		for side in [-1, 1]:
			_add_box(n, Vector3(0.3, 0.9, half * 2.0 + 2.0), Vector3(side * 3.4, 2.0, 0), wood)
	else:
		var black := mat_color(Color(0.15, 0.13, 0.11))
		for k in [-1, 1]:
			var piece := _add_box(n, Vector3(7.0, 0.6, 8.0), Vector3(0, 0.6, k * (half - 3.0)), black)
			piece.rotation.x = k * 0.25
	b["node"] = n


func set_bridge(b: Dictionary, intact: bool) -> void:
	b["intact"] = intact
	_build_bridge(b)


func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var spots: Array = [] # [pos, kind, scale, color]
	var step := 5.5
	var z := -HALF + 10.0
	while z < HALF - 10.0:
		var x := -HALF + 10.0
		while x < HALF - 10.0:
			var px := x + rng.randf_range(-2.0, 2.0)
			var pz := z + rng.randf_range(-2.0, 2.0)
			if is_forest(px, pz) and route_dist(Vector2(px, pz)) > 3.5:
				spots.append(Vector2(px, pz))
			x += step
		z += step
	# haies de bocage le long de quelques limites de champs (arrière)
	for k in 70:
		var hx := rng.randf_range(-200, 200)
		var hz := rng.randf_range(-200, 200)
		var horizontal := rng.randf() < 0.5
		for s in 10:
			var p := Vector2(hx + (s * 4.0 if horizontal else 0.0), hz + (0.0 if horizontal else s * 4.0))
			if raw_height(p.x, p.y) > WATER_Y + 1.5 and route_dist(p) > 6.0 and p.y > -60.0:
				spots.append(p)
	# arbres isolés
	for k in 160:
		var p := Vector2(rng.randf_range(-225, 225), rng.randf_range(-225, 225))
		if raw_height(p.x, p.y) > WATER_Y + 1.5 and route_dist(p) > 6.0:
			spots.append(p)
	tree_spots = spots.duplicate()
	tree_hash.clear()
	for p in tree_spots:
		var key := Vector2i(int(floor(p.x / 8.0)), int(floor(p.y / 8.0)))
		if not tree_hash.has(key):
			tree_hash[key] = []
		tree_hash[key].append(p)
	# bois lointains (horizon)
	for k in 45:
		var ang := rng.randf() * TAU
		var r := rng.randf_range(300.0, 900.0)
		var c := Vector2(sin(ang), cos(ang)) * r
		for t in 26:
			var p := c + Vector2(rng.randf_range(-45, 45), rng.randf_range(-30, 30))
			if max(abs(p.x), abs(p.y)) > HALF + 8.0:
				spots.append(p)
	var trunk_mm := MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.28
	trunk.height = 3.0
	trunk.radial_segments = 5
	trunk.rings = 1
	trunk_mm.mesh = trunk
	var leaf_mm := MultiMesh.new()
	leaf_mm.transform_format = MultiMesh.TRANSFORM_3D
	leaf_mm.use_colors = true
	var crown := SphereMesh.new()
	crown.radius = 1.0
	crown.height = 1.7
	crown.radial_segments = 7
	crown.rings = 4
	leaf_mm.mesh = crown
	var pine_mm := MultiMesh.new()
	pine_mm.transform_format = MultiMesh.TRANSFORM_3D
	pine_mm.use_colors = true
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.0
	cone.height = 2.0
	cone.radial_segments = 6
	cone.rings = 1
	pine_mm.mesh = cone
	var leaves: Array = []
	var pines: Array = []
	for p in spots:
		if rng.randf() < 0.35 and p.x < -60:
			pines.append(p)
		else:
			leaves.append(p)
	trunk_mm.instance_count = spots.size()
	leaf_mm.instance_count = leaves.size()
	pine_mm.instance_count = pines.size()
	var ti := 0
	for k in leaves.size():
		var p: Vector2 = leaves[k]
		var y := _tree_ground(p)
		var s := rng.randf_range(0.8, 1.35)
		trunk_mm.set_instance_transform(ti, Transform3D(Basis.from_scale(Vector3(s, s, s)), Vector3(p.x, y + 1.4 * s, p.y)))
		ti += 1
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(3.6 * s, 3.4 * s, 3.6 * s))
		leaf_mm.set_instance_transform(k, Transform3D(b, Vector3(p.x, y + 5.6 * s, p.y)))
		var g := rng.randf_range(0.0, 1.0)
		leaf_mm.set_instance_color(k, Color(0.16 + 0.10 * g, 0.30 + 0.12 * g, 0.10 + 0.04 * g))
	for k in pines.size():
		var p: Vector2 = pines[k]
		var y := _tree_ground(p)
		var s := rng.randf_range(0.9, 1.4)
		trunk_mm.set_instance_transform(ti, Transform3D(Basis.from_scale(Vector3(s, s, s)), Vector3(p.x, y + 1.4 * s, p.y)))
		ti += 1
		var b := Basis.from_scale(Vector3(2.6 * s, 4.5 * s, 2.6 * s))
		pine_mm.set_instance_transform(k, Transform3D(b, Vector3(p.x, y + 6.5 * s, p.y)))
		var g := rng.randf_range(0.0, 1.0)
		pine_mm.set_instance_color(k, Color(0.10 + 0.05 * g, 0.22 + 0.08 * g, 0.12 + 0.04 * g))
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.vertex_color_use_as_albedo = true
	leaf_mat.vertex_color_is_srgb = true
	leaf_mat.roughness = 1.0
	for pair in [[trunk_mm, mat_color(Color(0.30, 0.22, 0.15))], [leaf_mm, leaf_mat], [pine_mm, leaf_mat]]:
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = pair[0]
		mmi.material_override = pair[1]
		add_child(mmi)


func _tree_ground(p: Vector2) -> float:
	if max(abs(p.x), abs(p.y)) > HALF:
		return outer_height(p.x, p.y) - 1.0
	return height_at(p.x, p.y)


func _house(parent: Node3D, pos: Vector2, rot: float, w: float, l: float, hgt: float, wall: Color, roof: Color) -> void:
	var y := height_at(pos.x, pos.y)
	var n := Node3D.new()
	n.position = Vector3(pos.x, y, pos.y)
	n.rotation.y = rot
	parent.add_child(n)
	_add_box(n, Vector3(w, hgt + 1.0, l), Vector3(0, (hgt + 1.0) * 0.5 - 1.0, 0), mat_color(wall))
	var pm := PrismMesh.new()
	pm.size = Vector3(w + 0.6, 2.4, l + 0.6)
	var r := MeshInstance3D.new()
	r.mesh = pm
	r.material_override = mat_color(roof)
	r.position = Vector3(0, hgt + 1.2, 0)
	n.add_child(r)
	var dark := mat_color(Color(0.12, 0.11, 0.1))
	_add_box(n, Vector3(1.0, 1.9, 0.1), Vector3(0, 0.95, l * 0.5 + 0.02), dark)
	for sx in [-1, 1]:
		_add_box(n, Vector3(0.8, 0.8, 0.1), Vector3(sx * w * 0.28, hgt * 0.62, l * 0.5 + 0.02), dark)


func _build_village() -> void:
	var v := Node3D.new()
	v.name = "Village"
	add_child(v)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var walls := [Color(0.86, 0.82, 0.72), Color(0.80, 0.74, 0.62), Color(0.90, 0.88, 0.82), Color(0.75, 0.70, 0.62)]
	var roofs := [Color(0.55, 0.25, 0.18), Color(0.45, 0.22, 0.16), Color(0.35, 0.33, 0.33)]
	var vc: Vector2 = cfg.get("village", Vector2(0, 150))
	var off := vc - Vector2(0, 150)
	var lots := [Vector2(-16, 140), Vector2(-17, 156), Vector2(15, 138), Vector2(17, 154), Vector2(-15, 172),
		Vector2(16, 170), Vector2(-34, 150), Vector2(34, 160), Vector2(-30, 168), Vector2(30, 176), Vector2(-2, 186)]
	for p0 in lots:
		var p: Vector2 = p0 + off
		var rot := (PI * 0.5 if abs(p.x) < 25 else 0.0) + rng.randf_range(-0.08, 0.08)
		_house(v, p, rot, rng.randf_range(6, 9), rng.randf_range(8, 11), rng.randf_range(3.5, 5.5),
			walls[rng.randi() % walls.size()], roofs[rng.randi() % roofs.size()])
	# église
	var c := Vector2(-2, 166) + off
	var y := height_at(c.x, c.y)
	var stone := mat_color(Color(0.72, 0.68, 0.6))
	var ch := Node3D.new()
	ch.position = Vector3(c.x, y, c.y)
	v.add_child(ch)
	_add_box(ch, Vector3(8, 8, 16), Vector3(0, 3, 0), stone)
	var pm := PrismMesh.new()
	pm.size = Vector3(8.6, 3.5, 16.6)
	var r := MeshInstance3D.new()
	r.mesh = pm
	r.material_override = mat_color(Color(0.3, 0.3, 0.32))
	r.position = Vector3(0, 8.7, 0)
	ch.add_child(r)
	_add_box(ch, Vector3(4, 16, 4), Vector3(0, 7, -9), stone)
	var spire := CylinderMesh.new()
	spire.top_radius = 0.0
	spire.bottom_radius = 2.6
	spire.height = 7.0
	spire.radial_segments = 4
	var s := MeshInstance3D.new()
	s.mesh = spire
	s.material_override = mat_color(Color(0.3, 0.3, 0.32))
	s.position = Vector3(0, 18.5, -9)
	s.rotation.y = PI * 0.25
	ch.add_child(s)


func _build_farm() -> void:
	var f := Node3D.new()
	f.name = "Ferme"
	add_child(f)
	var cands := [[Vector2(-28, -140), 0.3], [Vector2(40, -150), 1.4], [Vector2(150, 175), 0.1], [Vector2(-150, 170), 0.5], [Vector2(-90, 140), 1.2]]
	var n := 0
	for c in cands:
		var p: Vector2 = c[0]
		if route_dist(p) < 14.0 or is_forest(p.x, p.y) or raw_height(p.x, p.y) < WATER_Y + 2.0 or abs(p.y - river_z(p.x)) < 25.0:
			continue
		_house(f, p, c[1], 8, 14, 4.5, Color(0.78, 0.72, 0.62), Color(0.45, 0.25, 0.18))
		_house(f, p + Vector2(-12, 10).rotated(c[1]), c[1] + 1.5, 7, 12, 4.0, Color(0.60, 0.50, 0.40), Color(0.35, 0.33, 0.33))
		n += 1
		if n >= 3:
			break


## Fanion de reconnaissance (pédagogie)
func add_flag(key: String, p: Vector2) -> Node3D:
	var y := height_at(p.x, p.y)
	var n := Node3D.new()
	n.position = Vector3(p.x, y, p.y)
	add_child(n)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06
	pole.bottom_radius = 0.06
	pole.height = 5.0
	var pm := MeshInstance3D.new()
	pm.mesh = pole
	pm.material_override = mat_color(Color(0.85, 0.85, 0.8))
	pm.position.y = 2.5
	n.add_child(pm)
	var colors := [Color(0.1, 0.2, 0.7), Color(0.95, 0.95, 0.95), Color(0.8, 0.1, 0.1)]
	for k in 3:
		var m := StandardMaterial3D.new()
		m.albedo_color = colors[k]
		m.emission_enabled = true
		m.emission = colors[k] * 0.4
		_add_box(n, Vector3(0.05, 1.0, 0.6), Vector3(0, 4.4, 0.35 + k * 0.6), m)
	var ring := TorusMesh.new()
	ring.inner_radius = 2.6
	ring.outer_radius = 3.0
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(1.0, 0.85, 0.2, 0.8)
	rm.emission_enabled = true
	rm.emission = Color(1.0, 0.8, 0.2)
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ri := MeshInstance3D.new()
	ri.mesh = ring
	ri.material_override = rm
	ri.position.y = 0.4
	ri.name = "Anneau"
	n.add_child(ri)
	flags[key] = n
	return n


## Calcul de champ de vue (viewshed) par rayons : 2 = vu, 1 = dans la portée mais caché.
func compute_vis(eye: Vector3, yaw: float, arc_deg: float, rmin: float, rmax: float) -> PackedByteArray:
	var vis := PackedByteArray()
	vis.resize(OV_RES * OV_RES)
	var ocell := SIZE / OV_RES
	var full := arc_deg >= 359.0
	var half_arc := deg_to_rad(arc_deg * 0.5)
	var n_rays := int(ceil(TAU * rmax / (ocell * 0.8)))
	var step := ocell * 0.75
	var n_steps := int(rmax / step)
	for r in n_rays:
		var a := TAU * r / n_rays
		if not full and abs(wrapf(a - yaw, -PI, PI)) > half_arc:
			continue
		var dx := -sin(a)
		var dz := -cos(a)
		var max_slope := -1e9
		for s in range(1, n_steps + 1):
			var d := s * step
			var px := eye.x + dx * d
			var pz := eye.z + dz * d
			if abs(px) >= HALF or abs(pz) >= HALF:
				break
			var g := height_at(px, pz)
			var slope := (g + 1.4 - eye.y) / d
			var ci := int((px + HALF) / ocell)
			var cj := int((pz + HALF) / ocell)
			var idx := cj * OV_RES + ci
			if d >= rmin:
				if slope >= max_slope:
					vis[idx] = 2
				elif vis[idx] == 0:
					vis[idx] = 1
			var ob := g
			if d > 7.0 and is_forest(px, pz):
				ob += CANOPY
			max_slope = max(max_slope, (ob - eye.y) / d)
	return vis


func vis_index(x: float, z: float) -> int:
	var ocell := SIZE / OV_RES
	var ci: int = clamp(int((x + HALF) / ocell), 0, OV_RES - 1)
	var cj: int = clamp(int((z + HALF) / ocell), 0, OV_RES - 1)
	return cj * OV_RES + ci
