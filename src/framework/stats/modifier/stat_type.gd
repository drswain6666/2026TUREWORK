## 属性类型枚举 (Stat Type Enumeration)
## 定义游戏中所有可修饰的属性类型，作为属性系统的核心标识符。
class_name StatType

enum Type {
	# ========== 实体基础属性 ==========
	## 最大生命值
	MAX_HEALTH,
	## 当前生命值（通常不被修饰器直接修改）
	CURRENT_HEALTH,
	## 最大能量值
	MAX_ENERGY,
	## 当前能量值（通常不被修饰器直接修改）
	CURRENT_ENERGY,
	## 移动速度
	MOVE_SPEED,
	
	# ========== 战斗属性 ==========
	## 攻击力：影响技能伤害输出
	ATTACK_POWER,
	## 攻击速度：倍率，1.0 为正常攻速，影响普攻/技能冷却或动画速度
	ATTACK_SPEED,
	## 防御力：减少受到的伤害
	DEFENSE,
	## 暴击率：0-1 之间的概率值
	CRIT_RATE,
	## 暴击伤害倍率：默认 1.5 倍
	CRIT_DAMAGE,
	## 能量每秒恢复值
	ENERGY_REGEN,
	
	# ========== 技能属性 ==========
	## 技能范围加成：百分比形式
	ABILITY_RANGE_BONUS,
	## 生命每秒恢复值（基础值在 EntityStats；Buff/装备通过修饰器叠加；由 HealthComponent 按秒结算）
	HEALTH_REGEN,
	## 普攻射程点数：最终额外攻击/索敌距离 = 点数 × 10（像素）；基础值由等级表 [LevelBaseStatsEntry.attack_range_points] 提供，可被 Buff 修饰
	ATTACK_RANGE_POINTS,
	## 弹匣容量（当前最大子弹），等级表 [LevelBaseStatsEntry.magazine_max]
	MAGAZINE_MAX,
	## 备弹上限，等级表 [LevelBaseStatsEntry.reserve_ammo_max]
	RESERVE_AMMO_MAX,
	## 换弹时长（秒），等级表 [LevelBaseStatsEntry.reload_time_seconds]
	RELOAD_TIME_SECONDS,
	## 每发普攻开火前卡壳概率（0–1），等级表 [LevelBaseStatsEntry.jam_chance]；触发时不消耗该发弹药；修饰器可改最终值
	JAM_CHANCE,
	## 卡壳后未手动换弹时，自动触发换弹前的等待秒数；等级表 [LevelBaseStatsEntry.jam_auto_reload_delay_seconds]
	JAM_AUTO_RELOAD_DELAY_SECONDS,
}
