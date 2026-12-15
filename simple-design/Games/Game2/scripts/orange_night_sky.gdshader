shader_type sky;

uniform sampler2D source_panorama : filter_linear, source_color, hint_default_black;
uniform vec3 tint_color : source_color = vec3(1.0, 0.52, 0.18); // Warm harvest orange
uniform float exposure : hint_range(0.0, 3.0) = 0.45;

void sky() {
	vec3 tex = texture(source_panorama, SKY_COORDS).rgb;
	// Convert luminance and apply warm orange tint while keeping stars & moon bright
	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	vec3 colored = mix(tex * tint_color, vec3(lum) * tint_color * 1.4, 0.65);
	COLOR = colored * exposure;
}
