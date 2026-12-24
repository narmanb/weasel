extends SceneTree
# godot --headless --path game -s ../tools/import_meshes.gd -- <bake dir>
func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var MB: GDScript = load("res://scripts/mesh_bin.gd")
	ResourceSaver.save(MB.load_weasel(dir + "/weasel.bin"), "res://assets/weasel/weasel.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(MB.load_weasel(dir + "/coat.bin"), "res://assets/weasel/coat.res", ResourceSaver.FLAG_COMPRESS)      # lighter copy for the fur layers
	# teeth + tongue
	var f := FileAccess.open(dir + "/mouth.bin", FileAccess.READ)
	var parts := {}
	for i in 3:
		var nm := f.get_buffer(16).get_string_from_ascii()
		var n := f.get_32(); var t := f.get_32()
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = MB._v3(f.get_buffer(n * 12).to_float32_array(), n)
		a[Mesh.ARRAY_NORMAL] = MB._v3(f.get_buffer(n * 12).to_float32_array(), n)
		a[Mesh.ARRAY_INDEX] = f.get_buffer(t * 12).to_int32_array()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		parts[nm] = m
	var r := Resource.new(); r.set_meta("parts", parts)
	ResourceSaver.save(r, "res://assets/weasel/mouth.res", ResourceSaver.FLAG_COMPRESS)
	# food, prey, scenery
	f = FileAccess.open(dir + "/props.bin", FileAccess.READ)
	parts = {}
	for i in f.get_32():
		var nm := f.get_buffer(16).get_string_from_ascii()
		var n := f.get_32(); var t := f.get_32(); var has_uv := f.get_32()
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = MB._v3(f.get_buffer(n * 12).to_float32_array(), n)
		a[Mesh.ARRAY_NORMAL] = MB._v3(f.get_buffer(n * 12).to_float32_array(), n)
		var c := f.get_buffer(n * 16).to_float32_array()
		var cols := PackedColorArray(); cols.resize(n)
		for k in n: cols[k] = Color(c[k * 4], c[k * 4 + 1], c[k * 4 + 2], c[k * 4 + 3])
		a[Mesh.ARRAY_COLOR] = cols
		if has_uv:
			var u := f.get_buffer(n * 8).to_float32_array()
			var uv := PackedVector2Array(); uv.resize(n)
			for k in n: uv[k] = Vector2(u[k * 2], u[k * 2 + 1])
			a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = f.get_buffer(t * 12).to_int32_array()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); parts[nm] = m
	r = Resource.new(); r.set_meta("parts", parts)
	ResourceSaver.save(r, "res://assets/props/props.res", ResourceSaver.FLAG_COMPRESS)
	_kinds(dir + "/city.bin", "res://assets/city/city.res", MB); _kinds(dir + "/kit.bin", "res://assets/city/kit.res", MB); _street(dir, MB)
	DirAccess.copy_absolute(dir + "/strands.bin", ProjectSettings.globalize_path("res://assets/weasel/strands.bin"))
	quit()

## Architecture: mesh (surface 0 outside, 1 rooms), eating grid, ground-level walls.
func _kinds(from: String, to: String, MB: GDScript) -> void:
	var f := FileAccess.open(from, FileAccess.READ); var out := {}
	for i in f.get_32():
		var nm := f.get_buffer(16).get_string_from_ascii(); var n := f.get_32(); var t := f.get_32(); var outer := f.get_32(); var nw := f.get_32(); var ns := f.get_32()
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = MB._v3(f.get_buffer(n * 12).to_float32_array(), n); a[Mesh.ARRAY_NORMAL] = MB._v3(f.get_buffer(n * 12).to_float32_array(), n); a[Mesh.ARRAY_TANGENT] = f.get_buffer(n * 16).to_float32_array()
		var c := f.get_buffer(n * 16).to_float32_array(); var cols := PackedColorArray(); cols.resize(n)
		for k in n: cols[k] = Color(c[k * 4], c[k * 4 + 1], c[k * 4 + 2], c[k * 4 + 3])
		a[Mesh.ARRAY_COLOR] = cols
		for s in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			var u := f.get_buffer(n * 8).to_float32_array(); var uv := PackedVector2Array(); uv.resize(n)
			for k in n: uv[k] = Vector2(u[k * 2], u[k * 2 + 1])
			a[s] = uv
		var idx := f.get_buffer(t * 12).to_int32_array(); var m := ArrayMesh.new()
		for part in [idx.slice(0, outer * 3), idx.slice(outer * 3)]:
			if part.size() > 0: m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _only(a, part))
		var d := Vector3i(f.get_32(), f.get_32(), f.get_32()); var cell := f.get_float(); var lo := Vector3(f.get_float(), f.get_float(), f.get_float())
		var mass := f.get_buffer(d.x * d.y * d.z * 4).to_float32_array(); var walls := f.get_buffer(nw * 20).to_float32_array(); f.get_buffer(ns * 12)
		out[nm] = {"mesh": m, "dims": d, "cell": cell, "lo": lo, "mass": mass, "walls": walls}
	var r := Resource.new(); r.set_meta("kinds", out); ResourceSaver.save(r, to, ResourceSaver.FLAG_COMPRESS)

## Keeps just the vertices a set of triangles uses.
func _only(a: Array, idx: PackedInt32Array) -> Array:
	var to := {}; var keep := PackedInt32Array(); var ni := PackedInt32Array(); ni.resize(idx.size())
	for k in idx.size():
		if not to.has(idx[k]): to[idx[k]] = keep.size(); keep.append(idx[k])
		ni[k] = to[idx[k]]
	var o := a.duplicate(); o[Mesh.ARRAY_INDEX] = ni
	for s in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var q: Variant = a[s].duplicate(); q.resize(keep.size())
		for k in keep.size(): q[k] = a[s][keep[k]]
		o[s] = q
	var tg := PackedFloat32Array(); tg.resize(keep.size() * 4)
	for k in keep.size():
		for j in 4: tg[k * 4 + j] = a[Mesh.ARRAY_TANGENT][keep[k] * 4 + j]
	o[Mesh.ARRAY_TANGENT] = tg; return o

## Street clutter and people.
func _street(dir: String, MB: GDScript) -> void:
	var f := FileAccess.open(dir + "/street.bin", FileAccess.READ); var parts := {}
	for i in f.get_32():
		var nm := f.get_buffer(16).get_string_from_ascii(); var n := f.get_32(); var t := f.get_32(); var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = MB._v3(f.get_buffer(n * 12).to_float32_array(), n); a[Mesh.ARRAY_NORMAL] = MB._v3(f.get_buffer(n * 12).to_float32_array(), n)
		var c := f.get_buffer(n * 16).to_float32_array(); var cols := PackedColorArray(); cols.resize(n)
		for k in n: cols[k] = Color(c[k * 4], c[k * 4 + 1], c[k * 4 + 2], c[k * 4 + 3])
		a[Mesh.ARRAY_COLOR] = cols
		for s in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			var u := f.get_buffer(n * 8).to_float32_array(); var uv := PackedVector2Array(); uv.resize(n)
			for k in n: uv[k] = Vector2(u[k * 2], u[k * 2 + 1])
			a[s] = uv
		a[Mesh.ARRAY_INDEX] = f.get_buffer(t * 12).to_int32_array(); var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); parts[nm] = m
	var r := Resource.new(); r.set_meta("parts", parts); ResourceSaver.save(r, "res://assets/city/street.res", ResourceSaver.FLAG_COMPRESS)
