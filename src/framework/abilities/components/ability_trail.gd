## 残影效果组件 (Ability Trail)
##
## 在技能执行期间为施法者生成平滑消失的残影轨迹。
## [br]常用于冲刺、闪现等位移技能，增强速度感。
## [br][br]
## [b]功能特性：[/b]
## [br]• 可配置残影持续时间和间隔
## [br]• 自动复制当前帧画面
## [br]• 渐隐消失效果
## [br]• 浅蓝色虚幻色调
## [br][br]
## [b]配置示例（冲刺残影）：[/b]
## [codeblock]
## duration: 0.25         # 产生残影的总时长
## ghost_interval: 0.05   # 每0.05秒产生一个残影
## ghost_lifetime: 0.3    # 每个残影0.3秒后消失
## [/codeblock]
## [br]
## [b]注意事项：[/b]
## [br]• 施法者需有 Visual 节点
## [br]• Visual 需实现 get_sprite_node() 方法
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTrail
extends AbilityComponent

## 产生残影的总持续时间（秒）。
@export var duration: float = 0.25

## 产生残影的间隔（秒）。
## [br]数值越小残影越密集。
@export var ghost_interval: float = 0.05

## 每个残影的存在时间（秒）。
## [br]残影会在此时间内渐隐消失。
@export var ghost_lifetime: float = 0.3


func _activate(context: AbilityContext) -> void:
	var caster = context.caster
	var visual = caster.get_visual()
	if not visual:
		return
	
	var sprite = visual.get_sprite_node()
	if not sprite:
		return

	var end_time = Time.get_ticks_msec() + (duration * 1000)
	
	while Time.get_ticks_msec() < end_time:
		_create_ghost(caster, sprite)
		await caster.get_tree().create_timer(ghost_interval).timeout


func _create_ghost(caster: Node2D, sprite: AnimatedSprite2D) -> void:
	# 创建临时 Sprite 显示残影
	var ghost = Sprite2D.new()
	
	# 复制当前帧画面
	ghost.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	ghost.global_position = sprite.global_position
	ghost.flip_h = sprite.flip_h
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	
	# 视觉效果：浅蓝色半透明
	ghost.modulate = Color(0.6, 0.8, 1.0, 0.6)
	ghost.z_index = caster.z_index - 1
	
	# 添加到根节点（不跟随施法者）
	caster.get_tree().root.add_child(ghost)
	
	# 渐隐消失并销毁
	var tween = ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, ghost_lifetime)
	tween.tween_callback(ghost.queue_free)
