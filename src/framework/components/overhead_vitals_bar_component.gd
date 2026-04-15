## 头顶状态条组件 (Overhead Vitals Bar Component)
## 挂载在实体组件树中，负责实例化统一状态条场景并跟随实体位置。
@tool
class_name OverheadVitalsBarComponent
extends Node

enum SegmentMode {
	## 根据实体类型自动决定分格数（敌人用固定值，其他按每格生命计算）
	AUTO_BY_ENTITY_TYPE,
	## 直接使用 fixed_segment_count
	FIXED_COUNT,
	## 按 hp_per_segment 计算分格数
	HP_PER_SEGMENT,
}

enum ShieldSegmentMode {
	## 根据实体类型自动决定护盾分格数（敌人用固定值，其他按每格护盾计算）
	AUTO_BY_ENTITY_TYPE,
	## 直接使用 shield_fixed_segment_count
	FIXED_COUNT,
	## 按 shield_per_segment 计算护盾分格数
	SHIELD_PER_SEGMENT,
}

const ShieldComponentScript = preload("res://src/framework/components/shield_component.gd")
const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")
const _EditorPreviewScript: GDScript = preload("res://src/framework/components/overhead_vitals_bar_editor_preview.gd")

@export_group("编辑器")
## 仅在编辑器 2D 视口绘制血条占位框（不占位运行、默认不写回 .tscn）；调 bar_offset / bar_size 时可关。
@export var show_editor_bar_preview: bool = true

@export_group("资源")
## 头顶状态条场景（同时包含生命与护盾）
@export var bar_scene: PackedScene = preload("res://src/ui/worldspace_ui/overhead_health_bar/overhead_health_bar.tscn")
## 承载所有头顶条的 UI 根节点路径（相对本组件节点或绝对路径均可）。
## 留空时：先尝试 `current_scene` 下的 `WorldUI/BarsRoot`，否则在 `current_scene` 下创建 `OverheadBarCanvas/BarsRoot`。
@export var bars_root_path: NodePath = NodePath("")

@export_group("布局")
## 状态条锚点（底边中心）相对**实体根节点（Node2D）局部坐标**的偏移；与编辑器绿色预览一致，勿按「世界向量 + global_position」理解。
@export var bar_offset: Vector2 = Vector2(0.0, -56.0)
## 状态条尺寸（宽，高）
@export var bar_size: Vector2 = Vector2(180.0, 52.0)
## 屏幕内时的位置刷新间隔（秒）
@export var onscreen_position_update_interval: float = 0.033
## 屏幕外时的刷新间隔（秒）
@export var offscreen_position_update_interval: float = 0.20
## 屏幕外剔除的边缘冗余（像素）
@export var visibility_margin: float = 80.0

@export_group("分格")
## 生命条分格模式
@export var segment_mode: SegmentMode = SegmentMode.AUTO_BY_ENTITY_TYPE
## 生命条固定分格数（segment_mode = FIXED_COUNT 时生效）
@export var fixed_segment_count: int = 10
## 每格代表生命值（segment_mode = HP_PER_SEGMENT/AUTO 时参与计算）
@export var hp_per_segment: float = 50.0
## 敌人自动模式下生命条分格数
@export var enemy_auto_segments: int = 10

@export_group("护盾分格")
## 护盾条分格模式
@export var shield_segment_mode: ShieldSegmentMode = ShieldSegmentMode.SHIELD_PER_SEGMENT
## 护盾条固定分格数（shield_segment_mode = FIXED_COUNT 时生效）
@export var shield_fixed_segment_count: int = 6
## 每格代表护盾值（shield_segment_mode = SHIELD_PER_SEGMENT/AUTO 时参与计算）
@export var shield_per_segment: float = 50.0
## 敌人自动模式下护盾条分格数
@export var enemy_auto_shield_segments: int = 6

var _entity: Node2D = null
var _health_comp: HealthComponent = null
var _shield_comp: Node = null
var _energy_comp: Node = null
var _bar_instance: Control = null
var _bars_root: Control = null
var _is_runtime_initialized: bool = false
var _bootstrap_retry_timer: float = 0.0
var _bars_root_warning_emitted: bool = false
var _shield_refresh_interval: float = 0.25
var _shield_refresh_timer: float = 0.0
var _position_update_timer: float = 0.0
var _bar_is_visible: bool = true
var _last_shield_current: float = -1.0
var _last_shield_max: float = -1.0
var _last_shield_segment_count: int = -1
var _last_energy_current: float = -1.0
var _last_energy_max: float = -1.0
static var _shared_canvas_layer: CanvasLayer = null
static var _shared_bars_root: Control = null
const OVERHEAD_UI_LAYER: int = 10
const _EDITOR_PREVIEW_META: StringName = &"_overhead_vitals_bar_component"
## 编辑器占位条画在精灵之上：实体场景里 Visual 往往在 Components 之后绘制，挂在 Components 下会被挡住。
const _EDITOR_PREVIEW_Z: int = 64
const _BOOTSTRAP_RETRY_INTERVAL: float = 0.10


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		call_deferred("_ensure_editor_preview_node")


func _ensure_editor_preview_node() -> void:
	if not Engine.is_editor_hint():
		return
	if get_node_or_null("_OverheadBarEditorPreview") != null:
		return
	var entity_root: Node2D = _find_entity()
	if entity_root and entity_root.get_node_or_null("_OverheadBarEditorPreview") != null:
		return
	var preview := Node2D.new()
	preview.name = "_OverheadBarEditorPreview"
	preview.set_script(_EditorPreviewScript)
	preview.set_meta(_EDITOR_PREVIEW_META, self)
	var host: Node = self
	if entity_root:
		host = entity_root
	if host is Node2D:
		(preview as Node2D).z_index = _EDITOR_PREVIEW_Z
	host.add_child(preview)


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_entity = _find_entity()
	if not _entity:
		push_warning("[OverheadVitalsBarComponent] 未找到所属实体")
		return
	set_process(true)
	call_deferred("_try_bootstrap_runtime")


func _try_bootstrap_runtime() -> void:
	if _is_runtime_initialized:
		return
	if not is_instance_valid(_entity):
		return
	if not _entity.has_method("get_component"):
		return
	_health_comp = _entity.get_component(HealthComponent)
	if not _health_comp:
		var fallback_health: Node = _entity.get_node_or_null("HealthComponent")
		if fallback_health is HealthComponent:
			_health_comp = fallback_health as HealthComponent
	if not _health_comp:
		return
	_shield_comp = _entity.get_component(ShieldComponentScript)
	_energy_comp = _entity.get_component(EnergyComponentScript)
	_bars_root = _resolve_bars_root()
	if not _bars_root:
		if not _bars_root_warning_emitted:
			_bars_root_warning_emitted = true
			push_warning("[OverheadVitalsBarComponent] 未找到 BarsRoot，头顶状态条不会显示")
		return
	_create_bar()
	if not is_instance_valid(_bar_instance):
		return
	_bind_signals()
	_is_runtime_initialized = true


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not _is_runtime_initialized:
		_bootstrap_retry_timer -= delta
		if _bootstrap_retry_timer <= 0.0:
			_bootstrap_retry_timer = _BOOTSTRAP_RETRY_INTERVAL
			_try_bootstrap_runtime()
		return
	if not is_instance_valid(_entity) or not is_instance_valid(_bar_instance):
		return

	_update_bar_transform(delta)
	if _shield_comp == null or _energy_comp == null:
		_shield_refresh_timer -= delta
		if _shield_refresh_timer <= 0.0:
			_shield_refresh_timer = _shield_refresh_interval
			_refresh_shield_display()
			_refresh_energy_display()


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	_is_runtime_initialized = false
	_unbind_signals()
	if is_instance_valid(_bar_instance):
		_bar_instance.queue_free()
	_bar_instance = null


func _create_bar() -> void:
	if not bar_scene:
		return
	
	var instance: Control = bar_scene.instantiate() as Control
	if not instance:
		push_warning("[OverheadVitalsBarComponent] bar_scene 不是 Control")
		return
	
	_bars_root.add_child(instance)
	_bar_instance = instance
	_apply_bar_size(_bar_instance)
	
	if _bar_instance.has_method("set_segment_count"):
		_bar_instance.call("set_segment_count", _resolve_segment_count(_health_comp.max_health))
	if _bar_instance.has_method("set_health"):
		_bar_instance.call("set_health", _health_comp.current_health, _health_comp.max_health)
	_shield_refresh_timer = 0.0
	_position_update_timer = 0.0
	_refresh_shield_display()
	_refresh_energy_display()
	if _bar_instance.has_method("snap"):
		_bar_instance.call("snap")


func _bind_signals() -> void:
	if not _entity:
		return
	if _entity.has_signal("health_changed") and not _entity.health_changed.is_connected(_on_entity_health_changed):
		_entity.health_changed.connect(_on_entity_health_changed)
	if _entity.has_signal("shield_changed") and not _entity.shield_changed.is_connected(_on_entity_shield_changed):
		_entity.shield_changed.connect(_on_entity_shield_changed)
	if _entity.has_signal("energy_changed") and not _entity.energy_changed.is_connected(_on_entity_energy_changed):
		_entity.energy_changed.connect(_on_entity_energy_changed)
	if _entity.has_signal("died") and not _entity.died.is_connected(_on_entity_died):
		_entity.died.connect(_on_entity_died)


func _unbind_signals() -> void:
	if not is_instance_valid(_entity):
		return
	if _entity.has_signal("health_changed") and _entity.health_changed.is_connected(_on_entity_health_changed):
		_entity.health_changed.disconnect(_on_entity_health_changed)
	if _entity.has_signal("shield_changed") and _entity.shield_changed.is_connected(_on_entity_shield_changed):
		_entity.shield_changed.disconnect(_on_entity_shield_changed)
	if _entity.has_signal("energy_changed") and _entity.energy_changed.is_connected(_on_entity_energy_changed):
		_entity.energy_changed.disconnect(_on_entity_energy_changed)
	if _entity.has_signal("died") and _entity.died.is_connected(_on_entity_died):
		_entity.died.disconnect(_on_entity_died)


func _on_entity_health_changed(current: float, max_hp: float) -> void:
	if not is_instance_valid(_bar_instance):
		return
	if _bar_instance.has_method("set_segment_count"):
		_bar_instance.call("set_segment_count", _resolve_segment_count(max_hp))
	if _bar_instance.has_method("set_health"):
		_bar_instance.call("set_health", current, max_hp)


func _on_entity_shield_changed(current_shield: float, _max_shield: float) -> void:
	if not is_instance_valid(_bar_instance):
		return
	_update_shield_display(current_shield, _max_shield)


func _on_entity_energy_changed(current_energy: float, max_energy: float) -> void:
	if not is_instance_valid(_bar_instance):
		return
	_update_energy_display(current_energy, max_energy)


func _refresh_shield_display() -> void:
	if not is_instance_valid(_bar_instance):
		return
	if not _bar_instance.has_method("set_shield"):
		return
	if not is_instance_valid(_entity):
		return

	if _shield_comp == null and _entity.has_method("get_component"):
		_shield_comp = _entity.get_component(ShieldComponentScript)
		if _shield_comp == null:
			_shield_comp = _entity.get_node_or_null("ShieldComponent")

	if _shield_comp == null:
		_update_shield_display(0.0, 0.0)
		return

	var current_shield: float = _shield_comp.get_total_current()
	var max_shield: float = _shield_comp.get_total_max()
	_update_shield_display(current_shield, max_shield)


func _refresh_energy_display() -> void:
	if not is_instance_valid(_bar_instance):
		return
	if not _bar_instance.has_method("set_energy"):
		return
	if not is_instance_valid(_entity):
		return

	if _energy_comp == null and _entity.has_method("get_component"):
		_energy_comp = _entity.get_component(EnergyComponentScript)
		if _energy_comp == null:
			_energy_comp = _entity.get_node_or_null("EnergyComponent")

	if _energy_comp == null:
		_update_energy_display(0.0, 0.0)
		return

	var current_energy: float = _energy_comp.get_current_energy()
	var max_energy: float = _energy_comp.get_max_energy()
	_update_energy_display(current_energy, max_energy)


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


func _resolve_shield_segment_count(max_shield: float) -> int:
	var shield_based_count: int = maxi(1, int(ceil(max_shield / maxf(1.0, shield_per_segment))))
	match shield_segment_mode:
		ShieldSegmentMode.FIXED_COUNT:
			return maxi(1, shield_fixed_segment_count)
		ShieldSegmentMode.SHIELD_PER_SEGMENT:
			return shield_based_count
		ShieldSegmentMode.AUTO_BY_ENTITY_TYPE:
			if is_instance_valid(_entity) and _entity is Enemy:
				return maxi(1, enemy_auto_shield_segments)
			return shield_based_count
	return 1


func _apply_shield_segment_count(max_shield: float) -> void:
	if not is_instance_valid(_bar_instance):
		return
	if not _bar_instance.has_method("set_shield_segment_count"):
		return
	var target_count := _resolve_shield_segment_count(max_shield)
	if _last_shield_segment_count == target_count:
		return
	_last_shield_segment_count = target_count
	_bar_instance.call("set_shield_segment_count", target_count)


func _update_shield_display(current_shield: float, max_shield: float) -> void:
	_apply_shield_segment_count(max_shield)
	if not is_instance_valid(_bar_instance):
		return
	if not _bar_instance.has_method("set_shield"):
		return
	if is_equal_approx(_last_shield_current, current_shield) and is_equal_approx(_last_shield_max, max_shield):
		return
	_last_shield_current = current_shield
	_last_shield_max = max_shield
	_bar_instance.call("set_shield", current_shield, max_shield)


func _update_energy_display(current_energy: float, max_energy: float) -> void:
	if not is_instance_valid(_bar_instance):
		return
	if not _bar_instance.has_method("set_energy"):
		return
	if is_equal_approx(_last_energy_current, current_energy) and is_equal_approx(_last_energy_max, max_energy):
		return
	_last_energy_current = current_energy
	_last_energy_max = max_energy
	_bar_instance.call("set_energy", current_energy, max_energy)


func _find_entity() -> Node2D:
	var node: Node = get_parent()
	while node:
		if node is Node2D and node.has_method("get_component") and node.has_signal("health_changed"):
			return node as Node2D
		node = node.get_parent()
	return null


## 与 [method _resolve_bars_root] 中「当前场景 + WorldUI / OverheadBarCanvas」分支一致，供其它头顶世界 UI（如体力弧）复用同一 [member _shared_bars_root]。
static func ensure_shared_bars_root(from_node: Node) -> Control:
	if is_instance_valid(_shared_bars_root):
		return _shared_bars_root
	if from_node == null or not is_instance_valid(from_node):
		return null
	var tree := from_node.get_tree()
	if tree == null:
		return null
	var current_scene := tree.current_scene
	if current_scene == null:
		return null
	var world_bars := current_scene.get_node_or_null("WorldUI/BarsRoot") as Control
	if world_bars:
		_shared_bars_root = world_bars
		return world_bars
	var canvas := current_scene.get_node_or_null("OverheadBarCanvas") as CanvasLayer
	if not canvas:
		canvas = CanvasLayer.new()
		canvas.name = "OverheadBarCanvas"
		# 场景内头顶条应位于战斗HUD之下，避免遮挡底部属性/技能UI。
		canvas.layer = OVERHEAD_UI_LAYER
		current_scene.add_child(canvas)
	elif canvas.layer != OVERHEAD_UI_LAYER:
		canvas.layer = OVERHEAD_UI_LAYER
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


## 将世界坐标映射到承载头顶条的 Viewport 画布像素（与 [method _world_to_screen] 一致）。
static func world_to_screen_for_entity(entity: Node2D, world_pos: Vector2) -> Vector2:
	var viewport: Viewport = null
	if is_instance_valid(entity):
		viewport = entity.get_viewport()
	if viewport == null:
		return world_pos
	return viewport.get_canvas_transform() * world_pos


func _resolve_bars_root() -> Control:
	if is_instance_valid(_shared_bars_root):
		return _shared_bars_root
	
	if not bars_root_path.is_empty():
		var root := get_node_or_null(bars_root_path) as Control
		if root:
			_shared_bars_root = root
			return root
	
	return ensure_shared_bars_root(self)


func _get_bar_world_pos() -> Vector2:
	if _entity:
		# 与编辑器预览一致：bar_offset 为实体根局部空间，经全局变换到世界（勿用 global_position + 向量，否则在缩放/旋转下会偏）
		return _entity.to_global(bar_offset)
	return Vector2.ZERO


func _apply_bar_size(target_bar: Control) -> void:
	target_bar.custom_minimum_size = bar_size
	target_bar.size = bar_size


func _world_to_screen(world_pos: Vector2) -> Vector2:
	if is_instance_valid(_entity):
		return world_to_screen_for_entity(_entity, world_pos)
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return world_pos
	return viewport.get_canvas_transform() * world_pos


func _update_bar_transform(delta: float) -> void:
	# 屏幕内保持每帧跟随，避免实体高速移动时出现“拖拽感”。
	if not _bar_is_visible:
		_position_update_timer -= delta
		if _position_update_timer > 0.0:
			return

	var screen_pos: Vector2 = _world_to_screen(_get_bar_world_pos())
	var viewport := get_viewport()
	var viewport_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(1920.0, 1080.0))
	if viewport:
		viewport_rect = viewport.get_visible_rect()
	var should_show: bool = viewport_rect.grow(visibility_margin).has_point(screen_pos)
	should_show = should_show and _is_visible_by_player_vision()

	if _bar_is_visible != should_show:
		_bar_is_visible = should_show
		_bar_instance.visible = should_show

	if should_show:
		_bar_instance.position = screen_pos - Vector2(_bar_instance.size.x * 0.5, _bar_instance.size.y)
		_position_update_timer = 0.0
	else:
		_position_update_timer = maxf(0.05, offscreen_position_update_interval)


func _is_visible_by_player_vision() -> bool:
	if not is_instance_valid(_entity):
		return false
	if not _entity.is_in_group("enemy"):
		return true
	if not _entity.visible:
		return false
	var tree := get_tree()
	if tree == null:
		return true
	var current_scene := tree.current_scene
	if current_scene == null:
		return true
	if not current_scene.has_method("get_vision_system"):
		return true
	var vision: Node = current_scene.call("get_vision_system") as Node
	if vision == null or not is_instance_valid(vision):
		return true
	if not vision.has_method("is_entity_visible"):
		return true
	return bool(vision.call("is_entity_visible", _entity))
