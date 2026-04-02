## 通用测试用 [PlayScene] 子类（调试入口称「测试场景」）。
##
## 不替换 [member PlayScene.hero_select_scene] 时由父类直接 [method PlayScene._spawn_hero]；
## 不重载关卡配置的地图（避免 [LevelConfig.map_scene] 覆盖为正式 [code]map_root[/code]）；
## 不启动 [EnemyLevelManager] 波次；性能压测由 [EnemyPerfHarness] 承担（调试台「性能测试」侧栏）。
##
## 进入方式（推荐）：Debug 构建下反引号打开调试控制台，点「测试场景」或输入 [code]perf_scene[/code]。
## 亦可临时将 [code]project.godot[/code] → [code]application/run/main_scene[/code] 指向本场景（测完改回主菜单场景）。
extends PlayScene

const PlaySceneFlowRouterScript = preload("res://src/content/scenes/play_scene/play_scene_flow_router.gd")

@export var perf_default_hero_id: String = "xiaopao"


func _default_hero_id_for_direct_start() -> String:
	return perf_default_hero_id


func _apply_configured_map_scene_if_needed() -> void:
	pass


func _begin_level() -> void:
	_level_ended = false
	PlaySceneFlowRouterScript.notify_level_started()
	var harness: Node = get_node_or_null("EnemyPerfHarness")
	if harness != null and harness.has_method("on_perf_level_started"):
		harness.call_deferred("on_perf_level_started")
