shader_type canvas_item;
render_mode unshaded;
// The Bogbreath drawn over the isle. fog_tex holds one texel per tile (red = fog / 3)
// and is read with linear filtering, so fog blends from tile to tile. Wispy noise,
// scrolled by the wind, breaks the edges up, and like the main game's bogbreath
// shader it thins in chunky pixels with a 2x2 ordered dither, never a soft blur.

uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform vec2 grid_size = vec2(16.0, 12.0);
uniform float tile_px = 48.0;
uniform float pixel = 3.0;               // one art pixel, in screen pixels
uniform vec2 noise_offset = vec2(0.0);   // tiles; the script moves it with the wind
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
	vec2 map_px = grid_size * tile_px;
	vec2 px = floor(UV * map_px / pixel);              // chunky pixel index
	vec2 tiles = (px + 0.5) * pixel / tile_px;         // position in tile units
	float dens = texture(fog_tex, tiles / grid_size).r; // 0..1 (fog / 3)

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
