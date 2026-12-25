extends Node3D

# Things the hands can physically work: levers, hinged doors, push buttons and thrown items

const B = preload("res://build.gd")
const Sfx = preload("res://sfx.gd")
const REACH = 0.18
const TOUCH = 0.08
const THROW_SPEED = 1.6

var handles = []
var buttons = []
var flying = []
var active = null       # handle being held
var land: Callable      # called with (item, position) when a thrown item lands


func add_lever(parent, pos, yaw, on_change):
	var base = Node3D.new()
	base.position = pos
	base.rotation.y = yaw
	parent.add_child(base)
	B.box(base, Vector3(0.16, 0.42, 0.05), Vector3.ZERO, B.mat(Color(0.9, 0.7, 0.05), 0.6, 0.3, true))
	var pivot = Node3D.new()
	pivot.position.z = 0.03
	base.add_child(pivot)
	B.box(pivot, Vector3(0.03, 0.03, 0.2), Vector3(0, 0, 0.1), B.mat(Color(0.4, 0.4, 0.42), 0.3, 0.9))
	var grip = Node3D.new()
	grip.position.z = 0.22
	pivot.add_child(grip)
	B.tube(grip, 0.025, 0.14, Vector3.ZERO, B.mat(Color(0.8, 0.08, 0.05), 0.5), Vector3(0, 0, PI / 2))
	var h = {"kind": "lever", "pivot": pivot, "grip": grip, "value": 0.0, "on": false, "change": on_change}
	_pose(h)
	handles.append(h)
	return h


func add_swing(parent, hinge, size, material):
	# Hinge on the left edge, opens toward +z of the parent
	var pivot = Node3D.new()
	pivot.position = hinge
	parent.add_child(pivot)
	var door = B.solid(pivot, size, Vector3(size.x / 2, 0, 0), material)
	door.set_meta("cover", true)
	var grip = Node3D.new()
	grip.position = Vector3(size.x - 0.07, 0, 0.06)
	pivot.add_child(grip)
	B.box(grip, Vector3(0.03, 0.16, 0.04), Vector3.ZERO, B.mat(Color(0.7, 0.7, 0.72), 0.3, 0.9))
	var h = {"kind": "swing", "pivot": pivot, "grip": grip, "value": 0.0}
	handles.append(h)
	return h


func add_button(parent, pos, color, title, on_press):
	var node = Node3D.new()
	node.position = pos
	parent.add_child(node)
	B.tube(node, 0.07, 0.04, Vector3(0, -0.03, 0), B.mat(Color(0.1, 0.1, 0.1), 0.5, 0.5))
	var cap = B.tube(node, 0.045, 0.04, Vector3.ZERO, B.mat(color, 0.4, 0.1, false, 0.6))
	B.text(node, title, Vector3(0, 0.14, 0), 0.0007)
	var b = {"node": node, "cap": cap, "armed": true, "press": on_press}
	buttons.append(b)
	return b


func set_lever(h, on):
	h.on = on
	h.value = 1.0 if on else 0.0
	_pose(h)


func _pose(h):
	if h.kind == "lever":
		h.pivot.rotation.x = lerp(-0.7, 0.7, h.value)
	else:
		h.pivot.rotation.y = h.value


func nearest(point):
	var best = null
	var far = REACH
	for h in handles:
		var d = h.grip.global_position.distance_to(point)
		if d < far:
			far = d
			best = h
	return best


func _angle(h, point):
	var rel = h.pivot.get_parent().to_local(point) - h.pivot.position
	return atan2(rel.x, rel.z)


func grab(point):
	var h = nearest(point)
	if h == null:
		return false
	active = h
	h.start_value = h.value
	h.start_y = point.y
	if h.kind == "swing":
		h.start_angle = _angle(h, point)
	return true


func drag(point):
	if active == null:
		return
	var h = active
	if h.kind == "lever":
		h.value = clamp(h.start_value + (h.start_y - point.y) / 0.25, 0.0, 1.0)
	else:
		h.value = clamp(h.start_value + wrapf(_angle(h, point) - h.start_angle, -PI, PI), -1.9, 0.0)
	_pose(h)


func release():
	if active == null:
		return
	var h = active
	active = null
	if h.kind == "lever":
		# Snap to whichever end is closer and report a change once
		var on = h.value > 0.5
		var changed = on != h.on
		set_lever(h, on)
		if changed:
			Sfx.play(self, h.grip.global_position, "clank")
			h.change.call(on)


func touch(points):
	for b in buttons:
		var close = 99.0
		for p in points:
			close = min(close, b.node.global_position.distance_to(p))
		if b.armed and close < TOUCH:
			b.armed = false
			b.cap.position.y = -0.015
			Sfx.play(self, b.node.global_position, "click")
			b.press.call()
		elif not b.armed and close > TOUCH + 0.05:
			b.armed = true
			b.cap.position.y = 0.0


func throw(item, model, pos, velocity):
	add_child(model)
	model.global_position = pos
	flying.append({"item": item, "node": model, "vel": velocity, "age": 0.0})


func step(delta):
	var space = get_world_3d().direct_space_state
	for f in flying.duplicate():
		f.age += delta
		f.vel.y -= 9.8 * delta
		var from = f.node.global_position
		var to = from + f.vel * delta
		var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		if hit or f.age > 3.0 or to.y < 0.05:
			flying.erase(f)
			f.node.queue_free()
			var end = hit.position + hit.normal * 0.1 if hit else to
			Sfx.play(self, end, "click", -6.0)
			land.call(f.item, end)
		else:
			f.node.global_position = to
			f.node.rotation.x += delta * 6.0
