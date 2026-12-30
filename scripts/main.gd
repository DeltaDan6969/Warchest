extends Node3D
## The shooting range: lanes, steel plates, a moving target, the 30-second drill and the shop.

const DRILL_SECONDS := 30.0
var player := Player.new()
var guns := {}
var parts := {}
var popups: Array[Target] = []
var mover: Target
var drill_left := 0.0
var drill_earned := 0
var _drill_wait := 0.0
var _drill_ready := 0.0
var _fired_before := 0
var _hits_before := 0
var _score := Label3D.new()
var _drill_text := Label3D.new()
var _tags := {}
var _button: MeshInstance3D
var _button_down := false
var _time := 0.0

const COUNTER := {
	"pistol": Vector3(0.42, 1.09, 0.32),
	"rifle": Vector3(-0.75, 1.06, 0.3),
}
const BUTTON := Vector3(0.0, 1.04, 0.36)

func _ready() -> void:
	_start_vr()
	_build_room()
	_build_targets()
	player.position = Vector3(0.1, 0, 1.35)
	add_child(player)
	_build_shop()
	Bank.changed.connect(_refresh)
	_refresh()

func _start_vr() -> void:
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		var rates: Array = xr.get_available_display_refresh_rates()
		if rates.has(90.0):
			xr.display_refresh_rate = 90.0

# --- Room ---

func _text(words: String, at: Vector3, size: float, color := Color.WHITE, turn := 0.0, label := Label3D.new()) -> Label3D:
	label.text = words
	label.font_size = 48
	label.outline_size = 8
	label.pixel_size = size / 48.0
	label.modulate = color
	label.position = at
	label.rotation_degrees.y = turn
	add_child(label)
	return label

func _solid(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child(body)

func _build_room() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.82, 0.95)
	env.ambient_light_energy = 1.0
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62, 28, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 0.9
	add_child(sun)

	var concrete := Color(0.42, 0.43, 0.45)
	var wall := Color(0.30, 0.33, 0.37)
	var s := Shape.new()
	s.box(Vector3(0, -0.05, -24.5), Vector3(9, 0.1, 60), concrete)
	s.box(Vector3(-4.55, 1.7, -24.5), Vector3(0.1, 3.5, 60), wall)
	s.box(Vector3(4.55, 1.7, -24.5), Vector3(0.1, 3.5, 60), wall)
	s.box(Vector3(0, 1.7, -54.5), Vector3(9, 3.5, 0.1), Color(0.24, 0.20, 0.16))
	s.box(Vector3(0, 1.7, 5.5), Vector3(9, 3.5, 0.1), wall)
	s.box(Vector3(0, 3.45, -24.5), Vector3(9, 0.1, 60), Color(0.20, 0.21, 0.23))
	for x in [-4.49, 4.49]:
		s.box(Vector3(x, 0.55, -24.5), Vector3(0.03, 0.12, 60), Color(0.85, 0.55, 0.12))
	for z in [-10, -25, -50]:
		s.box(Vector3(0, 0.003, z + 0.5), Vector3(8.8, 0.006, 0.08), Color(0.85, 0.75, 0.2))
	for i in 9:                                           # beams, so the distance reads
		s.box(Vector3(0, 3.3, -3.0 - i * 6.0), Vector3(9, 0.2, 0.15), Color(0.14, 0.15, 0.17))
	# Counter
	s.box(Vector3(0, 0.98, 0.3), Vector3(5.0, 0.05, 0.5), Color(0.20, 0.16, 0.12))
	s.box(Vector3(0, 0.48, 0.2), Vector3(5.0, 0.96, 0.12), Color(0.23, 0.25, 0.28))
	s.box(Vector3(0.42, 1.0, 0.32), Vector3(0.3, 0.012, 0.34), Color(0.09, 0.10, 0.11))
	s.box(Vector3(-0.75, 1.0, 0.3), Vector3(0.24, 0.012, 0.48), Color(0.09, 0.10, 0.11))
	# Shop: a bench and a backboard on the right-hand wall
	s.box(Vector3(3.95, 0.92, 2.2), Vector3(0.75, 0.05, 2.4), Color(0.20, 0.16, 0.12))
	s.box(Vector3(4.2, 0.45, 2.2), Vector3(0.2, 0.9, 2.3), Color(0.23, 0.25, 0.28))
	s.box(Vector3(4.46, 1.75, 2.2), Vector3(0.06, 1.5, 2.4), Color(0.11, 0.13, 0.15))
	for z in [1.45, 2.05]:
		s.box(Vector3(3.8, 0.96, z), Vector3(0.24, 0.03, 0.26), Color(0.09, 0.10, 0.11))
	for z in [2.62, 3.0]:                                  # rifle stand
		s.box(Vector3(3.85, 1.0, z), Vector3(0.03, 0.13, 0.03), Color(0.09, 0.10, 0.11))
	add_child(s.node("Room"))

	var lamps := Shape.new()
	for i in 10:
		lamps.box(Vector3(0, 3.38, 2.5 - i * 6.0), Vector3(3.2, 0.04, 0.35), Color(0.95, 0.97, 1.0))
	var glow := lamps.node("Lamps")
	var bright := StandardMaterial3D.new()
	bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bright.albedo_color = Color(0.95, 0.97, 1.0)
	glow.material_override = bright
	add_child(glow)

	_solid(Vector3(0, -0.5, -24.5), Vector3(9, 1, 60))
	_solid(Vector3(0, 3.9, -24.5), Vector3(9, 1, 60))
	_solid(Vector3(-5, 1.7, -24.5), Vector3(1, 4, 60))
	_solid(Vector3(5, 1.7, -24.5), Vector3(1, 4, 60))
	_solid(Vector3(0, 1.7, -55), Vector3(9, 4, 1))
	_solid(Vector3(0, 1.7, 6), Vector3(9, 4, 1))
	_solid(Vector3(0, 0.98, 0.3), Vector3(5.0, 0.05, 0.5))
	_solid(Vector3(0, 0.48, 0.2), Vector3(5.0, 0.96, 0.12))

	_text("", Vector3(0, 2.85, -2.2), 0.24, Color(0.5, 1.0, 0.55), 0.0, _score)
	_text("", Vector3(0, 2.55, -2.2), 0.13, Color(1.0, 0.85, 0.3), 0.0, _drill_text)
	var help := _text("HOW IT WORKS\n\nAim: line up the dots, put the green one on the target\nGrip: pick up and hold a gun\nTrigger: shoot\nOther hand on the front of the gun: steadier\n\nA or X: drop the magazine\nReach to your belt and grip: new magazine\nPush it into the gun\nPull the slide back, or press B or Y\nB or Y on the rifle: auto or single\n\nAttachments: hold one against the gun to fit it\nTo take it off, hold the trigger, then grip it\n\nAim feels off? Press the stick in on your gun hand\nLeft stick: walk     Right stick: turn", Vector3(-4.44, 1.75, 3.05), 0.072, Color.WHITE, 90.0)
	var board := Shape.new().box(Vector3(0.95, 0, -0.03), Vector3(2.15, 1.75, 0.03), Color(0.07, 0.09, 0.11)).node("HelpBoard")
	help.add_child(board)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for sign in [["10 m", -2.4, -10.0, 1], ["25 m  x2", -0.8, -25.0, 2], ["50 m  x3", 0.8, -50.0, 3]]:
		_text(sign[0], Vector3(sign[1], 2.0 if sign[3] < 3 else 2.05, sign[2]), 0.12 * (1 + (sign[3] - 1) * 0.8), Color(1.0, 0.85, 0.4))

# --- Targets ---

func _build_targets() -> void:
	var frames := Shape.new()
	for lane in [[-2.4, -10.0, 1], [-0.8, -25.0, 2], [0.8, -50.0, 3]]:
		var target := Target.create(Target.Kind.PAPER, lane[2])
		target.position = Vector3(lane[0], 1.45, lane[1])
		add_child(target)
		for x in [-0.27, 0.27]:
			frames.box(Vector3(lane[0] + x, 0.92, lane[1] - 0.03), Vector3(0.03, 1.84, 0.03), Color(0.35, 0.26, 0.17))
	for i in 5:
		var plate := Target.create(Target.Kind.STEEL)
		plate.position = Vector3(2.1 + i * 0.45, 1.35, -14)
		add_child(plate)
	frames.box(Vector3(3.0, 1.1, -14.05), Vector3(2.3, 0.05, 0.05), Color(0.2, 0.2, 0.22))
	for x in [1.95, 4.05]:
		frames.box(Vector3(x, 0.55, -14.05), Vector3(0.05, 1.1, 0.05), Color(0.2, 0.2, 0.22))
	frames.box(Vector3(0, 2.95, -30), Vector3(7.6, 0.05, 0.05), Color(0.2, 0.2, 0.22))
	add_child(frames.node("Frames"))

	mover = Target.create(Target.Kind.STEEL, 4)
	mover.scale = Vector3.ONE * 1.6
	mover.position = Vector3(0, 2.45, -30)
	add_child(mover)
	_text("MOVING TARGET  $40", Vector3(-3.0, 2.72, -29.9), 0.16, Color(1.0, 0.85, 0.4))

	# Placed so none hides behind another target when you stand near the middle.
	var boxes := Shape.new()
	for spot in [[-2.0, -7.0], [-1.8, -9.0], [1.1, -8.0], [2.7, -13.0], [0.5, -16.0], [-1.5, -17.0], [-1.1, -19.0], [-2.4, -20.0]]:
		boxes.box(Vector3(spot[0], 0.28, spot[1] + 0.06), Vector3(0.6, 0.56, 0.06), Color(0.16, 0.17, 0.19))
		var hinge := Node3D.new()
		hinge.position = Vector3(spot[0], 0.55, spot[1])
		add_child(hinge)
		var target := Target.create(Target.Kind.POPUP)
		target.hinge = hinge
		target.position.y = 0.6
		hinge.add_child(target)
		hinge.rotation.x = -PI / 2.0
		target.fall()
		target.scored.connect(func(amount): drill_earned += amount)
		popups.append(target)
	add_child(boxes.node("PopupBoxes"))

# --- Shop ---

func _build_shop() -> void:
	_text("SHOP", Vector3(4.41, 2.33, 2.2), 0.2, Color(1.0, 0.85, 0.3), -90.0)
	_text("Pick something up to buy it", Vector3(4.41, 2.15, 2.2), 0.07, Color.WHITE, -90.0)
	var facing := Basis(Vector3.UP, -PI / 2.0)
	var places := {
		"red_dot": Transform3D(facing, Vector3(3.8, 0.985, 1.45)),
		"suppressor": Transform3D(Basis.IDENTITY, Vector3(3.8, 1.0, 2.13)),
		"rifle": Transform3D(Basis.IDENTITY, Vector3(3.85, 1.03, 2.98)),
	}
	for id in Catalog.GUNS:
		var at := Transform3D(Basis.IDENTITY, COUNTER[id])
		var gun := Weapon.create(id, at if Bank.owns(id) else places[id])
		guns[id] = gun
		add_child(gun)
	for id in Catalog.PARTS:
		var part := Part.create(id, places[id])
		parts[id] = part
		part.add_to_group("parts")
		add_child(part)
		part.global_transform = part.home
	for gun in Bank.fitted:
		for slot in Bank.fitted[gun]:
			guns[gun].fit(parts[Bank.fitted[gun][slot]], true)
	for id in places:
		var spot: Vector3 = places[id].origin
		if id == "rifle":
			spot.z -= 0.13
		_tags[id] = _text("", Vector3(4.41, 1.55, spot.z), 0.075, Color.WHITE, -90.0)

	_button = MeshInstance3D.new()
	_button.mesh = Shape.new().tube(Vector3.ZERO, 0.05, 0.05, Color(0.85, 0.12, 0.10), 1, 20).mesh()
	_button.position = BUTTON
	add_child(_button)
	_text("30-SECOND DRILL", BUTTON + Vector3(0, 0.1, -0.12), 0.035, Color(1.0, 0.85, 0.3))

func _refresh() -> void:
	_score.text = "$%d" % Bank.cash
	for id in _tags:
		var info := Catalog.info(id)
		if Bank.owns(id):
			_tags[id].text = "%s\nOWNED" % info.name
			_tags[id].modulate = Color(0.6, 0.7, 0.75)
		else:
			_tags[id].text = "%s\n$%d" % [info.name, info.price]
			_tags[id].modulate = Color(0.5, 1.0, 0.55) if Bank.cash >= info.price else Color(1.0, 0.6, 0.5)
	for id in guns:
		if Bank.owns(id):
			guns[id].home = Transform3D(Basis.IDENTITY, COUNTER[id])
	if drill_left <= 0.0 and _drill_ready <= 0.0:
		_drill_text.text = "Best drill: $%d" % Bank.best_drill if Bank.best_drill > 0 else "Press the red button to start a drill"

# --- Drill ---

func start_drill() -> void:
	if drill_left > 0.0 or _drill_ready > 0.0:
		return
	_drill_ready = 3.0
	Sfx.play("click", BUTTON)

func _run_drill(delta: float) -> void:
	if _drill_ready > 0.0:
		_drill_ready -= delta
		_drill_text.text = "Get ready… %d" % ceili(_drill_ready)
		if _drill_ready <= 0.0:
			drill_left = DRILL_SECONDS
			drill_earned = 0
			_drill_wait = 0.0
			_fired_before = Shots.fired
			_hits_before = Shots.hits
			Sfx.play("go", BUTTON, 4.0)
		return
	if drill_left <= 0.0:
		return
	drill_left -= delta
	_drill_wait -= delta
	_drill_text.text = "%d seconds   $%d" % [ceili(drill_left), drill_earned]
	var standing := popups.filter(func(t): return t.up)
	if drill_left <= 0.0:
		_end_drill(standing)
	elif standing.size() < 2 and _drill_wait <= 0.0:
		var down := popups.filter(func(t): return not t.up)
		down.pick_random().stand()
		_drill_wait = 0.45

func _end_drill(standing: Array) -> void:
	drill_left = 0.0
	for target in standing:
		target.fall()
	var fired := Shots.fired - _fired_before
	var accuracy := float(Shots.hits - _hits_before) / fired if fired > 0 else 0.0
	var bonus := int(drill_earned * accuracy * 0.5)
	if bonus > 0:
		Bank.earn(bonus)
	var best := Bank.drill_result(drill_earned + bonus)
	Sfx.play("end", BUTTON, 4.0)
	_drill_text.text = "%s$%d   Accuracy %d%%   Bonus $%d" % ["NEW BEST! " if best else "", drill_earned + bonus, roundi(accuracy * 100), bonus]

func _process(delta: float) -> void:
	_time += delta
	mover.position.x = sin(_time * 0.55) * 3.3
	_run_drill(delta)
	var pressed := false
	for hand in [player.left, player.right]:
		if hand.held == null and hand.palm_position().distance_to(BUTTON + Vector3.UP * 0.03) < 0.1:
			pressed = true
	if pressed and not _button_down:
		start_drill()
	_button_down = pressed
	_button.position.y = BUTTON.y - (0.02 if pressed else 0.0)
