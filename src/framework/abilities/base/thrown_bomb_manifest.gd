## 投掷炸弹表现 (Thrown Bomb Manifest)
##
## 沿抛物线飞向 [AbilityContext] 中的地面目标点，落地后在落点用 [HitboxSpawner] 产生圆形爆炸伤害。
## [br][br]
## [b]数据边界：[/b]抛物线高度、飞行时间、爆炸半径、落地特效、空中自旋等均由[b]本 Manifest 场景[/b] [code]@export[/code] 配置，策划改手雷即改对应 [code].tscn[/code]。[b]不从[/b] [AbilityStats.parameters] 读取上述字段。爆炸伤害仍由技能的 [member AbilityStats.damage_strategy] 经 [HitboxSpawner] 注入（与技能 .tres / 导表一致）。
class_name ThrownBombManifest
extends AbilityManifest

@export_group("落点地面特效")
## 落地瞬间在目标点实例化的场景（爆炸光圈、碎片等）。
## [br]根节点建议为 [Node2D]。若实现 [method restart]，会在 [method Node.add_child] 之后 [method call_deferred] 调用，以便 [code]@onready[/code] 与计时器已就绪；否则会尝试点燃子树中的粒子，并在约 3 秒内兜底 [method Node.queue_free]。
@export var ground_explosion_vfx: PackedScene
## 相对落点世界坐标的偏移，叠加到落地特效的 [member Node2D.global_position]。
@export var ground_explosion_vfx_offset: Vector2 = Vector2.ZERO

@export_group("飞行")
@export_subgroup("轨迹")
## 抛物线峰值高度（像素）。竖直偏移为 [code]4 × h × t × (1 - t)[/code]，[code]t[/code] 从 0（起点）到 1（落点）。
@export_range(0.0, 2000.0, 1.0, "or_greater") var arc_height: float = 72.0
## 从发射到落地的飞行时长（秒）。过小会在运行时钳到 [code]0.05[/code]，避免除零。
@export_range(0.05, 60.0, 0.01, "or_greater") var flight_duration: float = 0.55

@export_subgroup("爆炸判定")
## 落地爆炸圆形伤害半径（像素）。激活时会写入同节点下 [HitboxSpawner] 的 [member HitboxSpawner.radius]（若存在）。
@export_range(8.0, 2000.0, 1.0, "or_greater") var explosion_radius: float = 56.0
## 爆炸用 [Hitbox] 存活时间（秒）。超时后销毁 Hitbox，并结束本 Manifest 节点生命周期（与音效、落地特效流程衔接）。
@export_range(0.0, 5.0, 0.01, "or_greater") var explosion_hitbox_lifetime: float = 0.12
## 落地并产生爆炸判定时播放的命中音效（经 [AudioController]）。
@export var hit_sound: AudioConfig

@export_subgroup("空中旋转")
## 是否启用飞行中的额外自旋。
@export var air_spin_enabled: bool = true
## 自转角速度（度/秒）。正值逆时针（Godot 2D）；负值顺时针。根节点对齐切线；若有子节点 [code]Sprite2D[/code] 则只旋转载体，否则自旋叠在根节点上。
@export_range(-2880.0, 2880.0, 1.0) var air_spin_deg_per_sec: float = 540.0

@export_subgroup("地面影子")
## 沿起点—落点地面投影显示椭圆影，随抛物线高度缩小、变淡，减轻「飘」感。
@export var ground_shadow_enabled: bool = true
## 影子在地面（[code]t=0/1[/code]）时的近似宽度（像素）。
@export_range(4.0, 160.0, 1.0, "or_greater") var ground_shadow_width: float = 30.0
## 轨迹最高点处相对地面的缩放（越小越高越「远」）。
@export_range(0.12, 1.0, 0.01) var ground_shadow_peak_scale: float = 0.48
@export_range(0.08, 0.85, 0.01) var ground_shadow_alpha_floor: float = 0.3
@export_range(0.12, 0.95, 0.01) var ground_shadow_alpha_ceiling: float = 0.55

@export_subgroup("飞行尾迹 (GPU)")
## 为真时使用子节点 [code]FlightTrailGpu[/code]（[GPUParticles2D]），或在没有该节点时按 [member flight_trail_gpu_scene] / 默认场景实例化。
@export var flight_trail_gpu_enabled: bool = true

@export_group("调试")
## 为真时在落点绘制半透明多边形圈（约 1 秒），便于确认爆炸位置与半径；调完特效后关掉。
@export var debug_show_land_marker: bool = false
## 仅当场景中不存在 [code]FlightTrailGpu[/code] 时使用；根或子树内需含 [GPUParticles2D]。
@export var flight_trail_gpu_scene: PackedScene

const _DEFAULT_FLIGHT_TRAIL_GPU_SCENE: PackedScene = preload("res://src/content/vfx/thrown_bomb_flight_trail_gpu.tscn")

const _GROUND_SHADOW_TEX_W: int = 32
const _GROUND_SHADOW_TEX_H: int = 12

var _t: float = 0.0
var _start_global: Vector2 = Vector2.ZERO
var _land_global: Vector2 = Vector2.ZERO
var _exploded: bool = false
var _hitbox_spawner: HitboxSpawner = null
var _explosion_hitbox: Hitbox = null
## 激活时等于 [member ground_explosion_vfx]（预留运行时替换位，当前不读技能 parameters）。
var _ground_explosion_vfx_effective: PackedScene = null
## 用于自旋的精灵子节点（与根节点切线朝向解耦）；无则使用 [_air_spin_accum] 叠在根 [member Node2D.rotation] 上。
var _visual_spin_node: Node2D = null
var _air_spin_accum: float = 0.0
var _ground_shadow: Sprite2D = null
var _flight_trail_gpu: GPUParticles2D = null


func _ready() -> void:
	_hitbox_spawner = get_node_or_null("HitboxSpawner") as HitboxSpawner
	var spr: Node = get_node_or_null("Sprite2D")
	if spr is Node2D:
		_visual_spin_node = spr as Node2D
	if ground_shadow_enabled:
		_ground_shadow = Sprite2D.new()
		_ground_shadow.name = "GroundShadow"
		_ground_shadow.texture = _create_ground_shadow_texture()
		_ground_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_ground_shadow.z_index = -4
		_ground_shadow.visible = false
		_ground_shadow.top_level = true
		add_child(_ground_shadow)
	if flight_trail_gpu_enabled:
		_flight_trail_gpu = get_node_or_null("FlightTrailGpu") as GPUParticles2D
		if _flight_trail_gpu:
			_flight_trail_gpu.emitting = false
		else:
			var trail_src: PackedScene = flight_trail_gpu_scene
			if trail_src == null:
				trail_src = _DEFAULT_FLIGHT_TRAIL_GPU_SCENE
			var trail_root: Node = trail_src.instantiate()
			if trail_root == null:
				push_warning("ThrownBombManifest: 无法实例化 flight_trail_gpu_scene。")
			else:
				trail_root.name = "FlightTrailGpu"
				_flight_trail_gpu = _find_first_gpuparticles2d(trail_root)
				if _flight_trail_gpu == null:
					push_warning("ThrownBombManifest: 尾迹场景中需包含 GPUParticles2D（根节点或子节点）。")
					trail_root.queue_free()
				else:
					add_child(trail_root)
					_flight_trail_gpu.emitting = false
	set_process(false)


func activate(p_context: AbilityContext) -> void:
	context = p_context
	_ground_explosion_vfx_effective = ground_explosion_vfx

	_land_global = p_context.get_target_position(0)
	if _land_global == Vector2.INF or _land_global.is_equal_approx(Vector2.ZERO):
		var caster: Node = p_context.caster
		if caster and "facing_direction" in caster:
			var fd: Vector2 = caster.facing_direction
			if fd.length() < 0.01:
				fd = Vector2.RIGHT
			_land_global = global_position + fd.normalized() * 120.0
		else:
			_land_global = global_position + Vector2.RIGHT * 120.0

	_start_global = global_position
	if _hitbox_spawner:
		_hitbox_spawner.radius = explosion_radius

	_t = 0.0
	_air_spin_accum = 0.0
	if _visual_spin_node:
		_visual_spin_node.rotation = 0.0
	_exploded = false
	if _ground_shadow:
		_ground_shadow.visible = true
	if _flight_trail_gpu:
		_flight_trail_gpu.emitting = true
		_flight_trail_gpu.restart()
	set_process(true)


func _process(delta: float) -> void:
	if _exploded:
		return
	if flight_duration <= 0.0:
		flight_duration = 0.05
	_t += delta / flight_duration
	if _t >= 1.0:
		_t = 1.0
		global_position = _sample_parabola(_start_global, _land_global, arc_height, _t)
		_update_ground_shadow()
		_finish_flight()
		return

	global_position = _sample_parabola(_start_global, _land_global, arc_height, _t)
	var next_t: float = clampf(_t + 0.016 / flight_duration, 0.0, 1.0)
	var next_pos: Vector2 = _sample_parabola(_start_global, _land_global, arc_height, next_t)
	var tangent: Vector2 = next_pos - global_position
	var spin_step: float = (deg_to_rad(air_spin_deg_per_sec) * delta) if air_spin_enabled else 0.0
	if _visual_spin_node:
		if tangent.length_squared() > 0.0001:
			rotation = tangent.angle()
		if air_spin_enabled:
			_visual_spin_node.rotation += spin_step
	else:
		if air_spin_enabled:
			_air_spin_accum += spin_step
		if tangent.length_squared() > 0.0001:
			rotation = tangent.angle() + (_air_spin_accum if air_spin_enabled else 0.0)
	_update_ground_shadow()


func _sample_parabola(s: Vector2, l: Vector2, peak_h: float, t: float) -> Vector2:
	var flat: Vector2 = s.lerp(l, t)
	return flat + Vector2.UP * (4.0 * peak_h * t * (1.0 - t))


func _parabola_clearance_h(t: float, peak_h: float) -> float:
	return 4.0 * peak_h * t * (1.0 - t)


func _update_ground_shadow() -> void:
	if _ground_shadow == null:
		return
	var flat: Vector2 = _start_global.lerp(_land_global, _t)
	_ground_shadow.global_position = flat
	_ground_shadow.global_rotation = 0.0
	var h: float = _parabola_clearance_h(_t, arc_height)
	var h_max: float = maxf(arc_height, 0.001)
	var h_ratio: float = clampf(h / h_max, 0.0, 1.0)
	var size_scale: float = lerpf(1.0, ground_shadow_peak_scale, h_ratio)
	var base_sx: float = ground_shadow_width / float(_GROUND_SHADOW_TEX_W)
	var base_sy: float = (ground_shadow_width * 0.35) / float(_GROUND_SHADOW_TEX_H)
	_ground_shadow.scale = Vector2(base_sx * size_scale, base_sy * size_scale)
	var a: float = lerpf(ground_shadow_alpha_ceiling, ground_shadow_alpha_floor, h_ratio)
	_ground_shadow.modulate = Color(0, 0, 0, a)


func _create_ground_shadow_texture() -> ImageTexture:
	var img: Image = Image.create(_GROUND_SHADOW_TEX_W, _GROUND_SHADOW_TEX_H, false, Image.FORMAT_RGBA8)
	var w: int = _GROUND_SHADOW_TEX_W
	var h: int = _GROUND_SHADOW_TEX_H
	for y: int in range(h):
		for x: int in range(w):
			var u: float = (float(x) + 0.5) / float(w) * 2.0 - 1.0
			var v: float = (float(y) + 0.5) / float(h) * 2.0 - 1.0
			if (u * u) + (v * v) <= 0.95:
				img.set_pixel(x, y, Color.WHITE)
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


func _finish_flight() -> void:
	if _ground_shadow:
		_ground_shadow.visible = false
	if _flight_trail_gpu:
		_flight_trail_gpu.emitting = false
	_exploded = true
	set_process(false)
	global_position = _land_global
	rotation = 0.0

	if hit_sound:
		AudioController.play(hit_sound, global_position)

	_spawn_debug_land_marker(global_position)
	_spawn_ground_explosion_vfx_at(global_position + ground_explosion_vfx_offset)

	if _hitbox_spawner == null:
		queue_free()
		return

	var caster_team: String = "Neutral"
	if context and context.caster:
		var hb: Hurtbox = context.caster.get_component(Hurtbox)
		if hb:
			caster_team = hb.team
		elif context.caster.is_in_group("character"):
			caster_team = "Character"
		elif context.caster.is_in_group("enemy"):
			caster_team = "Enemy"

	_explosion_hitbox = _hitbox_spawner.spawn_hitbox(caster_team, context.ability if context else null)
	_deferred_apply_explosion_hits()

	var tree: SceneTree = get_tree()
	if tree:
		await tree.create_timer(explosion_hitbox_lifetime, false).timeout
	if is_instance_valid(_explosion_hitbox):
		_explosion_hitbox.queue_free()
		_explosion_hitbox = null
	queue_free()


func _deferred_apply_explosion_hits() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.physics_frame
	if is_instance_valid(_explosion_hitbox):
		_explosion_hitbox.apply_overlapping_hurtboxes_now()


func _resolve_world_vfx_parent(tree: SceneTree) -> Node:
	if tree == null:
		return null
	var scene_root: Node = tree.current_scene
	if scene_root == null:
		return tree.root
	var layer: Node = scene_root.get_node_or_null("EntityLayer")
	if layer is Node2D:
		return layer
	return scene_root


func _spawn_debug_land_marker(world_pos: Vector2) -> void:
	if not debug_show_land_marker:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var parent_node: Node = _resolve_world_vfx_parent(tree)
	if parent_node == null:
		return
	var marker: Polygon2D = Polygon2D.new()
	marker.name = "DebugLandMarker"
	marker.z_index = 500
	marker.z_as_relative = false
	var r: float = maxf(12.0, explosion_radius)
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(33):
		var a: float = TAU * float(i) / 32.0
		pts.append(Vector2(cos(a), sin(a)) * r)
	marker.polygon = pts
	marker.color = Color(1.0, 0.25, 0.95, 0.4)
	parent_node.add_child(marker)
	if marker is Node2D:
		(marker as Node2D).global_position = world_pos
	tree.create_timer(0.85, false).timeout.connect(marker.queue_free, CONNECT_ONE_SHOT)


func _spawn_ground_explosion_vfx_at(world_pos: Vector2) -> void:
	if _ground_explosion_vfx_effective == null:
		return
	var vfx_node: Node = _ground_explosion_vfx_effective.instantiate()
	if vfx_node == null:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var parent_node: Node = _resolve_world_vfx_parent(tree)
	if parent_node == null:
		return
	parent_node.add_child(vfx_node)
	if vfx_node is Node2D:
		(vfx_node as Node2D).global_position = world_pos
	# 含 @onready 的脚本在 add_child 当帧尚未 _ready，必须延后调用 restart，否则计时器/精灵未初始化。
	if vfx_node.has_method("restart"):
		vfx_node.call_deferred("restart")
	else:
		_kick_particle_bursts_under(vfx_node)
	# 统一兜底回收，避免 restart 未生效或粒子未 one_shot 时残留；特效自身提前 queue_free 也安全。
	var vfx_wr: WeakRef = weakref(vfx_node)
	tree.create_timer(3.0, false).timeout.connect(_queue_free_ground_vfx.bind(vfx_wr), CONNECT_ONE_SHOT)


func _kick_particle_bursts_under(n: Node) -> void:
	if n is CPUParticles2D:
		var cp: CPUParticles2D = n as CPUParticles2D
		cp.emitting = true
		cp.restart()
		return
	if n is GPUParticles2D:
		var gp: GPUParticles2D = n as GPUParticles2D
		gp.emitting = true
		gp.restart()
		return
	for c: Node in n.get_children():
		_kick_particle_bursts_under(c)


func _queue_free_ground_vfx(wr: WeakRef) -> void:
	var n: Variant = wr.get_ref()
	if n is Node and is_instance_valid(n):
		(n as Node).queue_free()


func _find_first_gpuparticles2d(n: Node) -> GPUParticles2D:
	if n is GPUParticles2D:
		return n as GPUParticles2D
	for c: Node in n.get_children():
		var found: GPUParticles2D = _find_first_gpuparticles2d(c)
		if found:
			return found
	return null
