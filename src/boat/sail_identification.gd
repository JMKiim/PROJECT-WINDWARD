extends RefCounted

## The class mark is printed by the cloth material. These small raised parts
## use the same two face anchors and circular badge mesh as the original rig.
static func install(parent: Node3D) -> void:
	for part_name: StringName in [&"AuthorizedSailButton", &"AuthorizedSailButtonStarboard"]:
		var badge := MeshInstance3D.new()
		badge.name=part_name
		badge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(badge)
