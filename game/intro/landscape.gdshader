shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Пейзаж заставки и начального экрана: солнце, горы, башни магов, озеро.
// Один и тот же мир при живом солнце и при погасшем. Чем он управляется, видно по uniform.

uniform vec2 camera = vec2(320.0, 180.0);
uniform float zoom = 1.0;
// 1: солнце живое, 0: погасло.
uniform float life : hint_range(0.0, 1.0) = 1.0;
// На сколько точек солнце ниже своего места: так оно восходит.
uniform float sun_down = 0.0;
// Потоки тепла от солнца к башням.
uniform float drain : hint_range(0.0, 1.0) = 0.0;
// Иней расходится от солнца к краям.
uniform float frost : hint_range(0.0, 1.0) = 0.0;
uniform float snow : hint_range(0.0, 1.0) = 0.0;
// Огонёк ученика: место и сила.
uniform vec3 lamp = vec3(0.0);

const vec2 SIZE = vec2(640.0, 360.0);
const vec2 SUN = vec2(440.0, 112.0);
const float SUN_RADIUS = 46.0;
const float SHORE = 262.0;
const vec3 HOT = vec3(1.0, 0.66, 0.25);
const vec3 PALE = vec3(0.62, 0.78, 1.0);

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

float ridge(float x, float seed, float width) {
	x /= width;
	return 0.6 * noise(vec2(x, seed)) + 0.27 * noise(vec2(x * 2.7, seed + 9.0))
		+ 0.13 * noise(vec2(x * 7.0, seed + 17.0));
}

float frozen_at(float x) {
	return smoothstep(0.0, 0.25, frost * 1.9 - abs(x - SUN.x) / 400.0);
}

// Небо и солнце. Дальше гор почти не сдвигается вслед за камерой.
vec3 sky(vec2 p) {
	float down = clamp(p.y / SHORE, 0.0, 1.0);
	float day = smoothstep(0.0, 0.9, life) * (1.0 - 0.35 * clamp(sun_down / 110.0, 0.0, 1.0));
	vec3 dead = mix(vec3(0.018, 0.024, 0.06), vec3(0.11, 0.16, 0.29), down * down);
	vec3 alive = mix(vec3(0.17, 0.2, 0.44), vec3(0.78, 0.4, 0.42), smoothstep(0.0, 0.62, down));
	alive = mix(alive, vec3(1.0, 0.74, 0.44), smoothstep(0.5, 1.0, down));
	vec3 color = mix(dead, alive, day);
	float star = hash(floor(p) + 7.0);
	color += vec3(0.8, 0.88, 1.0) * step(0.9972, star) * (1.0 - day) * (1.0 - down)
		* (0.55 + 0.45 * sin(TIME * (1.0 + 2.0 * fract(star * 900.0)) + star * 4000.0));

	vec2 from_sun = p - SUN - vec2(0.0, sun_down);
	float d = length(from_sun);
	float angle = atan(from_sun.y, from_sun.x);
	// Свет вокруг живого солнца идёт ступенями, как в пиксельной графике.
	float halo = floor(exp(-max(0.0, d - SUN_RADIUS) / 46.0) * 7.0) / 7.0;
	color += vec3(0.62, 0.36, 0.14) * halo * life;
	if (d < SUN_RADIUS) {
		float round_edge = d / SUN_RADIUS;
		vec3 hot = mix(vec3(1.0, 0.97, 0.8), vec3(1.0, 0.76, 0.34), smoothstep(0.4, 1.0, round_edge));
		vec3 tired = mix(vec3(0.95, 0.34, 0.12), vec3(0.4, 0.08, 0.1), smoothstep(0.2, 1.0, round_edge));
		vec3 cold = vec3(0.022, 0.026, 0.05);
		vec3 disc = life > 0.5 ? mix(tired, hot, (life - 0.5) * 2.0) : mix(cold, tired, life * 2.0);
		// Кора трескается, в трещинах последний жар.
		float dark = smoothstep(0.25, 0.62, noise(from_sun * 0.09 + 150.0));
		disc = mix(disc, disc * 0.28, dark * smoothstep(0.9, 0.4, life));
		vec2 bent = from_sun + 9.0 * vec2(noise(from_sun * 0.11 + 300.0), noise(from_sun * 0.11 + 400.0));
		float crack = min(abs(noise(bent * 0.075 + 200.0) - 0.5), abs(noise(bent * 0.15 + 250.0) - 0.5) + 0.03);
		disc += vec3(1.0, 0.42, 0.12) * smoothstep(0.07, 0.01, crack)
			* (smoothstep(1.0, 0.6, life) * smoothstep(0.0, 0.35, life) + 0.16 * (1.0 - life));
		color = disc;
	} else {
		// Погасшее солнце окружено бледной короной.
		float rays = noise(vec2(angle * 5.0 + 20.0, TIME * 0.12)) * 0.6
			+ noise(vec2(angle * 13.0 + 60.0, TIME * 0.2)) * 0.4;
		float corona = exp(-(d - SUN_RADIUS) / 2.4) * 1.1
			+ exp(-(d - SUN_RADIUS) / 34.0) * 0.62 * rays;
		color += PALE * corona * smoothstep(0.3, 0.0, life);
	}

	float cloud = noise(vec2(p.x * 0.011 + TIME * 0.012, p.y * 0.06))
		* 0.65 + noise(vec2(p.x * 0.034 - TIME * 0.008, p.y * 0.14 + 8.0)) * 0.35;
	float shape = smoothstep(0.56, 0.62, cloud) * smoothstep(0.98, 0.5, down) * smoothstep(0.02, 0.2, down);
	// Мёртвое солнце тучи не закрывают: чёрный круг должен быть ровным.
	shape *= d < SUN_RADIUS + 3.0 ? smoothstep(0.55, 1.0, life) * 0.5 : 1.0;
	vec3 cloud_color = mix(vec3(0.085, 0.11, 0.2), mix(vec3(0.95, 0.5, 0.42), vec3(1.0, 0.83, 0.6),
		exp(-d / 110.0)), day);
	return mix(color, cloud_color, shape * mix(0.6, 0.5, day));
}

// Башня магов. a: 0 нет, 1 камень, 2 окно, 3 кристалл наверху.
float tower(vec2 p, float x, float top, float half_width) {
	vec2 at = vec2(p.x - x, p.y - top);
	float side = abs(at.x);
	float w = half_width;
	if (at.y > -w * 0.55 && side < 1.6 && at.y < 0.0) {
		return 3.0;
	}
	// Острая крыша.
	if (at.y >= 0.0 && at.y < w * 2.4) {
		return side < at.y * 0.5 + 0.5 ? 1.0 : 0.0;
	}
	if (at.y < 0.0) {
		return 0.0;
	}
	float body = at.y - w * 2.4;
	float edge = w * (body < w * 0.9 ? 1.0 : 0.72 + body * 0.0016);
	// Боковая башенка.
	float turret = abs(at.x - w * 1.25);
	bool small = body > w * 2.2 && (body < w * 3.4 ? turret < (body - w * 2.2) * 0.4 : turret < w * 0.42);
	if (side >= edge && !small) {
		return 0.0;
	}
	vec2 window = vec2(mod(at.x + 1.5, 5.0), mod(body, 13.0));
	bool lit = window.x < 2.0 && window.y > 6.0 && window.y < 10.0 && side < edge - 2.0
		&& body > 3.0 && hash(vec2(floor((at.x + 1.5) / 5.0), floor(body / 13.0) + x)) > 0.35;
	return lit ? 2.0 : 1.0;
}

vec3 with_tower(vec3 color, vec2 p, float x, float top, float w, float far) {
	float part = tower(p, x, top, w);
	if (part < 0.5) {
		return color;
	}
	float day = smoothstep(0.0, 0.9, life);
	float ice = frozen_at(p.x);
	vec3 stone = mix(vec3(0.045, 0.06, 0.12), vec3(0.3, 0.17, 0.29), day);
	// Сторона, обращённая к солнцу, светлее.
	float lit_side = step(0.0, (p.x - x) * sign(SUN.x - x + 0.1));
	stone *= 1.0 + 0.35 * lit_side + 0.25 * step(0.8, hash(floor(p / vec2(4.0, 3.0))));
	stone = mix(stone, color, far);
	float above = tower(p - vec2(0.0, 2.0), x, top, w);
	if (above < 0.5) {
		stone = mix(stone, mix(vec3(1.0, 0.72, 0.5), vec3(0.62, 0.76, 0.95), ice), mix(0.45, 0.85, ice));
	}
	float power = smoothstep(0.05, 0.6, drain);
	if (part > 2.5) {
		return mix(mix(stone, PALE * 0.5, ice), vec3(1.0, 0.93, 0.7), power);
	}
	if (part > 1.5) {
		float flicker = 0.85 + 0.15 * sin(TIME * 5.0 + p.x);
		return mix(stone * 0.5, vec3(1.0, 0.8, 0.4) * flicker, max(power, 0.25 * day));
	}
	return stone;
}

// Поток тепла по дуге от солнца к вершине башни. Дуга сложена из коротких отрезков.
float stream(vec2 p, vec2 from, vec2 to, float bend) {
	if (p.x < min(from.x, to.x) - 26.0 || p.x > max(from.x, to.x) + 26.0) {
		return 0.0;
	}
	vec2 top = (from + to) * 0.5 - vec2(0.0, bend * 2.0);
	vec2 last = from;
	float best = 1000.0;
	float share = 0.0;
	for (int n = 1; n <= 12; n++) {
		float t = float(n) / 12.0;
		vec2 next = mix(mix(from, top, t), mix(top, to, t), t);
		vec2 part = next - last;
		float along = clamp(dot(p - last, part) / max(0.01, dot(part, part)), 0.0, 1.0);
		float d = distance(p, last + part * along);
		if (d < best) {
			best = d;
			share = (float(n) - 1.0 + along) / 12.0;
		}
		last = next;
	}
	float wide = mix(8.0, 2.2, sqrt(share));
	float flow = noise(vec2(share * 24.0 - TIME * 5.0 + 90.0, best * 0.4 + to.x));
	return smoothstep(wide, wide * 0.2, best) * smoothstep(0.2, 0.65, flow + 0.12)
		* smoothstep(0.0, 0.12, share);
}

// Всё, что выше озера. shift: на сколько ближние слои обгоняют дальние.
vec3 upper(vec2 p, float shift) {
	vec3 color = sky(p - vec2(shift * 0.85, 0.0));
	float day = smoothstep(0.0, 0.9, life);
	vec2 q = p - vec2(shift * 0.6, 0.0);
	float top = 214.0 - 78.0 * ridge(q.x, 3.0, 74.0);
	float ice = frozen_at(p.x);
	if (q.y > top) {
		vec3 rock = mix(vec3(0.07, 0.1, 0.19), vec3(0.62, 0.36, 0.45), day);
		float cap = top + 9.0 + 12.0 * noise(vec2(q.x * 0.21, 1.0)) + 20.0 * ice * noise(vec2(q.x * 0.1, 4.0));
		rock = mix(rock, mix(vec3(0.95, 0.66, 0.6), vec3(0.24, 0.33, 0.52), 1.0 - day), step(q.y, cap));
		color = mix(rock, color, smoothstep(top, SHORE + 30.0, q.y) * 0.6);
	}
	q = p - vec2(shift * 0.35, 0.0);
	top = 243.0 - 58.0 * ridge(q.x, 31.0, 58.0);
	if (q.y > top) {
		vec3 rock = mix(vec3(0.045, 0.066, 0.135), vec3(0.4, 0.21, 0.34), day);
		float light = noise(vec2(q.x * 0.16 + q.y * 0.1, q.y * 0.05));
		rock *= 0.85 + 0.35 * step(0.52, light);
		float cap = top + 3.0 + ice * (3.0 + 15.0 * noise(vec2(q.x * 0.17, 9.0)));
		rock = mix(rock, mix(mix(vec3(0.08, 0.11, 0.2), vec3(0.8, 0.45, 0.45), day), vec3(0.27, 0.37, 0.56), ice), step(q.y, cap));
		color = mix(rock, color, smoothstep(top + 10.0, SHORE + 40.0, q.y) * 0.35);
	}
	q = p - vec2(shift * 0.15, 0.0);
	color = with_tower(color, q, 118.0, 176.0, 7.0, 0.3);
	color = with_tower(color, q, 262.0, 158.0, 8.0, 0.18);
	color = with_tower(color, q, 588.0, 166.0, 8.0, 0.18);
	color = with_tower(color, q, 440.0, 122.0, 13.0, 0.0);
	if (drain > 0.0) {
		vec2 from = SUN + vec2(shift * 0.7, sun_down);
		float flow = stream(q, from, vec2(118.0, 174.0), 40.0) + stream(q, from, vec2(262.0, 156.0), 26.0)
			+ stream(q, from, vec2(588.0, 164.0), 24.0) + stream(q, from + vec2(30.0, -14.0), vec2(440.0, 117.0), 12.0);
		color += vec3(1.0, 0.62, 0.22) * min(1.0, flow) * drain * 0.9;
	}
	// Лес вдоль берега.
	for (int n = 0; n < 2; n++) {
		float row = float(n);
		float cell = floor((q.x + row * 5.0) / 9.0);
		float middle = abs(mod(q.x + row * 5.0, 9.0) - 4.5);
		float tall = 9.0 + 20.0 * hash(vec2(cell, 4.0 + row)) * (0.4 + noise(vec2(cell * 0.21, row)));
		float up = SHORE + row * 2.0 - q.y;
		float wide = (1.0 - up / tall) * 4.4 + 0.9 * step(2.0, mod(up, 5.0)) - 0.4;
		if (up > 0.0 && up < tall && middle < wide) {
			vec3 pine = mix(vec3(0.02, 0.035, 0.075), vec3(0.17, 0.1, 0.2), day) * (1.0 + 0.4 * (1.0 - row));
			// Снег лежит на верхушках.
			bool cover = ice > 0.5 && up > tall - 4.0 - 3.0 * row;
			color = cover ? vec3(0.27, 0.36, 0.53) : pine;
		}
	}
	return color;
}

float flakes(vec2 p, float size, float fall, float drift, float many) {
	vec2 q = p / size + vec2(TIME * drift + sin(TIME * 0.7 + p.y * 0.01) * 0.2, -TIME * fall);
	vec2 cell = floor(q);
	vec2 place = 0.15 + 0.7 * vec2(hash(cell), hash(cell + 51.0));
	return step(max(abs(q.x - cell.x - place.x), abs(q.y - cell.y - place.y)) * size, 0.75)
		* step(hash(cell + 17.0), many);
}

float bank(float x) {
	return 300.0 + 3.0 * sin(x * 0.02) + 2.0 * sin(x * 0.051);
}

void fragment() {
	vec2 dot_place = floor(UV * SIZE);
	vec2 p = floor(camera + (dot_place - SIZE * 0.5) / zoom);
	float shift = camera.x - 320.0;
	float day = smoothstep(0.0, 0.9, life);
	float ice = frozen_at(p.x);
	vec3 color;
	float ground = bank(p.x);
	if (p.y < SHORE) {
		color = upper(p, shift);
	} else if (p.y < ground) {
		float deep = p.y - SHORE;
		float wave = sin(p.y * 1.3 - TIME * 2.6 + 4.0 * noise(vec2(p.x * 0.05, p.y * 0.2)));
		vec2 mirror = vec2(p.x + floor(wave * (1.0 + deep * 0.12) * (1.0 - ice)), 2.0 * SHORE - p.y - 1.0);
		color = upper(mirror, shift) * mix(vec3(0.5, 0.6, 0.72), vec3(0.8, 0.74, 0.8), day);
		// Дорожка света на живой воде.
		float path = abs(p.x - SUN.x - shift * 0.85) / (18.0 + deep * 0.9);
		color += HOT * 0.55 * life * smoothstep(1.0, 0.2, path) * step(0.35, wave) * (1.0 - ice);
		vec3 sheet = mix(vec3(0.12, 0.18, 0.31), vec3(0.24, 0.34, 0.52), noise(vec2(p.x * 0.03, p.y * 0.2)));
		if (abs(noise(vec2(p.x * 0.05, p.y * 0.22) + 40.0) - 0.5) < 0.018) {
			sheet = vec3(0.5, 0.66, 0.86);
		}
		color = mix(color, color * 0.55 + sheet * 0.75, ice);
	} else {
		float deep = p.y - ground;
		vec3 soil = mix(vec3(0.028, 0.034, 0.07), vec3(0.12, 0.075, 0.15), day)
			* (0.8 + 0.4 * noise(p * vec2(0.12, 0.3)));
		float cover = 2.0 + 4.0 * noise(vec2(p.x * 0.09, 3.0)) + 5.0 * ice;
		vec3 top = mix(mix(vec3(0.2, 0.17, 0.2), vec3(0.42, 0.3, 0.27), day), vec3(0.4, 0.5, 0.68), ice);
		color = deep < cover ? top * mix(1.15, 0.7, deep / cover) : soil;
	}
	// Травинки на берегу, под снегом их не видно.
	float blade = ground - p.y;
	if (blade >= 0.0 && blade < 5.0 * hash(vec2(floor(p.x), 8.0)) * (1.0 - ice) - 1.0) {
		color = mix(vec3(0.07, 0.07, 0.11), vec3(0.24, 0.16, 0.2), day);
	}
	if (lamp.z > 0.0) {
		float near = max(0.0, 1.0 - distance(p, lamp.xy) / 86.0);
		float glow = floor(near * near * 8.0) / 8.0;
		color += vec3(1.0, 0.55, 0.2) * glow * lamp.z * (p.y > ground ? 0.75 : 0.22);
	}
	if (snow > 0.0) {
		float white = flakes(dot_place, 26.0, 1.5, -0.5, snow * 0.8) * 0.9
			+ flakes(dot_place + 90.0, 15.0, 1.7, -0.7, snow * 0.6) * 0.5
			+ flakes(dot_place + 40.0, 9.0, 1.6, -0.8, snow * 0.4) * 0.25;
		color += vec3(0.75, 0.86, 1.0) * min(1.0, white);
	}
	vec2 off = UV - 0.5;
	color *= 1.0 - dot(off, off) * 0.7;
	// Лёгкая сетка точек вместо гладких переходов.
	float grain = mod(dot_place.x + 2.0 * mod(dot_place.x + dot_place.y, 2.0), 4.0) / 4.0;
	color = floor(clamp(color, 0.0, 1.0) * 40.0 + grain) / 40.0;
	COLOR = vec4(color, 1.0);
}
