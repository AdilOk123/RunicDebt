shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Дальний план: зал башни. За большой аркой погасшее солнце и замёрзшие горы.
// Рисуется один раз. Прозрачность 0 отмечает небо: там идёт снег, его рисует cells.gdshader.
// Нарочно тёмный и холодный: всё, что важно в игре, должно быть ярче.

const vec2 SIZE = vec2(640.0, 360.0);
const vec2 SUN = vec2(320.0, 96.0);
const float SUN_RADIUS = 34.0;
const float TIER = 190.0;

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

// Сколько точек до края проёма: внутри больше нуля.
float arch(vec2 at, float half_width, float spring) {
	return at.y > spring ? half_width - abs(at.x)
		: half_width - length(vec2(at.x, (at.y - spring) * 1.15));
}

vec3 outside(vec2 px, float lower) {
	float down = clamp(px.y / 180.0 - lower, 0.0, 1.0);
	vec3 color = mix(vec3(0.045, 0.06, 0.125), vec3(0.125, 0.17, 0.285), down);
	if (lower < 0.5) {
		float d = distance(px, SUN);
		float angle = atan(px.y - SUN.y, px.x - SUN.x);
		float rays = noise(vec2(angle * 6.0 + 60.0, 3.0)) * 0.6 + noise(vec2(angle * 15.0 + 90.0, 8.0)) * 0.4;
		if (d < SUN_RADIUS) {
			color = vec3(0.018, 0.02, 0.04);
		} else {
			color += vec3(0.42, 0.56, 0.8) * (exp(-(d - SUN_RADIUS) / 1.9) * 0.75
				+ exp(-(d - SUN_RADIUS) / 27.0) * 0.5 * rays);
		}
	}
	// Дальние горы со снегом и ближние тёмные.
	float base = 176.0 + lower * 176.0;
	float far_top = base - 22.0 - 46.0 * noise(vec2(px.x * 0.021 + lower * 9.0, 2.0)) - 9.0 * noise(vec2(px.x * 0.13, 7.0));
	if (px.y > far_top) {
		float cap = far_top + 5.0 + 9.0 * noise(vec2(px.x * 0.23, 5.0));
		color = px.y < cap ? vec3(0.17, 0.225, 0.36) : vec3(0.075, 0.1, 0.185);
		color = mix(color, vec3(0.12, 0.165, 0.275), smoothstep(far_top + 10.0, base + 12.0, px.y) * 0.7);
	}
	// Башня в снегу.
	float side = abs(px.x - 214.0 - lower * 260.0);
	float roof = px.y - base + 74.0;
	if (roof > 0.0 && (roof < 17.0 ? side < roof * 0.45 : side < (roof < 25.0 ? 7.0 : 5.0))) {
		color = roof < 17.0 && side > roof * 0.45 - 1.5 ? vec3(0.2, 0.26, 0.4) : vec3(0.05, 0.065, 0.125);
	}
	float near_top = base - 4.0 - 24.0 * noise(vec2(px.x * 0.035, 12.0 + lower)) - 6.0 * noise(vec2(px.x * 0.2, 3.0));
	if (px.y > near_top) {
		color = px.y < near_top + 2.0 ? vec3(0.13, 0.175, 0.29) : vec3(0.045, 0.06, 0.115);
	}
	return color;
}

vec3 wall(vec2 px) {
	float row = floor(px.y / 10.0);
	vec2 stone = vec2(px.x + mod(row, 2.0) * 11.0, px.y);
	vec3 color = vec3(0.1, 0.094, 0.155) * (0.8 + 0.34 * hash(vec2(floor(stone.x / 22.0) + 40.0, row)));
	vec2 local = vec2(mod(stone.x, 22.0), mod(stone.y, 10.0));
	if (local.x < 1.0 || local.y < 1.0) {
		color *= 0.7;
	} else if (local.y < 2.0) {
		color *= 1.16;
	}
	// Трещины и пятна сырости.
	color *= 0.84 + 0.3 * noise(px * 0.028 + 70.0);
	if (abs(noise(px * vec2(0.07, 0.05) + 130.0) - 0.5) < 0.011) {
		color *= 0.55;
	}
	return color;
}

// Полотнище со знаком солнца, снизу порванное.
vec4 banner(vec2 px, float x, float top) {
	vec2 at = vec2(px.x - x, px.y - top);
	float side = abs(at.x);
	float bottom = 62.0 - side * 0.9 + 9.0 * noise(vec2(at.x * 0.55 + x, 3.0));
	if (at.y < 0.0 || side > 12.0) {
		return vec4(0.0);
	}
	if (at.y < 3.0) {
		return vec4(vec3(0.24, 0.2, 0.17) * (at.y < 1.0 ? 1.4 : 0.8), 1.0);
	}
	if (side > 10.0 || at.y > bottom) {
		return vec4(0.0);
	}
	vec3 cloth = vec3(0.235, 0.062, 0.115) * (0.72 + 0.4 * (0.5 + 0.5 * sin(at.x * 0.8 + noise(vec2(at.y * 0.06, x)) * 4.0)));
	if (side > 7.5 && side < 9.0) {
		cloth = vec3(0.3, 0.215, 0.13);
	}
	vec2 mark = at - vec2(0.0, 25.0);
	float ring = length(mark);
	float turn = mod(atan(mark.y, mark.x) + 0.3927, 0.7854) - 0.3927;
	if ((ring > 2.8 && ring < 4.4) || (ring > 5.2 && ring < 7.4 && abs(turn) * ring < 0.75)) {
		cloth = vec3(0.36, 0.255, 0.145);
	}
	return vec4(cloth * mix(1.05, 0.6, at.y / 70.0), 1.0);
}

// Каменный маг в нише.
float statue(vec2 at) {
	float hood = length(vec2(at.x, at.y * 0.85)) - 8.0;
	float cloak = at.y > 4.0 && at.y < 62.0 ? abs(at.x) - (6.5 + at.y * 0.15) : 1.0;
	float stand = at.y >= 62.0 && at.y < 74.0 ? abs(at.x) - (at.y < 65.0 ? 21.0 : 18.0) : 1.0;
	return min(min(hood, cloak), stand);
}

void fragment() {
	vec2 px = floor(UV * SIZE);
	float down = px.y / SIZE.y;
	float lower = step(TIER, px.y);
	// Наверху одна большая арка и по две малых сбоку, внизу ряд одинаковых.
	vec2 at;
	float edge;
	bool great = lower < 0.5 && abs(px.x - 320.0) < 118.0;
	float niche = 0.0;
	if (great) {
		at = vec2(px.x - 320.0, px.y);
		edge = arch(at, 100.0, 112.0);
	} else if (lower < 0.5) {
		float middle = px.x < 320.0 ? 76.0 : 564.0;
		at = vec2(mod(px.x - middle + 48.0, 96.0) - 48.0, px.y - 8.0);
		at.x = px.x < 320.0 ? (px.x < 124.0 ? px.x - 66.0 : px.x - 176.0) : (px.x > 516.0 ? px.x - 574.0 : px.x - 464.0);
		edge = arch(at, abs(px.x - 320.0) > 196.0 ? 34.0 : 12.0, 72.0);
	} else {
		at = vec2(mod(px.x, 128.0) - 64.0, px.y - TIER);
		edge = arch(at, 40.0, 66.0);
		niche = mod(floor(px.x / 128.0), 2.0);
	}
	vec3 color;
	float open = 0.0;
	if (edge > 0.0 && niche > 0.5) {
		color = wall(px) * 0.46 * mix(0.7, 1.0, smoothstep(0.0, 16.0, edge));
		vec2 body = at - vec2(0.0, 56.0);
		float shape = statue(body);
		if (shape < 0.0) {
			color = vec3(0.115, 0.115, 0.185) * (0.75 + 0.4 * noise(px * 0.2)) * mix(1.25, 0.65, step(0.0, body.x + 2.0));
			if (shape > -1.2 && body.y < 60.0) {
				color *= 1.35;
			}
			if (length(vec2(body.x, body.y - 1.0)) < 4.6) {
				color = vec3(0.03, 0.03, 0.06);
			}
			if (body.y > 4.0 && body.y < 60.0 && mod(body.x + 30.0 + body.y * 0.05 * sign(body.x), 5.0) < 1.0) {
				color *= 0.7;
			}
			if (body.y < -5.5 || (body.y >= 62.0 && body.y < 63.0)) {
				color = vec3(0.21, 0.26, 0.38);
			}
		}
	} else if (edge > 0.0) {
		color = outside(px, lower);
		open = 1.0;
		// Каменный переплёт большого окна.
		if (great && (abs(abs(at.x) - 58.0) < 2.0 || (abs(px.y - 150.0) < 1.5 && edge > 0.0))) {
			color = vec3(0.09, 0.085, 0.14) * (at.x < 0.0 ? 1.0 : 1.2);
			open = 0.0;
		}
	} else {
		color = wall(px);
		if (edge > -6.0) {
			color = vec3(0.155, 0.148, 0.23) * (mod(at.y + floor(abs(at.x) * 0.5), 9.0) < 1.0 ? 0.62 : 1.0)
				* (0.85 + 0.3 * hash(vec2(floor((at.y + floor(abs(at.x) * 0.5)) / 9.0) + 50.0, great ? 3.0 : 9.0)));
			color *= edge > -1.0 ? 1.45 : edge < -5.0 ? 0.6 : 1.0;
		} else if (edge > -10.0) {
			color *= 0.72;
		}
		color *= mix(1.08, 0.8, down);
	}
	// Полуколонны между арками нижнего яруса.
	float pillar = abs(mod(px.x + 64.0, 128.0) - 64.0);
	if (lower > 0.5 && pillar < 9.0 && edge < -6.0) {
		color = vec3(0.13, 0.124, 0.2) * (1.12 - 0.05 * abs(mod(px.x + 64.0, 128.0) - 60.0));
		color *= mod(pillar, 4.0) < 1.0 ? 0.72 : 1.0;
	}
	// Карниз между ярусами с зубцами, на нём лежит снег.
	if (px.y > 180.0 && px.y < 193.0) {
		color = vec3(0.145, 0.138, 0.22) * (px.y < 182.0 ? 1.4 : px.y > 189.0 ? 0.5 : 1.0);
		color *= px.y > 184.0 && px.y < 190.0 && mod(px.x, 10.0) < 4.0 ? 0.6 : 1.0;
		open = 0.0;
	}
	if (px.y <= 181.0 && px.y > 179.0 - 3.0 * noise(vec2(px.x * 0.11, 20.0))) {
		color = vec3(0.2, 0.25, 0.37);
		open = 0.0;
	}
	for (int n = 0; n < 4; n++) {
		float x = n == 0 ? 121.0 : n == 1 ? 519.0 : n == 2 ? 17.0 : 623.0;
		vec4 cloth = banner(px, x, 62.0);
		if (cloth.a > 0.5) {
			color = cloth.rgb;
			open = 0.0;
		} else if (banner(px - vec2(2.0, 2.0), x, 62.0).a > 0.5) {
			color *= 0.55;
		}
	}
	COLOR = vec4(color, 1.0 - open);
}
