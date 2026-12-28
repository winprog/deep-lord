shader_type spatial;
// 土块材质:泥面纹理为底,选中黄光集成在本材质内。
// 与旧方案(独立黄罩盒子叠加)不同,这里不新增任何几何面:
// 选中态只是 fragment 里的一次颜色混合,单次绘制、单组面,
// 共面冲突(z-fighting)在物理上不存在。

uniform sampler2D albedo_tex : source_color, filter_linear;
uniform bool dig_selected = false;

// 选中黄光参数(复用旧 dig_marker 的观感旋钮,值域沿用)
uniform vec4 glow_color : source_color = vec4(1.0, 0.82, 0.08, 1.0);
uniform float glow_power : hint_range(0.5, 5.0) = 1.9;   // 黄光整体亮度
uniform float glow_mix : hint_range(0.05, 1.0) = 0.55;   // 黄光混入泥面的强度
uniform float pulse_speed : hint_range(0.0, 8.0) = 2.5;  // 呼吸速度
uniform float pulse_depth : hint_range(0.0, 0.8) = 0.15; // 呼吸幅度

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	ALBEDO = base;
	if (dig_selected) {
		float pulse = 1.0 - pulse_depth + pulse_depth * (0.5 + 0.5 * sin(TIME * pulse_speed));
		// 黄光按呼吸强度渗入泥色,再整体提亮,暗地牢里依然明显
		ALBEDO = (base * (1.0 - glow_mix * pulse) + glow_color.rgb * glow_mix * pulse) * glow_power;
		// 自发光:侧面(立面)不直接受光也照样发黄,弥补旧方案的"立面无高光"
		EMISSION = glow_color.rgb * glow_power * pulse;
	}
}