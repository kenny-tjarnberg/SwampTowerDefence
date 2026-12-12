shader_type canvas_item;
render_mode unshaded;
// The Bogbreath drawn over the isle, in the 2.5D isometric view. fog_tex holds one
// texel per tile (red = fog / 3) and is read with linear filtering, so fog blends
// from tile to tile. Each screen pixel is turned back into a grid position
// (64x32 diamonds, as scripts/core/iso.gd) to look its fog up. Wispy noise,
// scrolled by the wind, breaks the edges up, and like the main game's bogbreath
// shader it thins in chunky pixels with a 2x2 ordered dither, never a soft blur.

uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform vec2 grid_size = vec2(16.0, 12.0);
uniform vec2 rect_origin = vec2(0.0);   // this rect's top-left in the map's local space
uniform vec2 rect_size = vec2(896.0, 464.0);
uniform vec2 tile_size = vec2(64.0, 32.0);
uniform float pixel = 3.0;               // one art pixel, in screen pixels
uniform vec2 noise_offset = vec2(0.0);   // in noise units; the script moves it with the wind
uniform vec4 fog_color : source_color = vec4(0.70, 0.76, 0.68, 1.0);
uniform vec4 fog_shade : source_color = vec4(0.46, 0.53, 0.47, 1.0);
uniform float max_alpha = 0.93;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.03 + 17.0) * 0.30 + vnoise(p * 4.1 + 41.0) * 0.15;
}

void fragment() {
	vec2 local = UV * rect_size + rect_origin;
	vec2 px = floor(local / pixel);                     // chunky pixel index
	vec2 lp = (px + 0.5) * pixel;                       // its middle, map-local
	float a_ = lp.x / (tile_size.x * 0.5);
	float b_ = lp.y / (tile_size.y * 0.5);
	vec2 grid = vec2(a_ + b_, b_ - a_) * 0.5;           // grid position in tiles
	float dens = texture(fog_tex, grid / grid_size).r;  // 0..1 (fog / 3)
	// fade out just past the edge of the map
	float edge = min(min(grid.x, grid.y), min(grid_size.x - grid.x, grid_size.y - grid.y));
	dens *= smoothstep(-0.6, 0.2, edge);
	vec2 tiles = lp / 48.0;                             // noise runs in screen space

	float t = TIME;
	float n = fbm(tiles * 0.8 - noise_offset + vec2(t * 0.04, t * 0.025));
	float n2 = fbm(tiles * 1.7 - noise_offset * 1.3 + vec2(-t * 0.03, t * 0.05));

	// thin fog shows as wisps, thick fog is nearly solid
	// wisps only where there is some fog: a clear tile stays fully clear
	float a = dens * 1.05 + (n - 0.5) * 0.55 * min(dens * 4.0, 1.0) * (1.0 - dens * 0.6);
	a = clamp(a, 0.0, 1.0);

	// 4 steps of alpha, dithered between steps in 2x2 chunky pixels
	ivec2 p = ivec2(px) & ivec2(1);
	float bayer = (float((p.x * 2 + p.y * 3) & 3) + 0.5) / 4.0;
	float a4 = a * 4.0;
	float stepped = (floor(a4) + step(bayer, fract(a4))) / 4.0;

	vec3 col = mix(fog_shade.rgb, fog_color.rgb, smoothstep(0.3, 0.75, n2 * 0.6 + dens * 0.5));
	COLOR = vec4(col, stepped * max_alpha);
}
