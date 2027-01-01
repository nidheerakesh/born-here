shader_type spatial;
// Water, milk, oil, soup and porridge in a vessel, as one round surface. UV.x runs from the middle (0) to the wall (1).
render_mode cull_back;
#include "food.gdshaderinc"

uniform vec4 colour : source_color = vec4(0.7, 0.85, 0.9, 0.4);
uniform float boil = 0.0;		// 0 still, 0.3 simmers, 1 rolls
uniform float thick = 0.0;		// 0 water, 1 porridge
uniform float oil = 0.0;		// share of the surface that is oil: 1 is a film of oil alone
uniform float shimmer = 0.0;	// hot oil
uniform float turned = 0.0;		// how far the spoon has turned it
uniform float setting = 0.0;	// egg in milk that becomes firm
varying vec3 at;

// Bubbles that grow and burst: height, and how close to a rim.
vec2 bubbles(vec2 p, float cell, float speed, float big) {
	vec2 q = p / cell, i = floor(q), f = fract(q);
	vec2 best = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y)), id = i + o;
			float h = hash(id), clock = TIME * speed * (0.7 + 0.6 * h) + h * 7.0, life = fract(clock);
			float seed = hash(id + floor(clock) * 3.7);
			vec2 c = o + 0.25 + 0.5 * vec2(seed, hash(id.yx + floor(clock) * 1.9)) - f;
			float r = big * (0.35 + 0.65 * seed) * smoothstep(0.0, 0.55, life) * step(life, 0.93);
			float d = length(c) / max(r, 0.001);
			if (d < 1.0) {
				float up = sqrt(1.0 - d * d) * r;
				if (up > best.x) {
					best = vec2(up, smoothstep(0.62, 0.98, d));
				}
			}
		}
	}
	return best;
}

float waves(vec2 p) {
	float t = TIME;
	float calm = noise2(p * 34.0 + t * 0.25) * 0.35;
	float hot = noise2(p * 60.0 + vec2(t * 2.1, -t * 1.6)) + noise2(p * 110.0 - vec2(t * 3.0, t * 2.2)) * 0.5;
	return calm + hot * boil * mix(3.2, 1.0, thick);
}

void vertex() {
	float a = turned, s = sin(a), c = cos(a);
	at = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), 1.0, length(MODEL_MATRIX[2].xyz));
	float h = waves(mat2(vec2(c, s), vec2(-s, c)) * at.xz) - 0.3;
	VERTEX.y += h * 0.0016 * (1.0 - UV.x * 0.4) * (0.15 + boil) * mix(1.0, 0.8, thick);
}

void fragment() {
	float a = turned, sn = sin(a), cs = cos(a);
	vec2 p = mat2(vec2(cs, sn), vec2(-sn, cs)) * at.xz;
	float e = 0.0012;
	float h0 = waves(p), hx = waves(p + vec2(e, 0)), hz = waves(p + vec2(0, e));
	vec3 n = vec3(-(hx - h0), 0.0, -(hz - h0)) * (0.35 + 0.9 * boil) + vec3(0, 1, 0) * (1.6 + thick);
	vec3 c = lit(colour.rgb);
	float alpha = colour.a;
	float foam = 0.0;
	if (boil > 0.02) {
		vec2 b1 = bubbles(p, mix(0.012, 0.034, thick), mix(2.6, 0.75, thick), 0.46 * smoothstep(0.0, 0.35, boil));
		vec2 b2 = bubbles(p + 0.37, mix(0.007, 0.021, thick), mix(3.4, 1.0, thick), 0.44 * smoothstep(0.1, 0.8, boil));
		vec2 b = b1.x > b2.x ? b1 : b2;
		n.xz += (vec2(dFdx(b.x), dFdy(b.x))) * mix(4.0, 5.5, thick);
		c *= 1.0 - thick * (0.22 * b.y - 0.05 * step(0.001, b.x));
		foam = b.y * mix(0.26, 0.10, thick) + step(0.001, b.x) * mix(0.10, 0.03, thick);
	}
	// round drops of oil on top
	if (oil > 0.0 && oil < 1.0) {
		vec2 q = p * 85.0, i = floor(q), f = fract(q);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 o = vec2(float(x), float(y));
				float s = hash(i + o + 3.3);
				float d = length(o + 0.2 + 0.6 * vec2(s, hash((i + o).yx)) - f) / (0.18 + 0.34 * s);
				float in_drop = (1.0 - smoothstep(0.82, 1.0, d)) * step(1.0 - oil * 1.3, hash(i + o + 9.1));
				c = mix(c, mix(c, vec3(0.86, 0.42, 0.04), 0.5), in_drop * 0.8);
				c += vec3(0.25, 0.14, 0.03) * in_drop * smoothstep(0.65, 0.95, d);
				alpha = max(alpha, in_drop * 0.55);
			}
		}
	}
	if (oil >= 1.0) {
		float w = noise2(p * 95.0 + TIME * vec2(0.8, -0.5) * (0.2 + shimmer * 3.0));
		n.xz += (vec2(noise2(p * 95.0 + e * 95.0 + TIME * vec2(0.8, -0.5) * (0.2 + shimmer * 3.0)) - w)) * shimmer * 9.0;
		c += vec3(0.30, 0.20, 0.05) * smoothstep(0.62, 0.9, w) * shimmer * colour.g;
	}
	float wall = smoothstep(0.90, 1.0, UV.x);
	// Clear water shows itself by a light edge and by glints that wander, as thick food does not.
	float clear = (1.0 - smoothstep(0.35, 0.8, colour.a)) * (1.0 - thick) * step(oil, 0.99);
	c = mix(c, mix(c * 0.72 + 0.02, vec3(0.93, 0.98, 1.0), clear), wall * mix(0.6, 0.75, clear));
	float glint = smoothstep(0.60, 0.78, noise2(p * vec2(46.0, 78.0) + vec2(TIME * 0.22, -TIME * 0.16)) * 0.62 + noise2(p * 120.0 - TIME * 0.3) * 0.38) * clear;
	c = mix(c, vec3(0.95, 0.99, 1.0), glint * 0.7);
	c = mix(c, vec3(0.97, 0.96, 0.92), clamp(foam, 0.0, 0.8) * (1.0 - thick * 0.5));
	ALBEDO = shown(c * CALM);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n), 0.0)).xyz);
	ROUGHNESS = mix(mix(0.05, 0.24, thick), 0.35, setting);
	SPECULAR = 0.55;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALPHA = clamp(alpha + rim * 0.35 + foam * 0.5 + wall * mix(0.12, 0.55, clear) + glint * 0.35, 0.0, 1.0) * (1.0 - smoothstep(0.985, 1.0, UV.x) * step(oil, 1.5) * 0.5);
	EMISSION = shown(c) * CALM * 0.06 * colour.a;
}
