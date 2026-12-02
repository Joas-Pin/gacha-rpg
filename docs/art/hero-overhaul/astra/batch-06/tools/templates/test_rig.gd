extends SceneTree
## Runs real Godot node/animation tests; no visual rendering claims in headless mode.
const SCENE = preload("res://rig/astra_rig.tscn")
const EPS: float = 0.01 # float32 runtime tolerance, in source pixels
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)

func _vec(value: Array) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))

func _run() -> void:
	var rig = SCENE.instantiate()
	root.add_child(rig)
	await process_frame
	var spec: Dictionary = rig.spec
	_check(rig.skeleton.get_bone_count() == 29, "Skeleton2D count")
	_check(rig.layers.size() == 41, "body layer count")
	var seen_z: Dictionary = {}
	var mesh_count: int = 0
	var mesh_spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rig/mesh_spec.json"))
	var multi_count: int = 0
	for record in spec["bones"]:
		var b: Bone2D = rig.bone(record["id"])
		_check(b.get_index_in_skeleton() >= 0, "registered bone " + str(record["id"]))
		_check(b.position.distance_to(_vec(record["parent_offset_px"])) < EPS, "local rest " + str(record["id"]))
		_check(b.rest.origin.distance_to(b.position) < EPS and absf(b.rest.determinant()-1.0)<0.0001, "rest transform " + str(record["id"]))
		var expected_parent: Node = rig.skeleton if record["parent"] == null else rig.bone(record["parent"])
		_check(b.get_parent() == expected_parent, "parent " + str(record["id"]))
	for record in spec["layers"]:
		var layer: Node2D = rig.layers[record["id"]]

		_check(layer.z_index == int(record["z_index"]) and not layer.z_as_relative and not seen_z.has(layer.z_index), "layer depth " + str(record["id"]))
		seen_z[layer.z_index] = true
		if layer is Polygon2D:
			var polygon := layer as Polygon2D
			mesh_count += 1
			var m: Dictionary = mesh_spec[record["id"]]
			var count: int = m["vertices"].size()
			_check(polygon.get_parent() == rig and polygon.position.is_zero_approx(), "mesh bind space " + str(record["id"]))
			_check(polygon.get_node_or_null(polygon.skeleton) == rig.skeleton, "native skeleton binding " + str(record["id"]))
			_check(polygon.polygon.size() == count and polygon.uv.size() == count, "vertex/UV count " + str(record["id"]))
			_check(polygon.polygons.size() == m["triangles"].size() and polygon.internal_vertex_count == int(m["internal_vertex_count"]), "topology " + str(record["id"]))
			_check(polygon.get_bone_count() == m["bone_ids"].size(), "influence count " + str(record["id"]))
			for j in range(polygon.get_bone_count()):
				_check(rig.skeleton.get_node_or_null(polygon.get_bone_path(j)) == rig.bone(m["bone_ids"][j]), "bone path " + str(record["id"]))
				_check(polygon.get_bone_weights(j).size() == count, "weight count " + str(record["id"]))
			for i in range(count):
				var total: float = 0.0
				var influences: int = 0
				for j in range(polygon.get_bone_count()):
					var weight: float = polygon.get_bone_weights(j)[i]
					total += weight
					if weight > 0.000001:
						influences += 1
					_check(absf(weight - float(m["weights"][i][j])) < 0.00001 and weight >= -0.000001, "weight value")
				_check(absf(total - 1.0) < 0.00001 and influences <= 4, "normalized weights")
				if influences > 1:
					multi_count += 1
				_check(polygon.polygon[i].distance_to(_vec(m["vertices"][i])) < EPS and polygon.uv[i].distance_to(_vec(m["uv"][i])) < EPS, "bind vertex/UV")
			_check(polygon.texture != null and Vector2(polygon.texture.get_size()).distance_to(_vec(record["size_px"])) < EPS, "mesh texture " + str(record["id"]))
		else:
			var sprite := layer as Sprite2D
			_check(layer.get_parent() == rig.bone(record["bone"]), "rigid layer parent " + str(record["id"]))
			_check(rig.to_local(layer.global_position).distance_to(_vec(record["origin_px"])) < EPS, "rigid origin " + str(record["id"]))
			_check(sprite != null and not sprite.centered and sprite.texture != null, "rigid sprite " + str(record["id"]))
	_check(mesh_count == 22 and multi_count > 0, "weighted mesh count and blended vertices")
	var mount := rig.get_node(NodePath(spec["weapon_mount"])) as Node2D
	var glove := rig.get_node(NodePath(spec["armed_path"])) as Sprite2D
	var open_hand: CanvasItem = rig.layers["hand_near"]
	_check(not mount.visible and not glove.visible and open_hand.visible, "unarmed visibility")
	rig.set_armed(true)
	_check(mount.visible and glove.visible and not open_hand.visible, "armed visibility")
	_check(absf(mount.rotation_degrees + 115.0) < EPS, "hotfix V2 rotation")
	for test_case in spec["cases"]:
		rig.apply_pose(test_case["angles_deg"])
		for id in test_case["bone_origins"]:
			var pos: Vector2 = rig.to_local(rig.bone(id).global_position)
			_check(pos.distance_to(_vec(test_case["bone_origins"][id])) < EPS, str(test_case["name"]) + " FK " + str(id))
		var grip: Vector2 = rig.point_in_rig(spec["grip_path"])
		var tip: Vector2 = rig.point_in_rig(spec["tip_path"])
		_check(grip.distance_to(_vec(test_case["grip"])) < EPS, "grip fixture " + str(test_case["name"]))
		_check(grip.distance_to(rig.point_in_rig(spec["hand_grip_path"])) < EPS, "grip wrist socket " + str(test_case["name"]))
		_check(tip.distance_to(_vec(test_case["blade_tip"])) < EPS, "tip fixture " + str(test_case["name"]))
		var direction := (tip-grip).normalized()
		_check(direction.x >= 0.5 and direction.y < 0, "guard direction " + str(test_case["name"]))
	# Weapon tilt changes independently without moving the grip or hand.
	var grip_before: Vector2 = rig.point_in_rig(spec["grip_path"])
	var tip_before: Vector2 = rig.point_in_rig(spec["tip_path"])
	rig.set_weapon_angle(-130.0)
	_check(grip_before.distance_to(rig.point_in_rig(spec["grip_path"])) < EPS, "independent angle grip")
	_check(tip_before.distance_to(rig.point_in_rig(spec["tip_path"])) > 10.0, "independent angle tip")
	rig.reset_weapon_angle()
	for clip in spec["animations"]:
		_check(rig.player.has_animation(clip), "animation " + str(clip))
		var anim: Animation = rig.player.get_animation(clip)
		_check(anim.get_track_count() == 29, "animation tracks " + str(clip))
	rig.play_clip("guard_lab")
	rig.player.seek(0.6, true)
	_check(absf(rig.bone("forearm_near").rotation_degrees + 15.0) < EPS, "guard seek applies native animation")
	rig.play_clip("attack_lab")
	rig.player.seek(0.42, true)
	_check(absf(rig.bone("upper_arm_near").rotation_degrees - 20.0) < EPS, "attack seek applies native animation")
	rig.play_clip("idle_lab")
	rig.player.seek(1.0, true)
	_check(absf(rig.bone("head").rotation_degrees - 2.0) < EPS, "idle seek applies native animation")
	_check(absf(rig.bone("hair_mid").rotation_degrees + 5.0) < EPS, "idle secondary hair")
	_check(absf(rig.bone("cloth_far_tip").rotation_degrees - 5.0) < EPS, "idle secondary cloth")
	rig.reset_pose()
	for record in spec["bones"]:
		_check(absf(rig.bone(record["id"]).rotation) < 0.0001, "reset " + str(record["id"]))
	rig.queue_free()
	await process_frame
	print("ASTRA BATCH 06 GODOT: ", checks, " checks, ", failures, " failures")
	print("OPEN: visual anatomy, GPU rendering and gameplay integration")
	quit(0 if failures == 0 else 1)
