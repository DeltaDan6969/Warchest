extends SceneTree
## Soldiers, step 2 of 2. Run in a scratch Godot project that holds the Rocketbox .fbx files:
##   godot --headless --path <that project> --script build.gd
## Writes out/soldier_N.res (one mesh, fewer bones, hands closed on a rifle), out/soldier_rig.res and out/soldier_moves.res.
## Soldiers here stand facing +Z with their right hand at -X.

const KEEP := ["Bip01", "Bip01 Pelvis", "Bip01 Spine", "Bip01 Spine1", "Bip01 Spine2", "Bip01 Neck", "Bip01 Head",
	"Bip01 L Clavicle", "Bip01 L UpperArm", "Bip01 L Forearm", "Bip01 L Hand", "Bip01 R Clavicle", "Bip01 R UpperArm", "Bip01 R Forearm", "Bip01 R Hand",
	"Bip01 L Thigh", "Bip01 L Calf", "Bip01 L Foot", "Bip01 L Toe0", "Bip01 R Thigh", "Bip01 R Calf", "Bip01 R Foot", "Bip01 R Toe0"]
const PLACES := {"body": Rect2(0, 0, 0.5, 0.5), "head": Rect2(0.5, 0, 0.5, 0.5), "helmet": Rect2(0, 0.5, 0.5, 0.5), "equipment": Rect2(0.5, 0.5, 0.5, 0.25), "extra": Rect2(0.5, 0.75, 0.25, 0.25)}
var sk: Skeleton3D

func bone(name: String) -> int: return sk.find_bone("Bip01 " + name if name else "Bip01")
func at(name: String) -> Transform3D: return whole(bone(name))

## Where a bone is now. Worked out here because the skeleton only keeps this up to date in a running game.
func whole(i: int) -> Transform3D:
	var t := Transform3D.IDENTITY
	while i >= 0:
		t = sk.get_bone_pose(i) * t
		i = sk.get_bone_parent(i)
	return t
func rest(name: String) -> Transform3D: return sk.get_bone_global_rest(bone(name))

## Turns a bone so it has [basis] in the world, leaving where it is.
func turn(name: String, basis: Basis) -> void:
	var i := bone(name)
	var parent := sk.get_bone_parent(i)
	var above := whole(parent).basis if parent >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(i, (above.inverse() * basis).get_rotation_quaternion())

func aim_bone(name: String, way: Vector3) -> void:
	var now := at(name).basis.orthonormalized()
	turn(name, Basis(Quaternion(now.x, way.normalized())) * now)

## Bends a two-bone limb so its end reaches [target], with the joint pushed towards [pole].
func reach(upper: String, lower: String, end: String, target: Vector3, pole: Vector3) -> void:
	var from := at(upper).origin
	var a := rest(upper).origin.distance_to(rest(lower).origin)
	var b := rest(lower).origin.distance_to(rest(end).origin)
	var line := target - from
	var far := clampf(line.length(), absf(a - b) + 0.01, a + b - 0.004)
	line = line.normalized()
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var out := (pole - line * pole.dot(line)).normalized() * sqrt(maxf(a * a - along * along, 0.0))
	aim_bone(upper, line * along + out)
	aim_bone(lower, from + line * far - at(lower).origin)

func set_hand(side: String, basis: Basis) -> void:
	# Half the wrist's twist goes into the forearm, as in a real arm.
	var fore := at(side + " Forearm").basis.orthonormalized()
	var usual := rest(side + " Forearm").basis.inverse() * rest(side + " Hand").basis
	var want := (basis * usual.inverse()).orthonormalized()
	var y := want.y - fore.x * want.y.dot(fore.x)
	if y.length() > 0.2:
		turn(side + " Forearm", Basis(fore.x, fore.y.signed_angle_to(y.normalized(), fore.x) * 0.5) * fore)
	turn(side + " Hand", basis)

const PALM := 0.028
func right_hand() -> Basis:            # in the gun's own space, seen from behind it
	var fingers := Vector3(0.0, -0.28, 0.96).normalized()
	var palm := Vector3.RIGHT
	return Basis(fingers, palm, fingers.cross(palm))
func left_hand() -> Basis:
	var fingers := Vector3(-0.62, 0.05, 0.78).normalized()
	var palm := (Vector3.UP - fingers * fingers.y).normalized()
	return Basis(fingers, palm, fingers.cross(palm))

## Puts both hands on a rifle whose grip is at [grip], pointing along [ahead].
func hold(grip: Vector3, ahead: Vector3, roll := 0.0) -> void:
	var gun := Basis.looking_at(-ahead, Vector3.UP) * Basis(Vector3.BACK, roll)      # +Z is where it points
	var r := gun * right_hand()
	reach("R UpperArm", "R Forearm", "R Hand", grip + gun * Vector3(0, -0.02, 0) - r.x * 0.08 - r.y * PALM, Vector3(-0.55, -0.8, -0.3))
	set_hand("R", r)
	var l := gun * left_hand()
	reach("L UpperArm", "L Forearm", "L Hand", grip + gun * Vector3(0.0, 0.040, 0.30) - l.x * 0.085 - l.y * (PALM + 0.02), Vector3(0.5, -0.85, 0.0))
	set_hand("L", l)

func chest(lean: float, yaw: float, much: float) -> void:
	for part in [["Spine", 0.35], ["Spine1", 0.7], ["Spine2", 1.0]]:
		var want := Basis(Vector3.UP, deg_to_rad(yaw * part[1])) * Basis(Vector3.RIGHT, deg_to_rad(lean * part[1])) * rest(part[0]).basis
		turn(part[0], at(part[0]).basis.orthonormalized().slerp(want.orthonormalized(), much))

func face(down := 0.0, tilt := 0.0) -> void:
	var want := Basis(Vector3.BACK, deg_to_rad(tilt)) * Basis(Vector3.RIGHT, deg_to_rad(down))
	turn("Neck", at("Neck").basis.orthonormalized().slerp((want * rest("Neck").basis).orthonormalized(), 0.6))
	turn("Head", (want * rest("Head").basis).orthonormalized())

func shoulder_aim() -> void:
	var s := at("R UpperArm").origin
	hold(Vector3(s.x + 0.075, s.y + 0.045, s.z + 0.335), Vector3.BACK)

func stance(sway := 0.0) -> void:
	sk.reset_bone_poses()
	sk.set_bone_pose_position(bone(""), Vector3(0, 0.845 + sway, 0))
	reach("L Thigh", "L Calf", "L Foot", Vector3(0.13, 0.102, 0.17), Vector3(0.15, 0, 1))
	reach("R Thigh", "R Calf", "R Foot", Vector3(-0.15, 0.102, -0.16), Vector3(-0.35, 0, 1))
	turn("L Foot", rest("L Foot").basis.orthonormalized())
	turn("R Foot", Basis(Vector3.UP, deg_to_rad(-30)) * rest("R Foot").basis.orthonormalized())
	chest(9.0 + sway * 60.0, -26.0, 1.0)
	face(4.0, -7.0)

func play(clip: Animation, time: float) -> void:
	sk.reset_bone_poses()
	for t in clip.get_track_count():
		var name := str(clip.track_get_path(t)).get_slice(":", 1)
		if not name in KEEP:
			continue
		if clip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(sk.find_bone(name), clip.rotation_track_interpolate(t, time))
		elif name == "Bip01":
			var p := clip.position_track_interpolate(t, time)
			sk.set_bone_pose_position(sk.find_bone(name), Vector3(p.x, p.y, 0))

func clip(file: String) -> Animation:
	return load("res://%s.max.fbx" % file).instantiate().find_children("*", "AnimationPlayer", true, false)[0].get_animation("Take 001")

func bake(length: float, step: float, loop: bool, pose: Callable) -> Animation:
	var made := Animation.new()
	made.length = length
	made.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tracks := {}
	for name in KEEP:
		var t := made.add_track(Animation.TYPE_ROTATION_3D)
		made.track_set_path(t, NodePath("Skeleton3D:" + name))
		tracks[name] = t
	var root := made.add_track(Animation.TYPE_POSITION_3D)
	made.track_set_path(root, NodePath("Skeleton3D:Bip01"))
	var count := roundi(length / step)
	var before := {}
	for i in count + 1:
		var time := length * i / count
		pose.call(time)
		for name in KEEP:
			var q := sk.get_bone_pose_rotation(sk.find_bone(name)).normalized()
			if before.has(name) and before[name].dot(q) < 0.0:
				q = -q
			before[name] = q
			made.rotation_track_insert_key(tracks[name], time, q)
		made.position_track_insert_key(root, time, sk.get_bone_pose_position(bone("")))
	return made

func snapshot() -> Dictionary:
	var out := {"root": sk.get_bone_pose_position(bone(""))}
	for name in KEEP:
		out[name] = sk.get_bone_pose_rotation(sk.find_bone(name))
	return out

func lying(front: bool) -> void:
	sk.reset_bone_poses()
	var flat := Basis(Vector3.RIGHT, deg_to_rad(86.0 if front else -88.0))
	turn("", flat * rest("").basis)
	sk.set_bone_pose_position(bone(""), Vector3(0, 0.15 if front else 0.13, 0.5 if front else -0.5))
	var up := Vector3.UP
	aim_bone("L Thigh", flat * Vector3(0.22, -1, 0.0) + up * 0.02)
	aim_bone("R Thigh", flat * Vector3(-0.30, -1, 0.0) + (Vector3.ZERO if front else up * 0.42))
	aim_bone("L Calf", flat * Vector3(0.10, -1, 0.0))
	aim_bone("R Calf", flat * Vector3(-0.12, -1, 0.0) - (Vector3.ZERO if front else up * 0.36))
	aim_bone("L UpperArm", flat * Vector3(1.0, -0.15 if not front else 0.45, 0.0))
	aim_bone("L Forearm", flat * Vector3(0.7, 0.7, 0.0))
	aim_bone("R UpperArm", flat * Vector3(-0.8, -0.65, 0.0))
	aim_bone("R Forearm", flat * Vector3(-0.6, -0.8, 0.0))
	turn("Head", Basis(up, deg_to_rad(38)) * at("Head").basis.orthonormalized())

func fall(front: bool) -> Animation:
	stance(); shoulder_aim()
	var a := snapshot()
	play(clip("m_crouch_idle"), 0.0)
	chest(30.0 if front else -4.0, -12.0, 1.0)
	face(34.0, 12.0)
	aim_bone("L UpperArm", Vector3(0.45, -0.8, 0.35)); aim_bone("L Forearm", Vector3(0.2, -0.5, 0.8))
	aim_bone("R UpperArm", Vector3(-0.45, -0.8, 0.25)); aim_bone("R Forearm", Vector3(-0.1, -0.5, 0.8))
	sk.set_bone_pose_position(bone(""), Vector3(0, 0.5, 0.1 if front else -0.1))
	var b := snapshot()
	lying(front)
	var c := snapshot()
	return bake(1.0, 1.0 / 30.0, false, func(time: float):
		var first := smoothstep(0.0, 0.5, time)
		var second := pow(clampf((time - 0.22) / 0.66, 0.0, 1.0), 1.7)
		for name in KEEP:
			var own := clampf(second * (1.25 if name.contains("Arm") or name.contains("Head") else 1.0), 0.0, 1.0)
			sk.set_bone_pose_rotation(sk.find_bone(name), a[name].slerp(b[name], first).slerp(c[name], own))
		sk.set_bone_pose_position(bone(""), a.root.lerp(b.root, first).lerp(c.root, second)))

func moves() -> AnimationLibrary:
	var all := AnimationLibrary.new()
	all.add_animation("aim", bake(2.4, 0.2, true, func(time: float): stance(sin(TAU * time / 2.4) * 0.006); shoulder_aim()))
	var run := clip("m_run_neutral")
	all.add_animation("run", bake(run.length, 1.0 / 30.0, true, func(time: float):
		play(run, time)
		chest(12.0, -14.0, 0.5)
		face(3.0)
		var s := at("Spine2")
		hold(s.origin + Vector3(-0.13, -0.10, 0.27), Vector3(0.50, -0.42, 0.80), 0.25)))
	var walk := clip("m_walk_neutral")
	all.add_animation("walk", bake(walk.length, 1.0 / 30.0, true, func(time: float):
		play(walk, time)
		sk.set_bone_pose_position(bone(""), sk.get_bone_pose_position(bone("")) - Vector3(0, 0.01, 0))
		chest(10.0, -24.0, 0.9)
		face(4.0, -7.0)
		shoulder_aim()))
	var low := clip("m_crouch_idle")
	all.add_animation("crouch", bake(2.4, 0.2, true, func(time: float):
		play(low, time)
		chest(14.0, -24.0, 1.0)
		face(3.0, -7.0)
		shoulder_aim()))
	all.add_animation("fall_back", fall(false))
	all.add_animation("fall_front", fall(true))
	print("run %.2f m/s, walk %.2f m/s" % [2.357 / run.length, 1.496 / walk.length])
	return all

func close_hands() -> void:
	for side in ["L", "R"]:
		var axis := rest(side + " Hand").basis.z
		for finger in 5:
			var bends: Array = [48, 62, 40]
			if finger == 0: bends = [6, 18, 22]
			elif side == "R" and finger == 1: bends = [22, 48, 25]
			elif side == "L": bends = [34, 48, 34]
			var total := 0.0
			for joint in 3:
				var name: String = "%s Finger%d%s" % [side, finger, str(joint) if joint else ""]
				if bone(name) < 0: continue
				total += bends[joint]
				turn(name, Basis(axis, deg_to_rad(total)) * rest(name).basis.orthonormalized())

func keeper(i: int) -> int:             # which kept bone a dropped one (finger, face) moves with
	while not sk.get_bone_name(i) in KEEP:
		i = sk.get_bone_parent(i)
	return KEEP.find(sk.get_bone_name(i))

func mesh(number: int) -> void:
	var person: Node = load("res://Military_Male_0%d.fbx" % number).instantiate()
	root.add_child(person)
	sk = person.find_children("*", "Skeleton3D", true, false)[0]
	var from: MeshInstance3D = person.find_children("*", "MeshInstance3D", true, false)[0]
	sk.reset_bone_poses()
	close_hands()
	var binds: Array[Transform3D] = []
	var owner: Array[int] = []
	for b in from.skin.get_bind_count():
		var i := sk.find_bone(from.skin.get_bind_name(b)) if from.skin.get_bind_name(b) else from.skin.get_bind_bone(b)
		binds.append(whole(i) * from.skin.get_bind_pose(b))
		owner.append(keeper(i))
	var out := {Mesh.ARRAY_VERTEX: PackedVector3Array(), Mesh.ARRAY_NORMAL: PackedVector3Array(), Mesh.ARRAY_TEX_UV: PackedVector2Array(), Mesh.ARRAY_BONES: PackedInt32Array(), Mesh.ARRAY_WEIGHTS: PackedFloat32Array(), Mesh.ARRAY_INDEX: PackedInt32Array()}
	for s in from.mesh.get_surface_count():
		var part := "extra"
		for p in PLACES:
			if from.mesh.surface_get_material(s).resource_name.ends_with(p): part = p
		var a := from.mesh.surface_get_arrays(s)
		var base: int = out[Mesh.ARRAY_VERTEX].size()
		for v in a[Mesh.ARRAY_VERTEX].size():
			var p := Vector3.ZERO
			var n := Vector3.ZERO
			var share := {}
			for k in 4:
				var weight: float = a[Mesh.ARRAY_WEIGHTS][v * 4 + k]
				if weight <= 0.0: continue
				var b: int = a[Mesh.ARRAY_BONES][v * 4 + k]
				p += binds[b] * a[Mesh.ARRAY_VERTEX][v] * weight
				n += binds[b].basis * a[Mesh.ARRAY_NORMAL][v] * weight
				share[owner[b]] = share.get(owner[b], 0.0) + weight
			out[Mesh.ARRAY_VERTEX].append(p)
			out[Mesh.ARRAY_NORMAL].append(n.normalized())
			out[Mesh.ARRAY_TEX_UV].append(PLACES[part].position + a[Mesh.ARRAY_TEX_UV][v] * PLACES[part].size)
			var keys := share.keys()
			for k in 4:
				out[Mesh.ARRAY_BONES].append(keys[k] if k < keys.size() else 0)
				out[Mesh.ARRAY_WEIGHTS].append(share[keys[k]] if k < keys.size() else 0.0)
		for i in a[Mesh.ARRAY_INDEX]:
			out[Mesh.ARRAY_INDEX].append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for k in out: arrays[k] = out[k]
	var made := ImporterMesh.new()
	made.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "soldier")
	made.generate_lods(60.0, 25.0, [])
	var sizes := []
	for l in made.get_surface_lod_count(0): sizes.append(made.get_surface_lod_indices(0, l).size() / 3)
	print("soldier %d: %d triangles, further away %s" % [number, out[Mesh.ARRAY_INDEX].size() / 3, sizes])
	ResourceSaver.save(made.get_mesh(), "res://out/soldier_%d.res" % number, ResourceSaver.FLAG_COMPRESS)

func rig() -> PackedScene:
	var small := Skeleton3D.new()
	small.name = "Skeleton3D"
	for name in KEEP:
		small.add_bone(name)
	for i in KEEP.size():
		var parent := sk.get_bone_parent(sk.find_bone(KEEP[i]))
		if parent >= 0: small.set_bone_parent(i, KEEP.find(sk.get_bone_name(parent)))
		small.set_bone_rest(i, sk.get_bone_rest(sk.find_bone(KEEP[i])))
	small.reset_bone_poses()
	# The rifle's place in the right hand: grip at the origin, pointing -Z like every other gun
	var hand := right_hand()
	var wrist := Transform3D(hand, Vector3(0, -0.02, 0) - hand.x * 0.08 - hand.y * PALM)
	var held := BoneAttachment3D.new()
	held.name = "Hand"
	held.bone_name = "Bip01 R Hand"
	small.add_child(held)
	held.owner = small
	var grip := Node3D.new()
	grip.name = "Grip"
	grip.transform = wrist.affine_inverse() * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	held.add_child(grip)
	grip.owner = small
	var scene := PackedScene.new()
	scene.pack(small)
	return scene

func _init() -> void:
	DirAccess.make_dir_absolute("res://out")
	for number in [4, 3, 1]:
		mesh(number)
	sk.reset_bone_poses()
	ResourceSaver.save(rig(), "res://out/soldier_rig.scn", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(moves(), "res://out/soldier_moves.res", ResourceSaver.FLAG_COMPRESS)
	quit()
