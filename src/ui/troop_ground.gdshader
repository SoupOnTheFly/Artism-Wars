// Flat marks under the troops, all in one draw: the team ring at their
// feet, or the edge of an aura. Instance data as in troop_sprite.gdshader:
// [0] the way back to the last spot, [1].x the width in tiles.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, depth_draw_never;

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform bool thin = false;         // an aura's edge instead of the picture
uniform float blend = 1.0;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * (1.0 - blend);
	at += VERTEX * MODEL_MATRIX[1].x;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	if (thin) {
		float r = length(UV - 0.5) * 2.0;
		float px = fwidth(r);
		ALBEDO = COLOR.rgb;
		ALPHA = COLOR.a * (1.0 - smoothstep(px * 0.4, px * 1.1, abs(r - 1.0 + 1.5 * px)));
	} else {
		vec4 c = texture(picture, UV);
		ALBEDO = c.rgb * COLOR.rgb;
		ALPHA = c.a * COLOR.a;
	}
}
