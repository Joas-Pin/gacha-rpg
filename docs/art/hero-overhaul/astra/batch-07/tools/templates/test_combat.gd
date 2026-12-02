extends SceneTree
const SCENE = preload("res://rig/astra_rig.tscn")
const EPS := 0.015
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
func _vec(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))
func _run() -> void:
	var rig = SCENE.instantiate()
	root.add_child(rig)
	await process_frame
	var manifest: Dictionary = rig.combat
	_check(manifest["clips"].size() == 11, "clip count")
	var mount := rig.get_node(NodePath(rig.spec["weapon_mount"])) as Node2D
	for id in manifest["clips"]:
		var c: Dictionary = manifest["clips"][id]
		var path := "combat/" + str(id)
		_check(rig.player.has_animation(path), path)
		var anim: Animation = rig.player.get_animation(path)
		_check(absf(anim.length - float(c["duration"])) < 0.0001, path + " duration")
		_check(anim.loop_mode == (Animation.LOOP_LINEAR if c["loop"] else Animation.LOOP_NONE), path + " loop")
		_check(anim.get_track_count() == int(manifest["tracks_per_clip"]), path + " tracks")
		_check(rig.play_combat(str(id)), path + " play")
		_check(rig.armed == bool(c["armed"]) and mount.visible == bool(c["armed"]), path + " armed")
		for frame in c["frames"]:
			rig.player.seek(float(frame["t"]), true, true)
			for b in rig.spec["bones"]:
				var bid: String = str(b["id"])
				var expected := float(frame["angles_deg"].get(bid, 0.0))
				_check(absf(rig.bone(bid).rotation_degrees - expected) < EPS, path + " bone " + bid)
			var expected_root := _vec(manifest["root_rest_px"]) + _vec(frame["root_offset_px"])
			_check(rig.bone("root").position.distance_to(expected_root) < EPS, path + " root")
			_check(absf(mount.rotation_degrees - float(frame["weapon_deg"])) < EPS, path + " sword angle")
			_check(rig.point_in_rig(rig.spec["grip_path"]).distance_to(rig.point_in_rig(rig.spec["hand_grip_path"])) < EPS, path + " grip")
		for effect in c["fx"]:
			var sprite := rig.get_node(NodePath(manifest["vfx"][effect["id"]]["path"])) as Sprite2D
			rig.player.seek(float(effect["peak"]), true, true)
			_check(absf(sprite.modulate.a - 1.0) < EPS, path + " effect peak")
			rig.player.seek(float(effect["end"]), true, true)
			_check(sprite.modulate.a < EPS, path + " effect end")
		rig.player.seek(float(c["duration"]), true, true)
		for fx in manifest["vfx"].values():
			_check((rig.get_node(NodePath(fx["path"])) as Sprite2D).modulate.a < EPS, path + " effect cleared")
	# Re-entry after defeat must restore all rest transforms and clear effects.
	rig.play_combat("defeat")
	rig.player.seek(1.5, true, true)
	rig.play_combat("presentation_idle")
	_check(not rig.armed and rig.bone("root").position.distance_to(_vec(manifest["root_rest_px"])) < EPS, "defeat to presentation reset")
	_check(absf(rig.bone("root").rotation_degrees) < EPS and absf(mount.rotation_degrees + 115.0) < EPS, "rotation reset")
	_check(not rig.play_combat("invalid_id"), "reject unknown clip")
	rig.reset_pose()
	rig.queue_free()
	await process_frame
	print("ASTRA BATCH 07 GODOT: ", checks, " checks, ", failures, " failures")
	quit(0 if failures == 0 else 1)
