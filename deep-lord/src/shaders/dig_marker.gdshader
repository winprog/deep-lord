shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;

// 待挖标记 shader:通体高亮。
// 极端简单:罩住整块的盒面,每一寸都均匀发黄光,不搞边框/辉光/面朝向特殊。
// 连续选中时相邻盒略有重叠,add 混合让相接处自然更亮,形成不刺眼的格位分隔。
// unshaded + blend_add:自身发光,只往画面加黄,暗地牢里依然清晰。

uniform vec4 glow_color : source_color = vec4(1.0, 0.82, 0.08, 1.0);
uniform float glow_power : hint_range(0.5, 5.0) = 1.9;    // 整体亮度
uniform float glow_alpha : hint_range(0.05, 1.0) = 0.38;  // 加法混合强度
uniform float pulse_speed : hint_range(0.0, 8.0) = 2.5;   // 呼吸速度
uniform float pulse_depth : hint_range(0.0, 0.8) = 0.15;  // 呼吸幅度

void fragment() {
	// 所有选中块 TIME 同步,整片区域一起呼吸
	float pulse = 1.0 - pulse_depth + pulse_depth * (0.5 + 0.5 * sin(TIME * pulse_speed));

	ALBEDO = glow_color.rgb * glow_power * pulse;
	ALPHA = glow_alpha;
}