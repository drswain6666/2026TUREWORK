class_name AbilityWaitVisualEvent
extends AbilityComponent

## 等待表现层触发指定的事件信号
## 相比 exec_delay，这能实现完美的逻辑与表现同步

@export var event_name: String = "impact"
@export var timeout: float = 2.0 # 防止逻辑挂起的安全超时

func _activate(context: AbilityContext):
	var caster = context.caster
	if not caster: return
	
	# 使用 await 等待信号，或者超时退出
	await _wait_for_signal(caster, event_name)

func _wait_for_signal(caster: Entity, target_event: String):
	var state = {"received": false}
	var on_event = func(name: String):
		if name == target_event:
			state.received = true
	
	caster.visual_event.connect(on_event)
	
	# 安全检查：如果超过 timeout 还没收到，就强制继续
	var start_time = Time.get_ticks_msec()
	while not state.received:
		await get_tree().process_frame
		if (Time.get_ticks_msec() - start_time) > timeout * 1000:
			push_warning("AbilityWaitVisualEvent: 等待事件 '%s' 超时！" % target_event)
			break
	
	caster.visual_event.disconnect(on_event)
