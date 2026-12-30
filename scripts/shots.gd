extends Node3D
## Bullets in flight, empty cases and floating cash text. Bullets take time to arrive and drop,
## which hardly shows on the range but will matter on a big map.

const GRAVITY := 9.81
var _bullets: Array[Dictionary] = []
var _cases: Array[Dictionary] = []
var _next_case := 0
var _tracers: Array[MeshInstance3D] = []
var _flash: MeshInstance3D
var _flash_left := 0.0
var _puffs: Array[MeshInstance3D] = []
var _next_puff := 0
## Someone fired: soldiers listen for this.
signal bang(from: Vector3, quiet: bool)
## What the soldiers' bullets can hit: has you_are() -> [head, feet height] and hit_you(from, damage).
var you: Object
var _enemy: Array[Dictionary] = []
var _enemy_tracers: Array[MeshInstance3D] = []
var fired := 0
var hits := 0

func _ready() -> void:
	var brass := Shape.new().tube(Vector3.ZERO, 0.005, 0.022, Color(0.85, 0.65, 0.25), 2, 6).mesh()
	for i in 14:
		var node := MeshInstance3D.new()
		node.mesh = brass
		node.visible = false
		add_child(node)
		_cases.append({"node": node, "life": 0.0, "velocity": Vector3.ZERO, "spin": Vector3.ZERO})
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.85, 0.45)
	for i in 12:
		var node := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.008, 0.008, 1.0)
		mesh.material = glow
		node.mesh = mesh
		node.visible = false
		add_child(node)
		_tracers.append(node)
	var red := glow.duplicate()
	red.albedo_color = Color(1.0, 0.45, 0.2)
	for i in 16:
		var node := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.018, 0.018, 1.6)
		mesh.material = red
		node.mesh = mesh
		node.visible = false
		add_child(node)
		_enemy_tracers.append(node)
	_flash = MeshInstance3D.new()
	var star := SphereMesh.new()
	star.radius = 0.035
	star.height = 0.07
	star.radial_segments = 6
	star.rings = 3
	star.material = glow
	_flash.mesh = star
	_flash.visible = false
	add_child(_flash)
	var ball := SphereMesh.new()
	ball.radius = 0.03
	ball.height = 0.06
	ball.radial_segments = 8
	ball.rings = 4
	var orange := StandardMaterial3D.new()
	orange.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orange.albedo_color = Color(1.0, 0.5, 0.1)
	ball.material = orange
	for i in 10:
		var puff := MeshInstance3D.new()
		puff.mesh = ball
		puff.visible = false
		add_child(puff)
		_puffs.append(puff)

func fire(from: Vector3, direction: Vector3, speed: float, quiet: bool, damage := 35.0) -> void:
	fired += 1
	bang.emit(from, quiet)
	_bullets.append({"at": from, "start": from, "velocity": direction * speed, "life": 2.0, "damage": damage})
	if not quiet:
		_flash.global_position = from + direction * 0.04
		_flash.rotation = Vector3(randf(), randf(), randf()) * TAU
		_flash.visible = true
		_flash_left = 0.03

## An orange puff where a miss lands, so you can see which way you were off.
func _mark(at: Vector3, far: float) -> void:
	var puff := _puffs[_next_puff]
	_next_puff = (_next_puff + 1) % _puffs.size()
	puff.global_position = at
	puff.visible = true
	puff.scale = Vector3.ONE * clampf(far / 6.0, 0.5, 6.0)
	if puff.has_meta("tween"):
		puff.get_meta("tween").kill()
	var tween := create_tween()
	tween.tween_property(puff, "scale", Vector3.ONE * 0.01, 0.7).set_ease(Tween.EASE_IN)
	tween.tween_callback(puff.hide)
	puff.set_meta("tween", tween)

func eject(from: Transform3D) -> void:
	var case := _cases[_next_case]
	_next_case = (_next_case + 1) % _cases.size()
	case.node.global_transform = from.orthonormalized()
	case.node.visible = true
	case.velocity = from.basis.orthonormalized() * Vector3(randf_range(1.2, 1.8), randf_range(1.2, 1.9), randf_range(0.1, 0.6))
	case.spin = Vector3(randf_range(5, 15), randf_range(5, 15), 0)
	case.life = 1.6

func popup(text: String, at: Vector3, color := Color(0.45, 1.0, 0.5), size := 1.0) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.outline_size = 14
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.0025 * size
	add_child(label)
	label.global_position = at
	var tween := create_tween().set_parallel()
	tween.tween_property(label, "global_position", at + Vector3.UP * 0.25 * size, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.4).set_delay(0.5)
	tween.chain().tween_callback(label.queue_free)

## A soldier's shot. It's slower than yours, so you can see it coming.
func fire_enemy(from: Vector3, direction: Vector3) -> void:
	_enemy.append({"at": from, "velocity": direction * 150.0, "life": 1.2, "near": false})
	Sfx.play("enemy", from, 6.0)

func clear() -> void:
	_bullets.clear()
	_enemy.clear()
	you = null
	for node in _puffs + _tracers + _enemy_tracers:
		node.visible = false

## Windows break and the bullet carries on.
func _through_glass(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> void:
	for again in 2:
		var pane := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Glass.LAYER))
		if not pane:
			return
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, pane.position, 1))
		if wall:
			return
		pane.collider.get_parent().smash(pane.shape, pane.position, (to - from).normalized())
		from = pane.position + (to - from).normalized() * 0.01

func _move_enemy(delta: float, space: PhysicsDirectSpaceState3D) -> void:
	for i in range(_enemy.size() - 1, -1, -1):
		var bullet := _enemy[i]
		var to: Vector3 = bullet.at + bullet.velocity * delta
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(bullet.at, to, 1))
		var end: Vector3 = wall.position if wall else to
		_through_glass(space, bullet.at, end)
		bullet.life -= delta
		if you:
			var body: Array = you.you_are()
			var close := Geometry3D.get_closest_points_between_segments(bullet.at, end, body[0], body[1])
			var gap := close[0].distance_to(close[1])
			if gap < 0.19:
				you.hit_you(bullet.at - bullet.velocity.normalized() * 10.0)
				_enemy.remove_at(i)
				continue
			if gap < 1.3 and not bullet.near:
				bullet.near = true
				Sfx.play("whizz", close[0], 0.0)
		if wall:
			_mark(wall.position + wall.normal * 0.02, 4.0)
		if wall or bullet.life <= 0.0:
			_enemy.remove_at(i)
		else:
			bullet.at = to

func _physics_process(delta: float) -> void:
	_move_enemy(delta, get_world_3d().direct_space_state)
	var space := get_world_3d().direct_space_state
	for i in range(_bullets.size() - 1, -1, -1):
		var bullet := _bullets[i]
		bullet.velocity += Vector3.DOWN * GRAVITY * delta
		var to: Vector3 = bullet.at + bullet.velocity * delta
		_through_glass(space, bullet.at, to)
		var query := PhysicsRayQueryParameters3D.create(bullet.at, to, 3)
		var hit := space.intersect_ray(query)
		bullet.life -= delta
		if hit:
			if hit.collider.has_method("shot"):
				hits += 1
				hit.collider.shot(hit.position, bullet.start.distance_to(hit.position), bullet.damage)
			else:
				_mark(hit.position + hit.normal * 0.02, bullet.start.distance_to(hit.position))
			_bullets.remove_at(i)
		elif bullet.life <= 0.0:
			_bullets.remove_at(i)
		else:
			bullet.at = to

func _process(delta: float) -> void:
	for i in _tracers.size():
		var show: bool = i < _bullets.size() and _bullets[i].at.distance_to(_bullets[i].start) > 2.0
		_tracers[i].visible = show
		if show:
			_tracers[i].look_at_from_position(_bullets[i].at, _bullets[i].at + _bullets[i].velocity)
	for i in _enemy_tracers.size():
		var show: bool = i < _enemy.size() and _enemy[i].life < 1.19
		_enemy_tracers[i].visible = show
		if show:
			_enemy_tracers[i].look_at_from_position(_enemy[i].at, _enemy[i].at + _enemy[i].velocity)
	if _flash_left > 0.0:
		_flash_left -= delta
		_flash.visible = _flash_left > 0.0
	for case in _cases:
		if case.life <= 0.0:
			continue
		case.life -= delta
		case.velocity += Vector3.DOWN * GRAVITY * delta
		case.node.global_position += case.velocity * delta
		case.node.rotation += case.spin * delta
		if case.node.global_position.y < 0.01:
			case.node.global_position.y = 0.01
			case.velocity = Vector3(case.velocity.x * 0.4, absf(case.velocity.y) * 0.3, case.velocity.z * 0.4)
			case.spin *= 0.4
		if case.life <= 0.0:
			case.node.visible = false
