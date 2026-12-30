class_name Models
## The shapes of guns, attachments, magazines and hands.

const METAL := Color(0.13, 0.135, 0.15)
const DARK := Color(0.07, 0.072, 0.08)
const POLY := Color(0.17, 0.175, 0.17)
const TAN := Color(0.47, 0.40, 0.30)
const GREEN := Color(0.15, 1.0, 0.25)
const ORANGE := Color(1.0, 0.45, 0.05)
const LENS_HEIGHT := 0.033

const BLACK := Color(0.33, 0.335, 0.35)        # finished metal; the texture darkens it
const COAL := Color(0.24, 0.243, 0.25)
const BARREL := Color(0.62, 0.62, 0.63)
const PLASTIC := Color(0.25, 0.25, 0.255)
const HOLE := Color(0.02, 0.02, 0.02)
static var _gun_cache := {}

static func _v(numbers: Array) -> Array:
	var out := []
	for i in range(0, numbers.size(), 2):
		out.append(Vector2(numbers[i], numbers[i + 1]) / 1000.0)
	return out

## Made once, then shared.
static func _kept(key: String, build: Callable) -> MeshInstance3D:
	if not _gun_cache.has(key):
		var made: Solid = build.call()
		var node := made.node()
		_gun_cache[key] = node.mesh
		node.free()
	var instance := MeshInstance3D.new()
	instance.mesh = _gun_cache[key]
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance

## A part of the IWS rifle, made ready by tools/pack_iws.gd.
static func _iws(part: String) -> MeshInstance3D:
	if not _gun_cache.has("iws_" + part):
		var mesh: ArrayMesh = load("res://models/iws_%s.res" % part)
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, Solid.material(Solid.METAL if mesh.surface_get_name(i) == "metal" else Solid.POLYMER))
		_gun_cache["iws_" + part] = mesh
	return _kept("iws_" + part, Callable())

static func body(id: String) -> MeshInstance3D:
	if id == "iws":
		var gun := _iws("body")
		gun.add_child(_kept("iws_posts", _iws_posts))
		return gun
	return _kept(id + "_body", _pistol_body if id == "pistol" else _rifle_body)

static func slide(id: String) -> MeshInstance3D:
	if id == "iws":
		return _iws("slide")
	return _kept(id + "_slide", _pistol_slide if id == "pistol" else _rifle_handle)

static func magazine(id: String) -> MeshInstance3D:
	if id == "iws":
		return _iws("mag")
	return _kept(id + "_mag", _pistol_mag if id == "pistol" else _rifle_mag)

# All profiles below are in millimetres: forward, up.

static func _pistol_body() -> Solid:
	var s := Solid.new()
	# Polymer frame, with a raked grip, finger grooves and a flared bottom
	s.profile(_v([136,47, 136,58, 131,62, -34,62, -47,58, -54,53, -50,47, -38,40, 20,40, 60,42, 74,45]), 0.0285, PLASTIC, Solid.POLYMER, 0.0022)
	s.profile(_v([-42,50, -38,36, -42,18, -47,0, -53,-25, -60,-58, -17,-60, -13,-46, -8,-33, -4,-19, 1,-5, 5,8, 9,24, 16,36, 26,44, 20,50]), 0.0290, PLASTIC, Solid.POLYMER, 0.0050)
	for up in [-40, -22, -4]:                           # finger grooves
		s.bar(_v([-11 + (up + 40) * 0.3 - 6,up - 6, -12.5 + (up + 40) * 0.3,up, -13 + (up + 40) * 0.3 + 4,up + 6]), 0.0050, 0.0180, PLASTIC, Solid.POLYMER)
	# Side panels with thumb rest
	for side in [-1.0, 1.0]:
		s.profile(_v([-36,28, -40,10, -47,-20, -55,-52, -20,-52, -14,-28, -6,0, 0,24]), 0.0016, PLASTIC.darkened(0.12), Solid.POLYMER, 0.0007, side * 0.0148)
	s.bar(_v([22,41, 20,28, 24,17, 34,13, 52,13, 66,16, 71,22, 70,32, 74,45]), 0.0042, 0.0125, PLASTIC, Solid.POLYMER)
	s.bar(_v([37,40, 40,33, 40,26, 36,19]), 0.0046, 0.0072, COAL, Solid.POLYMER)
	s.bar(_v([39.5,37, 42.6,31, 42.2,25, 39,21]), 0.0016, 0.0026, HOLE.lightened(0.1), Solid.POLYMER)
	# Rail slot and serial plate under the front
	s.block(Vector3(0, 0.0455, -0.108), Vector3(0.0292, 0.0028, 0.0055), HOLE, Solid.POLYMER)
	s.block(Vector3(0, 0.0455, -0.121), Vector3(0.0292, 0.0028, 0.0055), HOLE, Solid.POLYMER)
	s.block(Vector3(0, 0.0452, -0.088), Vector3(0.011, 0.0012, 0.022), BARREL)
	# Slide stop, takedown lever, magazine button and pins
	s.profile(_v([-20,58, -20,61.5, 6,61.5, 20,58, 20,55.5, 4,57]), 0.0022, BLACK, Solid.METAL, 0.0006, -0.0150)
	for side in [-1.0, 1.0]:
		s.block(Vector3(side * 0.0148, 0.0565, -0.048), Vector3(0.0016, 0.0042, 0.0095), BLACK)
		s.tube(Vector3(side * 0.0143, 0.0520, -0.029), 0.0017, 0.0012, BLACK, Solid.METAL, 0, 10)
		s.tube(Vector3(side * 0.0143, 0.0455, 0.034), 0.0014, 0.0012, BLACK, Solid.METAL, 0, 10)
	s.block(Vector3(-0.0155, 0.0300, -0.0085), Vector3(0.0034, 0.0085, 0.0075), COAL, Solid.POLYMER, 0.0015)
	# Barrel and guide rod, seen when the slide is back
	s.tube(Vector3(0, 0.076, -0.0845), 0.0070, 0.1160, BARREL)
	s.tube(Vector3(0, 0.0655, -0.080), 0.0038, 0.1000, COAL)
	s.tube(Vector3(0, 0.076, -0.1428), 0.0046, 0.0006, HOLE)
	return s

static func _pistol_slide() -> Solid:
	var s := Solid.new()
	# Front part, nose rounded off
	s.profile(_v([10,62.5, 134,62.5, 140,66, 141,72, 141,86, 138,91, 133,93, 10,93]), 0.0256, BLACK, Solid.METAL, 0.0034)
	# Rear part, cut into grip grooves
	s.profile(_v([-46,64, -46,90, -44,93, 11,93, 11,62.5, -44,62.5]), 0.0232, BLACK.darkened(0.25), Solid.METAL, 0.0028)
	s.profile(_v([-6,62.5, 11,62.5, 11,93, -6,93]), 0.0256, BLACK, Solid.METAL, 0.0034)
	s.profile(_v([-46.5,64, -46.5,91, -45,93, -41,93, -41,62.5, -45,62.5]), 0.0256, BLACK, Solid.METAL, 0.0030)
	for i in 7:
		s.block(Vector3(0, 0.0772, 0.0372 - i * 0.0048), Vector3(0.0255, 0.0290, 0.0026), BLACK, Solid.METAL, 0.0011)
	# Ejection port with the barrel block showing, and the extractor
	s.block(Vector3(0.0040, 0.0872, -0.0270), Vector3(0.0186, 0.0126, 0.0320), HOLE.lightened(0.05), Solid.METAL, 0.0008)
	s.block(Vector3(0.0036, 0.0874, -0.0275), Vector3(0.0184, 0.0130, 0.0285), BARREL, Solid.METAL, 0.0016)
	s.block(Vector3(0.0126, 0.0790, -0.0050), Vector3(0.0012, 0.0034, 0.0130), BLACK.lightened(0.08))
	# Muzzle end: barrel hole and guide rod
	s.tube(Vector3(0, 0.0760, -0.1412), 0.0083, 0.0008, HOLE)
	s.tube(Vector3(0, 0.0660, -0.1405), 0.0036, 0.0012, COAL, Solid.POLYMER)
	# Back plate
	s.block(Vector3(0, 0.0760, 0.0468), Vector3(0.0150, 0.0220, 0.0012), COAL, Solid.POLYMER)
	# Sights
	s.block(Vector3(0, 0.0965, -0.132), Vector3(0.0035, 0.0105, 0.0055), COAL)
	s.block(Vector3(0, 0.0935, 0.036), Vector3(0.0190, 0.0030, 0.0080), COAL)
	for side in [-1.0, 1.0]:
		s.block(Vector3(side * 0.0065, 0.0975, 0.037), Vector3(0.0060, 0.0090, 0.0060), COAL)
	return s

static func _pistol_mag() -> Solid:
	var s := Solid.new()
	s.profile(_v([-5,0, -37,0, -41,-20, -61,-94, -29,-94, -10,-20]), 0.0205, COAL, Solid.POLYMER, 0.0030)
	s.profile(_v([-22,-93, -66,-93, -68,-97, -67,-102, -23,-102, -19,-98]), 0.0285, PLASTIC, Solid.POLYMER, 0.0026)
	s.tube(Vector3(0, 0.0015, 0.019), 0.0046, 0.0190, Color(0.85, 0.62, 0.25))
	s.tube(Vector3(0, 0.0015, 0.0065), 0.0045, 0.0070, Color(0.72, 0.42, 0.25), Solid.METAL, 2, 14, 0.0012)
	return s

static func _rifle_body() -> Solid:
	var s := Solid.new()
	# Upper receiver
	s.profile(_v([-100,54, 118,54, 118,92, 112,99, -92,99, -100,94]), 0.0315, BLACK, Solid.METAL, 0.0050)
	s.profile(_v([-104,60, -96,56, -96,88, -104,84]), 0.0300, BLACK, Solid.METAL, 0.0030)
	# Lower receiver with the magazine well
	s.profile(_v([-100,57, -103,48, -92,34, -46,28, -20,22, 40,20, 50,16, 52,4, 116,2, 119,8, 119,57]), 0.0300, BLACK.darkened(0.06), Solid.METAL, 0.0030)
	s.profile(_v([49,2, 119,0, 121,7, 121,16, 50,17]), 0.0340, BLACK.darkened(0.06), Solid.METAL, 0.0035)
	# Grip: raked, with a finger swell and ribs down the back
	s.profile(_v([-8,30, -46,31, -52,24, -50,14, -57,-10, -69,-52, -66,-60, -33,-64, -29,-58, -22,-34, -14,-24, -15,-14, -9,0, -3,14]), 0.0275, PLASTIC, Solid.POLYMER, 0.0070)
	for side in [-1.0, 1.0]:
		s.profile(_v([-20,14, -44,14, -61,-48, -36,-52, -26,-24, -17,0]), 0.0014, PLASTIC.darkened(0.15), Solid.POLYMER, 0.0006, side * 0.0140)
	# Trigger and guard
	s.bar(_v([-6,20, 0,5, 8,1, 40,1, 50,5]), 0.0032, 0.0110, BLACK)
	s.bar(_v([22,22, 25,15, 24,9, 20,4]), 0.0036, 0.0065, COAL)
	# Right side: ejection port, dust cover, deflector, forward assist, magazine button
	s.block(Vector3(0.0151, 0.0770, -0.0420), Vector3(0.0022, 0.0165, 0.0640), HOLE, Solid.METAL, 0.0004)
	s.block(Vector3(0.0156, 0.0772, -0.0410), Vector3(0.0018, 0.0130, 0.0560), BARREL, Solid.METAL, 0.0006)
	s.block(Vector3(0.0172, 0.0668, -0.0420), Vector3(0.0022, 0.0060, 0.0640), BLACK.lightened(0.05), Solid.METAL, 0.0008)
	s.profile(_v([-6,68, 8,68, 8,88, -2,88]), 0.0070, BLACK, Solid.METAL, 0.0024, 0.0175)
	s.tube(Vector3(0.0190, 0.0790, 0.0420), 0.0062, 0.0240, BLACK, Solid.METAL, 2, 16)
	s.tube(Vector3(0.0190, 0.0790, 0.0560), 0.0048, 0.0060, COAL, Solid.METAL, 2, 16)
	s.tube(Vector3(0.0165, 0.0440, -0.0440), 0.0050, 0.0040, COAL, Solid.METAL, 0, 14)
	# Left side: bolt catch and selector
	s.profile(_v([38,36, 46,36, 47,56, 41,62, 36,56]), 0.0040, COAL, Solid.METAL, 0.0012, -0.0165)
	s.tube(Vector3(-0.0160, 0.0420, 0.0220), 0.0058, 0.0036, COAL, Solid.METAL, 0, 14)
	s.profile(_v([-24,45, -4,43.5, -4,40.5, -24,39]), 0.0032, COAL, Solid.METAL, 0.0010, -0.0180)
	for side in [-1.0, 1.0]:
		for pin in [Vector2(-0.084, 0.048), Vector2(0.104, 0.048), Vector2(0.004, 0.041), Vector2(0.026, 0.037)]:
			s.tube(Vector3(side * 0.0153, pin.y, -pin.x), 0.0032, 0.0014, COAL, Solid.METAL, 0, 12)
	# Railed handguard
	s.tube(Vector3(0, 0.072, -0.2720), 0.0205, 0.3020, COAL, Solid.METAL, 2, 8)
	s.tube(Vector3(0, 0.072, -0.1230), 0.0225, 0.0100, BLACK, Solid.METAL, 2, 24)
	s.tube(Vector3(0, 0.072, -0.4260), 0.0225, 0.0060, BLACK, Solid.METAL, 2, 24)
	s.rail(-0.092, 0.422, Vector2(0, 0.072), 0.0350, 0, BLACK)
	s.block(Vector3(0, 0.0980, -0.2720), Vector3(0.0165, 0.0110, 0.3020), BLACK, Solid.METAL, 0.0004)
	for turn in [90, 180, 270]:
		s.rail(0.130, 0.420, Vector2(0, 0.072), 0.0230, turn, BLACK)
	for i in 7:                                        # cooling holes
		for side in [-1.0, 1.0]:
			for up in [-1.0, 1.0]:
				s.block(Vector3(side * 0.0137, 0.072 + up * 0.0137, -0.150 - i * 0.040), Vector3(0.0060, 0.0060, 0.0200), HOLE, Solid.METAL, 0.0002)
	# Barrel, gas block and flash hider
	s.tube(Vector3(0, 0.072, -0.4720), 0.0084, 0.0900, BARREL.darkened(0.45))
	s.tube(Vector3(0, 0.072, -0.4460), 0.0120, 0.0240, BLACK)
	s.tube(Vector3(0, 0.072, -0.5120), 0.0100, 0.0060, COAL)
	s.tube(Vector3(0, 0.072, -0.5370), 0.0109, 0.0440, BLACK)
	for i in 5:
		var a := TAU * i / 6.0 - PI / 6.0
		var slot := Vector3(cos(a) * 0.0098, 0.072 + sin(a) * 0.0098, -0.5400)
		s.block(slot, Vector3(0.0032, 0.0032, 0.0250), HOLE, Solid.METAL, 0.0001)
	s.tube(Vector3(0, 0.072, -0.5593), 0.0056, 0.0008, HOLE)
	# Buffer tube, castle nut and sliding stock
	s.tube(Vector3(0, 0.072, 0.1700), 0.0147, 0.1500, COAL)
	s.tube(Vector3(0, 0.072, 0.1090), 0.0172, 0.0090, BLACK, Solid.METAL, 2, 10)
	s.profile(_v([-172,92, -166,84, -168,58, -186,50, -214,46, -252,16, -296,-24, -318,-26, -318,94, -300,96, -180,96]), 0.0300, PLASTIC, Solid.POLYMER, 0.0065)
	s.profile(_v([-190,84, -196,60, -262,38, -300,2, -302,84]), 0.0316, PLASTIC.darkened(0.15), Solid.POLYMER, 0.0010)
	s.profile(_v([-184,46, -190,40, -226,34, -224,44]), 0.0180, COAL, Solid.POLYMER, 0.0016)
	s.profile(_v([-316,-27, -324,-26, -328,-10, -328,84, -324,95, -316,95]), 0.0330, HOLE.lightened(0.07), Solid.POLYMER, 0.0045)
	# Folding iron sights
	s.block(Vector3(0, 0.1160, -0.4050), Vector3(0.0230, 0.0080, 0.0260), COAL)
	s.block(Vector3(0, 0.1300, -0.4050), Vector3(0.0034, 0.0240, 0.0042), COAL)
	for side in [-1.0, 1.0]:
		s.profile(_v([394,118, 416,118, 411,146, 400,146]), 0.0026, COAL, Solid.METAL, 0.0008, side * 0.0098)
	s.block(Vector3(0, 0.1160, 0.0750), Vector3(0.0230, 0.0080, 0.0240), COAL)
	for side in [-1.0, 1.0]:
		s.block(Vector3(side * 0.0085, 0.1330, 0.0750), Vector3(0.0034, 0.0270, 0.0060), COAL)
	return s

static func _rifle_handle() -> Solid:
	var s := Solid.new()
	s.block(Vector3(0, 0.0965, 0.0650), Vector3(0.0130, 0.0070, 0.0900), COAL)
	s.profile(_v([-102,93, -110,93, -115,97, -114,101, -102,101]), 0.0460, COAL, Solid.METAL, 0.0022)
	s.block(Vector3(-0.0205, 0.0970, 0.0990), Vector3(0.0080, 0.0064, 0.0140), BLACK, Solid.METAL, 0.0014)
	return s

static func _rifle_mag() -> Solid:
	var s := Solid.new()
	var steel := Color(0.36, 0.37, 0.38)
	s.profile(_v([30,0, -31,0, -31,-60, -28,-95, -21,-130, -11,-166, 47,-181, 38,-145, 32,-105, 30,-65]), 0.0222, steel, Solid.METAL, 0.0022)
	for f in [-14, 0, 14]:                              # pressed ribs
		s.bar(_v([f,-50, f + 1,-75, f + 4,-105, f + 10,-135, f + 18,-160]), 0.0046, 0.0238, steel.darkened(0.1))
	s.profile(_v([-12,-165, 48,-181, 51,-187, -12,-171]), 0.0262, steel.darkened(0.1), Solid.METAL, 0.0012)
	s.tube(Vector3(0, 0.0030, 0.0080), 0.0047, 0.0360, Color(0.85, 0.62, 0.25))
	s.tube(Vector3(0, 0.0030, -0.0180), 0.0028, 0.0160, Color(0.72, 0.42, 0.25), Solid.METAL, 2, 14, 0.0006)
	return s

static func _iws_posts() -> Solid:
	var s := Solid.new()
	s.block(Vector3(0, 0.1155, -0.400), Vector3(0.0200, 0.0090, 0.0200), BLACK)
	s.block(Vector3(0, 0.1300, -0.400), Vector3(0.0040, 0.0220, 0.0060), BLACK)
	s.block(Vector3(0, 0.1155, 0.045), Vector3(0.0220, 0.0090, 0.0160), BLACK)
	for side in [-1.0, 1.0]:
		s.block(Vector3(side * 0.0085, 0.1320, 0.045), Vector3(0.0050, 0.0260, 0.0040), BLACK)
	return s

## Glowing dots on the iron sights: one green at the front, two orange at the back.
## Line all three up and put the green one on the target. Shots land on the green dot.
static func sights(id: String) -> MeshInstance3D:
	var s := Shape.new()
	if id == "pistol":
		s.box(Vector3(0, 0.100, -0.132), Vector3(0.0045, 0.0045, 0.0062), GREEN)
		for side in [-1.0, 1.0]:
			s.box(Vector3(side * 0.0065, 0.100, 0.0405), Vector3(0.002, 0.002, 0.002), ORANGE)
	elif id == "iws":
		s.box(Vector3(0, 0.143, -0.400), Vector3(0.0045, 0.0045, 0.0062), GREEN)
		for side in [-1.0, 1.0]:
			s.box(Vector3(side * 0.0085, 0.143, 0.0475), Vector3(0.0014, 0.0014, 0.002), ORANGE)
	else:
		s.box(Vector3(0, 0.143, -0.405), Vector3(0.0045, 0.0045, 0.0062), GREEN)
		for side in [-1.0, 1.0]:
			s.box(Vector3(side * 0.0085, 0.143, 0.0775), Vector3(0.0014, 0.0014, 0.002), ORANGE)
	var node := s.node("Sights")
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	node.material_override = glow
	return node

static func part(id: String) -> Node3D:
	if id == "suppressor":
		return _kept("suppressor", func():
			var s := Solid.new().tube(Vector3(0, 0, -0.0800), 0.0190, 0.1660, BLACK, Solid.METAL, 2, 32)
			s.tube(Vector3(0, 0, 0.0010), 0.0175, 0.0060, COAL, Solid.METAL, 2, 32)
			s.tube(Vector3(0, 0, -0.1640), 0.0170, 0.0040, COAL, Solid.METAL, 2, 32)
			for i in 6:
				s.tube(Vector3(0, 0, -0.0080 - i * 0.0050), 0.0197, 0.0026, COAL, Solid.METAL, 2, 32)
			return s.tube(Vector3(0, 0, -0.1663), 0.0060, 0.0008, HOLE))
	var root := Node3D.new()
	root.add_child(_kept("red_dot", func():
		var s := Solid.new()
		s.block(Vector3(0, 0.0045, 0), Vector3(0.0300, 0.0090, 0.0400), COAL, Solid.METAL, 0.0018)
		s.block(Vector3(0, 0.0125, -0.0060), Vector3(0.0350, 0.0060, 0.0260), BLACK, Solid.METAL, 0.0018)
		s.block(Vector3(0, 0.0530, -0.0080), Vector3(0.0370, 0.0050, 0.0200), BLACK, Solid.METAL, 0.0018)
		for side in [-1.0, 1.0]:
			s.block(Vector3(side * 0.0170, 0.0330, -0.0080), Vector3(0.0036, 0.0400, 0.0200), BLACK, Solid.METAL, 0.0012)
			s.tube(Vector3(side * 0.0165, 0.0060, 0.0100), 0.0040, 0.0060, BLACK, Solid.METAL, 0, 14)
		s.tube(Vector3(0.0200, 0.0150, -0.0060), 0.0060, 0.0050, COAL, Solid.METAL, 0, 16)
		return s))
	var lens := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.035)
	var material := ShaderMaterial.new()
	material.shader = load("res://scripts/red_dot.gdshader")
	material.render_priority = 2          # after the signs, so they don't show on the glass
	quad.material = material
	lens.mesh = quad
	lens.position = Vector3(0, LENS_HEIGHT, -0.008)
	root.add_child(lens)
	return root

static func hand(right: bool, closed: bool) -> Shape:
	var glove := Color(0.20, 0.21, 0.19)
	var pad := Color(0.10, 0.10, 0.10)
	var side := -1.0 if right else 1.0      # which way the thumb is
	var s := Shape.new()
	s.box(Vector3(0, 0, 0.02), Vector3(0.03, 0.085, 0.085), glove)
	s.box(Vector3(-side * 0.016, 0, 0.015), Vector3(0.006, 0.07, 0.06), pad)
	s.tube(Vector3(0, 0, 0.09), 0.033, 0.06, pad)
	for i in 4:
		var y := 0.031 - i * 0.021
		if closed:
			s.box(Vector3(0, y, -0.034), Vector3(0.026, 0.018, 0.03), glove)
			s.box(Vector3(side * 0.02, y, -0.03), Vector3(0.018, 0.018, 0.03), glove)
		else:
			s.box(Vector3(0, y, -0.062), Vector3(0.018, 0.017, 0.085 - absf(i - 1) * 0.008), glove)
	if closed:
		s.box(Vector3(side * 0.022, 0.046, -0.015), Vector3(0.018, 0.018, 0.055), glove)
	else:
		s.box(Vector3(side * 0.03, 0.036, -0.02), Vector3(0.018, 0.018, 0.06), glove, Vector3(25, -side * 25, 0))
	return s
