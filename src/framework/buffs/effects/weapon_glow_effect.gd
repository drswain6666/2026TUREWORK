## 武器发光 Buff 效果 (Weapon Glow Effect)
##
## 在 Buff 持续期间，让盖伦的武器贴图开启金黄色外发光。
## 依赖：
## - Garen 场景中 `Visual/Weapon` 使用 outline.gdshader 作为 ShaderMaterial，uniform 名为 is_active / outline_color。
class_name WeaponGlowEffect
extends BuffEffect


## 发光颜色（默认金黄色）
@export var glow_color: Color = Color(1.0, 0.9, 0.3, 1.0)


func apply(context: BuffContext) -> void:
	_set_weapon_glow(context, true)


func remove(context: BuffContext) -> void:
	_set_weapon_glow(context, false)


func _set_weapon_glow(context: BuffContext, active: bool) -> void:
	if not context or not context.target:
		return
	
	# 目标应该是 Garen 实体，Visual 节点在其子树中
	var target: Node = context.target
	var visual: Node = target.get_node_or_null("Visual")
	if not visual:
		return
	
	var weapon: Node = visual.get_node_or_null("Weapon")
	if not weapon or not (weapon is Sprite2D):
		return
	
	var mat := (weapon as Sprite2D).material
	if mat and mat is ShaderMaterial:
		(mat as ShaderMaterial).set_shader_parameter("is_active", active)
		if active:
			(mat as ShaderMaterial).set_shader_parameter("outline_color", glow_color)

