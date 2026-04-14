## 调试控制台 UI：由 [member DebugConsoleHost] 在 Debug 构建下实例化；独立 [Window]，不遮挡游戏主窗口。
## [br]反引号（[code]debug_toggle[/code]）由 Host 在主窗口焦点下捕获；快捷含「升1级」「获取物品」等。
## [br]改背包权威状态请走 [InventoryGateway]（如 [method InventoryGateway.request_clear_all_debug]）。
extends Window

const InventoryRuntimeScript = preload("res://src/core/runtime/inventory_runtime.gd")
const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const PERF_PLAY_SCENE_PATH: String = "res://src/content/scenes/play_scene/perf_play_scene.tscn"
const MAP_SCENES_DIR: String = "res://src/content/scenes/play_scene/map/"
const PlaySceneLevelSessionScript = preload("res://src/content/scenes/play_scene/play_scene_level_session.gd")
const ENEMIES_DB_PATH: String = "res://resources/luban_json/enemies_db.json"
const _SUMMON_RANGE_PX: float = 120.0
const _SUMMON_BODY_RADIUS: float = 18.0
const _SUMMON_MAX_TRIES: int = 40

@export var command_input: LineEdit
@export var execute_button: Button
@export var output_log: RichTextLabel
@export var quick_grid: GridContainer
@export var item_pick_panel: Control
@export var item_pick_grid: GridContainer
@export var item_pick_close_button: Button
@export var summon_pick_panel: Control
@export var summon_monster_option: OptionButton
@export var summon_count_option: OptionButton
@export var summon_exec_button: Button
@export var summon_close_button: Button
@export var perf_pick_panel: Control
@export var perf_tier_option: OptionButton
@export var perf_start_button: Button
@export var perf_stop_button: Button
@export var perf_close_button: Button
@export var level_debug_panel: Control
@export var level_debug_close_button: Button
@export var level_debug_progress_plus_button: Button
@export var level_debug_spawn_tick_button: Button
@export var map_switch_panel: Control
@export var map_switch_close_button: Button
@export var map_switch_current_label: Label
@export var map_switch_list: VBoxContainer

var _item_pick_built: bool = false
var _summon_options_built: bool = false
var _perf_tier_built: bool = false
var _perf_play_scene: PackedScene = null

## 右侧「获取物品」面板条目（展示为 配置名*数量，名称来自 [ItemData.item_name]）
const ITEM_PICK_ENTRIES: Array[Dictionary] = [
	{"id": &"2001", "count": 3},
	{"id": &"2002", "count": 3},
	{"id": &"2003", "count": 3},
	{"id": &"2004", "count": 5},
	{"id": &"2101", "count": 1},
	{"id": &"2102", "count": 1},
]


func _get_perf_play_scene() -> PackedScene:
	if _perf_play_scene == null:
		_perf_play_scene = load(PERF_PLAY_SCENE_PATH) as PackedScene
	return _perf_play_scene


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	## 项目若开启 embed_subwindows，子 Window 会嵌在主窗口里像 UI 遮挡；强制系统原生窗口
	force_native = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if not close_requested.is_connected(_on_native_close_requested):
		close_requested.connect(_on_native_close_requested)
	if command_input:
		command_input.placeholder_text = "level_cfg 50002 | level_progress 0 | map_corruption 0 | spawn_tick"
		if not command_input.text_submitted.is_connected(_on_command_submitted):
			command_input.text_submitted.connect(_on_command_submitted)
	if execute_button and not execute_button.pressed.is_connected(_on_execute_pressed):
		execute_button.pressed.connect(_on_execute_pressed)
	if item_pick_close_button and not item_pick_close_button.pressed.is_connected(_on_item_pick_close_pressed):
		item_pick_close_button.pressed.connect(_on_item_pick_close_pressed)
	if summon_close_button and not summon_close_button.pressed.is_connected(_on_summon_pick_close_pressed):
		summon_close_button.pressed.connect(_on_summon_pick_close_pressed)
	if summon_exec_button and not summon_exec_button.pressed.is_connected(_on_summon_pressed):
		summon_exec_button.pressed.connect(_on_summon_pressed)
	if perf_close_button and not perf_close_button.pressed.is_connected(_on_perf_pick_close_pressed):
		perf_close_button.pressed.connect(_on_perf_pick_close_pressed)
	if perf_start_button and not perf_start_button.pressed.is_connected(_on_perf_start_pressed):
		perf_start_button.pressed.connect(_on_perf_start_pressed)
	if perf_stop_button and not perf_stop_button.pressed.is_connected(_on_perf_stop_pressed):
		perf_stop_button.pressed.connect(_on_perf_stop_pressed)
	if level_debug_close_button and not level_debug_close_button.pressed.is_connected(
		_on_level_debug_pick_close_pressed
	):
		level_debug_close_button.pressed.connect(_on_level_debug_pick_close_pressed)
	if level_debug_progress_plus_button and not level_debug_progress_plus_button.pressed.is_connected(
		_on_level_debug_progress_plus_pressed
	):
		level_debug_progress_plus_button.pressed.connect(_on_level_debug_progress_plus_pressed)
	if level_debug_spawn_tick_button and not level_debug_spawn_tick_button.pressed.is_connected(
		_on_level_debug_spawn_tick_pressed
	):
		level_debug_spawn_tick_button.pressed.connect(_on_level_debug_spawn_tick_pressed)
	if map_switch_close_button and not map_switch_close_button.pressed.is_connected(
		_on_map_switch_close_pressed
	):
		map_switch_close_button.pressed.connect(_on_map_switch_close_pressed)
	_build_quick_buttons()


func _input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if not visible:
		return
	if event.is_action_pressed(&"debug_toggle"):
		_close_all_side_panels()
		hide()
		get_viewport().set_input_as_handled()


## 由 [DebugConsoleHost] 在即将显示时调用：贴主游戏窗口右侧。
## 主窗接近全屏时，旧逻辑会因「右侧超出屏宽、左侧为负」落入居中分支；改为超出工作区则向左收到工作区右缘（可与主窗重叠），不再居中。
func place_beside_main_window() -> void:
	var root_win: Window = get_tree().root as Window
	if root_win == null:
		return
	var gap: int = 0
	var window_size: Vector2i = Vector2i(size)
	var minimum: Vector2i = Vector2i(min_size)
	var w: int = maxi(window_size.x, minimum.x)
	var h: int = maxi(window_size.y, minimum.y)
	size = Vector2i(w, h)
	var root_pos: Vector2i = Vector2i(root_win.position)
	var root_sz: Vector2i = Vector2i(root_win.size)
	var rx: int = root_pos.x
	var ry: int = root_pos.y
	var rw: int = root_sz.x
	var main_wid: int = root_win.get_window_id()
	var screen_idx: int = DisplayServer.window_get_current_screen(main_wid)
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen_idx)
	var sx: int = usable.position.x
	var sy: int = usable.position.y
	var sw: int = usable.size.x
	var sh: int = usable.size.y
	# 优先：主窗右缘外侧
	var pos_x: int = rx + rw + gap
	if pos_x + w > sx + sw:
		pos_x = sx + sw - w
	if pos_x < sx:
		pos_x = sx
	# 若整扇窗仍比工作区宽，至少左对齐到工作区左缘
	var max_y: int = sy + sh - h
	if max_y < sy:
		max_y = sy
	var pos_y: int = clampi(ry, sy, max_y)
	position = Vector2i(pos_x, pos_y)


func _on_native_close_requested() -> void:
	_close_all_side_panels()
	hide()


func _close_all_side_panels() -> void:
	_set_item_pick_open(false)
	_set_summon_pick_open(false)
	_set_perf_pick_open(false)
	_set_level_debug_open(false)
	_set_map_switch_open(false)


## 子面板互斥：打开任意一个前，先隐藏其余子面板（均在 SubPanelHost 内、主区下方）。
func _hide_other_sub_panels(keep: Control) -> void:
	for p in [item_pick_panel, summon_pick_panel, perf_pick_panel, level_debug_panel, map_switch_panel]:
		if p != null and p != keep:
			p.visible = false


func _build_quick_buttons() -> void:
	if quick_grid == null:
		return
	for c: Node in quick_grid.get_children():
		c.queue_free()
	var b_level := Button.new()
	b_level.text = "升1级"
	b_level.pressed.connect(_debug_level_up_one)
	quick_grid.add_child(b_level)
	var b_items := Button.new()
	b_items.text = "获取物品"
	b_items.pressed.connect(_on_open_item_pick_pressed)
	quick_grid.add_child(b_items)
	var b_scene := Button.new()
	b_scene.text = "测试场景"
	b_scene.pressed.connect(_go_test_play_scene)
	quick_grid.add_child(b_scene)
	var b_perf := Button.new()
	b_perf.text = "性能测试"
	b_perf.pressed.connect(_on_open_perf_pick_pressed)
	quick_grid.add_child(b_perf)
	var b_summon := Button.new()
	b_summon.text = "召唤怪物"
	b_summon.pressed.connect(_on_open_summon_pick_pressed)
	quick_grid.add_child(b_summon)
	var b_lvl := Button.new()
	b_lvl.text = "关卡调试"
	b_lvl.pressed.connect(_on_open_level_debug_pressed)
	quick_grid.add_child(b_lvl)
	var b_map := Button.new()
	b_map.text = "切换地图"
	b_map.pressed.connect(_on_open_map_switch_pressed)
	quick_grid.add_child(b_map)
	var b_kill := Button.new()
	b_kill.text = "角色死亡"
	b_kill.pressed.connect(_debug_kill_player)
	quick_grid.add_child(b_kill)


func _on_open_item_pick_pressed() -> void:
	_ensure_item_pick_grid()
	_set_item_pick_open(true)


func _on_item_pick_close_pressed() -> void:
	_set_item_pick_open(false)


func _set_item_pick_open(open: bool) -> void:
	if open:
		_hide_other_sub_panels(item_pick_panel)
	if item_pick_panel:
		item_pick_panel.visible = open


func _ensure_item_pick_grid() -> void:
	if _item_pick_built or item_pick_grid == null:
		return
	for e: Dictionary in ITEM_PICK_ENTRIES:
		var iid: StringName = e.get("id", &"") as StringName
		if iid.is_empty():
			continue
		var count: int = maxi(1, int(e.get("count", 1)))
		var label: String = "%s*%d" % [_get_item_display_name(iid), count]
		var btn := Button.new()
		btn.text = label
		btn.custom_minimum_size = Vector2(140, 36)
		btn.pressed.connect(_on_item_pick_add.bind(iid, count))
		item_pick_grid.add_child(btn)
	var b_clear := Button.new()
	b_clear.text = "清空背包"
	b_clear.pressed.connect(_run_command_string.bind("clear_inventory"))
	item_pick_grid.add_child(b_clear)
	_item_pick_built = true


func _on_open_summon_pick_pressed() -> void:
	_ensure_summon_monster_options()
	_set_summon_pick_open(true)


func _on_summon_pick_close_pressed() -> void:
	_set_summon_pick_open(false)


func _set_summon_pick_open(open: bool) -> void:
	if open:
		_hide_other_sub_panels(summon_pick_panel)
	if summon_pick_panel:
		summon_pick_panel.visible = open


func _ensure_summon_monster_options() -> void:
	if _summon_options_built or summon_monster_option == null:
		return
	summon_monster_option.clear()
	var rows: Array[Dictionary] = _load_monsters_sorted()
	for row: Dictionary in rows:
		var label: String = _monster_row_label(row)
		summon_monster_option.add_item(label)
		summon_monster_option.set_item_metadata(summon_monster_option.item_count - 1, row)
	if summon_count_option:
		summon_count_option.clear()
		for i: int in range(1, 11):
			summon_count_option.add_item("%d 只" % i)
		summon_count_option.select(0)
	_summon_options_built = true
	if rows.is_empty():
		_log("未加载到怪物列表（检查 enemies_db.json）")


func _load_monsters_sorted() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(ENEMIES_DB_PATH):
		return out
	var f := FileAccess.open(ENEMIES_DB_PATH, FileAccess.READ)
	if f == null:
		return out
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return out
	var monsters: Variant = (parsed as Dictionary).get("monsters", {})
	if typeof(monsters) != TYPE_DICTIONARY:
		return out
	var keys: Array = (monsters as Dictionary).keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(a) < int(b))
	for k: Variant in keys:
		var row: Variant = (monsters as Dictionary).get(k)
		if typeof(row) != TYPE_DICTIONARY:
			continue
		out.append(row as Dictionary)
	return out


func _monster_row_label(row: Dictionary) -> String:
	var display: String = str(row.get("monster_display_name", "")).strip_edges()
	var mid: int = int(row.get("monster_id", 0))
	var mn: String = str(row.get("monster_name", ""))
	if display != "":
		return "%s (%d)" % [display, mid]
	if mn != "":
		return "%s (%d)" % [mn, mid]
	return "怪物 %d" % mid


func _on_summon_pressed() -> void:
	if summon_monster_option == null or summon_monster_option.get_item_count() <= 0:
		_log("怪物列表为空")
		return
	var row: Variant = summon_monster_option.get_item_metadata(summon_monster_option.get_selected())
	if typeof(row) != TYPE_DICTIONARY:
		_log("怪物条目无效")
		return
	var count: int = summon_count_option.get_selected() + 1 if summon_count_option else 1
	_debug_summon_from_row(row as Dictionary, count)


## Intentional debug bypass: instantiates enemies under EntityLayer and wires [method EnemyLevelManager._on_enemy_died]
## without [LevelGateway] spawn/despawn commands (stress / summon UI only).
func _debug_summon_from_row(row: Dictionary, count: int) -> void:
	var scene_path: String = str(row.get("enemy_scene_path", "")).strip_edges()
	if scene_path.is_empty():
		_log("enemy_scene_path 为空")
		return
	var ps: PackedScene = load(scene_path) as PackedScene
	if ps == null:
		_log("无法加载场景: %s" % scene_path)
		return
	var root: Node = get_tree().get_first_node_in_group("play_scene_root")
	if root == null:
		_log("未找到 play_scene_root（请先进入战斗/测试场景）")
		return
	var spawn_root: Node = root.get_node_or_null("EntityLayer")
	if spawn_root == null:
		_log("未找到 EntityLayer")
		return
	var player: Node2D = get_tree().get_first_node_in_group("character") as Node2D
	if player == null:
		_log("未找到玩家 character")
		return
	var center: Vector2 = player.global_position
	var nav_map: RID = _get_player_nav_map_rid(player)
	var flying: bool = int(row.get("movement_type", 0)) == 1
	var space: PhysicsDirectSpaceState2D = player.get_world_2d().direct_space_state
	var serial_base: int = Time.get_ticks_msec()
	var spawned: int = 0
	for i: int in count:
		var pos: Vector2 = _debug_find_spawn_position(center, nav_map, flying, space)
		if pos == Vector2.INF:
			_log("第 %d 只：无可用落点" % (i + 1))
			continue
		var inst: Node = ps.instantiate()
		inst.set_meta("wave_spawn_serial", serial_base + i)
		inst.set_meta("spawn_level_override", 1)
		spawn_root.add_child(inst)
		if inst is Node2D:
			(inst as Node2D).global_position = pos
		var level_mgr: Node = root.get_node_or_null("EnemyLevelManager")
		if level_mgr != null and inst is Entity:
			var spawned_entity: Entity = inst as Entity
			var died_cb: Callable = Callable(level_mgr, "_on_enemy_died")
			if spawned_entity.has_signal("died") and not spawned_entity.died.is_connected(died_cb):
				spawned_entity.died.connect(died_cb)
		spawned += 1
	_log("已召唤 %d / %d 只 (monster_id=%d)" % [spawned, count, int(row.get("monster_id", 0))])


func _get_player_nav_map_rid(player: Node2D) -> RID:
	var ent: Entity = player as Entity
	if ent == null:
		return RID()
	var pf: PathfindingComponent = ent.get_component(PathfindingComponent) as PathfindingComponent
	if pf == null or pf.agent == null:
		return RID()
	return pf.agent.get_navigation_map()


func _debug_find_spawn_position(center: Vector2, nav_map: RID, skip_nav_snap: bool, space: PhysicsDirectSpaceState2D) -> Vector2:
	if space == null:
		return Vector2.INF
	for _t: int in _SUMMON_MAX_TRIES:
		var ang: float = randf() * TAU
		var dist: float = randf_range(40.0, _SUMMON_RANGE_PX)
		var raw: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
		var pos: Vector2 = raw
		if not skip_nav_snap and nav_map.is_valid():
			pos = NavigationServer2D.map_get_closest_point(nav_map, raw)
			if pos.distance_squared_to(raw) > 3600.0:
				continue
		if not _debug_spawn_position_clear(pos, space):
			continue
		return pos
	return Vector2.INF


func _debug_spawn_position_clear(pos: Vector2, space: PhysicsDirectSpaceState2D) -> bool:
	var circle := CircleShape2D.new()
	circle.radius = _SUMMON_BODY_RADIUS
	var qp := PhysicsShapeQueryParameters2D.new()
	qp.shape = circle
	qp.transform = Transform2D(0.0, pos)
	qp.collision_mask = CollisionConfig.mask([
		CollisionConfig.LAYER_WORLD,
		CollisionConfig.LAYER_ENEMY,
		CollisionConfig.LAYER_FLYING,
		CollisionConfig.LAYER_CHARACTER,
	])
	qp.collide_with_bodies = true
	qp.collide_with_areas = false
	var hits: Array = space.intersect_shape(qp, 12)
	return hits.is_empty()


func _on_open_perf_pick_pressed() -> void:
	_ensure_perf_tier_options()
	_set_perf_pick_open(true)


func _on_perf_pick_close_pressed() -> void:
	_set_perf_pick_open(false)


func _set_perf_pick_open(open: bool) -> void:
	if open:
		_hide_other_sub_panels(perf_pick_panel)
	if perf_pick_panel:
		perf_pick_panel.visible = open


func _ensure_perf_tier_options() -> void:
	if _perf_tier_built or perf_tier_option == null:
		return
	perf_tier_option.clear()
	perf_tier_option.add_item("S0 基线（清怪）")
	perf_tier_option.add_item("S1 冻结刷怪群")
	perf_tier_option.add_item("S2 全 AI")
	perf_tier_option.add_item("S3 全 AI（贴近怪群）")
	perf_tier_option.add_item("S4 全 AI（高压）")
	perf_tier_option.select(1)
	_perf_tier_built = true


func _resolve_perf_harness() -> EnemyPerfHarness:
	var root: Node = get_tree().get_first_node_in_group("play_scene_root")
	if root == null:
		return null
	return root.get_node_or_null("EnemyPerfHarness") as EnemyPerfHarness


## Intentional debug bypass: drives [EnemyPerfHarness] directly (perf scene only; not LevelGateway tick).
func _on_perf_start_pressed() -> void:
	var harness: EnemyPerfHarness = _resolve_perf_harness()
	if harness == null:
		_log("当前场景无 EnemyPerfHarness（请先进入测试场景）")
		return
	if perf_tier_option == null:
		return
	var tier: int = perf_tier_option.get_selected()
	harness.set_tier(tier as EnemyPerfHarness.PerfTier)
	_log("性能测试已开始：档位索引 %d" % tier)


## Intentional debug bypass: see [_on_perf_start_pressed].
func _on_perf_stop_pressed() -> void:
	var harness: EnemyPerfHarness = _resolve_perf_harness()
	if harness == null:
		_log("当前场景无 EnemyPerfHarness")
		return
	harness.set_tier(EnemyPerfHarness.PerfTier.S0)
	_log("已关闭性能测试（S0 清怪）")


func _get_item_display_name(item_id: StringName) -> String:
	var data: ItemData = GameDataScript.get_item_data(item_id)
	if data != null:
		var n: String = str(data.item_name).strip_edges()
		if not n.is_empty():
			return n
	return String(item_id)


func _on_item_pick_add(item_id: StringName, count: int) -> void:
	var left: int = InventoryGateway.request_add_item(item_id, count)
	if left > 0:
		_log("未能全部入包 %s 剩余 %d" % [String(item_id), left])
	else:
		_log("已添加 %s x%d" % [String(item_id), count])


func _on_execute_pressed() -> void:
	if command_input:
		_execute_command(command_input.text)


func _on_command_submitted(text: String) -> void:
	_execute_command(text)


func _run_command_string(cmd: String) -> void:
	_execute_command(cmd)


func _log(line: String) -> void:
	if output_log:
		output_log.append_text(line + "\n")


func _execute_command(raw: String) -> void:
	var trimmed: String = raw.strip_edges()
	if trimmed.is_empty():
		return
	var parts: PackedStringArray = trimmed.split(" ", false)
	var verb: String = parts[0].to_lower()
	match verb:
		"add_item":
			if parts.size() < 3:
				_log("用法: add_item <item_id> <count>")
				return
			var item_id := StringName(parts[1])
			var count: int = int(parts[2])
			if count <= 0:
				_log("数量须 > 0")
				return
			var left: int = InventoryGateway.request_add_item(item_id, count)
			if left > 0:
				_log("已添加部分，剩余未能入包: %d" % left)
			else:
				_log("已添加 %s x%d" % [parts[1], count])
		"clear_inventory":
			if InventoryGateway.request_clear_all_debug():
				_log("背包已清空")
			else:
				_log("清空失败（非 Debug 构建、无背包运行时或仲裁拒绝）")
		"fill_inventory":
			for test_id: String in ["2001", "2002", "2003", "2101", "2102"]:
				InventoryGateway.request_add_item(StringName(test_id), 2)
			_log("已填充测试物品")
		"list_items":
			_log(InventoryRuntimeScript.get_debug_dump())
		"level_up":
			_debug_level_up_one()
		"kill_player":
			_debug_kill_player()
		"perf_scene":
			_go_test_play_scene()
		"level_progress":
			if parts.size() < 2:
				_log("用法: level_progress <数值>  例: level_progress 50")
				return
			var pv: float = float(parts[1])
			var ps_level: PlayScene = _find_play_scene()
			if ps_level == null:
				_log("当前场景不是 PlayScene")
				return
			if not is_instance_valid(LevelGateway):
				_log("LevelGateway 不可用")
				return
			if not LevelGateway.request_set_level_progress(pv):
				_log("关卡进度设置失败")
				return
			var prog_rt: LevelProgressionRuntime = LevelGateway.get_level_progression()
			var final_value: float = prog_rt.get_progress() if prog_rt != null else pv
			_log("关卡进度已设为 %.3f" % final_value)
		"map_corruption", "corruption":
			if parts.size() < 2:
				_log("用法: map_corruption <数值>  （同 corruption）")
				return
			var cv: float = float(parts[1])
			var elm_c: EnemyLevelManager = _find_enemy_level_manager()
			if elm_c == null:
				_log("找不到 EnemyLevelManager（需在战斗 PlayScene）")
				return
			# intentional debug bypass: writes EnemyLevelManager runtime field without LevelGateway.
			elm_c.debug_set_map_corruption(cv)
			_log("地图感染度已设为 %.3f" % cv)
		"spawn_tick":
			var elm_t: EnemyLevelManager = _find_enemy_level_manager()
			if elm_t == null:
				_log("找不到 EnemyLevelManager")
				return
			if not is_instance_valid(LevelGateway):
				_log("LevelGateway 不可用")
				return
			if not LevelGateway.request_tick_level_enemy_runtime(elm_t):
				_log("刷怪 tick 请求被拒绝")
				return
			_log("已触发一轮刷怪逻辑（与间隔 Timer 相同）")
		"level_debug":
			_log_level_pipeline_debug()
		"level_cfg":
			if parts.size() < 2:
				_log("用法: level_cfg <50002|50003|res://.../xxx.tres>  切换关卡配置并 restart 刷怪")
				return
			var arg_lc: String = parts[1]
			var path_lc: String = (
				arg_lc
				if arg_lc.begins_with("res://")
				else "res://resources/stats/levels/%s.tres" % arg_lc
			)
			var cfg_swap: LevelConfig = load(path_lc) as LevelConfig
			if cfg_swap == null:
				_log("无法加载 LevelConfig: %s" % path_lc)
				return
			var elm_swap: EnemyLevelManager = _find_enemy_level_manager()
			if elm_swap == null:
				_log("找不到 EnemyLevelManager")
				return
			if not is_instance_valid(LevelGateway):
				_log("LevelGateway 不可用")
				return
			# Intentional debug bypass: assign manager config before Gateway restart (matches executor start_level wiring).
			elm_swap.level_config = cfg_swap
			var started_swap: bool = LevelGateway.request_start_level_enemy_runtime(elm_swap, cfg_swap)
			if not started_swap:
				_log("切换后重开失败: %s" % path_lc)
				return
			_log("已切换并重开: %s (%s)" % [path_lc, cfg_swap.level_name])
		"spawn_logs":
			if parts.size() < 2:
				_log("用法: spawn_logs 0|1")
				return
			var on_logs: bool = int(parts[1]) != 0
			var elm_l: EnemyLevelManager = _find_enemy_level_manager()
			if elm_l == null:
				_log("找不到 EnemyLevelManager")
				return
			# Intentional debug bypass: toggles manager logging without a LevelIntent.
			elm_l.debug_spawn_logs = on_logs
			_log("EnemyLevelManager.debug_spawn_logs = %s" % str(on_logs))
		_:
			_log("未知指令: %s" % parts[0])


func _find_player_entity() -> Entity:
	var n: Node = get_tree().get_first_node_in_group("character")
	if n is Entity:
		return n as Entity
	return null


func _find_play_scene() -> PlayScene:
	var cs: Node = get_tree().current_scene
	return cs as PlayScene


func _find_enemy_level_manager() -> EnemyLevelManager:
	var ps: PlayScene = _find_play_scene()
	if ps == null:
		return null
	return ps.get_level_manager() as EnemyLevelManager


func _log_level_pipeline_debug() -> void:
	var ps: PlayScene = _find_play_scene()
	if ps == null:
		_log("当前场景不是 PlayScene")
		return
	var elm: EnemyLevelManager = _find_enemy_level_manager()
	if elm == null:
		_log("无 EnemyLevelManager")
		return
	var prog_rt: LevelProgressionRuntime = ps.get_level_progression()
	var prog: float = prog_rt.get_progress() if prog_rt else 0.0
	var corr: float = elm.get_map_corruption()
	_log(
		"状态: manager_state=%s  wave_id=%d  spawn_timer_left=%.2fs"
		% [str(elm.get_state()), elm.get_current_wave_index(), elm.get_spawn_timer_time_left()]
	)
	_log("进度=%.3f  感染度=%.3f" % [prog, corr])
	var cfg: LevelConfig = elm.level_config
	if cfg == null:
		_log("level_config 为空")
		return
	var best: WaveConditionConfig = cfg.select_matching_wave(prog, corr)
	if best:
		_log(
			"当前匹配波次: wave_id=%d prio=%d draw=%d"
			% [best.wave_id, best.priority, best.draw_count]
		)
	else:
		_log("当前无匹配波次（检查 progress/corruption 区间）")
	var idx: int = 0
	for w: WaveConditionConfig in cfg.waves:
		if w == null:
			continue
		idx += 1
		var ok: bool = w.matches(prog, corr)
		_log(
			"  [%d] wave_id=%d prio=%d prog[%.1f,%.1f] corr[%.1f,%.1f] match=%s"
			% [
				idx,
				w.wave_id,
				w.priority,
				w.progress_min,
				w.progress_max,
				w.corruption_min,
				w.corruption_max,
				str(ok),
			]
		)


func _set_level_debug_open(open: bool) -> void:
	if open:
		_hide_other_sub_panels(level_debug_panel)
	if level_debug_panel:
		level_debug_panel.visible = open


func _on_open_level_debug_pressed() -> void:
	_set_level_debug_open(true)


func _on_level_debug_pick_close_pressed() -> void:
	_set_level_debug_open(false)


func _on_level_debug_progress_plus_pressed() -> void:
	var ps: PlayScene = _find_play_scene()
	if ps == null:
		_log("关卡调试: 当前不是 PlayScene")
		return
	if not is_instance_valid(LevelGateway):
		_log("关卡调试: LevelGateway 不可用")
		return
	if not LevelGateway.request_add_level_progress(1.0):
		_log("关卡调试: 进度 +1 失败")
		return
	var rt: LevelProgressionRuntime = LevelGateway.get_level_progression()
	var final_value: float = rt.get_progress() if rt != null else 0.0
	_log("关卡进度 +1 → %.3f" % final_value)


func _on_level_debug_spawn_tick_pressed() -> void:
	var elm: EnemyLevelManager = _find_enemy_level_manager()
	if elm == null:
		_log("关卡调试: 找不到 EnemyLevelManager")
		return
	if not is_instance_valid(LevelGateway):
		_log("关卡调试: LevelGateway 不可用")
		return
	if not LevelGateway.request_tick_level_enemy_runtime(elm):
		_log("关卡调试: 刷怪 tick 请求被拒绝")
		return
	_log("已触发一轮刷怪")


func _on_open_map_switch_pressed() -> void:
	_refresh_map_switch_list()
	_set_map_switch_open(true)


func _on_map_switch_close_pressed() -> void:
	_set_map_switch_open(false)


func _set_map_switch_open(open: bool) -> void:
	if open:
		_hide_other_sub_panels(map_switch_panel)
	if map_switch_panel:
		map_switch_panel.visible = open


func _collect_map_scene_paths() -> PackedStringArray:
	var arr: Array[String] = []
	var dir: DirAccess = DirAccess.open(MAP_SCENES_DIR)
	if dir == null:
		return PackedStringArray()
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not dir.current_is_dir() and entry.ends_with(".tscn"):
			arr.append(MAP_SCENES_DIR + entry)
		entry = dir.get_next()
	dir.list_dir_end()
	arr.sort()
	return PackedStringArray(arr)


func _get_current_map_path_for_debug() -> String:
	var ps: PlayScene = _find_play_scene()
	if ps == null:
		return ""
	var map_node: Node = ps.get_node_or_null("Map")
	if map_node == null:
		return ""
	return _normalize_res_path(map_node.scene_file_path)


func _refresh_map_switch_list() -> void:
	if map_switch_current_label == null or map_switch_list == null:
		return
	for c: Node in map_switch_list.get_children():
		c.queue_free()
	var ps: PlayScene = _find_play_scene()
	var current_path: String = _get_current_map_path_for_debug()
	if ps == null:
		map_switch_current_label.text = "当前地图: （不在 PlayScene，无法切换）"
	else:
		map_switch_current_label.text = "当前地图: %s" % (
			current_path if not current_path.is_empty() else "（Map 无 scene_file_path）"
		)
	for path: String in _collect_map_scene_paths():
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			continue
		var norm: String = _normalize_res_path(path)
		var btn := Button.new()
		var base: String = path.get_file().get_basename()
		var is_current: bool = not current_path.is_empty() and norm == current_path
		btn.text = "%s%s" % [base, "  · 当前" if is_current else ""]
		btn.tooltip_text = norm
		btn.disabled = is_current or ps == null
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_on_map_switch_chosen.bind(packed))
		map_switch_list.add_child(btn)


func _normalize_res_path(p: String) -> String:
	if p.is_empty():
		return ""
	return p.replace("\\", "/")


## 调试旁路：直接改 [EnemyLevelManager.level_config.map_scene] 并调用 [method PlaySceneLevelSession.apply_configured_map_scene_if_needed]，
## 以绕过 [PerfPlayScene.apply_configured_map_scene_if_needed] 的空实现。
func _on_map_switch_chosen(packed: PackedScene) -> void:
	if packed == null:
		return
	var ps: PlayScene = _find_play_scene()
	if ps == null:
		_log("切换地图: 当前主场景不是 PlayScene")
		return
	var elm: Node = ps.get_level_manager()
	if elm == null or not ("level_config" in elm):
		_log("切换地图: 无 EnemyLevelManager 或 level_config")
		return
	var cfg: LevelConfig = elm.level_config as LevelConfig
	if cfg == null:
		_log("切换地图: level_config 类型无效")
		return
	cfg.map_scene = packed
	PlaySceneLevelSessionScript.apply_configured_map_scene_if_needed(ps)
	_log("已切换地图: %s" % _normalize_res_path(packed.resource_path))
	_refresh_map_switch_list()


## intentional debug bypass: skips [GameFlow] / full session init; only for perf harness.
func _go_test_play_scene() -> void:
	var perf_scene: PackedScene = _get_perf_play_scene()
	if perf_scene == null:
		_log("未加载测试场景")
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	tree.paused = false
	_close_all_side_panels()
	tree.change_scene_to_packed(perf_scene)
	call_deferred(&"place_beside_main_window")


func _debug_level_up_one() -> void:
	var ent: Entity = _find_player_entity()
	if ent == null:
		_log("找不到 character 组玩家实体")
		return
	if ent.current_level >= ent.max_level:
		_log("已满级 (%d)" % ent.max_level)
		return
	var req: int = ent.required_exp
	if req <= 0:
		_log("当前无法升级（required_exp=0）")
		return
	var gap: int = req - ent.current_exp
	var grant: int = maxi(1, gap)
	if not is_instance_valid(ProgressionGateway):
		_log("ProgressionGateway 不可用")
		return
	if not ProgressionGateway.request_grant_experience(ent, grant):
		_log("经验发放被拒绝（已满级或参数无效）")
		return
	_log("升级后 Lv %d / %d" % [ent.current_level, ent.max_level])


## Intentional debug bypass: directly applies lethal damage on player entity for death-flow verification.
func _debug_kill_player() -> void:
	var ent: Entity = _find_player_entity()
	if ent == null:
		_log("找不到 character 组玩家实体")
		return
	if ent.is_dead:
		_log("角色已死亡")
		return
	var dd: DamageData = DamageData.new()
	dd.direction = Vector2.from_angle(randf() * TAU)
	ent.apply_damage(999999.0, dd)
	_log("已对角色造成 999999 伤害（随机受击方向）")
