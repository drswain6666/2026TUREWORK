## 印记视觉效果 (Mark Visual Effect)
##
## 在目标脚下显示光环，根据堆叠层数变化大小。
## [br]用于印记类 Buff 的视觉反馈。
## [br][br]
## [b]功能特性：[/b]
## [br]• 支持自定义视觉场景
## [br]• 无场景时自动创建占位符
## [br]• 根据堆叠层数缩放
## [br][br]
## [b]缩放公式：[/b]
## [codeblock]
## 最终缩放 = base_scale + (stacks - 1) × scale_per_stack
## [/codeblock]
## [br]
## [b]配置示例（薇恩W印记）：[/b]
## [codeblock]
## visual_scene: 光环场景       # 可选，不配置则使用占位符
## base_scale: 0.5              # 基础缩放
## scale_per_stack: 0.15        # 每层增加15%
## y_offset: 10.0               # 向下偏移10像素
## [/codeblock]
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name MarkVisualEffect
extends BuffEffect

## 视觉场景（光环/圆环）。
## [br]不配置时会自动创建简单占位符。
@export var visual_scene: PackedScene

## 每层增加的缩放。
@export var scale_per_stack: float = 0.15

## 基础缩放。
@export var base_scale: float = 0.5

## 视觉节点的 Y 偏移（正值向下）。
@export var y_offset: float = 10.0

## 当前视觉实例
var _visual_instance: Node2D = null


func apply(context: BuffContext) -> void:
	if not visual_scene:
		_create_placeholder_visual(context)
	else:
		_visual_instance = visual_scene.instantiate() as Node2D
		if _visual_instance and context.target is Node2D:
			context.target.add_child(_visual_instance)
			_visual_instance.position = Vector2(0, y_offset)
	
	_update_visual(context)


func remove(_context: BuffContext) -> void:
	if _visual_instance and is_instance_valid(_visual_instance):
		_visual_instance.queue_free()
		_visual_instance = null


func on_stack_changed(context: BuffContext, _old_stacks: int, _new_stacks: int) -> void:
	_update_visual(context)


func _update_visual(context: BuffContext) -> void:
	if not _visual_instance or not is_instance_valid(_visual_instance):
		return
	
	var stacks := context.stacks
	var final_scale := base_scale + (stacks - 1) * scale_per_stack
	_visual_instance.scale = Vector2(final_scale, final_scale)
	
	if _visual_instance.has_method("set_modulate"):
		var intensity := 0.5 + stacks * 0.15
		_visual_instance.modulate = Color(1.0, 1.0, 1.0, min(intensity, 1.0))


func _create_placeholder_visual(context: BuffContext) -> void:
	if not context.target is Node2D:
		return
	
	var placeholder := Node2D.new()
	placeholder.name = "MarkVisual"
	
	var color_rect := ColorRect.new()
	color_rect.color = Color(0.7, 0.7, 1.0, 0.5)
	color_rect.size = Vector2(30, 30)
	color_rect.position = Vector2(-15, -15)
	placeholder.add_child(color_rect)
	
	context.target.add_child(placeholder)
	placeholder.position = Vector2(0, y_offset)
	_visual_instance = placeholder
