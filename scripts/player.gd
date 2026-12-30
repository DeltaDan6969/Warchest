class_name Player extends XROrigin3D
## You: head, two hands, walking with the left stick and turning with the right.

const SPEED := 1.8
var camera := XRCamera3D.new()
var left := Hand.new()
var right := Hand.new()
## Where you can walk (x from-to, z from-to).
var area := Rect2(-3.2, 0.75, 6.3, 3.4)
var _turned := false

func _ready() -> void:
	process_priority = -10          # hands move before the things they hold
	camera.near = 0.03
	camera.far = 120.0
	camera.position.y = 1.65
	add_child(camera)
	left.setup(false, self)
	right.setup(true, self)
	left.other = right
	right.other = left
	add_child(left)
	add_child(right)

func head_position() -> Vector3:
	return camera.global_position

func _process(delta: float) -> void:
	var walk := left.stick()
	if walk.length() > 0.15:
		var facing := camera.global_transform.basis.get_euler().y
		global_position += Basis(Vector3.UP, facing) * Vector3(walk.x, 0, -walk.y) * SPEED * delta
	var turn := right.stick().x
	if absf(turn) > 0.7 and not _turned:
		_turned = true
		var pivot := head_position()
		var spin := Basis(Vector3.UP, -signf(turn) * PI / 4.0)
		global_transform = Transform3D(spin * global_transform.basis, pivot + spin * (global_position - pivot))
	elif absf(turn) < 0.4:
		_turned = false
	# Keep your head inside the booth.
	var head := head_position()
	global_position.x += clampf(head.x, area.position.x, area.end.x) - head.x
	global_position.z += clampf(head.z, area.position.y, area.end.y) - head.z
	left.tick()
	right.tick()
