## Buff 持续时间内挂载 VFX 效果 (Duration VFX Effect)
##
## 在 Buff 生效期间，在目标身上挂载一个视觉节点（来自 BuffData.vfx_scene）。
## Buff 结束时自动移除该节点。
## [br]特效偏移与缩放由 Buff 的 [b]表现层[/b] 配置：[member BuffData.vfx_offset]、[member BuffData.vfx_scale]，
## [br]同一 Buff 给不同角色时可配不同 .tres，实现每角色单独的大小和偏移。
class_name DurationVFXEffect
extends BuffEffect

var _vfx_node: Node2D = null


func apply(context: BuffContext) -> void:
	if not context or not context.target:
		return
	if not context.buff_data:
		return
	var packed: PackedScene = context.buff_data.resolve_duration_vfx_packed_scene()
	if packed == null:
		var p: String = context.buff_data.vfx_scene_path.strip_edges()
		if not p.is_empty():
			push_warning("[DurationVFXEffect] VFX 场景路径无效或不存在: %s" % p)
		return
	if not context.target is Node2D:
		return

	var target_node: Node2D = context.target as Node2D
	_vfx_node = packed.instantiate() as Node2D
	if not _vfx_node:
		return

	target_node.add_child(_vfx_node)
	_vfx_node.position = context.buff_data.vfx_offset
	_vfx_node.scale = context.buff_data.vfx_scale


func remove(_context: BuffContext) -> void:
	if _vfx_node and is_instance_valid(_vfx_node):
		_vfx_node.queue_free()
		_vfx_node = null
