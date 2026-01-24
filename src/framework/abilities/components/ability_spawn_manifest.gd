## 技能表现实例生成器 (Ability Spawn Manifest)
## 负责实例化技能的表现层（如投射物、范围特效），并初始化其上下文。
class_name AbilitySpawnManifest
extends AbilityComponent


@export var manifest_scene: PackedScene

## 是否将生成的物体作为实体的子节点
@export var set_as_child: bool = false

##特效的偏移
@export var spawn_offset: Vector2 = Vector2.ZERO

## 视觉同步：等待表现层发出此信号后再生成（为空则立即生成）
@export var wait_for_visual_event: String = ""

## 外部开关控制：由 Ability.manifest_toggle 驱动生成和销毁
@export var use_toggle_control: bool = false

var _current_manifest: AbilityManifest = null
var _last_context: AbilityContext = null

func _activate(context: AbilityContext):
	_last_context = context
	
	if use_toggle_control:
		# 监听开关信号
		var ability = NodeUtils.get_first_parent_of_type(self, Ability)
		if ability and not ability.manifest_toggle_changed.is_connected(_on_toggle_changed):
			ability.manifest_toggle_changed.connect(_on_toggle_changed)
		return

	if manifest_scene == null:
		print("No object scene assigned to SpawnObjectAC.")
		return
	
	if not wait_for_visual_event.is_empty():
		await _wait_for_event(context.caster, wait_for_visual_event)
	
	_do_spawn(context)

func _on_toggle_changed(state: bool):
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
	##告诉编辑器这个节点是个Node2D类型，方便节点识别调用AbilityManifest的方法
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

# “挂起”技能的生成过程，直到施法者的动画播放到了指定的关键帧（事件）后再继续
func _wait_for_event(caster: Entity, event_name: String):
	var state = {"received": false}
	var on_event = func(name: String):
		if name == event_name:
			state.received = true
	
	caster.visual_event.connect(on_event)
	
	# 安全超时 1.0s
	var start_time = Time.get_ticks_msec()
	while not state.received:
		await get_tree().process_frame
		if (Time.get_ticks_msec() - start_time) > 1000:
			break
			
	caster.visual_event.disconnect(on_event)
