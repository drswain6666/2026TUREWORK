## 职业成长聚合配置
class_name ProgressionProfile
extends Resource

## 职业唯一标识符
@export var profession_id: StringName = &""

## 角色基础等级配置（仅等级，不含经验）
@export var character_base: CharacterBaseConfig

## 升级经验配置（独立配置）
@export var level_exp: LevelExpConfig

## 等级基础属性配置
@export var level_base_stats: LevelBaseStatsConfig

## 技能点配置
@export var skill_points: SkillPointConfig

## 技能等级成长配置
@export var skill_growth: SkillGrowthTable

## 经验溢出策略（false=升级后经验清零；true=溢出滚入下一级）
@export var carry_overflow_exp: bool = false
