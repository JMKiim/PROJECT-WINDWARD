extends RefCounted
const DECK := preload("res://src/boat/moulded_deck.gdshader")

static func apply(hull: IlcaHull) -> void:
	# Instance overrides leave the baked contact/inspection mesh untouched.
	var widths := Image.create_empty(256,1,false,Image.FORMAT_RGF)
	for i in 256:
		var z := lerpf(-2.115,2.115,i/255.0)
		widths.set_pixel(i,0,Color(hull._station_at(z).width,hull._cockpit_half_width_at(z),0))
	var profile := ImageTexture.create_from_image(widths)
	for index in [1,2]:
		var finish := ShaderMaterial.new()
		finish.shader=DECK
		finish.set_shader_parameter("half_widths",profile)
		finish.set_shader_parameter("well",index==2)
		hull.set_surface_override_material(index,finish)
	var gel := StandardMaterial3D.new()
	gel.albedo_color=Color("e6e5dd"); gel.roughness=.23
	gel.clearcoat_enabled=true; gel.clearcoat=.48; gel.clearcoat_roughness=.22
	gel.cull_mode=BaseMaterial3D.CULL_DISABLED
	for index in [0,3]: hull.set_surface_override_material(index,gel)
