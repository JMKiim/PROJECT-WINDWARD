shader_type spatial;
render_mode cull_disabled;

uniform bool well = false;
uniform sampler2D half_widths : filter_linear, repeat_disable;
uniform vec4 shell : source_color = vec4(0.89, 0.89, 0.86, 1.0);
uniform vec4 tread : source_color = vec4(0.78, 0.79, 0.77, 1.0);
varying vec3 point;
varying vec3 hull_x;
varying vec3 hull_z;

void vertex() {
	point = VERTEX;
	hull_x = MODELVIEW_NORMAL_MATRIX[0];
	hull_z = MODELVIEW_NORMAL_MATRIX[2];
}

void fragment() {
	// Width lookup uses the same loft as the mesh. No UV seams over the crown.
	float z = point.z;
	float x = abs(point.x);
	vec2 widths = texture(half_widths,vec2(clamp((z+2.115)/4.23,0.0,1.0)*(255.0/256.0)+0.5/256.0,0.5)).rg;
	vec2 well_edge = vec2(x-widths.y,max(-0.390-z,z-1.415));
	float opening = length(max(well_edge,vec2(0.0))) + min(max(well_edge.x,well_edge.y),0.0);
	float inset = min(min(widths.x-x-0.031,2.115-z-0.035),opening-0.024);
	// Leave a smooth seat around the mast step and under the bow eye.
	inset = min(inset,length(point.xz-vec2(0.0,-0.810))-0.062);
	inset = min(inset,length((point.xz-vec2(0.0,-1.782))*vec2(1.0,0.68))-0.025);
	if (well) {
		// Only the flat sole gets tread. The board landing, fillets and walls stay gloss.
		inset = min(min(z-0.316,1.306-z),widths.y-0.127-x);
	}
	float aa = max(fwidth(inset),0.0006);
	float grip = smoothstep(-aa,aa,inset);
	vec2 mm = point.xz*1000.0;
	vec2 phase = vec2(mm.x+0.41*mm.y,mm.x-0.41*mm.y)*1.45;
	vec2 fade = vec2(1.0)-smoothstep(vec2(0.9),vec2(3.1),fwidth(phase));
	vec2 ribs = sin(phase)*fade;
	float tooth = dot(cos(phase)*fade,vec2(0.5));
	ALBEDO = mix(shell.rgb,tread.rgb*(1.0+0.054*tooth),grip);
	ROUGHNESS = mix(0.26,0.63+0.048*tooth,grip);
	SPECULAR = 0.45;
	NORMAL = normalize(NORMAL+grip*(hull_x*(ribs.x+ribs.y)*0.083+hull_z*(ribs.x-ribs.y)*0.044));
}
