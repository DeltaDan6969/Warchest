extends Node
## Presses the real buttons to go range -> village -> range, twice.
var failed := 0
func _ready() -> void:
	Bank.path = "user://test_travel.json"
	if get_tree().current_scene == self:          # step aside so the scene can change under us
		var copy: Node = get_script().new()
		get_tree().root.add_child.call_deferred(copy)
		return
	get_tree().change_scene_to_file("res://main.tscn")
	for trip in 4:
		await get_tree().create_timer(1.0).timeout
		var place = get_tree().current_scene
		var want := "res://main.tscn" if trip % 2 == 0 else "res://map.tscn"
		var ok: bool = place != null and place.scene_file_path == want and place.guns.pistol.is_inside_tree()
		failed += 0 if ok else 1
		print("RESULT ", "ok " if ok else "FAIL ", want)
		if not ok: break
		var button: Dictionary = place._buttons[1 if trip % 2 == 0 else 0]
		place.player.right.manual = true
		place.player.right.place(Transform3D(Basis.IDENTITY, button.at))
		await get_tree().process_frame
		var off: Vector3 = button.at + Vector3.UP * 0.03 - place.player.right.palm_position()
		place.player.right.place(Transform3D(Basis.IDENTITY, button.at + off))
	get_tree().quit(failed)
