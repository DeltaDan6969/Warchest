class_name Shape
## Builds one mesh out of coloured boxes and tubes, so each gun is a single thing to draw.

static var _material: StandardMaterial3D

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()

static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.55
		_material.metallic = 0.15
	return _material

func _quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, normal: Vector3, color: Color) -> void:
	var points := [a, b, d, a, d, e]
	# Godot draws the side whose corners run clockwise.
	if (b - a).cross(d - a).dot(normal) > 0.0:
		points = [a, d, b, a, e, d]
	for p in points:
		v.append(p)
		n.append(normal)
		c.append(color)

## A box of [size] centred on [at]. [turn] is in degrees.
func box(at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO) -> Shape:
	var basis := Basis.from_euler(turn * PI / 180.0)
	var h := size / 2.0
	for axis in 3:
		for side in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			var w := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			w[(axis + 2) % 3] = h[(axis + 2) % 3]
			var m := normal * h[axis]
			_quad(at + basis * (m - u - w), at + basis * (m + u - w), at + basis * (m + u + w), at + basis * (m - u + w), basis * normal, color)
	return self

## A tube along [axis] (0 = X, 1 = Y, 2 = Z).
func tube(at: Vector3, radius: float, length: float, color: Color, axis := 2, sides := 12) -> Shape:
	var forward := Vector3.ZERO
	forward[axis] = 1.0
	var u := Vector3.ZERO
	u[(axis + 1) % 3] = 1.0
	var w := forward.cross(u)
	var half := forward * length / 2.0
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := (u * cos(a0) + w * sin(a0)) * radius
		var p1 := (u * cos(a1) + w * sin(a1)) * radius
		_quad(at + p0 - half, at + p1 - half, at + p1 + half, at + p0 + half, (p0 + p1).normalized(), color)
		_quad(at - half, at + p0 - half, at + p1 - half, at - half, -forward, color)
		_quad(at + half, at + p0 + half, at + p1 + half, at + half, forward, color)
	return self

func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, material())
	return result

func node(name := "Shape") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = name
	instance.mesh = mesh()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance
