shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Дальний план: зал с арками, за ними туман. Рисуется один раз.
// Нарочно тёмный и холодный: всё, что важно в игре, должно быть ярче.

const vec2 SIZE = vec2(640.0, 360.0);

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 px = floor(UV * SIZE);
	float down = px.y / SIZE.y;
	// Два яруса арок.
	float tier = step(190.0, px.y);
	vec2 at = vec2(mod(px.x + tier * 64.0, 128.0) - 64.0, px.y - tier * 190.0);
	float half_width = 41.0;
	float spring = 70.0;
	float wall_edge = at.y > spring ? half_width - abs(at.x)
		: half_width - length(vec2(at.x, (at.y - spring) * 1.15));
	vec3 color;
	if (wall_edge > 0.0) {
		// Туман и дальние скалы.
		color = mix(vec3(0.075, 0.095, 0.17), vec3(0.13, 0.17, 0.27), down);
		float ridge = 150.0 + tier * 150.0 - 60.0 * noise(vec2(px.x * 0.025, 2.0))
			- 14.0 * noise(vec2(px.x * 0.12, 7.0));
		color *= px.y > ridge ? 0.66 : 1.0;
		float spikes = tier * 190.0 + 34.0 * noise(vec2(px.x * 0.09, 11.0)) + 14.0;
		color *= px.y < spikes ? 0.6 : 1.0;
		color *= 0.92 + 0.12 * noise(px * 0.03);
	} else {
		float row = floor(px.y / 10.0);
		vec2 stone = vec2(px.x + mod(row, 2.0) * 11.0, px.y);
		color = vec3(0.105, 0.1, 0.16) * (0.85 + 0.3 * hash(vec2(floor(stone.x / 22.0), row)));
		if (mod(stone.x, 22.0) < 1.0 || mod(stone.y, 10.0) < 1.0) {
			color *= 0.78;
		}
		// Кромка арки.
		if (wall_edge > -5.0) {
			color = vec3(0.15, 0.145, 0.22) * (mod(at.y + floor(abs(at.x) * 0.5), 9.0) < 1.0 ? 0.7 : 1.0);
		}
		if (wall_edge > -1.0) {
			color *= 1.35;
		}
		color *= mix(1.1, 0.8, down);
	}
	// Карниз между ярусами.
	if (px.y > 180.0 && px.y < 191.0) {
		color = vec3(0.14, 0.135, 0.21) * (px.y < 182.0 ? 1.4 : px.y > 188.0 ? 0.55 : 1.0);
	}
	COLOR = vec4(color, 1.0);
}
