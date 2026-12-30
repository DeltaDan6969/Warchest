class_name Soldier extends StaticBody3D
## An enemy: heads for the square, takes cover, and shoots when it can see you.

var battle: Battle
var skill := 0.0                       # 0 to 1, grows with each wave
var health := 100.0
var up := true
var known := Vector3.ZERO              # where it last saw or heard you
var known_for := 0.0                   # seconds it will still act on that
var goal := Vector2.ZERO
var _path := PackedVector2Array()
var _step := 0
var _think := 0.0
var _sees := false
var _ready_in := 1.0                   # until the next burst
var _burst := 0
var _hold := 0.0                       # standing still
var _crouch := 0.0
var _wants_crouch := false
var _stride := 0.0
var _heading := 0.0
var _model := Node3D.new()
var _legs: Array[MeshInstance3D] = []
var _head_shape := CollisionShape3D.new()
var _body_shape := CollisionShape3D.new()
static var _torso_mesh: ArrayMesh
static var _leg_mesh: ArrayMesh

static func _build_meshes() -> void:
	var jacket := Color(0.50, 0.16, 0.14)
	var vest := Color(0.17, 0.18, 0.20)
	var skin := Color(0.80, 0.62, 0.50)
	var gun := Color(0.10, 0.10, 0.11)
	var s := Shape.new()
	s.box(Vector3(0, 1.17, 0), Vector3(0.42, 0.56, 0.24), jacket)
	s.box(Vector3(0, 1.20, 0), Vector3(0.44, 0.42, 0.31), vest)
	for x in [-0.12, 0.0, 0.12]:
		s.box(Vector3(x, 1.08, -0.18), Vector3(0.09, 0.15, 0.06), vest.lightened(0.08))
	s.box(Vector3(0, 0.90, 0), Vector3(0.40, 0.09, 0.25), Color(0.25, 0.20, 0.14))
	s.box(Vector3(0, 1.22, 0.22), Vector3(0.32, 0.40, 0.14), Color(0.30, 0.27, 0.20))
	s.tube(Vector3(0, 1.48, 0), 0.055, 0.08, skin, 1, 8)
	s.box(Vector3(0, 1.62, 0), Vector3(0.18, 0.22, 0.20), skin)
	s.box(Vector3(0, 1.57, -0.075), Vector3(0.185, 0.11, 0.07), vest)          # face scarf
	s.box(Vector3(0, 1.655, -0.10), Vector3(0.17, 0.05, 0.02), Color(0.05, 0.06, 0.07))   # goggles
	s.box(Vector3(0, 1.735, 0.01), Vector3(0.25, 0.13, 0.28), Color(0.20, 0.21, 0.19))
	s.box(Vector3(0, 1.69, 0.03), Vector3(0.27, 0.06, 0.26), Color(0.20, 0.21, 0.19))
	# Arms holding a rifle to the shoulder
	s.box(Vector3(0.25, 1.26, -0.10), Vector3(0.12, 0.13, 0.34), jacket, Vector3(-24, 14, 0))
	s.box(Vector3(0.17, 1.27, -0.27), Vector3(0.10, 0.10, 0.22), jacket, Vector3(12, 32, 0))
	s.box(Vector3(-0.22, 1.27, -0.16), Vector3(0.12, 0.13, 0.36), jacket, Vector3(-8, -26, 0))
	s.box(Vector3(-0.08, 1.29, -0.40), Vector3(0.10, 0.10, 0.28), jacket, Vector3(6, -28, 0))
	s.box(Vector3(0.10, 1.34, -0.22), Vector3(0.045, 0.09, 0.50), gun)
	s.box(Vector3(0.10, 1.34, 0.08), Vector3(0.04, 0.11, 0.16), Color(0.32, 0.22, 0.14))
	s.box(Vector3(0.10, 1.23, -0.24), Vector3(0.035, 0.18, 0.06), gun, Vector3(14, 0, 0))
	s.tube(Vector3(0.10, 1.36, -0.60), 0.012, 0.28, gun, 2, 8)
	_torso_mesh = s.mesh()
	var l := Shape.new()
	l.box(Vector3(0, -0.22, 0), Vector3(0.17, 0.46, 0.19), Color(0.27, 0.25, 0.21))
	l.box(Vector3(0, -0.60, 0.01), Vector3(0.14, 0.40, 0.15), Color(0.27, 0.25, 0.21))
	l.box(Vector3(0, -0.45, -0.08), Vector3(0.15, 0.14, 0.05), Color(0.17, 0.18, 0.20))
	l.box(Vector3(0, -0.83, -0.04), Vector3(0.15, 0.11, 0.28), Color(0.12, 0.10, 0.08))
	_leg_mesh = l.mesh()

func _ready() -> void:
	if _torso_mesh == null:
		_build_meshes()
	collision_layer = 2
	collision_mask = 0
	add_to_group("targets")
	add_to_group("soldiers")
	add_child(_model)
	for i in 3:
		var part := MeshInstance3D.new()
		part.mesh = _torso_mesh if i == 0 else _leg_mesh
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i > 0:
			part.position = Vector3(0.11 if i == 1 else -0.11, 0.88, 0)
			_legs.append(part)
		_model.add_child(part)
	var box := BoxShape3D.new()
	box.size = Vector3(0.50, 1.50, 0.38)
	_body_shape.shape = box
	_body_shape.position.y = 0.75
	add_child(_body_shape)
	var ball := SphereShape3D.new()
	ball.radius = 0.16
	_head_shape.shape = ball
	_head_shape.position.y = 1.66
	add_child(_head_shape)
	_think = randf() * 0.3
	_heading = randf() * TAU

func eye() -> Vector3:
	return global_position + Vector3.UP * (1.62 - _crouch * 0.5)

func flat() -> Vector2:
	return Vector2(global_position.x, global_position.z)

func hear(from: Vector3, reach: float) -> void:
	if up and global_position.distance_to(from) < reach:
		known = from
		known_for = maxf(known_for, 6.0)

func _process(delta: float) -> void:
	if not up:
		return
	delta = minf(delta, 0.05)
	_think -= delta
	known_for -= delta
	_hold -= delta
	_ready_in -= delta
	if _think <= 0.0:
		_think = randf_range(0.18, 0.28)
		_look()
	if _sees or known_for > 0.0:
		_turn_to(Vector2(known.x, known.z) - flat(), delta)
	if _sees:
		_fight()
	elif known_for <= 0.0 or _path.size() > _step:
		_wants_crouch = false
		if _path.size() <= _step and _hold <= 0.0:
			_choose_goal()
	_walk(delta)
	_pose(delta)

func _look() -> void:
	var you := battle.player.head_position()
	var saw := false
	var gap := you - eye()
	if battle.alive() and gap.length() < 80.0:
		var facing := Vector2(-sin(_heading), -cos(_heading))
		if known_for > 0.0 or facing.dot(Vector2(gap.x, gap.z).normalized()) > 0.2:
			saw = battle.clear_view(eye(), you) or battle.clear_view(eye(), you - Vector3.UP * 0.5)
	if saw:
		if not _sees and known_for < 5.0:
			_ready_in = maxf(_ready_in, randf_range(0.7, 1.2) + gap.length() * 0.008 - skill * 0.3)
		known = you
		known_for = 7.0
	_sees = saw

func _fight() -> void:
	if _path.size() > _step and _burst == 0:
		if _hold > 0.0 or _ready_in > 0.0:
			return
	if _ready_in > 0.0:
		return
	if _burst == 0:
		_burst = randi_range(2, 4)
		_wants_crouch = false
		_hold = 0.6
	_burst -= 1
	_shoot()
	if _burst > 0:
		_ready_in = 0.13
		return
	_ready_in = randf_range(1.2, 2.4) - skill * 0.5
	# Between bursts: slip behind something, press on, or duck where it stands.
	var choice := randf()
	if choice < 0.45:
		_take_cover()
	elif choice < 0.75:
		_go(goal)
		_hold = 0.0
	else:
		_path.clear()
		_wants_crouch = true

func _shoot() -> void:
	var from := _model.to_global(Vector3(0.10, 1.36, -0.75))
	# Never from inside a wall it's standing against
	if not battle.clear_view(eye(), from):
		return
	var at := known - Vector3.UP * randf_range(0.0, 0.5)
	var spread := deg_to_rad(lerpf(1.6, 0.9, skill))
	var way := (at - from).normalized()
	way = way.rotated(Vector3.UP, randfn(0.0, spread)).rotated(way.cross(Vector3.UP).normalized(), randfn(0.0, spread * 0.7))
	Shots.fire_enemy(from, way)

func _take_cover() -> void:
	var you := battle.player.head_position()
	for i in 10:
		var cell := (flat() + Vector2.from_angle(randf() * TAU) * randf_range(2.0, 9.0)).round()
		if not battle.village.is_free(cell):
			continue
		var low := Vector3(cell.x, 0.8, cell.y)
		if not battle.clear_view(low, you) and battle.clear_view(low + Vector3.UP * 0.8, you):
			_go(cell)
			_wants_crouch = true
			return
	_wants_crouch = true

func _choose_goal() -> void:
	if battle.hunting:
		var you := battle.player.head_position()
		goal = Vector2(you.x, you.z)
	else:
		goal = Vector2.from_angle(randf() * TAU) * randf_range(3.5, Battle.ZONE_RADIUS - 2.0)
	_go(goal)
	_hold = 0.0

func _go(to: Vector2) -> void:
	_path = battle.village.path(flat(), to)
	_step = 1

func _walk(delta: float) -> void:
	if _path.size() <= _step or _hold > 0.0:
		_stride = lerpf(_stride, 0.0, delta * 10.0)
		return
	var here := flat()
	var to := _path[_step] - here
	var speed := 2.0 if _sees else 3.4
	if to.length() < speed * delta + 0.05:
		_step += 1
		if _path.size() <= _step:
			_hold = randf_range(2.0, 5.0)
			return
	var move := to.normalized() * speed
	for other in get_tree().get_nodes_in_group("soldiers"):
		if other != self and other.up:
			var apart: Vector2 = here - other.flat()
			if apart.length() < 0.8:
				move += (apart.normalized() if apart.length() > 0.01 else Vector2.from_angle(randf() * TAU)) * 1.2
	here = battle.village.push(here + move * delta, 0.3)
	global_position = Vector3(here.x, 0, here.y)
	_stride += delta * speed * 2.6
	if not _sees and known_for <= 0.0:
		_turn_to(to, delta)

func _turn_to(way: Vector2, delta: float) -> void:
	if way.length() > 0.05:
		_heading = lerp_angle(_heading, atan2(-way.x, -way.y), 1.0 - exp(-7.0 * delta))

func _pose(delta: float) -> void:
	var moving := _path.size() > _step and _hold <= 0.0
	_crouch = move_toward(_crouch, 1.0 if _wants_crouch and not moving else 0.0, delta * 4.0)
	_model.rotation.y = _heading
	_model.position.y = -0.5 * _crouch
	var swing := sin(_stride) * 0.6 if moving else 0.0
	_legs[0].rotation.x = lerpf(swing, 1.15, _crouch)
	_legs[1].rotation.x = lerpf(-swing, -0.75, _crouch)
	_head_shape.position.y = 1.66 - 0.5 * _crouch
	_body_shape.position.y = 0.75 - 0.25 * _crouch
	(_body_shape.shape as BoxShape3D).size.y = 1.5 - 0.5 * _crouch

## For aim help: the closest part of it to where a shot along [direction] would pass.
func nearest_hit(from: Vector3, direction: Vector3) -> Vector3:
	var middle := global_position + Vector3.UP * (1.2 - _crouch * 0.4)
	var pass_by := from + direction * maxf(0.0, (middle - from).dot(direction))
	var side := Vector3(pass_by.x - middle.x, 0, pass_by.z - middle.z).limit_length(0.17)
	return Vector3(middle.x + side.x, clampf(pass_by.y, 0.25, 1.72 - _crouch * 0.5), middle.z + side.z)

func shot(at: Vector3, _distance: float, damage := 35.0) -> void:
	if not up:
		return
	var head := at.y > _head_shape.global_position.y - 0.17
	health -= 200.0 if head else damage
	known = battle.player.head_position()
	known_for = 7.0
	Sfx.play("thud", at, 2.0)
	if health > 0.0:
		_burst = 0
		_ready_in = maxf(_ready_in, 0.5)
		return
	up = false
	remove_from_group("targets")
	remove_from_group("soldiers")
	_head_shape.set_deferred("disabled", true)
	_body_shape.set_deferred("disabled", true)
	battle.knocked_out(self, at, head)
	var tween := create_tween()
	tween.tween_property(_model, "rotation:x", (PI / 2.0) * (1.0 if randf() < 0.7 else -1.0), 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(_model, "position:y", 0.16, 0.45)
	tween.tween_interval(3.5)
	tween.tween_property(_model, "position:y", -0.6, 0.8)
	tween.tween_callback(queue_free)
