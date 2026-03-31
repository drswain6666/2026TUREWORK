## 地图导航区域
##
## 在运行时重新烘焙导航网格，确保 TileMapLayer 的物理碰撞体
## 已被 PhysicsServer2D 注册后再参与几何解析，避免编辑器 Bake
## 无法感知 TileMapLayer 动态物理体的问题。
extends NavigationRegion2D


func _ready() -> void:
	_deferred_bake_when_ready()


func _deferred_bake_when_ready() -> void:
	if not is_inside_tree():
		call_deferred(&"_deferred_bake_when_ready")
		return
	# 单帧 deferred 时实例可能尚未完全进入当前场景树，NavigationServer 会报
	# “The root node needs to be inside the SceneTree”。
	await get_tree().process_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	# 与 project.godot → navigation/2d/default_cell_size 一致，避免 cell_size 1 vs 4 的栅格化告警
	var map_cell: float = float(ProjectSettings.get_setting("navigation/2d/default_cell_size", 4.0))
	if navigation_polygon != null:
		navigation_polygon.cell_size = map_cell
	bake_navigation_polygon()
