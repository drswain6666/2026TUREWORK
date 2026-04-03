## 3 选 1 单次展示用选项（运行时数据载体）
class_name AttributeOption
extends RefCounted

var stat_type: StatType.Type = StatType.Type.MAX_HEALTH
var modify_layer: StatModifier.ModifyLayer = StatModifier.ModifyLayer.FLAT_ADD
## [AttributeQuality.Type] 的序数值
var quality: int = 0
var value: float = 0.0
var quality_name: String = ""
var display_color: Color = Color.WHITE
var source_id: String = ""
var stat_description: String = ""
