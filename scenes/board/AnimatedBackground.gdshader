shader_type canvas_item;

uniform float pixel_scale = 1.0;

group_uniforms smoke;
uniform float smoke_speed = 2.6;
uniform float smoke_strength = 0.0035;

group_uniforms hanging_photos;
uniform float photos_speed = 1.5;
uniform float photos_strength = 0.0025;

group_uniforms lamp_cone;
uniform vec2 beam_offset = vec2(0.04, -0.08);
uniform float beam_start_x : hint_range(0.0, 0.5) = 0.135;
uniform float beam_start_y : hint_range(0.0, 0.5) = 0.14;
uniform float beam_length : hint_range(0.1, 1.0) = 0.73;
uniform float beam_angle : hint_range(-0.5, 0.5) = 0.20;
uniform float beam_width_top : hint_range(0.02, 0.5) = 0.16;
uniform float beam_width_bottom : hint_range(0.02, 0.8) = 0.42;
uniform float beam_left_extension : hint_range(0.0, 0.2) = 0.065;
uniform float beam_right_trim : hint_range(0.0, 0.2) = 0.05;
uniform float beam_right_top_extension : hint_range(0.0, 0.2) = 0.085;
uniform float beam_bottom_left_shift : hint_range(0.0, 0.2) = 0.045;
uniform float beam_edge_softness : hint_range(0.001, 0.1) = 0.025;

group_uniforms lamp_flicker;
uniform float flicker_intensity : hint_range(0.0, 1.0) = 0.75;
uniform float flicker_cycle_duration : hint_range(3.0, 10.0) = 6.5;
uniform bool shadow_overlay_mode = false;
uniform float shadow_overlay_opacity : hint_range(0.0, 1.0) = 0.44;

void fragment() {
	vec2 uv = UV;
	vec2 texture_size = vec2(textureSize(TEXTURE, 0)) / pixel_scale;

	float smoke_x = smoothstep(0.87, 0.89, uv.x) * (1.0 - smoothstep(0.95, 0.97, uv.x));
	float smoke_y = smoothstep(0.10, 0.14, uv.y) * (1.0 - smoothstep(0.25, 0.29, uv.y));
	float smoke_mask = smoke_x * smoke_y;
	if (smoke_mask > 0.0) {
		float smoke_wave = sin(uv.y * 45.0 + TIME * smoke_speed) * smoke_strength;
		uv.x += smoke_wave * smoke_mask;
	}

	float photos_x = smoothstep(0.40, 0.42, uv.x) * (1.0 - smoothstep(0.83, 0.85, uv.x));
	float photos_y = smoothstep(0.03, 0.05, uv.y) * (1.0 - smoothstep(0.20, 0.22, uv.y));
	float photos_mask = photos_x * photos_y;
	if (photos_mask > 0.0) {
		float pivot = clamp((uv.y - 0.04) / 0.16, 0.0, 1.0);
		float swing = sin(TIME * photos_speed + uv.x * 6.0) * photos_strength * pivot;
		uv.x += swing * photos_mask;
	}

	vec2 final_uv = UV;
	if (smoke_mask > 0.0 || photos_mask > 0.0) {
		final_uv = (floor(uv * texture_size) + 0.5) / texture_size;
	}

	vec4 color = texture(TEXTURE, final_uv);
	vec2 beam_uv = UV - beam_offset;
	float cone_progress_raw = (beam_uv.y - beam_start_y) / max(beam_length, 0.001);
	float cone_progress = clamp(cone_progress_raw, 0.0, 1.0);
	float bottom_shift_fade = smoothstep(0.55, 1.0, cone_progress);
	float cone_center_x = beam_start_x + beam_angle * cone_progress
		- beam_bottom_left_shift * bottom_shift_fade;
	float ellipse_cap = sqrt(max(0.0, 1.0 - pow(2.0 * cone_progress_raw - 1.0, 2.0)));
	float cone_width = mix(beam_width_top, beam_width_bottom, cone_progress) * ellipse_cap;
	float cone_left = cone_center_x - cone_width * 0.5 - beam_left_extension * ellipse_cap;
	float right_top_fade = 1.0 - smoothstep(0.25, 0.65, cone_progress);
	float cone_right = cone_center_x + cone_width * 0.5 - beam_right_trim * ellipse_cap
		+ beam_right_top_extension * right_top_fade * ellipse_cap;
	float cone_x = smoothstep(
		cone_left - beam_edge_softness, cone_left + beam_edge_softness, beam_uv.x
	) * (1.0 - smoothstep(
		cone_right - beam_edge_softness, cone_right + beam_edge_softness, beam_uv.x
	));
	float cone_y = smoothstep(
		beam_start_y, beam_start_y + beam_edge_softness, beam_uv.y
	) * (1.0 - smoothstep(
		beam_start_y + beam_length - beam_edge_softness,
		beam_start_y + beam_length,
		beam_uv.y
	));
	float cone_mask = cone_x * cone_y;

	float lamp_mask = cone_mask;

	float cycle_duration = max(flicker_cycle_duration, 0.1);
	float cycle = mod(TIME, cycle_duration);
	float flicker_start = cycle_duration - 1.7;
	float flash_one = smoothstep(flicker_start, flicker_start + 0.025, cycle)
		* (1.0 - smoothstep(flicker_start + 0.08, flicker_start + 0.11, cycle));
	float flash_two = smoothstep(flicker_start + 0.18, flicker_start + 0.205, cycle)
		* (1.0 - smoothstep(flicker_start + 0.24, flicker_start + 0.27, cycle));
	float flash_three = smoothstep(flicker_start + 0.32, flicker_start + 0.37, cycle)
		* (1.0 - smoothstep(flicker_start + 0.50, flicker_start + 0.56, cycle)) * 0.55;
	float blackout = clamp(flash_one + flash_two + flash_three, 0.0, 1.0);
	vec3 cool_ambient = vec3(0.10, 0.11, 0.14);
	if (shadow_overlay_mode) {
		COLOR = vec4(cool_ambient, lamp_mask * blackout * flicker_intensity * shadow_overlay_opacity);
	} else {
		color.rgb *= mix(vec3(1.0), cool_ambient, lamp_mask * blackout * flicker_intensity);
		COLOR = color;
	}
}
