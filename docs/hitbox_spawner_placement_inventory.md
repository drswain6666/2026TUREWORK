# HitboxSpawner 实例盘点（placement 迁移前快照）

用于「现状配置 → 目标 SpawnerPlacementType」对照；`placement_type` 整型与 [enum HitboxSpawner.SpawnerPlacementType] 一致：`0=FULL_FACING`，`1=CARDINAL_SNAP`，`2=HORIZONTAL_LR`，`3=FIXED_LOCAL`，`4=FOLLOW_HOST_TRANSFORM`。

实现见 `src/framework/components/combat/hitbox_spawner.gd` 中 `_effective_placement` / `_resolve_forward_angle_rad_from_facing_dir`；遗留 `snap_hitbox_to_cardinal_facing` 在 `placement_type==FULL_FACING` 时仍映射为 `CARDINAL_SNAP`。

| 资源路径 | 节点 | 父节点类型 | 形状摘要 | 旧参数 | 目标 placement_type |
|----------|------|------------|----------|--------|---------------------|
| skeleton_stash.tscn | HitboxSpawner | Ability | 扇形默认、radius 52 | 无 snap | 2 HorizontalLR |
| skeleton_stash_corruption.tscn | HitboxSpawner | Ability | 扇形 | snap=true | 1 CardinalSnap |
| tank_monster_stash.tscn | HitboxSpawner | Ability | 椭圆 | shape 3、ellipse_size | 3 FIXED_LOCAL |
| bomber_death_passive.tscn | HitboxSpawner | Ability | 圆 + PassiveDeathExplosion | — | 3 FixedLocal |
| slash_ability.tscn | HitboxSpawner | Ability | 扇形 | — | 0 FullFacing |
| explosive_charge.tscn | PassiveSplashShape | Ability 子 | 圆模板 | — | 3 FixedLocal |
| xiaopao_cannon_bolt 等 Manifest | HitboxSpawner | Manifest 根 Node2D | 弹体 | — | 4 FollowHost |
| projectile_splash_knockback_manifest.gd | 动态扇形 | Manifest 子 | 代码 new | — | 4 FollowHost |
| ability_embedded_kill_splash.gd | 动态克隆 | 世界 holder | copy 模板 / 圆 | — | 与模板一致 / 3 |

动态 `HitboxSpawner.new()`：`projectile_splash_knockback_manifest.gd`、`ability_embedded_kill_splash.gd`。
