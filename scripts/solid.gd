class_name Solid
## Builds the detailed gun parts: shaped side profiles with rounded edges, in textured metal and polymer.
## Profiles are drawn from the side as (forward, up) in metres.

enum { METAL, POLYMER }
const TEXTURE_SIZE := 0.11         # metres one texture covers
static var _materials: Array[StandardMaterial3D] = []
var _tools: Array[SurfaceTool] = []
var _used := [false, false]

func _init() -> void:
	for i in 2:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools.append(tool)

static func material(kind: int) -> StandardMaterial3D:
	if _materials.is_empty():
		for name in ["metal", "polymer"]:
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.albedo_texture = load("res://textures/%s_albedo.png" % name)
			m.normal_enabled = true
			m.normal_texture = load("res://textures/%s_normal.png" % name)
			m.roughness_texture = load("res://textures/%s_rough.png" % name)
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.metallic = 0.55 if name == "metal" else 0.0
			m.metallic_specular = 0.6 if name == "metal" else 0.4
			_materials.append(m)
	return _materials[kind]

func _corner(p: Vector3, n: Vector3, color: Color, kind: int, face: Vector3) -> void:
	# Lay the texture on flat from whichever side this face mostly looks.
	var size := face.abs()
	var u := Vector3.BACK
	var up := Vector3.UP
	if size.y > size.x and size.y > size.z:
		up = Vector3.RIGHT
	elif size.z > size.x:
		u = Vector3.RIGHT
	var tool := _tools[kind]
	var tangent := (u - n * u.dot(n)).normalized()
	tool.set_normal(n)
	tool.set_tangent(Plane(tangent, signf(n.cross(tangent).dot(up)) if absf(n.cross(tangent).dot(up)) > 0.001 else 1.0))
	tool.set_uv(Vector2(p.dot(u), -p.dot(up)) / TEXTURE_SIZE)
	tool.set_color(color)
	tool.add_vertex(p)

func _tri(p: Array, n: Array, color: Array, kind: int) -> void:
	_used[kind] = true
	var face: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if face.length_squared() < 1e-16:
		return
	var order := [0, 1, 2]
	if face.dot(n[0] + n[1] + n[2]) > 0.0:       # Godot draws the clockwise side
		order = [0, 2, 1]
	for i in order:
		_corner(p[i], n[i], color[i], kind, n[0] + n[1] + n[2])

func _quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, na: Vector3, nb: Vector3, nd: Vector3, ne: Vector3, ca: Color, cd: Color, kind: int) -> void:
	_tri([a, b, d], [na, nb, nd], [ca, ca, cd], kind)
	_tri([a, d, e], [na, nd, ne], [ca, cd, cd], kind)

## A side profile given [width] and rounded edges. Edges are a little lighter, like worn finish.
func profile(points: Array, width: float, color: Color, kind := METAL, bevel := 0.0015, x := 0.0) -> Solid:
	var outline := PackedVector2Array(points)
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()
	var count := outline.size()
	var edge: Array[Vector2] = []               # outward direction of each side
	for i in count:
		var along := outline[(i + 1) % count] - outline[i]
		edge.append(Vector2(along.y, -along.x).normalized())
	var sign_out := 1.0
	if Geometry2D.is_point_in_polygon((outline[0] + outline[1]) / 2.0 + edge[0] * 0.0002, outline):
		sign_out = -1.0
	for i in count:
		edge[i] *= sign_out
	var inner := PackedVector2Array()
	for i in count:
		var before := edge[(i + count - 1) % count]
		var miter := (before + edge[i]).normalized()
		inner.append(outline[i] - miter * bevel / maxf(miter.dot(edge[i]), 0.45))
	var worn := color.lightened(0.16)
	var half := width / 2.0
	var caps := Geometry2D.triangulate_polygon(inner)
	if caps.is_empty():
		push_error("Gun part with a hole in its side: the edge is too round for its shape")
	for side in [-1.0, 1.0]:
		var cap := Vector3(side, 0, 0)
		for t in range(0, caps.size(), 3):
			_tri([_at(inner[caps[t]], x + side * half), _at(inner[caps[t + 1]], x + side * half), _at(inner[caps[t + 2]], x + side * half)], [cap, cap, cap], [color, color, color], kind)
	for i in count:
		var j := (i + 1) % count
		var flat := _at(edge[i], 0.0)
		# Round the corner over when two sides nearly line up.
		var ni := flat
		var nj := flat
		var last := _at(edge[(i + count - 1) % count], 0.0)
		var next := _at(edge[j], 0.0)
		if last.dot(flat) > 0.8:
			ni = (last + flat).normalized()
		if next.dot(flat) > 0.8:
			nj = (next + flat).normalized()
		_quad(_at(outline[i], x - half + bevel), _at(outline[j], x - half + bevel), _at(outline[j], x + half - bevel), _at(outline[i], x + half - bevel), ni, nj, nj, ni, color, color, kind)
		for side in [-1.0, 1.0]:
			var cap := Vector3(side, 0, 0)
			_quad(_at(outline[i], x + side * (half - bevel)), _at(outline[j], x + side * (half - bevel)), _at(inner[j], x + side * half), _at(inner[i], x + side * half), ni, nj, cap, cap, worn, worn, kind)
	return self

func _at(p: Vector2, x: float) -> Vector3:
	return Vector3(x, p.y, -p.x)

## A block. [at] and [size] are ordinary x, y, z.
func block(at: Vector3, size: Vector3, color: Color, kind := METAL, bevel := 0.0008) -> Solid:
	var f := -at.z
	var hz := size.z / 2.0
	var hy := size.y / 2.0
	return profile([Vector2(f - hz, at.y - hy), Vector2(f + hz, at.y - hy), Vector2(f + hz, at.y + hy), Vector2(f - hz, at.y + hy)], size.x, color, kind, minf(bevel, minf(size.x, minf(size.y, size.z)) * 0.3), at.x)

## A bar bent along [points], such as a trigger guard.
func bar(points: Array, thick: float, width: float, color: Color, kind := METAL) -> Solid:
	var outer := []
	var inner := []
	for i in points.size():
		var along: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-along.y, along.x) * thick / 2.0
		outer.append(points[i] + side)
		inner.push_front(points[i] - side)
	return profile(outer + inner, width, color, kind, minf(thick, width) * 0.22)

## A round tube along the gun, or across it. [r2] is the far end's radius.
func tube(at: Vector3, r: float, length: float, color: Color, kind := METAL, axis := 2, sides := 20, r2 := -1.0) -> Solid:
	if r2 < 0.0:
		r2 = r
	var forward := Vector3.ZERO
	forward[axis] = 1.0
	var u := Vector3.ZERO
	u[(axis + 1) % 3] = 1.0
	var w := forward.cross(u)
	var a := at + forward * length / 2.0       # near end (towards you)
	var b := at - forward * length / 2.0
	for i in sides:
		var n0 := u * cos(TAU * i / sides) + w * sin(TAU * i / sides)
		var n1 := u * cos(TAU * (i + 1) / sides) + w * sin(TAU * (i + 1) / sides)
		_quad(a + n0 * r, a + n1 * r, b + n1 * r2, b + n0 * r2, n0, n1, n1, n0, color, color, kind)
		_tri([a, a + n0 * r, a + n1 * r], [forward, forward, forward], [color, color, color], kind)
		_tri([b, b + n0 * r2, b + n1 * r2], [-forward, -forward, -forward], [color, color, color], kind)
	return self

## Rail teeth from [from] to [to] (forward distances) on a side given by [turn] degrees around [centre].
func rail(from: float, to: float, centre: Vector2, out: float, turn: int, color: Color) -> Solid:
	var dir := Vector2.UP.rotated(deg_to_rad(turn)) * Vector2(1, -1)
	var count := int((to - from) / 0.010)
	for i in count:
		var f := from + 0.005 + i * 0.010
		var c := centre + dir * (out + 0.0015)
		var size := Vector3(0.0205, 0.0045, 0.0054) if absf(dir.y) > 0.5 else Vector3(0.0045, 0.0205, 0.0054)
		block(Vector3(c.x, c.y, -f), size, color, METAL, 0.0007)
	var base := centre + dir * (out - 0.0035)
	var long := Vector3(0.0165, 0.006, to - from) if absf(dir.y) > 0.5 else Vector3(0.006, 0.0165, to - from)
	block(Vector3(base.x, base.y, -(from + to) / 2.0), long, color, METAL, 0.0004)
	return self

func node(name := "Solid") -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for kind in 2:
		if _used[kind]:
			_tools[kind].commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, material(kind))
	var instance := MeshInstance3D.new()
	instance.name = name
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance
