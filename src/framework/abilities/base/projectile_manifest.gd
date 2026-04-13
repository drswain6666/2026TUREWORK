class_name ProjectileManifest
extends AbilityManifest

const BuffRuntimeGatewayScript = preload("res://src/framework/buffs/buff_runtime_gateway.gd")

@export var damage: float = 10.0
@export var speed: float = 20.0
@export var target_group: String = ""
@export var max_distance: float = 1000.0
@export var rotating: bool = false
@export var rotation_speed: float = 180.0
@export var hit_sound: AudioConfig
@export var hit_buff: BuffData
@export var hit_buff_required_skill_id: StringName = &""
@export var hit_buff_required_skill_level: int = 1

var current_dir: Vector2 = Vector2.ZERO
var current_distance: float = 0.0

signal projectile_hit(target: Node)
signal projectile_fired()


func activate(p_context: AbilityContext) -> void:
	context = p_context
	projectile_fired.emit()

	var caster_team: String = "Neutral"
	var hurtbox: Hurtbox = p_context.caster.get_component(Hurtbox)
	if hurtbox:
		caster_team = hurtbox.team
	elif p_context.caster.is_in_group("character"):
		caster_team = "Character"
	elif p_context.caster.is_in_group("enemy"):
		caster_team = "Enemy"

	var spawner: HitboxSpawner = get_node_or_null("HitboxSpawner")
	var active_hitbox: Hitbox = null
	if spawner != null and spawner is HitboxSpawner:
		active_hitbox = spawner.spawn_hitbox(caster_team, p_context.ability)
	else:
		var hitbox: Hitbox = get_node_or_null("Hitbox")
		if hitbox != null and hitbox is Hitbox:
			active_hitbox = hitbox
			active_hitbox.damage_amount = damage
			active_hitbox.team = caster_team

	if active_hitbox:
		active_hitbox.hit_hurtbox.connect(_on_hitbox_hit)

	if p_context.targets.size() > 0:
		var target_pos: Vector2 = p_context.get_target_position(0)
		if target_pos == Vector2.INF:
			push_warning("[ProjectileManifest] Invalid target position, fallback to caster facing")
			current_dir = p_context.caster.facing_direction if p_context.caster else Vector2.RIGHT
		else:
			current_dir = (target_pos - global_position).normalized()
			look_at(target_pos)


func _process(delta: float) -> void:
	var movement: Vector2 = current_dir * speed * delta
	current_distance += movement.length()
	global_position += movement

	if rotating:
		rotate(deg_to_rad(rotation_speed * delta))

	if current_distance >= max_distance:
		queue_free()


## 命中瞬间：停飞、隐藏整棵表现子树，并摘掉飞行 Hitbox 的监听，避免同帧多受击盒重入或 queue_free 前再移动一帧仍可见。
func _stop_flying_and_hide_for_hit() -> void:
	set_process(false)
	hide()
	var sp: HitboxSpawner = get_node_or_null("HitboxSpawner") as HitboxSpawner
	var hb: Hitbox = sp.spawned_hitbox if sp != null else null
	if hb == null:
		hb = get_node_or_null("Hitbox") as Hitbox
	if hb != null:
		if hb.hit_hurtbox.is_connected(_on_hitbox_hit):
			hb.hit_hurtbox.disconnect(_on_hitbox_hit)
		# 命中回调来自 Area2D 信号链路，同步改 monitoring 会触发 physics flush 报错
		hb.set_deferred("monitoring", false)


func _on_hitbox_hit(hurtbox: Hurtbox) -> void:
	_stop_flying_and_hide_for_hit()
	if hurtbox != null and hurtbox.entity != null:
		projectile_hit.emit(hurtbox.entity)
		_apply_hit_buff(hurtbox.entity)

	if hit_sound != null:
			AudioEventBus.emit_request_play_sfx_sound(hit_sound, global_position)

	queue_free()


func _apply_hit_buff(target: Node) -> void:
	if hit_buff == null:
		return
	if not _can_apply_hit_buff():
		return
	var source: Node = context.caster if context != null else null
	BuffRuntimeGatewayScript.try_apply(target, hit_buff, source, "ProjectileManifest")


func _can_apply_hit_buff() -> bool:
	if hit_buff_required_skill_id.is_empty():
		return true
	if context == null or context.caster == null:
		return false
	if not context.caster.has_method("get_component"):
		return false
	var ability_controller: AbilityController = context.caster.get_component(AbilityController) as AbilityController
	if ability_controller == null:
		return false
	return ability_controller.get_skill_level(hit_buff_required_skill_id) >= maxi(1, hit_buff_required_skill_level)
