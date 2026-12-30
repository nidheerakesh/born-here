shader_type spatial;
// Worn ground laid over the grass. UV2.x is the texture layer; UV2.y runs from 0 at the rim to 1 on the path, and small stones and hollows break up the line between.
render_mode depth_draw_never;

uniform sampler2DArray colours : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray bumps : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray finish : filter_linear_mipmap, repeat_enable;
varying flat float layer;

void vertex() {
	layer = round(UV2.x);
}

void fragment() {
	vec3 at = vec3(UV, layer);
	vec3 f = texture(finish, at).rgb;
	float broad = texture(finish, vec3(UV * 0.23, layer)).g;
	float edge = UV2.y + (f.r - 0.8) * 0.5 + (broad - 0.85) * 1.2;
	ALBEDO = COLOR.rgb * texture(colours, at).rgb;
	NORMAL_MAP = vec3(texture(bumps, at).rg, 1.0);
	ROUGHNESS = f.g;
	ALPHA = smoothstep(0.12, 0.85, edge) * smoothstep(0.0, 0.12, UV2.y);
}
