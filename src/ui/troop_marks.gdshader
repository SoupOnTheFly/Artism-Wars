// Small signs over the troops, in screen pixels and over everything else:
// health bars and the signs of effects, all in one draw.
// Instance data as in troop_sprite.gdshader: [0] the way back to the last
// spot, [1].x the kind (troops.gd MARK_*), [1].y its value, [1].z the
// color of a health bar.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, depth_draw_never, depth_test_disabled;

uniform float blend = 1.0;
uniform float ui_scale = 1.0;      // screen pixels per interface pixel

uniform vec3 bar_colors[3];        // green, team 0, team 1

varying vec2 spot;                 // interface pixels from the anchor, y down
varying flat int bar;
varying flat vec3 mark;            // kind, value, pixels per tile

const float SIGN = 1.7;            // size of the signs of effects

vec2 sign_spot(float value) {
	return vec2(floor(value / 16.0) * 10.5, -5.5) * SIGN;
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * (1.0 - blend);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	float tile = PROJECTION_MATRIX[0][0] / max(clip.w, 0.001) * VIEWPORT_SIZE.x * 0.5 / ui_scale;
	mark = vec3(MODEL_MATRIX[1].xy, tile);
	bar = int(MODEL_MATRIX[1].z + 0.5);
	vec2 mid = vec2(0.0);
	vec2 half_size = vec2(6.0);
	if (mark.x < 0.5) {            // bar
		half_size = vec2(tile * 0.45 + 2.0, 4.0);
		mid = vec2(0.0, 2.0);
	} else if (mark.x > 3.5) {
		// Signs of effects stand in a row over the health bar.
		mid = sign_spot(mark.y);
		half_size = vec2(SIGN * 5.5);
	} else if (mark.x > 2.5) {
		mid = vec2(7.0, 0.0);      // chilled, beside the hasted spark
	}
	spot = mid + vec2(VERTEX.x, -VERTEX.y) * 2.0 * half_size;
	clip.xy += vec2(spot.x, -spot.y) * ui_scale * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

float dot_alpha(vec2 p, float r) {
	return 1.0 - smoothstep(r - 0.5, r + 0.5, length(p));
}

// The sign of an effect (troops.gd EFFECTS): a shape on a dark spot.
vec4 effect_sign(vec2 p, int kind) {
	float in_sign = 0.0;
	vec3 col = vec3(1.0);
	vec2 a = abs(p);
	if (kind <= 1) {               // shielded, guarded: a shield
		in_sign = step(a.x, 3.2) * step(-3.5, p.y) * step(p.y + a.x * 0.9, 4.0);
		col = kind == 0 ? vec3(0.5, 0.85, 1.0) : vec3(1.0, 0.85, 0.4);
	} else if (kind == 2) {        // poisoned: a drop
		in_sign = max(step(length(p - vec2(0.0, 1.0)), 2.8), step(-4.0, p.y) * step(p.y, 1.0) * step(a.x, (p.y + 4.0) * 0.5));
		col = vec3(0.55, 0.95, 0.3);
	} else if (kind == 3) {        // marked: a ring with a dot
		in_sign = max(step(abs(length(p) - 3.2), 0.9), step(length(p), 1.0));
		col = vec3(1.0, 0.35, 0.3);
	} else if (kind == 4) {        // less armor: a cross
		in_sign = step(abs(a.x - a.y), 1.1) * step(a.x, 3.2);
		col = vec3(1.0, 0.65, 0.25);
	} else if (kind == 5) {        // weaker: an arrow down
		in_sign = max(step(a.x, 1.0) * step(-4.0, p.y) * step(p.y, 0.5), step(0.0, p.y) * step(p.y + a.x, 4.0));
		col = vec3(0.8, 0.55, 1.0);
	} else if (kind == 6) {        // held: bars
		in_sign = step(a.y, 3.2) * step(abs(a.x - 2.0), 0.9);
		col = vec3(0.45, 0.8, 0.4);
	} else if (kind == 7) {        // scared: an exclamation mark
		in_sign = max(step(a.x, 1.1) * step(-4.0, p.y) * step(p.y, 1.2), step(a.x, 1.1) * step(abs(p.y - 3.2), 1.0));
		col = vec3(1.0, 1.0, 0.6);
	} else if (kind == 9) {        // cursed: an eye struck out
		float lid = 3.4 - a.x * a.x * 0.17;
		in_sign = step(a.x, 4.2) * step(a.y, lid) * step(lid - 1.2, a.y);
		in_sign = max(in_sign, step(length(p), 1.3));
		in_sign = max(in_sign, step(abs(p.x - p.y), 0.9) * step(a.x, 3.8));
		col = vec3(0.85, 0.5, 1.0);
	} else if (kind == 10) {       // squeezed: a slice of fruit
		in_sign = step(length(p + vec2(0.0, 2.0)), 5.0) * step(-2.0, p.y);
		in_sign *= max(step(3.6, length(p + vec2(0.0, 2.0))), max(step(a.x, 0.5), step(abs(a.x - (p.y + 2.0)), 0.6)));
		col = vec3(1.0, 0.75, 0.2);
	} else if (kind == 11) {       // charged: a bolt
		in_sign = step(abs(p.x + p.y * 0.35 - (p.y < 0.0 ? 1.2 : -1.2) * 0.8), 1.3) * step(a.y, 4.0);
		in_sign = max(in_sign, step(a.y, 0.8) * step(a.x, 2.8));
		col = vec3(0.5, 0.95, 1.0);
	} else if (kind == 12) {       // a lit fuse: a round bomb with a spark
		in_sign = max(step(length(p - vec2(-0.6, 1.2)), 2.9), step(length(p - vec2(2.6, -3.0)), 1.2));
		in_sign = max(in_sign, step(abs(p.x + p.y - 0.0), 0.7) * step(0.6, p.x) * step(p.x, 2.8));
		col = vec3(1.0, 0.5, 0.2);
	} else if (kind == 13) {       // infected: a hand out of the ground
		in_sign = step(a.x, 2.6) * step(0.0, p.y) * step(p.y, 4.0);
		in_sign = max(in_sign, step(-4.0, p.y) * step(p.y, 0.0) * step(abs(mod(p.x + 2.9, 1.95) - 0.6), 0.6) * step(a.x, 2.9));
		col = vec3(0.6, 0.85, 0.45);
	} else {                       // stunned: a star
		in_sign = step(a.x * a.y, 1.6) * step(max(a.x, a.y), 4.0);
		col = vec3(1.0, 0.9, 0.3);
	}
	return mix(vec4(0.08, 0.08, 0.1, 0.75 * dot_alpha(p, 5.0)), vec4(col, 1.0), in_sign);
}

void fragment() {
	vec4 c = vec4(0.0);
	if (mark.x < 0.5) {
		float half_w = mark.z * 0.45;
		vec2 p = vec2(spot.x + half_w, spot.y);
		if (p.x >= -1.0 && p.x <= half_w * 2.0 + 1.0 && p.y >= -1.0 && p.y <= 5.0) {
			c = vec4(0.0, 0.0, 0.0, 0.7);
			if (p.x >= 0.0 && p.x <= half_w * 2.0 * mark.y && p.y >= 0.0 && p.y <= 4.0) {
				c = vec4(bar_colors[bar], 1.0);
			}
		}
	} else if (mark.x < 2.5) {
		c = vec4(1.0, 0.55, 0.2, dot_alpha(spot, 3.5));
	} else if (mark.x > 3.5) {
		c = effect_sign((spot - sign_spot(mark.y)) / SIGN, int(mod(mark.y, 16.0) + 0.5));
	} else {
		c = vec4(0.6, 0.9, 1.0, dot_alpha(spot - vec2(7.0, 0.0), 3.5));
	}
	if (c.a <= 0.0) {
		discard;
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
