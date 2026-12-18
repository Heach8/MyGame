shader_type spatial;
// Ten: tek renk + yüz maskesinden kaş (R), dudak (G) ve yanak pembeliği (B).
// Işık arkadan vurduğunda ten hafif kızarır (ince deri hissi).

uniform vec3 skin_color : source_color = vec3(0.95, 0.79, 0.65);
uniform vec3 brow_color : source_color = vec3(0.25, 0.17, 0.12);
uniform vec3 lip_color : source_color = vec3(0.75, 0.42, 0.4);
uniform sampler2D mask : hint_default_black, filter_linear_mipmap;

void fragment() {
	vec3 m = texture(mask, UV).rgb;
	vec3 c = skin_color;
	c = mix(c, c * vec3(1.0, 0.74, 0.74), m.b * 0.45);
	c = mix(c, lip_color, m.g * 0.45);
	c = mix(c, brow_color, m.r * 0.92);
	ALBEDO = c * 0.93;
	ROUGHNESS = mix(0.58, 0.38, m.g);
	SPECULAR = 0.32;
	RIM = 0.1;
	RIM_TINT = 0.7;
	BACKLIGHT = skin_color * vec3(0.35, 0.12, 0.08);
}
