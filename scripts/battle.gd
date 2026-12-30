class_name Battle extends Place
## The village fight: take the square, then hold it against wave after wave.

const ZONE_RADIUS := 12.0
const MOST_AT_ONCE := 10
const START := Vector3(0, 0, 66)
const SHOP_AT := Vector3(1.5, 0, 63.0)
enum { ATTACK, REST, WAVE }
var village := Village.new()
var phase := ATTACK
var wave := 0
var to_come := 0                        # soldiers in this wave still to arrive
var rest := 0.0
var hold := -1.0                        # -1 the square is theirs, 1 it's yours
var yours := false
var health := 100.0
var hunting := false                    # the last few come looking for you
var _taken_before := false
var _spawn_in := 0.0
var _pay_in := 5.0
var _since_hurt := 99.0
var _down_for := 0.0
var _wave_time := 0.0
var _beacon := MeshInstance3D.new()
var _beacon_paint := StandardMaterial3D.new()
var _news := Label3D.new()
var _news_for := 0.0
var _comfort_sign: Label3D
var _heartbeat := 0.0

func _ready() -> void:
	process_priority = -5                # after you move, before the guns do
	Weapon.keep_ready = false
	start_vr()
	var env := Environment.new()
	light(self, env, Color(0.66, 0.76, 0.86))
	env.fog_enabled = true
	env.fog_light_color = Color(0.70, 0.78, 0.86)
	env.fog_density = 0.0024
	env.fog_sky_affect = 0.0
	add_child(village)
	player.area = Rect2(-97, -97, 194, 194)
	player.push = village.push.bind(0.28)
	player.speed = 2.6
	player.can_run = true
	add_child(player)
	player.camera.near = 0.05
	player.camera.far = 230.0
	player.put(START)
	var kept := {}
	for id in Catalog.GUNS:
		kept[id] = _holster(id)
	build_shop(SHOP_AT, kept)
	add_button(Vector3(-3.9, 1.04, 65.0), "BACK TO THE RANGE", Color(0.12, 0.40, 0.85), travel.bind("res://main.tscn"))
	add_button(Vector3(-3.2, 1.04, 65.0), "START THE NEXT WAVE", Color(0.85, 0.12, 0.10), func(): if phase == REST: rest = 0.0)
	_comfort_sign = add_button(Vector3(-2.5, 1.04, 65.0), "", Color(0.85, 0.65, 0.15), func():
		Bank.comfort = not Bank.comfort
		Bank.save()
		_name_comfort())
	_name_comfort()
	var help := _text("THE VILLAGE\n\nTake the square: stand in it with no enemies there\nThen hold it. You earn while it's yours\n\nPistol: right hip     K4: right shoulder     IWS: left shoulder\nNew magazine: belt     Let go to put a gun away\n\nPress the left stick in: run\nRight stick down: crouch, up: stand\nYour health comes back when you stay out of sight", Vector3(-7.1, 1.75, 69.5), 0.085, Color.WHITE, 90.0)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	help.position.z = 70.6
	_build_beacon()
	_news.font_size = 64
	_news.outline_size = 16
	_news.pixel_size = 0.0022
	_news.no_depth_test = true
	_news.render_priority = 50
	_news.outline_render_priority = 49
	_news.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_news)
	Bank.changed.connect(refresh_shop)
	refresh_shop()
	Shots.you = self
	Shots.bang.connect(_heard)
	_garrison()
	tell("Take the square\nFollow the red light", Color(1.0, 0.85, 0.3), 6.0)

func _exit_tree() -> void:
	Shots.bang.disconnect(_heard)
	Shots.clear()

func _name_comfort() -> void:
	_comfort_sign.text = "DARK EDGES WHEN\nMOVING: %s" % ("ON" if Bank.comfort else "OFF")

func _build_beacon() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.height = 60
	tube.radial_segments = 10
	tube.cap_top = false
	tube.cap_bottom = false
	_beacon_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_paint.disable_fog = true
	tube.material = _beacon_paint
	_beacon.mesh = tube
	_beacon.position.y = 33
	add_child(_beacon)
	var ring := SurfaceTool.new()
	ring.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := Vector3(cos(TAU * i / 48.0), 0, sin(TAU * i / 48.0))
		var b := Vector3(cos(TAU * (i + 1) / 48.0), 0, sin(TAU * (i + 1) / 48.0))
		for p in [a * ZONE_RADIUS, b * ZONE_RADIUS, b * (ZONE_RADIUS - 0.35), a * ZONE_RADIUS, b * (ZONE_RADIUS - 0.35), a * (ZONE_RADIUS - 0.35)]:
			ring.set_normal(Vector3.UP)
			ring.add_vertex(p)
	var line := MeshInstance3D.new()
	line.mesh = ring.commit()
	line.material_override = _beacon_paint
	line.position.y = 0.05
	add_child(line)

func tell(words: String, color := Color.WHITE, seconds := 3.0) -> void:
	_news.text = words
	_news.modulate = color
	_news_for = seconds
	_news.global_position = player.head_position() + player.facing() * Vector3(0, 0.25, -2.6)

# --- You ---

func alive() -> bool:
	return _down_for <= 0.0

## Your body, for the soldiers' bullets: head to hips.
func you_are() -> Array:
	var head := player.head_position()
	return [head, Vector3(head.x, maxf(0.3, head.y - 0.8), head.z)]

func hit_you(from: Vector3, damage := 14.0) -> void:
	if not alive():
		return
	health -= damage
	_since_hurt = 0.0
	player.hurt = minf(1.0, player.hurt + 0.55)
	Sfx.play("hurt", player.head_position() + (from - player.head_position()).normalized() * 0.5, 2.0)
	for hand in [player.left, player.right]:
		hand.buzz(0.9, 0.12)
	if health <= 0.0:
		_down_for = 4.0
		player.frozen = true
		tell("KNOCKED OUT\nBack to base…", Color(1.0, 0.45, 0.35), 4.0)
		Sfx.play("end", player.head_position())

func _get_up() -> void:
	health = 100.0
	player.frozen = false
	player.hurt = 0.0
	player.put(START)
	for gun in guns.values():
		if Bank.owns(gun.id):
			gun.reload()
	Shots.clear()
	Shots.you = self
	# The same wave starts again after a short break. Your cash is safe.
	for soldier in get_tree().get_nodes_in_group("soldiers"):
		soldier.remove_from_group("soldiers")
		soldier.queue_free()
	if phase == WAVE:
		wave -= 1
		_start_rest(20.0)
	elif phase == ATTACK:
		_garrison()
	tell("You kept your cash\nGo again", Color(1.0, 0.85, 0.3), 4.0)

func clear_view(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()

## Where a gun sits on your body: pistol on the right hip, a rifle behind each shoulder.
func _holster(id: String) -> Transform3D:
	var body := player.facing()
	var head := player.head_position()
	if id == "pistol":
		return Transform3D(body * Basis(Vector3.RIGHT, deg_to_rad(-78)), head + body * Vector3(0.23, -0.68, 0.0))
	return Transform3D(body * Basis(Vector3.RIGHT, deg_to_rad(75)), head + body * Vector3(-0.21 if id == "iws" else 0.21, -0.14, 0.17))

var _felt := {}
func _carry_guns() -> void:
	for id in guns:
		var gun: Weapon = guns[id]
		if gun.hand or not Bank.owns(id):
			continue
		gun.home = _holster(id)
		gun.worn = true
	# A tick when an empty hand reaches a holster, since you can't see behind you
	for hand in [player.left, player.right]:
		var close := ""
		if hand.held == null and hand.helping == null:
			for id in guns:
				if guns[id].worn and guns[id].hand == null and guns[id].grab_point().distance_to(hand.palm_position()) < Hand.REACH:
					close = id
		if close and _felt.get(hand, "") != close:
			hand.buzz(0.35, 0.03)
		_felt[hand] = close

# --- The fight ---

func soldiers() -> Array:
	return get_tree().get_nodes_in_group("soldiers")

func _heard(from: Vector3, quiet: bool) -> void:
	for soldier in soldiers():
		soldier.hear(from, 14.0 if quiet else 65.0)

func _garrison() -> void:
	for i in 4:
		add_soldier(village._free_cell(Vector2.from_angle(TAU * i / 4.0 + 0.6) * 7.0))

func add_soldier(at: Vector2) -> Soldier:
	var soldier := Soldier.new()
	soldier.battle = self
	soldier.skill = clampf((wave - 1) / 8.0, 0.0, 1.0)
	soldier.position = Vector3(at.x, 0, at.y)
	add_child(soldier)
	return soldier

func knocked_out(_soldier: Soldier, at: Vector3, head: bool) -> void:
	var pay := 100 if head else 50
	Bank.earn(pay)
	var far := maxf(1.0, at.distance_to(player.head_position()) / 5.0)
	Shots.popup("%s+$%d" % ["HEADSHOT " if head else "", pay], at + Vector3.UP * 0.3, Color(1.0, 0.85, 0.3) if head else Color(0.45, 1.0, 0.5), far)
	Sfx.play("cash", player.head_position() + Vector3.DOWN * 0.5, -10.0)

func in_square(at: Vector3) -> bool:
	return Vector2(at.x, at.z).length() < ZONE_RADIUS

func _process(delta: float) -> void:
	_carry_guns()
	_press_buttons()
	village.doors.people = [player.head_position()] + soldiers().map(func(s): return s.global_position)
	_look_after_you(delta)
	_run_square(delta)
	_run_waves(delta)
	_show(delta)

func _look_after_you(delta: float) -> void:
	_since_hurt += delta
	player.hurt = move_toward(player.hurt, clampf((45.0 - health) / 60.0, 0.0, 0.6) if alive() else 1.0, delta * 0.9)
	if not alive():
		_down_for -= delta
		if _down_for <= 0.0:
			_get_up()
	elif _since_hurt > 5.0:
		health = minf(100.0, health + 18.0 * delta)

func _run_square(delta: float) -> void:
	var you := alive() and in_square(player.head_position())
	var them := soldiers().any(func(s): return in_square(s.global_position))
	if you and not them:
		hold = minf(1.0, hold + delta / 4.0)
	elif them and not you:
		hold = maxf(-1.0, hold - delta / 9.0)
	if hold >= 1.0 and not yours:
		yours = true
		var pay := 50 if _taken_before else 200
		Bank.earn(pay)
		Sfx.play("wave", player.head_position())
		tell("THE SQUARE IS YOURS\n+$%d" % pay, Color(0.45, 0.8, 1.0), 4.0)
		if not _taken_before:
			_taken_before = true
			_start_rest(20.0)
	elif hold <= -1.0 and yours:
		yours = false
		tell("THEY TOOK THE SQUARE\nGet it back", Color(1.0, 0.45, 0.35), 4.0)
	if yours and phase == WAVE:
		_pay_in -= delta
		if _pay_in <= 0.0:
			_pay_in = 5.0
			Bank.earn(10)

func _start_rest(seconds: float) -> void:
	phase = REST
	rest = seconds
	hunting = false

func _run_waves(delta: float) -> void:
	if phase == REST and alive():
		rest -= delta
		if rest <= 0.0:
			wave += 1
			phase = WAVE
			to_come = mini(4 + wave * 2, 26)
			_wave_time = 0.0
			_spawn_in = 0.0
			tell("WAVE %d\n%d soldiers are coming" % [wave, to_come], Color(1.0, 0.6, 0.35), 4.0)
			Sfx.play("wave", player.head_position())
	elif phase == WAVE:
		_wave_time += delta
		_spawn_in -= delta
		var here := soldiers().size()
		if to_come > 0 and here < MOST_AT_ONCE and _spawn_in <= 0.0:
			_spawn_in = randf_range(0.8, 2.2)
			to_come -= 1
			add_soldier(_arrival())
		hunting = to_come == 0 and here <= 2 and _wave_time > 60.0
		if to_come == 0 and here == 0 and alive():
			var pay := 100 + wave * 50
			Bank.earn(pay)
			if wave > Bank.best_wave:
				Bank.best_wave = wave
			Bank.save()
			Sfx.play("wave", player.head_position())
			tell("WAVE %d BEATEN\n+$%d   Next one in 40 seconds" % [wave, pay], Color(0.45, 1.0, 0.5), 5.0)
			_start_rest(40.0)

## Somewhere at the edge of the map, far from you and out of your sight.
func _arrival() -> Vector2:
	var you := player.head_position()
	var spots := village.spawns.duplicate()
	spots.shuffle()
	for spot in spots:
		if Vector2(you.x, you.z).distance_to(spot) > 45.0 and not clear_view(Vector3(spot.x, 1.5, spot.y), you):
			return spot
	spots.sort_custom(func(a, b): return a.distance_to(Vector2(you.x, you.z)) > b.distance_to(Vector2(you.x, you.z)))
	return spots[0]

func _show(delta: float) -> void:
	var color := Color(1.0, 0.2, 0.15)
	if yours:
		color = Color(0.2, 0.6, 1.0)
	if hold > -1.0 and hold < 1.0:
		color = color.lerp(Color.WHITE, 0.5 + 0.4 * sin(Time.get_ticks_msec() * 0.008))
	_beacon_paint.albedo_color = Color(color, 0.42)
	var task := ""
	if phase == ATTACK:
		task = "Take the square"
	elif phase == REST:
		task = "Wave %d in %d" % [wave + 1, ceili(rest)]
	else:
		task = "Wave %d: %d left" % [wave, to_come + soldiers().size()]
	if hold > -1.0 and hold < 1.0:
		task += "\nSquare %d%%" % roundi((hold + 1.0) * 50.0)
	elif not yours and phase == WAVE:
		task += "\nTake the square back"
	Hand.status = "\nHealth %d\n%s" % [ceili(maxf(health, 0.0)), task]
	_news_for -= delta
	_news.visible = _news_for > 0.0
	if _news.visible:
		var ahead := player.head_position() + player.facing() * Vector3(0, 0.25, -2.6)
		_news.global_position = _news.global_position.lerp(ahead, 1.0 - exp(-4.0 * delta))
