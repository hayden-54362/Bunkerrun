extends RefCounted

# Shape, material and map helpers


static var _mats = {}
static var _grain = {}


static func _noise(normal):
	if not _grain.has(normal):
		var noise = FastNoiseLite.new()
		noise.frequency = 0.02
		noise.fractal_octaves = 6
		var tex = NoiseTexture2D.new()
		tex.width = 512
		tex.height = 512
		tex.seamless = true
		tex.generate_mipmaps = true
		tex.noise = noise
		if normal:
			tex.as_normal_map = true
			tex.bump_strength = 6.0
		else:
			var ramp = Gradient.new()
			ramp.set_color(0, Color(0.5, 0.47, 0.43))
			ramp.set_color(1, Color(1.15, 1.15, 1.15))
			tex.color_ramp = ramp
		_grain[normal] = tex
	return _grain[normal]


static func mat(color, rough = 0.85, metal = 0.0, grime = false, glow = 0.0):
	var key = [color, rough, metal, grime, glow]
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if grime:
		m.albedo_texture = _noise(false)
		m.normal_enabled = true
		m.normal_texture = _noise(true)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.3, 0.3, 0.3)
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m


static func mesh(parent, shape, pos, material, rot = Vector3.ZERO):
	var node = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.position = pos
	node.rotation = rot
	# Small things stop drawing far away to keep the frame rate up
	if shape.get_aabb().size.length() < 3.0:
		node.visibility_range_end = 55.0
	parent.add_child(node)
	return node


static func box(parent, size, pos, material, rot = Vector3.ZERO):
	var s = BoxMesh.new()
	s.size = size
	return mesh(parent, s, pos, material, rot)


static func tube(parent, radius, length, pos, material, rot = Vector3.ZERO):
	var s = CylinderMesh.new()
	s.top_radius = radius
	s.bottom_radius = radius
	s.height = length
	s.radial_segments = 16
	return mesh(parent, s, pos, material, rot)


static func capsule(parent, radius, height, pos, material, rot = Vector3.ZERO):
	var s = CapsuleMesh.new()
	s.radius = radius
	s.height = height
	return mesh(parent, s, pos, material, rot)


static func solid(parent, size, pos, material):
	var body = StaticBody3D.new()
	body.position = pos
	parent.add_child(body)
	var shape = CollisionShape3D.new()
	var s = BoxShape3D.new()
	s.size = size
	shape.shape = s
	body.add_child(shape)
	box(body, size, Vector3.ZERO, material)
	return body


static func text(parent, content, pos, size = 0.002, billboard = true):
	var label = Label3D.new()
	label.text = content
	label.position = pos
	label.pixel_size = size
	label.outline_size = 8
	if billboard:
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
	return label


static func lamp(parent, pos, color, reach, energy = 1.5):
	var light = OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	parent.add_child(light)
	box(parent, Vector3(0.5, 0.08, 0.2), pos + Vector3(0, 0.1, 0), mat(color, 0.5, 0.0, false, 2.0))


static func crate(parent, pos, size = 1.0):
	var wood = mat(Color(0.45, 0.32, 0.18), 0.9, 0.0, true)
	var trim = mat(Color(0.25, 0.17, 0.09))
	var body = solid(parent, Vector3(size, size, size), pos + Vector3(0, size / 2, 0), wood)
	for y in [-0.45, 0.45]:
		box(body, Vector3(size * 1.04, size * 0.08, size * 1.04), Vector3(0, y * size, 0), trim)


static func barrel(parent, pos):
	var rust = mat(Color(0.45, 0.2, 0.1), 0.7, 0.3, true)
	var body = solid(parent, Vector3(0.6, 1.0, 0.6), pos + Vector3(0, 0.5, 0), mat(Color(0, 0, 0)))
	body.get_child(1).visible = false
	tube(body, 0.34, 1.0, Vector3.ZERO, rust)
	for y in [-0.3, 0.3]:
		tube(body, 0.36, 0.05, Vector3(0, y, 0), mat(Color(0.2, 0.2, 0.2), 0.4, 0.8))


static func shed(parent, pos, wall):
	# Open-fronted ruin with a sagging roof
	solid(parent, Vector3(6, 3, 0.3), pos + Vector3(0, 1.5, -2.5), wall)
	solid(parent, Vector3(0.3, 3, 5), pos + Vector3(-3, 1.5, 0), wall)
	solid(parent, Vector3(0.3, 1.4, 5), pos + Vector3(3, 0.7, 0), wall)
	box(parent, Vector3(6.6, 0.15, 5.6), pos + Vector3(0, 3.15, 0), mat(Color(0.3, 0.18, 0.14), 0.8, 0.2, true), Vector3(0.04, 0, 0.06))


static func tree(parent, pos):
	var bark = mat(Color(0.25, 0.18, 0.12), 1.0, 0.0, true)
	tube(parent, 0.22, 4.0, pos + Vector3(0, 2, 0), bark)
	for i in 4:
		tube(parent, 0.06, 1.6, pos + Vector3(0, 2.6 + i * 0.4, 0), bark, Vector3(0.9, i * 1.7, 0))


static func gun(parent, id, data, attachments, mag_in):
	var root = Node3D.new()
	parent.add_child(root)
	var steel = mat(Color(0.09, 0.09, 0.1), 0.35, 0.8)
	var furniture = mat(Color(0.28, 0.2, 0.12), 0.7)
	var long = data["len"]
	var across = Vector3(PI / 2, 0, 0)
	box(root, Vector3(0.045, 0.065, long * 0.6), Vector3(0, 0, -long * 0.2), steel)
	tube(root, 0.012, long * 0.55, Vector3(0, 0.012, -long * 0.7), steel, across)
	box(root, Vector3(0.035, 0.11, 0.05), Vector3(0, -0.08, 0.02), furniture, Vector3(-0.25, 0, 0))
	if long > 0.45:
		box(root, Vector3(0.04, 0.085, 0.18), Vector3(0, -0.015, 0.19), furniture)
		box(root, Vector3(0.055, 0.05, long * 0.3), Vector3(0, -0.005, -long * 0.55), furniture)
	if mag_in and data.reload == "mag" and "drum" in attachments:
		tube(root, 0.065, 0.055, Vector3(0, -0.11, -0.09), steel, Vector3(0, 0, PI / 2))
		box(root, Vector3(0.03, 0.05, 0.05), Vector3(0, -0.05, -0.09), steel)
	elif mag_in and data.reload == "mag":
		var tall = 0.2 if "extmag" in attachments else 0.13
		box(root, Vector3(0.03, tall, 0.05), Vector3(0, -0.03 - tall / 2, -0.09), steel, Vector3(0.15, 0, 0))
	if id == "breacher":
		tube(root, 0.018, long * 0.5, Vector3(0, -0.025, -long * 0.65), steel, across)
	if id == "kestrel":
		box(root, Vector3(0.05, 0.035, long * 0.35), Vector3(0, -0.02, -long * 0.45), furniture)
	if "scope" in attachments:
		tube(root, 0.032, 0.2, Vector3(0, 0.08, -0.09), steel, across)
		for z in [-0.14, -0.04]:
			box(root, Vector3(0.012, 0.03, 0.02), Vector3(0, 0.045, z), steel)
	if "holo" in attachments:
		for x in [-0.026, 0.026]:
			box(root, Vector3(0.005, 0.045, 0.03), Vector3(x, 0.062, -0.1), steel)
		box(root, Vector3(0.057, 0.005, 0.03), Vector3(0, 0.087, -0.1), steel)
		var halo = TorusMesh.new()
		halo.inner_radius = 0.007
		halo.outer_radius = 0.0085
		mesh(root, halo, Vector3(0, 0.063, -0.1), mat(Color(1, 0.35, 0.05), 0.5, 0, false, 4.0), across)
		box(root, Vector3(0.0022, 0.0022, 0.0022), Vector3(0, 0.063, -0.1), mat(Color(1, 0.35, 0.05), 0.5, 0, false, 4.0))
	if "brake" in attachments:
		tube(root, 0.022, 0.07, Vector3(0, 0.012, -long - 0.02), steel, across)
		for x in [-0.022, 0.022]:
			box(root, Vector3(0.006, 0.012, 0.04), Vector3(x, 0.012, -long - 0.02), mat(Color(0.5, 0.45, 0.35), 0.3, 0.9))
	if "anglegrip" in attachments:
		box(root, Vector3(0.028, 0.035, 0.11), Vector3(0, -0.058, -long * 0.5), furniture, Vector3(0.35, 0, 0))
	if id == "lmg":
		box(root, Vector3(0.1, 0.11, 0.12), Vector3(0.02, -0.09, -0.12), mat(Color(0.2, 0.25, 0.12)))
	if "suppressor" in attachments:
		tube(root, 0.028, 0.18, Vector3(0, 0.012, -long - 0.05), steel, across)
	if "foregrip" in attachments:
		tube(root, 0.018, 0.1, Vector3(0, -0.08, -long * 0.5), steel)
	if "reddot" in attachments:
		var ring = TorusMesh.new()
		ring.inner_radius = 0.02
		ring.outer_radius = 0.026
		mesh(root, ring, Vector3(0, 0.065, -0.1), steel, across)
		box(root, Vector3(0.003, 0.003, 0.003), Vector3(0, 0.065, -0.1), mat(Color(1, 0, 0), 0.5, 0, false, 4.0))
	if "laser" in attachments:
		box(root, Vector3(0.002, 0.002, 8.0), Vector3(0.04, 0, -long - 4.0), mat(Color(0, 1, 0), 0.5, 0, false, 2.0))
	if "light" in attachments:
		var spot = SpotLight3D.new()
		spot.position = Vector3(-0.04, 0, -long)
		spot.spot_range = 20.0
		spot.spot_angle = 24.0
		spot.light_energy = 4.0
		root.add_child(spot)
	return root


static func goggles(parent):
	var root = Node3D.new()
	parent.add_child(root)
	var shell = mat(Color(0.1, 0.11, 0.09), 0.6, 0.3)
	var lens = mat(Color(0.2, 1.0, 0.4), 0.1, 0.5, false, 0.8)
	box(root, Vector3(0.11, 0.025, 0.035), Vector3(0, 0.02, 0.02), shell)
	for x in [-0.035, 0.035]:
		tube(root, 0.022, 0.08, Vector3(x, 0, -0.01), shell, Vector3(PI / 2, 0, 0))
		tube(root, 0.016, 0.004, Vector3(x, 0, -0.052), lens, Vector3(PI / 2, 0, 0))
	return root


static func item_model(parent, item, data):
	var root = Node3D.new()
	parent.add_child(root)
	if data.type == "gun":
		gun(root, item.id, data, item.att, item.mag_in)
		return root
	if data.type == "nvg":
		goggles(root)
		return root
	var m = mat(data.color, 0.6, 0.1)
	var dark = mat(Color(0.08, 0.08, 0.08))
	if data.type == "key":
		box(root, Vector3(0.09, 0.006, 0.055), Vector3.ZERO, mat(data.color, 0.4, 0.2, false, 0.6))
		box(root, Vector3(0.09, 0.007, 0.012), Vector3(0, 0, -0.01), dark)
	elif data.type == "helmet":
		capsule(root, 0.13, 0.27, Vector3.ZERO, m)
		box(root, Vector3(0.2, 0.05, 0.04), Vector3(0, 0, -0.12), dark)
	elif data.type == "armor":
		box(root, Vector3(0.3, 0.34, 0.08), Vector3.ZERO, m)
		for x in [-0.08, 0.0, 0.08]:
			box(root, Vector3(0.065, 0.09, 0.05), Vector3(x, -0.07, -0.06), dark)
	elif data.type == "bag":
		var s = 0.6 + data.cap * 0.025
		capsule(root, 0.11 * s, 0.3 * s, Vector3.ZERO, m)
		box(root, Vector3(0.16 * s, 0.11 * s, 0.07), Vector3(0, -0.04, -0.1 * s), m)
		box(root, Vector3(0.03, 0.3 * s, 0.02), Vector3(0.06, 0, 0.11 * s), dark)
	elif data.type == "med":
		if item.id == "bandage":
			tube(root, 0.035, 0.06, Vector3.ZERO, m)
		elif item.id in ["water", "soda", "beans"]:
			var tall = 0.18 if item.id == "water" else 0.1
			tube(root, 0.035, tall, Vector3.ZERO, m)
			tube(root, 0.02 if item.id == "water" else 0.036, 0.015, Vector3(0, tall / 2, 0), dark)
		elif item.id == "ration":
			box(root, Vector3(0.12, 0.04, 0.18), Vector3.ZERO, m)
		elif item.id == "stim" or item.id == "painkiller":
			tube(root, 0.018, 0.11, Vector3.ZERO, m)
		else:
			box(root, Vector3(0.14, 0.09, 0.07), Vector3.ZERO, m)
			box(root, Vector3(0.05, 0.015, 0.072), Vector3.ZERO, mat(Color(1, 1, 1)))
	else:
		box(root, Vector3(0.09, 0.07, 0.07), Vector3.ZERO, m)
	return root


static func limb(node, from, to):
	# Stretch a one-metre upright capsule between two points
	var dir = to - from
	var length = max(dir.length(), 0.01)
	var up = dir / length
	var side = up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	node.global_transform = Transform3D(Basis(side, up * length, side.cross(up)), (from + to) / 2.0)


static func scatter(parent, shape, material, count, area_min, area_max, low, high):
	# Thousands of small props in a single draw call
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shape
	mm.instance_count = count
	for i in count:
		var s = randf_range(low, high)
		var b = Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s, s, s))
		mm.set_instance_transform(i, Transform3D(b, Vector3(randf_range(area_min.x, area_max.x), 0, randf_range(area_min.y, area_max.y))))
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	parent.add_child(node)


static func building(parent, pos, width, depth, wall):
	# Walk-in ruin with a doorway, windows and a roof
	var h = 3.2
	var side = (width - 1.6) / 2.0
	solid(parent, Vector3(width, h, 0.3), pos + Vector3(0, h / 2, -depth / 2), wall)
	for x in [-1, 1]:
		solid(parent, Vector3(side, h, 0.3), pos + Vector3(x * (width - side) / 2.0, h / 2, depth / 2), wall)
		solid(parent, Vector3(0.3, 1.0, depth), pos + Vector3(x * width / 2, 0.5, 0), wall)
		solid(parent, Vector3(0.3, 1.0, depth), pos + Vector3(x * width / 2, h - 0.5, 0), wall)
		for z in [-1, 0, 1]:
			solid(parent, Vector3(0.3, 1.2, 0.8), pos + Vector3(x * width / 2, 1.6, z * (depth / 2 - 0.4)), wall)
	box(parent, Vector3(1.6, 0.8, 0.3), pos + Vector3(0, h - 0.4, depth / 2), wall)
	box(parent, Vector3(width + 0.8, 0.18, depth + 0.8), pos + Vector3(0, h + 0.09, 0), mat(Color(0.22, 0.14, 0.11), 0.8, 0.2, true))


static func truck(parent, pos, paint):
	var dark = mat(Color(0.04, 0.04, 0.04), 0.9)
	solid(parent, Vector3(2.2, 1.3, 3.6), pos + Vector3(0, 1.35, 0.6), paint)
	solid(parent, Vector3(2.2, 1.8, 1.5), pos + Vector3(0, 1.5, -2.1), paint)
	box(parent, Vector3(1.9, 0.6, 0.05), pos + Vector3(0, 1.95, -2.87), mat(Color(0.1, 0.15, 0.18), 0.05, 0.8))
	for x in [-1.1, 1.1]:
		for z in [-2.1, 0.0, 1.6]:
			tube(parent, 0.5, 0.35, pos + Vector3(x, 0.5, z), dark, Vector3(0, 0, PI / 2))


static func sandbags(parent, pos):
	var cloth = mat(Color(0.45, 0.39, 0.25), 1.0, 0.0, true)
	var body = solid(parent, Vector3(2.4, 1.0, 0.5), pos + Vector3(0, 0.5, 0), mat(Color(0, 0, 0)))
	body.get_child(1).visible = false
	for row in 4:
		for i in 4:
			capsule(body, 0.14, 0.62, Vector3(-0.9 + i * 0.6 + (row % 2) * 0.1, -0.37 + row * 0.25, 0), cloth, Vector3(0, 0, PI / 2))

