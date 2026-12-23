shader_type canvas_item;
uniform float fade;

void fragment() {
	vec2 p = floor(UV * 48.0);
	float grain = fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.545);
	COLOR.a *= step(fade, grain);
}
