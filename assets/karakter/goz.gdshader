shader_type spatial;
// Göz: doku gri tonlu irisi taşır, iris maskesi ayrı dokuda; iris seçilen renge boyanır.

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D iris_mask : hint_default_black, filter_linear_mipmap;
uniform vec3 iris_color : source_color = vec3(0.17, 0.13, 0.2);

void fragment() {
	vec3 t = texture(tex, UV).rgb;
	float m = texture(iris_mask, UV).r;
	vec3 iris = iris_color * (0.45 + 1.3 * t);
	ALBEDO = mix(t, iris, m);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
