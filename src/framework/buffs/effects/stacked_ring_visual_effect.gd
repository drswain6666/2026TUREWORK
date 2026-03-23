## 堆叠环形视觉效果 (Stacked Ring Visual Effect)
##
## 在目标脚下显示多层环形光环，每层独立渲染且尺寸递增。
## [br]专为薇恩W等堆叠印记设计，提供直观的层数反馈。
## [br][br]
## [b]功能特性：[/b]
## [br]• 每增加一层堆叠创建一个新环
## [br]• 每个环独立存在，尺寸递增
## [br]• 支持自定义环形场景资源
## [br]• 堆叠减少时自动移除对应的环
## [br][br]
## [b]尺寸计算公式：[/b]
## [codeblock]
## 第N层环的缩放 = base_scale + (N - 1) × scale_increment
## 例：base_scale=0.8, scale_increment=0.3
##   - 第1层: 0.8
##   - 第2层: 1.1
##   - 第3层: 1.4
## [/codeblock]
## [br]
## [b]配置示例（薇恩W）：[/b]
## [codeblock]
## ring_scene: preload("res://path/to/ring.tscn")
## base_scale: 0.8              # 第一个环的基础大小
## scale_increment: 0.3         # 每层增加30%
## y_offset: 0.0                # 脚底位置
## ring_spacing: 2.0            # 环之间的间距（像素）
## [/codeblock]
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name StackedRingVisualEffect
extends BuffEffect

## 环形视觉场景（粒子特效/精灵）。
## [br]必须配置，否则使用占位符圆环。
@export var ring_scene: PackedScene

## 第一个环的基础缩放。
@export var base_scale: float = 0.8

## 每层增加的缩放量。
@export var scale_increment: float = 0.3

## 视觉节点的 Y 偏移（正值向下，负值向上）。
@export var y_offset: float = 0.0

## 环之间的间距（像素）。
## [br]用于稍微错开环的位置，避免完全重叠。
@export var ring_spacing: float = 2.0

## 环的颜色调制（如果支持）。
@export var ring_color: Color = Color(0.7, 0.7, 1.0, 0.8)

## 俯视角透视压缩比例（Y轴缩放）
## [br]设置为 0.35 以匹配阴影系统的透视效果
@export var perspective_ratio: float = 0.35

## 容器节点，用于存放所有环
var _container: Node2D = null

## 当前所有环的实例数组
var _ring_instances: Array[Node2D] = []


func apply(context: BuffContext) -> void:
	if not context.target is Node2D:
		push_warning("[StackedRingVisualEffect] 目标不是 Node2D，无法添加视觉效果")
		return
	
	# 创建容器节点
	_container = Node2D.new()
	_container.name = "StackedRingContainer"
	context.target.add_child(_container)
	_container.position = Vector2(0, y_offset)
	
	# 根据初始堆叠数创建环
	for i in range(context.stacks):
		_add_ring(i + 1)


func remove(_context: BuffContext) -> void:
	# 清理所有环
	for ring in _ring_instances:
		if is_instance_valid(ring):
			ring.queue_free()
	_ring_instances.clear()
	
	# 清理容器
	if _container and is_instance_valid(_container):
		_container.queue_free()
		_container = null


func on_stack_changed(_context: BuffContext, old_stacks: int, new_stacks: int) -> void:
	if new_stacks > old_stacks:
		# 堆叠增加：添加新环
		for i in range(old_stacks + 1, new_stacks + 1):
			_add_ring(i)
	elif new_stacks < old_stacks:
		# 堆叠减少：移除最外层的环
		var rings_to_remove := old_stacks - new_stacks
		for i in range(rings_to_remove):
			_remove_last_ring()


## 添加一个新环
## @param stack_level 堆叠层数（1-based）
func _add_ring(stack_level: int) -> void:
	if not _container or not is_instance_valid(_container):
		# Buff 切换/移除边界帧里可能触发延后回调，容器失效时静默跳过。
		return
	
	var ring: Node2D = null
	
	if ring_scene:
		ring = ring_scene.instantiate() as Node2D
	else:
		ring = _create_placeholder_ring()
	
	if not ring:
		push_warning("[StackedRingVisualEffect] 无法创建环实例")
		return
	
	# 计算该层的缩放（应用俯视角透视压缩）
	var scale_value := base_scale + (stack_level - 1) * scale_increment
	ring.scale = Vector2(scale_value, scale_value * perspective_ratio)
	
	# 稍微错开位置，形成视觉层次感
	var offset := (stack_level - 1) * ring_spacing
	ring.position = Vector2(0, offset)
	
	# 应用颜色调制（Sprite2D / Node2D 等 CanvasItem）
	if ring is CanvasItem:
		(ring as CanvasItem).modulate = ring_color
	
	# 添加到容器并记录
	_container.add_child(ring)
	_ring_instances.append(ring)


## 移除最后添加的环
func _remove_last_ring() -> void:
	if _ring_instances.is_empty():
		return
	
	var last_ring: Node2D = _ring_instances.pop_back()
	if is_instance_valid(last_ring):
		last_ring.queue_free()


## 创建占位符环形（当没有配置 ring_scene 时使用）
func _create_placeholder_ring() -> Node2D:
	var ring_node := Node2D.new()
	ring_node.name = "PlaceholderRing"
	
	# 创建一个简单的圆形环
	var circle := Line2D.new()
	circle.width = 2.0
	circle.default_color = ring_color
	
	# 生成圆形的点
	var point_count := 32
	var radius := 20.0
	for i in range(point_count + 1):
		var angle := (i * TAU) / point_count
		var point := Vector2(cos(angle), sin(angle)) * radius
		circle.add_point(point)
	
	ring_node.add_child(circle)
	return ring_node
