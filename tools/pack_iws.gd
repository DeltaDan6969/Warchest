extends SceneTree
## Step 2 of 2 for the IWS rifle: turns build/iws.json into models/iws_*.res.
const MAG_AT := Vector3(0, 0.022, -0.132)
func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://build/iws.json"))
	for part in data:
		var s := Solid.new()
		for t in data[part]:
			var p := []
			var n := []
			for i in 3:
				p.append(Vector3(t[0][i][0], t[0][i][1], t[0][i][2]) - (MAG_AT if part == "mag" else Vector3.ZERO))
				n.append(Vector3(t[1][i][0], t[1][i][1], t[1][i][2]).normalized())
			var c := Color(t[2][0], t[2][1], t[2][2])
			s._tri(p, n, [c, c, c], int(t[3]))
		var mesh := ArrayMesh.new()
		for kind in 2:
			if s._used[kind]:
				s._tools[kind].index()
				s._tools[kind].commit(mesh)
				mesh.surface_set_name(mesh.get_surface_count() - 1, ["metal", "polymer"][kind])
		ResourceSaver.save(mesh, "res://models/iws_%s.res" % part, ResourceSaver.FLAG_COMPRESS)
	quit()
