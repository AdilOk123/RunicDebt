shader_type canvas_item;
// Рисует мир клеток. TEXTURE: номера материалов, heat_map: тепло клеток,
// motion_map: движение клеток. Вода без движения тускнеет и покрывается штрихами.
// Цвет материала берётся из данных, температура добавляет жар или иней.

uniform sampler2D heat_map : filter_nearest;
uniform sampler2D motion_map : filter_nearest;
uniform vec4 colors[16];
uniform float solid[16];
uniform float units_per_degree = 64.0;
uniform int fire_kind = 0;
uniform int water_kind = 0;
uniform float still_below = 60.0;
uniform float full_motion = 300.0;

const vec3 GLOW_LOW = vec3(0.75, 0.16, 0.05);
const vec3 GLOW_HIGH = vec3(1.0, 0.8, 0.3);
const vec3 FROST = vec3(0.75, 0.92, 1.0);
const vec3 STILL = vec3(0.36, 0.4, 0.55);
const vec3 STILL_STROKE = vec3(0.52, 0.56, 0.7);

int to_kind(float stored) {
	return int(stored * 255.0 + 0.5);
}

// Целое число со знаком, по байту в каждом канале.
float to_number(vec4 stored) {
	ivec4 bytes = ivec4(stored * 255.0 + 0.5);
	return float(bytes.r | (bytes.g << 8) | (bytes.b << 16) | (bytes.a << 24));
}

float noise(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE);
	vec2 inside = fract(UV / TEXTURE_PIXEL_SIZE);
	int kind = to_kind(texture(TEXTURE, UV).r);
	int above = to_kind(texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).r);
	float degrees = to_number(texture(heat_map, UV)) / units_per_degree;
	vec3 color = colors[kind].rgb * (0.95 + 0.1 * noise(cell));

	if (kind == water_kind) {
		float motion = to_number(texture(motion_map, UV));
		color = mix(STILL, color, smoothstep(0.0, full_motion * 0.6, motion));
		// Штрихи только у той, что действительно застыла.
		if (motion < still_below && mod(cell.x + cell.y, 3.0) < 0.5) {
			color = STILL_STROKE;
		}
	}
	if (kind == fire_kind) {
		float flicker = noise(cell + floor(TIME * 12.0));
		color = mix(vec3(0.9, 0.25, 0.05), vec3(1.0, 0.8, 0.25), flicker);
	} else {
		float glow = smoothstep(90.0, 450.0, degrees) * 0.85;
		color = mix(color, mix(GLOW_LOW, GLOW_HIGH, smoothstep(200.0, 700.0, degrees)), glow);
		color = mix(color, FROST, smoothstep(0.0, -50.0, degrees) * 0.45);
	}
	// Светлая кромка там, где можно стоять, и у поверхности воды.
	bool edge = solid[kind] > 0.5 && solid[above] < 0.5;
	bool surface = kind == water_kind && above != water_kind && solid[above] < 0.5;
	if ((edge || surface) && inside.y < 0.25) {
		color += 0.17;
	}
	COLOR = vec4(color, 1.0);
}
