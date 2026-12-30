extends Node
## How dangerous soldiers are: damage a second to someone standing still in the open.
func _ready() -> void:
	Bank.path = "user://test_threat.json"
	var map: Battle = load("res://map.tscn").instantiate()
	add_child(map)
	map.phase = -1
	for s in map.soldiers():
		s.remove_from_group("soldiers"); s.free()
	Engine.time_scale = 3.0
	for far in [10, 20, 35]:
		map.player.put(Vector3(0, 0, 48))
		for i in 3:
			var s := map.add_soldier(Vector2(i * 1.5 - 1.5, 48 - far))
			s.known = map.player.head_position()
			s.known_for = 5.0
		var lost := 0.0
		var seen := 0
		for i in 200:
			await get_tree().create_timer(0.1).timeout
			lost += 100.0 - map.health
			map.health = 100.0
			for s in map.soldiers(): seen += int(s._sees)
		print("RESULT start %d m: 3 soldiers did %.1f damage a second, in view %d%%" % [far, lost / 20.0, seen / 6])
		for s in map.soldiers():
			s.remove_from_group("soldiers"); s.free()
	get_tree().quit()
