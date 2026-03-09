## 技能成长总表
class_name SkillGrowthTable
extends Resource

@export var skills: Array[SkillGrowthConfig] = []


func get_skill_config(skill_id: StringName) -> SkillGrowthConfig:
	for cfg in skills:
		if cfg == null:
			continue
		if cfg.skill_id == skill_id:
			return cfg
	return null
