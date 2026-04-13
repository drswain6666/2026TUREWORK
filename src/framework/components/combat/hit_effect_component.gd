## Hit feedback component.
## Holds presentation hit effect data plus gameplay stun config.
class_name HitEffectComponent
extends Node

## Visual hit effect template (flash/sfx/camera tier etc).
@export var hit_effect_data: HitEffectData
## Gameplay stun duration in seconds.
@export var stun_duration: float = 0.0


## Inject component configuration into outgoing damage payload.
func apply_to_damage_data(data: DamageData) -> void:
	if hit_effect_data:
		data.hit_effect = hit_effect_data
	if stun_duration > 0.0:
		data.stun_duration = maxf(data.stun_duration, stun_duration)
