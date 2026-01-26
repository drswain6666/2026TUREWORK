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
## [br]• 开关模式：由 [member Ability.manifest_toggle] 控制生成/销毁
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

## 生成位置偏移（相对于施法者）。
@export var spawn_offset: Vector2 = Vector2.ZERO

## 等待的视觉事件名称。
## [br]如果设置，会等待施法者触发该事件后再生成。
## [br]用于同步攻击动画和特效生成。
@export var wait_for_visual_event: String = ""

## 是否使用开关控制模式。
## [br]开启后由 [member Ability.manifest_toggle] 驱动生成和销毁。
## [br]适用于持续性技能（如盖伦E旋转）。
@export var use_toggle_control: bool = false

var _current_manifest: AbilityManifest = null
var _last_context: AbilityContext = null


func _activate(context: AbilityContext) -> void:
	_last_context = context
	
	if use_toggle_control:
		# 监听开关信号
		var ability = NodeUtils.get_first_parent_of_type(self, Ability)
		if ability and not ability.manifest_toggle_changed.is_connected(_on_toggle_changed):
			ability.manifest_toggle_changed.connect(_on_toggle_changed)
		return

	if manifest_scene == null:
		push_warning("[AbilitySpawnManifest] No manifest_scene assigned")
		return
	
	if not wait_for_visual_event.is_empty():
		await _wait_for_event(context.caster, wait_for_visual_event)
	
	_do_spawn(context)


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
	else:
		var root = get_tree().get_root()
		ability_manifest.position = caster.position
		root.add_child(ability_manifest)

	ability_manifest.position += spawn_offset
	ability_manifest.activate(context)
	return ability_manifest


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
