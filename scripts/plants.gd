class_name Plants
## Trees, bushes and grass, made from flat pictures of leaves on a real trunk. Each kind is one thing to draw per area.

const BOUGH := Rect2(0, 0, 0.5, 0.5)
const SPRAY := Rect2(0.5, 0, 0.5, 0.5)
const FAR := Rect2(0, 0.5, 0.5, 0.5)
const BARK := Rect2(0.505, 0.505, 0.24, 0.49)
const TUFT := Rect2(0.754, 0.504, 0.242, 0.492)

var v := PackedVector3Array()
var n := PackedVector3Array()
var t := PackedVector2Array()
var c := PackedColorArray()

## A flat picture. [normal] is one for the whole card, or worked out from [middle] so a crown shades like a ball.
func _card(at: Vector3, right: Vector3, up: Vector3, part: Rect2, middle: Vector3, tint: Color) -> void:
	var p := [at - right / 2.0, at + right / 2.0, at + right / 2.0 + up, at - right / 2.0 + up]
	var uv := [Vector2(part.position.x, part.end.y), part.end, Vector2(part.end.x, part.position.y), part.position]
	for i in [0, 2, 1, 0, 3, 2]:
		v.append(p[i])
		n.append(((p[i] - middle).normalized() + Vector3.UP * 0.5).normalized())
		t.append(uv[i])
		c.append(tint)

func _limb(from: Vector3, to: Vector3, thick: float, thin: float, sides: int) -> void:
	var way := (to - from).normalized()
	var a := way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.UP).normalized()
	var b := way.cross(a)
	for i in sides:
		var ring := []
		for k in [i, i + 1]:
			var turn: float = TAU * k / sides
			ring.append(a * cos(turn) + b * sin(turn))
		var u0 := BARK.position.x + BARK.size.x * i / sides
		var u1 := BARK.position.x + BARK.size.x * (i + 1) / sides
		var p := [from + ring[0] * thick, from + ring[1] * thick, to + ring[1] * thin, to + ring[0] * thin]
		var uv := [Vector2(u0, BARK.end.y), Vector2(u1, BARK.end.y), Vector2(u1, BARK.position.y), Vector2(u0, BARK.position.y)]
		var normals := [ring[0], ring[1], ring[1], ring[0]]
		for j in [0, 1, 2, 0, 2, 3]:
			v.append(p[j])
			n.append(normals[j])
			t.append(uv[j])
			c.append(Color(0.85, 0.80, 0.74))

func _mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = t
	arrays[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

static func _tree(random: RandomNumberGenerator) -> ArrayMesh:
	var p := Plants.new()
	var middle := Vector3(0, 3.6, 0)
	p._limb(Vector3(0, -0.3, 0), Vector3(0.05, 1.7, 0.03), 0.20, 0.14, 7)
	p._limb(Vector3(0.05, 1.7, 0.03), Vector3(-0.05, 4.3, 0), 0.14, 0.05, 6)
	for i in 8:
		var turn := i * 2.4
		var out := Vector3(cos(turn), 0, sin(turn))
		var from := Vector3(0, 1.7 + i * 0.32, 0)
		var to := from + out * (1.35 - i * 0.09) + Vector3.UP * 0.75
		p._limb(from, to, 0.06, 0.02, 4)
		for k in 3:
			var size := random.randf_range(1.7, 2.3)
			var lean := (out * 0.75 + Vector3.UP * random.randf_range(0.2, 0.9)).rotated(Vector3.UP, (k - 1) * 0.7).normalized()
			var side := lean.cross(Vector3.UP.rotated(out, random.randf_range(-1.2, 1.2))).normalized()
			p._card(from.lerp(to, 0.35 + k * 0.15), side * size, lean * size, SPRAY if k == 1 else BOUGH, middle, Color.WHITE.darkened(random.randf() * 0.25 + (0.15 if i < 3 else 0.0)))
	for k in 5:
		var out := Vector3(cos(k * 1.26), 1.6, sin(k * 1.26)).normalized()
		p._card(Vector3(0, 3.6, 0), out.cross(Vector3(sin(k * 2.0), 0.2, cos(k * 2.0))).normalized() * 2.0, out * 2.0, BOUGH, middle, Color.WHITE)
	return p._mesh()

static func _crossed(part: Rect2, wide: float, tall: float, cards: int, tint: Color) -> ArrayMesh:
	var p := Plants.new()
	for i in cards:
		var turn := PI * i / cards
		p._card(Vector3.ZERO, Vector3(cos(turn), 0, sin(turn)) * wide, Vector3.UP * tall, part, Vector3(0, -tall, 0), tint)
	return p._mesh()

static func _bush(random: RandomNumberGenerator) -> ArrayMesh:
	var p := Plants.new()
	for i in 11:
		var turn := i * 2.4
		var lean := Vector3(cos(turn), random.randf_range(0.5, 1.8), sin(turn)).normalized()
		p._card(Vector3(cos(turn), 0, sin(turn)) * 0.15 - Vector3.UP * 0.12, lean.cross(Vector3.UP.rotated(Vector3.RIGHT, 0.4)).normalized() * 1.25, lean * 1.25, SPRAY if i % 2 else BOUGH, Vector3(0, -0.2, 0), Color.WHITE.darkened(random.randf() * 0.3))
	return p._mesh()

static func _many(parent: Node3D, mesh: Mesh, places: Array[Transform3D], far := 0.0) -> void:
	if places.is_empty():
		return
	var middle := Vector3.ZERO
	for place in places:
		middle += place.origin / places.size()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, Transform3D(places[i].basis, places[i].origin - middle))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.position = middle
	node.material_override = _look()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if far > 0.0:
		node.visibility_range_end = far
	parent.add_child(node)

static var _shared: ShaderMaterial
static func _look() -> ShaderMaterial:
	if _shared == null:
		_shared = ShaderMaterial.new()
		_shared.shader = load("res://scripts/plants.gdshader")
		_shared.set_shader_parameter("leaves", load("res://textures/plants.webp"))
	return _shared

static func put(parent: Node3D, trees: Array[Transform3D], bushes: Array[Transform3D], grows: Callable) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 12
	var areas := {}
	var add := func(kind: String, size: float, place: Transform3D):
		var key := [kind, floori(place.origin.x / size), floori(place.origin.z / size)]
		if not areas.has(key):
			areas[key] = [] as Array[Transform3D]
		areas[key].append(place)
	for tree in trees:
		add.call("far" if maxf(absf(tree.origin.x), absf(tree.origin.z)) > 100.0 else "tree", 50.0, tree)
	for bush in bushes:
		add.call("bush", 50.0, bush)
	for i in 5200:
		var at := Vector2(random.randf_range(-97, 97), random.randf_range(-97, 97))
		if grows.call(at):
			add.call("grass", 25.0, Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(0.6, 1.25)), Vector3(at.x, 0, at.y)))
	var meshes := {"tree": _tree(random), "bush": _bush(random), "far": _crossed(FAR, 5.0, 6.0, 2, Color(0.85, 0.88, 0.85)), "grass": _crossed(TUFT, 0.55, 0.42, 2, Color(0.80, 0.84, 0.74))}
	for key in areas:
		_many(parent, meshes[key[0]], areas[key], 42.0 if key[0] == "grass" else 0.0)
