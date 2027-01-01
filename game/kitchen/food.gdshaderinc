// Shared by everything edible: noise and the way food browns. `brown` is the simulation's number: 0 raw, 0.5 golden, 1 burnt, 1.7 charcoal.

// The browser's renderer keeps colours as the screen shows them, the other one as amounts of light. The sums here are
// all made with light: `lit` brings a uniform or a picture to that, `shown` goes back. The browser also adds its lights
// up brighter, and pale food would lose all its shape in white, hence CALM.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const float CALM = 0.74;
vec3 lit(vec3 c) { return pow(c, vec3(2.2)); }
vec3 shown(vec3 c) { return pow(max(c, vec3(0.0)), vec3(0.4545)); }
#else
const float CALM = 1.0;
vec3 lit(vec3 c) { return c; }
vec3 shown(vec3 c) { return c; }
#endif

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float noise3(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

// Linear colours: golden, deep brown, black.
vec3 browned(vec3 raw, float b) {
	vec3 gold = vec3(0.72, 0.30, 0.055), deep = vec3(0.17, 0.052, 0.016), coal = vec3(0.011, 0.009, 0.008);
	vec3 c = mix(raw, mix(raw, gold, 0.55) * vec3(1.0, 0.86, 0.62), smoothstep(0.02, 0.35, b));
	c = mix(c, gold, smoothstep(0.25, 0.62, b));
	c = mix(c, deep, smoothstep(0.58, 0.98, b));
	return mix(c, coal, smoothstep(0.95, 1.35, b));
}
