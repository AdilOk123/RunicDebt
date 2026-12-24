shader_type canvas_item;
// Превращает номер материала (порядок как в sim/cell_grid.gd) в цвет.

const vec3 COLORS[7] = {
	vec3(0.07, 0.08, 0.11), vec3(0.36, 0.38, 0.42), vec3(0.45, 0.28, 0.15), vec3(1.0, 0.55, 0.1),
	vec3(0.16, 0.42, 0.85), vec3(0.7, 0.9, 1.0), vec3(0.62, 0.66, 0.72)
};

void fragment() {
	int kind = int(texture(TEXTURE, UV).r * 255.0 + 0.5);
	COLOR = vec4(COLORS[clamp(kind, 0, 6)], 1.0);
}
