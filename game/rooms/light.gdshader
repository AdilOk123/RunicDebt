shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Считает свет для маленькой картинки: одна точка на клетку мира.
// Цвет: сколько света приходит от огня и раскалённых клеток рядом.
// Прозрачность: доля открытых клеток рядом, чтобы глубина камня была темнее.

uniform sampler2D cell_map : filter_nearest, repeat_disable;
uniform sampler2D heat_map : filter_nearest, repeat_disable;
uniform float solid[16];
uniform float units_per_degree = 64.0;
uniform int fire_kind = 3;

const int REACH = 9;

void fragment() {
	ivec2 size = textureSize(cell_map, 0);
	ivec2 here = ivec2(UV * vec2(size));
	float glow = 0.0;
	float open = 0.0;
	float near = 0.0;
	for (int y = -REACH; y <= REACH; y++) {
		for (int x = -REACH; x <= REACH; x++) {
			float away = float(x * x + y * y);
			ivec2 cell = clamp(here + ivec2(x, y), ivec2(0), size - 1);
			int kind = int(texelFetch(cell_map, cell, 0).r * 255.0 + 0.5);
			float weight = exp(-away * 0.12);
			near += weight;
			open += weight * (1.0 - solid[kind]);
			float fade = max(0.0, 1.0 - sqrt(away) / float(REACH + 1));
			if (kind == fire_kind) {
				glow += fade * fade;
			} else {
				ivec4 bytes = ivec4(texelFetch(heat_map, cell, 0) * 255.0 + 0.5);
				float degrees = float(bytes.r | (bytes.g << 8) | (bytes.b << 16) | (bytes.a << 24))
					/ units_per_degree;
				glow += fade * fade * smoothstep(150.0, 700.0, degrees) * 0.4;
			}
		}
	}
	glow = 1.0 - exp(-glow * 0.05);
	COLOR = vec4(vec3(1.0, 0.55, 0.24) * glow, open / near);
}
