shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.28, 0.16, 0.09);
uniform vec3 deep_color : source_color = vec3(0.05, 0.03, 0.07);
uniform vec3 crest_color : source_color = vec3(0.75, 0.45, 0.22);

uniform float roughness : hint_range(0.0, 1.0) = 0.12;
uniform float alpha : hint_range(0.0, 1.0) = 0.88;

uniform float wave_speed : hint_range(0.0, 5.0) = 1.6;
uniform float wave_height : hint_range(0.0, 2.0) = 0.18;
uniform float wave_frequency : hint_range(0.1, 10.0) = 1.2;

varying float v_wave_crest;

void vertex() {
	float t = TIME * wave_speed;
	float wave1 = sin(VERTEX.x * wave_frequency + t) * cos(VERTEX.z * wave_frequency + t * 0.8);
	float wave2 = sin((VERTEX.x - VERTEX.z) * (wave_frequency * 1.5) - t * 1.1);
	float combined = (wave1 + wave2) * 0.5;
	
	VERTEX.y += combined * wave_height;
	v_wave_crest = clamp(combined * 0.5 + 0.5, 0.0, 1.0);
}

void fragment() {
	// Procedural animated ripples (no heavy texture lookups needed!)
	float ripple1 = sin(UV.x * 35.0 + TIME * 1.5) * cos(UV.y * 35.0 - TIME * 1.2);
	float ripple2 = sin((UV.x + UV.y) * 50.0 - TIME * 2.0);
	float ripple = (ripple1 + ripple2) * 0.25 + 0.5;
	
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 base_water = mix(deep_color, shallow_color, fresnel);
	vec3 final_color = mix(base_water, crest_color, pow(v_wave_crest, 2.5) * 0.75 + ripple * 0.15);
	
	ALBEDO = final_color;
	ROUGHNESS = roughness;
	ALPHA = alpha;
}
