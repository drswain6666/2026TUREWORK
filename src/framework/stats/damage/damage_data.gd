## Damage payload transferred from hit resolution to entity damage application.
class_name DamageData
extends RefCounted

var amount: float = 0.0
var source_node: Node
var damage_type: DamageType.Type = DamageType.Type.PHYSICAL
var knockback_force: float = 0.0
var stun_duration: float = 0.0
var direction: Vector2 = Vector2.ZERO
var element_type: String = ""
var hit_effect: HitEffectData
## Optional skill id attribution for kill/source analytics.
var source_skill_id: StringName = &""
## When true, visual layer skips burst hit particles (DoT etc).
var suppress_hit_particles: bool = false
## Marked by critical-roll path for float-text styling.
var is_critical: bool = false


func _init(
	_amount: float = 0.0,
	_source: Node = null,
	_damage_type: DamageType.Type = DamageType.Type.PHYSICAL,
	_knockback: float = 0.0,
	_direction: Vector2 = Vector2.ZERO,
	_hit_effect: HitEffectData = null,
	_stun_duration: float = 0.0
) -> void:
	self.amount = _amount
	self.source_node = _source
	self.damage_type = _damage_type
	self.knockback_force = _knockback
	self.direction = _direction
	self.hit_effect = _hit_effect
	self.stun_duration = maxf(0.0, _stun_duration)
