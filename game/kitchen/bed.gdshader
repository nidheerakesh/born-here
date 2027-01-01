shader_type spatial;
// The body of a potful of grains or flour: one gently domed surface that looks like many grains lying across each other.
#include "food.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.98, 0.95, 0.88);
uniform float grain_mm = 6.0;
uniform float slender = 0.36;	// width of a grain by its length
uniform float brown = 0.0;
uniform float mush = 0.0;		// grains melt into each other
uniform float shine = 0.3;
uniform float dome = 0.006;
varying vec3 at;

void vertex() {
	VERTEX.y += dome * (1.0 - UV.x * UV.x) + (noise2(VERTEX.xz * 5.0) - 0.5) * 0.003 * (1.0 - UV.x);
	at = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), 1.0, length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	vec2 p = at.xz / (grain_mm * 0.001);
	vec2 i = floor(p), f = fract(p);
	float top = 0.0, tone = 0.5;
	vec2 slope = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			for (int k = 0; k < 2; k++) {
				vec2 o = vec2(float(x), float(y)), id = i + o + float(k) * 17.3;
				float h = hash(id), a = h * 6.2832;
				vec2 d = f - o - vec2(hash(id + 1.7), hash(id + 5.1));
				vec2 u = vec2(cos(a), sin(a)), w = vec2(-u.y, u.x);
				vec2 q = vec2(dot(d, u) / 0.62, dot(d, w) / (0.62 * slender));
				float r = dot(q, q);
				float up = (1.0 - r) * 0.5 + h * 0.6;
				if (r < 1.0 && up > top) {
					top = up;
					tone = hash(id + 8.8);
					slope = -(q.x * u / 0.62 + q.y * w * slender / 0.62) * sqrt(max(r, 0.0001));
				}
			}
		}
	}
	float grainy = 1.0 - mush * 0.85;
	vec3 c = lit(colour) * mix(1.0, (0.55 + 0.45 * smoothstep(0.0, 0.7, top)) * (0.92 + 0.10 * tone), grainy);
	float n = noise2(at.xz * 90.0) * 0.6 + noise2(at.xz * 260.0) * 0.4;
	float b = brown * (0.45 + 1.1 * n);
	c = browned(c, b);
	ALBEDO = shown(c * CALM);
	vec3 nn = normalize(vec3(-slope.x * 0.55 * grainy, 1.0, -slope.y * 0.55 * grainy));
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = mix(0.62, 0.24, shine) + 0.3 * smoothstep(0.8, 1.2, brown);
	SPECULAR = mix(0.5, 0.12, smoothstep(0.8, 1.4, brown));
	EMISSION = shown(c) * CALM * 0.08 * (1.0 - smoothstep(0.6, 1.0, brown));
}
