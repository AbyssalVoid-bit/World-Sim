shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Terrain surface: blended biome / layer vertex colours with multi-scale noise
// and slope-based rock so land never reads as flat coloured tiles.

uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform float detail_strength = 0.6;
uniform float snow_line = 0.0;

varying vec3 v_col;
varying vec3 v_wn;

void vertex() {
	v_col = COLOR.rgb;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = UV;
	float n1 = texture(detail_tex, uv * 0.31).r;
	float n2 = texture(detail_tex, uv * 1.45).g;
	float n3 = texture(detail_tex, uv * 5.1).b;
	float n4 = texture(detail_tex, uv * 11.3 + vec2(0.37, 0.61)).r;
	float lum = 0.88 + (n1 - 0.5) * 0.26 + (n2 - 0.5) * 0.24 + (n3 - 0.5) * detail_strength * 0.26 + (n4 - 0.5) * detail_strength * 0.14;
	vec3 col = v_col * lum;
	// Warm / cool patch variation.
	col = mix(col, col * vec3(1.08, 1.03, 0.88), clamp((n1 - 0.54) * 1.8, 0.0, 0.32));
	col = mix(col, col * vec3(0.9, 1.0, 1.06), clamp((0.46 - n2) * 1.6, 0.0, 0.22));
	// Rock and scree on steep slopes and high ground.
	float slope = 1.0 - clamp(v_wn.y, 0.0, 1.0);
	float rock = smoothstep(0.24, 0.52, slope + (n3 - 0.5) * 0.16);
	vec3 rock_col = mix(vec3(0.42, 0.40, 0.38), vec3(0.58, 0.55, 0.5), n2 * 0.7 + n4 * 0.3);
	col = mix(col, rock_col * (0.82 + n4 * 0.3), rock * 0.78);
	// Snow on cold, high, gentle ground when the climate is freezing.
	if (snow_line > 0.0) {
		float s = smoothstep(snow_line, snow_line + 1.2, v_wn.y * 0.0001 + (v_col.r - 0.5) * 4.0 + n1 * 0.6);
		col = mix(col, vec3(0.86, 0.89, 0.92) * (0.9 + n3 * 0.2), s * 0.55);
	}
	ALBEDO = col;
	ROUGHNESS = 0.93;
	SPECULAR = 0.08;
}
