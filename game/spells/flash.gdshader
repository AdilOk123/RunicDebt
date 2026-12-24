shader_type canvas_item;
render_mode unshaded;
// Рисует одну вспышку точками 2×2: взрыв, звезду попадания или летящий сгусток.
// Что рисовать, приходит в цвете прямоугольника, см. flash_view.gd:
// r: возраст от 0 до 1; g: форма и случайное число; b: чьи цвета; a: направление.

// Белый центр, яркий, основной, тёмный край и дым. По пять цветов на каждый вид.
uniform vec3 palette[20] : source_color;

varying vec4 info;
// Половина вспышки в точках: в каждом углу одинакова.
varying float half_dots;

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

float clouds(vec2 p) {
	return noise(p) * 0.65 + noise(p * 2.3 + 17.0) * 0.35;
}

void vertex() {
	info = COLOR;
	half_dots = abs(UV.x);
}

// Огненный шар растёт, остывает от белого к тёмному и рвётся на клочья дыма.
vec4 blast(vec2 q, vec2 dots, float age, float seed, int look) {
	float far = length(q);
	float turn = atan(q.y, q.x) / TAU + 0.5;
	float grown = 1.0 - pow(1.0 - age, 3.0);
	vec4 color = vec4(0.0);
	float ball = 0.2 + 0.42 * grown;
	float rough = clouds(dots * 0.15 + seed * 90.0 - normalize(q + 0.001) * age * 2.0);
	float body = 1.0 - far / ball + (rough - 0.5) * 1.5;
	if (body > age * age * 1.15) {
		float hot = body * 0.85 + 0.34 - age * 1.9;
		if (hot > 0.62) {
			color = vec4(palette[look], 1.0);
		} else if (hot > 0.32) {
			color = vec4(palette[look + 1], 1.0);
		} else if (hot > -0.02) {
			color = vec4(palette[look + 2], 1.0);
		} else if (hot > -0.36) {
			color = vec4(palette[look + 3], 1.0);
		} else {
			color = vec4(palette[look + 4], 0.75 * (1.0 - age));
		}
	}
	// Ударная волна бежит впереди огня и рассыпается на точки.
	float ring = 0.26 + 0.7 * grown;
	if (abs(far - ring) < 0.014 + 0.034 * (1.0 - age) && hash(dots + seed * 50.0) > age * 1.5) {
		color = vec4(palette[look + (age < 0.12 ? 0 : (age < 0.4 ? 1 : 2))], 1.0);
	}
	// Первые мгновения во все стороны бьют лучи.
	float sector = floor(turn * 11.0);
	float chance = hash(vec2(sector + 3.0, seed * 70.0));
	float aside = abs(fract(turn * 11.0) - 0.5) * far;
	float reach = (0.45 + 0.55 * chance) * min(1.0, 0.45 + age * 3.0);
	if (age < 0.36 && far < reach && far > age * 1.6 && aside < 0.05 * (1.0 - far / reach) + 0.012) {
		color = vec4(palette[look], 1.0);
	}
	return color;
}

// Звезда попадания: длинный луч вдоль удара, короткий поперёк.
vec4 star(vec2 q, float age, int look) {
	float grown = 1.0 - pow(1.0 - age, 4.0);
	float thin = 1.0 - age;
	float along = 1.0 - abs(q.x) / (0.95 * grown) - abs(q.y) / (0.17 * thin);
	float across = 1.0 - abs(q.y) / (0.6 * grown) - abs(q.x) / (0.12 * thin);
	float best = max(along, across);
	if (best > 0.3) {
		return vec4(palette[look], 1.0);
	}
	return best > 0.0 ? vec4(palette[look + 1], 1.0) : vec4(0.0);
}

// Летящий сгусток: круглая голова и рваный хвост пламени.
vec4 comet(vec2 q, float seed, int look) {
	float head = 0.5;
	float behind = (head - q.x) / (1.0 + head);
	float wide = 0.2;
	float body;
	if (behind < 0.0) {
		body = 1.0 - length(vec2(q.x - head, q.y)) / wide;
	} else {
		float lick = clouds(vec2(q.x * 5.0 + TIME * 11.0, q.y * 7.0 + seed * 40.0));
		wide *= 1.0 - behind * 0.75;
		q.y += (noise(vec2(q.x * 4.0 + TIME * 9.0, seed * 30.0)) - 0.5) * 0.3 * behind;
		body = 1.0 - abs(q.y) / wide - behind * 1.05 + (lick - 0.42) * (0.35 + 1.7 * behind);
	}
	if (body > 0.6) {
		return vec4(palette[look], 1.0);
	} else if (body > 0.36) {
		return vec4(palette[look + 1], 1.0);
	} else if (body > 0.14) {
		return vec4(palette[look + 2], 1.0);
	}
	return body > 0.0 ? vec4(palette[look + 3], 0.9) : vec4(0.0);
}

void fragment() {
	vec2 dots = floor(UV) + 0.5;
	vec2 q = dots / half_dots;
	float shape = floor(info.g * 4.0);
	float seed = fract(info.g * 4.0);
	int look = int(info.b * 4.0) * 5;
	float turn = (info.a - 0.1) / 0.9 * TAU;
	vec2 along = vec2(cos(turn) * q.x + sin(turn) * q.y, cos(turn) * q.y - sin(turn) * q.x);
	if (shape < 1.0) {
		COLOR = blast(q, dots, info.r, seed, look);
	} else if (shape < 2.0) {
		COLOR = star(along, info.r, look);
	} else {
		COLOR = comet(along, seed, look);
	}
}
