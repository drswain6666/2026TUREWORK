## 战斗 / 操控域事件总线（技能施放、角色就绪、生命与能量、选敌、震屏等）
extends Node

## 请求升级技能（来自技能栏 UI）
@warning_ignore("unused_signal")
signal request_upgrade_skill(entity: Node, skill_id: StringName)
## 请求打开 3 选 1 属性界面（来自 HUD 头像区）
@warning_ignore("unused_signal")
signal request_attribute_select(entity: Node)
## 统一战斗意图入口（玩家输入、UI、AI 统一提交）
@warning_ignore("unused_signal")
signal combat_intent_submitted(intent: CombatIntent)
@warning_ignore("unused_signal")
signal combat_intent_rejected(actor_id: int, reason: int, intent_kind: int, source: int)

## 角色准备就绪
@warning_ignore("unused_signal")
signal character_ready(character: Node)

## 角色生命值变化
@warning_ignore("unused_signal")
signal character_health_changed(current_health: float, max_health: float)
## 角色能量值变化
@warning_ignore("unused_signal")
signal character_energy_changed(entity: Node, current_energy: float, max_energy: float)
## 角色能量耗尽
@warning_ignore("unused_signal")
signal character_energy_empty()
## 角色能量回满
@warning_ignore("unused_signal")
signal character_energy_full()

## 请求屏幕震动
@warning_ignore("unused_signal")
signal screen_shake(strength: float, duration: float)

## 实体被选中（用于查看信息）
@warning_ignore("unused_signal")
signal entity_selected(entity: Node)

## 取消实体选中
@warning_ignore("unused_signal")
signal entity_deselected()

## 敌方单位死亡（用于内嵌被动等）；[param killed_by_basic_attack] 表示最后一击是否来自击杀者的普攻技能。
@warning_ignore("unused_signal")
signal enemy_slain(victim: Node, killer: Node, killed_by_basic_attack: bool)

## 战斗内通用飘字（如弹匣道具备弹变化）；由 [BattleHUD] 订阅并调用 [FloatText.show_with_style]。
@warning_ignore("unused_signal")
signal combat_ui_float_text(world_position: Vector2, message: String, style_id: FloatTextStyleTypes.Id)

## 跟随相机 zoom 增量（与 [Camera2D.zoom] 一致：加负值拉远）；由表现层桥接累加到本地玩家镜头。
@warning_ignore("unused_signal")
signal follow_camera_zoom_delta(entity_instance_id: int, delta: float)


func emit_request_upgrade_skill(entity: Node, skill_id: StringName) -> void:
	if entity == null or skill_id.is_empty():
		push_warning("[CombatEventBus] request_upgrade_skill ignored: invalid entity or skill_id")
		return
	request_upgrade_skill.emit(entity, skill_id)


func emit_request_attribute_select(entity: Node) -> void:
	if entity == null:
		push_warning("[CombatEventBus] request_attribute_select ignored: entity is null")
		return
	request_attribute_select.emit(entity)


func emit_character_ready(character: Node) -> void:
	if character == null:
		push_warning("[CombatEventBus] character_ready ignored: character is null")
		return
	character_ready.emit(character)


func emit_character_health_changed(current_health: float, max_health: float) -> void:
	if max_health < 0.0:
		push_warning("[CombatEventBus] character_health_changed ignored: max_health < 0")
		return
	character_health_changed.emit(current_health, max_health)


func emit_character_energy_changed(entity: Node, current_energy: float, max_energy: float) -> void:
	if entity == null:
		push_warning("[CombatEventBus] character_energy_changed ignored: entity is null")
		return
	character_energy_changed.emit(entity, current_energy, max_energy)


func emit_character_energy_empty() -> void:
	character_energy_empty.emit()


func emit_character_energy_full() -> void:
	character_energy_full.emit()


func emit_screen_shake(strength: float, duration: float) -> void:
	if duration <= 0.0 or strength <= 0.0:
		return
	screen_shake.emit(strength, duration)


func emit_entity_selected(entity: Node) -> void:
	if entity == null:
		push_warning("[CombatEventBus] entity_selected ignored: entity is null")
		return
	entity_selected.emit(entity)


func emit_entity_deselected() -> void:
	entity_deselected.emit()


func emit_enemy_slain(victim: Node, killer: Node, killed_by_basic_attack: bool) -> void:
	if victim == null or killer == null:
		push_warning("[CombatEventBus] enemy_slain ignored: victim or killer is null")
		return
	enemy_slain.emit(victim, killer, killed_by_basic_attack)


func emit_combat_ui_float_text(world_position: Vector2, message: String, style_id: FloatTextStyleTypes.Id) -> void:
	if message.is_empty():
		return
	combat_ui_float_text.emit(world_position, message, style_id)


func emit_follow_camera_zoom_delta(entity_instance_id: int, delta: float) -> void:
	if entity_instance_id == 0:
		push_warning("[CombatEventBus] follow_camera_zoom_delta ignored: invalid instance id")
		return
	if delta == 0.0:
		return
	follow_camera_zoom_delta.emit(entity_instance_id, delta)


func emit_combat_intent(intent: CombatIntent) -> void:
	if intent == null:
		push_warning("[CombatEventBus] combat_intent_submitted ignored: intent is null")
		return
	if intent.actor_id == 0:
		push_warning("[CombatEventBus] combat_intent_submitted ignored: actor_id is invalid")
		return
	combat_intent_submitted.emit(intent)


func emit_combat_intent_rejected(actor_id: int, reason: int, intent_kind: int, source: int) -> void:
	if actor_id == 0:
		return
	if OS.is_debug_build():
		print("[CombatIntentRejected] actor=", actor_id, " reason=", reason, " intent=", intent_kind, " source=", source)
	combat_intent_rejected.emit(actor_id, reason, intent_kind, source)
