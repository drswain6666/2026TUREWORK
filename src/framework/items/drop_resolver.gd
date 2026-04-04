## 根据 [DropPackageData] 解析本次应掉落的 item_id + count（纯数据，无节点依赖）
class_name DropResolver
extends RefCounted


static func resolve_package(pkg: DropPackageData, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	if pkg == null or pkg.entries.is_empty():
		return out
	match pkg.package_type:
		DropPackageData.PackageType.FIXED:
			for e_var: Variant in pkg.entries:
				if e_var is DropPackageEntryData:
					var e: DropPackageEntryData = e_var as DropPackageEntryData
					if e.item_id.is_empty():
						continue
					var c: int = _roll_count(e.min_count, e.max_count, rng)
					if c > 0:
						out.append({"item_id": e.item_id, "count": c})
		DropPackageData.PackageType.RANDOM:
			var pick: DropPackageEntryData = _pick_weighted_entry(pkg, rng)
			if pick != null and not pick.item_id.is_empty():
				var c2: int = _roll_count(pick.min_count, pick.max_count, rng)
				if c2 > 0:
					out.append({"item_id": pick.item_id, "count": c2})
	return out


static func _roll_count(min_c: int, max_c: int, rng: RandomNumberGenerator) -> int:
	var lo: int = mini(min_c, max_c)
	var hi: int = maxi(min_c, max_c)
	if hi <= 0:
		return 0
	lo = maxi(1, lo)
	return rng.randi_range(lo, hi)


static func _pick_weighted_entry(pkg: DropPackageData, rng: RandomNumberGenerator) -> DropPackageEntryData:
	var cap: float = maxf(0.0, pkg.package_total_weight)
	var sum_items: float = 0.0
	for e_var2: Variant in pkg.entries:
		if e_var2 is DropPackageEntryData:
			var e: DropPackageEntryData = e_var2 as DropPackageEntryData
			sum_items += maxf(0.0, e.weight)
	var empty_w: float
	var total: float
	if sum_items <= cap:
		empty_w = cap - sum_items
		total = cap
	else:
		empty_w = 0.0
		total = sum_items
	if total <= 0.0:
		return null
	var r: float = rng.randf() * total
	if r < empty_w:
		return null
	r -= empty_w
	for e_var3: Variant in pkg.entries:
		if e_var3 is DropPackageEntryData:
			var e2: DropPackageEntryData = e_var3 as DropPackageEntryData
			var w: float = maxf(0.0, e2.weight)
			if w <= 0.0:
				continue
			r -= w
			if r <= 0.0:
				return e2
	return null
