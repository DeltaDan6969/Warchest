extends Node3D
## Pictures of the guns up close, saved in build/pictures.
func _ready() -> void:
	var env := Environment.new()
	Place.light(self, env, Color(0.55, 0.6, 0.66))
	DirAccess.make_dir_recursive_absolute("res://build/pictures")
	var camera := Camera3D.new()
	camera.near = 0.02
	camera.fov = 40
	add_child(camera)
	for shot in [["pistol", 1.0, 0.33], ["pistol", -1.0, 0.33], ["rifle", 1.0, 0.75], ["rifle", -1.0, 0.75], ["iws", 1.0, 0.95], ["iws", -1.0, 0.95]]:
		var gun := Weapon.create(shot[0], Transform3D.IDENTITY)
		add_child(gun)
		if shot[1] < 0.0 and shot[0] != "pistol":
			for id in Catalog.PARTS:
				var part := Part.create(id, Transform3D.IDENTITY)
				add_child(part)
				gun.fit(part, true)
		var middle := Vector3(0, 0.02, -0.04) if shot[0] == "pistol" else Vector3(0, 0.03, -0.13)
		camera.look_at_from_position(middle + Vector3(shot[1] * 0.9, 0.28, -0.35 if shot[1] > 0 else 0.35).normalized() * shot[2], middle)
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/pictures/look_%s_%s.png" % [shot[0], "right" if shot[1] > 0 else "left"])
		gun.free()
	print("triangles: ", Models._gun_cache.keys().map(func(k): return "%s %d" % [k, Models._gun_cache[k].get_faces().size() / 3]))
	get_tree().quit()
