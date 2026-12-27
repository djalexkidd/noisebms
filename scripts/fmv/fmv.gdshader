shader_type canvas_item;

// Planar YUV (BT.601, limited range) of FmvDecoder to RGB
uniform sampler2D plane_y : filter_linear;
uniform sampler2D plane_u : filter_linear;
uniform sampler2D plane_v : filter_linear;

void fragment() {
	float y = 1.164 * (texture(plane_y, UV).r - 0.0625);
	float u = texture(plane_u, UV).r - 0.5;
	float v = texture(plane_v, UV).r - 0.5;
	COLOR = vec4(clamp(vec3(y + 1.596 * v, y - 0.392 * u - 0.813 * v, y + 2.017 * u), 0.0, 1.0), 1.0);
}
