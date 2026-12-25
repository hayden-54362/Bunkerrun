extends Node3D

# The home bunker: hall, armory, living quarters, generator room and firing range

const Items = preload("res://items.gd")
const B = preload("res://build.gd")
const Sfx = preload("res://sfx.gd")
const Weapons = preload("res://weapons.gd")
const HEIGHT = 3.2
const DOOR_TOP = 2.4
const TIPS = [
	"Sarge: Guns are on the racks. Grip to take one.",
	"Sarge: Right shoulder holds your second gun. B swaps.",
	"Sarge: Zero your aim on the range before a raid.",
	"Sarge: Flick an item with your left hand to throw it.",
	"Sarge: Only your secure case comes back if you die.",
]
const CAT_PATH = [Vector3(1.5, 0, 2.0), Vector3(3.5, 0, -2.0), Vector3(5.0, 0, -2.0), Vector3(8.0, 0, -1.5),
	Vector3(5.0, 0, -2.0), Vector3(3.5, 0, -2.0), Vector3(-2.5, 0, 1.5)]

var main
var hands: Node3D        # the interaction module
var concrete
var steel
var wood

var workbench = Vector3.ZERO
var weapon_card: Label3D
var lamps = []
var flicker: OmniLight3D
var fans = []
var leds = []
var holo: Node3D
var engine: Node3D
var hum: AudioStreamPlayer3D
var radio: AudioStreamPlayer3D
var door: StaticBody3D
var door_open = false
var door_levers = []
var lockers = []
var breaker
var targets = []
var score = 0
var score_label: Label3D
var sarge_head: Node3D
var sarge_body: Node3D
var sarge_label: Label3D
var tip = 0
var sarge_near = false
var cat: Node3D
var cat_tail: Node3D
var cat_goal = 1
var cat_rest = 2.0
var petting = 0.0
var clock = 0.0


func build(game):
	main = game
	hands = main.interact
	concrete = B.mat(Color(0.46, 0.46, 0.43), 0.95, 0.0, true).duplicate()
	concrete.normal_scale = 0.25
	concrete.uv1_scale = Vector3(0.14, 0.14, 0.14)
	steel = B.mat(Color(0.22, 0.25, 0.27), 0.45, 0.7, true)
	wood = B.mat(Color(0.35, 0.25, 0.15), 0.8, 0.0, true)
	_shell()
	_hall()
	_armory()
	_quarters()
	_generator_room()
	_range()
	_make_cat()


# ---------- structure ----------

func _wall(along_x, fixed, from, to, gaps = []):
	# A straight wall with doorways centred at gaps = [[centre, width], ...]
	var start = from
	var cuts = gaps.duplicate()
	cuts.append([to, 0.0])
	for gap in cuts:
		var end = gap[0] - gap[1] / 2.0
		if end - start > 0.01:
			_slab(along_x, fixed, (start + end) / 2.0, end - start, 0.0, HEIGHT)
		if gap[1] > 0.0:
			_slab(along_x, fixed, gap[0], gap[1], DOOR_TOP, HEIGHT)
		start = gap[0] + gap[1] / 2.0


func _slab(along_x, fixed, centre, length, low, high):
	var size = Vector3(length, high - low, 0.3) if along_x else Vector3(0.3, high - low, length)
	var y = (low + high) / 2.0
	var pos = Vector3(centre, y, fixed) if along_x else Vector3(fixed, y, centre)
	B.solid(self, size, pos, concrete).set_meta("cover", true)


func _floor(x0, x1, z0, z1, color):
	var size = Vector3(x1 - x0, 0.2, z1 - z0)
	var mid = Vector3((x0 + x1) / 2.0, 0, (z0 + z1) / 2.0)
	var ground = B.mat(color, 0.95, 0.0, true).duplicate()
	ground.normal_scale = 0.3
	B.solid(self, size, mid + Vector3(0, -0.1, 0), ground)
	B.solid(self, size, mid + Vector3(0, HEIGHT + 0.1, 0), concrete)


func _shell():
	_floor(-5, 5, -5, 5, Color(0.3, 0.3, 0.29))
	_floor(-13, -5, -5, 5, Color(0.25, 0.27, 0.22))
	_floor(5, 13, -5, 1, Color(0.33, 0.24, 0.17))
	_floor(5, 13, 1, 5, Color(0.2, 0.2, 0.21))
	_floor(-5, 5, 5, 20, Color(0.27, 0.24, 0.2))
	_wall(true, -5, -13, 13)
	_wall(true, 5, -13, 13, [[0.0, 2.0]])
	_wall(false, -13, -5, 5)
	_wall(false, 13, -5, 5)
	_wall(false, -5, -5, 5, [[0.0, 2.0]])
	_wall(false, 5, -5, 5, [[-2.0, 1.6], [3.0, 1.6]])
	_wall(true, 1, 5, 13)
	_wall(false, -5, 5, 20)
	_wall(false, 5, 5, 20)
	_wall(true, 20, -5, 5)


func _lamp(pos, color, reach, energy = 1.4, powered = true):
	var light = OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	add_child(light)
	B.box(self, Vector3(0.6, 0.07, 0.2), pos + Vector3(0, 0.12, 0), B.mat(color, 0.5, 0.0, false, 2.0))
	if powered:
		lamps.append(light)
	return light


func _sign(words, pos, yaw):
	var label = B.text(self, words, pos, 0.004, false)
	label.rotation.y = yaw
	label.modulate = Color(1.0, 0.85, 0.3)


func _pipe(pos, length, along_x):
	var rot = Vector3(0, 0, PI / 2) if along_x else Vector3(PI / 2, 0, 0)
	B.tube(self, 0.07, length, pos, B.mat(Color(0.35, 0.18, 0.1), 0.5, 0.6, true), rot)


# ---------- command hall ----------

func _hall():
	_lamp(Vector3(0, 2.95, -2), Color(1.0, 0.82, 0.58), 8.0)
	flicker = _lamp(Vector3(0, 2.95, 2.5), Color(0.75, 0.85, 1.0), 7.0, 1.0)
	_lamp(Vector3(-4.6, 2.8, -4.6), Color(1.0, 0.1, 0.05), 4.0, 0.7, false)  # emergency light
	for z in [-3.5, 3.5]:
		_pipe(Vector3(0, 3.05, z), 9.6, true)
	_sign("ARMORY", Vector3(-4.83, 2.75, 0), PI / 2)
	_sign("QUARTERS", Vector3(4.83, 2.75, -2), -PI / 2)
	_sign("GENERATOR", Vector3(4.83, 2.75, 3), -PI / 2)
	_sign("FIRING RANGE", Vector3(0, 2.75, 4.83), PI)
	main._board("mill", "OLD MILL\nabandoned", Vector3(-1.5, 1.6, -4.75))
	main._board("dark", "BLACKOUT\nnight raid", Vector3(1.5, 1.6, -4.75))
	B.text(self, "Money: $%d" % main.profile.money, Vector3(0, 2.6, -4.75), 0.003, false)
	B.text(self, "Shoot a board to deploy", Vector3(0, 2.3, -4.75), 0.0018, false)

	# Map table with a slowly turning hologram
	B.solid(self, Vector3(1.4, 0.85, 1.0), Vector3(3.0, 0.425, 2.4), steel)
	holo = Node3D.new()
	holo.position = Vector3(3.0, 1.1, 2.4)
	add_child(holo)
	var glow = B.mat(Color(0.2, 0.7, 1.0), 0.5, 0.0, false, 2.0)
	for i in 12:
		var h = 0.05 + (i * 7 % 5) * 0.035
		B.box(holo, Vector3(0.1, h, 0.1), Vector3(-0.3 + (i % 4) * 0.2, h / 2 - 0.1, -0.2 + int(i / 4) * 0.2), glow)
	for p in [Vector3(-4.3, 0, 4.2), Vector3(-3.3, 0, 4.4), Vector3(4.3, 0, -4.3)]:
		B.crate(self, p, 0.8)
	B.barrel(self, Vector3(-4.4, 0, -4.2))


# ---------- armory ----------

func _armory():
	_lamp(Vector3(-9, 2.95, -2), Color(0.95, 0.95, 0.85), 7.0)
	_lamp(Vector3(-9, 2.95, 3), Color(1.0, 0.8, 0.5), 6.0, 1.1)

	# Blast door with a lever on each side
	door = B.solid(self, Vector3(0.18, DOOR_TOP, 2.0), Vector3(-5, DOOR_TOP / 2, 0), B.mat(Color(0.3, 0.3, 0.32), 0.35, 0.85, true))
	door.set_meta("cover", true)
	for y in [-0.8, 0.0, 0.8]:
		B.box(door, Vector3(0.24, 0.1, 1.9), Vector3(0, y, 0), steel)
	for i in 8:
		var stripe = B.mat(Color(0.9, 0.7, 0.05) if i % 2 else Color(0.05, 0.05, 0.05), 0.6)
		for z in [-1.1, 1.1]:
			B.box(self, Vector3(0.34, 0.3, 0.12), Vector3(-5, 0.15 + i * 0.3, z), stripe)
	for side in [[-4.82, PI / 2], [-5.18, -PI / 2]]:
		door_levers.append(hands.add_lever(self, Vector3(side[0], 1.25, 1.55), side[1], _set_door))
	B.text(self, "Grip lever, pull down", Vector3(-4.7, 1.7, 1.55), 0.001)

	# Gun racks: two shelves on the far wall, lit against a pale backing board
	B.box(self, Vector3(0.03, 1.7, 8.4), Vector3(-12.83, 1.25, -0.3), B.mat(Color(0.55, 0.5, 0.38), 0.9, 0.0, true))
	_lamp(Vector3(-11.9, 2.6, -0.3), Color(1.0, 0.95, 0.85), 4.0, 0.9)
	for y in [0.75, 1.35]:
		B.solid(self, Vector3(0.45, 0.05, 8.4), Vector3(-12.6, y, -0.3), steel)
	for z in [-4.4, -2.2, 0.0, 2.2, 3.8]:
		B.box(self, Vector3(0.06, 1.7, 0.06), Vector3(-12.8, 0.95, z), steel)
	var spare = ["p9", "stinger", "wasp", "ranger", "hammer", "kestrel", "breacher", "longshot", "lmg"]
	for i in spare.size():
		main._drop(Items.make(spare[i]), Vector3(-12.55, 1.0 if i < 5 else 1.6, -3.9 + (i % 5) * 1.9))
	_sign("WEAPON RACK", Vector3(-12.8, 2.3, -0.3), PI / 2)

	# Attachment and supply bench
	B.solid(self, Vector3(6.0, 0.9, 0.8), Vector3(-8.8, 0.45, 4.45), wood)
	var kit = ["reddot", "holo", "scope", "suppressor", "brake", "foregrip", "anglegrip", "laser", "light", "extmag", "drum", "bandage", "nar", "ammo", "ammo", "water", "beans"]
	for i in kit.size():
		main._drop(Items.make(kit[i]), Vector3(-11.6 + i * 0.34, 1.2, 4.3))
	B.box(self, Vector3(5.6, 1.0, 0.04), Vector3(-8.8, 1.7, 4.83), wood)
	for i in 9:
		B.box(self, Vector3(0.06, 0.25 + (i % 3) * 0.12, 0.04), Vector3(-11.2 + i * 0.6, 1.75, 4.79), steel, Vector3(0, 0, (i % 4) * 0.5 - 0.7))

	# Ammo stacks
	var olive = B.mat(Color(0.2, 0.25, 0.12), 0.7, 0.3, true)
	for x in [-7.0, -6.3]:
		for level in 3:
			B.solid(self, Vector3(0.6, 0.3, 0.4), Vector3(x, 0.15 + level * 0.31, -4.6), olive)
			B.box(self, Vector3(0.3, 0.05, 0.01), Vector3(x, 0.15 + level * 0.31, -4.39), B.mat(Color(0.9, 0.8, 0.3)))
	B.crate(self, Vector3(-5.8, 0, 3.0), 0.7)
	_make_sarge(Vector3(-10.6, 0, -3.6))
	_gear_cage()
	_repair_table(Vector3(-8.8, 0, 0.6))


func _gear_cage():
	# Stock behind bars: scenery, clearly out of reach
	var z = -4.55
	for x in [-9.7, -8.9, -8.1]:
		var vest = ["vest_soft", "vest_plate", "vest_heavy"][int(round((x + 9.7) / 0.8))]
		B.item_model(self, Items.make(vest), Items.DATA[vest]).position = Vector3(x, 1.25, z)
		var helm = ["helm_cap", "helm_combat", "helm_face"][int(round((x + 9.7) / 0.8))]
		B.item_model(self, Items.make(helm), Items.DATA[helm]).position = Vector3(x, 1.75, z)
		var bag = ["bag_sling", "bag_day", "bag_raid"][int(round((x + 9.7) / 0.8))]
		B.item_model(self, Items.make(bag), Items.DATA[bag]).position = Vector3(x, 0.45, z)
	for i in 17:
		B.box(self, Vector3(0.02, 2.2, 0.02), Vector3(-10.1 + i * 0.15, 1.1, -4.2), steel)
	for y in [0.05, 1.1, 2.2]:
		B.box(self, Vector3(2.45, 0.05, 0.04), Vector3(-8.9, y, -4.2), steel)
	var block = StaticBody3D.new()
	block.position = Vector3(-8.9, 1.1, -4.2)
	block.set_meta("cover", true)
	add_child(block)
	var shape = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(2.45, 2.2, 0.06)
	block.add_child(shape)
	_sign("GEAR STOCK - LOCKED", Vector3(-8.9, 2.45, -4.8), 0.0)


func _repair_table(pos):
	B.solid(self, Vector3(1.6, 0.06, 0.9), pos + Vector3(0, 0.82, 0), steel)
	for x in [-0.72, 0.72]:
		for z in [-0.37, 0.37]:
			B.box(self, Vector3(0.07, 0.8, 0.07), pos + Vector3(x, 0.4, z), steel)
	var mat = B.mat(Color(0.12, 0.2, 0.14), 1.0, 0.0, true)
	B.box(self, Vector3(1.2, 0.01, 0.6), pos + Vector3(-0.1, 0.856, 0), mat)
	var dark = B.mat(Color(0.09, 0.09, 0.1), 0.35, 0.8)
	# Weapon customisation station: stats show while your gun is over the mat
	workbench = pos + Vector3(-0.1, 1.05, 0)
	weapon_card = B.text(self, "", pos + Vector3(-0.1, 1.65, 0), 0.0011)
	B.text(self, "WEAPON WORKBENCH\nHold your gun over the mat.\nLeft grip on a part pulls it off.", pos + Vector3(-0.1, 2.35, 0), 0.0009)
	# Bench grinder that never gets switched off
	B.box(self, Vector3(0.14, 0.14, 0.12), pos + Vector3(0.55, 0.93, -0.15), B.mat(Color(0.15, 0.3, 0.5), 0.5, 0.4))
	var wheel = Node3D.new()
	wheel.position = pos + Vector3(0.65, 0.95, -0.15)
	add_child(wheel)
	B.tube(wheel, 0.08, 0.04, Vector3.ZERO, B.mat(Color(0.45, 0.45, 0.45), 0.9, 0.2, true), Vector3(0, 0, PI / 2))
	B.box(wheel, Vector3(0.045, 0.15, 0.015), Vector3.ZERO, dark)
	fans.append(wheel)


func _set_door(open):
	door_open = open
	for h in door_levers:
		hands.set_lever(h, open)
	Sfx.play(self, door.global_position, "door")
	create_tween().tween_property(door, "position:y", DOOR_TOP * 1.5 if open else DOOR_TOP / 2, 1.2)


func _make_sarge(pos):
	# The quartermaster watches you and hands out tips
	B.solid(self, Vector3(1.8, 0.95, 0.5), pos + Vector3(0, 0.475, 0.75), wood)
	var root = Node3D.new()
	root.position = pos
	add_child(root)
	var cloth = B.mat(Color(0.22, 0.26, 0.15), 0.95, 0.0, true)
	var skin = B.mat(Color(0.6, 0.43, 0.33))
	var dark = B.mat(Color(0.07, 0.07, 0.07), 0.6, 0.3)
	for x in [-0.13, 0.13]:
		B.capsule(root, 0.09, 0.9, Vector3(x, 0.45, 0), cloth)
	sarge_body = Node3D.new()
	root.add_child(sarge_body)
	B.capsule(sarge_body, 0.23, 0.75, Vector3(0, 1.18, 0), cloth)
	B.box(sarge_body, Vector3(0.4, 0.36, 0.3), Vector3(0, 1.22, 0.02), dark)
	for x in [-0.28, 0.28]:
		B.capsule(sarge_body, 0.065, 0.62, Vector3(x, 1.14, 0.08), cloth, Vector3(-0.4, 0, 0))
	sarge_head = Node3D.new()
	sarge_head.position.y = 1.66
	root.add_child(sarge_head)
	B.capsule(sarge_head, 0.12, 0.28, Vector3.ZERO, skin)
	B.capsule(sarge_head, 0.135, 0.2, Vector3(0, 0.09, -0.01), dark)
	for x in [-0.045, 0.045]:
		B.box(sarge_head, Vector3(0.025, 0.02, 0.01), Vector3(x, 0.02, 0.118), dark)
	B.box(sarge_head, Vector3(0.11, 0.03, 0.02), Vector3(0, -0.055, 0.11), B.mat(Color(0.3, 0.2, 0.12)))
	sarge_label = B.text(root, "", Vector3(0, 2.1, 0), 0.0012)


func show_weapon(gun):
	weapon_card.text = "" if gun == null else Weapons.card(gun)


# ---------- living quarters ----------

func _quarters():
	_lamp(Vector3(9, 2.95, -2), Color(1.0, 0.72, 0.45), 7.0)
	var blanket = B.mat(Color(0.28, 0.12, 0.1), 1.0, 0.0, true)
	var pillow = B.mat(Color(0.75, 0.73, 0.65), 1.0)
	for x in [10.2, 12.3]:
		for y in [0.4, 1.6]:
			B.solid(self, Vector3(0.95, 0.12, 2.1), Vector3(x, y, -3.7), steel)
			B.box(self, Vector3(0.9, 0.14, 1.9), Vector3(x, y + 0.12, -3.7), blanket)
			B.box(self, Vector3(0.6, 0.1, 0.35), Vector3(x, y + 0.22, -4.45), pillow)
		for dx in [-0.45, 0.45]:
			for dz in [-1.0, 1.0]:
				B.box(self, Vector3(0.06, 2.0, 0.06), Vector3(x + dx, 1.0, -3.7 + dz), steel)

	# Lockers: pull the handle to swing each door open
	var paint = B.mat(Color(0.2, 0.3, 0.35), 0.6, 0.5, true)
	var inside = ["water", "bandage", "soda"]
	for i in 3:
		var x = 5.55 + i * 0.75
		B.solid(self, Vector3(0.7, 2.0, 0.04), Vector3(x, 1.0, -4.82), paint)
		for side in [-0.34, 0.34]:
			B.solid(self, Vector3(0.03, 2.0, 0.42), Vector3(x + side, 1.0, -4.61), paint)
		B.solid(self, Vector3(0.66, 0.04, 0.4), Vector3(x, 0.9, -4.61), paint)
		main._drop(Items.make(inside[i]), Vector3(x, 1.1, -4.62))
		lockers.append(hands.add_swing(self, Vector3(x - 0.33, 1.0, -4.37), Vector3(0.66, 1.96, 0.04), paint))

	# Mess table, stools and the radio
	B.solid(self, Vector3(1.6, 0.06, 0.8), Vector3(10.5, 0.82, -0.2), wood)
	for x in [9.8, 11.2]:
		B.box(self, Vector3(0.08, 0.8, 0.6), Vector3(x, 0.4, -0.2), steel)
	for x in [10.0, 11.0]:
		B.solid(self, Vector3(0.35, 0.45, 0.35), Vector3(x, 0.225, -0.95), wood)
	B.box(self, Vector3(0.34, 0.22, 0.14), Vector3(11.0, 0.96, -0.15), B.mat(Color(0.15, 0.17, 0.12), 0.6, 0.4))
	B.tube(self, 0.006, 0.35, Vector3(11.13, 1.22, -0.15), steel)
	radio = Sfx.speaker(self, Vector3(11.0, 1.0, -0.15), "radio", -8.0)
	hands.add_button(self, Vector3(10.6, 0.9, -0.3), Color(0.1, 0.8, 0.2), "RADIO", _toggle_radio)
	for i in 3:
		B.tube(self, 0.035, 0.1, Vector3(10.0 + i * 0.12, 0.9, -0.05), B.mat(Color(0.6, 0.45, 0.2), 0.4, 0.7))
	B.box(self, Vector3(2.4, 0.01, 1.6), Vector3(8.0, 0.006, -2.2), B.mat(Color(0.35, 0.1, 0.08), 1.0, 0.0, true))
	var note = B.text(self, "DAY 412\nStay quiet.\nStay fed.", Vector3(12.83, 1.7, -1.0), 0.002, false)
	note.rotation.y = -PI / 2


func _toggle_radio():
	if radio.playing:
		radio.stop()
	else:
		radio.play()


# ---------- generator room ----------

func _generator_room():
	_lamp(Vector3(9, 2.95, 3), Color(0.6, 1.0, 0.7), 6.0, 0.9)
	B.solid(self, Vector3(2.0, 0.2, 1.1), Vector3(10.5, 0.1, 4.0), steel)
	engine = Node3D.new()
	add_child(engine)
	var red = B.mat(Color(0.45, 0.1, 0.06), 0.6, 0.5, true)
	B.solid(engine, Vector3(1.7, 0.9, 0.9), Vector3(10.5, 0.65, 4.0), red)
	B.tube(engine, 0.3, 0.8, Vector3(10.0, 1.35, 4.0), steel, Vector3(0, 0, PI / 2))
	B.tube(engine, 0.09, 2.0, Vector3(11.1, 2.1, 4.3), steel)
	hum = Sfx.speaker(self, Vector3(10.5, 1.0, 4.0), "hum", -6.0, 12.0)
	hum.play()

	# Wall fan
	var fan = Node3D.new()
	fan.position = Vector3(12.78, 2.1, 2.4)
	add_child(fan)
	for i in 4:
		B.box(fan, Vector3(0.03, 0.45, 0.12), Vector3(0, 0, 0), steel, Vector3(i * PI / 4, 0, 0))
	fans.append(fan)

	# Server rack with blinking lights
	B.solid(self, Vector3(0.8, 2.0, 0.6), Vector3(6.0, 1.0, 4.5), B.mat(Color(0.05, 0.05, 0.06), 0.5, 0.5))
	for row in 6:
		for col in 5:
			var color = Color(0.1, 1.0, 0.3) if (row + col) % 3 else Color(1.0, 0.6, 0.1)
			leds.append(B.box(self, Vector3(0.04, 0.02, 0.01), Vector3(5.72 + col * 0.14, 0.5 + row * 0.25, 4.19), B.mat(color, 0.5, 0.0, false, 2.5)))
	for y in [2.6, 2.85]:
		_pipe(Vector3(9, y, 1.3), 7.6, true)
	breaker = hands.add_lever(self, Vector3(8.0, 1.3, 4.82), PI, _set_breaker)
	B.text(self, "BREAKER\nup = lights on", Vector3(8.0, 1.8, 4.75), 0.001)


func _set_breaker(off):
	for light in lamps:
		light.visible = not off
	if off:
		hum.stop()
	else:
		hum.play()
	main.power = not off
	main._light_scene()


# ---------- firing range ----------

func _range():
	_lamp(Vector3(0, 2.95, 7), Color(1.0, 0.85, 0.6), 7.0)
	_lamp(Vector3(0, 2.95, 13), Color(0.9, 0.9, 1.0), 8.0)
	_lamp(Vector3(0, 2.95, 18), Color(0.9, 0.9, 1.0), 6.0)
	for x in [-3.0, 3.0]:
		B.solid(self, Vector3(3.7, 0.95, 0.4), Vector3(x, 0.475, 8.5), wood)
	var spots = [Vector3(-3.2, 0, 13), Vector3(0, 0, 13), Vector3(3.2, 0, 13), Vector3(-1.8, 0, 17), Vector3(1.8, 0, 17), Vector3(0, 0, 19.3)]
	for p in spots:
		_target(p)
	score_label = B.text(self, "", Vector3(0, 2.4, 19.8), 0.004, false)
	score_label.rotation.y = PI
	_show_score()
	hands.add_button(self, Vector3(1.6, 1.0, 8.4), Color(1.0, 0.5, 0.1), "RESET TARGETS", _reset_targets)
	for z in [11.0, 15.0]:
		_pipe(Vector3(0, 3.05, z), 9.6, true)
	B.sandbags(self, Vector3(-3.2, 0, 19.4))
	B.sandbags(self, Vector3(3.2, 0, 19.4))


func _target(pos):
	var pivot = Node3D.new()
	pivot.position = pos
	add_child(pivot)
	B.box(pivot, Vector3(0.06, 1.0, 0.04), Vector3(0, 0.5, 0.03), steel)
	var plate = B.solid(pivot, Vector3(0.5, 0.7, 0.06), Vector3(0, 1.3, 0), B.mat(Color(0.75, 0.72, 0.65), 0.8))
	for r in [[0.18, Color(0.1, 0.1, 0.1)], [0.11, Color(0.9, 0.9, 0.85)], [0.05, Color(0.8, 0.05, 0.05)]]:
		B.tube(plate, r[0], 0.01 + (0.2 - r[0]) * 0.03, Vector3(0, 0, -0.035), B.mat(r[1]), Vector3(PI / 2, 0, 0))
	var t = {"pivot": pivot, "body": plate, "down": false, "wait": 0.0}
	plate.set_meta("target", t)
	targets.append(t)


func _show_score():
	score_label.text = "HITS  %d" % score


func hit_target(t):
	if t.down:
		return
	t.down = true
	t.wait = 4.0
	score += 1
	_show_score()
	Sfx.play(self, t.body.global_position, "ding")
	create_tween().tween_property(t.pivot, "rotation:x", 1.45, 0.2)


func _stand(t):
	t.down = false
	create_tween().tween_property(t.pivot, "rotation:x", 0.0, 0.3)


func _reset_targets():
	score = 0
	_show_score()
	for t in targets:
		_stand(t)


# ---------- bunker cat ----------

func _make_cat():
	cat = Node3D.new()
	cat.position = CAT_PATH[0]
	add_child(cat)
	var fur = B.mat(Color(0.55, 0.32, 0.12), 1.0, 0.0, true)
	var eyes = B.mat(Color(0.3, 1.0, 0.3), 0.3, 0.0, false, 1.5)
	B.capsule(cat, 0.09, 0.38, Vector3(0, 0.22, 0), fur, Vector3(PI / 2, 0, 0))
	B.capsule(cat, 0.08, 0.16, Vector3(0, 0.33, 0.2), fur)
	for x in [-0.045, 0.045]:
		var ear = CylinderMesh.new()
		ear.top_radius = 0.0
		ear.bottom_radius = 0.03
		ear.height = 0.07
		B.mesh(cat, ear, Vector3(x, 0.43, 0.2), fur)
		B.box(cat, Vector3(0.022, 0.018, 0.01), Vector3(x * 0.7, 0.35, 0.278), eyes)
		for z in [-0.11, 0.11]:
			B.capsule(cat, 0.025, 0.2, Vector3(x * 1.2, 0.09, z), fur)
	cat_tail = Node3D.new()
	cat_tail.position = Vector3(0, 0.27, -0.18)
	cat.add_child(cat_tail)
	B.capsule(cat_tail, 0.022, 0.26, Vector3(0, 0.11, -0.04), fur, Vector3(-0.4, 0, 0))


func pet(points, delta):
	petting = max(0.0, petting - delta)
	var back = cat.global_position + Vector3(0, 0.3, 0)
	for i in points.size():
		if points[i].distance_to(back) < 0.22:
			if petting <= 0.0:
				Sfx.play(self, back, "meow", -4.0)
				petting = 2.0
			cat_rest = 3.0
			return i
	return -1


# ---------- ambient life ----------

func _process(delta):
	if cat == null or not is_instance_valid(main.camera):
		return
	clock += delta
	var head = main.camera.global_position
	for fan in fans:
		fan.rotation.x += delta * (9.0 if main.power else 0.5)
	engine.position.y = sin(clock * 70.0) * 0.004 if main.power else 0.0
	holo.rotation.y += delta * 0.4
	for i in leds.size():
		leds[i].visible = main.power and sin(clock * (1.5 + i % 5) + i) > -0.4
	flicker.light_energy = 0.3 if fmod(clock, 7.0) < 0.4 and sin(clock * 50.0) > 0 else 1.0

	# Sarge breathes, watches you and says something new each visit
	sarge_body.position.y = sin(clock * 1.8) * 0.008
	var rel = head - sarge_head.global_position
	sarge_head.rotation.y = clamp(atan2(rel.x, rel.z), -1.3, 1.3)
	var near = Vector2(rel.x, rel.z).length() < 3.0
	if near and not sarge_near:
		sarge_label.text = TIPS[tip % TIPS.size()]
		tip += 1
	elif not near:
		sarge_label.text = ""
	sarge_near = near

	# Cat wanders its route and stops for naps
	cat_tail.rotation.z = sin(clock * 3.0) * 0.4
	if cat_rest > 0.0:
		cat_rest -= delta
		return
	var to = CAT_PATH[cat_goal] - cat.position
	if to.length() < 0.08:
		cat_goal = (cat_goal + 1) % CAT_PATH.size()
		cat_rest = randf_range(0.0, 4.0)
		return
	cat.rotation.y = atan2(to.x, to.z)
	cat.position += to.normalized() * min(delta * 0.6, to.length())
