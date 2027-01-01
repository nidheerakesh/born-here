shader_type spatial;
// A fried egg: the clear white sets, whitens and turns crisp from the edge in; the yolk thickens. COLOR.r marks the yolk,
// UV.x runs from the middle (0) to the edge (1).
render_mode cull_back;
#include "food.gdshaderinc"

varying flat vec4 state;
varying vec3 at;

void vertex() {
	state = INSTANCE_CUSTOM;
	float set = smoothstep(0.03, 0.75, state.x);
	float a = atan(VERTEX.z, VERTEX.x);
	if (COLOR.r < 0.5) {
		float wavy = sin(a * 3.0 + state.w * 20.0) * 0.07 + sin(a * 5.0 + state.w * 47.0) * 0.045 + sin(a * 9.0 + state.w * 91.0) * 0.02 * (1.0 + set);
		VERTEX.xz *= (1.0 + wavy * UV.x) * mix(1.16, 1.0, set);
		VERTEX.y *= mix(0.42, 1.0, set);
		VERTEX.y += set * UV.x * UV.x * 0.0011 * (sin(a * 11.0 + state.w * 60.0) + 0.6);		// the edge lifts and curls
		VERTEX.y += (1.0 - set) * sin(TIME * 5.0 + VERTEX.x * 90.0) * 0.00012;
	} else {
		VERTEX.y -= mix(0.0024, 0.0, set);
		VERTEX.y *= mix(0.94, 1.0, set);
	}
	at = VERTEX;
}

void fragment() {
	float set = smoothstep(0.03, 0.75, state.x), brown = state.y;
	float n = noise2(at.xz * 420.0 + state.w * 50.0) * 0.6 + noise2(at.xz * 1100.0 + state.w * 9.0) * 0.4;
	vec3 c;
	if (COLOR.r > 0.5) {
		c = mix(vec3(1.0, 0.36, 0.008), vec3(1.0, 0.50, 0.075), smoothstep(0.5, 1.4, state.x));
		c = browned(c, max(brown - 0.42, 0.0) * 1.5 * (0.7 + 0.6 * n));
		ROUGHNESS = mix(0.10, 0.34, smoothstep(0.5, 1.4, state.x)) + 0.4 * smoothstep(0.8, 1.2, brown);
		EMISSION = shown(c) * CALM * 0.16 * (1.0 - smoothstep(0.6, 1.0, brown));
		ALPHA = 1.0;
	} else {
		c = mix(vec3(0.86, 0.84, 0.70), vec3(0.985, 0.965, 0.90), set);
		float edge = smoothstep(0.62 - brown * 0.55, 1.03, UV.x + (n - 0.5) * 0.34);
		c = browned(c, brown * (edge * 1.45 + 0.30 * n) + max(brown - 0.75, 0.0) * 1.2);
		ROUGHNESS = mix(0.07, 0.27, set) + 0.45 * smoothstep(0.8, 1.2, brown);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((n - 0.5) * 0.35 * set, 0.0, (noise2(at.zx * 420.0) - 0.5) * 0.35 * set, 0.0)).xyz);
		EMISSION = shown(c) * CALM * 0.10 * set * (1.0 - smoothstep(0.6, 1.0, brown));
		ALPHA = mix(0.34 + 0.20 * UV.x, 1.0, smoothstep(0.02, 0.55, state.x));
	}
	ALBEDO = shown(c * CALM);
	SPECULAR = mix(0.6, 0.12, smoothstep(0.8, 1.4, brown));
}
