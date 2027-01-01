shader_type spatial;
// The light of the gas on the stove round a pot: a soft ring that adds to what is under it. UV.x runs from the middle to the edge.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;

uniform float heat = 0.0;
uniform vec4 colour : source_color = vec4(0.28, 0.52, 1.0, 1.0);

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float flicker = 0.92 + 0.08 * sin(TIME * 23.0) * sin(TIME * 37.0);
	ALBEDO = colour.rgb;
	ALPHA = (1.0 - smoothstep(0.45, 1.0, r)) * heat * flicker;
}
