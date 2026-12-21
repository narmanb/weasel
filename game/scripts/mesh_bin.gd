class_name MeshBin
extends RefCounted
## Turns the raw sculpt bakes written by tools/*.py into Godot meshes (run through tools/import_meshes.sh).

static func load_weasel(path: String) -> ArrayMesh:
	var f := FileAccess.open(path, FileAccess.READ)
	var n := f.get_32()
	var nt := f.get_32()
	var get_f := func(c: int) -> PackedFloat32Array: return f.get_buffer(n * c * 4).to_float32_array()
	var pos: PackedFloat32Array = get_f.call(3)
	var nrm: PackedFloat32Array = get_f.call(3)
	var tan3: PackedFloat32Array = get_f.call(3)
	var c0: PackedFloat32Array = get_f.call(4)
	var c1: PackedFloat32Array = get_f.call(4)
	var c2: PackedFloat32Array = get_f.call(4)
	var c3: PackedFloat32Array = get_f.call(4)
	var col: PackedFloat32Array = get_f.call(4)
	var idx := f.get_buffer(nt * 12).to_int32_array()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var tang := PackedFloat32Array()
	tang.resize(n * 4)
	for i in n:
		tang[i * 4] = tan3[i * 3]; tang[i * 4 + 1] = tan3[i * 3 + 1]; tang[i * 4 + 2] = tan3[i * 3 + 2]; tang[i * 4 + 3] = 1.0
	var colors := PackedColorArray()
	colors.resize(n)
	for i in n:
		colors[i] = Color(col[i * 4], col[i * 4 + 1], col[i * 4 + 2], col[i * 4 + 3])
	a[Mesh.ARRAY_VERTEX] = _v3(pos, n)
	a[Mesh.ARRAY_NORMAL] = _v3(nrm, n)
	a[Mesh.ARRAY_TANGENT] = tang
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_CUSTOM0] = _half(c0)
	a[Mesh.ARRAY_CUSTOM1] = _half(c1)
	a[Mesh.ARRAY_CUSTOM2] = _unorm(c2)
	a[Mesh.ARRAY_CUSTOM3] = _unorm(c3)
	a[Mesh.ARRAY_INDEX] = idx
	var flags := (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	return m

static func _v3(p: PackedFloat32Array, n: int) -> PackedVector3Array:
	var o := PackedVector3Array()
	o.resize(n)
	for i in n:
		o[i] = Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2])
	return o

static func _half(p: PackedFloat32Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(p.size() * 2)
	for i in p.size():
		b.encode_half(i * 2, p[i])
	return b

static func _unorm(p: PackedFloat32Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(p.size())
	for i in p.size():
		b[i] = int(clampf(p[i], 0.0, 1.0) * 255.0 + 0.5)
	return b
