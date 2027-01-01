extends "res://tests/game/live.gd"
## Nobody gets through a wall by pushing against it, neither the body on the screen nor the person in the simulation.

## A wall is there when a line this long through the spot, in and out, meets one.
const LOOK_M: float = 0.9
## The simulation may stop this much further from a wall than the body, so the two can stand either side of a border.
const NEAR_M: float = 0.25


func _all() -> void:
	await boot()
	World.ask(&"sleep", {"wake": true})
	main.call("put_player", Vector3(-14, 0, 1))
	say(World.me().pos.distance_to(Vector3(-14, 0, 1)) < 0.1, "pictures are taken where they are asked for: %s" % World.me().pos)
	for id: String in ["home", "house_1", "clinic", "tea_stall"]:
		await _push(id)
	await _stays_at_the_wall()
	finish()


## The person in the simulation stops a little further from a wall. The body is not drawn back for that.
func _stays_at_the_wall() -> void:
	for row: Array in [[0.2, true], [0.45, false]]:
		put(sim.map.standing(Vector3(-36, 0, -13.5)))
		await frames(5)
		var at: Vector3 = player.global_position
		World.me().pos += Vector3(float(row[0]), 0, 0)
		await frames(90)
		var went: float = player.global_position.distance_to(at)
		say((went < 0.01) == row[1], "with the person %.2f m away the body goes %.2f m" % [row[0], went])


func _push(id: String) -> void:
	var c: Vector3 = sim.map.centre(id)
	var size: Array = Data.dict("places").places[id].size
	var through: Array[String] = []
	var tries: int = 0
	for turn: int in 10:
		var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, turn * TAU / 10.0 + 0.13)
		for from_in: bool in [true, false]:
			put(sim.map.standing(c if from_in else c + way * (float(size[0]) * 0.75 + 1.5)))
			await frames(2)
			var to: Vector3 = way if from_in else c - World.me().pos
			player.camera.yaw = atan2(to.x, to.z) + PI
			Input.action_press("forward")
			Input.action_press("run")
			tries += 1
			var was: String = World.me().place
			for n: int in 150:
				await get_tree().physics_frame
				var now: String = World.me().place
				if now != was and _walled(World.me().pos, id):
					through.append("%s to %s at %s, body %s, path %s" % [was, now, World.me().pos, player.global_position, World.me().path])
				was = now
			Input.action_release("forward")
			Input.action_release("run")
			await frames(40)
			var apart: float = Vector2(World.me().pos.x - player.global_position.x, World.me().pos.z - player.global_position.z).length()
			if World.me().place != sim.map.place_at(player.global_position) and apart > NEAR_M:
				through.append("body and person %.2f m apart at %s" % [apart, player.global_position])
	say(through.is_empty(), "%s: nobody came through a wall in %d pushes; %d did: %s" % [id, tries, through.size(), through.slice(0, 5)])


func _walled(at: Vector3, id: String) -> bool:
	var off: Vector3 = at - sim.map.centre(id)
	var size: Array = Data.dict("places").places[id].size
	var way: Vector3 = Vector3.RIGHT if absf(off.x) / float(size[0]) > absf(off.z) / float(size[2]) else Vector3.BACK
	var up: Vector3 = at + Vector3.UP * 0.9
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(up - way * LOOK_M, up + way * LOOK_M, player.collision_mask, [player.get_rid()])
	return not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
