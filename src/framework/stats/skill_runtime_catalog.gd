## 技能运行时目录：槽位绑定 + 技能点成长常量（权威在 .tres，不读 skill_db.json）
class_name SkillRuntimeCatalog
extends Resource

@export var initial_skill_points: int = 1
@export var skill_points_per_level: int = 1
@export var upgrade_cost_constant: int = 1
## 元素类型为 [SkillSlotBindingEntry]（编辑器中拖入；避免 Array[T] 与脚本解析顺序耦合）。
@export var slot_bindings: Array = []
