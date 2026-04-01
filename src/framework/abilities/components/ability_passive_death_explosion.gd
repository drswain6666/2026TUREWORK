## 被动自爆（死亡爆炸）
##
## [b]流程[/b]
## [br]1. [method _activate]：监听施法者 [signal Entity.died]（[code]CONNECT_ONE_SHOT[/code]）。
## [br]2. [signal Entity.died] 时 [code]call_deferred[/code] 调用 [method Ability.begin_death_triggered_cast]，走完整 [windup/active/recovery] 时间轴（与 [member AbilityStats] 三段时间一致）；避免与 [method AbilityController.on_owner_died] 同帧 [method Ability.interrupt] 冲突。
## [br]3. [b]前摇开始[/b]时播放可选爆炸 VFX（[method play_death_cast_windup_vfx]）。
## [br]4. [b]生效段[/b]由父 [Ability.hitbox_toggle] 打开同级 [HitboxSpawner]；检测到本组件后 [HitboxSpawner] 会自动使用「入树后扫重叠 + 施法者世界中心挂关卡层」路径，策划只需配置 Spawner 形状与数值。
## [br]5. 本组件不参与三阶段 [method AbilityComponent.activate] 调度（[method should_execute_in_phase] 恒为 false），仅负责死亡监听与 VFX。
class_name AbilityPassiveDeathExplosion
extends AbilityComponent


func should_execute_in_phase(_phase: Ability.CastPhase) -> bool:
	return false


@export_group("表现")
## 未指定则不播放爆炸特效（于死亡施法 [b]前摇起点[/b] 与技能时间轴对齐触发）。
@export var explosion_vfx_scene: PackedScene


func _activate(context: AbilityContext) -> void:
	var caster: Node = context.caster
	if caster == null or not caster.has_signal("died"):
		push_warning("[AbilityPassiveDeathExplosion] 需要带 died 信号的施法者")
		return
	caster.died.connect(_on_owner_died.bind(context), CONNECT_ONE_SHOT)


func _on_owner_died(_dead: Node, context: AbilityContext) -> void:
	var ability: Ability = context.ability
	if ability == null or ability.stats == null:
		return
	if ability.stats.damage_strategy == null:
		push_warning("[AbilityPassiveDeathExplosion] 技能未配置 damage_strategy: %s" % ability.name)
		return
	if _find_hitbox_spawner(ability) == null:
		push_warning("[AbilityPassiveDeathExplosion] 技能下缺少 HitboxSpawner 子节点，无法结算自爆")
		return
	ability.call_deferred("begin_death_triggered_cast", context)


## 由 [Ability] 在死亡施法时间轴起点调用；勿直接当通用 API。
func play_death_cast_windup_vfx(context: AbilityContext) -> void:
	if context == null:
		return
	var caster := context.caster as Entity
	if not is_instance_valid(caster):
		return
	var ability: Ability = context.ability
	var linger: float = 1.0 / 60.0
	if ability and ability.stats:
		linger = maxf(linger, ability.stats.get_clamped_active_duration())
	_spawn_explosion_vfx(_resolve_explosion_origin(caster), linger)


func _find_hitbox_spawner(ability: Ability) -> HitboxSpawner:
	for c: Node in ability.get_children():
		if c is HitboxSpawner:
			return c as HitboxSpawner
	return null


func _resolve_explosion_origin(caster: Entity) -> Vector2:
	if not is_instance_valid(caster):
		return Vector2.ZERO
	return caster.global_position


func _spawn_explosion_vfx(origin: Vector2, linger_seconds: float) -> void:
	var scene: PackedScene = explosion_vfx_scene
	if scene == null:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var inst: Node = scene.instantiate()
	var root: Node = tree.current_scene
	if root == null:
		root = tree.root
	root.add_child(inst)
	if inst is Node2D:
		(inst as Node2D).global_position = origin

	var aspr: AnimatedSprite2D = _find_animated_sprite(inst)
	if aspr != null and aspr.sprite_frames != null:
		var anim_name: StringName = &"default"
		if not aspr.sprite_frames.has_animation(anim_name):
			var names: PackedStringArray = aspr.sprite_frames.get_animation_names()
			if names.size() > 0:
				anim_name = names[0]
			else:
				aspr = null
		if aspr != null:
			var inst_sprite: Node = inst
			aspr.animation_finished.connect(
				func () -> void:
					if is_instance_valid(inst_sprite):
						inst_sprite.queue_free(),
				CONNECT_ONE_SHOT
			)
			aspr.play(anim_name)
			return

	var p: CPUParticles2D = _find_cpu_particles(inst)
	if p:
		p.emitting = true
	var inst_ref: Variant = inst
	tree.create_timer(linger_seconds, false).timeout.connect(
		func () -> void:
			var node: Node = inst_ref as Node
			if is_instance_valid(node):
				node.queue_free()
	)


func _find_animated_sprite(n: Node) -> AnimatedSprite2D:
	if n is AnimatedSprite2D:
		return n as AnimatedSprite2D
	for c in n.get_children():
		var inner: AnimatedSprite2D = _find_animated_sprite(c)
		if inner != null:
			return inner
	return null


func _find_cpu_particles(n: Node) -> CPUParticles2D:
	for c in n.get_children():
		if c is CPUParticles2D:
			return c as CPUParticles2D
		var inner: CPUParticles2D = _find_cpu_particles(c)
		if inner:
			return inner
	return null
