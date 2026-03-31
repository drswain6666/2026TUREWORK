## 地图导航区域
##
## 在运行时重新烘焙导航网格，确保 TileMapLayer 的物理碰撞体
## 已被 PhysicsServer2D 注册后再参与几何解析，避免编辑器 Bake
## 无法感知 TileMapLayer 动态物理体的问题。
extends NavigationRegion2D

func _ready() -> void:
	call_deferred(&"bake_navigation_polygon")
