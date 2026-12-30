class_name Models
## The shapes of guns, attachments, magazines and hands.

const METAL := Color(0.13, 0.135, 0.15)
const DARK := Color(0.07, 0.072, 0.08)
const POLY := Color(0.17, 0.175, 0.17)
const TAN := Color(0.47, 0.40, 0.30)
const GREEN := Color(0.15, 1.0, 0.25)
const ORANGE := Color(1.0, 0.45, 0.05)
const LENS_HEIGHT := 0.033

static func body(id: String) -> Shape:
	var s := Shape.new()
	if id == "pistol":
		s.box(Vector3(0, -0.012, 0.012), Vector3(0.028, 0.095, 0.046), POLY, Vector3(-12, 0, 0))
		s.box(Vector3(0, 0.043, -0.04), Vector3(0.026, 0.03, 0.17), POLY)
		s.box(Vector3(0, 0.0, -0.052), Vector3(0.012, 0.005, 0.05), POLY)
		s.box(Vector3(0, 0.016, -0.076), Vector3(0.012, 0.034, 0.005), POLY)
		s.box(Vector3(0, 0.018, -0.04), Vector3(0.007, 0.024, 0.007), DARK, Vector3(15, 0, 0))
		s.tube(Vector3(0, 0.076, -0.09), 0.0075, 0.124, DARK)
		return s
	s.box(Vector3(0, -0.012, 0.012), Vector3(0.03, 0.1, 0.042), POLY, Vector3(-18, 0, 0))
	s.box(Vector3(0, 0.05, -0.02), Vector3(0.042, 0.05, 0.24), METAL)
	s.box(Vector3(0, 0.086, -0.02), Vector3(0.036, 0.034, 0.24), METAL)
	s.box(Vector3(0, 0.017, -0.085), Vector3(0.034, 0.03, 0.072), METAL)
	s.box(Vector3(0, 0.0, -0.036), Vector3(0.012, 0.005, 0.045), METAL)
	s.box(Vector3(0, 0.015, -0.026), Vector3(0.007, 0.026, 0.007), DARK, Vector3(15, 0, 0))
	s.box(Vector3(0, 0.072, -0.285), Vector3(0.044, 0.05, 0.28), TAN)
	for i in 6:
		s.box(Vector3(0, 0.072, -0.185 - i * 0.042), Vector3(0.046, 0.016, 0.022), DARK)
	s.box(Vector3(0, 0.107, -0.16), Vector3(0.022, 0.009, 0.53), DARK)
	s.tube(Vector3(0, 0.072, -0.485), 0.0095, 0.13, DARK)
	s.tube(Vector3(0, 0.072, -0.54), 0.013, 0.04, DARK)
	s.tube(Vector3(0, 0.072, 0.17), 0.016, 0.15, DARK)
	s.box(Vector3(0, 0.055, 0.24), Vector3(0.034, 0.085, 0.13), TAN)
	s.box(Vector3(0, 0.045, 0.31), Vector3(0.034, 0.12, 0.018), DARK)
	# Iron sights. The bright dots are in sights().
	s.box(Vector3(0, 0.124, -0.405), Vector3(0.012, 0.028, 0.012), DARK)
	s.box(Vector3(0, 0.138, -0.405), Vector3(0.003, 0.010, 0.004), DARK)
	for side in [-1.0, 1.0]:
		s.box(Vector3(side * 0.0085, 0.13, 0.075), Vector3(0.003, 0.03, 0.006), DARK)
	s.box(Vector3(0, 0.124, 0.075), Vector3(0.018, 0.026, 0.008), DARK)
	return s

static func slide(id: String) -> Shape:
	var s := Shape.new()
	if id == "pistol":
		s.box(Vector3(0, 0.077, -0.047), Vector3(0.027, 0.032, 0.188), METAL)
		for i in 5:
			s.box(Vector3(0, 0.077, 0.018 + i * 0.006), Vector3(0.0285, 0.024, 0.0025), DARK)
		s.box(Vector3(0.0125, 0.085, -0.03), Vector3(0.004, 0.014, 0.036), DARK)
		s.box(Vector3(0, 0.0965, -0.132), Vector3(0.0035, 0.010, 0.005), DARK)
		for side in [-1.0, 1.0]:
			s.box(Vector3(side * 0.0065, 0.0965, 0.038), Vector3(0.006, 0.011, 0.006), DARK)
		return s
	s.box(Vector3(0, 0.099, 0.108), Vector3(0.05, 0.01, 0.018), DARK)
	s.box(Vector3(0, 0.099, 0.06), Vector3(0.014, 0.008, 0.09), DARK)
	return s

## Glowing dots on the iron sights: one green at the front, two orange at the back.
## Line all three up and put the green one on the target. Shots land on the green dot.
static func sights(id: String) -> MeshInstance3D:
	var s := Shape.new()
	if id == "pistol":
		s.box(Vector3(0, 0.100, -0.132), Vector3(0.0045, 0.0045, 0.0062), GREEN)
		for side in [-1.0, 1.0]:
			s.box(Vector3(side * 0.0065, 0.100, 0.0405), Vector3(0.002, 0.002, 0.002), ORANGE)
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

static func magazine(id: String) -> Shape:
	var s := Shape.new()
	if id == "pistol":
		s.box(Vector3(0, -0.05, 0), Vector3(0.02, 0.1, 0.032), METAL, Vector3(-12, 0, 0))
		s.box(Vector3(0, -0.102, 0.011), Vector3(0.027, 0.009, 0.044), DARK, Vector3(-12, 0, 0))
		s.box(Vector3(0, 0.002, -0.001), Vector3(0.009, 0.009, 0.026), Color(0.85, 0.65, 0.25))
	else:
		s.box(Vector3(0, -0.045, 0), Vector3(0.024, 0.1, 0.06), DARK, Vector3(4, 0, 0))
		s.box(Vector3(0, -0.125, -0.012), Vector3(0.024, 0.085, 0.06), DARK, Vector3(14, 0, 0))
		s.box(Vector3(0, -0.168, -0.023), Vector3(0.029, 0.01, 0.066), POLY, Vector3(14, 0, 0))
		s.box(Vector3(0, 0.006, 0), Vector3(0.011, 0.01, 0.05), Color(0.85, 0.65, 0.25))
	return s

static func part(id: String) -> Node3D:
	if id == "suppressor":
		return Shape.new().tube(Vector3(0, 0, -0.08), 0.0185, 0.17, DARK, 2, 16).tube(Vector3(0, 0, -0.006), 0.0195, 0.02, METAL, 2, 16).tube(Vector3(0, 0, -0.1655), 0.006, 0.001, Color.BLACK).node()
	var root := Node3D.new()
	var s := Shape.new()
	s.box(Vector3(0, 0.006, 0), Vector3(0.026, 0.012, 0.044), DARK)
	s.box(Vector3(0, 0.0135, -0.008), Vector3(0.036, 0.005, 0.016), METAL)
	s.box(Vector3(0, 0.0525, -0.008), Vector3(0.036, 0.005, 0.016), METAL)
	for side in [-1.0, 1.0]:
		s.box(Vector3(side * 0.0165, 0.033, -0.008), Vector3(0.004, 0.036, 0.016), METAL)
	root.add_child(s.node())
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
