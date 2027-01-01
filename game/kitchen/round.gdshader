shader_type spatial;
// Flat rounds: omelette, pancake, flatbread, dough. Custom data as in food.gdshader.
#include "food.gdshaderinc"

uniform vec3 colour : source_color = vec3(1.0, 0.82, 0.36);
uniform float puffed = 0.0;
varying flat vec4 state;
varying vec3 at;

void vertex() {
	state = INSTANCE_CUSTOM;
	float a = atan(VERTEX.z, VERTEX.x);
	VERTEX.xz *= 1.0 + (sin(a * 3.0 + state.w * 9.0) * 0.035 + sin(a * 7.0 + state.w * 31.0) * 0.015) * UV.x;
	VERTEX.y += (noise2(VERTEX.xz * 75.0 + state.w * 40.0) - 0.4) * 0.0035 * puffed * (1.0 - UV.x);
	at = VERTEX;
}

void fragment() {
	float n = noise2(at.xz * 120.0 + state.w * 70.0) * 0.55 + noise2(at.xz * 330.0) * 0.45;
	float spots = smoothstep(0.52, 0.78, noise2(at.xz * 150.0 + state.w * 13.0));
	vec3 c = lit(colour) * (0.94 + 0.1 * n) * mix(vec3(1.0), vec3(1.0, 0.95, 0.82), state.x * 0.6);
	c = browned(c, state.y * (0.35 + 0.35 * n + 0.75 * spots + 0.35 * smoothstep(0.8, 1.0, UV.x)));
	ALBEDO = shown(c * CALM);
	float e = 0.0016;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(noise2(at.xz * 120.0) - noise2((at.xz + vec2(e, 0)) * 120.0), 0.0, noise2(at.xz * 120.0) - noise2((at.xz + vec2(0, e)) * 120.0), 0.0)).xyz * 1.2);
	ROUGHNESS = mix(0.2, 0.55, smoothstep(0.1, 0.8, state.x)) - state.z * 0.15 + 0.3 * smoothstep(0.8, 1.2, state.y);
	EMISSION = shown(c) * CALM * 0.08 * (1.0 - smoothstep(0.6, 1.0, state.y));
}
