## 掉落包定义（固定全给 / 随机按权重抽一条，可含「空奖」余量）
class_name DropPackageData
extends Resource

enum PackageType {
	FIXED = 0,
	RANDOM = 1,
}

@export var package_id: int = 0
@export var package_name: String = ""
@export var package_type: PackageType = PackageType.FIXED
## RANDOM：配置轮盘总权重（如 100）。各条目 weight 之和若小于该值，差额为「不掉落」概率；若大于该值则以条目权重之和为总权重（无空奖）。
@export var package_total_weight: float = 0.0
@export var entries: Array[DropPackageEntryData] = []
