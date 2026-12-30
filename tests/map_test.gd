extends Node
## Plays the village with pretend hands. Same use as play_test.

var map: Battle
var left: Hand
var right: Hand
var failed := 0
var checks := 0
var pictures := false

func check(ok: bool, what: String) -> void:
	checks += 1
	failed += 0 if ok else 1
	print(("ok    " if ok else "FAIL  ") + what)

func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func seconds(time: float) -> void:
	await get_tree().create_timer(time).timeout

func clear_soldiers() -> void:
	for s in map.soldiers():
		s.remove_from_group("soldiers")
		s.free()

func stand_at(x: float, z: float) -> void:
	map.player.put(Vector3(x, 0, z))

func picture(file: String, from: Vector3, to: Vector3, fov := 80.0) -> void:
	if not pictures:
		return
	var camera := Camera3D.new()
	camera.fov = fov
	camera.near = 0.05
	camera.far = 230
	add_child(camera)
	camera.look_at_from_position(from, to)
	camera.make_current()
	await frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/pictures/map_%s.png" % file)
	print("      %s: %d draws, %d triangles" % [file, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	camera.queue_free()
	map.player.camera.make_current()

func _ready() -> void:
	pictures = "shots" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://build/pictures")
	seed(5)
	Bank.path = "user://test_map.json"
	Bank.cash = 0
	Bank.owned = ["pistol", "rifle", "red_dot"]
	Bank.fitted = {"rifle": {"optic": "red_dot"}}
	Bank.aim_help = false
	Bank.best_wave = 0
	Bank.aim = {"left": Vector2.ZERO, "right": Vector2.ZERO}
	var start := Time.get_ticks_msec()
	map = load("res://map.tscn").instantiate()
	add_child(map)
	print("      built in %d ms, %d blocks" % [Time.get_ticks_msec() - start, map.village._blocks.size()])
	left = map.player.left
	right = map.player.right
	for hand in [left, right]:
		hand.manual = true
	rest_hands()
	await seconds(0.3)
	if pictures:
		await looks()
	else:
		await run()
	print("%d checks, %d failed" % [checks, failed])
	DirAccess.remove_absolute("user://test_map.json")
	get_tree().quit(1 if failed else 0)

func rest_hands() -> void:
	var head := map.player.head_position()
	left.place(Transform3D(Basis.IDENTITY, head + Vector3(-0.35, -0.35, -0.3)))
	right.place(Transform3D(Basis.IDENTITY, head + Vector3(0.3, -0.35, -0.35)))

func looks() -> void:
	for s in map.soldiers():
		s.set_process(false)
	await picture("base", Vector3(0, 1.65, 70), Vector3(0, 1.5, 0))
	await picture("shop", Vector3(3, 1.65, 66), Vector3(6, 1.3, 65.2))
	await picture("south_road", Vector3(2, 1.65, 48), Vector3(0, 2.5, 0))
	await picture("square", Vector3(9, 1.65, 17), Vector3(-6, 1.8, -8))
	await picture("above", Vector3(60, 65, 95), Vector3(0, 0, 0), 60)
	await picture("inside", Vector3(-28.5, 1.6, 14), Vector3(-19, 1.2, 9))
	await picture("house", Vector3(-19, 1.6, -4.5), Vector3(-26, 1.5, -8))
	await picture("door", Vector3(-13.4, 1.6, 17.6), Vector3(-12, 1.2, 23))
	await picture("fountain", Vector3(4.5, 1.6, 4.5), Vector3(-6, 2.2, -8))
	await picture("car", Vector3(5.5, 1.6, 26), Vector3(2, 0.8, 22))
	await picture("field", Vector3(80, 1.65, -30), Vector3(50, 2, -60))
	var all := map.soldiers()
	for i in 4:
		var s: Soldier = all[i]
		s.global_position = Vector3([3.0, 1.2, -0.6, 4.4][i], 0, [40.0, 38.5, 39.4, 37.5][i])
		s._heading = PI + [0.2, -0.3, 0.6, 0.0][i]
		s._pose(0.0)
		s._moves.play(["aim", "run", "crouch", "fall_back"][i])
		s._moves.seek([0.0, 0.2, 0.0, 1.0][i], true)
	await seconds(0.1)
	await picture("soldier", Vector3(1.6, 1.6, 42.9), Vector3(1.8, 0.95, 39), 60)
	await picture("soldier_close", Vector3(2.4, 1.6, 41.2), Vector3(3, 1.35, 40), 50)

func run() -> void:
	var v := map.village
	# Ways through
	var stuck := 0
	for spot in v.spawns:
		var way := v.path(spot, Vector2(5, 5))
		if way.is_empty() or way[-1].distance_to(Vector2(5, 5)) > 1.5:
			stuck += 1
			print("      no way in from ", spot)
	check(v.spawns.size() == 15, "there are 15 arrival points")
	check(stuck == 0, "soldiers can reach the square from all %d arrival points" % v.spawns.size())
	var closed := 0
	for home in [[-26, -12], [-26, 12], [26, -12], [26, 12], [-12, -27], [12, -27], [-12, 27], [12, 27], [-12, -48], [12, -46], [-12, -70], [12, -68], [-12, 46], [12, 46], [48, -12], [46, 12], [70, -12], [68, 12], [-48, -12], [-48, 12], [-70, -12], [-68, 12], [58, -56], [-60, 58], [54, 56], [-54, -54]]:
		var way := v.path(Vector2(0, 60), Vector2(home[0], home[1]))
		if way.is_empty() or way[-1].distance_to(Vector2(home[0], home[1])) > 1.5:
			closed += 1
			print("      can't get into ", home)
	check(closed == 0, "you can get inside every house (%d closed)" % closed)
	# Doors and windows
	var shut := -1
	for i in v.doors._ways.size():
		if absf(v.doors._ways[i].angle) < 1.0:
			shut = i
	var way: Dictionary = v.doors._ways[shut]
	var over: Vector3 = way.at + Vector3.UP * 1.2
	check(not map.clear_view(over + way.out * 3.0, over - way.out * 1.0), "a shut door blocks the view (%d doorways)" % v.doors._ways.size())
	stand_at(way.at.x + way.out.x, way.at.z + way.out.z)
	await seconds(1.2)
	check(way.angle > 90.0 and map.clear_view(over + way.out * 1.0, over - way.out * 1.0), "and swings open when you walk up")
	stand_at(0, 66)
	var pane: Transform3D = v.glass._panes[0]
	var out: Vector3 = pane.basis.z.normalized()
	check(map.clear_view(pane.origin + out * 1.0 + Vector3(0.2, 0.1, 0.2), pane.origin - out * 1.0 + Vector3(0.2, 0.1, 0.2)), "you can see through a window")
	Shots.fire(pane.origin + out * 2.0 + Vector3.UP * 0.1, -out, 300.0, true)
	await seconds(0.1)
	check(v.glass._body.get_child(0).disabled, "a shot breaks it (%d broken: it can go out of the far window)" % v.glass.broken)
	Shots.fire(pane.origin + out * 2.0 + Vector3.UP * 0.1, -out, 300.0, true)
	await seconds(0.1)
	check(v.glass.broken >= 1 and v.glass._body.get_child(0).disabled, "and it stays broken")
	Shots.fire_enemy(v.glass._panes[3].origin + v.glass._panes[3].basis.z.normalized() * 2.0, -v.glass._panes[3].basis.z.normalized())
	await seconds(0.2)
	check(v.glass._body.get_child(3).disabled, "soldiers' shots break windows too")
	# Walls
	check(map.player.head_position().distance_to(Vector3(0, 1.65, 66)) < 0.1, "you start at the base")
	stand_at(-26, 16.0)
	left.manual_stick = Vector2(-0.0, -1)
	await seconds(1.5)
	left.manual_stick = Vector2.ZERO
	var inside: Vector3 = map.player.head_position()
	check(inside.z > 17.5, "you can walk through a doorway (z %.1f)" % inside.z)
	stand_at(-23, 14)
	left.manual_stick = Vector2(0, -1)
	await seconds(1.5)
	left.manual_stick = Vector2.ZERO
	check(map.player.head_position().z < 16.75, "a wall stops you (z %.1f)" % map.player.head_position().z)
	stand_at(0, 50 + 4)
	var from := map.player.head_position()
	map.player.toggle_run()
	left.manual_stick = Vector2(0.6, 0.8)
	await frames(1)
	left.press_stick()
	await seconds(0.4)
	left.press_stick()
	left.manual_stick = Vector2.ZERO
	check(map.player.head_position().distance_to(from) > 0.6, "you can move about")
	right.manual_stick = Vector2(0, -1)
	await seconds(0.5)
	check(map.player.head_position().y < 1.1, "right stick down crouches (%.2f m)" % map.player.head_position().y)
	right.manual_stick = Vector2.ZERO
	await frames(2)
	right.manual_stick = Vector2(0, 1)
	await seconds(0.5)
	right.manual_stick = Vector2.ZERO
	check(absf(map.player.head_position().y - 1.65) < 0.02, "up stands again")

	# Holsters
	clear_soldiers()
	map.phase = -1                                 # nothing arrives until told to
	stand_at(0, 40)
	rest_hands()
	await seconds(0.4)
	var pistol: Weapon = map.guns.pistol
	var rifle: Weapon = map.guns.rifle
	check(pistol.global_position.distance_to(map._holster("pistol").origin) < 0.01, "pistol rides on your hip")
	right.place(Transform3D(Basis.IDENTITY, pistol.grab_point()))
	await frames(2)
	right.grip = 1.0
	await frames(2)
	check(right.held == pistol, "draws the pistol")
	pistol.rounds = 3
	right.grip = 0.0
	await seconds(0.4)
	check(pistol.hand == null and pistol.rounds == 3 and pistol.global_position.distance_to(map._holster("pistol").origin) < 0.01, "put away, it keeps its rounds")
	pistol.reload()
	right.place(Transform3D(Basis.IDENTITY, rifle.grab_point()))
	await frames(2)
	right.grip = 1.0
	await frames(2)
	check(right.held == rifle, "takes the rifle from over your shoulder")

	# Shooting a soldier
	Bank.cash = 0
	var target := map.add_soldier(Vector2(0, 20))
	target.set_process(false)
	await seconds(0.2)
	await fire_at(target.global_position + Vector3(0, 1.1, 0), rifle)
	check(target.up and target.health < 100.0 and target.known_for > 0.0, "a body shot hurts it and it knows where you are")
	await fire_at(target.global_position + Vector3(0, 1.1, 0), rifle)
	await fire_at(target.global_position + Vector3(0, 1.1, 0), rifle)
	check(not target.up and Bank.cash == 50, "three rifle hits knock it out for $50 ($%d)" % Bank.cash)
	target = map.add_soldier(Vector2(3, 18))
	target.set_process(false)
	await seconds(0.2)
	await fire_at(target.global_position + Vector3(0, 1.66, 0), rifle)
	check(not target.up and Bank.cash == 150, "one headshot for $100 ($%d)" % Bank.cash)
	right.grip = 0.0
	await frames(2)

	# The IWS: buy it off the wall, shoot, reload by hand, sling it
	var iws: Weapon = map.guns.iws
	var hung := iws.global_position
	Bank.cash = 1999
	right.place(Transform3D(Basis.IDENTITY, iws.grab_point()))
	stand_at(3.6, 65)
	right.place(Transform3D(Basis.IDENTITY, hung))
	await frames(2)
	right.grip = 1.0
	await frames(2)
	check(right.held == null and not Bank.owns("iws"), "can't take the IWS a dollar short")
	right.grip = 0.0
	Bank.cash = 2000
	await frames(2)
	right.grip = 1.0
	await frames(2)
	check(right.held == iws and Bank.cash == 0, "buys the IWS for $2000")
	stand_at(0, 40)
	target = map.add_soldier(Vector2(0, 20))
	target.set_process(false)
	await seconds(0.2)
	await fire_at(target.global_position + Vector3(0, 1.1, 0), iws)
	check(target.up, "one IWS hit isn't enough")
	await fire_at(target.global_position + Vector3(0, 1.1, 0), iws)
	check(not target.up and Bank.cash == 50, "two are")
	var had_rounds := iws.rounds
	right.press_bottom()
	await frames(2)
	check(not iws.has_mag and had_rounds < 20, "drops its magazine")
	var body := map.player.facing()
	var belt := Vector3.ZERO
	for try in 60:                                 # feel along the belt
		var at := map.player.head_position() + body * Vector3(-0.3 + (try % 6) * 0.1, -0.5 - (try / 6) * 0.04, -0.12)
		left.place(Transform3D(Basis.IDENTITY, at))
		if left._at_belt(left.palm_position()):
			belt = at
			break
	check(belt != Vector3.ZERO, "finds the belt")
	await frames(1)
	left.grip = 1.0
	await frames(2)
	check(left.held is Magazine and left.held.gun_id == "iws", "takes an IWS magazine")
	left.place(right.aim_transform().translated_local(iws.spec.well + Vector3(0, -0.05, 0.02)))
	await frames(3)
	check(iws.has_mag and iws.rounds == 20, "and it clicks in")
	left.grip = 0.0
	right.grip = 0.0
	await seconds(0.4)
	check(iws.global_position.distance_to(rifle.global_position) > 0.35, "each rifle has its own shoulder")

	# Being shot at
	map.health = 100.0
	var you := map.player.head_position()
	Shots.fire_enemy(you + Vector3(0, -0.2, -15), Vector3.BACK)
	await seconds(0.3)
	check(map.health < 90.0, "their bullets hurt (%d)" % map.health)
	map.health = 100.0
	stand_at(-26, 12)
	you = map.player.head_position()
	Shots.fire_enemy(Vector3(-23, you.y, 25), (you - Vector3(-23, you.y, 25)).normalized())
	await seconds(0.4)
	check(map.health == 100.0, "walls stop their bullets")

	# A soldier finds you and fights, without cheating through walls
	stand_at(0, 40)
	var hunter := map.add_soldier(Vector2(0, 14))
	hunter._heading = 0.0
	hunter.known = map.player.head_position()
	hunter.known_for = 5.0
	var shots := [0]
	var count := func(_b): pass
	var low := 100.0
	for i in 80:
		await seconds(0.1)
		low = minf(low, map.health)
		shots[0] = maxi(shots[0], Shots._enemy.size())
	check(hunter._sees or hunter.known_for > 0.0, "a soldier in view notices you")
	check(shots[0] > 0, "and shoots")
	print("      health got down to %d in 8 seconds at 26 m" % low)
	clear_soldiers()
	Shots._enemy.clear()

	# Taking the square, waves, being knocked out
	map.phase = Battle.ATTACK
	map.health = 100.0
	map.hold = -1.0
	Bank.cash = 0
	stand_at(6, 6)
	Engine.time_scale = 4.0
	await seconds(9.5)
	check(map.yours and Bank.cash == 200 and map.phase == Battle.REST, "standing in the empty square takes it for $200")
	map.rest = 0.0
	await seconds(1.0)
	check(map.phase == Battle.WAVE and map.wave == 1 and map.to_come + map.soldiers().size() == 6, "wave 1 brings 6 soldiers")
	map.player.put(Vector3(-60, 0, 62))
	map.player.frozen = true
	var most := 0
	var reached := false
	var worst := 0.0
	for i in 110:
		await seconds(0.5)
		most = maxi(most, map.soldiers().size())
		map.health = 100.0
		reached = reached or map.soldiers().any(func(s): return map.in_square(s.global_position))
		if not map.yours:
			break
	check(reached, "they walk to the square")
	check(not map.yours, "and take it back if you leave")
	var buried := map.soldiers().filter(func(s): return not v.is_free(s.flat()) and v.push(s.flat(), 0.2) != s.flat())
	check(buried.is_empty(), "none are stuck in walls")
	map.player.frozen = false
	var had: int = Bank.cash
	for i in 40:
		for s in map.soldiers():
			s.shot(s.global_position + Vector3(0, 1.0, 0), 10.0, 200.0)
		await seconds(0.5)
		if map.phase == Battle.REST:
			break
	check(map.phase == Battle.REST and Bank.cash == had + 6 * 50 + 150 and Bank.best_wave == 1, "beating wave 1 pays $50 each and a $150 bonus")
	map.rest = 0.0
	await seconds(3.0)
	map.hit_you(Vector3.ZERO, 500.0)
	check(not map.alive(), "you can be knocked out")
	await seconds(5.0)
	check(map.alive() and map.player.head_position().z > 60 and map.health > 99.0 and map.phase == Battle.REST and map.wave == 1, "you get up at the base and wave 2 waits")
	Engine.time_scale = 1.0

	# How hard it works with a full wave (this computer, no picture)
	map.phase = -1
	stand_at(6, 6)
	for i in 10:
		map.add_soldier(v.spawns[i])
	await seconds(1.0)
	var began := Time.get_ticks_usec()
	var spent := 0.0
	for i in 200:
		await get_tree().process_frame
		spent += Performance.get_monitor(Performance.TIME_PROCESS) + 0.0
		map.health = 100.0
	print("      ten soldiers: %.2f ms a frame of thinking" % (spent / 200.0 * 1000.0))

func fire_at(at: Vector3, gun: Weapon) -> void:
	var hand := map.player.head_position() + Vector3(0.1, -0.15, -0.3)
	var height: float = gun.spec.optic.y + Models.LENS_HEIGHT if gun.parts.has("optic") else gun.spec.iron_height
	var eye := hand + Vector3.UP * height
	var basis := Basis.looking_at(at - eye)
	right.place(Transform3D(basis, eye - basis.y * height))
	await seconds(0.6)
	right.trigger = 1.0
	await frames(3)
	right.trigger = 0.0
	await seconds(0.25)
