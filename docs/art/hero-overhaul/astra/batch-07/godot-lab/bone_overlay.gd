extends Node2D
var lab
var meshes: Dictionary = {}
var binds: Dictionary = {}
func _ready() -> void:
	meshes = JSON.parse_string(FileAccess.get_file_as_string("res://rig/mesh_spec.json"))
	for record in lab.rig.spec["bones"]:
		var p: Array = record["global_px"]
		binds[record["id"]] = Vector2(float(p[0]), float(p[1]))
func _process(_delta: float) -> void:
	queue_redraw()
func _draw() -> void:
	if not is_instance_valid(lab):
		return
	var rig = lab.rig
	if lab.show_mesh:
		for m in meshes.values():
			var points := PackedVector2Array()
			for i in range(m["vertices"].size()):
				var p: Array = m["vertices"][i]
				var v := Vector2(float(p[0]), float(p[1]))
				var deformed := Vector2.ZERO
				for j in range(m["bone_ids"].size()):
					var id: String = str(m["bone_ids"][j])
					deformed += rig.bone(id).to_global(v - binds[id]) * float(m["weights"][i][j])
				points.append(to_local(deformed))
			for tri in m["triangles"]:
				draw_polyline(PackedVector2Array([points[int(tri[0])], points[int(tri[1])], points[int(tri[2])], points[int(tri[0])]]), Color(0.3, 0.9, 1.0, 0.26), 1.0)
	if not lab.show_bones:
		return
	for record in rig.spec["bones"]:
		var at: Vector2 = to_local(rig.bone(record["id"]).global_position)
		if record["parent"] != null:
			var parent_at: Vector2 = to_local(rig.bone(record["parent"]).global_position)
			draw_line(parent_at, at, Color("e7c97f"), 2.0, true)
		draw_circle(at, 4.0, Color("8bdbff"))
	var grip: Vector2 = to_local(rig.get_node(NodePath(rig.spec["grip_path"])).global_position)
	var tip: Vector2 = to_local(rig.get_node(NodePath(rig.spec["tip_path"])).global_position)
	if rig.armed:
		draw_line(grip, tip, Color("ffacda"), 2.0, true)
		draw_circle(grip, 6.0, Color("ffacda"), false, 2.0)
