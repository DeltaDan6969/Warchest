class_name Magazine extends Node3D
## A fresh magazine from your belt.

var gun_id := ""
var hand: Hand

static func create(id: String) -> Magazine:
	var mag := Magazine.new()
	mag.gun_id = id
	mag.add_child(Models.magazine(id).node())
	return mag

func _process(_delta: float) -> void:
	if hand == null:
		return
	global_transform = hand.aim_transform().translated_local(Vector3(0, 0.05, -0.02))
	for gun in get_tree().get_nodes_in_group("weapons"):
		if gun.id == gun_id and gun.hand and not gun.has_mag and global_position.distance_to(gun.to_global(gun.spec.well)) < 0.075:
			gun.insert_mag()
			hand.buzz(0.6, 0.06)
			hand.clear()
			queue_free()
			return

## A magazine that falls to the floor.
static func drop(id: String, at: Transform3D, parent: Node) -> void:
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.mass = 0.3
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.025, 0.11, 0.04) if id == "pistol" else Vector3(0.028, 0.18, 0.065)
	shape.shape = box
	shape.position.y = -box.size.y / 2.0
	body.add_child(shape)
	body.add_child(Models.magazine(id).node())
	parent.add_child(body)
	body.global_transform = at.orthonormalized()
	body.linear_velocity = at.basis.y * -0.8
	body.get_tree().create_timer(6.0).timeout.connect(body.queue_free)
