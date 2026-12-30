class_name Target extends StaticBody3D
## Things to shoot. They pay when hit.

enum Kind { PAPER, STEEL, POPUP }
var kind := Kind.PAPER
var multiplier := 1
var paying := true
var up := true
var hinge: Node3D
signal scored(amount: int)

static var _paper: ImageTexture
static var _hole_material: StandardMaterial3D
var _holes: Array[MeshInstance3D] = []
var _next_hole := 0
var _swing := 0.0
var _swing_speed := 0.0
var _shape: CollisionShape3D

static func create(target_kind: Kind, pays := 1) -> Target:
	var target := Target.new()
	target.kind = target_kind
	target.multiplier = pays
	return target

func _ready() -> void:
	add_to_group("targets")
	_shape = CollisionShape3D.new()
	var look := MeshInstance3D.new()
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == Kind.STEEL:
		var disc := CylinderShape3D.new()
		disc.radius = 0.15
		disc.height = 0.02
		_shape.shape = disc
		_shape.rotation.x = PI / 2.0
		look.mesh = Shape.new().tube(Vector3.ZERO, 0.15, 0.016, Color(0.93, 0.93, 0.9), 2, 24).mesh()
		look.position.y = 0.0
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(0.5, 0.75, 0.03)
		_shape.shape = box
		var quad := QuadMesh.new()
		quad.size = Vector2(0.5, 0.75)
		var material := StandardMaterial3D.new()
		material.albedo_texture = _paper_texture()
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = 0.9
		quad.material = material
		look.mesh = quad
		look.position.z = 0.001
	add_child(look)
	add_child(_shape)

## Money for a hit at [at], in the target's own space.
static func paper_score(at: Vector3) -> int:
	var chest := Vector2(at.x, at.y + 0.06).length()
	var head := Vector2(at.x, at.y - 0.23).length()
	if chest < 0.035 or head < 0.035:
		return 25
	if chest < 0.08 or head < 0.075:
		return 15
	if chest < 0.13:
		return 10
	return 5 if _in_body(Vector2(at.x, at.y)) else 0

static func _in_body(p: Vector2) -> bool:
	var head := Vector2(p.x, p.y - 0.23).length() < 0.082
	var neck := absf(p.x) < 0.04 and p.y > 0.1 and p.y < 0.2
	var shoulders := Vector2(maxf(absf(p.x) - 0.12, 0.0), maxf(absf(p.y + 0.12) - 0.18, 0.0)).length() < 0.07
	return head or neck or shoulders

## The nearest place that scores to where a shot along [direction] would pass.
func nearest_hit(from: Vector3, direction: Vector3) -> Vector3:
	var start := to_local(from)
	var step := to_local(from + direction) - start
	if absf(step.z) < 0.001 or start.z / -step.z < 0.0:
		return global_position
	var p := start + step * (start.z / -step.z)
	var at := Vector2(p.x, p.y)
	if kind == Kind.STEEL:
		at = at.limit_length(0.13)
	elif _in_body(at):
		pass
	elif at.y > 0.14:
		at = Vector2(0, 0.23) + (at - Vector2(0, 0.23)).limit_length(0.07)
	else:
		at = at.clamp(Vector2(-0.14, -0.3), Vector2(0.14, 0.05))
	return to_global(Vector3(at.x, at.y, 0))

func shot(at: Vector3, _distance: float, _damage := 0.0) -> void:
	if not up:
		return
	if kind == Kind.STEEL:
		Sfx.play("steel", at, 4.0)
		_swing_speed -= 9.0
		_pay(10 * multiplier, at, "")
		return
	var local := to_local(at)
	Sfx.play("paper", at, 2.0)
	_add_hole(local)
	var worth := paper_score(local)
	if kind == Kind.POPUP:
		if worth == 0:
			return
		var head := local.y > 0.14
		_pay(40 if head else 20, at, "HEADSHOT " if head else "")
		fall()
	elif worth > 0:
		_pay(worth * multiplier, at, "BULLSEYE " if worth == 25 else "")

func _pay(amount: int, at: Vector3, note: String) -> void:
	if not paying:
		return
	Bank.earn(amount)
	scored.emit(amount)
	# Bigger further away, so you can read it.
	var far := maxf(1.0, at.distance_to(get_viewport().get_camera_3d().global_position) / 5.0)
	Shots.popup("%s+$%d" % [note, amount], at + Vector3(0, 0.12, 0.05), Color(1.0, 0.85, 0.3) if note else Color(0.45, 1.0, 0.5), far)

func stand() -> void:
	up = true
	_shape.disabled = false
	clear_holes()
	create_tween().tween_property(hinge, "rotation:x", 0.0, 0.18)

func fall() -> void:
	up = false
	_shape.set_deferred("disabled", true)
	create_tween().tween_property(hinge, "rotation:x", -PI / 2.0, 0.15)

func clear_holes() -> void:
	for hole in _holes:
		hole.visible = false

func _add_hole(at: Vector3) -> void:
	if _hole_material == null:
		_hole_material = StandardMaterial3D.new()
		_hole_material.albedo_color = Color(0.02, 0.02, 0.02)
		_hole_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if _holes.size() < 24:
		var hole := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.012, 0.012)
		quad.material = _hole_material
		hole.mesh = quad
		add_child(hole)
		_holes.append(hole)
		_next_hole = _holes.size() - 1
	var hole := _holes[_next_hole]
	hole.visible = true
	# Bigger further away, so you can see where you hit.
	hole.scale = Vector3.ONE * (1.0 + multiplier * 0.6)
	hole.position = Vector3(at.x, at.y, 0.004)
	hole.rotation.z = randf() * TAU
	_next_hole = (_next_hole + 1) % 24

func _process(delta: float) -> void:
	if kind != Kind.STEEL or (_swing == 0.0 and _swing_speed == 0.0):
		return
	_swing_speed -= (_swing * 90.0 + _swing_speed * 3.0) * delta
	_swing += _swing_speed * delta
	if absf(_swing) < 0.001 and absf(_swing_speed) < 0.01:
		_swing = 0.0
		_swing_speed = 0.0
	rotation.x = _swing

static func _paper_texture() -> ImageTexture:
	if _paper:
		return _paper
	var w := 200
	var h := 300
	var image := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var p := Vector2((x + 0.5) / w - 0.5, 0.5 - (y + 0.5) / h) * Vector2(0.5, 0.75)
			var color := Color(0.93, 0.90, 0.82)
			if _in_body(p):
				color = Color(0.12, 0.13, 0.15)
				var chest := Vector2(p.x, p.y + 0.06).length()
				var head := Vector2(p.x, p.y - 0.23).length()
				if chest < 0.035 or head < 0.035:
					color = Color(0.98, 0.78, 0.15)
				elif absf(chest - 0.08) < 0.003 or absf(chest - 0.13) < 0.003 or absf(head - 0.072) < 0.003:
					color = Color(0.75, 0.75, 0.72)
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	_paper = ImageTexture.create_from_image(image)
	return _paper
