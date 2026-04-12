## 命令行烘焙 map_root 导航网格（写入场景中的 NavigationPolygon）
## 用法：Godot 可执行文件 --path <项目根> --headless -s res://tools/bake_map_navigation_cli.gd
extends SceneTree

const MAP_SCENE: String = "res://src/content/scenes/play_scene/map/map_root.tscn"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load(MAP_SCENE) as PackedScene
	if packed == null:
		push_error("bake_map_navigation_cli: load failed %s" % MAP_SCENE)
		quit(1)
		return

	var map_inst: Node2D = packed.instantiate() as Node2D
	if map_inst == null:
		push_error("bake_map_navigation_cli: instantiate failed")
		quit(1)
		return

	get_root().add_child(map_inst)

	var nav: NavigationRegion2D = map_inst.get_node_or_null("NavigationRegion2D") as NavigationRegion2D
	if nav == null:
		push_error("bake_map_navigation_cli: NavigationRegion2D missing")
		map_inst.queue_free()
		quit(1)
		return

	var mesh: NavigationPolygon = nav.navigation_polygon
	if mesh == null:
		push_error("bake_map_navigation_cli: navigation_polygon missing")
		map_inst.queue_free()
		quit(1)
		return

	mesh.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.parsed_collision_mask = CollisionConfig.mask([CollisionConfig.LAYER_WORLD])
	mesh.agent_radius = 8.0
	mesh.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	mesh.source_geometry_group_name = &"navigation_polygon_source_geometry_group"
	mesh.cell_size = float(ProjectSettings.get_setting("navigation/2d/default_cell_size", 4.0))

	nav.bake_navigation_polygon(false)

	var out: PackedScene = PackedScene.new()
	var pack_err: Error = out.pack(map_inst)
	map_inst.queue_free()
	if pack_err != OK:
		push_error("bake_map_navigation_cli: pack failed %s" % pack_err)
		quit(1)
		return

	var save_err: Error = ResourceSaver.save(out, MAP_SCENE)
	if save_err != OK:
		push_error("bake_map_navigation_cli: save failed %s" % save_err)
		quit(1)
		return

	print("bake_map_navigation_cli: baked and saved ", MAP_SCENE)
	quit(0)
