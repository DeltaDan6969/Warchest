class_name Player extends XROrigin3D
## You: head, two hands, walking with the left stick and turning with the right.

var speed := 1.8
var run_speed := 5.0
var camera := XRCamera3D.new()
var left := Hand.new()
var right := Hand.new()
## Where you can walk (x from-to, z from-to).
var area := Rect2(-3.2, 0.75, 6.3, 3.4)
## In the village: moves you out of walls. Takes and gives (x, z).
var push := Callable()
var can_run := false                    # and crouch
var running := false
var crouched := false
var frozen := false
var hurt := 0.0                         # 0 to 1: red at the edges of your view
var _down := 0.0                        # how far the crouch has lowered you
var _turned := false
var _nodded := false
var _edges := MeshInstance3D.new()
var _edge_paint := StandardMaterial3D.new()
var _narrow := 0.0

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
	_build_edges()

func head_position() -> Vector3:
	return camera.global_position

## Which way your body faces, from where you're looking.
func facing() -> Basis:
	var ahead := -camera.global_transform.basis.z
	if absf(ahead.y) > 0.85:            # looking straight up or down: use the top of your head
		ahead = camera.global_transform.basis.y * -signf(ahead.y)
	return Basis(Vector3.UP, atan2(-ahead.x, -ahead.z))

func toggle_run() -> void:
	running = can_run and not running

## Puts you at [at], facing the square, whichever way you stand in your room.
func put(at: Vector3) -> void:
	var turn := facing()
	global_transform = Transform3D(turn.inverse() * global_transform.basis, global_position)
	var head := head_position()
	global_position += Vector3(at.x - head.x, 0, at.z - head.z)
	crouched = false
	running = false

func _process(delta: float) -> void:
	var walk := left.stick()
	if walk.length() > 0.15 and not frozen:
		var pace := run_speed if running and walk.y > 0.3 else speed
		if crouched:
			pace = speed * 0.55
		_step(facing() * Vector3(walk.x, 0, -walk.y) * pace * delta)
	else:
		walk = Vector2.ZERO
		running = false
	var turn := right.stick()
	if absf(turn.x) > 0.7 and not _turned:
		_turned = true
		var pivot := head_position()
		var spin := Basis(Vector3.UP, -signf(turn.x) * PI / 4.0)
		global_transform = Transform3D(spin * global_transform.basis, pivot + spin * (global_position - pivot))
	elif absf(turn.x) < 0.4:
		_turned = false
	if can_run:
		if absf(turn.y) > 0.75 and absf(turn.x) < 0.5 and not _nodded:
			_nodded = true
			crouched = turn.y < 0.0 and not crouched
		elif absf(turn.y) < 0.4:
			_nodded = false
	var drop := move_toward(_down, 0.65 if crouched else 0.0, delta * 3.0)
	global_position.y += _down - drop
	_down = drop
	_step(Vector3.ZERO)
	left.tick()
	right.tick()
	_show_edges(delta, walk.length() * (1.4 if running else 1.0))

func _step(move: Vector3) -> void:
	var head := head_position()
	var to := Vector2(head.x + move.x, head.z + move.z)
	to = to.clamp(area.position, area.end)
	if push.is_valid():
		to = push.call(to)
	global_position += Vector3(to.x - head.x, 0, to.y - head.z)

# --- The edges of your view ---

func _build_edges() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[0.0, 0.0], [0.45, 1.0], [1.0, 1.0]]      # how far out, how dark
	for r in 2:
		for i in 24:
			var corners := []
			for c in [[r, i], [r + 1, i], [r + 1, i + 1], [r, i], [r + 1, i + 1], [r, i + 1]]:
				var open := deg_to_rad(lerpf(27.0, 100.0, rings[c[0]][0]))
				var around: float = TAU * c[1] / 24.0
				tool.set_color(Color(1, 1, 1, rings[c[0]][1]))
				tool.add_vertex(Vector3(cos(around) * sin(open), sin(around) * sin(open), -cos(open)) * 0.35)
	_edge_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_edge_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_edge_paint.vertex_color_use_as_albedo = true
	_edge_paint.no_depth_test = true
	_edge_paint.disable_fog = true
	_edge_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_edge_paint.render_priority = 100
	_edges.mesh = tool.commit()
	_edges.material_override = _edge_paint
	_edges.visible = false
	camera.add_child(_edges)

func _show_edges(delta: float, moving: float) -> void:
	_narrow = move_toward(_narrow, minf(moving, 1.0) * 0.8 if can_run and Bank.comfort else 0.0, delta * 4.0)
	var dark := maxf(_narrow, hurt)
	_edges.visible = dark > 0.02
	_edge_paint.albedo_color = Color(0.55 * hurt / maxf(dark, 0.01), 0, 0, dark)
