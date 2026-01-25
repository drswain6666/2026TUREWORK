## 最近目标搜索器 (Target Nearest)
class_name AbilityTargetNearest
extends AbilityTargetSearcher

func search_targets(context: AbilityContext) -> Array:
	var caster = context.caster
	if not caster: return []
	
	var sensor = caster.get_component(SensorComponent)
	if sensor:
		var target = sensor.get_nearest_enemy()
		if target:
			return [target]
	return []
