class_name EntityStats
extends Resource

@export_group("Base Stats")
## 最大生命值：实体的生命上限。
@export var max_health: float = 100.0
## 移动速度：实体的基础移动速度（像素/秒）。
@export var speed: float = 300.0
## 质量：影响受到的推力强度。1.0 为标准，值越大越难被推动。
@export var mass: float = 1.0

@export_group("Visuals")
## 伤害数字颜色：当该实体受到伤害时，跳出的伤害数字颜色。
@export var damage_text_color: Color = Color.FIREBRICK
