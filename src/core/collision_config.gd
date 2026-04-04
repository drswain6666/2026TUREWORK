## 物理碰撞层级配置 (Collision Config)
##
## 统一管理 Collision Layer 与 Collision Mask 的常量与工具方法。
## [br]与 Godot 项目设置中的 Layer Names（格子 1-32）对应，禁止在代码中写魔法数字。
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_CHARACTER)
## collision_mask = CollisionConfig.mask([CollisionConfig.LAYER_ENEMY, CollisionConfig.LAYER_INTERACTABLE])
## [/codeblock]
class_name CollisionConfig
extends Node

# --- 编辑器格子编号 (1-32) ---
# 请根据你在 Godot 编辑器 -> 项目设置 -> Layer Names 里的配置修改此处
const LAYER_WORLD = 1          # 第 1 格：地形/墙壁
const LAYER_CHARACTER = 2      # 第 2 格：角色实体
const LAYER_FLYING = 3         # 第 3 格：预留（飞行单位专用层 / 防空等，与业务掩码组合使用）
const LAYER_ENEMY = 4          # 第 4 格：敌人实体
const LAYER_HITBOX = 5         # 第 5 格：伤害判定区 (Projectile/Slash)
const LAYER_INTERACTABLE = 6   # 第 6 格：可交互/受击区 (Hurtbox/Interactable)

## 核心翻译函数：把你输入的格子数字(1-32) 转为物理掩码
static func mask(layers: Array[int]) -> int:
	var total_mask: int = 0
	for l in layers:
		total_mask |= layer(l)
	return total_mask

## 快捷翻译：单个格子的翻译
static func layer(num: int) -> int:
	if num < 1: return 0
	return 1 << (num - 1)


static func get_enemy_body_layer(is_flying: bool) -> int:
	return LAYER_FLYING if is_flying else LAYER_ENEMY


static func get_enemy_body_mask(is_flying: bool) -> int:
	return layer(get_enemy_body_layer(is_flying))


static func get_all_enemy_body_mask() -> int:
	return mask([LAYER_ENEMY, LAYER_FLYING])


static func get_character_body_mask() -> int:
	return mask([LAYER_WORLD, LAYER_ENEMY])


static func get_enemy_target_mask() -> int:
	return get_all_enemy_body_mask()


static func get_character_interaction_mask() -> int:
	return mask([LAYER_ENEMY, LAYER_FLYING, LAYER_INTERACTABLE])

# --- 业务语义掩码（以后传感器直接调这些，改格子编号只需改上面） ---

## 默认索敌掩码：看英雄(2)、看敌人(4)、看交互物(6)
static func get_default_sensor_mask() -> int:
	return mask([LAYER_CHARACTER, LAYER_ENEMY, LAYER_FLYING, LAYER_INTERACTABLE])
