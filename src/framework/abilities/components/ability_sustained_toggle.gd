class_name AbilitySustainedToggle
extends Node

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const BuffRuntimeGatewayScript = preload("res://src/framework/buffs/buff_runtime_gateway.gd")

@export var buff_id: StringName = &""


func is_active(caster: Node) -> bool:
	if caster == null:
		return false
	return BuffRuntimeGatewayScript.has_buff(caster, buff_id)


func turn_on(caster: Node) -> void:
	if buff_id.is_empty():
		push_warning("[AbilitySustainedToggle] Missing buff_id")
		return
	var data: BuffData = GameDataScript.get_buff_data(buff_id)
	if data == null:
		push_warning("[AbilitySustainedToggle] BuffRepository missing buff_id: %s" % String(buff_id))
		return
	if caster == null:
		return
	if BuffRuntimeGatewayScript.has_buff(caster, buff_id):
		return
	var result: Dictionary = BuffRuntimeGatewayScript.try_apply(caster, data, caster, "AbilitySustainedToggle")
	if bool(result.get("ok", false)):
		_play_toggle_sound(caster)


func turn_off(caster: Node) -> void:
	if buff_id.is_empty() or caster == null:
		return
	var result: Dictionary = BuffRuntimeGatewayScript.try_remove(caster, buff_id, "AbilitySustainedToggle")
	if bool(result.get("ok", false)):
		_play_toggle_sound(caster)


func _play_toggle_sound(caster: Node) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	for child: Node in parent.get_children():
		if not (child is AbilityPlaySound):
			continue
		var cfg: AudioConfig = (child as AbilityPlaySound).audio_config
		if cfg == null or not (caster is Node2D):
			continue
		AudioEventBus.emit_request_play_sfx_sound(cfg, (caster as Node2D).global_position)
		return
