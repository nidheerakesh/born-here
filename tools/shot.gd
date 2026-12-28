extends SceneTree
## Opens a scene, waits, saves what it shows and prints the frame rate.
## Extra key=value arguments are handed to the scene's shot(options) if it has one.


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	_take(a[0], a[1], int(a[2]), a.slice(3))


func _take(scene: String, out: String, wait: int, extra: PackedStringArray) -> void:
	await process_frame
	var path: String = scene if scene.begins_with("res://") else "res://" + scene
	var node: Node = (load(path) as PackedScene).instantiate()
	root.add_child(node)
	var options: Dictionary = {}
	for e: String in extra:
		options[e.get_slice("=", 0)] = e.get_slice("=", 1)
	if node.has_method("shot"):
		await node.call("shot", options)
	for n: int in wait:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("fps %d, draw calls %d, triangles %d" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()
