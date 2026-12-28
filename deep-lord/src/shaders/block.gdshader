shader_type spatial;
// 土块材质:泥面纹理为底,选中黄光集成在本材质内。
// 与旧方案(独立黄罩盒子叠加)不同,这里不新增任何几何面:
// 选中态只是 fragment 里的一次颜色混合,单次绘制、单组面,
// 共面冲突(z-fighting)在物理上不存在。
//
// 关键设计(毕法:"半透明黄膜"的正确配方):
//  1) ALBEDO 永远保留泥纹。选中 = 亮度归一化黄膜 `mix(base, yellowed, α)`:
//     源颜色先按自身亮度归回原纹理亮度,再混合 —— 只偏色、不压暗、不增亮,
//     泥纹明暗对比完好,看起来就像一层半透明黄膜罩在泥面上。
//  2) EMISSION 只做纯暗面补光,输出钳制在低值,绝不抢走纹理的主角位。
//     不启用 render_mode blend_* :那是"第二层面"走管线混合的开关,
//     本方案只有土块自己一组面,fragment 内 mix() 已是同一 alpha 公式。

uniform sampler2D albedo_tex : source_color, filter_linear;
uniform bool dig_selected = false;

// 选中黄光参数
uniform vec4 glow_color : source_color = vec4(1.0, 0.82, 0.08, 1.0);
uniform float glow_mix : hint_range(0.05, 1.0) = 0.35;     // 黄膜浓度(透明黄的不透明度 α)
uniform float glow_strength : hint_range(0.0, 1.0) = 0.15; // 自发光补光强度(有界,留纹理)
uniform float pulse_speed : hint_range(0.0, 8.0) = 2.5;    // 呼吸速度
uniform float pulse_depth : hint_range(0.0, 0.8) = 0.15;   // 呼吸幅度

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	// 底色结构永不改写:未选中 = 纯原材质;选中也只做轻染
	ALBEDO = base;
	if (dig_selected) {
		float pulse = 1.0 - pulse_depth + pulse_depth * (0.5 + 0.5 * sin(TIME * pulse_speed));
		// 1) 黄化但保亮度:黄膜源色按亮度归回原纹理亮度,只偏色不压暗
		vec3 yellowed = base * glow_color.rgb;
		float lum = dot(yellowed, vec3(0.299, 0.587, 0.114));
		float base_lum = dot(base, vec3(0.299, 0.587, 0.114));
		yellowed *= base_lum / max(lum, 0.0001);
		// 2) alpha 合成:透明黄膜按呼吸罩上去,泥纹对比保留
		ALBEDO = mix(base, yellowed, glow_mix * pulse);
		// 3) 纯暗面才有的一点点黄光,输出钳制低值,不抢纹理
		EMISSION = glow_color.rgb * clamp(glow_strength * pulse, 0.0, 0.5);
	}
}