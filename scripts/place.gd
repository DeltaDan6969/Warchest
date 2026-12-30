class_name Place extends Node3D
## What the range and the village share: light, signs, solid blocks, buttons, the shop and your guns.

var player := Player.new()
var guns := {}
var parts := {}
var _tags := {}
var _buttons: Array[Dictionary] = []

func start_vr() -> void:
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		var rates: Array = xr.get_available_display_refresh_rates()
		if rates.has(90.0):
			xr.display_refresh_rate = 90.0

func travel(scene: String) -> void:
	Bank.save()
	Shots.clear()
	get_tree().change_scene_to_file.call_deferred(scene)

func _text(words: String, at: Vector3, size: float, color := Color.WHITE, turn := 0.0, label := Label3D.new(), parent: Node3D = self) -> Label3D:
	label.text = words
	label.font_size = 48
	label.outline_size = 8
	label.pixel_size = size / 48.0
	label.modulate = color
	label.position = at
	label.rotation_degrees.y = turn
	parent.add_child(label)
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

## A button you press with an empty hand.
func add_button(at: Vector3, words: String, color: Color, action: Callable) -> Label3D:
	var node := MeshInstance3D.new()
	node.mesh = Shape.new().tube(Vector3.ZERO, 0.05, 0.05, color, 1, 20).mesh()
	node.position = at
	add_child(node)
	_buttons.append({"node": node, "at": at, "action": action, "down": false})
	return _text(words, at + Vector3(0, 0.1, -0.12), 0.035, Color(1.0, 0.85, 0.3))

func _press_buttons() -> void:
	for button in _buttons:
		var pressed := false
		for hand in [player.left, player.right]:
			if hand.held == null and hand.palm_position().distance_to(button.at + Vector3.UP * 0.03) < 0.1:
				pressed = true
				if not button.down:
					hand.buzz(0.6, 0.05)
		if pressed and not button.down:
			Sfx.play("click", button.at)
			button.action.call()
		button.down = pressed
		button.node.position.y = button.at.y - (0.02 if pressed else 0.0)

## The shop bench. [move] shifts it from where it stands in the range.
## [kept_at] says where a gun you own is kept.
func build_shop(move: Vector3, kept_at: Dictionary) -> void:
	var shop := Node3D.new()
	shop.position = move
	add_child(shop)
	var s := Shape.new()
	s.box(Vector3(3.95, 0.92, 2.2), Vector3(0.75, 0.05, 2.4), Color(0.20, 0.16, 0.12))
	s.box(Vector3(4.2, 0.45, 2.2), Vector3(0.2, 0.9, 2.3), Color(0.23, 0.25, 0.28))
	s.box(Vector3(4.46, 1.75, 2.2), Vector3(0.06, 1.5, 2.4), Color(0.11, 0.13, 0.15))
	for z in [1.45, 2.05]:
		s.box(Vector3(3.8, 0.96, z), Vector3(0.24, 0.03, 0.26), Color(0.09, 0.10, 0.11))
	for z in [2.62, 3.0]:                                  # rifle stand
		s.box(Vector3(3.85, 1.0, z), Vector3(0.03, 0.13, 0.03), Color(0.09, 0.10, 0.11))
	for z in [2.0, 2.5]:                                   # hooks
		s.box(Vector3(4.41, 1.79, z), Vector3(0.07, 0.015, 0.015), Color(0.4, 0.42, 0.45))
	shop.add_child(s.node("Bench"))
	_text("SHOP", Vector3(4.41, 2.33, 2.2), 0.2, Color(1.0, 0.85, 0.3), -90.0, Label3D.new(), shop)
	_text("Pick something up to buy it", Vector3(4.41, 2.15, 2.2), 0.07, Color.WHITE, -90.0, Label3D.new(), shop)
	var places := {
		"red_dot": Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(3.8, 0.985, 1.45)),
		"suppressor": Transform3D(Basis.IDENTITY, Vector3(3.8, 1.0, 2.13)),
		"rifle": Transform3D(Basis.IDENTITY, Vector3(3.85, 1.03, 2.98)),
		"iws": Transform3D(Basis.IDENTITY, Vector3(4.38, 1.78, 2.38)),       # hung on the board
	}
	for id in places:
		places[id].origin += move
	for id in Catalog.GUNS:
		var gun := Weapon.create(id, kept_at[id] if Bank.owns(id) else places[id])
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
		var spot: Vector3 = places[id].origin - move
		if id == "rifle":
			spot.z -= 0.13
		_tags[id] = _text("", Vector3(4.41, 1.99 if id == "iws" else 1.55, 2.2 if id == "iws" else spot.z), 0.075, Color.WHITE, -90.0, Label3D.new(), shop)

func refresh_shop() -> void:
	for id in _tags:
		var info := Catalog.info(id)
		if Bank.owns(id):
			_tags[id].text = ("%s   OWNED" if id == "iws" else "%s\nOWNED") % info.name
			_tags[id].modulate = Color(0.6, 0.7, 0.75)
		else:
			_tags[id].text = ("%s   $%d" if id == "iws" else "%s\n$%d") % [info.name, info.price]
			_tags[id].modulate = Color(0.5, 1.0, 0.55) if Bank.cash >= info.price else Color(1.0, 0.6, 0.5)

## Adds sun, soft light from all round, and a sky that only shows up as reflections on metal.
static func light(parent: Node3D, env: Environment, background: Color) -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = background
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.82, 0.95)
	env.ambient_light_energy = 1.0
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color(0.45, 0.55, 0.7)
	look.sky_horizon_color = Color(0.85, 0.88, 0.92)
	look.ground_bottom_color = Color(0.12, 0.12, 0.13)
	look.ground_horizon_color = Color(0.5, 0.5, 0.5)
	var sky := Sky.new()
	sky.sky_material = look
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.0
	parent.add_child(sun)
