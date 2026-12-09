shader_type canvas_item;

uniform vec4 aura_color : source_color = vec4(0.25, 0.82, 1.0, 1.0);
uniform float aura_intensity : hint_range(0.0, 2.0) = 0.25;
uniform float aura_speed : hint_range(0.0, 15.0) = 4.5;
uniform vec2 cell_size_px = vec2(64.0, 64.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	if (aura_intensity <= 0.01) {
		COLOR = vec4(0.0);
	} else {
		vec2 tex_px = UV / TEXTURE_PIXEL_SIZE;
		vec2 cell_min = floor(max(vec2(0.0), tex_px - vec2(0.0005)) / cell_size_px) * cell_size_px;
		vec2 cell_max = cell_min + cell_size_px - vec2(0.5);
		vec2 local_px = tex_px - cell_min;

		float center_a = texture(TEXTURE, UV).a;
		if (center_a >= 0.5) {
			COLOR = vec4(0.0);
		} else {
			vec2 noise_coord = local_px * 0.16 + vec2(0.0, TIME * aura_speed);
			float n = value_noise(noise_coord) * 0.65 + value_noise(noise_coord * 2.1 + vec2(3.7, 1.3)) * 0.35;
			float jagged = 0.55 + n * 0.95;

			float r1 = (1.5 + aura_intensity * 2.2) * jagged;
			float r2 = (2.8 + aura_intensity * 3.8) * jagged;

			vec2 dirs[8] = vec2[8](
				vec2(1.0, 0.0),
				vec2(-1.0, 0.0),
				vec2(0.0, 1.0),
				vec2(0.0, -1.0),
				vec2(0.7071, 0.7071),
				vec2(-0.7071, 0.7071),
				vec2(0.7071, -0.7071),
				vec2(-0.7071, -0.7071)
			);

			float hit_near = 0.0;
			float hit_far = 0.0;
			for (int i = 0; i < 8; i++) {
				vec2 p1 = tex_px + dirs[i] * r1;
				float a1 = 0.0;
				if (p1.x >= cell_min.x && p1.x <= cell_max.x && p1.y >= cell_min.y && p1.y <= cell_max.y) {
					a1 = texture(TEXTURE, p1 * TEXTURE_PIXEL_SIZE).a;
				}
				vec2 p2 = tex_px + dirs[i] * r2;
				float a2 = 0.0;
				if (p2.x >= cell_min.x && p2.x <= cell_max.x && p2.y >= cell_min.y && p2.y <= cell_max.y) {
					a2 = texture(TEXTURE, p2 * TEXTURE_PIXEL_SIZE).a;
				}
				hit_near = max(hit_near, step(0.5, a1));
				hit_far = max(hit_far, step(0.5, a2));
			}

			float rim = clamp(hit_near * 0.85 + hit_far * 0.45, 0.0, 1.0);
			float alpha = rim * clamp(aura_intensity * (0.45 + 0.55 * n), 0.0, 0.95);
			vec3 col = mix(aura_color.rgb, vec3(1.0), hit_near * 0.45 * clamp(aura_intensity, 0.0, 1.0));
			COLOR = vec4(col, alpha);
		}
	}
}
