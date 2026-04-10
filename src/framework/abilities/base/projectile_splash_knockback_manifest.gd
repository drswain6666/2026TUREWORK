## 命中后扇形溅射击退弹 (Projectile + sector splash)
##
## 飞行段：仅对技能上下文中的**主目标**（[member AbilityContext.targets] 首位实体）结算伤害与击退，路径上其他单位穿透。
## 第二段：在命中点生成扇形 [Hitbox]，**仅击退、不造成伤害**；击退方向与飞行段一致，为「施法者 → 受击者」（默认 [Hitbox] 击退原点）。
class_name ProjectileSplashKnockbackManifest
extends ProjectileManifest

## 溅射半径（扇形半径）；在本 Manifest 场景配置，不从技能 parameters 读取。
@export var splash_radius: float = 140.0
## 扇形张角（度）
@export var splash_sector_angle: float = 100.0
## 溅射击退力度
@export var splash_knockback: float = 420.0
## 溅射 Hitbox 存活时间（秒）
@export var splash_hitbox_lifetime: float = 0.12
@export_subgroup("溅射范围可视（调试用）")
## 命中后在扇形溅射位置绘制半透明扇形，便于对齐半径/角度；发布前请关闭。
@export var splash_shape_visible: bool = false
@export var splash_debug_fill: Color = Color(1.0, 0.55, 0.12, 0.3)
@export var splash_debug_outline: Color = Color(1.0, 0.35, 0.0, 0.9)
@export var splash_debug_outline_width: float = 2.0
## 调试图形保留秒数（可与 [member splash_hitbox_lifetime] 不同；Hitbox 仍按 lifetime 移除）。
@export var splash_debug_hold_seconds: float = 2.0
@export_subgroup("主目标命中（与溅射无关）")
## 飞行段**主目标**受击时在世界坐标播放的场景（如序列帧爆炸）。挂到当前场景根，不随本 Manifest 销毁。
## [br]扇形溅射与飞行 Hitbox 的受击闪/僵直等均由子节点 [HitEffectComponent]（与 [HitboxSpawner] 约定一致）提供；溅射击退力度见 [member splash_knockback]。
@export var primary_hit_world_vfx: PackedScene

var _flight_hitbox: Hitbox = null
var _splash_sector_spawner: HitboxSpawner = null


func activate(p_context: AbilityContext) -> void:
	super.activate(p_context)

	var sp: HitboxSpawner = get_node_or_null("HitboxSpawner") as HitboxSpawner
	if sp:
		_flight_hitbox = sp.spawned_hitbox
		if _flight_hitbox != null:
			var primary: Node2D = p_context.get_target_node()
			if primary == null and p_context.has_targets():
				var t: Variant = p_context.get_target()
				if t is Node:
					primary = t as Node2D
			_flight_hitbox.damage_deal_entity = primary


func _on_hitbox_hit(hurtbox: Hurtbox) -> void:
	if hurtbox.entity:
		projectile_hit.emit(hurtbox.entity)
		_apply_hit_buff(hurtbox.entity)

	if hit_sound != null:
			AudioEventBus.emit_request_play_sfx_sound(hit_sound, global_position)

	set_process(false)

	var impact: Vector2 = global_position
	if hurtbox.entity and hurtbox.entity is Entity:
		impact = (hurtbox.entity as Entity).get_physics_position()

	_spawn_primary_hit_world_vfx_at(impact)

	if _flight_hitbox != null and is_instance_valid(_flight_hitbox):
		if _flight_hitbox.hit_hurtbox.is_connected(_on_hitbox_hit):
			_flight_hitbox.hit_hurtbox.disconnect(_on_hitbox_hit)
		_flight_hitbox.queue_free()
		_flight_hitbox = null

	for child in get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			(child as Node2D).visible = false

	global_position = impact
	global_rotation = current_dir.angle()

	var caster_team: String = "Neutral"
	if context and context.caster:
		var caster_hb: Hurtbox = context.caster.get_component(Hurtbox)
		if caster_hb:
			caster_team = caster_hb.team
		elif context.caster.is_in_group("character"):
			caster_team = "Character"
		elif context.caster.is_in_group("enemy"):
			caster_team = "Enemy"

	_splash_sector_spawner = HitboxSpawner.new()
	add_child(_splash_sector_spawner)
	_splash_sector_spawner.shape_type = HitboxSpawner.ShapeType.SECTOR
	_splash_sector_spawner.radius = splash_radius
	_splash_sector_spawner.sector_angle = splash_sector_angle
	_splash_sector_spawner.position = Vector2.ZERO

	var splash_hb: Hitbox = _splash_sector_spawner.spawn_hitbox(caster_team, context.ability if context else null, null, true)
	if splash_hb == null:
		queue_free()
		return

	splash_hb.damage_strategy = null
	splash_hb.damage_amount = 0.0
	splash_hb.damage_deal_entity = null
	splash_hb.knockback_force = splash_knockback
	_apply_hit_effect_to_splash_hitbox(splash_hb)

	if splash_shape_visible and _splash_sector_spawner != null:
		var pts: PackedVector2Array = _splash_sector_spawner._generate_points()
		if pts.size() > 2:
			var fill: Polygon2D = Polygon2D.new()
			fill.name = "SplashDebugFill"
			fill.z_index = 200
			fill.color = splash_debug_fill
			fill.polygon = pts
			add_child(fill)
			var outline: Line2D = Line2D.new()
			outline.name = "SplashDebugOutline"
			outline.z_index = 201
			outline.width = splash_debug_outline_width
			outline.default_color = splash_debug_outline
			var closed: PackedVector2Array = pts.duplicate()
			closed.append(pts[0])
			outline.points = closed
			add_child(outline)

	_deferred_splash_resolve(splash_hb)


func _apply_hit_effect_to_splash_hitbox(splash_hb: Hitbox) -> void:
	var effect_comp: Node = get_node_or_null("HitEffectComponent")
	if effect_comp and "hit_effect_data" in effect_comp and effect_comp.hit_effect_data:
		splash_hb.hit_effect_data = effect_comp.hit_effect_data
		splash_hb.suppress_default_hit_effect = false
		return
	if ResourceLoader.exists(Hitbox.DEFAULT_HIT_EFFECT_PATH):
		splash_hb.hit_effect_data = load(Hitbox.DEFAULT_HIT_EFFECT_PATH) as HitEffectData
		splash_hb.suppress_default_hit_effect = false
	else:
		splash_hb.hit_effect_data = null
		splash_hb.suppress_default_hit_effect = true


func _deferred_splash_resolve(splash_hb: Hitbox) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		queue_free()
		return
	await tree.process_frame
	await tree.physics_frame
	await tree.physics_frame
	if is_instance_valid(splash_hb):
		splash_hb.apply_overlapping_hurtboxes_now()
	await tree.create_timer(splash_hitbox_lifetime, false).timeout
	if _splash_sector_spawner != null and is_instance_valid(_splash_sector_spawner):
		_splash_sector_spawner.queue_free()
		_splash_sector_spawner = null

	var extra_wait: float = 0.0
	if splash_shape_visible and splash_debug_hold_seconds > splash_hitbox_lifetime:
		extra_wait = splash_debug_hold_seconds - splash_hitbox_lifetime
	if extra_wait > 0.0:
		await tree.create_timer(extra_wait, false).timeout

	queue_free()


func _spawn_primary_hit_world_vfx_at(world_pos: Vector2) -> void:
	if primary_hit_world_vfx == null:
		return
	var vfx_node: Node = primary_hit_world_vfx.instantiate()
	if vfx_node == null:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var scene_root: Node = tree.current_scene
	if scene_root == null:
		scene_root = tree.root
	if scene_root == null:
		return
	scene_root.add_child(vfx_node)
	if vfx_node is Node2D:
		(vfx_node as Node2D).global_position = world_pos
	if vfx_node.has_method("restart"):
		vfx_node.call_deferred("restart")
	else:
		var spr: AnimatedSprite2D = vfx_node.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if spr and spr.sprite_frames and spr.sprite_frames.has_animation("default"):
			spr.play("default")
	var vfx_wr: WeakRef = weakref(vfx_node)
	tree.create_timer(3.0, false).timeout.connect(_queue_free_vfx_if_valid.bind(vfx_wr), CONNECT_ONE_SHOT)


func _queue_free_vfx_if_valid(wr: WeakRef) -> void:
	var n: Variant = wr.get_ref()
	if n is Node and is_instance_valid(n):
		(n as Node).queue_free()
