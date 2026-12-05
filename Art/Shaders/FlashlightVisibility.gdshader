shader_type canvas_item;
render_mode unshaded;

uniform vec2 light_origin = vec2(0.0);
uniform vec2 viewport_size = vec2(1280.0, 720.0);
uniform float canvas_scale = 1.0;
uniform float facing = 1.0;
uniform float front_range = 660.0;
uniform float rear_range = 180.0;
uniform float half_height = 300.0;
uniform float vertical_offset = -70.0;
uniform float edge_softness = 0.34;
uniform float darkness = 0.985;
uniform float unlit_darkness = 0.65;
uniform bool light_on = false;

void fragment() {
	vec2 local = (UV * viewport_size - light_origin) / max(canvas_scale, 0.001);
	local.x *= facing;
	float radius_x = (front_range + rear_range) * 0.5;
	float center_x = (front_range - rear_range) * 0.5;
	vec2 ellipse = vec2((local.x - center_x) / radius_x, (local.y - vertical_offset) / half_height);
	float visible_area = 1.0 - smoothstep(1.0 - edge_softness, 1.0, length(ellipse));
	float alpha = light_on ? darkness * (1.0 - visible_area) : unlit_darkness;
	COLOR = vec4(0.0, 0.0, 0.0, alpha);
}
