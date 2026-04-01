## 性能档位 S0–S4：默认由调试控制台「性能测试」侧栏调用 [method set_tier]。
## [br]可选：开启 [member keyboard_shortcuts_enabled] 后 F5–F9 / 小键盘 0–4 切换档位（勿用主键盘 1–6，会与物品栏冲突）。
##
## S0：清怪；S1：刷 enemy_count 只并冻结；S2–S4：解冻。
class_name EnemyPerfHarness
extends Node

const GROUP_PERF_SPAWNED: StringName = &"perf_spawned_enemy"

enum PerfTier { S0, S1, S2, S3, S4 }

@export var keyboard_shortcuts_enabled: bool = false
@export var enemy_scene: PackedScene
@export var enemy_count: int = 90
@export var entity_layer_path: NodePath = ^"../EntityLayer"
@export var spawn_center_offset: Vector2 = Vector2(200, 0)
@export var grid_spacing: float = 26.0
@export var grid_cols: int = 10

var _tier: PerfTier = PerfTier.S0
var _entity_layer: Node2D = null


func _scene_tree() -> SceneTree:
	if is_inside_tree():
		return get_tree()
	return Engine.get_main_loop() as SceneTree


func _ready() -> void:
	set_process_unhandled_input(true)
	if enemy_scene == null:
		enemy_scene = preload("res://src/content/entities/enemies/skeleton/skeleton.tscn") as PackedScene
	_entity_layer = get_node_or_null(entity_layer_path) as Node2D
	if _entity_layer == null and get_parent() != null:
		_entity_layer = get_parent().get_node_or_null("EntityLayer") as Node2D
	if _entity_layer == null:
		push_error("[EnemyPerfHarness] 未解析到 EntityLayer，检查 entity_layer_path（应为 ../EntityLayer）")


func _unhandled_input(event: InputEvent) -> void:
	if not keyboard_shortcuts_enabled:
		return
	if not (event is InputEventKey):
		return
	var ek: InputEventKey = event as InputEventKey
	if not ek.pressed or ek.echo:
		return
	var k: Key = ek.physical_keycode
	if k == KEY_NONE:
		k = ek.keycode
	var tier: int = -1
	match k:
		KEY_F5, KEY_KP_0:
			tier = int(PerfTier.S0)
		KEY_F6, KEY_KP_1:
			tier = int(PerfTier.S1)
		KEY_F7, KEY_KP_2:
			tier = int(PerfTier.S2)
		KEY_F8, KEY_KP_3:
			tier = int(PerfTier.S3)
		KEY_F9, KEY_KP_4:
			tier = int(PerfTier.S4)
	if tier < 0:
		return
	set_tier(tier as PerfTier)
	get_viewport().set_input_as_handled()


func on_perf_level_started() -> void:
	if not is_inside_tree():
		call_deferred("on_perf_level_started")
		return
	set_tier(PerfTier.S0)


func set_tier(tier: PerfTier) -> void:
	_tier = tier
	match tier:
		PerfTier.S0:
			_clear_spawned()
		PerfTier.S1:
			_request_spawn_for_tier(true)
		PerfTier.S2, PerfTier.S3, PerfTier.S4:
			_request_spawn_for_tier(false)


func _request_spawn_for_tier(freeze: bool) -> void:
	var tree: SceneTree = _scene_tree()
	if tree == null:
		return
	var nodes: Array[Node] = tree.get_nodes_in_group(GROUP_PERF_SPAWNED)
	if nodes.size() == enemy_count:
		_apply_freeze(freeze)
		return
	for n: Node in nodes:
		if is_instance_valid(n):
			# 先从组移除再 queue_free：否则 deferred 刷怪同一 idle 阶段仍会 [method get_nodes_in_group] 到待删节点，
			# [_apply_freeze(false)] 会短暂解冻它们，带来物理/AI 副作用。
			n.remove_from_group(GROUP_PERF_SPAWNED)
			n.queue_free()
	call_deferred("_deferred_spawn_grid", freeze)


func _deferred_spawn_grid(freeze: bool) -> void:
	if enemy_scene == null or _entity_layer == null:
		push_warning("[EnemyPerfHarness] 缺少 enemy_scene 或 EntityLayer")
		return
	var tree: SceneTree = _scene_tree()
	if tree == null:
		return
	var center: Vector2 = spawn_center_offset
	var ch: Node2D = tree.get_first_node_in_group("character") as Node2D
	if ch != null:
		center = ch.global_position + spawn_center_offset
	var half_w: float = (float(grid_cols) - 1.0) * grid_spacing * 0.5
	for i: int in enemy_count:
		var row: int = int(float(i) / float(grid_cols))
		var col: int = i % grid_cols
		var inst: Node = enemy_scene.instantiate()
		inst.add_to_group(GROUP_PERF_SPAWNED)
		if inst is Node2D:
			var n2: Node2D = inst as Node2D
			n2.global_position = center + Vector2(float(col) * grid_spacing - half_w, float(row) * grid_spacing)
		_entity_layer.add_child(inst)
	_apply_freeze(freeze)


func _apply_freeze(freeze: bool) -> void:
	var mode: Node.ProcessMode = Node.PROCESS_MODE_DISABLED if freeze else Node.PROCESS_MODE_INHERIT
	_set_spawned_process_mode(mode)


func _clear_spawned() -> void:
	var tree: SceneTree = _scene_tree()
	if tree == null:
		return
	for n: Node in tree.get_nodes_in_group(GROUP_PERF_SPAWNED):
		if is_instance_valid(n):
			n.remove_from_group(GROUP_PERF_SPAWNED)
			n.queue_free()


func _set_spawned_process_mode(mode: Node.ProcessMode) -> void:
	var tree: SceneTree = _scene_tree()
	if tree == null:
		return
	for n: Node in tree.get_nodes_in_group(GROUP_PERF_SPAWNED):
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			n.process_mode = mode
