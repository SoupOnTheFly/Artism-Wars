// Small signs over the troops, in screen pixels and over everything else:
// health bars, rank pips and the sparks of effects, all in one draw.
// Instance data as in troop_sprite.gdshader: [0] the way back to the last
// spot, [1].x the kind (troops.gd MARK_*), [1].y its value.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, depth_draw_never, depth_test_disabled;

uniform float blend = 1.0;
uniform float ui_scale = 1.0;      // screen pixels per interface pixel

varying vec2 spot;                 // interface pixels from the anchor, y down
varying flat vec3 mark;            // kind, value, pixels per tile

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * (1.0 - blend);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	float tile = PROJECTION_MATRIX[0][0] / max(clip.w, 0.001) * VIEWPORT_SIZE.x * 0.5 / ui_scale;
	mark = vec3(MODEL_MATRIX[1].xy, tile);
	vec2 mid = vec2(0.0);
	vec2 half_size = vec2(6.0);
	if (mark.x < 0.5) {            // bar
		half_size = vec2(tile * 0.45 + 2.0, 4.0);
		mid = vec2(0.0, 2.0);
	} else if (mark.x < 1.5) {     // pips
		float pip = max(2.0, tile * 0.09);
		half_size = vec2(pip * (1.2 * mark.y + 1.0), pip * 1.5);
		mid = vec2(0.0, -2.0 * pip);
	} else if (mark.x < 3.5 && mark.x > 2.5) {
		mid = vec2(7.0, 0.0);      // chilled, beside the hasted spark
	} else if (mark.x > 3.5) {
		mid = vec2(0.0, -10.0);    // the special shell
	}
	spot = mid + vec2(VERTEX.x, -VERTEX.y) * 2.0 * half_size;
	clip.xy += vec2(spot.x, -spot.y) * ui_scale * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

float dot_alpha(vec2 p, float r) {
	return 1.0 - smoothstep(r - 0.5, r + 0.5, length(p));
}

void fragment() {
	vec4 c = vec4(0.0);
	if (mark.x < 0.5) {
		float half_w = mark.z * 0.45;
		vec2 p = vec2(spot.x + half_w, spot.y);
		if (p.x >= -1.0 && p.x <= half_w * 2.0 + 1.0 && p.y >= -1.0 && p.y <= 5.0) {
			c = vec4(0.0, 0.0, 0.0, 0.7);
			if (p.x >= 0.0 && p.x <= half_w * 2.0 * mark.y && p.y >= 0.0 && p.y <= 4.0) {
				c = vec4(0.196, 0.804, 0.196, 1.0);
			}
		}
	} else if (mark.x < 1.5) {
		float pip = max(2.0, mark.z * 0.09);
		float x = spot.x / (pip * 2.4) + (mark.y - 1.0) * 0.5;
		float k = clamp(round(x), 0.0, mark.y - 1.0);
		vec2 p = vec2((x - k) * 2.4, spot.y / pip + 2.0);
		c = vec4(1.0, 0.84, 0.25, 1.0 - step(1.0, abs(p.x) + abs(p.y)));
	} else if (mark.x < 2.5) {
		c = vec4(1.0, 0.55, 0.2, dot_alpha(spot, 3.5));
	} else if (mark.x < 3.5) {
		c = vec4(0.6, 0.9, 1.0, dot_alpha(spot - vec2(7.0, 0.0), 3.5));
	} else {
		c = vec4(1.0, 0.27, 0.0, dot_alpha(spot - vec2(0.0, -10.0), 4.0));
	}
	if (c.a <= 0.0) {
		discard;
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
