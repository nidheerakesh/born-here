shader_type spatial;
// Still water: two sets of ripples drift across each other, and a pale line laps along the shore. COLOR.r is 0 where it is deep, 1 at the bank.

uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float speed = 1.0;

void fragment() {
	float t = TIME * speed;
	vec2 a = texture(ripples, UV * 1.3 + vec2(0.017, 0.011) * t).rg;
	vec2 b = texture(ripples, UV.yx * 0.7 + vec2(-0.012, 0.015) * t).rg;
	float broken = (a.x + b.y - 1.0) * 0.55;
	float shallow = COLOR.r;
	float line = smoothstep(0.80, 0.88, shallow + broken + 0.035 * sin(t * 0.9 + UV.x * 5.0)) * 0.75;
	float second = smoothstep(0.05, 0.0, abs(shallow + broken * 1.4 - 0.62 - 0.05 * sin(t * 0.6 + UV.y * 4.0))) * 0.28;
	float pale = max(line, second);
	vec3 water = mix(vec3(0.045, 0.27, 0.34), vec3(0.15, 0.47, 0.44), smoothstep(0.0, 0.9, shallow));
	ALBEDO = mix(water, vec3(0.86, 0.95, 0.92), pale);
	NORMAL_MAP = vec3((a + b) * 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = mix(0.07, 0.5, pale);
	SPECULAR = 0.55;
	ALPHA = mix(mix(0.88, 0.55, shallow), 0.9, pale);
}
