extends SceneTree
func _initialize() -> void:
    call_deferred("_run")
func _run() -> void:
    var scene: Control = load("res://splash.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    var video: VideoStreamPlayer = scene.get("player")
    var video_wired: bool = video != null and video.stream != null and video.loop and video.visible
    scene.set("video_mode", false)
    scene.call("_apply_playback_mode")
    video_wired = video_wired and not video.visible and not video.is_playing()
    scene.set("paused", true)
    var ok: bool = video_wired and is_equal_approx(scene.call("phase_at", 0.0), scene.call("phase_at", 8.0))
    ok = ok and is_equal_approx(scene.call("phase_at", 2.0), 0.25)
    var scale_wide: Vector2 = scene.call("cover_scale", Vector2(2560,1080), Vector2(1672,941))
    var scale_tall: Vector2 = scene.call("cover_scale", Vector2(1080,1920), Vector2(1672,941))
    ok = ok and is_equal_approx(scale_wide.x,1.0) and scale_wide.y < 1.0
    ok = ok and is_equal_approx(scale_tall.y,1.0) and scale_tall.x < 1.0
    for t in [0.0, 1.5, 7.7, 8.0]:
        ok = ok and is_zero_approx(float(scene.call("gaze_at", t)))
    for t in [2.0, 2.6, 4.5, 6.9, 7.0, 15.0]:
        ok = ok and is_equal_approx(float(scene.call("gaze_at", t)), 1.0)
    ok = ok and is_equal_approx(float(scene.call("gaze_at", 1.75)), 0.5)
    ok = ok and is_equal_approx(float(scene.call("gaze_at", 7.35)), 0.5)
    for i in range(501):
        ok = ok and is_equal_approx(float(scene.call("gaze_at", 2.0 + i / 100.0)), 1.0)
    scene.set("elapsed", 4.5)
    scene.call("_refresh")
    var active_mat: ShaderMaterial = scene.get("material_fx")
    ok = ok and is_equal_approx(float(active_mat.get_shader_parameter("gaze_amount")), 1.0)
    ok = ok and is_equal_approx(float(active_mat.get_shader_parameter("sword_cycle")), 1.0)
    scene.set("elapsed", 12.5)
    scene.call("_refresh")
    ok = ok and is_zero_approx(float(active_mat.get_shader_parameter("sword_cycle")))
    ok = ok and is_equal_approx(float(active_mat.get_shader_parameter("gaze_amount")), 1.0)
    scene.set("gaze_enabled", false)
    scene.call("_refresh")
    ok = ok and is_zero_approx(float(active_mat.get_shader_parameter("gaze_amount")))
    scene.set("gaze_enabled", true)
    for uniform_name in ["static_plate", "hair_arc", "hair_lock", "cloth_fold", "cloth_tip", "hair_upper", "hair_crown_stream", "hair_left_trails", "hair_middle_stream", "hair_under_arm", "hair_right_wisps", "specular_fields"]:
        var tex: Texture2D = active_mat.get_shader_parameter(uniform_name)
        ok = ok and tex != null and tex.get_width() == 1672 and tex.get_height() == 941
    scene.set("wind_enabled", false)
    scene.set("shine_enabled", false)
    scene.call("_refresh")
    ok = ok and is_zero_approx(float(active_mat.get_shader_parameter("wind_strength")))
    ok = ok and is_zero_approx(float(active_mat.get_shader_parameter("shine_strength")))
    scene.set("wind_enabled", true)
    scene.set("shine_enabled", true)
    scene.call("_refresh")
    ok = ok and is_equal_approx(float(active_mat.get_shader_parameter("wind_strength")), 1.0)
    ok = ok and is_equal_approx(float(active_mat.get_shader_parameter("shine_strength")), 1.0)
    scene.set("reduced", true)
    scene.call("_apply_playback_mode")
    scene.call("_refresh")
    ok = ok and scene.get("still").visible
    var mat: ShaderMaterial = scene.get("material_fx")
    ok = ok and is_zero_approx(float(mat.get_shader_parameter("strength")))
    ok = ok and is_zero_approx(float(mat.get_shader_parameter("gaze_amount")))
    var overlay: Node2D = scene.get("sparks")
    ok = ok and not overlay.visible
    scene.queue_free()
    await process_frame
    print("PASS splash phase, gaze timeline, toggle, cover and reduced-motion" if ok else "FAIL splash contract")
    quit(0 if ok else 1)
