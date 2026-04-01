## 表现层生成器 (Ability Spawn Manifest)
##
## 负责实例化技能的表现层（如投射物、范围特效），并初始化其上下文。
## [br]是连接技能逻辑和视觉表现的核心组件。
## [br][br]
## [b]功能特性：[/b]
## [br]• 实例化 [AbilityManifest] 场景
## [br]• 支持生成偏移和父节点设置
## [br]• 支持等待动画事件后再生成
## [br]• 支持开关控制模式（持续性技能）
## [br][br]
## [b]生成模式：[/b]
## [br]• 默认模式：激活时立即生成
## [br]• 持续时间模式：自动管理生命周期，根据持续时间自动生成和销毁
## [br][br]
## [b]配置示例（投射物技能）：[/b]
## [codeblock]
## manifest_scene: 投射物场景
## set_as_child: false          # 生成到场景根节点
## spawn_offset: Vector2(0, 0)  # 无偏移
## [/codeblock]
## [br]
## [b]配置示例（近战斩击）：[/b]
## [codeblock]
## manifest_scene: 斩击特效场景
## set_as_child: true                    # 跟随施法者
## wait_for_visual_event: "attack_hit"   # 等待攻击动画帧
## [/codeblock]
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilitySpawnManifest
extends AbilityComponent

## 要生成的表现层场景。
## [br]必须是继承自 [AbilityManifest] 的场景。
@export var manifest_scene: PackedScene

## 是否将生成的物体作为施法者的子节点。
## [br]• true: 跟随施法者移动（适合近战特效）
## [br]• false: 独立于施法者（适合投射物）
@export var set_as_child: bool = false

## 生成位置偏移（**世界坐标系**下叠加在发射点上）。
## [br]发射点默认取施法者 [method Entity.get_projectile_spawn_global_position]（有 [Visual/Weapon] 时用武器世界坐标，否则用实体根）。
@export var spawn_offset: Vector2 = Vector2.ZERO

## 等待的视觉事件名称。
## [br]如果设置，会等待施法者触发该事件后再生成。
## [br]用于同步攻击动画和特效生成。
@export var wait_for_visual_event: String = ""

## 是否使用开关控制模式。
## [br]开启后自动管理表现层的生命周期，根据持续时间自动生成和销毁。
## [br]适用于持续性技能（如盖伦E旋转）。
## [br]持续时间会自动从技能配置或其他组件获取。
@export var use_toggle_control: bool = false

## 表现层持续时间（秒）。
## [br]仅在 use_toggle_control = true 时生效。
## [br]如果技能配置中有 duration 参数，会优先使用配置值。
## [br]如果同技能下有 AbilityHitboxToggle（周期性模式），会使用其 total_duration。
## [br]此值仅作为备用。
@export var duration: float = 3.0

var _current_manifest: AbilityManifest = null
var _last_context: AbilityContext = null


func _activate(context: AbilityContext) -> void:
	_last_context = context
	
	if use_toggle_control:
		# 自动管理生命周期
		_activate_with_duration(context)
		return

	if manifest_scene == null:
		push_warning("[AbilitySpawnManifest] No manifest_scene assigned")
		return
	
	if not wait_for_visual_event.is_empty():
		await _wait_for_event(context.caster, wait_for_visual_event)
	
	_do_spawn(context)


## 使用持续时间模式：自动生成和销毁
func _activate_with_duration(context: AbilityContext) -> void:
	if manifest_scene == null:
		push_warning("[AbilitySpawnManifest] No manifest_scene assigned")
		return
	
	# 获取实际持续时间
	var actual_duration = _get_duration(context)
	
	# 立即生成表现层
	_current_manifest = _do_spawn(context)
	
	# 等待持续时间后销毁
	if actual_duration > 0:
		# 有明确持续时间，等待时间结束
		await get_tree().create_timer(actual_duration, false).timeout
		
		# 销毁表现层（如果还存在）
		if _current_manifest != null and is_instance_valid(_current_manifest):
			if _current_manifest.has_method("deactivate"):
				_current_manifest.deactivate()
			else:
				_current_manifest.queue_free()
			_current_manifest = null
	else:
		# 没有明确持续时间，等待 Manifest 自行销毁（如动画结束时 queue_free 的表现场景）
		# 定期检查 Manifest 是否还存在
		while _current_manifest != null and is_instance_valid(_current_manifest):
			await get_tree().process_frame
		_current_manifest = null
	
	# 通知技能结束（用于延迟冷却时间）
	if context.ability:
		context.ability.finish()


## 获取持续时间（优先级：配置参数 > 其他组件 > 默认值）
func _get_duration(context: AbilityContext) -> float:
	# 1. 优先从 AbilityStats.parameters 读取
	if context.ability and context.ability.stats:
		var params = context.ability.stats.parameters
		if params.has("duration"):
			return params["duration"]

	# 2. 检查 Manifest 场景路径：路径含 slash/projectile 时视为即时表现，不等待 duration
	# 这些场景通常在动画结束时自行销毁，不需要等待固定的 duration
	if manifest_scene:
		var scene_path = manifest_scene.resource_path
		# 检查是否是即时技能类型（会在动画结束时自行销毁）
		if "slash" in scene_path.to_lower() or "projectile" in scene_path.to_lower():
			return 0.0  # 不等待 duration，让 Manifest 自行销毁
	
	# 3. 使用默认值
	return duration


## 已废弃：开关控制模式（保留以兼容旧代码）
func _on_toggle_changed(state: bool) -> void:
	if state:
		if _current_manifest == null:
			_current_manifest = _do_spawn(_last_context)
	else:
		if _current_manifest != null:
			if _current_manifest.has_method("deactivate"):
				_current_manifest.deactivate()
			else:
				_current_manifest.queue_free()
			_current_manifest = null


func _do_spawn(context: AbilityContext) -> AbilityManifest:
	var ability_manifest = manifest_scene.instantiate() as AbilityManifest
	var caster = context.caster

	if set_as_child:
		caster.add_child(ability_manifest)
		ability_manifest.position = spawn_offset
	else:
		var tree: SceneTree = get_tree()
		var parent_node: Node = tree.current_scene if tree.current_scene != null else tree.root
		parent_node.add_child(ability_manifest)
		var spawn_global: Vector2 = _resolve_spawn_global_position(caster)
		ability_manifest.global_position = spawn_global + spawn_offset

	ability_manifest.activate(context)
	return ability_manifest


func _resolve_spawn_global_position(caster: Node) -> Vector2:
	if caster is Entity:
		return (caster as Entity).get_projectile_spawn_global_position()
	if caster is Node2D:
		return (caster as Node2D).global_position
	return Vector2.ZERO


## 等待施法者触发指定视觉事件
func _wait_for_event(caster: Node, event_name: String) -> void:
	var state = {"received": false}
	var on_event = func(evt_name: String):
		if evt_name == event_name:
			state.received = true
	
	caster.visual_event.connect(on_event)
	
	# 安全超时 1.0s
	var start_time = Time.get_ticks_msec()
	while not state.received:
		await get_tree().process_frame
		if (Time.get_ticks_msec() - start_time) > 1000:
			break
			
	caster.visual_event.disconnect(on_event)
