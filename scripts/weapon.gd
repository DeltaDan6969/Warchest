class_name Weapon extends Node3D
## A gun you work by hand: magazine, slide, trigger, recoil and attachments.

const SNAP_HOME := 10.0
const HELP_DEGREES := 1.2          # how near a miss has to be for aim help
const TRIGGER_LOOK_BACK := 0.05    # seconds: pulling the trigger nudges your aim, so use the aim from just before
var id := ""
var spec := {}
var home := Transform3D.IDENTITY
var hand: Hand                      # the hand on the grip
var support: Hand                   # the other hand, steadying it
var racker: Hand                    # the hand pulling the slide
var parts := {}                     # slot -> Part
var has_mag := true
var rounds := 0                     # in the magazine
var chambered := true
var locked_back := false
var auto := false
var _slide_node: Node3D
var _mag_node: Node3D
var _slide := 0.0                   # 0 closed, 1 fully back
var _rack_from := 0.0
var _rack_done := false
var _trigger_down := false
var _cooldown := 0.0
var _climb := 0.0
var _climb_speed := 0.0
var _sway := 0.0
var _back := 0.0
var _support_line := Vector3.FORWARD  # where the other hand was when it took hold, seen from the gun
## On the range a gun you put down is loaded for you. In the village it stays as you left it.
static var keep_ready := true
## Carried on your body: it sticks to [home] once it gets there.
var worn := false
var _left_at := Transform3D.IDENTITY
var _away := 0.0
var _steady := Basis.IDENTITY         # your aim with the hand shake taken out
var _history: Array[Dictionary] = []  # where the gun pointed over the last moments
var _laser: MeshInstance3D
var _tips: Label3D

static func create(gun_id: String, at: Transform3D) -> Weapon:
	var gun := Weapon.new()
	gun.id = gun_id
	gun.name = gun_id
	gun.spec = Catalog.GUNS[gun_id]
	gun.home = at
	gun.rounds = gun.spec.mag_size
	gun.auto = gun.spec.auto
	return gun

func _ready() -> void:
	add_to_group("weapons")
	add_child(Models.body(id))
	_slide_node = Models.slide(id)
	add_child(_slide_node)
	(_slide_node if id == "pistol" else self).add_child(Models.sights(id))
	_mag_node = Models.magazine(id)
	_mag_node.position = spec.well + (Vector3(0, 0.095, -0.040) if id == "pistol" else Vector3(0, 0.02, 0))
	add_child(_mag_node)
	global_transform = home

# --- Positions ---

func grab_point() -> Vector3:
	return global_position

func slide_point() -> Vector3:
	return to_global(spec.slide + Vector3(0, 0, _slide * spec.slide_travel))

func support_point() -> Vector3:
	return to_global(spec.support)

func mount_transform(slot: String) -> Transform3D:
	var local := Transform3D(Basis.IDENTITY, spec[slot])
	if slot == "optic" and spec.optic_on_slide:
		local.origin.z += _slide * spec.slide_travel
	return global_transform * local

func muzzle_point() -> Vector3:
	return spec.muzzle + (Vector3(0, 0, -0.165) if parts.has("muzzle") else Vector3.ZERO)

## The bullet meets your line of sight at whatever you're aiming at, up to 60 m. Past that it drops.
func shot_direction(gun := global_transform) -> Vector3:
	var height: float = spec.optic.y + Models.LENS_HEIGHT if parts.has("optic") else spec.iron_height
	var eye := gun * Vector3(0, height, 0)
	var ahead := -gun.basis.z
	var reach: float = spec.zero
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + ahead * 60.0, 3))
	if hit:
		reach = maxf(3.0, eye.distance_to(hit.position))
	return _toward(eye + ahead * reach, gun * muzzle_point())

## The way to shoot from [from] to land on [spot], allowing for the drop.
func _toward(spot: Vector3, from: Vector3) -> Vector3:
	var time: float = from.distance_to(spot) / spec.speed
	return (spot + Vector3.UP * 0.5 * Shots.GRAVITY * time * time - from).normalized()

## A near miss bends to the edge of the closest target. A shot that's already on isn't changed.
func _helped(direction: Vector3) -> Vector3:
	var from := to_global(muzzle_point())
	var best := deg_to_rad(HELP_DEGREES)
	var result := direction
	for target in get_tree().get_nodes_in_group("targets"):
		if not target.up:
			continue
		var spot: Vector3 = target.nearest_hit(from, direction)
		var exact := _toward(spot, from)
		var gap := direction.angle_to(exact)
		if gap >= best:
			continue
		var seen := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + (spot - from) * 1.05, 3))
		if seen and seen.collider == target:
			best = gap
			result = exact
	return result

## Keeps the gun pointing where it was when the other hand takes hold, instead of swinging it.
func remember_support() -> void:
	_support_line = (hand.aim_transform().basis.inverse() * (support.palm_position() - hand.palm_position())).normalized()

## While you adjust the aim: a red line to where the shot will land.
func show_laser(on: bool) -> void:
	if _laser == null:
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(1.0, 0.15, 0.1)
		var line := BoxMesh.new()
		line.size = Vector3(0.004, 0.004, 1.0)
		line.material = glow
		_laser = MeshInstance3D.new()
		_laser.mesh = line
		_laser.top_level = true
		add_child(_laser)
		_tips = Label3D.new()
		_tips.font_size = 40
		_tips.outline_size = 10
		_tips.pixel_size = 0.0006
		_tips.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tips.position = Vector3(0, 0.3, -0.25)
		add_child(_tips)
	_laser.visible = on
	_tips.visible = on

func _draw_laser() -> void:
	var from := to_global(muzzle_point())
	var ahead := shot_direction()
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * 60.0, 3))
	var far: float = from.distance_to(hit.position) if hit else 60.0
	_laser.global_transform = Transform3D(Basis.looking_at(ahead).scaled_local(Vector3(1, 1, far)), from + ahead * far / 2.0)
	var tilt: Vector2 = Bank.aim[hand.side()]
	_tips.text = "ADJUST AIM\nStick: tilt the gun\n%s: back to normal\n%s: aim help is %s\nPress the stick in: save\n\nUp %+.1f°   Right %+.1f°" % ["A" if hand.right else "X", "B" if hand.right else "Y", "ON" if Bank.aim_help else "OFF", tilt.x, -tilt.y]

# --- Every frame ---

func _process(delta: float) -> void:
	_cooldown -= delta
	_recoil(delta)
	if hand:
		_follow_hands(delta)
		_work_slide()
		_work_trigger()
		if _laser and _laser.visible:
			_draw_laser()
	else:
		if worn:
			_away = move_toward(_away, 0.0, delta * 5.0)
			global_transform = home.interpolate_with(_left_at, _away * _away)
		else:
			global_transform = global_transform.interpolate_with(home, 1.0 - exp(-SNAP_HOME * delta))
		_slide = 0.0 if not locked_back else 1.0
	if racker == null and _cooldown < 0.0 and not locked_back:
		_slide = move_toward(_slide, 0.0, delta * 25.0)
	_slide_node.position.z = _slide * spec.slide_travel
	_mag_node.visible = has_mag

func _follow_hands(delta: float) -> void:
	var aim := hand.aim_transform().basis
	if support and spec.aim_with_support:
		var along := (support.palm_position() - hand.palm_position())
		var now: Vector3 = aim * _support_line
		if along.length() > 0.08 and along.normalized().dot(now.normalized()) > 0.3:
			aim = Basis(Quaternion(now.normalized(), along.normalized())) * aim
	# Small wobbles are smoothed a lot, real movement hardly at all.
	var apart := rad_to_deg(_steady.get_rotation_quaternion().angle_to(aim.get_rotation_quaternion()))
	if apart > 12.0:
		_steady = aim
	else:
		var speed := lerpf(12.0, 60.0, clampf(apart / 3.0, 0.0, 1.0))
		_steady = _steady.slerp(aim, 1.0 - exp(-speed * delta)).orthonormalized()
	aim = _steady * Basis.from_euler(Vector3(deg_to_rad(_climb), deg_to_rad(_sway), 0))
	global_transform = Transform3D(aim.orthonormalized(), hand.palm_position())
	global_position += global_transform.basis.z * _back
	var now := Time.get_ticks_usec() / 1000000.0
	_history.append({"at": now, "basis": global_transform.basis})
	while _history.size() > 1 and _history[1].at <= now - TRIGGER_LOOK_BACK:
		_history.pop_front()

## How the gun pointed just before the trigger was pulled.
func _before_trigger() -> Transform3D:
	var was: Basis = _history[0].basis if _history else global_transform.basis
	var moved := (-was.z).angle_to(-global_transform.basis.z)
	return Transform3D(was if moved < deg_to_rad(3.0) else global_transform.basis, global_position)

func _recoil(delta: float) -> void:
	delta = minf(delta, 0.03)       # stays steady through a dropped frame
	_climb_speed -= (_climb * 260.0 + _climb_speed * 24.0) * delta
	_climb += _climb_speed * delta
	_sway = lerpf(_sway, 0.0, 1.0 - exp(-10.0 * delta))
	_back = lerpf(_back, 0.0, 1.0 - exp(-16.0 * delta))

func _work_trigger() -> void:
	var pulled := hand.trigger > (0.3 if _trigger_down else 0.5)
	var fresh := pulled and not _trigger_down
	_trigger_down = pulled
	if not pulled or _cooldown > 0.0 or (not auto and not fresh):
		return
	if chambered and _slide < 0.3 and racker == null:
		shoot(fresh)
	elif fresh:
		Sfx.play("click", global_position)
		hand.buzz(0.15, 0.02)

func shoot(first := true) -> void:
	var quiet := parts.has("muzzle")
	var direction := shot_direction(_before_trigger() if first else global_transform)
	if Bank.aim_help:
		direction = _helped(direction)
	Shots.fire(to_global(muzzle_point()), direction, spec.speed, quiet, spec.damage)
	Shots.eject(Transform3D(global_transform.basis, to_global(spec.eject)))
	Sfx.play("suppressed" if quiet else spec.sound, to_global(muzzle_point()), -4.0 if quiet else 2.0)
	var kick := (0.5 if support else 1.0) * (0.85 if quiet else 1.0)
	_climb_speed += spec.recoil * kick * 26.0
	_sway += randf_range(-0.35, 0.35) * spec.recoil * kick
	_back += spec.kick * kick
	# Carries over the bit of a frame it was late by, so the rate stays true.
	_cooldown = 60.0 / spec.rpm + (0.0 if first else clampf(_cooldown, -0.06, 0.0))
	hand.buzz(0.9, 0.05)
	if support:
		support.buzz(0.5, 0.04)
	chambered = false
	_slide = 1.0
	if has_mag and rounds > 0:
		rounds -= 1
		chambered = true
	elif has_mag:
		locked_back = true

# --- Magazine and slide ---

func eject_mag() -> void:
	if not has_mag:
		return
	has_mag = false
	rounds = 0
	Sfx.play("mag_out", global_position)
	hand.buzz(0.3, 0.03)
	Magazine.drop(id, _mag_node.global_transform, get_parent())

func insert_mag() -> void:
	has_mag = true
	rounds = spec.mag_size
	Sfx.play("mag_in", global_position)
	if hand:
		hand.buzz(0.5, 0.05)

func start_rack(by: Hand) -> void:
	racker = by
	_rack_done = false
	_rack_from = to_local(by.palm_position()).z - _slide * spec.slide_travel

func _work_slide() -> void:
	if racker == null:
		return
	var pull: float = (to_local(racker.palm_position()).z - _rack_from) / spec.slide_travel
	_slide = clampf(pull, 0.0, 1.0)
	if _slide > 0.85 and not _rack_done:
		_rack_done = true
		racker.buzz(0.5, 0.04)
		if chambered:
			chambered = false
			Shots.eject(Transform3D(global_transform.basis, to_global(spec.eject)))
	elif _rack_done and _slide < 0.4:
		_close_slide()

func end_rack() -> void:
	racker = null
	if _rack_done:
		_close_slide()
	elif not locked_back:
		_slide = 0.0

func _close_slide() -> void:
	_rack_done = false
	locked_back = false
	if not chambered and has_mag and rounds > 0:
		rounds -= 1
		chambered = true
	Sfx.play("slide", global_position)
	if hand:
		hand.buzz(0.4, 0.04)

## B or Y: closes a slide that's locked open. Otherwise switches the rifle between auto and single.
func press_top_button() -> void:
	if locked_back:
		_close_slide()
	elif spec.auto:
		auto = not auto
		Sfx.play("click", global_position)
		Shots.popup("AUTO" if auto else "SINGLE", to_global(Vector3(0, 0.2, 0)), Color.WHITE, 0.35)

# --- Holding ---

func release() -> void:
	if support:
		support.clear()
	if racker:
		racker.clear()
	support = null
	racker = null
	hand = null
	_trigger_down = false
	_left_at = global_transform
	_away = 1.0
	if keep_ready:
		reload()

## Fully loaded and ready to fire.
func reload() -> void:
	has_mag = true
	rounds = spec.mag_size
	chambered = true
	locked_back = false

# --- Attachments ---

func fit(part: Part, quietly := false) -> void:
	if part.hand:
		part.hand.clear()
	part.hand = null
	part.weapon = self
	parts[part.spec.slot] = part
	var parent: Node3D = _slide_node if part.spec.slot == "optic" and spec.optic_on_slide else self
	if part.get_parent():
		part.get_parent().remove_child(part)
	parent.add_child(part)
	part.transform = Transform3D(Basis.IDENTITY, spec[part.spec.slot])
	if not quietly:
		Bank.set_fitted(id, part.spec.slot, part.id)
		Sfx.play("attach", part.global_position)
		if hand:
			hand.buzz(0.5, 0.06)

func take_off(part: Part) -> void:
	var at := part.global_transform
	parts.erase(part.spec.slot)
	part.get_parent().remove_child(part)
	get_parent().add_child(part)
	part.global_transform = at.orthonormalized()
	part.weapon = null
	part.armed = false
	Bank.set_fitted(id, part.spec.slot, "")
	Sfx.play("attach", at.origin)
