shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.96, 0.93, 0.85, 1.0);
uniform float outline_enabled = 1.0;
uniform float frame_count = 10.0;
uniform float row_count = 5.0;
uniform float outline_width = 2.0;
uniform bool include_corners = false;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a > 0.1) {
		vec4 base = tex * v_modulate;
		base.rgb = mix(base.rgb, flash_color.rgb, flash_amount);
		COLOR = base;
	} else if (outline_enabled > 0.5 && outline_color.a > 0.01) {
		vec2 px = TEXTURE_PIXEL_SIZE * max(outline_width, 1.0);
		float fc = max(frame_count, 1.0);
		float rc = max(row_count, 1.0);
		int cell_idx = int(floor(UV.x * fc));
		int row_idx = int(floor(UV.y * rc));

		vec2 cardinal[4] = vec2[4](
			vec2(px.x, 0.0),
			vec2(-px.x, 0.0),
			vec2(0.0, px.y),
			vec2(0.0, -px.y)
		);

		float max_a = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 suv = UV + cardinal[i];
			if (suv.x >= 0.0 && suv.x <= 1.0 && suv.y >= 0.0 && suv.y <= 1.0 && int(floor(suv.x * fc)) == cell_idx && int(floor(suv.y * rc)) == row_idx) {
				max_a = max(max_a, texture(TEXTURE, suv).a);
			}
		}

		if (include_corners && max_a <= 0.1) {
			vec2 diagonal[4] = vec2[4](
				vec2(px.x, px.y),
				vec2(-px.x, px.y),
				vec2(px.x, -px.y),
				vec2(-px.x, -px.y)
			);
			for (int i = 0; i < 4; i++) {
				vec2 suv = UV + diagonal[i];
				if (suv.x >= 0.0 && suv.x <= 1.0 && suv.y >= 0.0 && suv.y <= 1.0 && int(floor(suv.x * fc)) == cell_idx && int(floor(suv.y * rc)) == row_idx) {
					max_a = max(max_a, texture(TEXTURE, suv).a);
				}
			}
		}

		if (max_a > 0.1) {
			vec3 out_rgb = mix(outline_color.rgb, flash_color.rgb, flash_amount);
			COLOR = vec4(out_rgb, outline_color.a * v_modulate.a);
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		COLOR = vec4(0.0);
	}
}
