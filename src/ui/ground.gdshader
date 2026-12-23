// The painted ground of the battlefield (src/ui/ground.gd): a skin's tiles
// laid over the terrain grid, with wavy brush edges where two kinds meet.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

const int KINDS = 16;

uniform sampler2DArray tiles : source_color, repeat_enable, filter_linear_mipmap;
// Kind of ground per terrain cell (terrain.gd), in the red channel.
uniform sampler2D kinds : repeat_disable, filter_nearest;
uniform vec2 origin;          // map point of the grid's corner, in map tiles
uniform float cells_per_tile = 2.0;
uniform float tile_span = 8.0;       // map tiles one picture covers
// Per kind: its layer, a height group (edges only blend inside one), and a
// color; alpha 1 repaints the tile in that color, 0 leaves it alone.
uniform int layer_of[KINDS];
uniform int group_of[KINDS];
uniform vec4 tint_of[KINDS] : source_color;
uniform vec4 average_of[KINDS] : source_color;   // the layer's average color
uniform int cliff_layer = 5;

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = NORMAL;
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

int kind_at(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x >= textureSize(kinds, 0).x || c.y >= textureSize(kinds, 0).y) {
		return 0;
	}
	return int(texelFetch(kinds, c, 0).r * 255.0 + 0.5);
}

vec3 paint(vec2 uv, int layer) {
	// Two sizes of the same tile, traded off in patches, hide the repeats.
	vec3 a = texture(tiles, vec3(uv, float(layer))).rgb;
	vec3 b = texture(tiles, vec3(uv * 0.73 + 0.37, float(layer))).rgb;
	return mix(a, b, smoothstep(0.35, 0.65, noise(uv * 1.7)));
}

void fragment() {
	vec3 col;
	if (abs(facing.y) < 0.4) {
		// A cliff face.
		col = paint(vec2(at.x + at.z, -at.y) / tile_span * 1.6, cliff_layer);
		col *= mix(0.72, 1.0, clamp(at.y / 0.9, 0.0, 1.0));
	} else {
		vec2 cell = (at.xz - origin) * cells_per_tile;
		int own = kind_at(ivec2(floor(cell)));
		vec2 wave = vec2(noise(at.xz * 1.3), noise(at.xz * 1.3 + 41.0)) + 0.5 * vec2(noise(at.xz * 3.7), noise(at.xz * 3.7 + 17.0)) - 0.75;
		vec2 p = cell + wave * 1.1 - 0.5;
		ivec2 c = ivec2(floor(p));
		vec2 f = fract(p);
		int near[4];
		float share[4];
		near[0] = kind_at(c);
		near[1] = kind_at(c + ivec2(1, 0));
		near[2] = kind_at(c + ivec2(0, 1));
		near[3] = kind_at(c + ivec2(1, 1));
		share[0] = (1.0 - f.x) * (1.0 - f.y);
		share[1] = f.x * (1.0 - f.y);
		share[2] = (1.0 - f.x) * f.y;
		share[3] = f.x * f.y;
		int kind = own;
		float best = 0.0;
		for (int i = 0; i < 4; i++) {
			// Paint never runs up or down a cliff.
			if (group_of[near[i]] != group_of[own]) {
				near[i] = own;
			}
		}
		for (int i = 0; i < 4; i++) {
			float sum = 0.0;
			for (int j = 0; j < 4; j++) {
				sum += near[j] == near[i] ? share[j] : 0.0;
			}
			if (sum > best) {
				best = sum;
				kind = near[i];
			}
		}
		col = paint(at.xz / tile_span, layer_of[kind]);
		vec4 tint = tint_of[kind];
		col = mix(col, tint.rgb * clamp(col / max(average_of[kind].rgb, vec3(0.01)), 0.0, 1.6), tint.a);
		// A darker line of paint where two colors meet.
		col *= mix(0.84, 1.0, smoothstep(0.5, 0.72, best));
		// Broad, faint patches of light and shade.
		col *= 0.95 + 0.1 * noise(at.xz * 0.11);
	}
	// The lights add up to a little over one; leave white room to show.
	ALBEDO = col * 0.88;
	ROUGHNESS = 1.0;
}
