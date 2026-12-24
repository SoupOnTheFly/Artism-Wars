// Every troop with the same picture in one draw (src/ui/troops.gd). An
// instance's matrix is not a transform but its data:
//   origin  where the troop stands after this update
//   [0]     from there back to where it stood before
//   [1]     height in tiles, 1 or -1 (facing left), height above the ground
//   [2]     clock when it began to walk (-1: standing) and last struck
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled;

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 grid = vec2(1.0);     // columns, rows (0 walks, 1 strikes)
uniform float aspect = 1.0;        // width of one frame for a height of 1
uniform float blend = 1.0;         // 0 at the last update, 1 when it is reached
uniform float now = 0.0;
uniform float walk_frame_s = 0.16;
uniform float swing_s = 0.36;

void vertex() {
	vec3 size = MODEL_MATRIX[1].xyz;
	vec2 times = MODEL_MATRIX[2].xy;
	vec3 feet = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * (1.0 - blend) + vec3(0.0, size.z, 0.0);
	vec4 at = VIEW_MATRIX * vec4(feet, 1.0);
	at.xy += VERTEX.xy * vec2(aspect, 1.0) * size.x;
	float col = grid.x < 3.0 ? 0.0 : 1.0;   // standing
	float row = 0.0;
	float struck = now - times.y;
	if (grid.y > 1.0 && struck < swing_s) {
		row = 1.0;
		col = clamp(floor(struck / swing_s * grid.x), 0.0, grid.x - 1.0);
	} else if (times.x >= 0.0) {
		float step_no = floor(max(now - times.x, 0.0) / walk_frame_s);
		if (grid.x < 3.0) {
			col = mod(step_no, grid.x);
		} else {
			col = mod(step_no, 4.0);   // 0, 1, 2, 1: step, pass, step, pass
			col = col > 2.5 ? 1.0 : col;
		}
	}
	vec2 uv = vec2(size.y < 0.0 ? 1.0 - UV.x : UV.x, UV.y);
	UV = (vec2(col, row) + uv) / grid;
	VERTEX = at.xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec4 c = texture(picture, UV);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb;
}
