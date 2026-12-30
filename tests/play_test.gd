extends Node
## Plays the range with pretend hands: shoots, reloads, buys and fits things, runs the drill.
## godot --headless --path . res://tests/play_test.tscn     (add "-- shots" with a display for pictures)

var main: Node3D
var left: Hand
var right: Hand
var failed := 0
var checks := 0
var pictures := false

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print(("ok    " if ok else "FAIL  ") + what)

func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func seconds(time: float) -> void:
	await get_tree().create_timer(time).timeout

## Puts a hand so that a gun with sights [height] above it looks straight at [target].
func aim(hand: Hand, at: Vector3, target: Vector3, height := 0.0) -> void:
	var eye := at + Vector3.UP * height
	var basis := Basis.looking_at(target - eye)
	hand.place(Transform3D(basis, eye - basis.y * height))

func grab(hand: Hand, at: Vector3) -> void:
	hand.grip = 0.0
	hand.place(Transform3D(Basis.IDENTITY, at))
	await frames(2)
	hand.grip = 1.0
	await frames(2)

func drop(hand: Hand) -> void:
	hand.grip = 0.0
	hand.trigger = 0.0
	await frames(2)

func shoot(hand: Hand) -> void:
	hand.trigger = 1.0
	await frames(2)          # a slow display must still see the pull
	await seconds(0.02)
	hand.trigger = 0.0
	await frames(2)
	await seconds(0.3)

func picture(file: String, from: Vector3, to: Vector3, fov := 75.0) -> void:
	if not pictures:
		return
	var camera := Camera3D.new()
	camera.fov = fov
	camera.near = 0.02
	add_child(camera)
	camera.look_at_from_position(from, to)
	camera.make_current()
	await frames(3)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/pictures")
	get_viewport().get_texture().get_image().save_png("res://build/pictures/%s.png" % file)
	camera.queue_free()
	main.player.camera.make_current()

func _ready() -> void:
	pictures = "shots" in OS.get_cmdline_user_args()
	Bank.path = "user://test_save.json"
	Bank.cash = 0
	Bank.owned = ["pistol"]
	Bank.fitted = {}
	Bank.best_drill = 0
	Bank.aim_help = false
	Bank.aim = {"left": Vector2.ZERO, "right": Vector2.ZERO}
	main = load("res://main.tscn").instantiate()
	add_child(main)
	left = main.player.left
	right = main.player.right
	for hand in [left, right]:
		hand.manual = true
	left.place(Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.1, 1.1)))
	right.place(Transform3D(Basis.IDENTITY, Vector3(0.6, 1.1, 1.1)))
	await seconds(0.4)
	await run()
	print("%d checks, %d failed" % [checks, failed])
	get_tree().quit(1 if failed else 0)

func run() -> void:
	await picture("start", Vector3(0.1, 1.65, 1.6), Vector3(0.0, 1.35, -6))
	await picture("shop", Vector3(2.5, 1.65, 2.2), Vector3(4.4, 1.35, 2.2))
	await picture("help", Vector3(-2.6, 1.65, 2.1), Vector3(-4.4, 1.7, 2.1))
	await picture("counter", Vector3(-0.1, 1.5, 0.95), Vector3(-0.1, 1.0, 0.3), 65)

	var pistol: Weapon = main.guns.pistol
	await grab(right, pistol.grab_point())
	check(right.held == pistol, "picks up the pistol")
	var stand := Vector3(-2.2, 1.45, 1.0)
	var bull := Vector3(-2.4, 1.39, -10)
	aim(right, stand, bull, pistol.spec.iron_height)
	await seconds(0.6)
	await picture("pistol", stand + Vector3(0.0, 0.100, 0.0) + (stand + Vector3(0, 0.1, 0) - bull).normalized() * 0.4, bull, 40)
	await shoot(right)
	check(Bank.cash == 25, "10 m bullseye pays $25 (cash is %d)" % Bank.cash)
	check(pistol.rounds == 14 and pistol.chambered, "one round used")
	await seconds(0.3)
	check(absf(pistol._climb) < 0.4, "settles after the kick (%.2f°)" % pistol._climb)
	for i in 15:
		await shoot(right)
	check(pistol.locked_back and not pistol.chambered and pistol.rounds == 0, "locks open when empty")
	var before: int = Shots.fired
	await shoot(right)
	check(Shots.fired == before, "doesn't fire when empty")

	right.press_bottom()
	check(not pistol.has_mag, "drops the magazine")
	var head: Vector3 = main.player.head_position()
	await grab(left, head + Vector3(-0.2, -0.65, 0))
	check(left.held is Magazine, "takes a magazine from the belt")
	left.place(Transform3D(right.aim_transform().basis, pistol.to_global(pistol.spec.well) - pistol.global_basis.y * 0.07))
	await frames(4)
	check(pistol.has_mag and pistol.rounds == 15 and left.held == null, "magazine goes in")
	await drop(left)
	right.press_top()
	check(pistol.chambered and not pistol.locked_back and pistol.rounds == 14, "B loads the first round")

	# Racking by hand throws out the loaded round and loads the next.
	left.place(right.aim_transform())
	await grab(left, pistol.slide_point())
	check(left.racking, "grips the slide")
	left.place(Transform3D(Basis.IDENTITY, left.palm_position() + pistol.global_basis.z * 0.06))
	await frames(3)
	await drop(left)
	check(pistol.chambered and pistol.rounds == 13, "racks by hand (%d left)" % pistol.rounds)

	# Shop
	var dot: Part = main.parts.red_dot
	Bank.cash = 100
	await grab(left, dot.grab_point())
	check(left.held == null and Bank.cash == 100, "can't buy without the money")
	Bank.cash = 1400
	await grab(left, dot.grab_point())
	check(left.held == dot and Bank.cash == 1150 and Bank.owns("red_dot"), "buys the red dot")
	left.place(pistol.mount_transform("optic").translated_local(Vector3(0, 0.02, 0.05)))
	await frames(5)
	check(pistol.parts.get("optic") == dot and left.held == null, "red dot fits on the pistol")
	await drop(left)
	Bank.cash = 0
	left.place(Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.1, 1.2)))
	aim(right, stand, bull, 0.127)
	await seconds(0.3)
	await picture("red_dot", stand + Vector3(0.0, 0.127, 0.25), bull, 45)
	await shoot(right)
	check(Bank.cash == 25, "red dot is zeroed (cash is %d)" % Bank.cash)

	left.trigger = 1.0
	await grab(left, dot.grab_point())
	check(left.held == dot and not pistol.parts.has("optic"), "trigger and grip takes it off")
	left.trigger = 0.0
	await frames(5)
	check(left.held == dot, "doesn't snap straight back on")
	await drop(left)
	await drop(right)
	await seconds(1.0)
	check(pistol.global_position.distance_to(pistol.home.origin) < 0.01 and dot.global_position.distance_to(dot.home.origin) < 0.01, "things go back to their places")

	await adjusting(pistol, stand, bull)

	# Rifle, two hands, both attachments
	var rifle: Weapon = main.guns.rifle
	Bank.cash = 1200
	await grab(right, rifle.grab_point())
	check(right.held == rifle and Bank.cash == 400, "buys the rifle")
	var spot := Vector3(-0.8, 1.42, 1.1)
	var far := Vector3(-0.8, 1.39, -25)
	aim(right, spot, far, 0.145)
	await frames(3)
	var pointing: Vector3 = -rifle.global_basis.z
	await grab(left, rifle.support_point() + Vector3(0.05, -0.06, 0.03))
	check(rifle.support == left, "other hand steadies it")
	check(rad_to_deg(pointing.angle_to(-rifle.global_basis.z)) < 0.1, "the rifle doesn't swing when the other hand takes hold")
	left.place(Transform3D(Basis.IDENTITY, left.palm_position() + Vector3(0.03, 0, 0)))
	await frames(2)
	check(rifle.global_basis.z.x < -0.05, "the other hand steers it")
	left.place(Transform3D(Basis.IDENTITY, left.palm_position() - Vector3(0.03, 0, 0)))
	await seconds(0.5)
	Bank.cash = 0
	await picture("rifle", spot + Vector3(0.0, 0.145, 0.1), far, 60)
	await picture("rifle_side", spot + Vector3(-0.75, 0.25, -0.1), spot + Vector3(0, 0.05, -0.1), 60)
	await shoot(right)
	check(Bank.cash >= 50, "25 m bullseye pays double (cash is %d)" % Bank.cash)
	var used: int = Shots.fired
	var drawn := Engine.get_process_frames()
	right.trigger = 1.0
	await seconds(0.5)
	drawn = Engine.get_process_frames() - drawn
	right.trigger = 0.0
	# 700 a minute is about 6 in half a second, but never more than one a frame.
	check(Shots.fired - used >= mini(5, int(drawn / 2.0)), "fires on auto (%d in half a second)" % (Shots.fired - used))
	await frames(2)
	right.press_top()
	check(not rifle.auto, "B switches to single")
	await drop(left)
	check(rifle.support == null, "lets go with the other hand")
	Bank.cash = 300
	var can: Part = main.parts.suppressor
	await grab(left, can.grab_point())
	left.place(rifle.mount_transform("muzzle").translated_local(Vector3(0, 0, -0.02)))
	await frames(5)
	check(rifle.parts.get("muzzle") == can, "suppressor fits on the rifle")
	await drop(left)
	await grab(left, dot.grab_point())
	left.place(rifle.mount_transform("optic").translated_local(Vector3(0, 0.02, 0.05)))
	await frames(5)
	check(rifle.parts.get("optic") == dot, "red dot fits on the rifle")
	await drop(left)
	await seconds(0.4)                             # let the gun settle before the other hand takes hold
	await grab(left, rifle.support_point())
	await picture("rifle_kitted", spot + Vector3(-0.8, 0.25, -0.25), spot + Vector3(0, 0.05, -0.22), 60)
	await picture("rifle_dot", spot + Vector3(0.0, 0.145, 0.1), far, 50)
	Bank.cash = 0
	aim(right, Vector3(0.8, 1.42, 1.1), Vector3(0.8, 1.39, -50), 0.145)
	left.place(Transform3D(right.aim_transform().basis, right.palm_position() + right.aim_transform().basis * rifle.spec.support))
	await seconds(0.3)
	await shoot(right)
	check(Bank.cash >= 30, "hits the 50 m target through the suppressor (cash is %d)" % Bank.cash)
	await drop(left)
	await drop(right)

	# Saving
	Bank.aim.right = Vector2(-6.5, 2)
	Bank.cash = 77
	Bank.save()
	Bank.cash = 0
	Bank.owned = ["pistol"]
	Bank.fitted = {}
	Bank.aim.right = Vector2.ZERO
	Bank.load_save()
	check(Bank.aim.right == Vector2(-6.5, 2), "saves the aim adjustment")
	Bank.aim.right = Vector2.ZERO
	check(Bank.cash == 77 and Bank.owns("rifle") and Bank.fitted.rifle == {"muzzle": "suppressor", "optic": "red_dot"}, "saves cash, guns and what's fitted")

	# Nothing may stand between you and a pop-up.
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for target in main.popups:
		target.stand()
	await seconds(0.4)
	var hidden := 0
	for target in main.popups:
		for x in [-0.5, 0.1, 0.7]:
			for spot_on in [Vector3(0, -0.05, 0), Vector3(0, 0.23, 0)]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.5, 0.9), target.global_position + spot_on))
				if hit.is_empty() or hit.collider != target:
					hidden += 1
	check(hidden == 0, "every pop-up can be seen from the counter (%d hidden)" % hidden)
	for target in main.popups:
		target.fall()
	await seconds(0.3)

	# Drill: a perfect shooter
	Bank.cash = 0
	left.place(Transform3D(Basis.IDENTITY, main.BUTTON))
	await frames(3)
	check(main._drill_ready > 0.0, "red button starts the drill")
	left.place(Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.1, 1.2)))
	await grab(right, pistol.grab_point())
	Engine.time_scale = 2.0
	await seconds(4.0)
	await picture("drill", Vector3(0.1, 1.65, 1.4), Vector3(0.0, 1.2, -8))
	var downed := 0
	for i in 40:
		var standing: Array = main.popups.filter(func(t): return t.up)
		if standing.is_empty() or main.drill_left <= 0.0:
			await seconds(0.2)
			continue
		pistol.rounds = 10
		aim(right, Vector3(0.1, 1.4, 1.0), standing[0].global_position + Vector3(0, -0.05, 0), pistol.spec.iron_height)
		await seconds(0.3)
		await shoot(right)
		downed += 0 if standing[0].up else 1
		if downed >= 12:
			break
	check(downed >= 10, "knocks pop-ups down (%d)" % downed)
	Engine.time_scale = 6.0
	while main.drill_left > 0.0:
		await seconds(0.5)
	await frames(3)
	check(Bank.best_drill > 200 and Bank.cash == Bank.best_drill, "drill pays and is remembered ($%d)" % Bank.best_drill)
	check(main.popups.all(func(t): return not t.up), "pop-ups lie down at the end")
	Engine.time_scale = 1.0
	await picture("after", Vector3(0.1, 1.65, 1.4), Vector3(0.0, 1.6, -6))
	DirAccess.remove_absolute("user://test_save.json")

## Where a shot from this gun crosses the target's distance, measured from the line of sight.
func miss(gun: Weapon, height: float) -> float:
	var eye := gun.to_global(Vector3(0, height, 0))
	var ahead := -gun.global_basis.z
	var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + ahead * 60.0))
	var at := gun.to_global(gun.muzzle_point())
	var speed: Vector3 = gun.shot_direction() * gun.spec.speed
	var time: float = (hit.position - at).dot(ahead) / speed.dot(ahead)
	return (at + speed * time + Vector3.DOWN * 0.5 * Shots.GRAVITY * time * time).distance_to(hit.position)

func adjusting(pistol: Weapon, stand: Vector3, bull: Vector3) -> void:
	var was_cash: int = Bank.cash
	await grab(right, pistol.grab_point())
	for target in [bull, Vector3(-0.8, 1.39, -25), Vector3(0.8, 1.39, -50)]:
		aim(right, Vector3(target.x, 1.45, 1.0), target, pistol.spec.iron_height)
		await seconds(0.1)
		var off := miss(pistol, pistol.spec.iron_height)
		check(off < 0.01, "shot meets the sights at %d m (%.1f cm off)" % [roundi(-target.z), off * 100])
	aim(right, stand, bull, pistol.spec.iron_height)
	await frames(2)
	var before: Vector3 = -pistol.global_basis.z
	right.press_stick()
	check(right.tuning, "pressing the stick starts adjusting")
	right.manual_stick = Vector2(0.1, -1)
	await seconds(0.5)
	right.manual_stick = Vector2.ZERO
	await frames(2)
	var after: Vector3 = -pistol.global_basis.z
	check(after.y < before.y - 0.05 and Bank.aim.right.y == 0.0, "stick down tilts the gun down (%.1f°)" % Bank.aim.right.x)
	await picture("adjust", stand + Vector3(-0.15, 0.3, 0.45), stand + Vector3(0, 0, -2), 70)
	right.press_bottom()
	check(Bank.aim.right == Vector2.ZERO and pistol.has_mag, "A puts it back to normal and keeps the magazine")
	right.press_top()
	check(Bank.aim_help, "B turns aim help on")
	right.press_top()
	right.press_stick()
	check(not right.tuning and not pistol._laser.visible, "pressing it again saves")
	await helping(pistol, stand)
	await drop(right)
	await seconds(0.5)
	Bank.cash = was_cash

func helping(pistol: Weapon, stand: Vector3) -> void:
	# Beside the body of the 10 m target: about 1 degree out, then 3 degrees out.
	for shot in [[0.33, false, 0, "a near miss misses without help"], [0.33, true, 5, "a near miss counts with help"], [0.75, true, 0, "a wide miss still misses with help"]]:
		Bank.aim_help = shot[1]
		Bank.cash = 0
		pistol.rounds = 10
		aim(right, stand, Vector3(-2.4 - shot[0], 1.39, -10), pistol.spec.iron_height)
		await seconds(0.5)
		await shoot(right)
		check((Bank.cash > 0) == (shot[2] > 0), "%s ($%d)" % [shot[3], Bank.cash])
	Bank.aim_help = false
	# A shaky hand: 0.5 degrees either way, about 9 times a second.
	var base := right.aim_transform()
	await seconds(0.3)
	var middle: Vector3 = -pistol.global_basis.z
	var worst := 0.0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 700:
		var time := (Time.get_ticks_msec() - start) / 1000.0
		right.place(Transform3D(base.basis * Basis(Vector3.UP, deg_to_rad(0.5) * sin(time * TAU * 9.0)), base.origin))
		await frames(1)
		worst = maxf(worst, rad_to_deg(middle.angle_to(-pistol.global_basis.z)))
	check(worst < 0.3, "takes out most of a hand shake (0.5° becomes %.2f°)" % worst)
	right.place(base)
	await seconds(0.3)
	# Pulling the trigger jolts the gun down 1 degree in the same moment.
	Bank.cash = 0
	aim(right, stand, Vector3(-2.4, 1.39, -10), pistol.spec.iron_height)
	await seconds(0.5)
	right.place(Transform3D(right.aim_transform().basis * Basis(Vector3.RIGHT, deg_to_rad(-1.0)), right.palm_position()))
	await shoot(right)
	check(Bank.cash >= 15, "a jolt from the trigger doesn't spoil the shot ($%d)" % Bank.cash)
