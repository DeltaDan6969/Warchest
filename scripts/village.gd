class_name Village extends Node3D
## The 200 m village: what it looks like, what blocks you and bullets, and the ways through it.
## It's built from sections 50 m across, so more can be added later. Roads are 8 m wide, for vehicles.

const HALF := 100
const BRICK := 0.66
const WOOD := 0.33
var grid := AStarGrid2D.new()
var spawns: Array[Vector2] = []
var _shapes := {}                    # section -> Shape
var _solids := {}                    # section -> StaticBody3D
var _blocks: Array[Rect2] = []       # things you can't walk through
var _near := {}                      # 10 m square -> which blocks touch it
var _shade := PackedVector3Array()
var _random := RandomNumberGenerator.new()
static var _paint: ShaderMaterial

func _ready() -> void:
	_random.seed = 21
	_ground()
	_houses()
	_details()
	_finish()

# --- Asking about it ---

## Moves [at] out of any wall it's within [radius] of.
func push(at: Vector2, radius: float) -> Vector2:
	for again in 3:
		var moved := false
		for i in _near.get(Vector2i((at / 10.0).floor()), []):
			var rect := _blocks[i]
			var edge := at.clamp(rect.position, rect.end)
			var gap := at - edge
			if gap == Vector2.ZERO:
				var ways := [Vector2(rect.position.x - at.x - radius, 0), Vector2(rect.end.x - at.x + radius, 0), Vector2(0, rect.position.y - at.y - radius), Vector2(0, rect.end.y - at.y + radius)]
				ways.sort_custom(func(a, b): return a.length() < b.length())
				at += ways[0]
				moved = true
			elif gap.length() < radius - 0.0001:
				at = edge + gap.normalized() * radius
				moved = true
		if not moved:
			break
	return at.clamp(Vector2(-97, -97), Vector2(97, 97))

func is_free(at: Vector2) -> bool:
	var cell := Vector2i(at.round())
	return grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)

func path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := _free_cell(from)
	var b := _free_cell(to)
	return grid.get_point_path(a, b, true)

func _free_cell(at: Vector2) -> Vector2i:
	var cell := Vector2i(at.round()).clampi(-98, 98)
	if not grid.is_point_solid(cell):
		return cell
	for ring in range(1, 8):
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var try := (cell + Vector2i(x, y)).clampi(-98, 98)
				if not grid.is_point_solid(try):
					return try
	return cell

# --- Building blocks ---

func _shape(x: float, z: float) -> Shape:
	var key := Vector2i(floori(x / 50.0), floori(z / 50.0))
	if not _shapes.has(key):
		_shapes[key] = Shape.new()
	return _shapes[key]

func look(at: Vector3, size: Vector3, color: Color, pattern := 1.0, turn := Vector3.ZERO) -> void:
	_shape(at.x, at.z).box(at, size, Color(color, pattern), turn)

func block(at: Vector3, size: Vector3, color: Color, pattern := 1.0) -> void:
	look(at, size, color, pattern)
	var key := Vector2i(floori(at.x / 50.0), floori(at.z / 50.0))
	if not _solids.has(key):
		var body := StaticBody3D.new()
		_solids[key] = body
		add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	_solids[key].add_child(shape)
	if at.y + size.y / 2.0 > 0.35 and at.y - size.y / 2.0 < 1.7:
		_blocks.append(Rect2(at.x - size.x / 2.0, at.z - size.z / 2.0, size.x, size.z))

## A wall along x or z with doors and windows: each opening is [where along it, width, bottom, top].
func _wall(centre: Vector3, length: float, along_x: bool, height: float, openings: Array, color: Color, pattern: float) -> void:
	var thick := 0.3
	var at := -length / 2.0
	openings.sort_custom(func(a, b): return a[0] < b[0])
	var piece := func(from: float, to: float, low: float, high: float, tint: Color, solid := true, extra := 0.0):
		if to - from < 0.02 or high - low < 0.02:
			return
		var mid := (from + to) / 2.0
		var where := centre + (Vector3(mid, 0, 0) if along_x else Vector3(0, 0, mid)) + Vector3.UP * (low + high) / 2.0
		var size := Vector3(to - from, high - low, thick + extra) if along_x else Vector3(thick + extra, high - low, to - from)
		if solid:
			block(where, size, tint, pattern)
		else:
			look(where, size, tint, WOOD)
	var trim := Color(0.88, 0.86, 0.80)
	for gap in openings:
		var from: float = gap[0] - gap[1] / 2.0
		var to: float = gap[0] + gap[1] / 2.0
		piece.call(at, from, 0.0, height, color)
		piece.call(from, to, 0.0, gap[2], color)
		piece.call(from, to, gap[3], height, color)
		piece.call(from - 0.12, from, gap[2], gap[3], trim, false, 0.08)
		piece.call(to, to + 0.12, gap[2], gap[3], trim, false, 0.08)
		piece.call(from - 0.12, to + 0.12, gap[3], gap[3] + 0.12, trim, false, 0.08)
		if gap[2] > 0.0:
			piece.call(from - 0.18, to + 0.18, gap[2] - 0.09, gap[2], trim, false, 0.2)
		at = to
	piece.call(at, length / 2.0, 0.0, height, color)

## A house you can walk through. [doors] says which sides have one: N, S, E, W.
func house(x: int, z: int, w: int, d: int, doors: String, height := 3.0) -> void:
	var paints := [Color(0.86, 0.80, 0.68), Color(0.80, 0.70, 0.58), Color(0.84, 0.82, 0.78), Color(0.72, 0.42, 0.33), Color(0.78, 0.74, 0.60), Color(0.66, 0.38, 0.30)]
	var color: Color = paints[_random.randi() % paints.size()]
	var pattern := BRICK if color.b < 0.4 else 1.0
	for side in ["N", "S", "E", "W"]:
		var along_x: bool = side in ["N", "S"]
		var length := float(w if along_x else d)
		var openings := []
		if doors.contains(side):
			openings.append([0.0, 1.6, 0.0, 2.2])
		elif length < 11.0:
			openings.append([0.0, 1.3, 1.0, 2.1])
		for at in [-length * 0.32, length * 0.32]:
			openings.append([at, 1.3, 1.0, 2.1])
		var centre := Vector3(x, 0, z)
		match side:
			"N": centre.z -= d / 2.0
			"S": centre.z += d / 2.0
			"E": centre.x += w / 2.0
			"W": centre.x -= w / 2.0
		_wall(centre, length + (0.3 if along_x else -0.3), along_x, height, openings, color, pattern)
	look(Vector3(x, 0.02, z), Vector3(w, 0.04, d), Color(0.50, 0.38, 0.26), WOOD)
	block(Vector3(x, height + 0.1, z), Vector3(w + 0.3, 0.2, d + 0.3), Color(0.55, 0.50, 0.44))
	_roof(Vector3(x, height + 0.2, z), w + 1.0, d + 1.0, 1.9, [Color(0.58, 0.28, 0.20), Color(0.34, 0.34, 0.38), Color(0.48, 0.30, 0.22)][_random.randi() % 3], color, pattern)
	look(Vector3(x + w * 0.28, height + 1.9, z + d * 0.15), Vector3(0.7, 1.9, 0.7), Color(0.55, 0.33, 0.26), BRICK)
	# Things to hide behind, kept clear of the doorways
	var wood := Color(0.52, 0.38, 0.24)
	block(Vector3(x - w / 2.0 + 1.0, 0.5, z - d / 2.0 + 1.0), Vector3(1.1, 1.0, 1.1), wood, WOOD)
	block(Vector3(x + w / 2.0 - 0.7, 0.9, z + d / 2.0 - 1.5), Vector3(0.6, 1.8, 1.7), wood.darkened(0.2), WOOD)
	block(Vector3(x + w / 4.0, 0.42, z - d / 4.0), Vector3(1.6, 0.84, 0.9), wood.lightened(0.1), WOOD)
	_shadow(x, z, w, d, height)

func _roof(at: Vector3, w: float, d: float, rise: float, color: Color, gable: Color, pattern: float) -> void:
	look(at + Vector3.UP * 0.02, Vector3(w, 0.1, d), Color(0.42, 0.34, 0.27), WOOD)       # the underside of the eaves
	var s := _shape(at.x, at.z)
	var tile := Color(color, WOOD)
	var ends := Color(gable, pattern)
	var a := at + Vector3(-w / 2, 0, -d / 2)
	var b := at + Vector3(w / 2, 0, -d / 2)
	var c := at + Vector3(w / 2, 0, d / 2)
	var e := at + Vector3(-w / 2, 0, d / 2)
	if w >= d:
		var l := at + Vector3(-w / 2, rise, 0)
		var r := at + Vector3(w / 2, rise, 0)
		s._quad(a, b, r, l, Vector3(0, d / 2, -rise).normalized(), tile)
		s._quad(e, c, r, l, Vector3(0, d / 2, rise).normalized(), tile)
		s._quad(a, e, l, l, Vector3.LEFT, ends)
		s._quad(b, c, r, r, Vector3.RIGHT, ends)
	else:
		var n := at + Vector3(0, rise, -d / 2)
		var f := at + Vector3(0, rise, d / 2)
		s._quad(a, e, f, n, Vector3(-rise, w / 2, 0).normalized(), tile)
		s._quad(b, c, f, n, Vector3(rise, w / 2, 0).normalized(), tile)
		s._quad(a, b, n, n, Vector3.FORWARD, ends)
		s._quad(e, c, f, f, Vector3.BACK, ends)

## A soft dark patch on the ground on the side away from the sun.
func _shadow(x: float, z: float, w: float, d: float, height: float) -> void:
	var by := Vector2(-0.48, -0.62) * height
	var a := Vector3(x - w / 2.0 + by.x, 0.035, z - d / 2.0 + by.y)
	var b := a + Vector3(w, 0, 0)
	var c := a + Vector3(w, 0, d)
	var e := a + Vector3(0, 0, d)
	_shade.append_array([a, b, c, a, c, e])

# --- The village ---

func _ground() -> void:
	var grass := Color(0.42, 0.50, 0.26)
	for i in range(-25, 25):
		for k in range(-25, 25):
			var x := i * 4.0 + 2.0
			var z := k * 4.0 + 2.0
			var color := grass.lerp(Color(0.50, 0.52, 0.30), _random.randf() * 0.5)
			var pattern := 1.0
			if absf(x) < 20.0 and absf(z) < 20.0:
				color = Color(0.62, 0.58, 0.52).darkened(_random.randf() * 0.06)
				pattern = BRICK
			elif absf(x) < 4.0 or absf(z) < 4.0:
				color = Color(0.46, 0.42, 0.37).darkened(_random.randf() * 0.08)
			elif x > 28.0 and z < -28.0 and x < 84.0:
				color = Color(0.74, 0.64, 0.34).darkened((k % 2) * 0.08)
			elif x < -40.0 and z > 32.0 and z < 84.0:
				color = Color(0.45, 0.34, 0.24).darkened((k % 2) * 0.12)
			var s := _shape(x, z)
			s._quad(Vector3(x - 2, 0, z - 2), Vector3(x + 2, 0, z - 2), Vector3(x + 2, 0, z + 2), Vector3(x - 2, 0, z + 2), Vector3.UP, Color(color, pattern))
	# Hills all round, so the world doesn't just stop
	var rise := func(x: float, z: float) -> float:
		var out := maxf(absf(x), absf(z)) - 100.0
		return 0.0 if out <= 0.0 else out * 0.28 + sin(x * 0.09) * 2.5 * minf(out / 20.0, 1.0) + cos(z * 0.07) * 2.5 * minf(out / 20.0, 1.0)
	for i in range(-9, 9):
		for k in range(-9, 9):
			var x := i * 20.0
			var z := k * 20.0
			if x >= -100 and x < 100 and z >= -100 and z < 100:
				continue
			var a := Vector3(x, rise.call(x, z), z)
			var b := Vector3(x + 20, rise.call(x + 20, z), z)
			var c := Vector3(x + 20, rise.call(x + 20, z + 20), z + 20)
			var e := Vector3(x, rise.call(x, z + 20), z + 20)
			var normal := (e - a).cross(b - a).normalized()
			_shape(clampf(x, -99, 99), clampf(z, -99, 99))._quad(a, b, c, e, normal, Color(grass.darkened(0.12 + _random.randf() * 0.1), 1.0))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 400)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	add_child(body)

func _houses() -> void:
	# Round the square
	house(-26, -12, 12, 10, "EW")
	house(-26, 12, 12, 10, "EWS")
	house(26, -12, 12, 10, "EW")
	house(26, 12, 12, 10, "EWS")
	house(-12, -27, 10, 12, "NS")
	house(12, -27, 10, 12, "NSE")
	house(-12, 27, 10, 12, "NS")
	house(12, 27, 10, 12, "NSW")
	# North road
	house(-12, -48, 10, 12, "EW")
	house(12, -46, 10, 10, "EW")
	house(-12, -70, 10, 12, "EN")
	house(12, -68, 10, 14, "WE")
	# South road
	house(-12, 46, 10, 10, "EW")
	house(12, 46, 10, 10, "EW")
	# East road
	house(48, -12, 12, 10, "NS")
	house(46, 12, 10, 10, "NS")
	house(70, -12, 12, 10, "NS")
	house(68, 12, 14, 10, "NS")
	# West road
	house(-48, -12, 10, 10, "NS")
	house(-48, 12, 12, 10, "NS")
	house(-70, -12, 14, 10, "NS")
	house(-68, 12, 10, 10, "NS")
	# Barns in the fields
	house(58, -56, 16, 20, "NSEW", 4.4)
	house(-60, 58, 20, 16, "NSEW", 4.4)
	house(54, 56, 14, 12, "NSW")
	house(-54, -54, 14, 12, "NSE")

func _details() -> void:
	var stone := Color(0.60, 0.58, 0.54)
	# Fountain in the middle of the square
	for side in [[0, -2.0, 4.4, 0.4], [0, 2.0, 4.4, 0.4], [-2.0, 0, 0.4, 3.6], [2.0, 0, 0.4, 3.6]]:
		block(Vector3(side[0], 0.45, side[1]), Vector3(side[2], 0.9, side[3]), stone, BRICK)
	look(Vector3(0, 0.6, 0), Vector3(3.6, 0.05, 3.6), Color(0.35, 0.55, 0.62))
	block(Vector3(0, 1.1, 0), Vector3(0.8, 2.2, 0.8), stone, BRICK)
	look(Vector3(0, 2.3, 0), Vector3(1.4, 0.2, 1.4), stone.lightened(0.1))
	# Bell tower: you can find the square from anywhere
	block(Vector3(-28, 7, -28), Vector3(7, 14, 7), Color(0.76, 0.70, 0.60), BRICK)
	for x in [-31, -25]:
		for z in [-31, -25]:
			look(Vector3(x, 15.5, z), Vector3(1, 3, 1), Color(0.76, 0.70, 0.60), BRICK)
	look(Vector3(-28, 15.6, -28), Vector3(1.6, 1.6, 1.6), Color(0.72, 0.55, 0.25))
	_roof(Vector3(-28, 17, -28), 8, 8, 3.4, Color(0.34, 0.34, 0.38), Color(0.76, 0.70, 0.60), BRICK)
	_shadow(-28, -28, 7, 7, 8)
	# Market stalls and sandbags for cover in the square
	for stall in [[-10, -10, Color(0.75, 0.25, 0.2)], [10, 10, Color(0.25, 0.42, 0.65)], [11, -9, Color(0.85, 0.65, 0.25)]]:
		block(Vector3(stall[0], 0.5, stall[1]), Vector3(3, 1.0, 1.2), Color(0.52, 0.38, 0.24), WOOD)
		look(Vector3(stall[0], 2.4, stall[1]), Vector3(3.6, 0.1, 2.4), stall[2], WOOD, Vector3(8, 0, 0))
		for x in [-1.6, 1.6]:
			look(Vector3(stall[0] + x, 1.2, stall[1] + 0.9), Vector3(0.1, 2.4, 0.1), Color(0.4, 0.3, 0.2))
	for bags in [[-6, 13, 4, 0.8], [6, -13, 4, 0.8], [-14, 4, 0.8, 4], [14, -3, 0.8, 4], [-3, 34, 3, 0.8], [2, -36, 3, 0.8], [36, 2, 0.8, 3], [-36, -2, 0.8, 3], [0, 50, 3, 0.8], [58, -1, 0.8, 3], [-58, 2, 0.8, 3], [-2, -58, 3, 0.8]]:
		var wide := Vector3(bags[2], 0.36, bags[3])
		for i in 3:
			look(Vector3(bags[0], 0.18 + i * 0.36, bags[1]), wide - Vector3(i * 0.16, 0, i * 0.16), Color(0.66, 0.58, 0.42).darkened(i * 0.05), WOOD)
		block(Vector3(bags[0], 0.52, bags[1]), Vector3(bags[2] - 0.3, 1.04, bags[3] - 0.3), Color(0.62, 0.54, 0.40))
	# Old cars and hay bales
	for car in [[2, 22, false, Color(0.45, 0.22, 0.18)], [22, -2, true, Color(0.25, 0.35, 0.45)], [-2, -44, false, Color(0.55, 0.55, 0.50)], [-46, 2, true, Color(0.30, 0.38, 0.28)], [80, 2, true, Color(0.60, 0.50, 0.25)]]:
		_car(car[0], car[1], car[2], car[3])
	for bale in [[36, -44], [40, -70], [74, -40], [76, -72], [46, -80], [34, -60], [-82, 44], [-78, 74], [-44, 80], [-40, 44], [-84, 60], [70, 74], [38, 70], [-74, -64], [-36, -72]]:
		block(Vector3(bale[0], 0.65, bale[1]), Vector3(1.9, 1.3, 1.4), Color(0.80, 0.68, 0.36), WOOD)
	# Stone walls between fields, with gaps to walk through
	for wall in [[30, -34, 20, true], [88, -34, 14, true], [32, -52, 24, false], [32, -84, 16, false], [-34, 36, 14, true], [-80, 36, 20, true], [-36, 60, 24, false], [36, 34, 18, true], [74, 36, 24, true], [32, 64, 22, false], [-34, -36, 12, true], [-78, -36, 24, true], [-34, -62, 20, false], [84, 58, 18, false], [-86, -66, 18, false]]:
		var size := Vector3(wall[2], 1.15, 0.5) if wall[3] else Vector3(0.5, 1.15, wall[2])
		block(Vector3(wall[0], 0.575, wall[1]), size, stone, BRICK)
	for side in [-1, 1]:
		block(Vector3(0, 0.7, side * 99), Vector3(199, 1.4, 0.6), stone, BRICK)
		block(Vector3(side * 99, 0.7, 0), Vector3(0.6, 1.4, 199), stone, BRICK)
	_base()
	# Trees, away from roads and buildings
	var placed := 0
	while placed < 62:
		var at := Vector2(_random.randi_range(-94, 94), _random.randi_range(-94, 94))
		if absf(at.x) < 7 or absf(at.y) < 7 or at.length() < 34 or (absf(at.x) < 14 and at.y > 50):
			continue
		var clear := true
		for rect in _blocks:
			if rect.grow(2.6).has_point(at):
				clear = false
				break
		if clear:
			_tree(at)
			placed += 1
	for at in [[0, -94], [-6, -90], [6, -92], [94, 0], [92, 7], [92, -7], [-94, 0], [-92, 7], [-92, -7], [88, -88], [-88, -86], [88, 84], [-90, 86], [40, -92], [-42, -92]]:
		spawns.append(Vector2(at[0], at[1]))

func _car(x: float, z: float, along_x: bool, color: Color) -> void:
	var turned := func(size: Vector3) -> Vector3: return Vector3(size.z, size.y, size.x) if along_x else size
	var move := func(at: Vector3) -> Vector3: return Vector3(x, 0, z) + (Vector3(at.z, at.y, at.x) if along_x else at)
	block(move.call(Vector3(0, 0.68, 0)), turned.call(Vector3(1.8, 0.65, 4.2)), color)
	block(move.call(Vector3(0, 1.22, 0.2)), turned.call(Vector3(1.6, 0.5, 2.1)), Color(0.16, 0.19, 0.22))
	look(move.call(Vector3(0, 1.5, 0.2)), turned.call(Vector3(1.62, 0.08, 2.0)), color)
	for side in [-0.85, 0.85]:
		for end in [-1.35, 1.35]:
			look(move.call(Vector3(side, 0.34, end)), turned.call(Vector3(0.25, 0.68, 0.68)), Color(0.10, 0.10, 0.10))
	for side in [-0.6, 0.6]:
		look(move.call(Vector3(side, 0.75, -2.11)), turned.call(Vector3(0.35, 0.18, 0.04)), Color(0.9, 0.88, 0.75))
	_shadow(x, z, 4.2 if along_x else 1.8, 1.8 if along_x else 4.2, 1.2)

func _tree(at: Vector2) -> void:
	var tall := _random.randf_range(0.85, 1.35)
	var green := Color(0.26, 0.38, 0.16).lerp(Color(0.40, 0.44, 0.18), _random.randf())
	block(Vector3(at.x, 1.3 * tall, at.y), Vector3(0.4, 2.6 * tall, 0.4), Color(0.36, 0.27, 0.19), WOOD)
	for i in 3:
		var wide := (3.0 - i * 0.75) * tall
		look(Vector3(at.x, (2.7 + i * 0.95) * tall, at.y), Vector3(wide, 1.3 * tall, wide), green.lightened(i * 0.07), 1.0, Vector3(_random.randf_range(-7, 7), _random.randf_range(0, 90), _random.randf_range(-7, 7)))
	_shadow(at.x, at.y, 2.6 * tall, 2.6 * tall, 2.2)

## Your base: a shed at the end of the south road, open towards the square.
func _base() -> void:
	var tin := Color(0.40, 0.46, 0.44)
	block(Vector3(0, 1.6, 74), Vector3(15, 3.2, 0.3), tin, WOOD)
	for side in [-1, 1]:
		block(Vector3(side * 7.35, 1.6, 68), Vector3(0.3, 3.2, 12), tin, WOOD)
		block(Vector3(side * 5, 0.5, 58), Vector3(4, 1.0, 0.7), Color(0.62, 0.54, 0.40), WOOD)
		block(Vector3(side * 7.35, 1.6, 62.2), Vector3(0.3, 3.2, 0.4), tin, WOOD)
	block(Vector3(0, 3.3, 67.8), Vector3(16, 0.2, 13), tin.darkened(0.2), WOOD)
	look(Vector3(0, 0.02, 67.8), Vector3(14.6, 0.04, 12.4), Color(0.52, 0.50, 0.47))
	block(Vector3(-3.2, 0.49, 65.0), Vector3(2.6, 0.98, 0.6), Color(0.52, 0.38, 0.24), WOOD)
	_shadow(0, 68, 15, 12.5, 3.2)

func _finish() -> void:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = load("res://scripts/village.gdshader")
		_paint.set_shader_parameter("detail", load("res://textures/village.png"))
	for key in _shapes:
		var node: MeshInstance3D = _shapes[key].node("Section")
		node.material_override = _paint
		add_child(node)
	_shapes.clear()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _shade
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color = Color(0.05, 0.07, 0.12, 0.34)
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, dark)
	var shade := MeshInstance3D.new()
	shade.mesh = mesh
	add_child(shade)
	# Where soldiers can walk: a map of 1 m squares
	grid.region = Rect2i(-98, -98, 197, 197)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for i in _blocks.size():
		var rect := _blocks[i].grow(0.36)
		var from := Vector2i(rect.position.ceil()).clampi(-98, 98)
		var to := Vector2i(rect.end.floor()).clampi(-98, 98)
		if from.x <= to.x and from.y <= to.y:
			grid.fill_solid_region(Rect2i(from, to - from + Vector2i.ONE))
		var reach := _blocks[i].grow(0.6)
		for bx in range(floori(reach.position.x / 10.0), floori(reach.end.x / 10.0) + 1):
			for bz in range(floori(reach.position.y / 10.0), floori(reach.end.y / 10.0) + 1):
				_near.get_or_add(Vector2i(bx, bz), []).append(i)
