shader_type spatial;
// The town's shared material. UV2.x is the texture layer; below 0 there is no texture: -1 painted, -2 bare metal, and UV2.y is the roughness.

uniform sampler2DArray colours : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray bumps : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray finish : filter_linear_mipmap, repeat_enable;		// red: hollows, green: roughness, blue: metal
varying flat vec2 kind;

void vertex() {
	kind = vec2(round(UV2.x), UV2.y);
}

void fragment() {
	vec3 at = vec3(UV, max(kind.x, 0.0));
	vec3 f = texture(finish, at).rgb;
	if (kind.x < 0.0) {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = kind.y;
		METALLIC = kind.x < -1.5 ? 1.0 : 0.0;
	} else {
		ALBEDO = COLOR.rgb * texture(colours, at).rgb;
		NORMAL_MAP = vec3(texture(bumps, at).rg, 1.0);
		ROUGHNESS = f.g;
		METALLIC = f.b;
		AO = f.r;
		AO_LIGHT_AFFECT = 0.35;
	}
}
