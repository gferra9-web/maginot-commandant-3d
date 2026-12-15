extends RefCounted
## Assemble plusieurs primitives colorées en un seul maillage (un seul appel de dessin).

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()

static var _mat: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.78
	return _mat


func add(mesh: PrimitiveMesh, xf: Transform3D, c: Color) -> void:
	var arr := mesh.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ind: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var base := verts.size()
	var nb := xf.basis.inverse().transposed()
	for k in v.size():
		verts.append(xf * v[k])
		norms.append((nb * n[k]).normalized())
		cols.append(c)
	for k in ind.size():
		idx.append(base + ind[k])


func build() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, material())
	return m


# ---------------------------------------------------------------- primitives

static func xf(pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot).scaled(scl)
	return Transform3D(b, pos)


func box(size: Vector3, pos: Vector3, c: Color, rot := Vector3.ZERO) -> void:
	var m := BoxMesh.new()
	m.size = size
	add(m, xf(pos, rot), c)


func cyl(r_top: float, r_bot: float, h: float, pos: Vector3, c: Color, rot := Vector3.ZERO, seg := 10, scl := Vector3.ONE) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	add(m, xf(pos, rot, scl), c)


func sphere(r: float, pos: Vector3, c: Color, scl := Vector3.ONE, seg := 10, rings := 6, hemi := false, rot := Vector3.ZERO) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r if hemi else r * 2.0
	m.is_hemisphere = hemi
	m.radial_segments = seg
	m.rings = rings
	add(m, xf(pos, rot, scl), c)


func capsule(r: float, h: float, pos: Vector3, c: Color, rot := Vector3.ZERO, scl := Vector3.ONE) -> void:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 10
	m.rings = 3
	add(m, xf(pos, rot, scl), c)


## Capsule tendue entre deux points (membres).
func limb(a: Vector3, b: Vector3, r: float, c: Color) -> void:
	var d := b - a
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = d.length() + r * 2.0
	m.radial_segments = 10
	m.rings = 3
	var basis := Basis(Quaternion(Vector3.UP, d.normalized()))
	add(m, Transform3D(basis, (a + b) * 0.5), c)
