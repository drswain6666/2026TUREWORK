## 属性随机池中的一条候选（可由 JSON 填充）
class_name AttributePoolEntry
extends Resource

@export var entry_id: StringName = &""
@export var character_id: StringName = &""
@export var level_range_min: int = 1
@export var level_range_max: int = -1
@export var stat_type: StatType.Type = StatType.Type.MAX_HEALTH
@export var modify_layer: StatModifier.ModifyLayer = StatModifier.ModifyLayer.FLAT_ADD
@export var quality: int = 0
@export var value: float = 0.0
@export var weight: int = 10
