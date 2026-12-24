shader_type canvas_item;
render_mode unshaded;

uniform vec2 panel_size;
varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 p = floor(local / 3.0);
	vec2 e = floor(min(local, panel_size - local) / 3.0);
	float edge = min(min(e.x, e.y), e.x + e.y - 4.0);
	float y = local.y / max(panel_size.y, 1.0);
	float check = mod(p.x + p.y, 2.0);
	vec3 ink = vec3(.067, .047, .118);
	vec3 bronze = vec3(.64, .302, .208);
	vec3 gold = vec3(1., .698, .303);
	vec3 light = vec3(1., .9, .61);
	// Dither between four bands of twilight, leaving the reading area quiet.
	float band = floor(y * 3.0 + check * .42) / 3.0;
	vec3 c = mix(vec3(.202,.146,.244), vec3(.105,.091,.168), band);
	if (edge < 10.0 && check == 0.0) {
		c += vec3(.042,.019,.025);
	}
	if (edge < 5.0) c = vec3(.38,.211,.262);
	if (edge < 4.0) c = ink;
	if (edge < 3.0) c = bronze;
	if (edge < 2.0) c = y < .5 ? gold : mix(bronze, gold, .56);
	if (edge < 1.0) c = ink;
	// Corner stones, with a one-pixel glint on the upper facet.
	float stone = abs(e.x-5.0) + abs(e.y-5.0);
	if (stone <= 4.0) c = ink;
	if (stone <= 3.0) c = gold;
	if (stone <= 2.0) c = bronze;
	if (stone <= 1.0) c = vec3(.97,.32,.21);
	if (stone == 0.0) c = light;
	if (edge < 0.0) discard;
	COLOR.rgb = c;
}
