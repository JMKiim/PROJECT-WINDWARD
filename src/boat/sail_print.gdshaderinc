// Printed on the fabric's existing triangles; no suspended decal plane.
uniform sampler2D sail_print_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool sail_print_enabled = false;

vec3 ilca_print(vec3 fabric, vec2 cloth_uv, bool front) {
	if (!sail_print_enabled) { return fabric; }
	// The UV chord narrows towards the head. Compensate for the taper to
	// preserve the aspect of the original 765 x 270 mm artwork.
	float height = 1.0 - cloth_uv.y;
	float chord = 2.70 * (1.0-height) + 0.035 * sin(3.14159265*height);
	float horizontal = (cloth_uv.x-0.49) * chord / 0.765;
	// One physical insignia on the starboard face. From the port side its
	// registration stays put: only muted, mirror-reading ink shows through.
	vec2 print_uv = vec2(0.5 - horizontal,
			0.5 + (cloth_uv.y-0.38) * (5.105/0.270));
	if (any(lessThan(print_uv,vec2(0.0))) || any(greaterThan(print_uv,vec2(1.0)))) {
		return fabric;
	}
	vec4 ink = texture(sail_print_texture,print_uv);
	return mix(fabric,ink.rgb,ink.a * (front ? 0.28 : 1.0));
}
