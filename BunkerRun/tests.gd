extends Node

# Automatic test-play, run with: godot --headless --path BunkerRun -- --smoke

const Items = preload("res://items.gd")

var main
var failures = []


func check(ok, what):
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures.append(what)


func wait(frames):
	for i in frames:
		await get_tree().physics_frame
	while main.busy:
		await get_tree().physics_frame


func seconds(t):
	await get_tree().create_timer(t).timeout
	await wait(2)


func blocked(from, to):
	return not main._ray(from, to).is_empty()


func run(game):
	main = game
	await wait(20)
	await bunker_tests()
	await raid_tests()
	if failures.is_empty():
		print("SMOKE OK")
	else:
		print("SMOKE FAILED: %d" % failures.size())
	get_tree().quit()


func bunker_tests():
	var b = main.bunker
	var i = main.interact
	var y = 0.9

	# Every room is reachable through its doorway
	check(not blocked(Vector3(0, y, 0), Vector3(0, y, 7)), "hall to firing range")
	check(not blocked(Vector3(0, y, -2), Vector3(8, y, -2)), "hall to quarters")
	check(not blocked(Vector3(4, y, 3), Vector3(7, y, 3)), "hall to generator room")

	# Blast door and lever, worked the same way a hand does it
	check(blocked(Vector3(-4, y, 0), Vector3(-6, y, 0)), "armory door starts shut")
	var lever = b.door_levers[0]
	var start = lever.grip.global_position
	check(i.grab(start), "lever can be grabbed")
	i.drag(start + Vector3(0, -0.3, 0))
	i.release()
	await seconds(1.5)
	check(b.door_open and not blocked(Vector3(-4, y, 0), Vector3(-6, y, 0)), "pulling lever opens armory")
	check(b.door_levers[1].on, "both door levers stay in step")

	# Lockers hide their contents until swung open
	main.camera.global_position = Vector3(5.55, 1.6, -3.4)
	var shelf = Vector3(5.55, 1.1, -4.55)
	check(main._closest_drop(shelf) == null, "shut locker protects its item")
	var locker = b.lockers[0]
	var grip = locker.grip.global_position
	i.grab(grip)
	var hinge = locker.pivot.global_position
	i.drag(hinge + (grip - hinge).rotated(Vector3.UP, -1.7))
	i.release()
	await wait(5)
	check(locker.value < -1.5, "locker door swings open")
	check(main._closest_drop(shelf) != null, "open locker gives its item")

	# Push buttons fire once per press
	var radio_button = i.buttons[0]
	i.touch([radio_button.node.global_position])
	i.touch([radio_button.node.global_position])
	check(b.radio.playing, "radio button turns radio on once")
	i.touch([Vector3.ZERO])
	i.touch([radio_button.node.global_position])
	check(not b.radio.playing, "second press turns radio off")

	# Range targets
	var t = b.targets[1]
	main._hit(t.body, 10)
	main._hit(t.body, 10)
	check(t.down and b.score == 1, "target drops and scores once")
	b._reset_targets()
	check(not t.down and b.score == 0, "reset stands targets up")

	# Breaker
	b._set_breaker(true)
	check(not b.lamps[0].visible and not main.power, "breaker cuts the lights")
	b._set_breaker(false)
	check(b.lamps[0].visible and main.power, "breaker restores the lights")

	# Throwing lands the item away from the hand
	var before = main.drops.size()
	i.throw(Items.make("water"), Node3D.new(), Vector3(0, 1.5, 0), Vector3(0, 1.0, -3.0))
	await seconds(1.5)
	check(main.drops.size() == before + 1 and main.drops[-1].node.global_position.z < -1.0, "thrown item lands further away")

	# Armory stock sits on its racks, not on the floor
	var racked = main.drops.filter(func(d): return Items.DATA[d.item.id].type == "gun" and d.node.global_position.y > 0.8)
	check(racked.size() == 7, "seven guns on the rack (%d)" % racked.size())


func raid_tests():
	for map in ["mill", "dark"]:
		main._go(map)
		await wait(120)
		check(main.bunker == null and main.bots.size() > 0, map + " loads with enemies")
		for id in Items.DATA:
			main._drop(Items.make(id), Vector3(1, 1, -2))
			main._hold(Items.make(id))
			main._empty_hand()
		main._toggle_panel("secure")
		for id in ["nvg", "medkit", "ranger", "vest_heavy", "bag_raid", "key_red"]:
			main._store(Items.make(id))
		main._draw_panel()
		await wait(20)
		main._toggle_panel("bag")
		await wait(5)
		main._close_panel()
		main._equip("nvg", Items.make("nvg"))
		main._flip_nvg()
		await wait(40)
		main._flip_nvg()
		for id in ["p9", "wasp", "ranger", "hammer", "breacher", "longshot", "lmg"]:
			main.profile.guns[0] = Items.make(id)
			main._refresh_gun()
			main.cooldown = 0.0
			main._fire()
			await wait(3)
		if not main.bots.is_empty():
			main._kill(main.bots[0])
		main._damage(10.0)
		await wait(10)
		main._extract()
		await wait(30)
		check(main.place == "base" and main.bunker != null, "extract returns home from " + map)
	main._die()
	await wait(30)
	check(main.bunker != null and main.bunker.targets.size() == 6, "bunker rebuilds after death")
