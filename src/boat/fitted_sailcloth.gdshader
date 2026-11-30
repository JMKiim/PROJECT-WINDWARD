shader_type spatial;
render_mode cull_disabled;
#include "res://src/boat/sail_print.gdshaderinc"

// All coordinates are local to the existing sail; no time, wind or
// extra displacement is introduced by the finish.
uniform vec3 cunningham_eye_m;
uniform vec3 clew_eye_m;
uniform float cunningham_opening_m = 0.010;
uniform float clew_opening_m = 0.0045;
varying vec3 cloth_point;

void vertex() {
	cloth_point = VERTEX;
}

void fragment() {
	float u = UV.x;
	float h = 1.0 - UV.y;
	float w = clamp((u - 0.17) / 0.45, 0.0, 1.0);
	float arch = sin(w * PI);
	// The separate transparent film occupies this sewn opening. Do not
	// leave opaque sailcloth behind either face of it.
	if (u > 0.17 && u < 0.62
			&& h > 0.018 + arch * 0.006
			&& h < 0.095 + arch * 0.050 - w * 0.008) {
		discard;
	}
	if (distance(cloth_point, cunningham_eye_m) < cunningham_opening_m
			|| distance(cloth_point, clew_eye_m) < clew_opening_m) {
		discard;
	}
	// Broad overlapping corner plies remain readable at a distance.
	// No screen-space grain or high-frequency weave at the horizon.
	float tack = u / 0.155 + h / 0.102;
	float clew = (1.0 - u) / 0.178 + h / 0.095;
	float corner = min(tack, clew);
	float outer = 1.0 - smoothstep(0.98, 1.0, corner);
	float inner = 1.0 - smoothstep(0.67, 0.69, corner);
	ALBEDO = mix(vec3(0.79, 0.805, 0.77), vec3(0.75, 0.765, 0.735), 0.52 * outer + 0.48 * inner);
	ROUGHNESS = mix(0.84, 0.93, outer);
	BACKLIGHT = vec3(0.47, 0.48, 0.45) * (1.0 - 0.14 * outer - 0.08 * inner);
	ALBEDO = ilca_print(ALBEDO, UV, FRONT_FACING);
}
