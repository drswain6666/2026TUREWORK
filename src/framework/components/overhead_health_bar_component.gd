## 头顶血条组件 (Overhead Health Bar Component)
## 挂载在实体组件树中，负责实例化统一血条场景并跟随实体位置。
class_name OverheadHealthBarComponent
extends Node

enum SegmentMode {
	AUTO_BY_ENTITY_TYPE,
	FIXED_COUNT,
	HP_PER_SEGMENT,
}

@export_group("资源")
@export var bar_scene: PackedScene = preload("res://src/ui/worldspace_ui/overhead_health_bar/overhead_health_bar.tscn")
@export var bars_root_path: NodePath = NodePath("/root/PlayScene/WorldUI/BarsRoot")

@export_group("布局")
@export var bar_offset: Vector2 = Vector2(0.0, -56.0)
@export var bar_size: Vector2 = Vector2(180.0, 20.0)

@export_group("分格")
@export var segment_mode: SegmentMode = SegmentMode.AUTO_BY_ENTITY_TYPE
@export var fixed_segment_count: int = 10
@export var hp_per_segment: float = 50.0
@export var enemy_auto_segments: int = 10

var _entity: Node2D = null
var _health_comp: HealthComponent = null
var _bar_instance: Control = null
var _bars_root: Control = null
static var _shared_canvas_layer: CanvasLayer = null
static var _shared_bars_root: Control = null


func _ready() -> void:
	_entity = _find_entity()
	if not _entity:
		push_warning("[OverheadHealthBarComponent] 未找到所属实体")
		return
	
	if not _entity.has_method("get_component"):
		return
	
	_health_comp = _entity.get_component(HealthComponent)
	if not _health_comp:
		return
	
	_bars_root = _resolve_bars_root()
	if not _bars_root:
		push_warning("[OverheadHealthBarComponent] 未找到 BarsRoot，头顶血条不会显示")
		return
	
	_create_bar()
	_bind_signals()
	set_process(true)


func _process(_delta: float) -> void:
	if not is_instance_valid(_entity) or not is_instance_valid(_bar_instance):
		return
	
	var screen_pos: Vector2 = _world_to_screen(_get_bar_world_pos())
	_bar_instance.position = screen_pos - Vector2(_bar_instance.size.x * 0.5, _bar_instance.size.y)


func _exit_tree() -> void:
	_unbind_signals()
	if is_instance_valid(_bar_instance):
		_bar_instance.queue_free()
	_bar_instance = null


func _create_bar() -> void:
	if not bar_scene:
		return
	
	var instance: Control = bar_scene.instantiate() as Control
	if not instance:
		push_warning("[OverheadHealthBarComponent] bar_scene 不是 Control")
		return
	
	_bars_root.add_child(instance)
	_bar_instance = instance
	_apply_bar_size(_bar_instance)
	
	if _bar_instance.has_method("set_segment_count"):
		_bar_instance.call("set_segment_count", _resolve_segment_count(_health_comp.max_health))
	if _bar_instance.has_method("set_health"):
		_bar_instance.call("set_health", _health_comp.current_health, _health_comp.max_health)
	if _bar_instance.has_method("snap"):
		_bar_instance.call("snap")


func _bind_signals() -> void:
	if not _entity:
		return
	if _entity.has_signal("health_changed") and not _entity.health_changed.is_connected(_on_entity_health_changed):
		_entity.health_changed.connect(_on_entity_health_changed)
	if _entity.has_signal("died") and not _entity.died.is_connected(_on_entity_died):
		_entity.died.connect(_on_entity_died)


func _unbind_signals() -> void:
	if not is_instance_valid(_entity):
		return
	if _entity.has_signal("health_changed") and _entity.health_changed.is_connected(_on_entity_health_changed):
		_entity.health_changed.disconnect(_on_entity_health_changed)
	if _entity.has_signal("died") and _entity.died.is_connected(_on_entity_died):
		_entity.died.disconnect(_on_entity_died)


func _on_entity_health_changed(current: float, max_hp: float) -> void:
	if not is_instance_valid(_bar_instance):
		return
	if _bar_instance.has_method("set_segment_count"):
		_bar_instance.call("set_segment_count", _resolve_segment_count(max_hp))
	if _bar_instance.has_method("set_health"):
		_bar_instance.call("set_health", current, max_hp)


func _on_entity_died(_dead_entity: Node) -> void:
	if is_instance_valid(_bar_instance):
		_bar_instance.queue_free()
		_bar_instance = null
	set_process(false)


func _resolve_segment_count(max_hp: float) -> int:
	var hp_based_count: int = maxi(1, int(ceil(max_hp / maxf(1.0, hp_per_segment))))
	match segment_mode:
		SegmentMode.FIXED_COUNT:
			return maxi(1, fixed_segment_count)
		SegmentMode.HP_PER_SEGMENT:
			return hp_based_count
		SegmentMode.AUTO_BY_ENTITY_TYPE:
			# health_changed 信号可能在实体销毁边界触发，先做实例有效性保护。
			if is_instance_valid(_entity) and _entity is Enemy:
				return maxi(1, enemy_auto_segments)
			return hp_based_count
	return 1


func _find_entity() -> Node2D:
	var node: Node = get_parent()
	while node:
		if node is Node2D and node.has_method("get_component") and node.has_signal("health_changed"):
			return node as Node2D
		node = node.get_parent()
	return null


func _resolve_bars_root() -> Control:
	if is_instance_valid(_shared_bars_root):
		return _shared_bars_root
	
	var root := get_node_or_null(bars_root_path) as Control
	if root:
		_shared_bars_root = root
		return root
	
	var current_scene := get_tree().current_scene
	if current_scene:
		var canvas := current_scene.get_node_or_null("OverheadBarCanvas") as CanvasLayer
		if not canvas:
			canvas = CanvasLayer.new()
			canvas.name = "OverheadBarCanvas"
			canvas.layer = 80
			current_scene.add_child(canvas)
		
		var bars := canvas.get_node_or_null("BarsRoot") as Control
		if not bars:
			bars = Control.new()
			bars.name = "BarsRoot"
			bars.set_anchors_preset(Control.PRESET_FULL_RECT)
			bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
			canvas.add_child(bars)
		
		_shared_canvas_layer = canvas
		_shared_bars_root = bars
		return bars
	
	return null


func _get_bar_world_pos() -> Vector2:
	if _entity:
		return _entity.global_position + bar_offset
	return Vector2.ZERO


func _apply_bar_size(target_bar: Control) -> void:
	target_bar.custom_minimum_size = bar_size
	target_bar.size = bar_size


func _world_to_screen(world_pos: Vector2) -> Vector2:
	var viewport := get_viewport()
	if not viewport:
		return world_pos
	return viewport.get_canvas_transform() * world_pos
