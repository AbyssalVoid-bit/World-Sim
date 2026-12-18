shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Shared lit material for buildings, landmarks, vegetation and props.
// COLOR.rgb = albedo, COLOR.a = glow (lit windows, embers, gold).
// UV2.x = wind weight (0 fixed .. 1 tip). INSTANCE_CUSTOM.x = colour variation,
// INSTANCE_CUSTOM.y = per-instance phase offset.

uniform float wind_strength = 0.0;
uniform float wind_speed = 1.0;
uniform float glow_strength = 1.15;
uniform float tint_variation = 0.0;
uniform float roughness = 0.86;
uniform float specular_amt = 0.2;

varying vec3 v_col;
varying float v_glow;

void vertex() {
	if (wind_strength > 0.0) {
		float w = UV2.x;
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float ph = wp.x * 0.09 + wp.z * 0.12 + TIME * 1.15 * wind_speed + INSTANCE_CUSTOM.y * 6.2831;
		float sway = (sin(ph) + 0.35 * sin(ph * 2.37 + 1.3)) * wind_strength * w;
		VERTEX.x += sway * 0.62;
		VERTEX.z += sway * 0.42;
		VERTEX.y -= abs(sway) * 0.05;
	}
	v_col = COLOR.rgb;
	v_glow = COLOR.a;
	if (tint_variation > 0.0) {
		float v = INSTANCE_CUSTOM.x;
		v_col *= mix(vec3(1.0), vec3(1.05 + 0.12 * v, 1.0 + 0.06 * v, 0.9 + 0.14 * v), tint_variation);
	}
}

void fragment() {
	ALBEDO = v_col;
	ROUGHNESS = roughness;
	SPECULAR = specular_amt;
	EMISSION = v_col * v_glow * glow_strength;
}
