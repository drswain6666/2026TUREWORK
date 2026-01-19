class_name EntityStats
extends Resource

@export_group("Base Stats")
@export var max_health: float = 100.0
@export var speed: float = 300.0
@export var weight: float = 10.0 # 默认重量，用于碰撞推行计算
@export var push_force_multiplier: float = 0.5 # 推行力度系数 (0.0 - 1.0)

@export_group("Visuals")
@export var damage_text_color: Color = Color.FIREBRICK
