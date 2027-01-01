shader_type spatial;
// Soft puffs that rise and spread. All the movement is here, so it costs one draw. Custom data: four numbers of chance.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "food.gdshaderinc"

uniform vec4 colour : source_color = vec4(1.0, 1.0, 1.0, 0.5);
uniform float rise = 0.34;
uniform float speed = 0.35;
uniform float wide = 0.06;
varying float fade;
varying flat float seed;

void vertex() {
	vec4 q = INSTANCE_CUSTOM;
	float life = fract(TIME * speed * (0.75 + 0.5 * q.x) + q.y);
	seed = q.z * 40.0 + floor(TIME * speed + q.y);
	vec3 c = vec3((q.z - 0.5) * wide * 1.5, 0.0, (q.w - 0.5) * wide * 1.5);
	c.y += life * rise;
	c.x += sin(life * 5.0 + q.x * 6.28) * 0.022 * life;
	c.z += cos(life * 4.0 + q.w * 6.28) * 0.016 * life;
	float size = mix(0.028, 0.095, life) * (0.8 + 0.5 * q.w);
	vec3 centre = (MODEL_MATRIX * vec4(c, 1.0)).xyz;
	vec3 r = INV_VIEW_MATRIX[0].xyz, u = INV_VIEW_MATRIX[1].xyz;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(centre + (r * VERTEX.x + u * VERTEX.y * 1.25) * size, 1.0)).xyz;
	fade = smoothstep(0.0, 0.18, life) * (1.0 - smoothstep(0.35, 1.0, life));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = noise2(UV * 3.2 + seed) * 0.6 + noise2(UV * 7.0 + seed * 1.7) * 0.4;
	float a = smoothstep(1.0, 0.1, length(p) + (n - 0.5) * 0.7);
	ALBEDO = colour.rgb;
	ALPHA = a * a * fade * colour.a;
}
