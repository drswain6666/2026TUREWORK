## 内嵌被动：击杀者用普攻击杀敌人时，在阵亡位置对周围造成 AOE。
## 爆炸形状优先来自本组件下配置的 [HitboxSpawner]（编辑器可视化）；若无模板则回退 [code]parameters.passive_splash_radius[/code] 圆形。
class_name AbilityEmbeddedKillSplash
extends AbilityEmbeddedPassiveComponent

## 普攻击杀被动爆炸时在阵亡点播放的表现（与伤害 holder 分离，避免被短时清理裁掉）。
@export var splash_vfx_scene: PackedScene

## 指定用作被动爆炸形状的 [HitboxSpawner]；留空则使用**第一个**子节点 [HitboxSpawner]。
@export var passive_splash_shape_path: NodePath = ^"PassiveSplashShape"

var _caster: Node = null
var _host: Ability = null


func register_passive(caster: Node, host_ability: Ability) -> void:
	unregister_passive()
	_caster = caster
	_host = host_ability
	if not CombatEventBus.enemy_slain.is_connected(_on_enemy_slain):
		CombatEventBus.enemy_slain.connect(_on_enemy_slain)


func unregister_passive() -> void:
	if CombatEventBus.enemy_slain.is_connected(_on_enemy_slain):
		CombatEventBus.enemy_slain.disconnect(_on_enemy_slain)
	_caster = null
	_host = null


func _on_enemy_slain(victim: Node, killer: Node, killed_by_basic_attack: bool) -> void:
	if not killed_by_basic_attack:
		return
	if killer != _caster or not is_instance_valid(_caster):
		return
	if _host == null or not is_instance_valid(_host) or _host.stats == null:
		return
	if not is_instance_valid(victim):
		return
	var pos: Vector2 = victim.global_position
	if victim is Entity:
		pos = (victim as Entity).get_physics_position()
	_spawn_splash(pos)


func _get_passive_splash_shape_template() -> HitboxSpawner:
	if not passive_splash_shape_path.is_empty():
		var n: Node = get_node_or_null(passive_splash_shape_path)
		if n is HitboxSpawner:
			return n as HitboxSpawner
	for c in get_children():
		if c is HitboxSpawner:
			return c as HitboxSpawner
	return null


func _spawn_splash(world_pos: Vector2) -> void:
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return
	var parent: Node = tree.current_scene
	var layer: Node = parent.get_node_or_null("EntityLayer")
	if layer is Node2D:
		parent = layer
	if splash_vfx_scene:
		var vfx_inst: Node = splash_vfx_scene.instantiate()
		if vfx_inst is Node2D:
			var vfx_2d: Node2D = vfx_inst as Node2D
			vfx_2d.global_position = world_pos
			parent.add_child(vfx_2d)
		else:
			push_warning("AbilityEmbeddedKillSplash: splash_vfx_scene root must be Node2D.")
			vfx_inst.queue_free()
	var holder: Node2D = Node2D.new()
	holder.global_position = world_pos
	parent.add_child(holder)
	var sp: HitboxSpawner = HitboxSpawner.new()
	var tmpl: HitboxSpawner = _get_passive_splash_shape_template()
	if tmpl:
		sp.copy_shape_settings_from(tmpl)
	else:
		sp.shape_type = HitboxSpawner.ShapeType.CIRCLE
		var params_fb: Dictionary = _host.stats.parameters if _host and _host.stats else {}
		sp.radius = maxf(8.0, float(params_fb.get("passive_splash_radius", 72.0)))
	# 阵亡点世界 AOE：几何不随施法者当前朝向旋转（与 PassiveSplashShape 模板一致）。
	sp.placement_type = HitboxSpawner.SpawnerPlacementType.FIXED_LOCAL
	holder.add_child(sp)
	var caster_team: String = "Neutral"
	var hb: Hurtbox = _caster.get_component(Hurtbox) as Hurtbox
	if hb:
		caster_team = hb.team
	elif _caster.is_in_group("character"):
		caster_team = "Character"
	var caster_entity: Entity = (_caster as Entity) if _caster is Entity else null
	var explosion: Hitbox = sp.spawn_hitbox(caster_team, _host, caster_entity, true)
	if explosion == null:
		holder.queue_free()
		return
	if _host.stats:
		explosion.damage_source_skill_id = _host.stats.skill_id
	await tree.process_frame
	await tree.physics_frame
	await tree.physics_frame
	if is_instance_valid(explosion):
		explosion.apply_overlapping_hurtboxes_now()
	await tree.create_timer(0.12, false).timeout
	if is_instance_valid(holder):
		holder.queue_free()
