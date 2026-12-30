class_name Village extends Node3D
## The 200 m village: what it looks like, what blocks you and bullets, and the ways through it.
## It's built from sections 50 m across, so more can be added later. Roads are 8 m wide, for vehicles.

const HALF := 100
## Which picture a surface uses: its place in textures/village_surfaces.webp
enum { PLASTER, BRICK, TILES, PLANKS, PAINT, ROAD, GRASS, COBBLES, STONE, SOIL, METAL, SACK, STRAW, FLOOR, INSIDE, CONCRETE }
const TRIM := Color(0.86, 0.84, 0.78)
var doors := Doors.new()
var glass := Glass.new()
var grid := AStarGrid2D.new()
var spawns: Array[Vector2] = []
var _shapes := {}                    # section -> Shape
var _solids := {}                    # section -> StaticBody3D
var _indoors: Shape                      # set while furnishing: each house's insides are only drawn close up
var _inside: Array[Rect2] = []       # house floors, so nothing grows there
var _blocks: Array[Rect2] = []       # things you can't walk through
var _near := {}                      # 10 m square -> which blocks touch it
var _shade := PackedVector3Array()
var _random := RandomNumberGenerator.new()
static var _paint: ShaderMaterial

func _ready() -> void:
	_random.seed = 21
	_ground()
	add_child(doors)
	add_child(glass)
	_houses()
	_streets()
	_details()
	_plants()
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

func _key(x: float, z: float) -> Vector2i:
	return Vector2i(floori(clampf(x, -99, 99) / 50.0), floori(clampf(z, -99, 99) / 50.0))

func _shape(x: float, z: float) -> Shape:
	if _indoors != null:
		return _indoors
	var key := _key(x, z)
	if not _shapes.has(key):
		_shapes[key] = Shape.new()
	return _shapes[key]

static func paint(color: Color, layer: int) -> Color:
	return Color(color, layer / 15.0)

func look(at: Vector3, size: Vector3, color: Color, layer := PLASTER, turn := Vector3.ZERO) -> void:
	_shape(at.x, at.z).box(at, size, paint(color, layer), turn)

func tube(at: Vector3, radius: float, length: float, color: Color, layer := PLASTER, axis := 1, sides := 10) -> void:
	_shape(at.x, at.z).tube(at, radius, length, paint(color, layer), axis, sides)

func block(at: Vector3, size: Vector3, color: Color, layer := PLASTER) -> void:
	look(at, size, color, layer)
	solid(at, size)

func solid(at: Vector3, size: Vector3) -> void:
	var key := _key(at.x, at.z)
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

## One side of a house, with its doors and windows. [out] is the way it faces.
## Openings are [where along it, width, bottom, top]. One that starts at the floor is a doorway.
func _wall(centre: Vector3, length: float, out: Vector3, height: float, openings: Array, look_of: Dictionary) -> void:
	var along := Vector3(absf(out.z), 0, absf(out.x))
	var thick := 0.3
	openings.sort_custom(func(a, b): return a[0] < b[0])
	# A piece from [from] to [to] along the wall, [low] to [high] up it, standing [off] out from its middle.
	var piece := func(from: float, to: float, low: float, high: float, off: float, deep: float, color: Color, layer: int, hard := false):
		if to - from < 0.02 or high - low < 0.02:
			return
		var where := centre + along * (from + to) / 2.0 + Vector3.UP * (low + high) / 2.0 + out * off
		var size := along * (to - from) + Vector3.UP * (high - low) + out.abs() * deep
		look(where, size, color, layer)
		if hard:
			solid(where, size)
	var face := thick / 2.0
	var build := func(from: float, to: float, low: float, high: float):
		piece.call(from, to, low, high, 0.0, thick, look_of.color, look_of.layer, true)
		piece.call(maxf(from, -length / 2.0 + 0.02), minf(to, length / 2.0 - 0.02), low, high, -face - 0.008, 0.016, look_of.inside, INSIDE)
		if low < 0.1:                                   # stone foot of the wall
			var turn := 0.04 if out.z != 0.0 else 0.0            # so the stone meets at the corners
			piece.call(from - (turn if from <= -length / 2.0 else 0.0), to + (turn if to >= length / 2.0 else 0.0), 0.0, minf(0.42, high), face + 0.02, 0.04, Color(0.56, 0.54, 0.50), STONE)
			piece.call(maxf(from, -length / 2.0 + 0.02), minf(to, length / 2.0 - 0.02), 0.04, minf(0.16, high), -face - 0.024, 0.02, look_of.wood, PAINT)
	var at := -length / 2.0
	for gap in openings:
		var from: float = gap[0] - gap[1] / 2.0
		var to: float = gap[0] + gap[1] / 2.0
		var low: float = gap[2]
		var high: float = gap[3]
		build.call(at, from, 0.0, height)
		build.call(from, to, 0.0, low)
		build.call(from, to, high, height)
		at = to
		var frame := 0.07
		# The frame, set into the wall and standing proud of it
		for deep in [[0.0, thick + 0.02, 0.0], [face + 0.02, 0.05, 0.09]]:
			piece.call(from - deep[2], from + frame, low, high, deep[0], deep[1], look_of.trim, PAINT)
			piece.call(to - frame, to + deep[2], low, high, deep[0], deep[1], look_of.trim, PAINT)
			piece.call(from - deep[2], to + deep[2], high - frame, high + deep[2], deep[0], deep[1], look_of.trim, PAINT)
		piece.call(from - 0.14, to + 0.14, high + 0.09, high + 0.15, face + 0.05, 0.12, look_of.trim, PAINT)
		if low <= 0.0:
			piece.call(from - 0.15, to + 0.15, 0.0, 0.05, face + 0.22, 0.5, Color(0.58, 0.56, 0.53), CONCRETE)       # step
			doors.add(centre + along * gap[0], out, gap[1] - frame * 2.0, high - frame, look_of.door)
			if look_of.porch:
				piece.call(from - 0.35, to + 0.35, high + 0.30, high + 0.36, face + 0.42, 0.95, look_of.wood, PLANKS)
				for side in [from - 0.25, to + 0.25]:
					piece.call(side - 0.03, side + 0.03, high - 0.15, high + 0.30, face + 0.06, 0.06, look_of.wood, PAINT)
					piece.call(side - 0.03, side + 0.03, high + 0.22, high + 0.30, face + 0.38, 0.70, look_of.wood, PAINT)
			continue
		piece.call(from - 0.16, to + 0.16, low - 0.07, low, face + 0.07, 0.20, Color(0.66, 0.64, 0.60), CONCRETE)      # sill
		piece.call(from, to, low, low + frame, 0.0, thick + 0.02, look_of.trim, PAINT)
		piece.call(gap[0] - 0.025, gap[0] + 0.025, low, high, 0.02, 0.05, look_of.trim, PAINT)
		piece.call(from, to, lerpf(low, high, 0.62), lerpf(low, high, 0.62) + 0.04, 0.02, 0.05, look_of.trim, PAINT)
		glass.add(centre + along * gap[0] + Vector3.UP * (low + high) / 2.0 + out * 0.02, out, Vector2(gap[1] - 0.1, high - low - 0.1))
		if look_of.shutters:
			var wide: float = gap[1] / 2.0
			for side in [[from - 0.11 - wide, from - 0.11], [to + 0.11, to + 0.11 + wide]]:
				piece.call(side[0], side[1], low - 0.02, high + 0.02, face + 0.025, 0.04, look_of.door, PLANKS)
				for y in [low + 0.14, high - 0.24]:         # battens
					piece.call(side[0] + 0.02, side[1] - 0.02, y, y + 0.10, face + 0.055, 0.025, look_of.door, PAINT)
	build.call(at, length / 2.0, 0.0, height)

## A house you can walk through. [ways_in] says which sides have a door: N, S, E, W.
func house(x: int, z: int, w: int, d: int, ways_in: String, height := 3.0) -> void:
	var barn := height > 4.0
	_inside.append(Rect2(x - w / 2.0, z - d / 2.0, w, d))
	var walls := [[Color(0.84, 0.76, 0.62), PLASTER], [Color(0.80, 0.68, 0.54), PLASTER], [Color(0.84, 0.82, 0.77), PLASTER], [Color(0.58, 0.41, 0.34), BRICK], [Color(0.74, 0.70, 0.58), PLASTER], [Color(0.53, 0.40, 0.33), BRICK], [Color(0.60, 0.57, 0.51), STONE]]
	var doors_in := [Color(0.20, 0.32, 0.30), Color(0.42, 0.14, 0.11), Color(0.17, 0.25, 0.36), Color(0.36, 0.24, 0.15), Color(0.26, 0.34, 0.20)]
	var wall: Array = [Color(0.40, 0.27, 0.19), PLANKS] if barn else walls[_random.randi() % walls.size()]
	var wood := Color(0.34, 0.24, 0.16)
	var look_of := {"color": wall[0], "layer": wall[1], "trim": wood.lightened(0.1) if barn else TRIM.darkened(_random.randf() * 0.12), "wood": wood,
		"door": Color(0.33, 0.20, 0.14) if barn else doors_in[_random.randi() % doors_in.size()], "shutters": not barn and _random.randf() < 0.7,
		"porch": not barn and _random.randf() < 0.65,
		"inside": wood.lightened(0.05) if barn else [Color(0.62, 0.58, 0.48), Color(0.50, 0.55, 0.50), Color(0.58, 0.50, 0.42), Color(0.60, 0.60, 0.57)][_random.randi() % 4]}
	var sides := {"N": Vector3.FORWARD, "S": Vector3.BACK, "E": Vector3.RIGHT, "W": Vector3.LEFT}
	for side in sides:
		var out: Vector3 = sides[side]
		var length := float(w if out.z else d)
		var openings := []
		if ways_in.contains(side):
			openings.append([0.0, 1.6, 0.0, 2.2])
		elif length < 11.0:
			openings.append([0.0, 1.2, 0.95, 2.15])
		for at in [-length * 0.33, length * 0.33]:
			openings.append([at, 1.1, 0.95, 2.15])
		_wall(Vector3(x, 0, z) + out * (d if out.z else w) / 2.0, length + (0.3 if out.z else -0.3), out, height, openings, look_of)
	look(Vector3(x, 0.02, z), Vector3(w, 0.04, d), Color(0.50, 0.38, 0.27), FLOOR)
	look(Vector3(x, height + 0.01, z), Vector3(w - 0.3, 0.03, d - 0.3), Color(0.52, 0.49, 0.43), PLANKS if barn else INSIDE)
	solid(Vector3(x, height + 0.1, z), Vector3(w + 0.3, 0.2, d + 0.3))
	_indoors = Shape.new()
	for i in range(1, int(maxf(w, d) / 2.0)):                    # ceiling beams
		if w >= d:
			look(Vector3(x - w / 2.0 + i * 2.0, height - 0.09, z), Vector3(0.14, 0.18, d - 0.3), wood, PLANKS)
		else:
			look(Vector3(x, height - 0.09, z - d / 2.0 + i * 2.0), Vector3(w - 0.3, 0.18, 0.14), wood, PLANKS)
	if not barn:
		_furnish(x, z, w, d, wood)
	var insides := _indoors.node("Insides")
	_indoors = null
	insides.material_override = surface()
	insides.visibility_range_end = 38.0
	add_child(insides)
	var tiles: Color = [Color(0.55, 0.36, 0.28), Color(0.37, 0.38, 0.41), Color(0.48, 0.36, 0.29)][_random.randi() % 3]
	_roof(Vector3(x, height, z), w, d, 2.1 if not barn else 3.0, tiles, wall[0], wall[1])
	if not barn:
		var stack := Vector3(x + w * 0.28, height + 1.4, z + d * 0.12)
		look(stack, Vector3(0.75, 2.6, 0.6), Color(0.52, 0.33, 0.26), BRICK)
		look(stack + Vector3.UP * 1.33, Vector3(0.88, 0.10, 0.73), Color(0.58, 0.56, 0.52), CONCRETE)
		for side in [-0.17, 0.17]:
			tube(stack + Vector3(side, 1.52, 0), 0.10, 0.30, Color(0.55, 0.30, 0.20), CONCRETE, 1, 10)
	else:
		for spot in [[-1, -1], [1, 1]]:
			var bale := Vector3(x + spot[0] * (w / 2.0 - 1.6), 0.6, z + spot[1] * (d / 2.0 - 1.8))
			block(bale, Vector3(2.2, 1.2, 1.4), Color(0.68, 0.60, 0.40), STRAW)
			look(bale + Vector3(0.1, 1.0, 0), Vector3(1.4, 0.8, 1.2), Color(0.70, 0.62, 0.42), STRAW, Vector3(0, 12, 0))
		_crate(Vector3(x + w / 4.0, 0, z - d / 4.0), 1.0)
	_shadow(x, z, w + 1.0, d + 1.0, height + 0.8)

## A table and chairs, a wardrobe, a bed or shelves: kept clear of the doorways.
func _furnish(x: float, z: float, w: float, d: float, wood: Color) -> void:
	var a := Vector3(x + w / 2.0 - 0.52, 0, z + d / 2.0 - 1.35)                     # wardrobe
	block(a + Vector3.UP * 0.98, Vector3(0.62, 1.88, 1.5), wood.lightened(0.04), PAINT)
	look(a + Vector3.UP * 1.95, Vector3(0.72, 0.08, 1.6), wood, PAINT)
	for side in [-0.37, 0.37]:
		look(a + Vector3(-0.32, 1.0, side), Vector3(0.03, 1.66, 0.66), wood.lightened(0.10), PAINT)
		look(a + Vector3(-0.345, 1.0, side * 0.2), Vector3(0.03, 0.12, 0.02), Color(0.7, 0.6, 0.35), METAL)
	var b := Vector3(x + w / 4.0, 0, z - d / 4.0)                                   # table and chairs
	look(b + Vector3.UP * 0.76, Vector3(1.6, 0.06, 0.9), wood.lightened(0.14), PLANKS)
	solid(b + Vector3.UP * 0.4, Vector3(1.6, 0.8, 0.9))
	for sx: float in [-0.7, 0.7]:
		for sz in [-0.36, 0.36]:
			look(b + Vector3(sx, 0.37, sz), Vector3(0.08, 0.74, 0.08), wood, PAINT)
	for side in [-1.0, 1.0]:
		var c := b + Vector3(side * 0.25, 0, side * 0.75)
		look(c + Vector3.UP * 0.45, Vector3(0.42, 0.04, 0.42), wood.lightened(0.05), PAINT)
		look(c + Vector3(0, 0.72, side * 0.20), Vector3(0.42, 0.50, 0.04), wood.lightened(0.05), PAINT)
		for sx in [-0.18, 0.18]:
			for sz in [-0.18, 0.18]:
				look(c + Vector3(sx, 0.22, sz), Vector3(0.04, 0.44, 0.04), wood, PAINT)
	var e := Vector3(x - w / 2.0 + 0.75, 0, z - d / 2.0 + 1.35)                     # bed
	block(e + Vector3.UP * 0.26, Vector3(1.0, 0.36, 2.0), wood, PAINT)
	look(e + Vector3.UP * 0.52, Vector3(0.96, 0.20, 1.94), [Color(0.45, 0.20, 0.18), Color(0.25, 0.33, 0.42), Color(0.40, 0.42, 0.30)][_random.randi() % 3], SACK)
	look(e + Vector3(0, 0.66, -0.72), Vector3(0.66, 0.12, 0.38), Color(0.85, 0.83, 0.78), SACK)
	look(e + Vector3(0, 0.55, -1.03), Vector3(1.04, 1.0, 0.06), wood, PAINT)

func _crate(at: Vector3, size: float) -> void:
	var wood := Color(0.48, 0.36, 0.23)
	block(at + Vector3.UP * size / 2.0, Vector3(size, size, size) * 0.96, wood, PLANKS)
	for side in [-1.0, 1.0]:
		for up in [0.05, 0.95]:
			look(at + Vector3(side * size * 0.48, up * size, 0), Vector3(0.05, 0.10, 1.0) * Vector3(1, size, size), wood.lightened(0.08), PAINT)
			look(at + Vector3(0, up * size, side * size * 0.48), Vector3(1.0, 0.10, 0.05) * Vector3(size, size, 1), wood.lightened(0.08), PAINT)

func _roof(at: Vector3, w: float, d: float, rise: float, color: Color, gable: Color, layer: int) -> void:
	# Worked out with the ridge along x, then turned if the house runs the other way
	var turned := w < d
	var long := (d if turned else w) / 2.0
	var half := (w if turned else d) / 2.0
	var place := func(p: Vector3) -> Vector3: return at + (Vector3(p.z, p.y, p.x) if turned else p)
	var s := _shape(at.x, at.z)
	var over := 0.45                                       # how far the eaves hang out
	var slope := rise / half
	var tile := paint(color, TILES)
	var wood := paint(TRIM.darkened(0.25), PAINT)
	for side in [-1.0, 1.0]:
		var top_n: Vector3 = Vector3(0, half, side * rise).normalized()
		if turned: top_n = Vector3(top_n.z, top_n.y, 0)
		var low := -slope * over
		var edge := half + over
		var a := Vector3(-long - over, low + 0.16, side * edge)
		var b := Vector3(long + over, low + 0.16, side * edge)
		var c := Vector3(long + over, rise + 0.16, 0)
		var e := Vector3(-long - over, rise + 0.16, 0)
		var down := Vector3(0, -0.12, 0)
		s._quad(place.call(a), place.call(b), place.call(c), place.call(e), top_n, tile)
		s._quad(place.call(a + down), place.call(b + down), place.call(c + down), place.call(e + down), -top_n, paint(Color(0.38, 0.29, 0.21), PLANKS))
		var front: Vector3 = Vector3(0, 0, side)
		if turned: front = Vector3(side, 0, 0)
		s._quad(place.call(a), place.call(b), place.call(b + down), place.call(a + down), front, wood)
		# Gutter and a pipe down the corner
		var gutter: Vector3 = place.call(Vector3(0, low + 0.07, side * (edge + 0.05)))
		var metal := Color(0.36, 0.37, 0.38)
		tube(gutter, 0.06, (long + over) * 2.0, metal, METAL, 2 if turned else 0, 6)
		var pipe: Vector3 = place.call(Vector3(side * (long - 0.05), 0, side * (half + 0.21)))
		tube(Vector3(pipe.x, (at.y + low) / 2.0 + 0.03, pipe.z), 0.04, at.y + low, metal, METAL, 1, 6)
		# The triangle of wall under the roof, and the board along its edge
		for end in [-1.0, 1.0]:
			var out: Vector3 = Vector3(end, 0, 0)
			if turned: out = Vector3(0, 0, end)
			var g := Vector3(end * (long + 0.15), 0.0, 0)
			s._quad(place.call(g + Vector3(0, 0, side * (half + 0.15))), place.call(g), place.call(g + Vector3(0, rise + 0.1, 0)), place.call(g + Vector3(0, rise + 0.1, 0)), out, paint(gable, layer))
			var f := Vector3(end * (long + over), 0, 0)
			s._quad(place.call(f + Vector3(0, low + 0.18, side * edge)), place.call(f + Vector3(0, rise + 0.18, 0)), place.call(f + Vector3(0, rise - 0.02, 0)), place.call(f + Vector3(0, low - 0.02, side * edge)), out, wood)
	var ridge := Vector3((long + over) * 2.0, 0.09, 0.26)
	look(place.call(Vector3(0, rise + 0.17, 0)), Vector3(ridge.z, ridge.y, ridge.x) if turned else ridge, color.darkened(0.12), CONCRETE)

## A soft dark patch on the ground: the shape of a building's shadow.
func _shadow(x: float, z: float, w: float, d: float, height: float) -> void:
	var by := Vector2(-0.48, -0.62) * height
	var points := PackedVector2Array()
	for corner in [Vector2(-w, -d), Vector2(w, -d), Vector2(w, d), Vector2(-w, d)]:
		points.append(Vector2(x, z) + corner / 2.0)
		points.append(Vector2(x, z) + corner / 2.0 + by)
	var hull := Geometry2D.convex_hull(points)
	for i in range(1, hull.size() - 2):
		for p in [hull[0], hull[i], hull[i + 1]]:
			_shade.append(Vector3(p.x, 0.075, p.y))

# --- The village ---

func _rise(x: float, z: float) -> float:
	var out := maxf(absf(x), absf(z)) - 100.0
	return 0.0 if out <= 0.0 else out * 0.28 + (sin(x * 0.09) + cos(z * 0.07)) * 2.5 * minf(out / 20.0, 1.0)

## What the ground is made of, and its colour at each corner so there are no hard squares.
func _ground() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.03
	var tints := {GRASS: [Color(0.36, 0.42, 0.21), Color(0.49, 0.48, 0.27)], ROAD: [Color(0.30, 0.29, 0.28), Color(0.38, 0.36, 0.34)], COBBLES: [Color(0.42, 0.40, 0.37), Color(0.52, 0.49, 0.45)],
		STRAW: [Color(0.58, 0.50, 0.32), Color(0.68, 0.60, 0.40)], SOIL: [Color(0.30, 0.22, 0.15), Color(0.38, 0.29, 0.20)]}
	var tile := func(x: float, z: float, size: float, layer: int):
		var s := _shape(x + size / 2.0, z + size / 2.0)
		var corners := [Vector2(x, z), Vector2(x + size, z), Vector2(x + size, z + size), Vector2(x, z), Vector2(x + size, z + size), Vector2(x, z + size)]
		for c in corners:
			s.v.append(Vector3(c.x, _rise(c.x, c.y), c.y))
			var slope := Vector3(_rise(c.x - 1, c.y) - _rise(c.x + 1, c.y), 2.0, _rise(c.x, c.y - 1) - _rise(c.x, c.y + 1))
			s.n.append(slope.normalized())
			s.c.append(paint(tints[layer][0].lerp(tints[layer][1], clampf(noise.get_noise_2d(c.x, c.y) * 1.4 + 0.5, 0.0, 1.0)), layer))
	for i in range(-25, 25):
		for k in range(-25, 25):
			var x := i * 4.0
			var z := k * 4.0
			var mid := Vector2(x + 2.0, z + 2.0)
			var layer := GRASS
			if absf(mid.x) < 20.0 and absf(mid.y) < 20.0:
				layer = COBBLES
			elif absf(mid.x) < 4.0 or absf(mid.y) < 4.0:
				layer = ROAD
			elif mid.x > 32.0 and mid.y < -36.0 and mid.x < 84.0:
				layer = STRAW
			elif mid.x < -40.0 and mid.y > 36.0 and mid.y < 84.0:
				layer = SOIL
			tile.call(x, z, 4.0, layer)
	for i in range(-18, 18):
		for k in range(-18, 18):
			if i >= -10 and i < 10 and k >= -10 and k < 10:
				continue
			tile.call(i * 10.0, k * 10.0, 10.0, GRASS)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 400)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	add_child(body)

func _houses() -> void:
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


## Pavements, kerbs, lamp posts and signs along the four roads.
func _streets() -> void:
	var slab := Color(0.50, 0.49, 0.46)
	for side in [-1.0, 1.0]:
		for part in range(20, 96, 8):
			for way in [-1.0, 1.0]:
				if not (way > 0.0 and part > 50):                           # your base stands on the south road
					look(Vector3(side * 4.75, 0.03, way * (part + 4)), Vector3(1.5, 0.06, 8), slab, CONCRETE)
					look(Vector3(side * 3.96, 0.045, way * (part + 4)), Vector3(0.14, 0.09, 8), slab.lightened(0.08), CONCRETE)
				look(Vector3(way * (part + 4), 0.03, side * 4.75), Vector3(8, 0.06, 1.5), slab, CONCRETE)
				look(Vector3(way * (part + 4), 0.045, side * 3.96), Vector3(8, 0.09, 0.14), slab.lightened(0.08), CONCRETE)
	for far in [24, 46, 68, 88]:
		var side := 1.0 if far % 4 == 0 else -1.0
		_lamp(Vector3(side * 4.4, 0, -far), Vector3(-side, 0, 0))
		_lamp(Vector3(far, 0, side * 4.4), Vector3(0, 0, -side))
		_lamp(Vector3(-far, 0, -side * 4.4), Vector3(0, 0, side))
		if far < 50:
			_lamp(Vector3(-side * 4.4, 0, far), Vector3(side, 0, 0))
	for corner in [[-17, -17], [17, -17], [17, 17], [-17, 17]]:
		_lamp(Vector3(corner[0], 0, corner[1]), Vector3(-signf(corner[0]), 0, 0))

func _lamp(at: Vector3, over: Vector3) -> void:
	var iron := Color(0.13, 0.15, 0.15)
	solid(at + Vector3.UP * 2.0, Vector3(0.14, 4.0, 0.14))
	tube(at + Vector3.UP * 0.4, 0.09, 0.8, iron, METAL)
	tube(at + Vector3.UP * 2.3, 0.045, 3.8, iron, METAL, 1, 8)
	tube(at + Vector3.UP * 4.15 + over * 0.35, 0.03, 0.75, iron, METAL, 0 if over.x else 2, 6)
	var lamp := at + Vector3.UP * 3.92 + over * 0.65
	tube(lamp + Vector3.UP * 0.12, 0.17, 0.08, iron, METAL, 1, 8)
	tube(lamp, 0.10, 0.20, Color(0.95, 0.90, 0.75), INSIDE, 1, 8)

func _details() -> void:
	var stone := Color(0.55, 0.53, 0.49)
	# A round fountain in the middle of the square
	tube(Vector3(0, 0.10, 0), 2.75, 0.20, stone.darkened(0.1), CONCRETE, 1, 24)
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0
		look(Vector3(cos(a) * 2.2, 0.48, sin(a) * 2.2), Vector3(0.36, 0.76, 0.90), stone, STONE, Vector3(0, -rad_to_deg(a), 0))
		look(Vector3(cos(a) * 2.2, 0.89, sin(a) * 2.2), Vector3(0.48, 0.09, 0.95), stone.lightened(0.12), CONCRETE, Vector3(0, -rad_to_deg(a), 0))
	tube(Vector3(0, 0.30, 0), 2.1, 0.60, Color(0.22, 0.36, 0.38), INSIDE, 1, 24)
	tube(Vector3(0, 1.1, 0), 0.28, 1.5, stone, CONCRETE, 1, 12)
	tube(Vector3(0, 1.75, 0), 0.95, 0.16, stone.lightened(0.1), CONCRETE, 1, 20)
	tube(Vector3(0, 2.1, 0), 0.16, 0.7, stone, CONCRETE, 1, 12)
	tube(Vector3(0, 2.45, 0), 0.45, 0.12, stone.lightened(0.1), CONCRETE, 1, 16)
	solid(Vector3(0, 0.47, 0), Vector3(3.6, 0.94, 3.6))
	solid(Vector3(0, 0.47, 0), Vector3(4.7, 0.94, 1.9))
	solid(Vector3(0, 0.47, 0), Vector3(1.9, 0.94, 4.7))
	solid(Vector3(0, 1.3, 0), Vector3(0.6, 2.4, 0.6))
	_tower()
	# Market stalls and benches
	for stall in [[-10, -10, Color(0.60, 0.16, 0.13)], [10, 10, Color(0.16, 0.30, 0.48)], [11, -9, Color(0.68, 0.48, 0.14)]]:
		var at := Vector3(stall[0], 0, stall[1])
		block(at + Vector3.UP * 0.5, Vector3(3, 1.0, 1.2), Color(0.42, 0.30, 0.19), PLANKS)
		look(at + Vector3.UP * 1.03, Vector3(3.2, 0.06, 1.4), Color(0.50, 0.37, 0.24), PLANKS)
		for i in 9:                                        # striped awning
			look(at + Vector3(-1.6 + i * 0.4, 2.42, 0.05), Vector3(0.4, 0.03, 2.4), stall[2] if i % 2 == 0 else Color(0.80, 0.77, 0.70), SACK, Vector3(10, 0, 0))
			look(at + Vector3(-1.6 + i * 0.4, 2.10, 1.23), Vector3(0.4, 0.22, 0.02), stall[2] if i % 2 == 0 else Color(0.80, 0.77, 0.70), SACK)
		for x in [-1.7, 1.7]:
			look(at + Vector3(x, 1.10, 1.1), Vector3(0.07, 2.2, 0.07), Color(0.34, 0.24, 0.16), PAINT)
			look(at + Vector3(x, 1.30, -1.0), Vector3(0.07, 2.6, 0.07), Color(0.34, 0.24, 0.16), PAINT)
		for i in 3:
			look(at + Vector3(-1.0 + i, 1.16, 0), Vector3(0.8, 0.20, 0.8), Color(0.50, 0.38, 0.24), PLANKS)
			for k in 9:
				tube(at + Vector3(-1.24 + i + (k % 3) * 0.24, 1.29, -0.24 + (k / 3) * 0.24), 0.10, 0.13, [Color(0.65, 0.14, 0.08), Color(0.75, 0.42, 0.08), Color(0.30, 0.45, 0.12)][i], INSIDE, 1, 6)
	for bench in [[-5, 0, 90], [5, 0, 90], [0, 6, 0], [0, -6, 0]]:
		var at := Vector3(bench[0], 0, bench[1])
		var side: float = bench[2] == 90
		for i in 3:
			var off := (i - 1) * 0.16
			look(at + (Vector3(off, 0.46, 0) if side else Vector3(0, 0.46, off)), Vector3(0.14, 0.04, 1.8) if side else Vector3(1.8, 0.04, 0.14), Color(0.42, 0.29, 0.18), PLANKS)
		for end in [-0.75, 0.75]:
			look(at + (Vector3(0, 0.22, end) if side else Vector3(end, 0.22, 0)), Vector3(0.44, 0.44, 0.07) if side else Vector3(0.07, 0.44, 0.44), Color(0.14, 0.15, 0.15), METAL)
		solid(at + Vector3.UP * 0.25, Vector3(0.45, 0.5, 1.8) if side else Vector3(1.8, 0.5, 0.45))
	for bags in [[-6, 13, 4, 0.8], [6, -13, 4, 0.8], [-14, 4, 0.8, 4], [14, -3, 0.8, 4], [-3, 34, 3, 0.8], [2, -36, 3, 0.8], [36, 2, 0.8, 3], [-36, -2, 0.8, 3], [0, 50, 3, 0.8], [58, -1, 0.8, 3], [-58, 2, 0.8, 3], [-2, -58, 3, 0.8]]:
		_sandbags(bags[0], bags[1], bags[2], bags[3])
	for car in [[2, 22, false, Color(0.40, 0.13, 0.11)], [22, -2, true, Color(0.20, 0.30, 0.38)], [-2, -44, false, Color(0.52, 0.52, 0.48)], [-46, 2, true, Color(0.22, 0.30, 0.22)], [80, 2, true, Color(0.50, 0.40, 0.18)]]:
		_car(car[0], car[1], car[2], car[3])
	for bale in [[36, -44], [40, -70], [74, -40], [76, -72], [46, -80], [34, -60], [-82, 44], [-78, 74], [-44, 80], [-40, 44], [-84, 60], [70, 74], [38, 70], [-74, -64], [-36, -72]]:
		var turned: bool = _random.randf() < 0.5
		tube(Vector3(bale[0], 0.75, bale[1]), 0.75, 1.3, Color(0.66, 0.58, 0.38), STRAW, 0 if turned else 2, 16)
		solid(Vector3(bale[0], 0.7, bale[1]), Vector3(1.3, 1.4, 1.4) if turned else Vector3(1.4, 1.4, 1.3))
	for crate in [[-18.5, -7, 1.0], [-18.6, -5.9, 0.8], [18.5, 7.5, 1.0], [18.8, -17.5, 0.9], [-6.2, 40.4, 0.9], [6.3, -38.5, 1.0], [40.5, 6.2, 1.0], [-39, -6.3, 0.9], [-5, 62.5, 0.9], [-5.9, 62.2, 0.7]]:
		_crate(Vector3(crate[0], 0, crate[1]), crate[2])
	for barrel in [[-17.4, -6.2], [18.6, 6.3], [19.2, 17.2], [-6.4, 39.3], [6.5, -37.4], [41.6, 6.4], [-40.2, -6.5], [6, 62.4], [6.7, 62.6], [52.5, 7.1]]:
		var at := Vector3(barrel[0], 0, barrel[1])
		var rust: Color = [Color(0.17, 0.27, 0.36), Color(0.42, 0.18, 0.10), Color(0.24, 0.29, 0.20)][_random.randi() % 3]
		tube(at + Vector3.UP * 0.45, 0.29, 0.88, rust, METAL, 1, 14)
		for up in [0.04, 0.31, 0.59, 0.87]:
			tube(at + Vector3.UP * up, 0.305, 0.035, rust.lightened(0.06), METAL, 1, 14)
		solid(at + Vector3.UP * 0.45, Vector3(0.52, 0.9, 0.52))
	# Stone walls between fields, with gaps to walk through
	for wall in [[30, -34, 20, true], [88, -34, 14, true], [32, -52, 24, false], [32, -84, 16, false], [-34, 36, 14, true], [-80, 36, 20, true], [-36, 60, 24, false], [36, 34, 18, true], [74, 36, 24, true], [32, 64, 22, false], [-34, -36, 12, true], [-78, -36, 24, true], [-34, -62, 20, false], [84, 58, 18, false], [-86, -66, 18, false]]:
		_stone_wall(Vector3(wall[0], 0, wall[1]), wall[2], wall[3], 1.05)
	for side in [-1, 1]:
		_stone_wall(Vector3(0, 0, side * 99), 199, true, 1.3)
		_stone_wall(Vector3(side * 99, 0, 0), 199, false, 1.3)
	for at in [[0, -94], [-6, -90], [6, -92], [94, 0], [92, 7], [92, -7], [-94, 0], [-92, 7], [-92, -7], [88, -88], [-88, -86], [88, 84], [-90, 86], [40, -92], [-42, -92]]:
		spawns.append(Vector2(at[0], at[1]))      # where soldiers arrive
	_base()

func _stone_wall(at: Vector3, length: float, along_x: bool, height: float) -> void:
	var stone := Color(0.50, 0.48, 0.44)
	block(at + Vector3.UP * height / 2.0, Vector3(length, height, 0.44) if along_x else Vector3(0.44, height, length), stone, STONE)
	look(at + Vector3.UP * (height + 0.05), Vector3(length + 0.06, 0.10, 0.54) if along_x else Vector3(0.54, 0.10, length + 0.06), stone.lightened(0.08), CONCRETE)

func _sandbags(x: float, z: float, w: float, d: float) -> void:
	var along_x := w > d
	var length := maxf(w, d)
	for row in 5:
		var count := int(length / 0.55) - (row % 2)
		for i in count:
			var off := (i - (count - 1) / 2.0) * 0.55
			for deep in [-0.17, 0.17]:
				var at := Vector3(x + (off if along_x else deep), 0.11 + row * 0.20, z + (deep if along_x else off))
				var size := Vector3(0.54, 0.21, 0.34)
				look(at, size, Color(0.52, 0.45, 0.33).darkened(_random.randf() * 0.18), SACK, Vector3(_random.randf_range(-4, 4), (0.0 if along_x else 90.0) + _random.randf_range(-6, 6), _random.randf_range(-3, 3)))
	solid(Vector3(x, 0.52, z), Vector3(w - 0.3, 1.04, d - 0.1) if along_x else Vector3(w - 0.1, 1.04, d - 0.3))
	_shadow(x, z, w, d, 0.8)

func _tower() -> void:
	var stone := Color(0.62, 0.56, 0.47)
	block(Vector3(-28, 7, -28), Vector3(7, 14, 7), stone, STONE)
	for up in [0.3, 5.0, 10.0, 14.0]:                      # bands round it
		look(Vector3(-28, up, -28), Vector3(7.3, 0.35 if up > 1.0 else 0.7, 7.3), stone.lightened(0.12), CONCRETE)
	for side in 4:
		var out := Vector3(0, 0, 1).rotated(Vector3.UP, side * PI / 2.0)
		var wide := Vector3(absf(out.z), 0, absf(out.x))
		for up in [7.5, 11.8]:                             # narrow windows
			look(Vector3(-28, up, -28) + out * 3.5, wide * 0.9 + Vector3.UP * 1.9 + out.abs() * 0.12, stone.lightened(0.15), CONCRETE)
			look(Vector3(-28, up, -28) + out * 3.55, wide * 0.6 + Vector3.UP * 1.6 + out.abs() * 0.10, Color(0.05, 0.06, 0.07), INSIDE)
		var clock := Vector3(-28, 9.4, -28) + out * 3.52   # clock faces
		tube(clock, 0.95, 0.12, Color(0.20, 0.17, 0.12), METAL, 0 if out.x else 2, 24)
		tube(clock + out * 0.03, 0.82, 0.12, Color(0.86, 0.83, 0.74), INSIDE, 0 if out.x else 2, 24)
		look(clock + out * 0.10 + Vector3.UP * 0.25, wide * 0.06 + Vector3.UP * 0.6 + out.abs() * 0.02, Color(0.05, 0.05, 0.05), INSIDE)
		look(clock + out * 0.10 + wide * 0.18, wide * 0.42 + Vector3.UP * 0.07 + out.abs() * 0.02, Color(0.05, 0.05, 0.05), INSIDE)
		look(Vector3(-28, 14.7, -28) + out * 3.2, wide * 6.4 + Vector3.UP * 1.0 + out.abs() * 0.3, stone, STONE)
	for x in [-31, -25]:
		for z in [-31, -25]:
			look(Vector3(x, 15.6, z), Vector3(1, 3.2, 1), stone, STONE)
	tube(Vector3(-28, 15.7, -28), 0.75, 1.1, Color(0.50, 0.38, 0.16), METAL, 1, 16)
	tube(Vector3(-28, 16.4, -28), 0.5, 0.4, Color(0.50, 0.38, 0.16), METAL, 1, 16)
	_roof(Vector3(-28, 17.1, -28), 7, 7, 3.6, Color(0.30, 0.30, 0.33), stone, STONE)
	_shadow(-28, -28, 7, 7, 12)

## An old saloon car: a rounded body cut from its side view, with windows, wheels, lights and bumpers.
func _car(x: float, z: float, along_x: bool, color: Color) -> void:
	var s := _shape(x, z)
	var place := func(p: Vector3) -> Vector3: return Vector3(x, 0, z) + (Vector3(p.z, p.y, p.x) if along_x else p)
	var way := func(p: Vector3) -> Vector3: return Vector3(p.z, p.y, p.x) if along_x else p
	# Each side view is a list of [along, up, half its width there]
	var body := [[-2.10, 0.42, 0.74], [-2.16, 0.62, 0.78], [-2.02, 0.80, 0.80], [-1.10, 0.92, 0.84], [-0.70, 0.95, 0.84], [1.25, 0.97, 0.84], [2.05, 0.90, 0.80], [2.15, 0.65, 0.78], [2.10, 0.40, 0.74]]
	var cabin := [[-0.80, 0.93, 0.80], [-0.15, 1.40, 0.62], [0.05, 1.45, 0.60], [0.95, 1.44, 0.60], [1.10, 1.38, 0.62], [1.62, 0.95, 0.80]]
	var hull := func(shape: Array, sides_color: Color, layer: int):
		for i in shape.size() - 1:
			var a: Array = shape[i]
			var b: Array = shape[i + 1]
			var n := Vector3(0, b[0] - a[0], a[1] - b[1]).normalized()
			s._quad(place.call(Vector3(-a[2], a[1], a[0])), place.call(Vector3(a[2], a[1], a[0])), place.call(Vector3(b[2], b[1], b[0])), place.call(Vector3(-b[2], b[1], b[0])), way.call(n), paint(color, METAL))
		var middle: Array = shape[0]
		for side in [-1.0, 1.0]:
			for i in range(1, shape.size() - 1):
				var a: Array = shape[i]
				var b: Array = shape[i + 1]
				var n: Vector3 = Vector3(side, 0.15, 0).normalized()
				s._quad(place.call(Vector3(side * middle[2], middle[1], middle[0])), place.call(Vector3(side * a[2], a[1], a[0])), place.call(Vector3(side * b[2], b[1], b[0])), place.call(Vector3(side * b[2], b[1], b[0])), way.call(n), paint(sides_color, layer))
	hull.call(body, color, METAL)
	hull.call(cabin, color, METAL)
	var dark := Color(0.05, 0.07, 0.08)
	var plate := func(points: Array, n: Vector3, tint: Color, layer: int):
		s._quad(place.call(points[0]), place.call(points[1]), place.call(points[2]), place.call(points[3]), way.call(n), paint(tint, layer))
	plate.call([Vector3(-0.68, 1.00, -0.725), Vector3(0.68, 1.00, -0.725), Vector3(0.56, 1.37, -0.21), Vector3(-0.56, 1.37, -0.21)], Vector3(0, 0.8, -0.6), dark, INSIDE)
	plate.call([Vector3(-0.68, 1.00, 1.58), Vector3(0.68, 1.00, 1.58), Vector3(0.56, 1.36, 1.15), Vector3(-0.56, 1.36, 1.15)], Vector3(0, 0.8, 0.6), dark, INSIDE)
	for side in [-1.0, 1.0]:
		plate.call([Vector3(side * 0.805, 0.99, -0.60), Vector3(side * 0.805, 0.99, 0.38), Vector3(side * 0.645, 1.37, 0.38), Vector3(side * 0.645, 1.37, -0.10)], Vector3(side, 0.4, 0), dark, INSIDE)
		plate.call([Vector3(side * 0.805, 0.99, 0.46), Vector3(side * 0.805, 0.99, 1.40), Vector3(side * 0.645, 1.37, 1.05), Vector3(side * 0.645, 1.37, 0.46)], Vector3(side, 0.4, 0), dark, INSIDE)
		for end in [-1.32, 1.34]:
			tube(place.call(Vector3(side * 0.74, 0.33, end)), 0.33, 0.22, Color(0.07, 0.07, 0.07), SACK, 2 if along_x else 0, 16)
			tube(place.call(Vector3(side * 0.755, 0.33, end)), 0.19, 0.22, Color(0.45, 0.45, 0.45), METAL, 2 if along_x else 0, 12)
			tube(place.call(Vector3(side * 0.70, 0.42, end)), 0.42, 0.25, Color(0.03, 0.03, 0.03), INSIDE, 2 if along_x else 0, 16)
		tube(place.call(Vector3(side * 0.58, 0.66, -2.13)), 0.11, 0.08, Color(0.88, 0.87, 0.80), INSIDE, 0 if along_x else 2, 12)
		look(place.call(Vector3(side * 0.62, 0.70, 2.12)), way.call(Vector3(0.24, 0.12, 0.06)).abs(), Color(0.50, 0.05, 0.04), INSIDE)
		look(place.call(Vector3(side * 0.835, 0.80, 0.30)), way.call(Vector3(0.03, 0.03, 0.14)).abs(), Color(0.6, 0.6, 0.6), METAL)
	for end in [-2.18, 2.18]:
		look(place.call(Vector3(0, 0.45, end)), way.call(Vector3(1.60, 0.12, 0.10)).abs(), Color(0.50, 0.50, 0.50), METAL)
	look(place.call(Vector3(0, 0.64, -2.14)), way.call(Vector3(0.80, 0.16, 0.05)).abs(), Color(0.08, 0.08, 0.08), METAL)
	solid(place.call(Vector3(0, 0.55, 0)), way.call(Vector3(1.66, 0.85, 4.3)).abs())
	solid(place.call(Vector3(0, 1.2, 0.4)), way.call(Vector3(1.4, 0.5, 1.8)).abs())
	_shadow(x, z, 4.4 if along_x else 1.8, 1.8 if along_x else 4.4, 1.2)

## Trees, bushes and tufts of grass, away from roads and buildings.
func _plants() -> void:
	var trees: Array[Transform3D] = []
	for tries in 4000:
		if trees.size() >= 62: break
		var at := Vector2(_random.randi_range(-94, 94), _random.randi_range(-94, 94))
		if absf(at.x) < 7 or absf(at.y) < 7 or at.length() < 34 or (absf(at.x) < 14 and at.y > 50) or not _clear(at, 2.8):
			continue
		var tall := _random.randf_range(0.85, 1.45)
		solid(Vector3(at.x, 1.3, at.y), Vector3(0.36, 2.6, 0.36))
		trees.append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(tall, tall * _random.randf_range(0.92, 1.15), tall)), Vector3(at.x, 0, at.y)))
		_shadow(at.x, at.y, 2.0 * tall, 2.0 * tall, 3.0)
	for i in 70:                                               # more on the hills, out of reach
		var at := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(150, 175)
		at = at.clamp(Vector2(-150, -150), Vector2(150, 150))
		if maxf(absf(at.x), absf(at.y)) > 108:
			var tall := _random.randf_range(1.2, 2.0)
			trees.append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * tall), Vector3(at.x, _rise(at.x, at.y) - 0.3, at.y)))
	var bushes: Array[Transform3D] = []
	for tries in 900:
		if bushes.size() >= 70: break
		var at := Vector2(_random.randf_range(-95, 95), _random.randf_range(-95, 95))
		if absf(at.x) > 7 and absf(at.y) > 7 and at.length() > 32 and _clear(at, 0.9) and not _clear(at, 2.2):       # they grow beside things
			bushes.append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * _random.randf_range(0.6, 1.1)), Vector3(at.x, 0, at.y)))
	Plants.put(self, trees, bushes, func(at: Vector2) -> bool:
		return (absf(at.x) > 5.6 and absf(at.y) > 5.6 and maxf(absf(at.x), absf(at.y)) > 20.5 and _clear(at, 0.2)) and not (at.x < -40 and at.y > 36 and at.y < 84) and not (at.x > 32 and at.x < 84 and at.y < -36))

func _clear(at: Vector2, room: float) -> bool:
	for rect in _blocks:
		if rect.grow(room).has_point(at):
			return false
	for rect in _inside:
		if rect.grow(room).has_point(at):
			return false
	return true

## Your base: a shed at the end of the south road, open towards the square.
func _base() -> void:
	var tin := Color(0.33, 0.38, 0.35)
	_inside.append(Rect2(-7.5, 60, 15, 14))
	var wood := Color(0.36, 0.26, 0.17)
	block(Vector3(0, 1.6, 74), Vector3(15, 3.2, 0.3), tin, METAL)
	for side in [-1, 1]:
		block(Vector3(side * 7.35, 1.6, 68), Vector3(0.3, 3.2, 12), tin, METAL)
		_sandbags(side * 5, 58, 4, 0.8)
		block(Vector3(side * 7.3, 1.6, 62.0), Vector3(0.3, 3.2, 0.3), wood, PLANKS)
		look(Vector3(side * 6.6, 2.9, 62.0), Vector3(1.5, 0.14, 0.14), wood, PLANKS, Vector3(0, 0, side * 35))
	block(Vector3(0, 3.3, 67.8), Vector3(16, 0.2, 13), tin.darkened(0.15), METAL)
	look(Vector3(0, 3.12, 61.6), Vector3(15, 0.22, 0.2), wood, PLANKS)
	for i in 5:
		look(Vector3(0, 3.12, 63.8 + i * 2.4), Vector3(14.6, 0.16, 0.12), wood, PLANKS)
	look(Vector3(0, 0.02, 67.8), Vector3(14.6, 0.04, 12.4), Color(0.46, 0.45, 0.42), CONCRETE)
	block(Vector3(-3.2, 0.49, 65.0), Vector3(2.6, 0.98, 0.6), Color(0.42, 0.30, 0.19), PLANKS)
	_shadow(0, 68, 15, 12.5, 3.2)

func _finish() -> void:
	for key in _shapes:
		var node: MeshInstance3D = _shapes[key].node("Section")
		node.material_override = surface()
		add_child(node)
	_shapes.clear()
	doors.finish()
	glass.finish()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _shade
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color = Color(0.04, 0.05, 0.09, 0.42)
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

## The one material everything in the village is drawn with.
static func surface() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = load("res://scripts/village.gdshader")
		_paint.set_shader_parameter("surfaces", load("res://textures/village_surfaces.webp"))
		_paint.set_shader_parameter("bumps", load("res://textures/village_bumps.webp"))
	return _paint
