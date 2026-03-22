## 游戏清单资源 (Game Manifest)
##
## 全局资源配置清单，存储游戏运行所需的核心资源引用。
## [br]通过 [ResourceLocator] 全局访问。
class_name GameManifest
extends Resource

@export_group("Core Scenes")

## 主游戏场景
@export var play_scene: PackedScene

## 主菜单场景
@export var home_scene: PackedScene

@export_group("UI Templates")

## 技能按钮预制体
@export var ability_button: PackedScene

@export_group("Assets")

## 伤害数字字体
@export var damage_font: Font
