class_name Doors extends Node3D
## Every door in the village. Each doorway has two leaves that swing away from whoever walks up.
## They're drawn together, and only the ones that are moving cost anything.

var people: Array = []                     # where everyone is, set by the battle
var _ways: Array[Dictionary] = []          # doorways: at, out, leaves
var _leaves: Array[Dictionary] = []        # body, hinge, side, angle
var _moving := {}                          # doorway -> the angle it's heading for
var _many := MultiMesh.new()
var _turn := 0
var _random := RandomNumberGenerator.new()

func add(at: Vector3, out: Vector3, width: float, height: float, color: Color) -> void:
	if _ways.is_empty():
		_random.seed = 8
	var way := {"at": Vector3(at.x, 0, at.z), "out": out, "angle": 0.0, "leaves": []}
	var along := Vector3(absf(out.z), 0, absf(out.x))
	for side in [-1.0, 1.0]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width / 2.0, height, 0.05)
		shape.shape = box
		shape.position = Vector3(width / 4.0, height / 2.0, 0)
		body.add_child(shape)
		add_child(body)
		way.leaves.append(_leaves.size())
		_leaves.append({"body": body, "hinge": way.at + along * side * width / 2.0, "side": side, "size": Vector3(width / 1.46, height / 2.13, 1), "color": color})
	if _random.randf() < 0.6:                # some stand open already
		way.angle = _random.randf_range(65.0, 105.0) * (1.0 if _random.randf() < 0.8 else -1.0)
	_ways.append(way)

func finish() -> void:
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.use_colors = true
	_many.mesh = _leaf()
	_many.instance_count = _leaves.size()
	for i in _leaves.size():
		_many.set_instance_color(i, _leaves[i].color)
	for way in _ways:
		_place(way)
	var node := MultiMeshInstance3D.new()
	node.multimesh = _many
	node.material_override = Village.surface()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

## A panelled door leaf 0.73 m wide, hinged at x = 0. White, so each one's own colour shows.
func _leaf() -> Mesh:
	var s := Shape.new()
	var paint := Village.paint(Color(0.80, 0.80, 0.80), Village.PAINT)
	var edge := Village.paint(Color.WHITE, Village.PAINT)
	s.box(Vector3(0.365, 1.065, 0), Vector3(0.72, 2.12, 0.028), paint)
	for x in [0.055, 0.675]:
		s.box(Vector3(x, 1.065, 0), Vector3(0.11, 2.13, 0.05), edge)
	for y in [0.10, 0.92, 1.42, 2.07]:
		s.box(Vector3(0.365, y, 0), Vector3(0.62, 0.20 if y < 1.0 else 0.12, 0.05), edge)
	for y in [0.51, 1.17, 1.745]:              # raised panels
		s.box(Vector3(0.365, y, 0), Vector3(0.36, 0.44 if y < 1.0 else 0.24 if y < 1.3 else 0.36, 0.042), edge)
	for side in [-1.0, 1.0]:
		s.box(Vector3(0.665, 1.02, side * 0.03), Vector3(0.05, 0.20, 0.012), Village.paint(Color(1, 1, 1), Village.METAL))
		s.tube(Vector3(0.62, 1.05, side * 0.065), 0.011, 0.12, Village.paint(Color(1, 1, 1), Village.METAL), 0, 6)
	return s.mesh()

func _place(way: Dictionary) -> void:
	for i in way.leaves:
		var leaf := _leaves[i]
		# Shut, the leaf points from its hinge to the middle. Opening turns it towards the inside.
		var along: Vector3 = Vector3(absf(way.out.z), 0, absf(way.out.x)) * -leaf.side
		var inward: Vector3 = -way.out
		var a := deg_to_rad(way.angle)
		var x: Vector3 = along * cos(a) + inward * sin(a)
		var place := Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), leaf.hinge)
		leaf.body.transform = place
		_many.set_instance_transform(i, Transform3D(place.basis * Basis.from_scale(leaf.size), leaf.hinge))

func _process(delta: float) -> void:
	# Look at a few doorways each frame
	for n in mini(8, _ways.size()):
		_turn = (_turn + 1) % _ways.size()
		var way := _ways[_turn]
		if absf(way.angle) > 25.0 or _moving.has(_turn):
			continue
		for person in people:
			var gap := Vector3(person.x - way.at.x, 0, person.z - way.at.z)
			if gap.length_squared() < 2.6:
				_moving[_turn] = 95.0 if gap.dot(way.out) > 0.0 else -95.0
				Sfx.play("door", way.at + Vector3.UP, -4.0)
				break
	for i in _moving.keys():
		var way := _ways[i]
		way.angle = move_toward(way.angle, _moving[i], delta * 230.0)
		_place(way)
		if way.angle == _moving[i]:
			_moving.erase(i)
