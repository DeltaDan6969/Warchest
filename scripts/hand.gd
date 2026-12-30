class_name Hand extends Node3D
## One controller. Squeeze the grip to hold things, pull the trigger to shoot.

const REACH := 0.17
## Extra lines on your wrist: health and what to do.
static var status := ""
var right := true
var other: Hand
var player: Node3D
## Set by the tests, which move the hands themselves.
var manual := false
var manual_stick := Vector2.ZERO
var tuning := false                 # the stick is tilting the aim
var trigger := 0.0
var grip := 0.0
var held: Node3D                    # Weapon, Part or Magazine
var helping: Weapon                 # a gun in the other hand that this one supports or racks
var racking := false
var _aim := XRController3D.new()
var _palm := XRController3D.new()
var _open: MeshInstance3D
var _closed: MeshInstance3D
var _label := Label3D.new()
var _gripping := false
var _bottom := false
var _top := false
var _click := false

func setup(is_right: bool, owner_player: Node3D) -> void:
	right = is_right
	player = owner_player
	name = "RightHand" if right else "LeftHand"

func _ready() -> void:
	for controller in [_aim, _palm]:
		controller.tracker = "right_hand" if right else "left_hand"
		controller.pose = "aim" if controller == _aim else "grip"
		add_child(controller)
	_open = Models.hand(right, false).node("Open")
	_closed = Models.hand(right, true).node("Closed")
	add_child(_open)
	add_child(_closed)
	_label.font_size = 40
	_label.outline_size = 10
	_label.pixel_size = 0.0006
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_label)

func aim_transform() -> Transform3D:
	var tilt: Vector2 = Bank.aim[side()]
	var turn := Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(tilt.y), 0))
	return Transform3D(_aim.global_transform.basis.orthonormalized() * turn, _palm.global_position)

func side() -> String:
	return "right" if right else "left"

func palm_position() -> Vector3:
	return _palm.global_position

func place(at: Transform3D) -> void:
	_aim.global_transform = at
	_palm.global_transform = at

func stick() -> Vector2:
	return Vector2.ZERO if tuning else _raw_stick()

func _raw_stick() -> Vector2:
	return manual_stick if manual else _palm.get_vector2("primary")

func buzz(strength: float, seconds: float) -> void:
	_palm.trigger_haptic_pulse("haptic", 0.0, strength, seconds, 0.0)

func tick() -> void:
	if not manual:
		trigger = _palm.get_float("trigger")
		grip = _palm.get_float("grip")
		var bottom := _palm.is_button_pressed("ax_button")
		var top := _palm.is_button_pressed("by_button")
		if bottom and not _bottom:
			press_bottom()
		if top and not _top:
			press_top()
		var click := _palm.is_button_pressed("primary_click")
		if click and not _click:
			press_stick()
		_click = click
		_bottom = bottom
		_top = top
	var gripping := grip > (0.35 if _gripping else 0.6)
	if gripping and not _gripping:
		_gripping = true
		_grab()
	elif not gripping and _gripping:
		_gripping = false
		let_go()
	if tuning:
		_tune()
	var shown := aim_transform()
	_open.global_transform = shown
	_closed.global_transform = shown
	_open.visible = not _gripping
	_closed.visible = _gripping
	_show_label(shown)

func _show_label(at: Transform3D) -> void:
	_label.global_position = at * Vector3(0, 0.0, 0.13) + Vector3.UP * 0.05
	if held is Weapon:
		_label.text = "%d%s" % [held.rounds, " +1" if held.chambered else ""] if held.has_mag else "No mag"
		_label.modulate = Color(1, 0.4, 0.3) if not held.chambered else Color.WHITE
	else:
		_label.text = "$%d%s" % [Bank.cash, status]
		_label.modulate = Color(0.5, 1.0, 0.55)

## Stick pressed in while holding a gun: tilt the aim until it feels right.
func press_stick() -> void:
	if tuning:
		_end_tuning()
	elif held is Weapon:
		tuning = true
		held.show_laser(true)
		buzz(0.4, 0.05)
	elif not right:
		player.toggle_run()

func _end_tuning() -> void:
	tuning = false
	if held is Weapon:
		held.show_laser(false)
	Bank.save()
	Sfx.play("attach", palm_position())
	buzz(0.4, 0.05)

func _tune() -> void:
	var push := _raw_stick()
	# One direction at a time, so a slightly crooked push doesn't change both.
	if absf(push.y) >= absf(push.x):
		push.x = 0.0
	else:
		push.y = 0.0
	if push.length() < 0.2:
		return
	var step := push * push.length() * 14.0 * minf(get_process_delta_time(), 0.05)
	_set_tilt(Bank.aim[side()] + Vector2(step.y, -step.x))

func _set_tilt(tilt: Vector2) -> void:
	Bank.aim[side()] = tilt.clampf(-Bank.AIM_LIMIT, Bank.AIM_LIMIT)
	if held is Weapon and held.support:
		held.remember_support()

func press_bottom() -> void:
	if tuning:
		_set_tilt(Vector2.ZERO)
	elif held is Weapon:
		held.eject_mag()

func press_top() -> void:
	if tuning:
		Bank.aim_help = not Bank.aim_help
		buzz(0.3, 0.04)
	elif held is Weapon:
		held.press_top_button()

func _grab() -> void:
	var here := palm_position()
	var gun: Weapon = other.held as Weapon
	# Trigger first, then grip: takes an attachment off the gun in your other hand.
	if gun and trigger > 0.5:
		for part in gun.parts.values():
			if part.grab_point().distance_to(here) < REACH:
				gun.take_off(part)
				_hold(part)
				return
	# An empty gun in the other hand: you're after a magazine, not the holster next to it.
	if gun and not gun.has_mag and _at_belt(here):
		_take_mag(gun)
		return
	var best: Node3D = null
	var gap := REACH
	for node in get_tree().get_nodes_in_group("weapons") + get_tree().get_nodes_in_group("parts"):
		if node.hand or (node is Part and node.weapon):
			continue
		var d: float = node.grab_point().distance_to(here)
		if d < gap:
			gap = d
			best = node
	if gun:
		var to_slide := gun.slide_point().distance_to(here)
		var to_support := gun.support_point().distance_to(here)
		if minf(to_slide, to_support) < minf(gap, 0.13):
			helping = gun
			racking = to_slide < to_support
			if racking:
				gun.start_rack(self)
			else:
				gun.support = self
				gun.remember_support()
			buzz(0.2, 0.02)
			return
	if best:
		if not Bank.owns(best.id) and not _buy(best):
			return
		_hold(best)
		return
	if gun and _at_belt(here):
		_take_mag(gun)

func _take_mag(gun: Weapon) -> void:
	var mag := Magazine.create(gun.id)
	player.get_parent().add_child(mag)
	mag.global_position = palm_position()
	_hold(mag)

func _at_belt(here: Vector3) -> bool:
	var head: Vector3 = player.head_position()
	var flat := Vector2(here.x - head.x, here.z - head.z).length()
	return here.y < head.y - 0.42 and here.y > head.y - 1.0 and flat < 0.42

func _buy(item: Node3D) -> bool:
	var at := item.grab_point() + Vector3.UP * 0.12 as Vector3
	if Bank.buy(item.id):
		Sfx.play("cash", at)
		Shots.popup("%s UNLOCKED" % String(item.spec.name).to_upper(), at, Color(1.0, 0.85, 0.3), 0.5)
		buzz(0.7, 0.15)
		return true
	Sfx.play("no", at)
	Shots.popup("You need $%d more" % (item.spec.price - Bank.cash), at, Color(1.0, 0.45, 0.35), 0.4)
	buzz(0.3, 0.1)
	return false

func _hold(item: Node3D) -> void:
	held = item
	item.hand = self
	buzz(0.3, 0.03)

func let_go() -> void:
	if tuning:
		_end_tuning()
	if helping:
		if racking:
			helping.end_rack()
		else:
			helping.support = null
	elif held is Weapon:
		held.release()
	elif held is Part:
		held.hand = null
		held.armed = true
	elif held is Magazine:
		Magazine.drop(held.gun_id, held.global_transform, player.get_parent())
		held.queue_free()
	clear()

func clear() -> void:
	held = null
	helping = null
	racking = false
