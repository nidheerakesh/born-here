shader_type spatial;
// The town's food models, with cooking on top. Custom data: how cooked, how brown, how wet, a number for its looks.
#include "food.gdshaderinc"

uniform sampler2DArray colours : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray bumps : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray finish : filter_linear_mipmap, repeat_enable;
uniform vec3 cooked : source_color = vec3(1.0);
uniform vec3 plain : source_color = vec3(1.0);
uniform bool painted = false;		// no texture: `plain` is its colour
uniform float grain = 260.0;		// size of the brown spots, per metre
uniform float glow = 0.10;			// light that comes through the flesh
varying flat vec2 kind;
varying flat vec4 state;
varying vec3 at;

void vertex() {
	kind = vec2(round(UV2.x), UV2.y);
	state = INSTANCE_CUSTOM;
	at = VERTEX;
}

void fragment() {
	vec3 c;
	float rough;
	if (painted) {
		c = lit(plain) * COLOR.rgb;
		rough = 0.5;
	} else {
		vec3 uvw = vec3(UV, max(kind.x, 0.0));
		c = COLOR.rgb;
		rough = kind.y;
		if (kind.x >= 0.0) {
			c *= lit(texture(colours, uvw).rgb);
			NORMAL_MAP = vec3(texture(bumps, uvw).rg, 1.0);
			rough = texture(finish, uvw).g;
		}
	}
	float done = clamp(state.x, 0.0, 1.0);
	c *= mix(vec3(1.0), lit(cooked), done);
	float n = noise3((at + state.w * 0.31) * grain) * 0.65 + noise3((at + state.w * 0.77) * grain * 2.7) * 0.35;
	float b = state.y * (0.62 + 0.76 * n);
	c = browned(c, b);
	ALBEDO = shown(c * CALM);
	float shine = state.z * (1.0 - smoothstep(0.75, 1.1, state.y));
	ROUGHNESS = mix(clamp(rough + 0.05, 0.3, 0.9), 0.16, shine * 0.8) + 0.25 * smoothstep(0.9, 1.4, state.y);
	SPECULAR = mix(0.5 + 0.2 * shine, 0.12, smoothstep(0.8, 1.4, state.y));
	EMISSION = shown(c) * CALM * glow * (1.0 - smoothstep(0.6, 1.0, state.y));
}
