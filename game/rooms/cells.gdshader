shader_type canvas_item;
render_mode unshaded;
// Рисует мир клеток точками 2×2: камень, вода, огонь, фон и свет.
// Правила мира здесь не живут, только картинка. Анимация воды зависит от её движения:
// живая волнуется, застывшая неподвижна и покрыта штрихами.

uniform sampler2D cell_map : filter_nearest, repeat_disable;
uniform sampler2D heat_map : filter_nearest, repeat_disable;
uniform sampler2D motion_map : filter_nearest, repeat_disable;
// Цвет: свет огня. Прозрачность: сколько вокруг открытого места.
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform sampler2D backdrop : filter_nearest, repeat_disable;
uniform vec4 colors[16];
uniform float solid[16];
uniform float units_per_degree = 64.0;
uniform float still_below = 60.0;
uniform float full_motion = 300.0;
uniform int stone_kind = 1;
uniform int wood_kind = 2;
uniform int fire_kind = 3;
uniform int water_kind = 4;
uniform int ice_kind = 5;
uniform int steam_kind = 6;
// Огоньки: место, радиус, сила. Цвет отдельно.
uniform vec4 lights[12];
uniform vec3 light_colors[12];
uniform int light_count = 0;

const float TEXELS = 4.0;
const vec3 AMBIENT = vec3(0.98, 0.95, 1.04);
const vec3 MOSS = vec3(0.3, 0.47, 0.4);
const vec3 FROST = vec3(0.75, 0.92, 1.0);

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

int kind_at(ivec2 cell) {
	cell = clamp(cell, ivec2(0), textureSize(cell_map, 0) - 1);
	return int(texelFetch(cell_map, cell, 0).r * 255.0 + 0.5);
}

// Целое число со знаком, по байту в каждом канале.
float number_at(vec4 stored) {
	ivec4 bytes = ivec4(stored * 255.0 + 0.5);
	return float(bytes.r | (bytes.g << 8) | (bytes.b << 16) | (bytes.a << 24));
}

bool is_solid(int kind) {
	return solid[kind] > 0.5;
}

vec3 stone(vec2 px, vec2 sub, bool top, bool bottom, bool side, float open) {
	float row = floor(px.y / 8.0);
	vec2 at = vec2(px.x + mod(row, 2.0) * 8.0 + floor(hash(vec2(row, 3.0)) * 4.0), px.y);
	vec2 brick = vec2(floor(at.x / 16.0), row);
	vec2 local = vec2(mod(at.x, 16.0), mod(at.y, 8.0));
	vec3 color = colors[stone_kind].rgb * (0.86 + 0.26 * hash(brick)) * (0.93 + 0.12 * hash(px));
	if (local.x < 1.0 || local.y < 1.0) {
		color *= 0.58;
	} else if (local.y < 2.0 || local.x < 2.0) {
		color *= 1.2;
	} else if (local.y > 6.0 || local.x > 14.0) {
		color *= 0.86;
	}
	// Некоторые кирпичи треснули.
	if (hash(brick + 90.0) > 0.8 && abs(local.x - 5.0 - 3.0 * noise(vec2(local.y * 0.6, brick.x + 50.0)) - local.y * 0.4) < 0.6) {
		color *= 0.6;
	}
	if (noise(px * 0.16) > 0.72) {
		color *= 0.86;
	}
	color *= mix(0.34, 1.0, smoothstep(0.02, 0.36, open));
	if (top) {
		float grass = 1.0 + floor(hash(vec2(px.x, floor(px.y / TEXELS))) * 2.6);
		if (sub.y < grass) {
			color = MOSS * (sub.y < 1.0 ? 1.45 : 1.0);
		}
	} else if (side) {
		color *= 1.2;
	}
	if (bottom && sub.y > 2.0) {
		color *= 0.6;
	}
	return color;
}

vec3 wood(vec2 px, vec2 sub, bool top, bool edge, float degrees) {
	float board = floor(px.y / 5.0);
	float grain = noise(vec2(px.x * 0.13 + board * 7.0, px.y * 1.1));
	vec3 color = colors[wood_kind].rgb * (0.78 + 0.42 * grain) * (0.94 + 0.12 * hash(vec2(board, 1.0)));
	if (mod(px.y, 5.0) < 1.0) {
		color *= 0.55;
	}
	if (top) {
		color *= sub.y < 1.0 ? 1.5 : 1.0;
	} else if (edge) {
		color *= 0.55;
	}
	// Обугливается, прежде чем вспыхнуть.
	return color * mix(1.0, 0.35, smoothstep(90.0, 220.0, degrees));
}

vec3 water(vec2 px, float depth, float alive, vec3 behind, bool still) {
	vec3 base = colors[water_kind].rgb;
	vec3 color = mix(base * 1.25, base * 0.42, smoothstep(0.0, 34.0, depth));
	color = mix(behind, color, 0.84);
	float shine = noise(vec2(px.x * 0.11 + TIME * 0.5, px.y * 0.34 - TIME * 0.35));
	shine *= noise(vec2(px.x * 0.07 - TIME * 0.3, px.y * 0.2)) * 1.6;
	color += vec3(0.1, 0.24, 0.3) * smoothstep(0.5, 0.62, shine) * alive * (1.0 - depth / 60.0);
	if (depth < 1.0) {
		color = vec3(0.72, 0.94, 1.0);
	} else if (depth < 2.0) {
		color = mix(color, vec3(0.45, 0.8, 1.0), 0.6);
	}
	vec3 dull = mix(vec3(0.36, 0.38, 0.52), vec3(0.24, 0.25, 0.37), depth / 40.0);
	if (still && mod(px.x + px.y, 6.0) < 1.0) {
		dull = vec3(0.62, 0.64, 0.8);
	}
	return mix(dull, color, smoothstep(0.0, 0.55, alive));
}

vec3 ice(vec2 px, vec2 sub, bool top, bool edge) {
	vec3 color = colors[ice_kind].rgb * (0.68 + 0.18 * noise(px * 0.2));
	float sheen = mod(px.x + px.y * 0.6 + floor(noise(px * 0.08) * 9.0), 23.0);
	if (sheen < 2.0) {
		color = mix(color, vec3(1.0), 0.45);
	}
	if (abs(noise(px * 0.14 + 40.0) - 0.5) < 0.02) {
		color = mix(color, vec3(1.0), 0.35);
	}
	if (top && sub.y < 1.0) {
		color = vec3(0.95, 1.0, 1.0);
	} else if (edge) {
		color *= 0.86;
	}
	return color;
}

// Пламя: четыре чистых цвета вместо размытия. a = 0, если огня здесь нет.
vec4 flame(vec2 px, float strength) {
	float lick = noise(vec2(px.x * 0.26, px.y * 0.17 + TIME * 7.0));
	float heat = strength * 0.75 + lick * 0.5;
	if (heat > 0.92) {
		return vec4(1.0, 0.95, 0.68, 1.0);
	} else if (heat > 0.74) {
		return vec4(1.0, 0.75, 0.25, 1.0);
	} else if (heat > 0.54) {
		return vec4(0.98, 0.45, 0.12, 1.0);
	} else if (heat > 0.42) {
		return vec4(0.7, 0.18, 0.12, 1.0);
	}
	return vec4(0.0);
}

// За окнами идёт снег и ползёт туман.
vec3 weather(vec2 px) {
	float white = 0.0;
	for (int n = 0; n < 2; n++) {
		float size = n == 0 ? 17.0 : 10.0;
		vec2 q = px / size + vec2(-TIME * 0.35, -TIME * 1.1) + float(n) * 31.0;
		vec2 at = floor(q);
		vec2 place = 0.1 + 0.8 * vec2(hash(at + 100.0), hash(at + 151.0));
		white += step(max(abs(q.x - at.x - place.x), abs(q.y - at.y - place.y)) * size, 0.7) * (n == 0 ? 0.2 : 0.11);
	}
	float fog = noise(vec2(px.x * 0.016 - TIME * 0.09, px.y * 0.045 + 60.0));
	return vec3(0.75, 0.86, 1.0) * white + vec3(0.05, 0.068, 0.11) * smoothstep(0.45, 0.85, fog);
}

// Трава на камне и корни под ним. a = 0, если здесь пусто.
vec4 greenery(vec2 px, vec2 sub, ivec2 cell, int below) {
	float lean = floor(sin(TIME * 1.4 + px.x * 0.12) * 0.7 + 0.5);
	if (below == stone_kind) {
		float up = TEXELS - sub.y;
		float x = px.x + (up > 2.0 ? lean : 0.0);
		float tall = 5.5 * hash(vec2(x + 20.0, float(cell.y) + 60.0)) * noise(vec2(x * 0.09 + 30.0, float(cell.y)));
		if (up <= tall) {
			return vec4(MOSS * (up > 2.0 ? 1.25 : 0.85), 1.0);
		}
	}
	for (int n = 1; n < 4; n++) {
		if (kind_at(cell - ivec2(0, n)) == stone_kind) {
			float hang = px.y - float(cell.y - n + 1) * TEXELS;
			float x = px.x + (hang > 4.0 ? lean : 0.0);
			float seed = hash(vec2(x + 80.0, float(cell.y - n) + 40.0));
			if (seed > 0.9 && hang < 12.0 * hash(vec2(x + 11.0, float(cell.y - n) + 70.0))) {
				return vec4(MOSS * (0.62 - 0.02 * hang), 1.0);
			}
			break;
		}
	}
	return vec4(0.0);
}

void fragment() {
	vec2 grid = vec2(textureSize(cell_map, 0));
	vec2 px = floor(UV * grid * TEXELS);
	ivec2 cell = ivec2(px / TEXELS);
	vec2 sub = px - vec2(cell) * TEXELS;
	int kind = kind_at(cell);
	int above = kind_at(cell + ivec2(0, -1));
	int below = kind_at(cell + ivec2(0, 1));
	int before = kind_at(cell + ivec2(-1, 0));
	int after = kind_at(cell + ivec2(1, 0));
	bool top = !is_solid(above) && sub.y < 3.0;
	bool side = (!is_solid(before) && sub.x < 1.0) || (!is_solid(after) && sub.x > 2.0);
	bool bottom = !is_solid(below);
	bool edge = side || (bottom && sub.y > 2.0);
	float degrees = number_at(texelFetch(heat_map, cell, 0)) / units_per_degree;
	vec4 around = texture(light_map, (px + 0.5) / (grid * TEXELS));
	vec4 far_plan = texture(backdrop, (px + 0.5) / (grid * TEXELS));
	vec3 behind = far_plan.rgb + (far_plan.a < 0.5 ? weather(px) : vec3(0.0));
	vec3 color = behind;
	vec3 own_light = vec3(0.0);

	// Волна поднимается над верхней клеткой воды.
	bool crest = false;
	float rise = 0.0;
	ivec2 wet = cell;
	if (kind == water_kind || (kind == 0 && below == water_kind)) {
		wet = kind == 0 ? cell + ivec2(0, 1) : cell;
		float alive = number_at(texelFetch(motion_map, wet, 0)) / full_motion;
		float wave = sin(px.x * 0.2 + TIME * 2.3) + sin(px.x * 0.087 - TIME * 1.5);
		rise = floor(1.0 + wave * 0.8 * alive);
		int deeper = kind_at(cell + ivec2(0, 2));
		// Над летящей каплей волны нет.
		crest = kind == 0 && TEXELS - sub.y <= rise && (deeper == water_kind || is_solid(deeper));
	}
	// Одинокая капля меньше клетки.
	bool drop = kind == water_kind && above != water_kind && below != water_kind
		&& before != water_kind && after != water_kind && !is_solid(below);
	if (drop && (sub.x < 1.0 || sub.x > 2.0)) {
		color = behind;
	} else if (kind == water_kind || crest) {
		float store = number_at(texelFetch(motion_map, wet, 0));
		float depth = crest ? sub.y - (TEXELS - rise) : sub.y + rise;
		for (int n = 1; n < 9 && !crest; n++) {
			int over = kind_at(cell - ivec2(0, n));
			if (over != water_kind) {
				// Под камнем и льдом светлой кромки нет.
				depth += is_solid(over) ? 5.0 : 0.0;
				break;
			}
			depth += TEXELS;
		}
		color = water(px, depth, clamp(store / full_motion, 0.0, 1.0), behind, store < still_below);
	} else if (kind == stone_kind) {
		color = stone(px, sub, top, bottom, side, around.a);
	} else if (kind == wood_kind) {
		color = wood(px, sub, top, edge, degrees);
	} else if (kind == ice_kind) {
		color = ice(px, sub, top, edge);
		own_light = color * 0.12;
	} else if (kind == fire_kind) {
		color = wood(px, sub, false, edge, 220.0);
		own_light = vec3(0.9, 0.3, 0.06) * smoothstep(0.5, 0.8, noise(px * 0.35 + TIME * 0.6));
		vec4 fire = flame(px, 0.42);
		own_light = mix(own_light, fire.rgb, fire.a);
	} else {
		// Тень под потолком и в углах отделяет пустоту от камня.
		color *= mix(0.45, 1.0, smoothstep(0.35, 0.95, around.a));
		// Клетки пара сливаются в мягкие клубы.
		float steam = 0.0;
		for (int y = -2; y <= 2; y++) {
			for (int x = -2; x <= 2; x++) {
				if (kind_at(cell + ivec2(x, y)) == steam_kind) {
					vec2 away = (vec2(float(x), float(y)) + 0.5) * TEXELS - sub - 0.5;
					steam += max(0.0, 1.0 - length(away) / 9.0);
				}
			}
		}
		if (steam > 0.0) {
			float puff = noise(px * 0.15 + vec2(TIME * 0.6, TIME * 2.2));
			float dense = floor(min(1.0, steam * (0.35 + puff)) * 4.0) / 4.0;
			color = mix(color, vec3(0.72, 0.77, 0.88), dense * 0.55);
		} else if (kind == 0) {
			// От жара трава сгорает раньше, чем огонь дойдёт до неё.
			vec4 plant = degrees < 80.0 ? greenery(px, sub, cell, below) : vec4(0.0);
			color = mix(color, plant.rgb, plant.a);
		}
		// Раскалённый воздух светится и дрожит: видно, где обожжёт.
		float haze = noise(vec2(px.x * 0.22, px.y * 0.16 + TIME * 5.0));
		own_light += mix(vec3(0.75, 0.16, 0.05), vec3(1.0, 0.62, 0.2), haze)
			* floor(smoothstep(110.0, 420.0, degrees) * (0.35 + haze) * 4.0) / 4.0 * 0.42;
	}

	if (kind == 0 || kind == steam_kind) {
		for (int n = 1; n < 7; n++) {
			int under = kind_at(cell + ivec2(0, n));
			if (under == fire_kind) {
				float lift = float(cell.y + n) * TEXELS - px.y - 1.0;
				float tall = 5.0 + 19.0 * noise(vec2(px.x * 0.21, TIME * 2.6));
				vec4 fire = flame(px, 1.0 - lift / tall);
				if (lift < tall && fire.a > 0.5) {
					color = vec3(0.0);
					own_light = fire.rgb;
				}
				break;
			}
			if (under != 0 && under != steam_kind) {
				break;
			}
		}
	} else if (kind != fire_kind) {
		own_light += vec3(1.0, 0.36, 0.1) * smoothstep(110.0, 500.0, degrees) * (0.5 + 0.3 * noise(px * 0.4));
	}
	color = mix(color, FROST, smoothstep(0.0, -50.0, degrees) * (kind == 0 ? 0.12 : 0.4)
		* (0.6 + 0.4 * hash(px)));

	vec3 light = AMBIENT + around.rgb * vec3(3.6, 3.0, 2.4);
	vec2 world = (px + 0.5) * 2.0;
	for (int n = 0; n < light_count; n++) {
		float near = max(0.0, 1.0 - distance(world, lights[n].xy) / lights[n].z);
		light += light_colors[n] * near * near * lights[n].w;
	}
	// Косые лучи сверху.
	float ray = noise(vec2((px.x + px.y * 0.55) * 0.021, 4.0 + TIME * 0.02));
	light += vec3(0.24, 0.28, 0.42) * smoothstep(0.55, 0.8, ray) * (1.0 - UV.y * 0.8);
	vec2 off = UV - 0.5;
	color = color * light + own_light + around.rgb * vec3(0.16, 0.07, 0.03);
	COLOR = vec4(color * (1.0 - dot(off, off) * 0.55), 1.0);
}
