extends RefCounted

## A hollow folded pocket, not a solid cone. The aft fold is drawn away
## from the spar and pinched onto the sail; its axis stays on the rig datum.
const SEGMENTS := 28
const EASE := 0.0035

static func build(span: float, lower_r: float, upper_r: float, joint_y: float) -> ArrayMesh:
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var joint := clampf(joint_y, 0.12, span - 0.12)
	var heights := [-0.008, 0.018, joint + 0.012, joint + 0.080, span - 0.027, span - 0.004]
	var radii := [lower_r, lower_r, lower_r, upper_r, upper_r, upper_r]
	for row in range(heights.size() - 1):
		for i in SEGMENTS:
			var a := TAU * float(i) / SEGMENTS
			var b := TAU * float(i + 1) / SEGMENTS
			var p := _section(a, heights[row], radii[row] + EASE)
			var q := _section(b, heights[row], radii[row] + EASE)
			var r := _section(b, heights[row + 1], radii[row + 1] + EASE)
			var s := _section(a, heights[row + 1], radii[row + 1] + EASE)
			var tone := Color(0.81, 0.80, 0.73) if row == 0 or row == heights.size() - 2 else Color(0.95, 0.94, 0.89)
			if i == (SEGMENTS >> 2) - 1 or i == (SEGMENTS >> 2):
				tone = tone.darkened(0.115)
			for point: Vector3 in [p,q,r,p,r,s]:
				cloth.set_color(tone)
				cloth.add_vertex(point)
	# The web bears across the masthead; do not seal the bottom of the
	# pocket or model the head as a rigid impermeable disk. Height is
	# read from the actual upper spar, independently of the pressure mesh.
	var edge := upper_r + EASE
	var crown := PackedVector2Array([
		Vector2(-edge, span - .012), Vector2(-edge, span - .003),
		Vector2(-upper_r * .77, span + .0008), Vector2(upper_r * .77, span + .0008),
		Vector2(edge, span - .003), Vector2(edge, span - .012)])
	for i in range(crown.size() - 1):
		var a := crown[i]
		var b := crown[i+1]
		for point: Vector3 in [Vector3(a.x,a.y,-.010),Vector3(b.x,b.y,-.010),
				Vector3(b.x,b.y,.010),Vector3(a.x,a.y,-.010),
				Vector3(b.x,b.y,.010),Vector3(a.x,a.y,.010)]:
			cloth.set_color(Color(.72,.71,.65))
			cloth.add_vertex(point)
	cloth.generate_normals()
	cloth.index()
	return cloth.commit()

static func _section(angle: float, height: float, radius: float) -> Vector3:
	var aft := maxf(sin(angle), 0.0)
	# The fore half embraces the tube. Two cloth plies converge aft
	# into the sewn join; the spar must never pierce their envelope.
	return Vector3(cos(angle) * radius, height, sin(angle) * radius + 0.024 * pow(aft, 6.0))
