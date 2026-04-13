## 地图导航区域
##
## 在运行时重新烘焙导航网格，确保 TileMapLayer 的物理碰撞体
## 已被 PhysicsServer2D 注册后再参与几何解析，避免编辑器 Bake
## 无法感知 TileMapLayer 动态物理体的问题。
extends NavigationRegion2D


func _ready() -> void:
	# 等本帧 _ready 链结束再进烘焙，减少与兄弟节点入树、PhysicsServer2D 注册的竞态。
	call_deferred(&"_deferred_bake_when_ready")


func _deferred_bake_when_ready() -> void:
	if not is_inside_tree():
		call_deferred(&"_deferred_bake_when_ready")
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	# 单帧 deferred 时实例可能尚未完全进入当前场景树，NavigationServer 会报
	# “The root node needs to be inside the SceneTree”。
	await tree.process_frame
	if not is_inside_tree():
		return
	tree = get_tree()
	if tree == null:
		return
	await tree.physics_frame
	if not is_inside_tree() or get_tree() == null:
		return
	# 与 project.godot → navigation/2d/default_cell_size 一致，避免 cell_size 1 vs 4 的栅格化告警
	var map_cell: float = float(ProjectSettings.get_setting("navigation/2d/default_cell_size", 4.0))
	if navigation_polygon != null:
		var mesh: NavigationPolygon = navigation_polygon
		mesh.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
		mesh.parsed_collision_mask = CollisionConfig.mask([CollisionConfig.LAYER_WORLD])
		mesh.agent_radius = 12.0
		# ROOT_NODE_CHILDREN 以 NavigationRegion2D 自身为根，只扫其子节点；TileMapLayer 与 Region
		# 在 Map 下为兄弟时不会被采集（编辑器里用「按组」烘焙的地图在运行时会因此被清空障碍）。
		# 与 map_root 等资源一致：只处理 global group「navigation_polygon_source_geometry_group」内的节点。
		mesh.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
		mesh.source_geometry_group_name = &"navigation_polygon_source_geometry_group"
		mesh.cell_size = map_cell
	# 主线程烘焙，避免异步完成前观察到的网格仍是旧的
	bake_navigation_polygon(false)
