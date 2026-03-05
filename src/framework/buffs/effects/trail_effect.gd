## 残影效果 (Trail Effect)
##
## 在 Buff 持续期间为目标实体创建残影效果。
## [br]Buff 激活时开始产生残影，Buff 结束时自动停止。
## [br][br]
## [b]功能特性：[/b]
## [br]• 根据 Buff 生命周期自动开启/关闭
## [br]• 可配置残影产生频率和存在时间
## [br]• 支持自定义残影颜色
## [br][br]
## [b]使用场景：[/b]
## [br]• 加速 Buff（移速提升时显示残影）
## [br]• 强化 Buff（攻击强化时显示残影）
## [br]• 终极技能（持续时间长的强化状态）
## [br][br]
## [b]配置示例：[/b]
## [codeblock]
## ghost_interval = 0.05      # 每0.05秒产生一个残影
## ghost_lifetime = 0.3       # 每个残影存在0.3秒
## ghost_color = Color(0.6, 0.8, 1.0, 0.6)  # 淡蓝色半透明
## [/codeblock]
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name TrailEffect
extends BuffEffect

## 残影产生间隔（秒）
## [br]越小残影越密集，建议范围：0.04 ~ 0.08
@export var ghost_interval: float = 0.05

## 每个残影的存在时间（秒）
## [br]越长残影消失越慢，建议范围：0.2 ~ 0.4
@export var ghost_lifetime: float = 0.3

## 残影颜色
## [br]默认为淡蓝色半透明
@export var ghost_color: Color = Color(0.6, 0.8, 1.0, 0.6)

## 残影循环是否激活
var _is_active: bool = false

## 目标实体引用
var _target: Node = null


func apply(context: BuffContext) -> void:
	_target = context.target
	
	if not _target:
		push_warning("[TrailEffect] 目标为空，无法创建残影")
		return
	
	# 开始残影循环
	_is_active = true
	_start_trail_loop()


func remove(_context: BuffContext) -> void:
	# 停止残影循环
	_is_active = false
	_target = null


## 开始残影循环
func _start_trail_loop() -> void:
	while _is_active and is_instance_valid(_target):
		_create_ghost()
		await _target.get_tree().create_timer(ghost_interval).timeout


## 创建一个残影
func _create_ghost() -> void:
	if not _target or not is_instance_valid(_target):
		return
	
	# 获取 Visual 节点
	var visual = _target.get_visual() if _target.has_method("get_visual") else null
	if not visual:
		return
	
	# 获取 Sprite 节点
	var sprite: AnimatedSprite2D = visual.get_sprite_node() if visual.has_method("get_sprite_node") else null
	if not sprite:
		return
	
	# 创建临时 Sprite 显示残影
	var ghost := Sprite2D.new()
	
	# 复制当前帧画面
	ghost.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	ghost.flip_h = sprite.flip_h
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	
	# 设置位置：使用角色当前位置
	ghost.global_position = sprite.global_position
	
	# 视觉效果：应用配置的颜色
	ghost.modulate = ghost_color
	
	# 关键修复：使用与 Entity 相同的 z_index 计算公式
	# Entity 使用：z_index = 100 + int(global_position.y)
	# 残影使用：z_index = 100 + int(global_position.y) - 10
	# 减去 10 确保残影始终在角色后面，即使角色向上移动
	var base_z_index: int = 100
	ghost.z_index = base_z_index + int(ghost.global_position.y) - 10
	
	# 使用 z_as_relative = false 让 z_index 相对于场景根节点
	ghost.z_as_relative = false
	
	# 添加到根节点（不跟随目标实体）
	_target.get_tree().root.add_child(ghost)
	
	# 渐隐消失并销毁
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, ghost_lifetime)
	tween.tween_callback(ghost.queue_free)
