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
	DirAccess.copy_absolute(dir + "/strands.bin", ProjectSettings.globalize_path("res://assets/weasel/strands.bin"))
	quit()
