shader_type spatial;
// Leaves and grass: both sides are lit the same way, light shines through, and the wind moves them a little.
render_mode cull_disabled;

uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform float sway = 0.03;
uniform float cut = 0.42;

// COLOR.a turns the green: 1 as painted, down to 0.5 towards blue-green, from there to 0 towards gold and then rust.
vec3 turn_hue(vec3 leaf, float a) {
	float cool = a >= 0.5 ? (1.0 - a) * 2.0 : 0.0;
	float warm = a < 0.5 ? (0.5 - a) * 2.0 : 0.0;
	leaf = mix(leaf, leaf.g * vec3(0.17, 0.70, 0.42), cool);
	vec3 autumn = mix(vec3(1.10, 0.80, 0.09), vec3(1.25, 0.40, 0.12), smoothstep(0.5, 1.0, warm));
	return mix(leaf, leaf.g * autumn, min(warm * 1.7, 1.0));
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float high = smoothstep(0.05, 1.5, VERTEX.y);
	float gust = 0.6 + 0.4 * sin(TIME * 0.5 + at.x * 0.05);
	VERTEX.x += sin(TIME * 1.7 + at.x * 1.3 + at.y * 2.1) * sway * high * gust;
	VERTEX.z += cos(TIME * 1.3 + at.z * 1.5 + at.y * 1.7) * sway * high * gust;
}

void fragment() {
	vec4 leaf = UV.x < -0.5 ? vec4(1.0) : texture(sheet, UV);		// petals have no picture, only their own colour
	if (leaf.a < cut) {
		discard;
	}
	leaf.rgb = UV.x < -0.5 ? leaf.rgb : turn_hue(leaf.rgb, COLOR.a);
	ALBEDO = leaf.rgb * COLOR.rgb;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = leaf.rgb * COLOR.rgb * 0.55;
}
