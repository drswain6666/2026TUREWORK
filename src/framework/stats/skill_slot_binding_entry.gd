## 角色技能成长绑定（运行时目录 [SkillRuntimeCatalog] 的一条目；槽位由场景 AbilityController 配置）
class_name SkillSlotBindingEntry
extends Resource

@export var owner_id: String = ""
@export var skill_id: String = ""
@export var skill_name: String = ""
@export var min_learn_level: int = 0
@export var default_granted_level: int = 0
