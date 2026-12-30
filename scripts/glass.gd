class_name Glass extends Node3D
## The window panes. You can see through them, and they break when shot.

const LAYER := 4
var broken := 0
var _panes: Array[Transform3D] = []
var _many := MultiMesh.new()
var _body := StaticBody3D.new()
var _bits: Array[CPUParticles3D] = []
var _next := 0

func add(at: Vector3, out: Vector3, size: Vector2) -> void:
	var basis := Basis.looking_at(-out)
	_panes.append(Transform3D(basis * Basis.from_scale(Vector3(size.x, size.y, 1)), at))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y, 0.02)
	shape.shape = box
	shape.transform = Transform3D(basis, at)
	_body.add_child(shape)

func finish() -> void:
	_body.collision_layer = LAYER
	_body.collision_mask = 0
	add_child(_body)
	var quad := QuadMesh.new()
	var look := ShaderMaterial.new()
	look.shader = load("res://scripts/glass.gdshader")
	quad.material = look
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.mesh = quad
	_many.instance_count = _panes.size()
	for i in _panes.size():
		_many.set_instance_transform(i, _panes[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = _many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var shard := PrismMesh.new()
	shard.size = Vector3(0.05, 0.07, 0.003)
	var shine := StandardMaterial3D.new()
	shine.albedo_color = Color(0.80, 0.90, 0.92, 0.75)
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.cull_mode = BaseMaterial3D.CULL_DISABLED
	shard.material = shine
	for i in 4:
		var bits := CPUParticles3D.new()
		bits.mesh = shard
		bits.emitting = false
		bits.one_shot = true
		bits.explosiveness = 1.0
		bits.amount = 26
		bits.lifetime = 0.9
		bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		bits.emission_box_extents = Vector3(0.45, 0.5, 0.02)
		bits.spread = 35.0
		bits.initial_velocity_min = 0.6
		bits.initial_velocity_max = 2.6
		bits.angular_velocity_min = -500.0
		bits.angular_velocity_max = 500.0
		bits.angle_max = 360.0
		bits.scale_amount_min = 0.5
		bits.scale_amount_max = 1.6
		bits.gravity = Vector3(0, -9.8, 0)
		add_child(bits)
		_bits.append(bits)

func smash(pane: int, at: Vector3, way: Vector3) -> void:
	var shape: CollisionShape3D = _body.shape_owner_get_owner(_body.shape_find_owner(pane))
	if shape.disabled:
		return
	shape.disabled = true
	broken += 1
	var which := shape.get_index()
	_many.set_instance_transform(which, Transform3D(Basis.from_scale(Vector3.ZERO), _panes[which].origin))
	var bits := _bits[_next]
	_next = (_next + 1) % _bits.size()
	bits.global_transform = Transform3D(_panes[which].basis.orthonormalized(), _panes[which].origin)
	bits.direction = bits.global_basis.inverse() * way
	bits.restart()
	Sfx.play("glass", at, 0.0)
