extends Node2D
var lab
func _process(_delta: float) -> void:
	queue_redraw()
func _draw() -> void:
	if not is_instance_valid(lab) or not lab.show_bones:
		return
	var rig = lab.rig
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
