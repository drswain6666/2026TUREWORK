## 位移组件 (Ability Push Back)
##
## 对施法者执行位移效果（冲刺/后退）。
## [br]使用 Tween 平滑移动到目标位置。
## [br][br]
## [b]功能特性：[/b]
## [br]• 支持正向（远离鼠标）或反向（朝向鼠标）位移
## [br]• 可配置位移距离和持续时间
## [br]• 支持频率限制（防止连续触发）
## [br][br]
## [b]位移方向：[/b]
## [br]• revert = false: 远离鼠标（后退）
## [br]• revert = true: 朝向鼠标（冲刺）
## [br][br]
## [b]配置示例（冲刺）：[/b]
## [codeblock]
## push_back_distance: 100.0   # 位移距离
## duration: 0.2               # 位移时间
## revert: true                # 朝向鼠标
## frequency: -1               # 无频率限制
## [/codeblock]
## [br]
## [b]注意事项：[/b]
## [br]• 距离/时间为0时从 [AbilityStats.parameters] 读取
## [br]• 参数键名: push_back_distance, push_back_duration
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityPushBack
extends AbilityComponent

## 位移距离（像素）。
## [br]设置为 0 则从 [member AbilityStats.parameters] 读取。
@export var push_back_distance: float = 0.0

## 位移持续时间（秒）。
## [br]设置为 0 则从 [member AbilityStats.parameters] 读取。
@export var duration: float = 0.0

## 触发频率限制。
## [br]每 N 次调用才真正执行一次，-1 表示无限制。
@export var frequency: float = 3

## 是否反向（朝向鼠标而非远离）。
## [br]• false: 向远离鼠标的方向移动（后退）
## [br]• true: 向鼠标方向移动（冲刺）
@export var revert: bool = false

var push_back_counter: int = 0
var last_activation_time: int = -1


func _activate(context: AbilityContext) -> void:
	if frequency != -1 and Time.get_ticks_msec() - last_activation_time > 1000:
		push_back_counter = 0

	push_back_counter += 1

	if frequency == -1 or push_back_counter >= frequency:
		push_back_counter = 0

		var caster: Node2D = context.caster as Node2D
		if not caster:
			return

		var cam: Camera2D = get_window().get_camera_2d()
		if not cam:
			return

		var start_global: Vector2 = caster.global_position
		var mouse_global: Vector2 = cam.get_global_mouse_position()

		var push_dir: Vector2
		if revert:
			push_dir = (mouse_global - start_global).normalized()
		else:
			push_dir = (start_global - mouse_global).normalized()

		var final_distance: float = push_back_distance
		var final_duration: float = duration

		if context.ability.stats:
			if final_distance <= 0:
				final_distance = context.ability.stats.parameters.get("push_back_distance", 30.0)
			if final_duration <= 0:
				final_duration = context.ability.stats.parameters.get("push_back_duration", 0.1)

		var intended_global: Vector2 = start_global + push_dir * final_distance
		var end_global: Vector2 = intended_global
		if caster is Entity:
			var pf: PathfindingComponent = (caster as Entity).get_component(PathfindingComponent) as PathfindingComponent
			if pf:
				end_global = pf.snap_target_to_navigation_map(intended_global)

		var target_pos: Vector2
		var par: Node = caster.get_parent()
		if par is Node2D:
			target_pos = (par as Node2D).to_local(end_global)
		else:
			target_pos = end_global

		var tween: Tween = create_tween()
		tween.tween_property(caster, "position", target_pos, final_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	
	last_activation_time = Time.get_ticks_msec()
