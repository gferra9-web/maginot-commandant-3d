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


func setup(k: String, is_ghost := false) -> void:
	kind = k
	spec = D.OUVRAGES[k]
	ghost = is_ghost
	hp_max = spec.get("hp", 0.0)
	hp = hp_max
	_build_model()


func is_obstacle() -> bool:
	return kind == "barb" or kind == "rails"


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
	if is_obstacle():
		vis = PackedByteArray()
		return
	vis = terrain.compute_vis(eye(), rotation.y, spec.get("arc", 360.0), spec.get("min", 0.0), spec.get("portee", 0.0))


func sees_cell(idx: int) -> bool:
	return vis.size() > 0 and vis[idx] == 2 and not detruit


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
			_box(model, Vector3(7.5, 1.2, 7.5), Vector3(0, -0.2, 0.6), earth).scale = Vector3(1.2, 1, 1.2)
			_box(model, Vector3(6.0, 3.2, 5.0), Vector3(0, 1.0, 0), _concrete)
			_box(model, Vector3(6.6, 0.5, 5.6), Vector3(0, 2.75, 0), _concrete)
			_box(model, Vector3(1.6, 0.45, 0.2), Vector3(-1.3, 1.5, -2.52), dark)
			_box(model, Vector3(1.6, 0.45, 0.2), Vector3(1.3, 1.5, -2.52), dark)
			_cyl(model, 0.9, 1.0, 1.0, Vector3(1.6, 3.4, 1.0), steel)
			_dome(model, 0.9, Vector3(1.6, 3.9, 1.0), steel)
			_cyl(model, 0.04, 0.04, 1.0, Vector3(-1.3, 1.5, -2.9), steel, 6).rotation.x = PI * 0.5
			_cyl(model, 0.04, 0.04, 1.0, Vector3(1.3, 1.5, -2.9), steel, 6).rotation.x = PI * 0.5
		"ac":
			_box(model, Vector3(9.5, 1.2, 9.0), Vector3(0, -0.2, 0.6), earth)
			_box(model, Vector3(8.0, 3.6, 6.0), Vector3(0, 1.2, 0), _concrete)
			_box(model, Vector3(8.6, 0.6, 6.6), Vector3(0, 3.2, 0), _concrete)
			_box(model, Vector3(2.0, 1.0, 0.2), Vector3(0, 1.6, -3.02), dark)
			var gun := _cyl(model, 0.09, 0.12, 2.2, Vector3(0, 1.6, -3.9), steel, 8)
			gun.rotation.x = PI * 0.5
			_box(model, Vector3(1.4, 0.4, 0.2), Vector3(2.8, 1.8, -3.02), dark)
			_cyl(model, 1.0, 1.1, 1.0, Vector3(-2.5, 3.9, 1.2), steel)
			_dome(model, 1.0, Vector3(-2.5, 4.4, 1.2), steel)
		"art":
			_cyl(model, 5.5, 6.5, 1.4, Vector3(0, 0.2, 0), earth, 16)
			_cyl(model, 4.2, 4.6, 1.2, Vector3(0, 0.9, 0), _concrete, 20)
			turret = Node3D.new()
			turret.position = Vector3(0, 1.5, 0)
			model.add_child(turret)
			_cyl(turret, 2.6, 2.8, 1.0, Vector3(0, 0.3, 0), steel, 18)
			_dome(turret, 2.6, Vector3(0, 0.8, 0), steel).scale = Vector3(1, 0.45, 1)
			for sx in [-0.45, 0.45]:
				var b := _cyl(turret, 0.11, 0.14, 3.2, Vector3(sx, 0.55, -3.6), steel, 8)
				b.rotation.x = PI * 0.5
		"obs":
			_cyl(model, 2.4, 3.0, 0.8, Vector3(0, 0.1, 0), earth, 12)
			_cyl(model, 1.6, 1.8, 0.8, Vector3(0, 0.6, 0), _concrete, 14)
			_cyl(model, 1.0, 1.05, 1.6, Vector3(0, 1.6, 0), steel, 14)
			_dome(model, 1.0, Vector3(0, 2.4, 0), steel)
			for k in 6:
				var a := k * TAU / 6.0
				var s := _box(model, Vector3(0.5, 0.18, 0.1), Vector3(sin(a) * 1.02, 2.0, cos(a) * 1.02), dark)
				s.rotation.y = a
			var pole := _cyl(model, 0.03, 0.03, 1.6, Vector3(0.4, 3.4, 0), steel, 5)
			pole.name = "Periscope"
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
		sm.radius = 5.5 if kind != "obs" else 2.6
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
	label.visible = v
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
