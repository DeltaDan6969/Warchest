class_name Soldier extends StaticBody3D
## An enemy: heads for the square, takes cover, and shoots when it can see you.

const HEAD := 6                        # the head's place in the skeleton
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
var _heading := 0.0
var _model := Node3D.new()
var _body: Skeleton3D
var _moves := AnimationPlayer.new()
var _grip: Node3D
var _head_shape := CollisionShape3D.new()
var _body_shape := CollisionShape3D.new()
static var _looks: Array[Dictionary] = []
static var _gun: Mesh
static var _shade: Mesh

## Loads the three soldiers once. People by Microsoft Rocketbox, MIT licence: see CREDITS.md
static func _load_looks() -> void:
	for number in [1, 3, 4]:
		var paint := StandardMaterial3D.new()
		paint.albedo_texture = load("res://textures/soldier_%d.webp" % number)
		paint.roughness = 0.9
		paint.metallic_specular = 0.25
		_looks.append({"mesh": load("res://models/soldier_%d.res" % number), "paint": paint})
	_gun = _build_gun()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	quad.orientation = PlaneMesh.FACE_Y
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	fade.width = 64
	fade.height = 64
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(0.03, 0.04, 0.06, 0.6), Color(0.03, 0.04, 0.06, 0.0)])
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_texture = fade
	quad.material = dark
	_shade = quad

## Their rifle: steel with wooden furniture, simple enough to draw ten of.
static func _build_gun() -> Mesh:
	var s := Solid.new()
	var steel := Color(0.24, 0.24, 0.25)
	var wood := Color(0.50, 0.29, 0.15)
	s.profile(Models._v([-75,32, 165,32, 165,78, 150,92, -60,92, -75,80]), 0.036, steel, Solid.METAL, 0.003)
	s.profile(Models._v([-75,40, -75,80, -200,72, -290,64, -290,-46, -272,-50, -180,20]), 0.034, wood, Solid.POLYMER, 0.006)
	s.profile(Models._v([18,34, -16,34, -44,-62, -14,-68]), 0.030, wood.darkened(0.25), Solid.POLYMER, 0.005)
	s.profile(Models._v([70,36, 122,36, 132,-30, 160,-88, 186,-126, 142,-150, 108,-98, 84,-34]), 0.026, steel.darkened(0.2), Solid.METAL, 0.003)
	s.profile(Models._v([165,42, 330,46, 330,72, 165,76]), 0.040, wood, Solid.POLYMER, 0.007)
	s.tube(Vector3(0, 0.088, -0.250), 0.012, 0.190, wood, Solid.POLYMER, 2, 10)
	s.tube(Vector3(0, 0.062, -0.450), 0.0085, 0.260, steel.darkened(0.2), Solid.METAL, 2, 10)
	s.tube(Vector3(0, 0.088, -0.380), 0.007, 0.090, steel.darkened(0.2), Solid.METAL, 2, 8)
	s.tube(Vector3(0, 0.062, -0.590), 0.0125, 0.040, steel.darkened(0.3), Solid.METAL, 2, 10)
	s.profile(Models._v([500,66, 516,66, 511,108, 505,108]), 0.010, steel, Solid.METAL, 0.001)
	s.profile(Models._v([150,90, 182,90, 176,104, 152,100]), 0.018, steel, Solid.METAL, 0.001)
	s.bar(Models._v([12,34, 20,8, 62,6, 72,34]), 0.004, 0.012, steel)
	var node := s.node()
	var mesh := node.mesh
	node.free()
	return mesh

func _ready() -> void:
	if _looks.is_empty():
		_load_looks()
	collision_layer = 2
	collision_mask = 0
	add_to_group("targets")
	add_to_group("soldiers")
	add_child(_model)
	var look: Dictionary = _looks.pick_random()
	_body = load("res://models/soldier_rig.scn").instantiate()
	_body.rotation.y = PI                      # it was made facing the other way
	_model.add_child(_body)
	var skin := MeshInstance3D.new()
	skin.mesh = look.mesh
	skin.material_override = look.paint
	skin.skin = _body.create_skin_from_rest_transforms()
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(skin)
	skin.skeleton = NodePath("..")
	_grip = _body.get_node("Hand/Grip")
	var gun := MeshInstance3D.new()
	gun.mesh = _gun
	gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grip.add_child(gun)
	_model.add_child(_moves)
	_moves.root_node = NodePath("..")
	_moves.add_animation_library("", load("res://models/soldier_moves.res"))
	_moves.play("aim")
	_moves.seek(randf() * 2.0, true)
	var shade := MeshInstance3D.new()
	shade.mesh = _shade
	shade.position.y = 0.045
	add_child(shade)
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
	var from := _grip.global_transform * Vector3(0, 0.062, -0.63)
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
	if not _sees and known_for <= 0.0:
		_turn_to(to, delta)

func _turn_to(way: Vector2, delta: float) -> void:
	if way.length() > 0.05:
		_heading = lerp_angle(_heading, atan2(-way.x, -way.y), 1.0 - exp(-7.0 * delta))

func _pose(delta: float) -> void:
	var moving := _path.size() > _step and _hold <= 0.0
	_crouch = move_toward(_crouch, 1.0 if _wants_crouch and not moving else 0.0, delta * 3.5)
	_model.rotation.y = _heading
	var move := "aim"
	var pace := 1.0
	if moving:
		move = "walk" if _sees else "run"
		pace = 2.0 / 1.4 if _sees else 3.4 / 3.07         # keeps the feet from sliding
	elif _wants_crouch:
		move = "crouch"
	if _moves.current_animation != move:
		_moves.play(move, 0.28)
	_moves.speed_scale = pace
	var head := to_local(_body.global_transform * _body.get_bone_global_pose(HEAD).origin)
	_head_shape.position = head + Vector3.UP * 0.10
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
	var hit_from := (battle.player.head_position() - global_position).dot(-_model.global_basis.z)
	_moves.speed_scale = 1.0
	_moves.play("fall_back" if hit_from > 0.0 else "fall_front", 0.08)
	var tween := create_tween()
	tween.tween_interval(6.0)
	tween.tween_property(_model, "position:y", -0.6, 1.0)
	tween.tween_callback(queue_free)
