## 怪物池：按权重随机选取一个怪物组
class_name MonsterPoolConfig
extends Resource

@export var pool_id: int = 0
@export var entries: Array[Resource] = []


func is_valid_config() -> bool:
	if entries.is_empty():
		return false
	var total: int = 0
	for e: Resource in entries:
		var pe := e as MonsterPoolEntryConfig
		if pe == null or not pe.is_valid_config():
			return false
		total += maxi(0, pe.weight)
	return total > 0


## 按权重加权随机返回一条目的怪物组；失败返回 null。
func draw_monster_group(rng: RandomNumberGenerator = null) -> MonsterGroupConfig:
	if not is_valid_config():
		return null
	var use_rng: RandomNumberGenerator = rng if rng else RandomNumberGenerator.new()
	var total: int = 0
	for e: Resource in entries:
		var pe := e as MonsterPoolEntryConfig
		if pe:
			total += maxi(0, pe.weight)
	if total <= 0:
		return null
	var roll: int = use_rng.randi_range(1, total)
	var acc: int = 0
	for e: Resource in entries:
		var pe := e as MonsterPoolEntryConfig
		if pe == null:
			continue
		acc += maxi(0, pe.weight)
		if roll <= acc:
			return pe.monster_group as MonsterGroupConfig
	return null
