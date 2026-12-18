shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
// Lake and sea surface: gentle vertex swell, layered moving noise, sun glints.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.035, 0.17, 0.25);
uniform vec3 shallow_color : source_color = vec3(0.16, 0.46, 0.5);
uniform vec3 sun_dir = vec3(0.45, 0.72, 0.38);
uniform float wave_height = 0.3;
uniform float alpha = 0.86;
uniform float sparkle = 0.55;
uniform float time_scale = 1.0;

varying vec3 v_wpos;
varying float v_wave;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float tt = TIME * time_scale;
	float w = sin(wp.x * 0.045 + tt * 0.85) * 0.45 + sin(wp.z * 0.058 - tt * 1.1) * 0.35 + sin((wp.x + wp.z) * 0.105 + tt * 1.6) * 0.2;
	VERTEX.y += w * wave_height;
	v_wave = w;
	v_wpos = wp;
}

void fragment() {
	vec2 uv = v_wpos.xz / 46.0;
	float tt = TIME * time_scale;
	float n1 = texture(noise_tex, uv + vec2(tt * 0.016, tt * 0.010)).r;
	float n2 = texture(noise_tex, uv * 2.3 + vec2(-tt * 0.022, tt * 0.016)).g;
	float n3 = texture(noise_tex, uv * 5.2 + vec2(tt * 0.03, -tt * 0.025)).b;
	float wave = (n1 * 0.5 + n2 * 0.35 + n3 * 0.15);
	vec3 col = mix(deep_color, shallow_color, clamp(0.28 + wave * 0.6 + v_wave * 0.14, 0.0, 1.0));
	vec3 vdir = normalize(CAMERA_POSITION_WORLD - v_wpos);
	float fres = pow(1.0 - clamp(vdir.y, 0.0, 1.0), 3.0);
	col = mix(col, vec3(0.56, 0.68, 0.76), fres * 0.42);
	// Fake sun glints from two tilted micro-normals.
	vec3 nrm = normalize(vec3((n1 - 0.5) * 0.5, 1.0, (n2 - 0.5) * 0.5));
	vec3 ldir = normalize(sun_dir);
	vec3 h = normalize(ldir + vdir);
	float glint = pow(max(dot(nrm, h), 0.0), 64.0);
	float glint2 = pow(max(dot(nrm, h), 0.0), 12.0) * 0.12;
	col += vec3(1.0, 0.93, 0.78) * (glint * sparkle + glint2) * (0.5 + wave);
	ALBEDO = col;
	ROUGHNESS = 0.16;
	SPECULAR = 0.6;
	ALPHA = alpha;
}
