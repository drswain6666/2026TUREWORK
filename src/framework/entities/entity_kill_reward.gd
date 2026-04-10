## 敌人死亡时按 [EnemyStats.exp_reward] 向最后攻击者发放经验。
extends RefCounted
class_name EntityKillReward


static func try_grant_from_enemy_death(stats: EntityStats, last_attacker: Node) -> void:
	var enemy_stats: EnemyStats = stats as EnemyStats
	if enemy_stats == null:
		return
	var exp_reward: int = maxi(0, int(enemy_stats.exp_reward))
	if exp_reward <= 0:
		return
	if not is_instance_valid(last_attacker):
		return
	if is_instance_valid(ProgressionGateway):
		ProgressionGateway.request_grant_experience(last_attacker, exp_reward)
	else:
		push_warning(
			"[EntityKillReward] ProgressionGateway unavailable; exp_reward=%d not granted (last_attacker=%s)"
			% [exp_reward, str(last_attacker)]
		)
