shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// One material for every human in the world. Geometry carries material slots
// (COLOR.r), baked shade (COLOR.g) and limb ids (UV2.x); colours come from a
// palette strip indexed per instance (INSTANCE_CUSTOM.z). Limbs swing around
// fixed pivots from per-instance phase / walk / work amounts, so a whole crowd
// animates in a single draw call per body silhouette.

uniform sampler2D palette_tex : filter_nearest, repeat_disable;
uniform float palette_pixels = 4096.0;
uniform float hip_y = 0.9;
uniform float shoulder_y = 1.39;
uniform float anim_strength = 1.0;

varying float v_slot;
varying float v_pal;
varying float v_shade;
varying float v_glow;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	float walk = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	float work = clamp(INSTANCE_CUSTOM.w, 0.0, 1.0);
	float limb = floor(UV2.x + 0.5);
	float extra = UV2.y;
	vec3 p = VERTEX;
	float sw = sin(phase) * anim_strength;
	if (limb > 0.5 && limb < 2.5) {
		// Legs: swing from the hip, opposite phase on each side.
		float side = (limb < 1.5) ? 1.0 : -1.0;
		float ang = sw * 0.62 * walk * side;
		ang += work * (0.32 * side);
		float py = hip_y;
		float cs = cos(ang);
		float sn = sin(ang);
		float dz = p.z;
		float dy = p.y - py;
		p.z = dy * sn + dz * cs;
		p.y = py + dy * cs - dz * sn;
	} else if (limb > 2.5 && limb < 4.5) {
		// Arms: opposite to the same-side leg; work raises the tool arm.
		float side = (limb < 3.5) ? 1.0 : -1.0;
		float ang = -sw * 0.48 * walk * side;
		float work_ang = (side < 0.0) ? (-1.05 + 0.32 * sin(phase * 2.0)) : (-0.55 + 0.18 * sin(phase * 2.0));
		ang += work * work_ang;
		float py = shoulder_y;
		float cs = cos(ang);
		float sn = sin(ang);
		float dz = p.z;
		float dy = p.y - py;
		p.z = dy * sn + dz * cs;
		p.y = py + dy * cs - dz * sn;
	} else if (limb > 4.5) {
		// Head: gentle look-around while standing, steady while walking.
		float look = sin(phase * 0.47 + 1.3) * (1.0 - walk) * 0.42 * anim_strength;
		float cs = cos(look);
		float sn = sin(look);
		float dx = p.x;
		float dz = p.z;
		float py = 1.5;
		float cx = dx * cs + dz * sn;
		float cz = -dx * sn + dz * cs;
		p.x = cx;
		p.z = cz - (1.0 - cs) * 0.0 + py * 0.0;
	}
	// Skirt, robe and cloak sway (UV2.y weight).
	p.x += sin(phase + extra * 1.7) * 0.045 * walk * extra * anim_strength;
	p.z += cos(phase * 0.9) * 0.028 * walk * extra * anim_strength;
	// Step bob and idle breathing.
	float bob = -abs(cos(phase)) * 0.035 * walk + sin(phase * 0.8) * 0.008 * (1.0 - walk) * anim_strength;
	p.y += bob;
	VERTEX = p;
	v_slot = floor(COLOR.r * 7.999);
	v_pal = floor(INSTANCE_CUSTOM.z + 0.5);
	v_shade = COLOR.g;
	v_glow = COLOR.b;
}

void fragment() {
	float px = (v_pal * 8.0 + v_slot + 0.5) / palette_pixels;
	vec3 base = texture(palette_tex, vec2(px, 0.5)).rgb;
	ALBEDO = base * v_shade;
	ROUGHNESS = 0.82;
	SPECULAR = 0.22;
	EMISSION = base * v_glow * 0.9;
}
