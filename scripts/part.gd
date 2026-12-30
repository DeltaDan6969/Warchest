class_name Part extends Node3D
## An attachment: on the shop bench, in a hand or fitted to a gun.

var id := ""
var spec := {}
var home := Transform3D.IDENTITY
var hand: Hand
var weapon: Weapon
## Just taken off: don't snap straight back on until it has moved away.
var armed := true

static func create(part_id: String, at: Transform3D) -> Part:
	var part := Part.new()
	part.id = part_id
	part.name = part_id
	part.spec = Catalog.PARTS[part_id]
	part.home = at
	part.add_child(Models.part(part_id))
	return part

func grab_point() -> Vector3:
	return global_transform * (Vector3(0, 0, -0.08) if spec.slot == "muzzle" else Vector3(0, 0.03, 0))

func _process(delta: float) -> void:
	if hand:
		var target := hand.aim_transform()
		if spec.slot == "muzzle":
			target = target.translated_local(Vector3(0, 0, 0.06))
		global_transform = target.translated_local(Vector3(0, 0.0, -0.05))
		for gun in get_tree().get_nodes_in_group("weapons"):
			if gun.hand == null or gun.parts.has(spec.slot):
				continue
			var gap: float = global_position.distance_to(gun.mount_transform(spec.slot).origin)
			if not armed:
				armed = gap > 0.16
			elif gap < 0.06:
				gun.fit(self)
				return
	elif weapon == null:
		global_transform = global_transform.interpolate_with(home, 1.0 - exp(-12.0 * delta))
