extends "res://src/boat/ilca_foil.gd"
## The lifted part is one local assembly. The trunk, brake and bow eye stay on the hull.
const CUT := preload("res://src/boat/ilca_mesh_cut.gd")
const TUBE := preload("res://src/boat/rope_tube_view.gd")
const CURVE := preload("res://src/boat/rope_path_curve.gd")
const STOP := preload("res://src/boat/mainsheet_stopper.gd")
const BORE_FRAME := Transform3D(Basis(Vector3.UP,Vector3.LEFT,Vector3.BACK),Vector3.ZERO)
const LIFT_HOLES := [Vector2(.082,-.078),Vector2(.082,.080)]
const TIE_HOLE := Vector2(.078,-.145)
const HAND_RADIUS := .003
var seam := PackedVector3Array()
var handle_path := PackedVector3Array()
var tether_path := PackedVector3Array()

func _ready() -> void:
	super._ready()
	seam=_airfoil_ring(0)
	_build_head()
	_build_handle()

func _add_cap(surface: SurfaceTool,ring: PackedVector3Array,upper: bool) -> void:
	if upper: return
	var centre := Vector3.ZERO
	for p in ring: centre+=p
	centre/=ring.size()
	for i in ring.size():
		_add_triangle_with_normal(surface,centre,ring[(i+1)%ring.size()],ring[i],Vector3.DOWN)

func _add_quad(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	# The older submerged mesh wound the foil sides inward. Keep its sampled
	# section and force panels, but expose and light the outside of the skin.
	super._add_quad(surface,d,c,b,a)

func _top(u: float) -> float:
	return .103-.023*(1-smoothstep(0,.082,u))-.020*smoothstep(.90,1,u)

func _face_x(z: float) -> float:
	# Interpolate the actual sampled foil, including its rounded leading edge.
	var segment := clampf((z/root_chord+.5)*PROFILE_SEGMENTS,0,PROFILE_SEGMENTS-.00001)
	var i := floori(segment)
	return lerpf(seam[i].x,seam[i+1].x,segment-i)

func _build_head() -> void:
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PROFILE_SEGMENTS:
		for sign_x: float in [1.0,-1.0]:
			var a := Vector3(sign_x*seam[i].x,0,seam[i].z)
			var b := Vector3(sign_x*seam[i+1].x,0,seam[i+1].z)
			var last_a := a; var last_b := b
			for shoulder: Vector2 in [Vector2(1,-.002),Vector2(.90,-.0006),Vector2(.66,0),Vector2(0,.001)]:
				var next_a := Vector3(a.x*shoulder.x,_top(float(i)/PROFILE_SEGMENTS)+shoulder.y,a.z)
				var next_b := Vector3(b.x*shoulder.x,_top(float(i+1)/PROFILE_SEGMENTS)+shoulder.y,b.z)
				# Match the clockwise outward winding of the underwater foil.
				if sign_x>0: super._add_quad(skin,last_a,last_b,next_b,next_a)
				else: super._add_quad(skin,last_b,last_a,next_a,next_b)
				last_a=next_a; last_b=next_b
	skin.index(); skin.generate_normals()
	var raw := skin.commit()
	var holes := [CUT.circle(LIFT_HOLES[0],.0055,20),CUT.circle(LIFT_HOLES[1],.0055,20),CUT.circle(TIE_HOLE,.005,20)]
	var head := MeshInstance3D.new()
	head.name="Head"; head.position.y=span*.5
	head.mesh=CUT.apply(raw,{0:holes},BORE_FRAME)
	head.material_override=mesh.surface_get_material(0); add_child(head)
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: PackedVector2Array in holes:
		for i in ring.size():
			var a := ring[i]; var b := ring[(i+1)%ring.size()]
			var right := Vector3(_face_x(a.y),a.x,a.y); var left := Vector3(-right.x,a.x,a.y)
			var end_r := Vector3(_face_x(b.y),b.x,b.y); var end_l := Vector3(-end_r.x,b.x,b.y)
			super._add_quad(wall,left,right,end_r,end_l)
	wall.generate_normals()
	var liner := MeshInstance3D.new()
	liner.name="Bores"; liner.mesh=wall.commit()
	liner.material_override=_make_material(Color("aeb4ae"),.47); liner.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
	head.add_child(liner)
	# A thin stock identification patch follows the curved face. No copied mark.
	var tag := SurfaceTool.new()
	tag.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stops := [.046,.048,.066,.069]
	for row in 3:
		tag.set_color([Color("869398"),Color("d9ddda"),Color("60818c")][row])
		for col in 6:
			var z0 := lerpf(.015,.057,col/6.0); var z1 := lerpf(.015,.057,(col+1)/6.0)
			var a := Vector3(_face_x(z0)+.00022,stops[row],z0)
			var b := Vector3(_face_x(z1)+.00022,stops[row],z1)
			super._add_quad(tag,a,b,Vector3(b.x,stops[row+1],z1),Vector3(a.x,stops[row+1],z0))
	tag.generate_normals()
	var patch := MeshInstance3D.new(); patch.name="IdentificationPatch"; patch.mesh=tag.commit()
	var print_stock := _make_material(Color.WHITE,.48); print_stock.vertex_color_use_as_albedo=true
	patch.material_override=print_stock; head.add_child(patch)

func _rope(parent: Node3D,label: String,path: PackedVector3Array,radius: float,color: Color) -> void:
	var rope := TUBE.new()
	rope.name=label; rope.radius=radius; rope.color=color
	parent.add_child(rope); rope.show_path(path)

func _build_handle() -> void:
	var a := Vector3(0,span*.5+LIFT_HOLES[0].x,LIFT_HOLES[0].y)
	var b := Vector3(0,span*.5+LIFT_HOLES[1].x,LIFT_HOLES[1].y)
	var left_a := a-Vector3.RIGHT*(_face_x(a.z)+.003)
	var left_b := b-Vector3.RIGHT*(_face_x(b.z)+.003)
	var knot := STOP.points(.014,.019)
	for i in knot.size(): knot[i]*=HAND_RADIUS/STOP.RADIUS
	var tail_a := left_a+Vector3(-.008,-.004,0)
	var tail_b := left_b+Vector3(-.008,-.004,0)
	handle_path=STOP.placed(knot,tail_a,Vector3.DOWN)
	handle_path.reverse()
	# One soft lifting loop through two bores; tails are retained on the far face.
	var arc := PackedVector3Array([tail_a,left_a-Vector3.RIGHT*.005,left_a,a+Vector3.RIGHT*(_face_x(a.z)+.005)])
	for i in 25:
		var t := i/24.0
		var rise := sin(t*PI)
		arc.append(Vector3(lerpf(_face_x(a.z),_face_x(b.z),t)+.013+.010*rise,a.y+.055*rise,lerpf(a.z,b.z,t)))
	arc.append_array(PackedVector3Array([b+Vector3.RIGHT*(_face_x(b.z)+.005),left_b,left_b-Vector3.RIGHT*.005,tail_b]))
	handle_path.append_array(CURVE.round_corners(arc,.003).slice(1))
	handle_path.append_array(STOP.placed(knot,tail_b,Vector3.DOWN).slice(1))
	_rope(self,"LiftLoop",handle_path,HAND_RADIUS,Color("405455"))

func fit(hull: IlcaHull,case_lip: Node3D,bow_eye: Vector3) -> void:
	# Seat the stop on the real sloping rim, without moving the blade's water datum.
	var stop_z := -.100
	var radius := .012
	var center_y := -INF
	for i in 25:
		var a := PI*i/24.0
		var z := stop_z+radius*cos(a)
		var p := Vector2(.039,z+position.z-case_lip.position.z)
		center_y=maxf(center_y,case_lip.position.y+case_lip._case_surface_height(p)+.002+radius*sin(a)-position.y)
	var rubber := _make_material(Color("353b3b"),.73)
	for side: float in [-1.0,1.0]:
		var stop := MeshInstance3D.new()
		stop.name="PortStop" if side<0 else "StarboardStop"
		var body := CylinderMesh.new()
		body.bottom_radius=radius*.79; body.top_radius=radius; body.height=.030
		body.radial_segments=24; body.rings=1
		stop.mesh=body; stop.material_override=rubber
		stop.rotation.z=-side*PI/2; stop.position=Vector3(side*.024,center_y,stop_z)
		add_child(stop)
	# Fixed down presentation: one retention elastic emerges from its own bore
	# and passes through the bow eye. The mast step stays clear of the loaded leg.
	var start := Vector3(0,span*.5+TIE_HOLE.x,TIE_HOLE.y)+position
	var end_z := bow_eye.z
	var controls := PackedVector3Array([start+Vector3.RIGHT*.021,start-Vector3.RIGHT*.020])
	for i in range(1,49):
		var t := i/48.0; var z := lerpf(start.z,end_z,t)
		var touch := inverse_lerp(start.z,end_z,IlcaHull.MAST_CENTER_Z)
		var x := lerpf(-.020,-.037,minf(t/touch,1)) if t<touch else lerpf(-.037,-.007,(t-touch)/(1-touch))
		controls.append(Vector3(x,maxf(hull.deck_y_at(x,z)+.0025,lerpf(start.y,bow_eye.y,t)-.038*4*t*(1-t)),z))
	controls.append_array(PackedVector3Array([Vector3(.007,hull.deck_y_at(0,end_z)+.008,end_z),
		Vector3(.009,hull.deck_y_at(0,end_z)+.016,end_z),Vector3(-.008,hull.deck_y_at(0,end_z)+.021,end_z+.008),
		Vector3(-.013,hull.deck_y_at(0,end_z)+.008,end_z+.022)]))
	tether_path=CURVE.round_corners(controls,.004)
	var knot := STOP.points(.012,.018)
	for i in knot.size(): knot[i]*=.0022/STOP.RADIUS
	var tail := STOP.placed(knot,tether_path[0],Vector3.DOWN)
	tail.reverse(); tail.append_array(tether_path.slice(1)); tether_path=tail
	_rope(hull.get_parent(),"BoardRetainer",tether_path,.0022,Color("2c6465"))
