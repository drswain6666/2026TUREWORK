extends Node2D
## 狂躁 / 幽灵疾步风格持续特效：脚底青蓝光粒 + 随宿主速度反向的拖尾粒子。

@onready var _streaks: CPUParticles2D = $SpeedStreaks

var _host: Node2D


func _ready() -> void:
	var p: Node = get_parent()
	if p is Node2D:
		_host = p as Node2D
	var glow: GPUParticles2D = $FeetGlow
	if glow:
		glow.emitting = true
	if _streaks:
		_streaks.emitting = true


func _process(_delta: float) -> void:
	if _streaks == null or _host == null:
		return
	var vel: Vector2 = Vector2.ZERO
	if _host is CharacterBody2D:
		vel = (_host as CharacterBody2D).velocity
	else:
		var v: Variant = _host.get("velocity")
		if v is Vector2:
			vel = v
	if vel.length_squared() < 4.0:
		_streaks.direction = Vector2(0, -1)
		return
	_streaks.direction = -vel.normalized()
