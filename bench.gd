extends Node
## Dev only: compares the drawing cost of each feature on this machine.
var world
func _ready():
	await get_tree().process_frame
	var p = world.player; p.set_physics_process(false); world.hud.pause(false); p.global_position = Vector3(3, world.hgt(3, 20) + .2, 20); p.rotation.y = deg_to_rad(20)
	await t("everything")
	if world.get("env"):
		var e: Environment = world.env
		e.volumetric_fog_enabled = false; await t("- volumetric fog"); e.ssao_enabled = false; await t("- ssao"); e.glow_enabled = false; await t("- glow")
	world.sun.shadow_enabled = false; await t("- shadows")
	for g in world.grass: g.visible = false
	await t("- grass")
	for n in world.get_children(): if n is MultiMeshInstance3D: n.visible = false
	await t("- trees and rocks"); get_tree().quit()
func t(n):
	for i in 2: await RenderingServer.frame_post_draw
	var a := Time.get_ticks_msec(); for i in 3: await RenderingServer.frame_post_draw
	print("%-22s %6.0f ms  %d k tris" % [n, (Time.get_ticks_msec() - a) / 3.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
