shader_type canvas_item;

## 历史路径名保留，供仍指向本文件的 ShaderMaterial 加载；**不做 UV 扭曲**。
## 换弹时武器旋转由 [member EntityVisual.reload_weapon_spin_radians_per_second] 在脚本中叠加角度，与此着色器无关。
void fragment() {
	COLOR = texture(TEXTURE, UV);
}
