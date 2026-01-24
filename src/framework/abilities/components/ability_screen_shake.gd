## 屏幕振动组件 (Screen Shake Component)
## 作为一个原子组件挂载在 Ability 节点下，当技能释放时触发屏幕晃动。
class_name ScreenShakeComponent
extends AbilityComponent

@export var strength: float = 5.0
@export var duration: float = 0.2

func _activate(context: AbilityContext) -> void:
	# 校验：屏幕振动仅对玩家生效
	var caster = context.caster
	if not (caster and (caster.is_in_group("player") or caster.name.to_lower().contains("player"))):
		push_warning("[ScreenShakeComponent] 检测到非玩家实体 '%s' 试图触发屏幕振动。该组件仅对角色生效，建议移除以节省开销。" % [caster.name if caster else "Unknown"])
		return
		
	# 寻找场景中的主摄像机
	var cameras = get_tree().get_nodes_in_group("main_camera")
	if cameras.size() > 0:
		var cam = cameras[0]
		if cam.has_method("shake"):
			cam.shake(strength, duration)
