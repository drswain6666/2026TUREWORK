## 武器挥砍偏移 (Weapon Rotation Offset)
##
## 挂于 Weapon 下，供 WeaponAnimation 的 attack 动画驱动。
## 基类 [EntityVisual] 在 update_weapon_rotation() 中会读取此值并叠加到朝向目标的角度上，
## 实现「先朝向敌人，再播放挥砍弧线」。
## [br]不同武器贴图「尖头」相对 +X 的朝向不一致时，请在 Visual 根节点调 [member EntityVisual.weapon_forward_offset_degrees]。
extends Node

## 动画驱动的弧度偏移，非攻击时由 RESET 动画置为 0
var rotation_offset: float = 0.0
