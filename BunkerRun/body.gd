extends Node3D

# The player's own torso, arms and legs

const Items = preload("res://items.gd")
const B = preload("res://build.gd")

var torso = Node3D.new()
var arms = []
var legs = []
var vest: MeshInstance3D
var pack = Node3D.new()
var case_on_belt = Node3D.new()
var walk = 0.0


func _ready():
	var shirt = B.mat(Color(0.19, 0.21, 0.14), 0.95, 0.0, true)
	var pants = B.mat(Color(0.14, 0.13, 0.1), 0.95, 0.0, true)
	var boots = B.mat(Color(0.05, 0.04, 0.03), 0.7)
	var strap = B.mat(Color(0.07, 0.07, 0.05), 0.9)
	add_child(torso)
	B.capsule(torso, 0.15, 0.55, Vector3(0, -0.47, 0), shirt)
	B.box(torso, Vector3(0.32, 0.07, 0.22), Vector3(0, -0.74, 0), strap)
	B.box(torso, Vector3(0.09, 0.14, 0.07), Vector3(-0.19, -0.77, -0.04), strap)
	vest = B.box(torso, Vector3(0.33, 0.34, 0.26), Vector3(0, -0.43, 0), strap)
	for x in [-0.09, 0.0, 0.09]:
		B.box(vest, Vector3(0.075, 0.11, 0.05), Vector3(x, -0.08, -0.15), strap)
	torso.add_child(pack)
	torso.add_child(case_on_belt)
	var gold = B.mat(Color(0.45, 0.35, 0.12), 0.45, 0.7, true)
	B.box(case_on_belt, Vector3(0.09, 0.14, 0.18), Vector3(0.23, -0.77, 0), gold)
	B.box(case_on_belt, Vector3(0.1, 0.015, 0.19), Vector3(0.23, -0.72, 0), strap)
	for i in 2:
		var arm = []
		for part in [0.055, 0.045]:
			arm.append(B.capsule(self, part, 1.0, Vector3.ZERO, shirt))
		arms.append(arm)
		var leg = []
		for part in [0.085, 0.07]:
			leg.append(B.capsule(self, part, 1.0, Vector3.ZERO, pants))
		leg.append(B.box(self, Vector3(0.12, 0.1, 0.27), Vector3.ZERO, boots))
		legs.append(leg)


func dress(profile):
	vest.visible = profile.armor != null
	if profile.armor != null:
		vest.material_override = B.mat(Items.DATA[profile.armor.id].color, 0.8, 0.1, true)
	for c in pack.get_children():
		c.queue_free()
	if profile.bag != null:
		var data = Items.DATA[profile.bag.id]
		var model = B.item_model(pack, profile.bag, data)
		model.position = Vector3(0, -0.43, 0.24)
		model.rotation.y = PI


func follow(camera, floor_y, hands, moving, delta):
	var head = camera.global_position
	var look = -camera.global_transform.basis.z
	var flat = Vector3(look.x, 0, look.z)
	if flat.length() < 0.1:
		flat = camera.global_transform.basis.y
		flat.y = 0
	flat = flat.normalized()
	var side = flat.cross(Vector3.UP)
	var yaw = Basis(side, Vector3.UP, -flat)
	# Sit slightly behind the eyes so the chest does not block the view
	torso.global_transform = Transform3D(yaw, head - flat * 0.14)
	var hips = head - flat * 0.14 + Vector3.DOWN * 0.75
	walk = walk + delta * 7.0 if moving else 0.0
	for i in 2:
		var s = -1.0 if i == 0 else 1.0
		var shoulder = torso.global_position + side * s * 0.19 + Vector3.DOWN * 0.27
		var wrist = hands[i].global_position + hands[i].global_transform.basis.z * 0.1
		var elbow = (shoulder + wrist) / 2.0 + side * s * 0.1 + Vector3.DOWN * 0.12
		B.limb(arms[i][0], shoulder, elbow)
		B.limb(arms[i][1], elbow, wrist)
		var swing = sin(walk + i * PI) * 0.22
		var hip = hips + side * s * 0.1
		var foot = Vector3(hip.x, floor_y + 0.08, hip.z) + flat * swing
		var knee = (hip + foot) / 2.0 + flat * max(0.04, 0.45 - (hip.y - foot.y) * 0.5)
		B.limb(legs[i][0], hip, knee)
		B.limb(legs[i][1], knee, foot)
		legs[i][2].global_transform = Transform3D(yaw, foot + flat * 0.06 + Vector3.DOWN * 0.03)
