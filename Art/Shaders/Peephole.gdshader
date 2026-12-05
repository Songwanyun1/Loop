shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.72, 0.81, 0.70, 1.0);
uniform float radius : hint_range(0.1, 0.5) = 0.48;
uniform float feather : hint_range(0.001, 0.1) = 0.015;

void fragment() {
	vec4 view = texture(TEXTURE, UV);
	view.rgb *= tint.rgb;
	view.a *= tint.a * (1.0 - smoothstep(radius - feather, radius + feather, length(UV - vec2(0.5))));
	COLOR = view;
}
