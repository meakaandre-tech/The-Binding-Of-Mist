extends Node
## Flies to a few spots, measures the real frame rate and saves pictures. Run the game with: -- tour
var world
func _ready():
	var dir := OS.get_executable_path().get_base_dir() + "/report"
	if DirAccess.make_dir_recursive_absolute(dir) != OK: dir = OS.get_user_data_dir() + "/report"; DirAccess.make_dir_recursive_absolute(dir) # installed copies cannot write next to themselves
	print("Saving to ", dir)
	await get_tree().process_frame
	var p = world.player; p.set_physics_process(false); world.hud.pause(false); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); world.hud.help.visible = false
	var out := "%s\n%s\n" % [RenderingServer.get_video_adapter_name(), get_viewport().get_visible_rect().size]
	var V := [["start", Vector3(2, 0, 27), 25.0, 2.0, 0], ["pines", Vector3(-1, 0, -10), 12.0, 6.0, 0], ["pines_sunset", Vector3(-1, 0, -10), 12.0, 6.0, 1], ["night", Vector3(-1, 0, -10), 12.0, 6.0, 2], ["autumn", Vector3(-2, 0, 56), 215.0, 5.0, 0], ["desert", Vector3(60, 0, 30), -150.0, 4.0, 0], ["dune", Vector3(50, 0, -9), 60.0, -8.0, 0], ["town", Vector3(-22, 0, 34), 140.0, 4.0, 0]]
	for v in V:
		p.global_position = Vector3(v[1].x, world.hgt(v[1].x, v[1].z) + .1, v[1].z); p.rotation.y = deg_to_rad(v[2]); p.head.position.y = 1.62; p.head.rotation.x = deg_to_rad(v[3]); world.set_time(v[4])
		for i in 30: await get_tree().process_frame
		var a := Time.get_ticks_usec(); var n := 0; var worst := 0
		while Time.get_ticks_usec() - a < 2500000: var b := Time.get_ticks_usec(); await get_tree().process_frame; worst = maxi(worst, Time.get_ticks_usec() - b); n += 1
		out += "%-16s %5.0f fps   worst frame %.0f ms   %d k tris\n" % [v[0], n / ((Time.get_ticks_usec() - a) / 1e6), worst / 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000]
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(dir + "/" + v[0] + ".jpg", .9)
	var f := FileAccess.open(dir + "/fps.txt", FileAccess.WRITE); f.store_string(out); f.close(); get_tree().quit()
