extends Node3D

const Items = preload("res://items.gd")
const B = preload("res://build.gd")
const Body = preload("res://body.gd")
const Bunker = preload("res://bunker.gd")
const Interact = preload("res://interact.gd")
const Sfx = preload("res://sfx.gd")
const Tests = preload("res://tests.gd")
const Weapons = preload("res://weapons.gd")
const Scope = preload("res://scope.gd")
const DEEP = Vector3(0, 0, -80)  # how far back the bunker sits
const SAVE = "user://profile.save"
const TRIGGER = "trigger_click"
const GRIP = "grip_click"

var origin: XROrigin3D
var camera: XRCamera3D
var left: XRController3D
var right: XRController3D
var env: Environment
var sun: DirectionalLight3D
var hud: Label3D
var nv_quad: MeshInstance3D
var world: Node3D
var gun_holder: Node3D

var profile = {}
var place = "base"
var health = 100.0
var hunger = 100.0
var thirst = 100.0
var watch_labels = []
var bleeding = false
var fracture = false
var boost = 0.0
var night_vision = false
var body: Node3D
var nvg_mount: Node3D
var moving = false
var float_time = 0.0
var message = "Shoot a board to deploy."

var held = null          # item in the left hand
var held_node: Node3D
var panel = ""           # "bag", "secure" or ""
var panel_node: Node3D
var panel_slots = []
var drops = []
var bots = []
var doors = []
var cooldown = 0.0
var trigger_down = false
var racking = false
var rack_start = 0.0
var turned = false
var exit_time = 0.0
var busy = false
var extract_pos = Vector3.ZERO
var interact: Node3D     # levers, lockers, buttons, throwing
var bunker: Node3D       # only set while at home
var power = true         # bunker breaker
var hand_velocity = Vector3.ZERO
var hand_last = Vector3.ZERO
var hovering = false
var support = false      # left hand steadying the gun
var kick = 0.0           # current recoil
var scope: Node3D
var inspect: Label3D


func _ready():
	var xr = XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_load()
	_build_player()
	_go("base")
	if "--smoke" in OS.get_cmdline_user_args():
		var tests = Tests.new()
		add_child(tests)
		tests.run(self)


# ---------- saving ----------

func _fresh_profile():
	return {"guns": [Items.make("ranger"), Items.make("p9")], "armor": Items.make("vest_soft"),
		"helmet": null, "nvg": null, "bag": Items.make("bag_sling"), "secure": [], "reserve": 150, "money": 0}


func _load():
	profile = _fresh_profile()
	if FileAccess.file_exists(SAVE):
		var f = FileAccess.open(SAVE, FileAccess.READ)
		var data = f.get_var()
		if data is Dictionary:
			# Older saves may be missing newer slots
			profile.merge(data, true)


func _save():
	var f = FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_var(profile)


# ---------- player ----------

func _build_player():
	var holder = WorldEnvironment.new()
	env = Environment.new()
	holder.environment = env
	add_child(holder)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.shadow_enabled = true
	add_child(sun)

	origin = XROrigin3D.new()
	add_child(origin)
	camera = XRCamera3D.new()
	camera.position.y = 1.6
	origin.add_child(camera)
	left = XRController3D.new()
	left.tracker = "left_hand"
	left.pose = "aim"
	origin.add_child(left)
	right = XRController3D.new()
	right.tracker = "right_hand"
	right.pose = "aim"
	origin.add_child(right)

	var glove = B.mat(Color(0.16, 0.14, 0.11), 0.9, 0.0, true)
	for hand in [left, right]:
		var palm = Vector3(0, -0.02, 0.05) if hand == left else Vector3(0, -0.08, 0.07)
		B.box(hand, Vector3(0.075, 0.035, 0.085), palm, glove)
		for i in 4:
			B.capsule(hand, 0.009, 0.07, palm + Vector3(-0.027 + i * 0.018, -0.008, -0.06), glove, Vector3(PI / 2 - 0.35, 0, 0))
		var thumb = 0.045 if hand == left else -0.045
		B.capsule(hand, 0.011, 0.06, palm + Vector3(thumb, 0, -0.02), glove, Vector3(PI / 2, -thumb * 12.0, 0))
	body = Body.new()
	add_child(body)
	gun_holder = Node3D.new()
	right.add_child(gun_holder)
	inspect = B.text(right, "", Vector3(0, 0.2, -0.1), 0.00045)
	inspect.no_depth_test = true

	hud = B.text(left, "", Vector3(0, 0.1, 0.06), 0.0006)
	hud.no_depth_test = true

	# Wrist watch: health, food and water
	var band = B.mat(Color(0.05, 0.05, 0.05), 0.5, 0.4)
	B.tube(left, 0.04, 0.03, Vector3(0, -0.02, 0.1), band, Vector3(PI / 2, 0, 0))
	B.box(left, Vector3(0.075, 0.012, 0.065), Vector3(0, 0.022, 0.1), band)
	for i in 3:
		var line = B.text(left, "", Vector3(0, 0.0295, 0.082 + i * 0.018), 0.00035, false)
		line.rotation.x = -PI / 2
		line.modulate = [Color(1.0, 0.35, 0.3), Color(1.0, 0.7, 0.2), Color(0.35, 0.75, 1.0)][i]
		watch_labels.append(line)

	var shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;
void fragment() {
	float d = distance(UV, vec2(0.5));
	float grain = fract(sin(dot(UV * 700.0 + vec2(TIME * 13.0), vec2(12.9898, 78.233))) * 43758.5453);
	float edge = smoothstep(0.11, 0.135, d);
	ALBEDO = mix(vec3(0.05, 0.9, 0.2) * (0.7 + grain * 0.6), vec3(0.0), edge);
	ALPHA = mix(0.22 + grain * 0.06, 1.0, edge);
}
"""
	var tint = ShaderMaterial.new()
	tint.shader = shader
	tint.render_priority = 100
	var q = QuadMesh.new()
	q.size = Vector2(2, 2)
	nv_quad = B.mesh(camera, q, Vector3(0, 0, -0.3), tint)
	nv_quad.visible = false
	nvg_mount = Node3D.new()
	camera.add_child(nvg_mount)
	B.goggles(nvg_mount)

	left.button_pressed.connect(_left_pressed)
	left.button_released.connect(_left_released)
	right.button_pressed.connect(_right_pressed)
	right.button_released.connect(_right_released)


func _spot(offset):
	# A point on the body, relative to where the head is facing
	var b = camera.global_transform.basis
	var flat = Vector3(-b.z.x, 0, -b.z.z).normalized()
	var side = flat.cross(Vector3.UP)
	return camera.global_position + side * offset.x + Vector3.UP * offset.y + flat * offset.z


func _near(point, radius):
	return left.global_position.distance_to(point) < radius


func _gun():
	return profile.guns[0]


func _refresh_gun():
	for c in gun_holder.get_children():
		c.queue_free()
	scope = null
	support = false
	var g = _gun()
	if g != null:
		B.gun(gun_holder, g.id, Items.DATA[g.id], g.att, g.mag_in)
		if "scope" in g.att:
			scope = Scope.new()
			scope.position = Vector3(0, 0.08, -0.09)
			gun_holder.add_child(scope)


func _hold(item):
	held = item
	held_node = B.item_model(left, item, Items.DATA[item.id])
	message = "Holding " + Items.DATA[item.id].name


func _empty_hand():
	held = null
	if is_instance_valid(held_node):
		held_node.queue_free()


# ---------- input ----------

func _right_pressed(button):
	var g = _gun()
	if button == GRIP and right.global_position.distance_to(_spot(Vector3(0.14, -0.45, 0.18))) < 0.22:
		_toggle_panel("secure")
	elif panel == "secure":
		return
	elif button == TRIGGER:
		trigger_down = true
		_fire()
	elif button == "ax_button" and g != null and g.mag_in and Items.DATA[g.id].reload == "mag":
		profile.reserve += g.ammo
		g.ammo = 0
		g.mag_in = false
		_refresh_gun()
		message = "Mag out. Take a new one from your hip."
	elif button == "by_button":
		profile.guns.reverse()
		_refresh_gun()


func _right_released(button):
	if button == GRIP and panel == "secure":
		_close_panel()
	elif button == TRIGGER:
		trigger_down = false


func _left_pressed(button):
	if button == "by_button" and place != "base":
		message = "Reach the green smoke to extract."
	elif button == TRIGGER and held != null:
		_use_held()
	elif button == GRIP and held == null:
		_grab()


func _left_released(button):
	if button != GRIP:
		return
	if support:
		support = false
		return
	if interact.active != null:
		interact.release()
		return
	if racking:
		racking = false
		var g = _gun()
		var pull = right.to_local(left.global_position).z - rack_start
		if g != null and pull > 0.08:
			g.ready = true
			message = "Chambered."
		return
	if held != null:
		_place_held()


func _grab():
	var g = _gun()
	# Flip the goggles by grabbing them at your forehead
	if profile.nvg != null and _near(camera.to_global(Vector3(0, 0.09, -0.12)), 0.2):
		_flip_nvg()
		return
	# Open or close containers
	if _near(_spot(Vector3(-0.22, -0.12, -0.18)), 0.22):
		_toggle_panel("bag")
		return
	# Take the closest item out of an open container
	var best = null
	for slot in panel_slots:
		if is_instance_valid(slot.node) and _near(slot.node.global_position, 0.09):
			if best == null or left.global_position.distance_to(slot.node.global_position) < left.global_position.distance_to(best.node.global_position):
				best = slot
	if best != null:
		var list = _panel_list()
		if best.index < list.size():
			_hold(list.pop_at(best.index))
			_draw_panel()
		return
	# Charging handle, pump or bolt
	if g != null and not g.ready and _near(right.to_global(Vector3(0, 0.04, 0.02)), 0.14):
		racking = true
		rack_start = right.to_local(left.global_position).z
		return
	# At the workbench a grip pulls a part off; anywhere else it steadies the gun
	if _at_workbench() and _detach():
		return
	if g != null and panel == "" and Items.DATA[g.id].len > 0.3 and _near(_fore_point(g), 0.13):
		support = true
		left.trigger_haptic_pulse("haptic", 0.0, 0.4, 0.05, 0.0)
		return
	# Fresh mag or shell from the hip
	if g != null and _near(_spot(Vector3(-0.2, -0.7, 0.05)), 0.25):
		var reload = Items.DATA[g.id].reload
		if profile.reserve > 0 and (reload != "mag" or not g.mag_in):
			held = {"id": "round"}
			var size = Vector3(0.03, 0.12, 0.05) if reload == "mag" else Vector3(0.022, 0.022, 0.065)
			held_node = Node3D.new()
			left.add_child(held_node)
			B.box(held_node, size, Vector3.ZERO, B.mat(Color(0.7, 0.55, 0.2), 0.4, 0.8))
			message = "Bring it to the gun."
		return
	# Levers and doors come before loose items so handles are easy to catch
	if interact.grab(left.global_position):
		left.trigger_haptic_pulse("haptic", 0.0, 0.5, 0.05, 0.0)
		return
	# Pick up the closest thing that is not behind a wall or a shut door
	var found = _closest_drop(left.global_position)
	if found != null:
		drops.erase(found)
		found.node.queue_free()
		_hold(found.item)


func _closest_drop(point):
	var found = null
	var far = 0.7
	for d in drops:
		var dist = point.distance_to(d.node.global_position)
		if dist >= far:
			continue
		var hit = _ray(camera.global_position, d.node.global_position)
		if hit and hit.collider.has_meta("cover"):
			continue
		far = dist
		found = d
	return found


func _place_held():
	var item = held
	var g = _gun()
	var on_gun = g != null and panel != "secure" and left.global_position.distance_to(right.global_position) < 0.25
	if item.id == "round":
		if on_gun:
			if Items.DATA[g.id].reload == "mag":
				var n = min(Items.capacity(g), profile.reserve)
				profile.reserve -= n
				g.ammo = n
				g.mag_in = true
				g.ready = false
				message = "Now pull the charging handle back."
			elif g.ammo < Items.capacity(g):
				g.ammo += 1
				profile.reserve -= 1
			_refresh_gun()
		_empty_hand()
		return

	var d = Items.DATA[item.id]
	if d.type == "key":
		for door in doors:
			if door.key == item.id and is_instance_valid(door.node) and _near(door.reader, 0.3):
				door.node.queue_free()
				message = "Access granted."
				return
	if d.type == "att" and on_gun:
		if item.id in g.att:
			message = "Already fitted."
		elif not Weapons.fits(g.id, item.id):
			message = d.name + " does not fit the " + Items.DATA[g.id].name
		else:
			var old = Weapons.fit(g, item.id)
			_empty_hand()
			_trim_ammo(g)
			_refresh_gun()
			message = d.name + " attached."
			if old != "":
				_hold(Items.make(old))
				message = d.name + " on. Old part in your hand."
			return
	if panel != "" and is_instance_valid(panel_node) and _near(panel_node.global_position, 0.35):
		if _store(item):
			_empty_hand()
			_draw_panel()
			return
	if d.type == "nvg" and _near(camera.global_position, 0.3):
		_equip("nvg", item)
		return
	if d.type == "helmet" and _near(camera.global_position, 0.3):
		_equip("helmet", item)
		return
	if d.type == "armor" and _near(_spot(Vector3(0, -0.35, 0.1)), 0.25):
		_equip("armor", item)
		return
	if d.type == "bag" and _near(_spot(Vector3(-0.22, -0.12, -0.18)), 0.25):
		_close_panel()
		_equip("bag", item)
		return
	if d.type == "gun" and _near(_spot(Vector3(0.22, -0.12, -0.15)), 0.3):
		var old = profile.guns[1]
		profile.guns[1] = item
		_empty_hand()
		if old != null:
			_drop(old, _spot(Vector3(0.3, -0.5, 0.5)))
		message = "On your shoulder. Press B to swap."
		return
	if hand_velocity.length() > Interact.THROW_SPEED:
		var model = Node3D.new()
		B.item_model(model, item, d)
		interact.throw(item, model, left.global_position, hand_velocity * 1.4)
	else:
		_drop(item, left.global_position)
	_empty_hand()


func _fore_point(g):
	return gun_holder.to_global(Vector3(0, -0.02, -Items.DATA[g.id].len * 0.55))


func _trim_ammo(g):
	# Rounds that no longer fit go back to the spare supply
	var extra = g.ammo - Items.capacity(g)
	if extra > 0:
		g.ammo -= extra
		profile.reserve += extra


func _at_workbench():
	return bunker != null and right.global_position.distance_to(bunker.workbench) < 0.7


func _detach():
	var g = _gun()
	if g == null:
		return false
	var best = ""
	var far = 0.1
	for att in g.att:
		var dist = left.global_position.distance_to(gun_holder.to_global(Weapons.mount(g.id, att)))
		if dist < far:
			far = dist
			best = att
	if best == "":
		return false
	g.att.erase(best)
	_trim_ammo(g)
	_refresh_gun()
	_hold(Items.make(best))
	Sfx.play(self, left.global_position, "click")
	return true


func _aim(delta):
	kick = lerp(kick, 0.0, min(1.0, delta * 9.0))
	gun_holder.transform = Transform3D()
	var g = _gun()
	if g == null:
		support = false
	if support:
		var target = left.global_position + Vector3.UP * 0.04
		var dir = target - gun_holder.global_position
		# Let go if the hands drift too far apart or cross over
		if dir.length() > Items.DATA[g.id].len + 0.35 or dir.length() < 0.08:
			support = false
		else:
			gun_holder.look_at(target, right.global_transform.basis.y)
	gun_holder.rotate_object_local(Vector3.RIGHT, kick)
	if bunker != null:
		bunker.show_weapon(g if _at_workbench() else null)
	# Inspect: bring the gun up near your face to check it
	var close = g != null and not _at_workbench() and camera.global_position.distance_to(right.global_position) < 0.35
	inspect.text = "%s\n%d/%d%s\n%s" % [Items.DATA[g.id].name, g.ammo, Items.capacity(g), "" if g.ready else "  NOT CHAMBERED",
		", ".join(g.att.map(func(a): return Items.DATA[a].name))] if close else ""


func _equip(slot, item):
	var old = profile[slot]
	# Keep what was in the old bag
	if slot == "bag" and old != null:
		item.inside.append_array(old.inside)
		old.inside = []
	profile[slot] = item
	_empty_hand()
	if old != null:
		_drop(old, _spot(Vector3(0.3, -0.5, 0.5)))
	message = "Equipped " + Items.DATA[item.id].name
	if slot == "nvg":
		message = "Goggles on. Grab your forehead to flip them."
	_dress()


func _use_held():
	if held.id == "round":
		return
	var d = Items.DATA[held.id]
	if d.type == "ammo":
		profile.reserve += 60
		_empty_hand()
	elif d.type == "med":
		health = min(100.0, health + d.heal)
		if "bleed" in d.cures:
			bleeding = false
		if "fracture" in d.cures:
			fracture = false
		boost = max(boost, d.get("boost", 0.0))
		hunger = min(100.0, hunger + d.get("eat", 0.0))
		thirst = min(100.0, thirst + d.get("drink", 0.0))
		message = "Used " + d.name
		_empty_hand()


func _dress():
	body.dress(profile)
	nvg_mount.visible = profile.nvg != null
	if profile.nvg == null:
		night_vision = false
	_pose_nvg(false)


func _pose_nvg(animate):
	# Down sits just under the eyes' view, up rests on the forehead
	var pos = Vector3(0, -0.05, -0.09) if night_vision else Vector3(0, 0.11, -0.13)
	var tilt = 0.0 if night_vision else 1.2
	if animate:
		var tween = create_tween().set_parallel(true)
		tween.tween_property(nvg_mount, "position", pos, 0.25)
		tween.tween_property(nvg_mount, "rotation:x", tilt, 0.25)
	else:
		nvg_mount.position = pos
		nvg_mount.rotation.x = tilt


func _flip_nvg():
	night_vision = not night_vision
	_pose_nvg(true)
	# The lenses cover the view, so hide the model while they are down
	nvg_mount.visible = true
	if night_vision:
		get_tree().create_timer(0.25).timeout.connect(func(): nvg_mount.visible = not night_vision)
	_light_scene()


# ---------- containers ----------

func _panel_list():
	if panel == "secure":
		return profile.secure
	return profile.bag.inside


func _panel_cap():
	if panel == "secure":
		return 16
	return Items.DATA[profile.bag.id].cap


func _store(item):
	var type = Items.DATA[item.id].type
	if _panel_list().size() >= _panel_cap():
		message = "No room."
		return false
	if type == "bag" and panel == "bag":
		message = "That will not fit."
		return false
	_panel_list().append(item)
	return true


func _close_panel():
	panel = ""
	gun_holder.visible = true
	body.case_on_belt.visible = true
	panel_slots = []
	if is_instance_valid(panel_node):
		panel_node.queue_free()


func _toggle_panel(which):
	var was = panel
	_close_panel()
	if was == which or (which == "bag" and profile.bag == null):
		return
	panel = which
	panel_node = Node3D.new()
	add_child(panel_node)
	if which == "secure":
		gun_holder.visible = false
		body.case_on_belt.visible = false
		trigger_down = false
		_place_case()
	else:
		_place_panel(_spot(Vector3(-0.15, -0.4, 0.42)))
	_draw_panel()


func _place_panel(pos):
	panel_node.global_position = pos
	var face = Vector3(camera.global_position.x, pos.y, camera.global_position.z)
	if face.distance_to(pos) > 0.05:
		panel_node.look_at(face, Vector3.UP, true)


func _draw_panel():
	for c in panel_node.get_children():
		c.queue_free()
	panel_slots = []
	var cap = _panel_cap()
	var secure = panel == "secure"
	var cols = 4
	var rows = int(ceil(cap / float(cols)))
	var list = _panel_list()
	if secure:
		_build_case()
	else:
		var shell = Items.DATA[profile.bag.id].color
		B.box(panel_node, Vector3(cols * 0.13 + 0.04, rows * 0.12 + 0.04, 0.02), Vector3(0, 0, -0.06), B.mat(shell, 0.8, 0.0, true))
		B.text(panel_node, Items.DATA[profile.bag.id].name, Vector3(0, rows * 0.06 + 0.07, 0), 0.0008, false)
	for i in cap:
		var x = (i % cols - (cols - 1) / 2.0) * (0.105 if secure else 0.13)
		var row = (rows - 1) / 2.0 - int(i / cols)
		var slot = Node3D.new()
		slot.position = Vector3(x, 0.05, -row * 0.085) if secure else Vector3(x, row * 0.12, 0)
		panel_node.add_child(slot)
		if not secure:
			B.box(slot, Vector3(0.115, 0.105, 0.005), Vector3(0, 0, -0.045), B.mat(Color(0.05, 0.05, 0.05)))
		if i < list.size():
			var d = Items.DATA[list[i].id]
			var model = B.item_model(slot, list[i], d)
			model.scale = Vector3.ONE * (0.25 if d.type in ["armor", "helmet", "bag"] else 0.65)
			if d.type == "gun":
				model.rotation.y = PI / 2
				model.scale = Vector3.ONE * (0.11 / max(d["len"], 0.2))
			var label = B.text(slot, d.name, Vector3(0, 0.055, 0.02), 0.00035)
			label.no_depth_test = true
			label.visible = false
			panel_slots.append({"node": slot, "index": i, "model": model, "label": label, "base": slot.position.y})


func _build_case():
	# A hard case with a foam floor and an open lid
	var shell = B.mat(Color(0.42, 0.33, 0.12), 0.4, 0.75, true)
	var foam = B.mat(Color(0.03, 0.03, 0.03), 1.0, 0.0, true)
	var steel = B.mat(Color(0.5, 0.5, 0.52), 0.3, 0.9)
	B.box(panel_node, Vector3(0.46, 0.025, 0.38), Vector3(0, -0.02, 0), shell)
	B.box(panel_node, Vector3(0.43, 0.01, 0.35), Vector3(0, -0.003, 0), foam)
	for x in [-0.22, 0.22]:
		B.box(panel_node, Vector3(0.022, 0.09, 0.38), Vector3(x, 0.02, 0), shell)
	for z in [-0.18, 0.18]:
		B.box(panel_node, Vector3(0.46, 0.09, 0.022), Vector3(0, 0.02, z), shell)
	for x in [-0.12, 0.12]:
		B.box(panel_node, Vector3(0.045, 0.035, 0.012), Vector3(x, 0.05, 0.194), steel)
		B.tube(panel_node, 0.012, 0.06, Vector3(x, 0.065, -0.19), steel, Vector3(0, 0, PI / 2))
	var lid = Node3D.new()
	lid.position = Vector3(0, 0.065, -0.19)
	lid.rotation.x = -0.25
	panel_node.add_child(lid)
	B.box(lid, Vector3(0.46, 0.34, 0.03), Vector3(0, 0.17, 0), shell)
	B.box(lid, Vector3(0.42, 0.3, 0.008), Vector3(0, 0.17, 0.018), foam)
	B.text(lid, "SECURE", Vector3(0, 0.17, 0.025), 0.001, false)


func _place_case():
	var pos = right.global_position + Vector3.UP * 0.05
	var toward = camera.global_position - pos
	toward.y = 0
	panel_node.global_position = pos
	if toward.length() > 0.05:
		panel_node.global_rotation = Vector3(0, atan2(toward.x, toward.z), 0)


func _float_items(delta):
	float_time += delta
	for slot in panel_slots:
		if not is_instance_valid(slot.node):
			continue
		var close = left.global_position.distance_to(slot.node.global_position) < 0.09
		slot.label.visible = close
		if panel == "secure":
			slot.node.position.y = slot.base + sin(float_time * 2.0 + slot.index) * 0.008 + (0.02 if close else 0.0)
			slot.model.rotation.y += delta * 0.6


# ---------- shooting ----------

func _ray(from, to, skip = []):
	var q = PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(q)


func _flash(pos):
	var light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.3)
	light.omni_range = 5.0
	light.light_energy = 3.0
	add_child(light)
	light.global_position = pos
	get_tree().create_timer(0.05).timeout.connect(light.queue_free)


func _tracer(from, to, color):
	if from.distance_to(to) < 0.5:
		return
	var line = B.box(self, Vector3(0.008, 0.008, from.distance_to(to)), Vector3.ZERO, B.mat(color, 0.5, 0.0, false, 3.0))
	line.look_at_from_position((from + to) / 2.0, to, Vector3.UP)
	get_tree().create_timer(0.05).timeout.connect(line.queue_free)


func _fire():
	var g = _gun()
	if g == null or cooldown > 0 or panel == "secure":
		return
	var d = Items.DATA[g.id]
	if g.ammo <= 0 or not g.ready:
		message = "Click. Reload or chamber."
		trigger_down = false
		Sfx.play(self, right.global_position, "click")
		return
	cooldown = d.rate
	g.ammo -= 1
	if d.reload != "mag":
		g.ready = false
	var spread = Weapons.spread(g, support)
	var forward = -gun_holder.global_transform.basis.z
	var muzzle = right.global_position + forward * d["len"]
	for i in d.pellets:
		var dir = (forward + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
		var hit = _ray(right.global_position, right.global_position + dir * 80.0)
		var end = hit.position if hit else right.global_position + dir * 80.0
		_tracer(muzzle, end, Color(1.0, 0.8, 0.4))
		if hit:
			_hit(hit.collider, d.dmg)
	Sfx.play(self, muzzle, "quiet" if "suppressor" in g.att else "shot")
	if not ("suppressor" in g.att):
		_flash(muzzle)
		for bot in bots:
			if bot.node.global_position.distance_to(muzzle) < 30.0:
				bot.alert = 8.0
	kick += Weapons.recoil(g, support)
	right.trigger_haptic_pulse("haptic", 0.0, 0.8, 0.06, 0.0)


func _hit(body, dmg):
	if body.has_meta("map"):
		_go(body.get_meta("map"))
		return
	if body.has_meta("target"):
		bunker.hit_target(body.get_meta("target"))
		return
	if not body.has_meta("bot"):
		return
	var bot = body.get_meta("bot")
	if not (bot in bots):
		return
	bot.hp -= dmg * (2.5 if body.get_meta("head") else 1.0) * (1.0 - bot.armor)
	bot.alert = 8.0
	if bot.hp <= 0:
		_kill(bot)


# ---------- loot ----------

func _drop(item, pos):
	var d = Items.DATA[item.id]
	var node = Node3D.new()
	world.add_child(node)
	node.global_position = Vector3(pos.x, max(pos.y, 0.15), pos.z)
	# Let dropped things settle on whatever is below them
	var hit = _ray(node.global_position, node.global_position + Vector3.DOWN * 4.0)
	if hit:
		node.global_position.y = hit.position.y + 0.15
	B.item_model(node, item, d)
	B.text(node, d.name, Vector3(0, 0.22, 0), 0.0012)
	drops.append({"node": node, "item": item})


# ---------- bots ----------

func _bot(pos, tier, key = ""):
	var body = Node3D.new()
	body.position = pos
	world.add_child(body)
	var cloth = B.mat([Color(0.22, 0.26, 0.15), Color(0.16, 0.17, 0.2), Color(0.35, 0.08, 0.06)][tier], 0.95, 0.0, true)
	var skin = B.mat(Color(0.6, 0.43, 0.33))
	var dark = B.mat(Color(0.07, 0.07, 0.07), 0.6, 0.3)
	for x in [-0.13, 0.13]:
		B.capsule(body, 0.09, 0.9, Vector3(x, 0.45, 0), cloth)
		B.box(body, Vector3(0.16, 0.12, 0.28), Vector3(x, 0.06, 0.05), dark)
	B.capsule(body, 0.22, 0.75, Vector3(0, 1.18, 0), cloth)
	B.box(body, Vector3(0.38, 0.38, 0.3), Vector3(0, 1.22, 0.02), dark)
	for x in [-0.27, 0.27]:
		B.capsule(body, 0.065, 0.62, Vector3(x, 1.18, 0.1), cloth, Vector3(-0.7, 0, 0))
	B.capsule(body, 0.12, 0.28, Vector3(0, 1.66, 0), skin)
	B.capsule(body, 0.14, 0.24, Vector3(0, 1.75, -0.01), cloth)
	B.box(body, Vector3(0.18, 0.04, 0.03), Vector3(0, 1.69, 0.115), B.mat(Color(1, 0.25, 0.1), 0.5, 0.0, false, 1.5))
	var rifle = B.gun(body, "ranger", Items.DATA["ranger"], [], true)
	rifle.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.12, 1.15, 0.32))
	if tier == 2:
		body.scale = Vector3.ONE * 1.15

	var bot = {"node": body, "hp": [100.0, 160.0, 450.0][tier], "armor": [0.0, 0.25, 0.4][tier],
		"tier": tier, "key": key, "home": pos, "goal": pos, "alert": 0.0, "shoot": 3.0, "rids": []}
	for part in [[Vector3(0.55, 1.5, 0.4), Vector3(0, 0.75, 0), false], [Vector3(0.3, 0.32, 0.3), Vector3(0, 1.7, 0), true]]:
		var hitbox = StaticBody3D.new()
		hitbox.position = part[1]
		body.add_child(hitbox)
		var shape = CollisionShape3D.new()
		var s = BoxShape3D.new()
		s.size = part[0]
		shape.shape = s
		hitbox.add_child(shape)
		hitbox.set_meta("bot", bot)
		hitbox.set_meta("head", part[2])
		bot.rids.append(hitbox.get_rid())
	bots.append(bot)


func _kill(bot):
	var pos = bot.node.global_position
	bots.erase(bot)
	bot.node.queue_free()
	var loot = [Items.COMMON.pick_random(), Items.COMMON.pick_random()]
	if bot.tier > 0:
		loot.append(Items.RARE.pick_random())
	if bot.tier == 2:
		loot.append_array([Items.RARE.pick_random(), "idol"])
	if bot.tier > 0 and randf() < 0.2:
		loot.append("nvg")
	if bot.key != "":
		loot.append(bot.key)
	for i in loot.size():
		var around = Vector3(cos(i * 1.3), 0, sin(i * 1.3)) * 0.45
		_drop.call_deferred(Items.make(loot[i]), pos + around + Vector3(0, 0.6, 0))


func _update_bots(delta):
	var head = camera.global_position
	for bot in bots:
		var node = bot.node
		var eyes = node.global_position + Vector3(0, 1.65, 0)
		var far = eyes.distance_to(head)
		if far > 55.0:
			continue
		var sight = 26.0 if place == "mill" else 16.0
		var seen = far < (35.0 if bot.alert > 0 else sight) and not _ray(eyes, head, bot.rids)
		bot.alert -= delta
		var goal = bot.goal
		if seen:
			bot.alert = 8.0
			goal = head
			bot.shoot -= delta
			if bot.shoot <= 0:
				bot.shoot = randf_range(0.8, 1.8)
				_flash(eyes)
				var odds = clamp(0.75 - far * 0.025, 0.15, 0.7)
				var hurt = randf() < odds
				_tracer(eyes + Vector3(0, -0.4, 0), head + Vector3(0, -0.3, 0) if hurt else head + Vector3(randf_range(-1, 1), 0.4, 0), Color(1.0, 0.5, 0.2))
				if hurt:
					_damage([14.0, 20.0, 28.0][bot.tier])
		elif node.global_position.distance_to(bot.goal) < 0.5:
			bot.goal = bot.home + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		var dir = goal - node.global_position
		dir.y = 0
		if dir.length() < 0.2:
			continue
		dir = dir.normalized()
		node.rotation.y = atan2(dir.x, dir.z)
		if seen and far < 8.0:
			continue
		var chest = node.global_position + Vector3(0, 0.6, 0)
		if _ray(chest, chest + dir * 0.7, bot.rids):
			bot.goal = bot.home
		else:
			node.global_position += dir * (1.6 if bot.alert > 0 else 0.7) * delta


func _damage(amount):
	var slot = "helmet" if randf() < 0.2 else "armor"
	if slot == "helmet":
		amount *= 1.6
	var piece = profile[slot]
	if piece != null:
		var soaked = amount * Items.DATA[piece.id].block
		amount -= soaked
		piece.dur -= soaked * 2.0
		if piece.dur <= 0:
			profile[slot] = null
			_dress()
			message = "Your " + Items.DATA[piece.id].name + " broke!"
	health -= amount
	if randf() < 0.25:
		bleeding = true
	if randf() < 0.08:
		fracture = true
	left.trigger_haptic_pulse("haptic", 0.0, 1.0, 0.2, 0.0)


# ---------- maps ----------

func _go(where):
	if busy:
		return
	busy = true
	_rebuild.call_deferred(where)


func _rebuild(where):
	place = where
	_close_panel()
	_empty_hand()
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	world = Node3D.new()
	add_child(world)
	drops = []
	bots = []
	doors = []
	health = 100.0
	hunger = 100.0
	thirst = 100.0
	bleeding = false
	fracture = false
	boost = 0.0
	exit_time = 0.0
	power = true
	bunker = null
	interact = Interact.new()
	interact.land = _drop
	world.add_child(interact)
	origin.global_transform = Transform3D()
	_light_scene()
	_refresh_gun()
	_dress()
	# Wait for the new walls to exist in the physics world
	await get_tree().physics_frame
	await get_tree().physics_frame
	if where == "base":
		bunker = Bunker.new()
		world.add_child(bunker)
		bunker.build(self)
	else:
		await _build_raid(where == "dark")
	busy = false


func _light_scene():
	var dark = place == "dark"
	var sky = Color(0.008, 0.01, 0.018) if dark else Color(0.55, 0.6, 0.64)
	if dark:
		env.background_mode = Environment.BG_COLOR
		env.background_color = sky
	else:
		if env.sky == null:
			var look = ProceduralSkyMaterial.new()
			look.sky_top_color = Color(0.24, 0.36, 0.52)
			look.sky_horizon_color = Color(0.62, 0.64, 0.64)
			look.ground_horizon_color = Color(0.55, 0.55, 0.52)
			env.sky = Sky.new()
			env.sky.sky_material = look
		env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_light_color = sky
	env.fog_sky_affect = 0.2
	env.fog_density = 0.035 if dark else 0.009
	env.ambient_light_color = Color(0.3, 0.35, 0.5) if dark else Color(0.7, 0.72, 0.75)
	env.ambient_light_energy = 0.12 if dark else 0.65
	sun.light_energy = 0.04 if dark else 1.1
	sun.light_color = Color(0.6, 0.7, 1.0) if dark else Color(1.0, 0.93, 0.8)
	sun.shadow_enabled = false
	if place == "base":
		# Indoors: the lamps do the work
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.BLACK
		env.fog_density = 0.004
		env.ambient_light_energy = 0.3 if power else 0.03
		sun.light_energy = 0.0
	if night_vision:
		env.ambient_light_color = Color(0.6, 1.0, 0.65)
		env.ambient_light_energy = 2.2
		env.fog_density = 0.006
	nv_quad.visible = night_vision


func _board(map, title, pos):
	var body = B.solid(world, Vector3(1.6, 1.0, 0.1), pos, B.mat(Color(0.12, 0.2, 0.14), 0.8, 0.0, true))
	body.set_meta("map", map)
	B.text(body, title, Vector3(0, 0, 0.07), 0.003, false)


func _room(x, key, color):
	# One locked vault inside the bunker, front at z = -36
	var steel = B.mat(Color(0.22, 0.25, 0.27), 0.45, 0.7, true)
	var accent = B.mat(color, 0.5, 0.2, false, 1.2)
	B.solid(world, Vector3(0.3, 3.4, 5), Vector3(x - 3, 1.7, -38.5) + DEEP, steel)
	for side in [-2.1, 2.1]:
		B.solid(world, Vector3(1.8, 3.4, 0.3), Vector3(x + side, 1.7, -36) + DEEP, steel)
	var door = B.solid(world, Vector3(2.4, 3.0, 0.2), Vector3(x, 1.5, -36) + DEEP, B.mat(Color(0.3, 0.3, 0.32), 0.35, 0.85, true))
	for y in [-1.0, 0.0, 1.0]:
		B.box(door, Vector3(2.3, 0.12, 0.05), Vector3(0, y, 0.12), steel)
	B.box(door, Vector3(2.3, 0.05, 0.02), Vector3(0, 0.5, 0.13), accent)
	B.box(world, Vector3(0.16, 0.24, 0.08), Vector3(x + 1.45, 1.2, -35.8) + DEEP, accent)
	doors.append({"node": door, "key": key, "reader": Vector3(x + 1.45, 1.2, -35.7) + DEEP})
	B.lamp(world, Vector3(x, 3.0, -38.5) + DEEP, color.lerp(Color.WHITE, 0.6), 5.0)
	B.solid(world, Vector3(4.5, 0.8, 0.8), Vector3(x, 0.4, -40.3) + DEEP, steel)
	for i in 4:
		_drop(Items.make(Items.RARE.pick_random()), Vector3(x - 1.6 + i * 1.05, 1.2, -40.3) + DEEP)


func _build_raid(dark):
	var ground = B.mat(Color(0.12, 0.13, 0.14) if dark else Color(0.3, 0.29, 0.18), 1.0, 0.0, true)
	var wall = B.mat(Color(0.2, 0.22, 0.25) if dark else Color(0.55, 0.38, 0.28), 0.95, 0.0, true)
	var concrete = B.mat(Color(0.38, 0.39, 0.37), 0.9, 0.0, true)
	# 140 x 160 metres
	B.solid(world, Vector3(140, 0.2, 160), Vector3(0, -0.1, -60), ground)
	for x in [-70, 70]:
		B.solid(world, Vector3(0.6, 6, 160), Vector3(x, 3, -60), wall)
	for z in [20, -140]:
		B.solid(world, Vector3(140, 6, 0.6), Vector3(0, 3, z), wall)
	# Cracked road from the start to the bunker, then ground clutter
	B.box(world, Vector3(6, 0.02, 128), Vector3(0, 0.01, -46), B.mat(Color(0.14, 0.14, 0.14), 0.95, 0.0, true))
	var rock = SphereMesh.new()
	rock.radius = 0.12
	rock.height = 0.14
	rock.radial_segments = 7
	rock.rings = 3
	B.scatter(world, rock, concrete, 700, Vector2(-68, -138), Vector2(68, 18), 0.3, 1.6)
	var tuft = CylinderMesh.new()
	tuft.top_radius = 0.0
	tuft.bottom_radius = 0.05
	tuft.height = 0.4
	tuft.radial_segments = 4
	tuft.rings = 1
	B.scatter(world, tuft, B.mat(Color(0.12, 0.14, 0.1) if dark else Color(0.36, 0.4, 0.16), 1.0), 2500, Vector2(-68, -138), Vector2(68, 18), 0.4, 1.4)

	var paints = [Color(0.3, 0.1, 0.08), Color(0.08, 0.18, 0.28), Color(0.1, 0.22, 0.14)]
	if dark:
		# Container yard
		for gx in [-48, -28, -12, 14, 30, 50]:
			for gz in [-10, -34, -58, -82]:
				var p = Vector3(gx + randf_range(-4, 4), 0, gz + randf_range(-6, 6))
				var paint = B.mat(paints.pick_random(), 0.6, 0.4, true)
				for level in randi_range(1, 2):
					var box = B.solid(world, Vector3(6, 2.6, 2.4), p + Vector3(0, 1.3 + level * 2.6 - 2.6, 0), paint)
					for i in 6:
						B.box(box, Vector3(0.12, 2.5, 2.5), Vector3(-2.5 + i, 0, 0), paint)
		for p in [Vector3(-8, 3.5, -12), Vector3(9, 3.5, -40), Vector3(-20, 3.5, -70), Vector3(0, 3.5, 2)]:
			B.lamp(world, p, Color(1.0, 0.55, 0.2), 9.0, 1.0)
			B.tube(world, 0.06, 3.5, p - Vector3(0, 1.75, 0), concrete)
	else:
		# Abandoned village around the old mill
		for p in [Vector3(-20, 0, -14), Vector3(22, 0, -20), Vector3(-42, 0, -40), Vector3(40, 0, -55), Vector3(-18, 0, -62), Vector3(20, 0, -88), Vector3(-45, 0, -95), Vector3(48, 0, -12)]:
			B.building(world, p, 8.0, 6.0, wall)
			_drop(Items.make(Items.COMMON.pick_random()), p + Vector3(0, 0.8, -1.5))
		B.building(world, Vector3(-30, 0, -28), 12.0, 9.0, concrete)
		B.tube(world, 2.2, 14.0, Vector3(-42, 7, -22), wall)
		for i in 90:
			var x = randf_range(28, 66) * (1 if i % 2 else -1)
			B.tree(world, Vector3(x, 0, randf_range(-134, 14)))

	var steel = B.mat(Color(0.2, 0.24, 0.18), 0.7, 0.4, true)
	for p in [Vector3(-9, 0, -20), Vector3(10, 0, -47), Vector3(-11, 0, -84), Vector3(34, 0, -36), Vector3(-52, 0, -68)]:
		B.truck(world, p, steel)
	for p in [Vector3(4, 0, -26), Vector3(-4, 0, -50), Vector3(3, 0, -76), Vector3(-7, 0, -103), Vector3(7, 0, -103), Vector3(25, 0, -70), Vector3(-33, 0, -80)]:
		B.sandbags(world, p)
	for i in 50:
		var p = Vector3(randf_range(5, 62) * (1 if i % 2 else -1), 0, randf_range(-102, -6))
		if i % 3:
			B.crate(world, p, randf_range(0.7, 1.3))
		else:
			B.barrel(world, p)
	# Bunker: blast entrance, ribbed hall and three vaults
	for x in [-12.0, 12.0]:
		B.solid(world, Vector3(18, 4, 0.8), Vector3(x, 2, -31) + DEEP, concrete)
		B.solid(world, Vector3(0.6, 4, 17), Vector3(x * 0.79, 2, -39.5) + DEEP, concrete)
	B.box(world, Vector3(20, 0.4, 17.5), Vector3(0, 4.2, -39.5) + DEEP, concrete)
	var hazard = B.mat(Color(0.9, 0.7, 0.05), 0.6, 0.2, true)
	var black = B.mat(Color(0.05, 0.05, 0.05))
	for i in 12:
		for x in [-3.05, 3.05]:
			B.box(world, Vector3(0.3, 0.3, 0.9), Vector3(x, 0.17 + i * 0.3, -31) + DEEP, hazard if i % 2 else black)
	B.text(world, "SECTOR 9", Vector3(0, 3.6, -30.5) + DEEP, 0.008, false)
	var metal = B.mat(Color(0.18, 0.19, 0.2), 0.35, 0.85, true)
	for z in [-33.0, -35.0]:
		B.box(world, Vector3(18.6, 0.25, 0.25), Vector3(0, 3.85, z) + DEEP, metal)
		for x in [-9.0, 9.0]:
			B.box(world, Vector3(0.25, 4, 0.25), Vector3(x, 2, z) + DEEP, metal)
	for y in [3.3, 3.55]:
		B.tube(world, 0.08, 18, Vector3(0, y, -31.7) + DEEP, metal, Vector3(0, 0, PI / 2))
	for x in [-6.0, 0.0, 6.0]:
		B.lamp(world, Vector3(x, 3.6, -34) + DEEP, Color(1.0, 0.25, 0.15) if dark else Color(0.85, 0.92, 1.0), 6.0)
	_room(-6.0, "key_red", Color(0.9, 0.1, 0.1))
	_room(0.0, "key_blue", Color(0.1, 0.35, 1.0))
	_room(6.0, "key_yellow", Color(1.0, 0.8, 0.1))
	B.solid(world, Vector3(0.3, 3.4, 5), Vector3(9, 1.7, -38.5) + DEEP, concrete)

	# Back wall of the vaults
	B.solid(world, Vector3(18.6, 3.4, 0.3), Vector3(0, 1.7, -41) + DEEP, concrete)

	await get_tree().physics_frame
	await get_tree().physics_frame

	for i in 45:
		_drop(Items.make(Items.COMMON.pick_random()), Vector3(randf_range(-60, 60), 2.0, randf_range(-102, -4)))
	_drop(Items.make("key_yellow"), Vector3(randf_range(-40, 40), 2.0, randf_range(-100, -30)))
	# One pair of goggles is always hidden somewhere in the raid
	var hides = [Vector3(-30, 2, -28), Vector3(22, 2, -20), Vector3(-18, 2, -62)]
	if dark:
		hides = [Vector3(2, 2, -30), Vector3(-2, 2, -66), Vector3(2, 2, -92)]
	var hide = hides.pick_random()
	_drop(Items.make("nvg"), hide)
	var spots = []
	for x in [-45, -18, 16, 44]:
		for z in [-28, -54, -78, -100]:
			spots.append(Vector3(x + randf_range(-5, 5), 0, z + randf_range(-5, 5)))
	var carrier = randi() % spots.size()
	for i in spots.size():
		_bot(spots[i], 1 if i % 3 == 0 else 0, "key_blue" if i == carrier else "")
	_bot(Vector3(0, 0, -33) + DEEP, 2, "key_red")

	extract_pos = Vector3([-55.0, 55.0].pick_random(), 0, 6)
	var smoke = B.mat(Color(0.1, 1.0, 0.3, 0.3), 1.0, 0.0, false, 1.5)
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	B.tube(world, 1.5, 30.0, extract_pos + Vector3(0, 15.0, 0), smoke)
	message = "Find the keycards and goggles. Extract at the green smoke."


func _extract():
	var earned = 0
	for list in [profile.secure, profile.bag.inside if profile.bag != null else []]:
		for i in range(list.size() - 1, -1, -1):
			var d = Items.DATA[list[i].id]
			if d.type == "loot":
				earned += d.value
				list.remove_at(i)
	profile.money += earned
	_save()
	message = "Extracted! Sold loot for $%d" % earned
	_go("base")


func _die():
	var fresh = _fresh_profile()
	fresh.secure = profile.secure
	fresh.money = profile.money
	profile = fresh
	_save()
	message = "You died. Only your secure case survived."
	_go("base")


# ---------- every frame ----------

func _hands(delta):
	# Speed of the left hand relative to the play space, used for throwing
	var speed = origin.global_transform.basis * ((left.position - hand_last) / delta)
	hand_last = left.position
	hand_velocity = hand_velocity.lerp(speed, 0.5)
	interact.step(delta)
	interact.drag(left.global_position)
	var points = [left.global_position, right.global_position]
	interact.touch(points)
	# A small buzz when the left hand reaches a handle
	var over = held == null and interact.nearest(left.global_position) != null
	if over and not hovering:
		left.trigger_haptic_pulse("haptic", 0.0, 0.2, 0.03, 0.0)
	hovering = over
	if bunker != null:
		var petted = bunker.pet(points, delta)
		if petted >= 0:
			[left, right][petted].trigger_haptic_pulse("haptic", 0.0, 0.25, 0.1, 0.0)

func _move(delta):
	var stick = left.get_vector2("primary")
	moving = false
	if stick.length() > 0.2:
		var b = camera.global_transform.basis
		var forward = Vector3(-b.z.x, 0, -b.z.z).normalized()
		var side = Vector3(b.x.x, 0, b.x.z).normalized()
		var speed = 2.6
		if fracture and boost <= 0:
			speed = 1.2
		elif boost > 0:
			speed = 3.4
		if left.is_button_pressed("primary_click") and not (fracture and boost <= 0):
			speed += 2.4
		var step = (forward * stick.y + side * stick.x) * speed * delta
		var from = Vector3(camera.global_position.x, 0.9, camera.global_position.z)
		if not _ray(from, from + step + step.normalized() * 0.3):
			origin.global_position += step
			moving = true

	var turn = right.get_vector2("primary").x
	if abs(turn) > 0.7 and not turned:
		turned = true
		var head = camera.global_position
		var t = origin.global_transform
		t.origin -= head
		t = t.rotated(Vector3.UP, -sign(turn) * PI / 6)
		t.origin += head
		origin.global_transform = t
	elif abs(turn) < 0.3:
		turned = false


func _physics_process(delta):
	if busy:
		return
	cooldown -= delta
	boost -= delta
	var g = _gun()
	if trigger_down and g != null and Items.DATA[g.id].auto:
		_fire()
	_move(delta)
	_hands(delta)
	_aim(delta)
	body.follow(camera, origin.global_position.y, [left, right], moving, delta)
	if panel == "secure":
		_place_case()
	_float_items(delta)
	if place != "base":
		_update_bots(delta)
		hunger = max(0.0, hunger - 0.12 * delta)
		thirst = max(0.0, thirst - 0.18 * delta)
		if hunger <= 0.0:
			health -= 0.5 * delta
		if thirst <= 0.0:
			health -= 1.0 * delta
		if bleeding:
			health -= 1.5 * delta
		var flat = Vector2(camera.global_position.x - extract_pos.x, camera.global_position.z - extract_pos.z)
		if flat.length() < 1.8:
			exit_time += delta
			message = "Extracting %d..." % int(ceil(7.0 - exit_time))
			if exit_time >= 7.0:
				_extract()
		else:
			exit_time = 0.0
		if health <= 0 and not busy:
			_die()

	var ammo = "no gun"
	if g != null:
		ammo = "%s %d%s | spare %d" % [Items.DATA[g.id].name, g.ammo, "" if g.ready else " (rack)", profile.reserve]
	var status = (" BLEEDING" if bleeding else "") + (" FRACTURE" if fracture else "")
	hud.text = "%s\n%s\n%s" % [status, ammo, message]
	watch_labels[0].text = "HP %d" % int(health)
	watch_labels[1].text = "FOOD %d" % int(hunger)
	watch_labels[2].text = "H2O %d" % int(thirst)
