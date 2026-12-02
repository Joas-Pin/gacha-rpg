extends Node2D
## Native bone hierarchy, skinned polygons and rigid attachments.
var spec: Dictionary = {}
var bones: Dictionary = {}
var layers: Dictionary = {}
var armed: bool = false
var combat: Dictionary = {}
@onready var player: AnimationPlayer = $AnimationPlayer
@onready var skeleton: Skeleton2D = $Skeleton2D

func _ready() -> void:
	spec = JSON.parse_string(FileAccess.get_file_as_string("res://rig/rig_spec.json"))
	combat = JSON.parse_string(FileAccess.get_file_as_string("res://rig/combat_manifest.json"))
	for id in spec["bone_paths"]:
		bones[id] = get_node(NodePath(spec["bone_paths"][id]))
	for id in spec["layer_paths"]:
		layers[id] = get_node(NodePath(spec["layer_paths"][id]))
	reset_pose()
	set_armed(false)

func bone(id: String) -> Bone2D:
	return bones[id] as Bone2D

func reset_pose() -> void:
	player.stop()
	for id in bones:
		bone(id).apply_rest()
	reset_weapon_angle()
	for fx in combat.get("vfx", {}).values():
		var sprite := get_node(NodePath(fx["path"])) as Sprite2D
		sprite.modulate = Color(1, 1, 1, 0)
		sprite.scale = Vector2.ONE * float(fx["base_scale"]) * 0.65

func set_armed(value: bool) -> void:
	armed = value
	var mount := get_node(NodePath(spec["weapon_mount"])) as Node2D
	var glove := get_node(NodePath(spec["armed_path"])) as Sprite2D
	var open_hand := layers[spec["weapon"]["armed_hand"]["replaces"]] as CanvasItem
	mount.visible = value
	glove.visible = value
	open_hand.visible = not value

func apply_pose(angles: Dictionary) -> void:
	reset_pose()
	for id in angles:
		bone(id).rotation = deg_to_rad(float(angles[id]))

func play_clip(clip: String) -> void:
	reset_pose()
	player.play(StringName(clip))
	player.advance(0.0)

func point_in_rig(path: String) -> Vector2:
	var item := get_node(NodePath(path)) as Node2D
	return to_local(item.global_position)

func set_weapon_angle(degrees: float) -> void:
	var mount := get_node(NodePath(spec["weapon_mount"])) as Node2D
	mount.rotation_degrees = degrees

func reset_weapon_angle() -> void:
	set_weapon_angle(float(spec["weapon"]["rest_angle_deg"]))

func play_combat(id: String) -> bool:
	if not combat["clips"].has(id):
		return false
	reset_pose()
	set_armed(bool(combat["clips"][id]["armed"]))
	player.play(StringName("combat/" + id))
	player.advance(0.0)
	return true
