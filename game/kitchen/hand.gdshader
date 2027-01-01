shader_type spatial;
// The stand-in hand: skin, nails and sleeve from the colours of its points, with a soft warm edge.
#include "food.gdshaderinc"
uniform vec3 skin : source_color = vec3(0.78, 0.55, 0.40);
uniform vec3 cloth : source_color = vec3(0.86, 0.36, 0.22);

// The sleeve runs on past the edge of the picture, also when the hand is far up at the shelf.
void vertex() {
	VERTEX.z += max(VERTEX.z - 0.35, 0.0) * 1.6;
}

void fragment() {
	vec3 own = lit(skin);
	vec3 warm = mix(own, own * vec3(1.05, 0.70, 0.62), COLOR.b * 0.55);
	vec3 nail = mix(own, vec3(1.0, 0.80, 0.74), 0.45);
	vec3 c = mix(mix(warm, nail, COLOR.g), lit(cloth), smoothstep(0.35, 0.65, COLOR.r));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = shown(c * CALM);
	ROUGHNESS = mix(mix(0.52, 0.25, COLOR.g), 0.85, COLOR.r);
	SPECULAR = 0.4;
	EMISSION = shown(c) * CALM * (0.05 + 0.16 * rim) * vec3(1.0, 0.72, 0.6);
}
