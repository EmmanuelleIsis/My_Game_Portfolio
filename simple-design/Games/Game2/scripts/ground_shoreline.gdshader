shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D ground_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform float texture_tiling : hint_range(1.0, 200.0) = 60.0;

uniform vec3 dry_sand_tint : source_color = vec3(1.25, 1.12, 0.92);
uniform vec3 wet_sand_tint : source_color = vec3(0.45, 0.40, 0.36);

uniform float beach_start_x : hint_range(-200.0, 200.0) = 15.0;
uniform float coastline_wiggle : hint_range(0.0, 60.0) = 25.0;
uniform float curve_frequency : hint_range(0.005, 0.2) = 0.04;

varying vec2 v_local_xz;

float get_shore_distance(vec2 xz) {
	float big_bays = sin(xz.y * curve_frequency) * coastline_wiggle;
	float medium_coves = cos(xz.y * (curve_frequency * 2.3) + 1.2) * (coastline_wiggle * 0.45);
	return xz.x - (beach_start_x + big_bays + medium_coves);
}

void vertex() {
	// Ground stays completely flat (Y = 0) — zero terrain distortion
	v_local_xz = VERTEX.xz;
}

void fragment() {
	vec3 tex_color = texture(ground_texture, UV * texture_tiling).rgb;
	
	// Per-pixel curved shoreline sand transition
	float dist_past_shore = get_shore_distance(v_local_xz);
	
	float sand_blend = smoothstep(-3.0, 3.0, dist_past_shore);
	float wet_blend = smoothstep(2.0, 10.0, dist_past_shore);
	
	vec3 final_col = mix(tex_color, tex_color * dry_sand_tint, sand_blend);
	final_col = mix(final_col, tex_color * wet_sand_tint, wet_blend);
	
	ALBEDO = final_col;
	ROUGHNESS = mix(0.92, 0.30, wet_blend);
}
