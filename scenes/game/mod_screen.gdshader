shader_type canvas_item;
// Effects of a modchart over the whole screen: torn blocks (glitch), split colors (chroma), purple tint and negative

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float glitch = 0.0;
uniform float chroma = 0.0;
uniform float tint = 0.0;
uniform float negative = 0.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130) + seed * 0.0137);
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 43.17);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float power = clamp(glitch, 0.0, 1.5);
	// Big blocks, then smaller ones, then thin lines, each moved sideways
	vec2 block = vec2(floor(uv.x * 5.0), floor(uv.y * 9.0));
	if (hash(block + 7.0) < power * 0.55) {
		uv.x += (hash(block + 21.0) - 0.5) * 0.7 * power;
		uv.y += (hash(block + 43.0) - 0.5) * 0.12 * power;
	}
	block = vec2(floor(uv.x * 9.0), floor(uv.y * 34.0));
	float small = hash(block + 91.0);
	if (small < power * 0.6) {
		uv.x += (hash(block + 57.0) - 0.5) * 0.35 * power;
	}
	uv.x += (hash(vec2(3.0, floor(uv.y * 220.0))) - 0.5) * 0.025 * power;
	uv = abs(uv);
	uv = 1.0 - abs(1.0 - uv);
	float split = (chroma * 0.007 + power * 0.02 * small);
	vec3 color = vec3(textureLod(screen, uv + vec2(split, 0.0), 0.0).r, textureLod(screen, uv, 0.0).g, textureLod(screen, uv - vec2(split, 0.0), 0.0).b);
	// A few blocks take wrong colors
	if (hash(block + 133.0) < power * 0.22) {
		color = abs(color - vec3(hash(block + 1.0), hash(block + 2.0), hash(block + 3.0)));
	}
	color = mix(color, color * vec3(1.0, 0.45, 1.1) + vec3(0.12, 0.0, 0.14), clamp(tint, 0.0, 1.0));
	// All or nothing: halfway, a negative is a plain gray
	if (negative >= 0.5) {
		color = 1.0 - color;
	}
	COLOR = vec4(color, 1.0);
}
