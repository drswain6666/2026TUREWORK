extends Sprite2D

## 世界空间残影：在 [method _process] 内渐隐并 [method queue_free]，不依赖 [GhostSprintVfx] 等父节点是否仍存在。
## 缩放过渡必须直接写 [Transform2D]，禁止对 [member CanvasItem.global_scale] 每帧赋值：其 setter 会重算矩阵，
## 在含父级镜像（例如 Visual 的 scale.x 为负）或旋转时会把残影扭成倒立、朝向反了或整体飘移。

signal fade_finished

var _life: float = 0.32
var _elapsed: float = 0.0
var _start_mod: Color = Color.WHITE
var _end_mod: Color = Color.WHITE
var _start_global: Transform2D = Transform2D.IDENTITY
var _scale_end_ratio: float = 1.0


func begin_fade(life: float, end_scale_ratio: float = 1.0) -> void:
	_life = maxf(life, 0.001)
	_start_mod = modulate
	_end_mod = modulate
	_end_mod.a = 0.0
	_start_global = global_transform
	_scale_end_ratio = end_scale_ratio
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / _life, 0.0, 1.0)
	modulate = _start_mod.lerp(_end_mod, t)
	var k: float = lerpf(1.0, _scale_end_ratio, t)
	global_transform = Transform2D(_start_global.x * k, _start_global.y * k, _start_global.origin)
	if t >= 1.0:
		fade_finished.emit()
		queue_free()
